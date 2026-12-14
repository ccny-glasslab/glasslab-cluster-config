# Operator secret enrollment

How the Glasslab SOPS vault is created, used, and recovered. Values never
appear in this document, in Git, in argv, or in shell history.

## Who

Four operators are recorded: `gr66ss-glasslab`, `denic`, `tristanc`, and
`mgrossberg`. The offline recovery key exists on removable media and is never
used for routine work. Every vault document is encrypted to the active
operators and the recovery key.

## 1. Install the pinned tool

`sops` 3.13.3 is installed on the provisioner at `/usr/local/bin/sops`.
Reinstall and verify with:

```bash
curl -fsSL -o /tmp/sops \
  https://github.com/getsops/sops/releases/download/v3.13.3/sops-v3.13.3.linux.amd64
printf '%s  %s\n' \
  e5bec3346a873ae91d871550f3e698c1aad962aff462a080e40f25fde17fef6b /tmp/sops \
  | sha256sum -c -
sudo install -m 0755 /tmp/sops /usr/local/bin/sops
sops --version
```

Do not install a different version without updating the constant in
`scripts/glasslab_secret.py`; `glasslab-secret doctor` rejects a mismatch.

## 2. Create your key

Run in your own account on the provisioner, so the private key never leaves
your home directory:

```bash
./scripts/new-sops-recipient.sh "Your Name <you@example>"
```

It prints one 40-hex fingerprint. Send **only that fingerprint** to the other
operators through an authenticated channel and compare the last eight
characters out loud. Never send the private key, a key export, or a passphrase.

## 3. Commit the public policy

The policy owner adds every fingerprint to `config/sops-recipients.yaml` (shape
in `sops-recipients.example.yaml`) and writes `.sops.yaml`. An operator who has
not created a key yet is recorded with `state: pending` and no fingerprint;
they are not a document recipient until they enroll. The 2026-11-12 enrollment
has `gr66ss-glasslab` active with the offline recovery key; `denic`,
`tristanc`, and `mgrossberg` are pending:

```yaml
creation_rules:
  - path_regex: '.*\.sops\.yaml$'
    pgp: "<active operator fingerprints>,<offline recovery fingerprint>"
```

Open a PR. `tests/security/test_sops_policy.py` enforces the named
operators, at least one active, real and unique fingerprints for active
operators and recovery, no fingerprint for pending operators, and a rule that
matches every vault document. When a pending operator enrolls, add their
fingerprint, flip `state` to `active`, and run `glasslab-secret updatekeys`.

## 4. Create the vault

On the provisioner, in the `glasslab` account that owns the service state:

```bash
install -d -m 0700 /home/glasslab/.local/share/glasslab-secrets
```

Write `inventory.yaml` (mode `0600`) with one record per document; the shape is
in `docs/glasslab-v2/secrets-and-dr.md`:

```yaml
version: 1
secrets:
  - name: robojan-bob
    relative_path: kubeadm/robojan/robojan-bob.sops.yaml
    target: robojan/robojan-bob
    owner: platform
```

Import every operator's **public** key into the keyring used for encryption:

```bash
gpg --import < operator-public-key.asc   # one per operator, public halves only
```

Keep the live vault directory at `0700` and its files at `0600`. Do not add
ACLs to the live vault: a named-user ACL sets the ACL mask, changes the group
mode bits, and the `doctor`/backup boundary rejects the vault. For the canary,
give each operator a private copy of the encrypted canary document (ciphertext
is not secret), or a restored backup in their own `0700` vault, and decrypt it
in their own account.

## 5. Encrypt a document

`glasslab-secret create` reads a local Secret manifest and writes ciphertext
into the vault; it refuses output that is not encrypted and writes mode `0600`.

```bash
sudo -u glasslab ./scripts/glasslab-secret create robojan-bob \
  --from /path/to/local/robojan-bob.yaml
```

The local manifest is the one described in `kubeadm/robojan/README.md` step 2
(`kubeadm/glasslab-v2/secrets/50-robojan-bob.local.yaml`, mode `0600`,
gitignored). Delete it once the vault holds the encrypted copy and the canary
passes; until then it is the only second copy.

`glasslab-secret edit NAME` opens `sops` for an existing document.
`glasslab-secret apply NAME` decrypts into a private `0700` directory, checks
that the document is a Secret, and pipes it to `kubectl apply -f -`; no value
enters argv.

## 6. Canary and recovery gate

Create a canary document with a random non-secret marker, encrypt it to all
four recipients, and give each online operator a private copy of the encrypted
canary file. They decrypt it in their own account:

```bash
sops --config /home/glasslab/cluster-config/.sops.yaml -d /path/to/canary.sops.yaml
```

Record operator, date, host, fingerprint suffix, and pass/fail only; never the
marker. The live vault stays `0700` and is not made readable to operators. Then
prove the recovery key in an isolated GPG home with a copy of the canary, and
delete the recovery private key from every online keyring. Do not rotate a
shared credential until at least two operators and the recovery key pass.

## 7. Routine operations

```bash
./scripts/glasslab-secret doctor       # sops, gpg, vault modes, inventory, policy
./scripts/glasslab-secret list
./scripts/glasslab-secret apply NAME
./scripts/glasslab-secret updatekeys   # after adding or removing a recipient
./scripts/glasslab-secret backup --output-dir /home/glasslab/glasslab-secret-backups
./scripts/glasslab-secret restore --archive <archive>
```

`glasslab-secret` refuses to run with `xtrace` enabled, refuses paths outside
the vault, rejects group- or world-readable vault material, and never prints a
value except for an explicit `get`.

## 8. ROBOJAN's four secrets

`kubeadm/robojan/10-secret.example.yaml` lists them. Encrypt each under the
vault as `robojan-bob`, `robojan-bob-postgres`, `robojan-bob-minio`, the GHCR
pull secret, and `robojan-portal` (the search portal's session key and Bob
token; update the vault copy after adding the Google OAuth client). The GHCR
pull secret is a copy of `glasslab-v2`'s `glasslab-ghcr-pull`, so it can be
encrypted from a `kubectl get secret` export held only in a private file.

Until this completes, the four secrets exist only in the cluster and in the
local `0600` manifest on the provisioner. That is the gap this procedure
closes.
