#!/usr/bin/env bash
# Refresh vendored skills from upstream, then sync configs into $HOME.
# Sync stays dry-run unless --apply is passed.

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

APPLY=0
case "${1:-}" in
  --apply) APPLY=1 ;;
  -h|--help) sed -n '2,4p' "$0"; exit 0 ;;
  "") ;;
  *) die "unknown argument: $1 (use --apply)" ;;
esac

log "== fetching skills"
"$ROOT/pipelines/fetch-skills.sh"

log "== syncing tools"
if [ "$APPLY" -eq 1 ]; then
  "$ROOT/pipelines/sync.sh" --apply
else
  "$ROOT/pipelines/sync.sh"
fi

log "== doctor"
"$ROOT/scripts/doctor.sh" || true
