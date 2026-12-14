# Glasslab operations ownership handoff

Date: **2026-12-14**. This document transfers the infrastructure/operations
responsibility currently held by Tyler (`OffensiveGeneric`,
`gr66ss-glasslab`) to a successor. It records **where** access lives and **how**
to transfer it; it never records a password, private key, token, or decrypted
Secret.

Read `HANDOFF.md` first for the live service snapshot. Read
`docs/access-topology.md`, `docs/identity-management.md`,
`docs/gateway-azure-edge.md`, and
`docs/glasslab-v2/secrets-and-dr.md` before changing access.

## Responsibility boundary

The operations owner is responsible for:

- the gateway, provisioner, and Kubernetes control plane;
- the canonical repository checkout and deployment/rollout path;
- shared stateful services (Postgres, MinIO, NATS, NFS) and their backup/restore
  posture;
- the identity ledger, SSH allowlists, Kubernetes observer credentials, and
  break-glass recovery;
- the SOPS operator boundary and off-host encrypted backups;
- the external access surfaces: Azure edge VM, DNS/TLS, Google OAuth, Discord;
- ROBOJAN's deployment and shared-service boundary, while the ROBOJAN
  application code remains owned by its own repository/team.

It is **not** a license to put secrets in Git, prompts, issues, or chat.

## Intended successor status

The intended successor is **Michael Grossberg** (`mdogy` on GitHub,
`mgrossberg` Unix account).

Already in place:

- GitHub organization **admin** and repository **admin** on
  `glasslab-cluster-config` and `robojan`.
- Personal `mgrossberg` account on gateway and provisioner, key-only,
  `glasslab` group, `infrastructure_admin` (`sudo`), and no password login.
- Kubernetes administration through the canonical admin kubeconfig via `sudo`;
  Docker via `sudo`; `gh`, `kubectl`, `docker`, and `sops` installed.
- The encrypted SOPS vault remains `0700`/`0600` owned by `glasslab`; no ACL
  is granted (the enrollment doctor rejects ACLs). Operators decrypt a private
  encrypted canary copy in their own account.

Still needed for full ownership:

- A personal SOPS key and active fingerprint; then `updatekeys` and canary.
- Azure `GLASSLAB_PP`: Network Contributor and a VM admin key.
- Google Cloud project/OAuth client ownership for the ROBOJAN portal/Roz.
- Discord application/server admin.
- Verification of GHCR package administration and CCNY IT console/iDRAC
  contacts.

## Access matrix

