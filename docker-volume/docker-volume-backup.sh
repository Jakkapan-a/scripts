#!/usr/bin/env bash
set -euo pipefail

# Usage:
#   ./docker-volume-backup.sh export <volume> <out-dir> [--no-compress]
#   ./docker-volume-backup.sh import <volume> <archive.tar[.gz]> [--chown uid:gid]
#
# Examples:
#   ./docker-volume-backup.sh export my_pgdata /backups
#   ./docker-volume-backup.sh import my_pgdata /backups/my_pgdata-2025-09-06_02-30.tar.gz --chown 999:999

MODE="${1:-}"
VOLUME="${2:-}"
TARGET="${3:-}"
SHIFT=3

if [[ -z "$MODE" || -z "$VOLUME" || -z "$TARGET" ]]; then
  echo "Usage:"
  echo "  $0 export <volume> <out-dir> [--no-compress]"
  echo "  $0 import <volume> <archive.tar[.gz]> [--chown uid:gid]"
  exit 1
fi

command -v docker >/dev/null 2>&1 || { echo "docker command not found"; exit 1; }

function ensure_volume() {
  local vol="$1"
  if ! docker volume ls --format '{{.Name}}' | grep -qx "$vol"; then
    docker volume create "$vol" >/dev/null
  fi
}

case "$MODE" in
  export)
    COMPRESS=1
    if [[ "${4:-}" == "--no-compress" ]]; then COMPRESS=0; fi

    if [[ ! -d "$TARGET" ]]; then
      mkdir -p "$TARGET"
    fi
    STAMP=$(date +"%Y-%m-%d_%H-%M")
    BASENAME="${VOLUME}-${STAMP}"
    if [[ "$COMPRESS" -eq 1 ]]; then
      OUTFILE="${TARGET%/}/${BASENAME}.tar.gz"
      echo "🟦 Exporting volume '$VOLUME' → $OUTFILE"
      docker run --rm -v "${VOLUME}:/volume" -v "${TARGET}:/backup" busybox \
        sh -c "cd /volume && tar czf /backup/${BASENAME}.tar.gz ."
    else
      OUTFILE="${TARGET%/}/${BASENAME}.tar"
      echo "🟦 Exporting volume '$VOLUME' → $OUTFILE"
      docker run --rm -v "${VOLUME}:/volume" -v "${TARGET}:/backup" busybox \
        sh -c "cd /volume && tar cf /backup/${BASENAME}.tar ."
    fi
    echo "Done: $OUTFILE"
    ;;

  import)
    ARCHIVE="$TARGET"
    if [[ ! -f "$ARCHIVE" ]]; then
      echo "archive not found: $ARCHIVE"
      exit 1
    fi

    CHOWN_VAL=""
    if [[ "${4:-}" == "--chown" ]]; then
      CHOWN_VAL="${5:-}"
      if [[ -z "$CHOWN_VAL" ]]; then
        echo "--chown requires 'uid:gid'"
        exit 1
      fi
    fi

    ensure_volume "$VOLUME"
    DIRNAME=$(dirname "$ARCHIVE")
    FILENAME=$(basename "$ARCHIVE")

    echo "Importing $FILENAME → volume '$VOLUME'"
    if [[ "$FILENAME" == *.tar.gz ]]; then
      docker run --rm -v "${VOLUME}:/volume" -v "${DIRNAME}:/backup" busybox \
        sh -c "tar xzf /backup/${FILENAME} -C /volume"
    elif [[ "$FILENAME" == *.tar ]]; then
      docker run --rm -v "${VOLUME}:/volume" -v "${DIRNAME}:/backup" busybox \
        sh -c "tar xf /backup/${FILENAME} -C /volume"
    else
      echo "archive must be .tar or .tar.gz"
      exit 1
    fi

    if [[ -n "$CHOWN_VAL" ]]; then
      echo "🟦 Applying chown -R ${CHOWN_VAL} /volume"
      docker run --rm -v "${VOLUME}:/volume" busybox sh -c "chown -R ${CHOWN_VAL} /volume"
    fi

    echo "Done (import) → volume '$VOLUME'"
    ;;

  *)
    echo "Unknown mode: $MODE (use 'export' or 'import')"
    exit 1
    ;;
esac
