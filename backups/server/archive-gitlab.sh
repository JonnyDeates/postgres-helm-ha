#!/usr/bin/env bash
# Keep long-term GitLab backups on the backup server.
# GitLab's backup-utility keeps only the newest 14 tars in MinIO, and the nightly rclone job mirrors
# that bucket to ~/backups/minio/gitlab-backups. This hard-links each completed tar into
# ~/backups/gitlab (no extra disk space; same filesystem), so it survives after it rotates out of
# MinIO, and then applies the GFS retention (daily 30 / monthly 12 / yearly forever).
set -euo pipefail
SRC=${SRC:-$HOME/backups/minio/gitlab-backups}
DST=${DST:-$HOME/backups/gitlab}
mkdir -p "$DST"
linked=0
for f in "$SRC"/*_gitlab_backup.tar; do
  [ -e "$f" ] || continue                    # no matches
  b=$(basename "$f")
  [ -e "$DST/$b" ] && continue
  ln "$f" "$DST/$b" && linked=$((linked+1))
done
echo "$(date -u +%FT%TZ) archive-gitlab: linked $linked new tar(s) into $DST"
"$(dirname "$0")/gfs-prune.sh" ${APPLY:+--apply} "$DST" '*_gitlab_backup.tar'
