#!/usr/bin/env bash
# Full update: pull repo -> refresh skills from upstream -> commit+push.
# Installing onto the machine is a separate step (pipelines/install.sh).

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

case "${1:-}" in
  -h|--help) sed -n '2,4p' "$0"; exit 0 ;;
  "") ;;
  *) die "unknown argument: $1" ;;
esac

log "== pull"
"$ROOT/pipelines/pull.sh"

log "== fetch skills from upstream"
"$ROOT/pipelines/fetch-skills.sh"

log "== publish"
"$ROOT/pipelines/publish.sh"

# Plugins stay pinned to fixed versions; updates happen explicitly here.
log "== plugin update"
if command -v opencode >/dev/null 2>&1; then
  opencode plugin update
elif [ -x "$HOME/.opencode/bin/opencode" ]; then
  "$HOME/.opencode/bin/opencode" plugin update
else
  warn "opencode not found; skipping plugin update"
fi

log "== doctor"
"$ROOT/scripts/doctor.sh" || true

log "repo updated. Run pipelines/install.sh --apply to apply it to this machine."
