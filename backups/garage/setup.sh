#!/usr/bin/env bash
# One-time (and re-runnable) setup of the Garage backup target. Run on the backup server:
#   HOST_IP=192.168.25.60 CAPACITY=1T ./setup.sh
set -euo pipefail
cd "$(dirname "$0")"
export HOST_IP=${HOST_IP:-192.168.25.60}
CAPACITY=${CAPACITY:-1T}   # informational on a single node

if [ ! -f garage.toml ]; then
  umask 077
  sed -e "s|__RPC_SECRET__|$(openssl rand -hex 32)|" \
      -e "s|__ADMIN_TOKEN__|$(openssl rand -base64 32 | tr -d '\n')|" \
      -e "s|__METRICS_TOKEN__|$(openssl rand -base64 32 | tr -d '\n')|" \
      garage.toml.template > garage.toml
  echo "Created garage.toml (secrets generated, mode 600)."
fi
mkdir -p "${GARAGE_META_DIR:-./meta}" "${GARAGE_DATA_DIR:-./data}" caddy-data caddy-config

docker compose up -d

g() { docker compose exec -T garage /garage "$@"; }
echo "Waiting for Garage..."
for _ in $(seq 1 30); do g status >/dev/null 2>&1 && break; sleep 2; done

if ! g layout show 2>/dev/null | grep -q 'dc1'; then
  node=$(g node id -q | cut -d@ -f1)
  g layout assign -z dc1 -c "$CAPACITY" "$node"
  g layout apply --version 1
fi

for b in longhorn-backups etcd-snapshots; do
  g bucket info "$b" >/dev/null 2>&1 || g bucket create "$b"
done
g key info longhorn-backup >/dev/null 2>&1 || g key create longhorn-backup
g key info etcd-backup     >/dev/null 2>&1 || g key create etcd-backup
g bucket allow --read --write --owner longhorn-backups --key longhorn-backup
g bucket allow --read --write --owner etcd-snapshots   --key etcd-backup

echo
echo "Done. S3 endpoint: https://$HOST_IP:3443  (region: garage, path-style)"
echo "CA certificate for clients: $(pwd)/caddy-data/caddy/pki/authorities/local/root.crt"
echo "Show the keys (contains secrets) with:"
echo "  docker compose exec garage /garage key info --show-secret longhorn-backup"
echo "  docker compose exec garage /garage key info --show-secret etcd-backup"
