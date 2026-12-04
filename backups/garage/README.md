# Garage S3 backup target (backup server)

Runs on **jons-ubuntu-server (192.168.25.60)** and gives the cluster an S3 endpoint that lives
**outside** the cluster, for:

| Bucket | Key | Used by |
|:--|:--|:--|
| `longhorn-backups` | `longhorn-backup` | Longhorn volume backups (backup target) |
| `etcd-snapshots` | `etcd-backup` | RKE2 etcd snapshots (Rancher cluster config) |

* **Endpoint:** `https://192.168.25.60:3443` (Longhorn) or `https://s3-backup.jonnydeates.com` (port 443;
  Rancher requires a hostname). Region `garage`, path-style. DNS: A record `s3-backup` -> 192.168.25.60 (DNS only).
* **TLS:** Caddy terminates TLS with its own internal CA (`default_sni` = the host IP, because
  clients connect by IP without SNI). Clients must trust
  the root CA (valid 10 years), which is root-owned inside `caddy-data/`; read it with
  `docker compose exec -T caddy cat /data/caddy/pki/authorities/local/root.crt > garage-ca.crt`.
  Connect by the IP above
  (the certificate is issued for that IP).
* **Not exposed:** Garage's S3 (3900) and RPC (3901) ports; the admin API/UI is on `127.0.0.1:3903`.
* **Images:** `dxflrs/garage:v2.5.0`, `caddy:2.11.9-alpine`, both pinned by digest.

## Install
Prerequisites: Docker with the compose plugin, `openssl`, port **3443/tcp** reachable from the
cluster nodes (192.168.50.0/24, 192.168.75.0/24, 192.168.100.0/24).

```bash
# copy this folder to the backup server, then:
HOST_IP=192.168.25.60 CAPACITY=1T ./setup.sh
# optional: put data elsewhere, e.g. GARAGE_DATA_DIR=/srv/garage/data GARAGE_META_DIR=/srv/garage/meta
```
`setup.sh` is safe to re-run. It generates `garage.toml` (secrets, mode 600, git-ignored), starts the
containers, sets the single-node layout and creates both buckets and keys.

Show the keys (secrets, so only on the server):
```bash
docker compose exec garage /garage key info --show-secret longhorn-backup
docker compose exec garage /garage key info --show-secret etcd-backup
```

## Connect Longhorn
```bash
kubectl -n longhorn-system create secret generic longhorn-backup-target \
  --from-literal=AWS_ACCESS_KEY_ID=<longhorn key id> \
  --from-literal=AWS_SECRET_ACCESS_KEY=<longhorn secret> \
  --from-literal=AWS_ENDPOINTS=https://192.168.25.60:3443 \
  --from-literal=AWS_CERT="$(cat garage-ca.crt)"   # no trailing newline (Longhorn rejects it)
```
Backup target URL: `s3://longhorn-backups@garage/`, credential secret `longhorn-backup-target`.
Never put a lifecycle/expiry rule on this bucket; Longhorn manages its own retention.

## Connect RKE2 etcd snapshots (Rancher)
*Cluster Management → home-cluster → Edit Config → etcd → Backup snapshots to S3*:
bucket `etcd-snapshots`, region `garage`, endpoint `s3-backup.jonnydeates.com`, folder `home-cluster`,
the etcd key/secret, and the CA certificate above as *Custom CA*.

## Operations
* Status: `docker compose exec garage /garage status`, `... /garage bucket info longhorn-backups`
* Upgrade: change the image tags/digests in `docker-compose.yml`, `docker compose pull && docker compose up -d`
* The CA private key is in `caddy-data/`; back up this folder (minus `data/`) so the CA survives a rebuild.
