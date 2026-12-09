# ROBOJAN logical backups

The `robojan-backup` CronJob in `glasslab-v2` backs up ROBOJAN's shared-service
state every day at 03:30 UTC.

It writes to the existing `glasslab-shared-artifacts` NFS volume. Inside the
backup Job the volume is mounted at `/backup`; from the workflow-api mount the
same files appear under `/mnt/artifacts/robojan/`:

```text
/backup/robojan/postgres/<UTC timestamp>/robojan_bob.dump
/backup/robojan/postgres/<UTC timestamp>/robojan_roz.dump
/backup/robojan/minio/<UTC timestamp>/originals/...
/backup/robojan/minio/<UTC timestamp>/thumbnails/...
```

Retention is 14 daily snapshots. The MinIO copy uses the read-only
`robojan-bob-minio` scoped user; it cannot delete the source objects. The
Postgres dump uses the shared Postgres admin Secret because it must read both
ROBOJAN databases.

The Job runs in `glasslab-v2` because that is where the shared NFS PVC and the
Postgres/MinIO credentials live. Its pod label `robojan-backup` is explicitly
admitted by the Postgres and MinIO ingress policies.

## Run one now

```bash
kubectl -n glasslab-v2 create job \
  --from=cronjob/robojan-backup \
  robojan-backup-manual-$(date -u +%Y%m%d%H%M%S)
kubectl -n glasslab-v2 wait --for=condition=complete \
  job/robojan-backup-manual-... --timeout=1800s
kubectl -n glasslab-v2 logs job/robojan-backup-manual-...
```

Verify without secret values:

```bash
kubectl -n glasslab-v2 exec deploy/glasslab-workflow-api -- \
  sh -c 'find /mnt/artifacts/robojan -maxdepth 3 -type f -printf "%p %s bytes\n" | tail -20'
```

A real verification should also restore the newest `robojan_bob.dump` into a
scratch database (never over the live database):

```bash
createdb -h glasslab-postgres -U "$POSTGRES_USER" robojan_bob_restore_test
pg_restore -h glasslab-postgres -U "$POSTGRES_USER" \
  -d robojan_bob_restore_test --no-owner /backup/.../robojan_bob.dump
dropdb -h glasslab-postgres -U "$POSTGRES_USER" robojan_bob_restore_test
```

The MinIO side is a byte-for-byte object copy; restoring it is an operator
decision made with the root MinIO identity and an approved target bucket. Do
not point a restore at `robojan-originals` without a maintenance plan.

## Scope and limits

- This is a logical backup, not a point-in-time recovery or HA design.
- It covers the two ROBOJAN databases and the `robojan-originals` bucket.
- The backup destination shares the NFS server with the research artifacts;
  it is off the node01 local disk but not off-site.
- The backup Job does not call the Kubernetes API and does not mount a service
  account token.
