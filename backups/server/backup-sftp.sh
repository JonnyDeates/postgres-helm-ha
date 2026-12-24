#!/bin/bash
# Forced command for the cluster's backup keys in ~/.ssh/authorized_keys.
# SFTP only, in a sandbox that shows ~/backups with every folder that isn't named as an
# argument hidden (empty). Ignores whatever command the client asks for.
#   command="/home/jons-ubuntu-server/bin/backup-sftp.sh minio minio-versions"
# ~/backups is one mount on purpose: rclone moves files from minio to minio-versions, and
# moves between separate mounts fail.
set -eu
shopt -s nullglob dotglob
base=/home/jons-ubuntu-server/backups
[ $# -gt 0 ] || { echo "no folders given" >&2; exit 1; }
for d in "$@"; do
  [[ $d =~ ^[a-z0-9-]+$ && -d $base/$d && ! -L $base/$d ]] || { echo "bad folder: $d" >&2; exit 1; }
done
hide=()
for p in "$base"/*; do
  case " $* " in *" ${p##*/} "*) continue ;; esac
  if [ -L "$p" ]; then continue # leads nowhere inside the sandbox
  elif [ -d "$p" ]; then hide+=(--tmpfs "$p")
  else hide+=(--ro-bind /dev/null "$p"); fi
done
exec /usr/bin/bwrap --unshare-all --die-with-parent --new-session --clearenv \
  --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin \
  --ro-bind /etc/passwd /etc/passwd --ro-bind /etc/group /etc/group \
  --dev /dev --tmpfs /tmp --bind "$base" "$base" "${hide[@]}" --chdir / \
  /usr/lib/openssh/sftp-server
