#!/usr/bin/env bash
# Grandfather-father-son pruning for a folder of dated backup files.
#   keep every file  <= DAILY_DAYS old            (default 30)
#   keep the earliest file of each month <= MONTHLY_DAYS old (default 365)
#   keep the earliest file of each year, forever
# The date comes from the file name (YYYYMMDD or YYYY_MM_DD / YYYY-MM-DD); files without one
# are never touched. Dry run unless --apply is given.
#
# usage: gfs-prune.sh [--apply] <dir> [glob]      e.g. gfs-prune.sh --apply ~/backups/trilium '*.tar'
set -euo pipefail
APPLY=0; [ "${1:-}" = "--apply" ] && { APPLY=1; shift; }
DIR=${1:?usage: gfs-prune.sh [--apply] <dir> [glob]}; GLOB=${2:-*}
DAILY_DAYS=${DAILY_DAYS:-30}; MONTHLY_DAYS=${MONTHLY_DAYS:-365}
today=$(date -u +%s)

mapfile -t rows < <(
  find "$DIR" -maxdepth 1 -type f -name "$GLOB" -printf '%f\n' |
  sed -nE 's/^(.*[^0-9]|)((20[0-9]{2})[-_]?([01][0-9])[-_]?([0-3][0-9]))([^0-9].*|)$/\3-\4-\5 \0/p' |
  sort
)
declare -A seen_month seen_year
keep=0; del=0; freed=0
for row in "${rows[@]}"; do
  d=${row%% *}; f=${row#* }
  age=$(( (today - $(date -u -d "$d" +%s)) / 86400 ))
  m=${d:0:7}; y=${d:0:4}
  if [ "$age" -le "$DAILY_DAYS" ]; then why="daily"
  elif [ "$age" -le "$MONTHLY_DAYS" ] && [ -z "${seen_month[$m]:-}" ]; then why="monthly"; seen_month[$m]=1
  elif [ "$age" -gt "$MONTHLY_DAYS" ] && [ -z "${seen_year[$y]:-}" ]; then why="yearly"; seen_year[$y]=1
  else why=""; fi
  if [ -n "$why" ]; then keep=$((keep+1)); [ "${VERBOSE:-0}" = 1 ] && echo "keep ($why) $f"
  else
    sz=$(stat -c %s "$DIR/$f"); freed=$((freed+sz)); del=$((del+1))
    if [ "$APPLY" = 1 ]; then rm -f -- "$DIR/$f"; echo "deleted $f"; else [ "${VERBOSE:-0}" = 1 ] && echo "would delete $f"; fi
  fi
done
echo "$(date -u +%FT%TZ) $DIR: kept=$keep $( [ "$APPLY" = 1 ] && echo deleted || echo would_delete )=$del freed=$(numfmt --to=iec "$freed")$( [ "$APPLY" = 1 ] || echo ' (dry run)')"
