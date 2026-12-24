# Backup server (jons-ubuntu-server, 192.168.25.60) — cluster backup retention

Scripts live in `~/bin` on the server and run from the `jons-ubuntu-server` user's crontab
(times are America/Chicago). Logs go to `~/backups/logs/`.

| Folder on server | Written by | Retention |
|:--|:--|:--|
| `~/backups/trilium/` | Trilium chart CronJob (02:00 UTC) | `gfs-prune.sh` 23:45 |
| `~/backups/postgresql/` | `postgres-logical-dump` CronJob (02:30 UTC) | `gfs-prune.sh` 23:50 |
| `~/backups/gitlab/` | `archive-gitlab.sh` hard-links tars from the MinIO copy | `archive-gitlab.sh` 23:30 |
| `~/backups/minio/` | `minio-remote-backup` CronJob (03:00 UTC) | mirror; changed/deleted files kept 30 days in `minio-versions/` |
| Garage (`~/garage`) | Longhorn backups, RKE2 etcd snapshots | Longhorn jobs (30/12/10), etcd retention 28 |

GFS rule (`gfs-prune.sh`): every file ≤ 30 days, the earliest file of each month ≤ 365 days, the earliest
file of each year forever. Dry run unless `--apply`.

SSH keys: the cluster's two keys in `~/.ssh/authorized_keys` run `backup-sftp.sh` as a forced command. It
allows SFTP only, from the node subnets, in a sandbox where every other folder is hidden:
`minio minio-versions trilium` for the shared MinIO/Trilium key, `postgresql` for the dump key. A job that
needs another folder must have it added to that line. The keys can still delete files in their own folders.

Crontab entries:
```
30 23 * * * APPLY=1 $HOME/bin/archive-gitlab.sh >> $HOME/backups/logs/gfs-gitlab.log 2>&1
45 23 * * * $HOME/bin/gfs-prune.sh --apply $HOME/backups/trilium "trilium-backup-*.tar" >> $HOME/backups/logs/gfs-trilium.log 2>&1
50 23 * * * $HOME/bin/gfs-prune.sh --apply $HOME/backups/postgresql "pg_dumpall-*.sql.gz" >> $HOME/backups/logs/gfs-postgresql.log 2>&1
```

Restore a logical dump: `zcat pg_dumpall-<ts>.sql.gz | psql -U postgres -d postgres` into an empty
cluster (roles are created without passwords; set them afterwards).
