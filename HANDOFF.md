# Glasslab Current Handoff

Last updated: **2026-12-14**. This replaces the stale 2026-09-16 checkpoint.

Read `AGENTS.md` first for stable rules and vocabulary. The ownership and access
transfer procedure is in
[`docs/handoffs/2026-12-14-operations-ownership.md`](docs/handoffs/2026-12-14-operations-ownership.md).
The authoritative work queue is GitHub Issues; `TODO.md` is only a priority
index.

## Read First

- `AGENTS.md`
- `docs/access-topology.md`
- `docs/identity-management.md`
- `docs/gateway-azure-edge.md`
- `docs/glasslab-v2/current/README.md`
- `docs/glasslab-v2/secrets-and-dr.md`
- `docs/security/operator-secret-enrollment.md`

## State Layers

1. **Committed state**: `ccny-glasslab/glasslab-cluster-config`, with
   `testing` as integration and `main` as production.
2. **Deployed state**: the images and manifests actually rolled out; verify
   from the provisioner.
3. **Unverified live state**: anything not checked from the provisioner or the
   cluster. Do not describe it as current.

## Current Product

The research path is:

```text
Discord
  -> research-orchestrator
  -> isolated OpenCode-backed Honeydew and Beaker runtimes
  -> structured, policy-checked action requests
  -> workflow-api
  -> bounded Kubernetes Jobs
  -> immutable evaluator and artifact records
  -> Discord status, approvals, and report delivery
```

The second product in the same cluster is **ROBOJAN**: Bob (storage and search),
the public search portal, and Roz (guided evaluation), in the `robojan`
namespace. Its application code lives in `ccny-glasslab/robojan`; this repo owns
the deployment, shared-service boundaries, and backup job.

## Live Infrastructure (verified 2026-12-14)

| Node | Status | Capacity | Main occupants |
| --- | --- | --- | --- |
| `cp01` | Ready | 4 CPU / 23 GiB | control plane |
| `node01` | Ready | 8 CPU / 63 GiB / 1 GPU | Glasslab Postgres, MinIO, agents; ROBOJAN portal; **shared stateful single point** |
| `node02` | Ready | 8 CPU / 63 GiB / 1 GPU | Shradha's GPU notebook |
| `node03` | Ready | 4 CPU / 31 GiB | Glasslab orchestrator, workflow-api, NATS, schedule-worker, intake; exam hub/proxy |
| `node04` | Ready | 4 CPU / 31 GiB / 1 GPU | ROBOJAN Bob, Roz, and Jobs |
| `node05` | **NotReady, SchedulingDisabled** | 8 CPU / 31 GiB unavailable | only calico/kube-system pods; offline since 2026-11-14 |