| Boundary | Current holder / path | Successor action |
| --- | --- | --- |
| GitHub org `ccny-glasslab` | Tyler (`OffensiveGeneric`); `mdogy` is also a direct repo admin. Org owners/teams need verification with an org owner. | Add successor as org owner or repo admin after review; verify branch protection and Actions. |
| GitHub repos | `glasslab-cluster-config`, `robojan`, and the other org repos | Add successor as admin/collaborator; transfer or re-home GHCR packages (#600, #615). |
| GHCR | Org packages plus some historical personal-account images/pull paths | Transfer package ownership to the org; rotate pull credentials; remove personal dependence. |
| Gateway Unix | Personal account in `ansible/group_vars/identity_hosts.yml`; current admins include `gr66ss-glasslab` and `mgrossberg` | Add successor with `lab_contributor`; verify `ssh.glasslab.org` key-only login. |
| Provisioner Unix | Same ledger; personal account with `infrastructure_admin`; canonical checkout `/home/glasslab/cluster-config` | Add successor as `infrastructure_admin`; avoid `container_builder` unless image builds require the root-equivalent Docker group. |
| Kubernetes admin | `/home/glasslab/.kube/config` on the provisioner; node automation key `/home/glasslab/.ssh/id_ed25519` | Grant through the personal `kubernetes_observer` role first, then administrative access after shadowing. |
| Node console / iDRAC | Not recorded in the repository by design | Obtain through CCNY lab/IT through an authenticated channel. Node05 and archimedes currently need it. |
| SOPS | Vault `/home/glasslab/.local/share/glasslab-secrets` (`0700`/`0600`, no ACLs); active operator `gr66ss-glasslab` fingerprint `C05392E7…`; offline recovery `A511E195…`; `denic`/`tristanc`/`mgrossberg` pending | Successor creates a key, publishes only the fingerprint, becomes an active recipient, passes the canary from a private encrypted copy, then Tyler is removed with `updatekeys`. |
| SOPS backups | `/home/glasslab/glasslab-secret-backups` (encrypted archive + checksum) | Verify the newest pair and pull an off-host copy before any recipient change. |
| Discord | Application/guild/channel IDs in the orchestrator ConfigMap; bot/webhook/operator tokens in the `glasslab-research-orchestrator` Secret | Transfer Discord app/server ownership; rotate the bot token and update the Secret through the SOPS/secret boundary. |
| Google OAuth | Portal/Roz client ID and secret in `robojan-portal` and `robojan-roz` Secrets | Transfer the Google Cloud project/OAuth client ownership; rotate the client secret; keep the redirect URI and domain whitelist. |
| Azure edge | Subscription `GLASSLAB_PP`; VM `20.55.75.236`; VM login currently `tylerk`; tunnel key root-only on the gateway | Request Network Contributor and a second VM admin key; transfer VM ownership; do not copy the tunnel private key into Git. |
| DNS/TLS | `glasslab.org`/`robojan.glasslab.org` via Squarespace; certificates on the gateway | Add a second DNS manager; verify the edge relay and certificate renewal. |
| Identity ledger | `ansible/group_vars/identity_hosts.yml`; current users `gr66ss-glasslab`, `denic`, `tristanc`, `shradhagodse`, `mgrossberg`, `sahafkhan` | Add the successor with only required targets/roles; use `manage-identities.sh check`, review, apply. |
| Break-glass | Console/iDRAC; offline SOPS recovery key; shared `glasslab` account is legacy and not an SSH path | Confirm custodian and recovery drill with CCNY IT; never re-enable password/root SSH. |

## Secret locations (names only)

Kubernetes Secret names in `glasslab-v2` include:

- `glasslab-v2-postgres`, `glasslab-v2-minio`
- `glasslab-research-orchestrator` (Discord bot/webhook, operator token, link
  signing, Postgres DSN, OpenCode key)
- `glasslab-workflow-api`, `glasslab-workflow-api-minio`
- `glasslab-v2-workflow-api`, `glasslab-workflow-api-research-orchestrator`,
  `glasslab-workflow-api-schedule-worker`
- `glasslab-agent-internal-token`, `glasslab-ghcr-pull`,
  `glasslab-opencode-auth`

`robojan` Secrets:

- `robojan-bob` (`BOB_DATABASE_URL`, `BOB_S3_ACCESS_KEY`,
  `BOB_S3_SECRET_KEY`, `BOB_API_TOKENS`)
- `robojan-portal` (Bob token, session key, Google client ID/secret, allowlist)
- `robojan-roz` (DB URL, Bob token, Google client ID/secret, allowlist)
- `glasslab-ghcr-pull`

The SOPS vault inventory currently covers the ROBOJAN Secrets, the GHCR pull
Secret copy, and a canary. Core Glasslab Secrets are still cluster/local
material; closing that gap is part of the successor's security work.

## Transfer sequence

### 1. Before access changes

- Take a fresh SOPS backup and a fresh data backup/restore check.
- Record live image tags and `kubectl get nodes,pods` from the provisioner.
- Confirm the successor has read `HANDOFF.md`, `AGENTS.md`,
  `docs/identity-management.md`, and the secret/DR docs.
- Do not email private keys or paste tokens into chat. Public keys and
  fingerprints only.

### 2. Grant and verify

- Add the successor's public SSH key to the identity ledger; run
  `./scripts/manage-identities.sh check`, review, then `apply`.
- Verify `ssh.glasslab.org` (not the old `glasslab.org` SSH assumption) and
  `ssh glasslab-provisioner 'id'` with key-only authentication.
- Add the successor's SOPS key:
  1. `./scripts/new-sops-recipient.sh "Successor Name <address>"`.
  2. Send only the 40-hex fingerprint to Tyler through an authenticated
     channel; compare the last eight characters out loud.
  3. Add it to `config/sops-recipients.yaml` as active, update `.sops.yaml`
     through review, and run `./scripts/glasslab-secret updatekeys`.
  4. Have the successor decrypt the canary; record pass/fail only.
- Transfer GitHub admin/package ownership, Azure Network Contributor/VM key,
  DNS manager, Google project ownership, and Discord app admin.
- Keep Tyler's access during a shadow period.

### 3. Shadow the actual work

The successor should personally perform, with Tyler reviewing:

- one `./scripts/check-before-push.sh` and PR review/merge;
- one deployment/rollout from the canonical provisioner checkout;
- one identity `check`/`apply` (a no-op or Sahaf verification);
- one ROBOJAN backup and scratch restore;
- one SOPS canary/apply;
- one read-only incident triage (node05 is a live case).

### 4. Remove Tyler and rotate

- Set Tyler's ledger entry to `state: disabled`; do not delete it. Run the
  identity playbook and verify the account/key is gone.
- Remove Tyler from GitHub org/repo admin and GHCR package ownership.
- Remove Tyler's SOPS fingerprint from `config/sops-recipients.yaml`, update
  `.sops.yaml`, run `updatekeys`, and re-run the canary with the remaining
  recipients.
- Rotate every shared credential Tyler held: GHCR/pull token, Discord bot
  token/webhook, Google OAuth client secret, Azure VM key/tunnel key, DNS
  access, and any operator API token. Revoke old sessions/tokens at the
  service.
- Keep the offline recovery key offline and with its custodian; do not put it
  on an online host.

### 5. Final verification

- Successor can log in key-only to gateway and provisioner.
- Successor can run `kubectl` and read the expected namespaces.
- Successor can decrypt the SOPS canary and apply a disposable Secret.
- Successor can restore the latest ROBOJAN backup into a scratch database.
- A second enrolled operator (not Tyler) can also pass the SOPS canary.
- The old account is disabled, old tokens fail, and the ledger/ownership docs
  name the new owner.

## Current handoff priorities

1. **SOPS second operator.** The bus factor is one. Do this before any other
   credential rotation.
2. **ROBOJAN placement follow-up.** #833 raised the `glasslab-v2` quota and
   switched the spread to preferred; Bob and Roz currently share node04.
   Consider an app-only label plus a required spread if that co-location is
   unacceptable.
3. **#822** Sahaf RBAC is live but unmerged; merge it.
4. **#800** close after Sahaf's key-only login; robojan invite is accepted.
5. **#831** node05 needs console/iDRAC; **#832** Postgres/MinIO relocation.
6. **#614/#600/#615/#599/#601/#602/#598** security queue.
7. Mac model-host firewall: run
   `sudo ./scripts/macos/install-robojan-model-firewall.sh` on `.8` and `.14`.

## Contacts and bus factor

- **Second Glasslab infrastructure admin**: `mgrossberg` in the identity
  ledger.
- **Azure subscription `GLASSLAB_PP` / edge VM**: Curtis Rias; request Network
  Contributor and a second VM admin key. DNS is managed at Squarespace by Mike;
  request a second manager.
- **CCNY IT / console / iDRAC**: use the current authenticated IT channel; the
  repository intentionally does not record console/iDRAC credentials.
- **GitHub org owner**: verify with the org owner. `mdogy` is a direct repo
  admin; Tyler is the other direct admin at this handoff.
- **ROBOJAN application owner**: the `ccny-glasslab/robojan` repository
  maintainers; the operations owner still owns its cluster deployment and
  shared-service boundary.

## Do not

- Do not put passwords, private keys, tokens, decrypted SOPS documents, or
  kubeconfigs in Git, issues, PRs, chat, screenshots, or logs.
- Do not use the legacy shared `glasslab` Unix account as a normal login.
- Do not re-enable password or root SSH to recover a host; use console/iDRAC.
- Do not remove Tyler's SOPS recipient until the successor and a second
  operator can pass the canary and the off-host backup is verified.
- Do not apply the stale canonical `main` checkout over live `testing` state
  without a reviewed promotion and reconciliation.
