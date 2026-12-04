#!/usr/bin/env bash
# Adds the Longhorn volumes behind these PVCs to the backup-daily recurring job group.
set -euo pipefail
for pvc in gitlab/repo-data-gitlab-gitaly-0 trilium/pvc-trilium excalidraw/excalidraw-redis vaultwarden/vaultwarden-data-vaultwarden-0; do
  vol=$(kubectl -n "${pvc%/*}" get pvc "${pvc#*/}" -o jsonpath='{.spec.volumeName}')
  kubectl -n longhorn-system label volumes.longhorn.io "$vol" recurring-job-group.longhorn.io/backup-daily=enabled --overwrite
done