Online allocatable capacity is **28 CPU / ~211 GiB / 3 GPUs**. `archimedes` is
also down (issue #687). `node05` recovery needs console/iDRAC access (issue
#831).

### Workload placement

- Glasslab core: Postgres, MinIO, and the four bounded agents on `node01`;
  orchestrator, workflow-api, NATS, schedule-worker, and intake on `node03`.
- ROBOJAN: Bob on `node04`, portal on `node01`, Roz on `node04`. The spread is
  preferred (`ScheduleAnyway`), so this placement is not guaranteed; Bob and
  Roz currently share `node04`.
- Other Glasslab consumers: Shradha's notebook on `node02` with 1 GPU;
  JupyterHub hub/proxy on `node03`.
- Namespaces: `glasslab-v2`, `robojan`, `glasslab-notebooks`,
  `glasslab-exam`.

### State, storage, and governance

- `glasslab-postgres`: 20Gi PVC on `node01`; `glasslab` 991 MB,
  `robojan_bob` 408 MB, `robojan_roz` 9.9 MB at the last inventory.
- `glasslab-minio`: 50Gi PVC on `node01`; `robojan-originals` 1.54 GiB /
  833 objects; the Glasslab source-documents bucket was empty.
- NATS: 5Gi PVC on `node03` (moved after node05 failed).
- NFS `192.168.1.207`: shared artifacts (3Ti PVC, 38G used in the mounted
  directory) and datasets (2Ti PVC).
- ROBOJAN has no PVC: its state is Postgres plus MinIO.
- `robojan` and `glasslab-v2` have ResourceQuota and LimitRange (PR #826).
  PR #833 raised the `glasslab-v2` quota to 24 CPU / 48Gi requests and
  40 CPU / 96Gi limits; it is applied live.
- metrics-server v0.9.1 is installed; `kubectl top nodes` and
  `kubectl top pods` work. There is no Prometheus/alerting layer.

### Current actuals from `kubectl top`

ROBOJAN: Bob ~3m/63Mi, portal ~3m/65Mi, Roz ~1m/124Mi. Glasslab core:
Postgres ~99m/641Mi, orchestrator ~135m/603Mi, workflow-api ~2m/504Mi,
MinIO ~13m/265Mi.

### Backups

- `robojan-backup` CronJob in `glasslab-v2` runs daily at 03:30 UTC:
  `pg_dump` of `robojan_bob` and `robojan_roz`, plus a copy of
  `robojan-originals`, under `/mnt/artifacts/robojan/`. Fourteen daily
  snapshots. A manual run and scratch restore matched 570 artifacts and
  24,336 passages.
- There is no automated core Glasslab Postgres/MinIO backup CronJob; the
  recovery matrix still treats those as operator backup/restore work.
- The SOPS vault is backed up off-host under
  `/home/glasslab/glasslab-secret-backups`; verify the newest archive and
  checksum pair before relying on it.

## ROBOJAN

- Public portal: `https://robojan.glasslab.org/robojan/` (healthz 200; Google
  sign-in), Roz at `/roz/`.
- Ingress: Azure edge `20.55.75.236` -> gateway Apache -> node04 NodePorts
  `30090`/`30091`; Bob itself is ClusterIP-only.
- Bob egress is allowlisted to shared Postgres/MinIO, DNS, and the model hosts
  (`192.168.1.8:11434`, `192.168.1.14:11434/11435`) by PR #829.
- Daily backups and quotas above. ROBOJAN apps use a preferred hostname spread
  (#827, #833). It is not a hard spread: Bob and Roz currently share `node04`,
  and portal is on `node01`. A dedicated app-only selector plus a required
  spread is a possible follow-up if that co-location becomes unacceptable.
- App code and migration history: `ccny-glasslab/robojan`, especially its
  `HANDOFF.md` and `TODO.md`.

## Model Serving

- The active Glasslab agent provider is **hosted OpenCode Go** with
  `deepseek-v4.1-flash`. exo is retired.
- ROBOJAN's current model dependencies are external Mac services:
  `.8:11434` (`qwen3-embedding:8b`), `.14:11434` (`qwen3:30b-a3b` for
  relations), `.14:11435` (`bge-reranker-v2-m3`). They answer from the cluster
  and from the provisioner.
- `.17`/`.18` exo/mlx servers are retired rollback hardware. The old
  `.21:52415` endpoint is still configured in legacy bounded-agent
  Deployments but is closed; the active orchestrator does not use it.
- The Mac services have no application authentication. A pf installer is
  committed at `scripts/macos/install-robojan-model-firewall.sh` but was not
  applied because the Macs have no passwordless sudo. Run it with an admin
  password on both hosts. Mac SSH from the workstation was not reachable on
  2026-12-14 even though the model ports worked; verify management access.

## Repository And Deployment State

- The handoff was merged to both `testing` and `main` on 2026-12-14. Check
  the current heads before quoting them.
- Live ROBOJAN images: Bob `05e0c4c…`, portal `d2d53bc…`, Roz `604cc4b…`.
- Live Glasslab images: orchestrator/workflow-api/schedule-worker
  `e9353a0…`; bounded agents `ea0211c…`; MinIO mirror
  `sha256:acc08df…`; Postgres `sha256:ccc6e83…`.
- `main` is **not** a clean ancestor of `testing`: at handoff time `testing`
  was roughly 99 commits ahead and `main` roughly 11 commits ahead in a
  different direction. A promotion needs reconciliation, not a blind
  fast-forward. Check with
  `git rev-list --left-right --count origin/main...origin/testing`.
- The canonical provisioner checkout `/home/glasslab/cluster-config` is on
  `main` at the handoff commit after its `.git` ownership/mode problem was
  repaired on 2026-12-14 (`.git` refs were not writable by the `glasslab`
  owner; see #599 for the remaining group-writable worktree issue). It still
  does **not** contain the latest live fixes from `testing`; do not apply it
  over live `testing` state without a reviewed promotion. Live ROBOJAN and
  quota changes were applied from reviewed `testing` branches.

## Current Open Work And Blockers

- **#837**: enroll a second SOPS operator and transfer vault ownership. This
  is the top succession blocker.
- **#831**: node05 offline; console/iDRAC recovery needed.
- **#832**: move Postgres and MinIO off node01; stateful migration and
  maintenance window.
- **#822**: Sahaf's Bob port-forward RBAC is already live but the PR is not
  merged.
- **#838**: apply the ROBOJAN model-host pf firewall on `.8` and `.14`.
- **#801**: exo-retirement documentation cleanup; currently conflicted.
- **#800**: Sahaf onboarding; robojan invitation is accepted; close after
  key-only login confirmation.
- **#687**: archimedes hardware down.
- Security queue: **#614** credential rotation, **#600/#615** off-repo/personal
  GHCR images, **#599** canonical checkout permissions, **#601** host exposure,
  **#602** internal service auth, **#603** defense-in-depth, **#598** network
  policy default-deny.
- **#760**: OpenCode runtime 1.x -> 2.x port.
- The Dependabot PR queue is long; triage separately.

## Known Risks

1. **node01 is still the stateful single point** for Postgres and MinIO, on the
   same local disk. Backups reduce loss; they do not provide HA.
2. **node05 is physically unavailable**; 8 CPU / 31 GiB are gone.
3. **SOPS bus factor is one.** `gr66ss-glasslab` is the only active operator;
   `denic`, `tristanc`, and `mgrossberg` are still pending. The offline
   recovery key exists, but a second enrolled operator is the immediate gate.
4. **The SOPS inventory covers ROBOJAN secrets and a canary, not every
   Glasslab core secret.** Core secret material still lives in cluster Secrets
   and local provisioner manifests.
5. **Mac model services are unauthenticated** and the host firewall installer
   has not run.
6. **Preferred spread can pack apps.** Bob and Roz currently share `node04`;
   a node04 loss takes both. A dedicated app-only label with a required spread
   would avoid the Job-counting problem that made #833 switch to preferred.
7. **Repo/live drift**: `main`, the canonical checkout, and the live cluster
   are not at the same commit. Promotion and reconciliation are required.
8. **GHCR ownership risk**: some images and the pull path have historically
   been tied to a personal account (#600, #615).
9. No alerting/Prometheus layer; metrics are pull-only.

## Successor First Week

1. Read the access/ownership handoff and the runbooks it links.
2. Get a personal gateway/provisioner account, key-only login, observer
   kubeconfig, then infrastructure-admin access under review.
3. Enroll a SOPS key; get its fingerprint into
   `config/sops-recipients.yaml`; run `updatekeys`; pass the canary; verify the
   off-host backup.
4. Run a read-only inventory and `kubectl top`; confirm node05, ROBOJAN
   placement, quotas, and backups.
5. Shadow one `check-before-push` + PR + rollout, one identity `check/apply`,
   and one backup/restore.
6. Review #822/#801, close #800 after Sahaf's key-only test, and decide the
   node05 and stateful-migration windows.
7. Only after those pass, remove Tyler's production access and rotate shared
   credentials as described in the ownership handoff.
