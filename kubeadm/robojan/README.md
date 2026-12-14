# ROBOJAN on Glasslab

[ROBOJAN](https://github.com/ccny-glasslab/robojan) (Bob, Roz, Janet) is a
separate project that runs on Glasslab hardware. It lives in its own
namespace, `robojan`, and borrows two shared services from `glasslab-v2`:
Postgres (its own database and role) and MinIO (its own bucket and scoped
user). It does not touch the research orchestrator or workflow-api.

`scripts/deploy-glasslab-v2.sh` does not apply this directory. Apply it by
hand from the provisioner, as below. The only shared files it changes are the
Postgres and MinIO ingress policies, which admit Bob's pods, the one-shot
provisioner Jobs, and the existing workflow-api scoped-user provisioner.

## Layout

| File | Namespace | What it is |
| --- | --- | --- |
| `00-namespace.yaml` | — | `robojan`, Pod Security `restricted` |
| `05-resource-governance.yaml` | robojan | Namespace CPU/memory/pod/PVC quota and default container limits |
| `10-secret.example.yaml` | both | Secret contracts (documentation only) |
| `20-provision-postgres-job.yaml` | glasslab-v2 | Creates role and database `robojan_bob` |
| `22-provision-roz-postgres-job.yaml` | glasslab-v2 | Creates role and database `robojan_roz` |
| `30-minio-policy.yaml` | glasslab-v2 | Bucket policy: read, create, and abort incomplete uploads in `robojan-originals`, no delete |
| `35-provision-minio-job.yaml` | glasslab-v2 | Creates the versioned bucket and Bob's scoped user |
| `40-bob-deployment.yaml` | robojan | Bob Deployment and ClusterIP Service on 8080 |
| `45-bob-migrate-job.yaml` | robojan | One-shot `python -m bob migrate` before a Bob rollout |
| `46-bob-places-job.yaml` | robojan | One-shot `python -m bob places`: finds and geocodes places for the search map; re-run after each corpus load |
| `47-bob-entities-job.yaml` | robojan | One-shot `python -m bob entities`: people, organizations, groups, and places for entity search; run after the places Job |
| `50-network-policy.yaml` | robojan | Bob accepts traffic only from the `robojan` namespace |
| `60-portal-deployment.yaml` | robojan | Portal ConfigMap, Deployment, and NodePort Service on 30090 |
| `70-portal-network-policy.yaml` | robojan | Portal ingress from the lab LAN; egress to Bob, DNS, Google OAuth, and OpenStreetMap tiles |
| `64-roz-deployment.yaml` | robojan | Roz Deployment and NodePort Service on 30091 |
| `74-roz-network-policy.yaml` | robojan | Roz ingress from the lab LAN; egress to Bob, Postgres, and DNS |
| `80-bob-retention-cronjob.yaml` | robojan | Monthly `python -m bob retain` with the default 365/90/365-day windows |
| `85-thumbnail-prewarm-job.yaml` | robojan | One-off render of every PDF's first-page thumbnail into the object store |

Bob, the portal, and Roz carry `app.kubernetes.io/part-of: robojan` and a
preferred (`ScheduleAnyway`) topology spread across `kubernetes.io/hostname`,
so the three always-on apps land on different workers when they can instead of
all sharing node01 with Postgres and MinIO. It is not `DoNotSchedule`: Bob's
Jobs carry the same label, and the NotReady node05 and the control plane count
as empty domains, so a required spread left a rollout Pending whenever a Job
held the only free worker, and would strand an app if another worker died.

Daily logical backups are owned by `kubeadm/glasslab-v2/backup/robojan-backup.yaml`
because they write to the shared-artifacts NFS PVC. See
[the ROBOJAN backup runbook](../../docs/glasslab-v2/runbooks/robojan-backup.md).

## First rollout (M1)

Run from the canonical checkout on the provisioner:

```bash
ssh glasslab-provisioner
cd /home/glasslab/cluster-config
export KUBECONFIG=/home/glasslab/.kube/config
```

1. Create the namespace and apply the updated shared ingress policies:

   ```bash
   kubectl apply -f kubeadm/robojan/00-namespace.yaml
   kubectl apply -f kubeadm/glasslab-v2/postgres/50-network-policy.yaml
   kubectl apply -f kubeadm/glasslab-v2/minio/50-network-policy.yaml
   ```

2. Create the four Secrets described in `10-secret.example.yaml`. Until SOPS
   enrollment completes, use local non-committed manifests under
   `kubeadm/glasslab-v2/secrets/` (see
   [Deploy Glasslab v2](../../docs/glasslab-v2/runbooks/deploy-v2.md) step 3)
   and add them to the external vault for
   [restore](../../docs/glasslab-v2/runbooks/restore-v2-secrets.md) once the
   operator CLI is available. Generate a fresh random database password and
   MinIO secret key; never paste, echo, or commit them. Create the pull secret
   in `robojan` with
   `GHCR_TOKEN="$(gh auth token)" ./scripts/create-ghcr-pull-secret.sh --namespace robojan`.

3. Provision the database and the bucket, and check the logs:

   ```bash
   kubectl apply -f kubeadm/robojan/20-provision-postgres-job.yaml
   kubectl apply -f kubeadm/robojan/30-minio-policy.yaml
   kubectl apply -f kubeadm/robojan/35-provision-minio-job.yaml
   kubectl -n glasslab-v2 wait --for=condition=complete --timeout=300s \
     job/robojan-bob-provision-postgres job/robojan-bob-provision-minio
   kubectl -n glasslab-v2 logs job/robojan-bob-provision-postgres
   kubectl -n glasslab-v2 logs job/robojan-bob-provision-minio
   ```

   Both Jobs pull from GHCR with `glasslab-ghcr-pull`. MinIO's own registries
   no longer serve anonymous pulls, so the mc image is the mirrored release
   described in
   [the MinIO mirror](../../glasslab-v2/minio/mirror/README.md).

4. Bob's image is pinned to a robojan `main` commit that CI built
   (`ghcr.io/ccny-glasslab/robojan-bob:<40-hex sha>`). To upgrade, bump that
   tag in a committed change. Apply from the clean canonical checkout:

   ```bash
   kubectl apply -f kubeadm/robojan/40-bob-deployment.yaml
   kubectl apply -f kubeadm/robojan/50-network-policy.yaml
   kubectl -n robojan rollout status deploy/robojan-bob
   ```

   Bob creates its schema on start-up and refuses a non-UTF8 database.

## Vector search

Bob embeds each passage through the lab's Ollama service on the Mac at
`192.168.1.8:11434` (`qwen3-embedding:8b`, 4096 dimensions). It runs as the
`com.glasslab.ollama-embed` LaunchAgent and listens on the lab network without
authentication. `POST /search` takes
`mode: keyword | vector | hybrid`; keyword is the default, so Bob keeps working
when the Mac is down.

The Postgres provisioning Job creates the `vector` extension in `robojan_bob`
and must be re-run before a Bob image that uses it starts. The index has no
HNSW index because pgvector caps `hnsw` at 2000 dimensions.

Reranking uses `bge-reranker-v2-m3` (Q8, 568M) through llama.cpp on the Mac
Studio at `192.168.1.14:11435` (launch daemon `com.glasslab.rerank`, 811 MB). Bob
re-sorts the top 50 fused candidates; if the service is down, results keep
their fused order and the run records a `partial` error.

Bob's egress is limited to shared Postgres/MinIO, cluster DNS, and the two
model hosts. The Macs themselves must reject other lab clients with the pf
anchor installed by
[the ROBOJAN model-host firewall runbook](../../docs/glasslab-v2/runbooks/robojan-model-firewall.md).

## Search portal

The portal is a separate FastAPI service in this namespace. A person signs in
with Google, searches Bob, and opens originals; Bob's bearer token stays in the
portal's Secret and the browser holds only a signed session cookie. It is
published at `https://robojan.glasslab.org/robojan/` through the Azure edge
relay ([docs/gateway-azure-edge.md](../../docs/gateway-azure-edge.md)), so it
works off campus; the gateway's `glasslab-edge` site proxies it to the NodePort.

### Bump the pinned images

CI builds `ghcr.io/ccny-glasslab/robojan-bob:<main commit sha>` and
`ghcr.io/ccny-glasslab/robojan-portal:<main commit sha>` on every push to
`main`. Bump both tags in `40-bob-deployment.yaml` and
`60-portal-deployment.yaml` to that SHA in a committed change.

### Create the portal Secret

Add `PORTAL_SECRET_KEY`, `PORTAL_BOB_TOKEN`, `PORTAL_GOOGLE_CLIENT_ID`, and
`PORTAL_GOOGLE_CLIENT_SECRET` to a `robojan-portal` Secret in `robojan` (see
`10-secret.example.yaml`). Generate the session key with at least 32 random
bytes. The Bob token is the token half of a new `token=portal` pair: add that
pair to Bob's `BOB_API_TOKENS` first, restart Bob, and only then roll the
portal out. Never put a token value in this repository.

The Google client is created by the lab operator. Its redirect URI is exactly
`https://robojan.glasslab.org/robojan/auth/callback`; the scopes are `openid email
profile`. Until both Google keys exist, the portal serves a 503 that says
sign-in is not configured.

### Set the whitelist

Two settings decide who gets in after Google sign-in:

- `PORTAL_ALLOWED_DOMAINS` in `robojan-portal-config` (this repo): every
  verified Google account in the domain, shipped as `ccny.cuny.edu`. That does
  not cover `login.cuny.edu` accounts, which most CUNY students and staff use;
  add `login.cuny.edu` only if every CUNY campus should have access, and never
  add `gmail.com`.
- `PORTAL_ALLOWED_EMAILS` in the `robojan-portal` Secret: exact addresses,
  comma-separated. It is personal data, so it is never committed. To change it
  without touching the other keys:

```bash
kubectl -n robojan patch secret robojan-portal --type merge \
  -p '{"stringData":{"PORTAL_ALLOWED_EMAILS":"a@example.com,b@example.com"}}'
kubectl -n robojan rollout restart deploy/robojan-portal
```

Read the current list with
`kubectl -n robojan get secret robojan-portal -o jsonpath='{.data.PORTAL_ALLOWED_EMAILS}' | base64 -d`.

### Migrate Bob

Migrations are out of band. Apply the one-shot Job and wait for it before
rolling the Bob Deployment:

```bash
kubectl apply -f kubeadm/robojan/45-bob-migrate-job.yaml
kubectl -n robojan wait --for=condition=complete --timeout=300s job/robojan-bob-migrate
```

Jobs are immutable. Delete the completed Job before a later migration:
`kubectl -n robojan delete job robojan-bob-migrate`.

### Places for the search map

Migration `0006_passage_places.sql` (robojan#38) adds the place tables; it is
quick and takes no table locks beyond its own. After the new Bob image is
rolled, scan the corpus once (and again after each corpus load):

```bash
kubectl -n robojan delete job robojan-bob-places --ignore-not-found
kubectl apply -f kubeadm/robojan/46-bob-places-job.yaml
kubectl -n robojan wait --for=condition=complete --timeout=1800s job/robojan-bob-places
kubectl -n robojan logs job/robojan-bob-places | tail -1
```

The map is built on OpenStreetMap tiles that the portal fetches through the
443 egress in `70-portal-network-policy.yaml`.

### Entities for entity search

Migrations `0007_entities.sql`, `0008_entity_relations.sql`, and
`0009_annotations.sql` (robojan#42, #44) add the entity, relationship, and
annotation tables. After the places Job, scan the corpus for entities (and
again after each corpus load or place-resolver change, since a passage
rescanned for places is rescanned for entities):

```bash
kubectl -n robojan delete job robojan-bob-entities --ignore-not-found
kubectl apply -f kubeadm/robojan/47-bob-entities-job.yaml
kubectl -n robojan wait --for=condition=complete --timeout=1800s job/robojan-bob-entities
kubectl -n robojan logs job/robojan-bob-entities | tail -1
```

The first full scan (2026-12-08, 433 artifacts) took about 7 minutes.

Migration `0005_embedding_prefix.sql` (robojan#30, fixed in #31) drops the unused IVFFlat index and adds a generated column to
`bob.passage_embeddings`, which rewrites the ~2 GB table under an exclusive
lock. Searches wait for it; run it at a quiet time and allow more than the
300 s wait above if the database is busy. A Bob image from robojan#31 or later
needs this migration before it starts: its vector search reads the new
column.

### Apply and route

```bash
kubectl apply -f kubeadm/robojan/40-bob-deployment.yaml
kubectl -n robojan rollout status deploy/robojan-bob
kubectl apply -f kubeadm/robojan/60-portal-deployment.yaml
kubectl apply -f kubeadm/robojan/70-portal-network-policy.yaml
kubectl -n robojan rollout status deploy/robojan-portal
```

On the gateway, install
`live-config/gateway/etc/apache2/glasslab/robojan-route.conf` and
`robojan-route-http.conf`, then add the matching `Include` lines to
`glasslab-ssl.conf` and `000-default.conf` (after the `/exam/` includes and
above any `ProxyPass /`). Reload Apache only after `apache2ctl -t` passes.

Verify from the gateway:

```bash
curl -fsS -o /dev/null -w '%{http_code}\n' https://robojan.glasslab.org/robojan/healthz
curl -sS -o /dev/null -w '%{http_code}\n' https://robojan.glasslab.org/robojan/
```

The health check is `200`; the page is `303` to `/robojan/auth/login` once
sign-in is configured, or `503` while it is not. Off-campus clients cannot
reach 443 until CCNY's border permits it, so sign-in is campus-only today (see
`docs/gateway-web.md`).

## Roz

Roz (the guided evaluation app, a Django project) is published at
`https://robojan.glasslab.org/roz/` beside the portal. It uses the portal's
Google client and allowlist: with `ROZ_GOOGLE_CLIENT_ID`/`_SECRET` in its
Secret, `/roz/accounts/login/` and `/roz/admin/login/` redirect to
`/roz/auth/login`, and `ROZ_STAFF_EMAILS` become staff on sign-in. The client
must list `https://robojan.glasslab.org/roz/auth/callback`; the portal's "Evaluate in ROZ" link (`PORTAL_ROZ_URL`) opens
`/roz/evaluate/new/?artifact=<id>`. Its data lives in the `robojan_roz`
database in the shared Postgres. The image's start command runs
`django-admin migrate` before gunicorn, so a new image migrates itself.

### Secrets

Two Secrets, both in the SOPS vault (`glasslab-secret list`):
`robojan-roz-postgres` in `glasslab-v2` (`ROZ_DB_PASSWORD`) and `robojan-roz`
in `robojan` (`ROZ_SECRET_KEY`, `ROZ_DATABASE_URL`, `ROZ_BOB_TOKEN`), see
`10-secret.example.yaml`. The Bob token is the token half of a new `token=roz`
pair in Bob's `BOB_API_TOKENS`; add it and restart Bob before Roz starts. When
Bob's Secret changes, refresh its vault copy too.

### Apply

```bash
kubectl apply -f kubeadm/glasslab-v2/postgres/50-network-policy.yaml
kubectl apply -f kubeadm/robojan/22-provision-roz-postgres-job.yaml
kubectl -n glasslab-v2 wait --for=condition=complete --timeout=300s job/robojan-roz-provision-postgres
kubectl apply -f kubeadm/robojan/74-roz-network-policy.yaml
kubectl apply -f kubeadm/robojan/64-roz-deployment.yaml
kubectl -n robojan rollout status deploy/robojan-roz
kubectl -n robojan exec deploy/robojan-roz -- django-admin showmigrations evaluations
```

Instructors (staff, who set reference ratings and publish question trees)
are the addresses in `ROZ_STAFF_EMAILS`; they become staff when they sign in.

### Route

The `robojan.glasslab.org` vhost in
`live-config/azure-edge/glasslab-edge.conf` proxies `/roz/` to the NodePort
(`192.168.1.51:30091`), strips the prefix, and sets `X-Forwarded-Proto https`;
Roz rebuilds links with `ROZ_SCRIPT_NAME=/roz`. Install it on the gateway with
the same `#ROBOJAN_INCLUDE#` substitution `edge-gateway.sh` uses, then
`apache2ctl configtest` before reloading. Verify:

```bash
curl -fsS https://robojan.glasslab.org/roz/healthz
curl -sS -o /dev/null -w '%{http_code} %{redirect_url}\n' https://robojan.glasslab.org/roz/evaluate/
```

The second is a `302` to `/roz/accounts/login/?next=/roz/evaluate/`.

## Thumbnails

The portal shows a cached first-page PDF thumbnail. New PDFs render on first
view; the one-off `85-thumbnail-prewarm-job.yaml` renders every existing PDF
into `thumbnails/` in the originals bucket. Run it after a corpus load, or when
you want the cache warm:

```bash
kubectl apply -f kubeadm/robojan/85-thumbnail-prewarm-job.yaml
kubectl -n robojan wait --for=condition=complete --timeout=1800s job/robojan-thumbnail-prewarm
kubectl -n robojan logs job/robojan-thumbnail-prewarm --tail=5
kubectl -n robojan delete job robojan-thumbnail-prewarm
```

The Job skips cached pages by key. Delete it before rerunning; non-PDFs get a
document placeholder in the portal.

## Using Bob

Bob has no ingress at M1. From a contributor workstation:

```bash
ssh -L 18090:127.0.0.1:18090 glasslab-provisioner \
  'sudo -n env KUBECONFIG=/home/glasslab/.kube/config \
   kubectl -n robojan port-forward svc/robojan-bob 18090:8080'
curl -fsS http://127.0.0.1:18090/healthz
curl -fsS -H "Authorization: Bearer $BOB_TOKEN" http://127.0.0.1:18090/manifest
```

The API is described in the robojan repository's `bob/README.md` and at
`/docs` on the running service.

## Rotation and removal

- Rotate the database password or MinIO key by updating the Secret(s), then
  deleting and re-applying the matching provisioner Job and restarting Bob.
- Originals are never deleted through Bob's credential. Removing ROBOJAN
  data is an operator decision made with the root MinIO and Postgres
  identities, not a routine step.
