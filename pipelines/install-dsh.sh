#!/usr/bin/env bash
# Install or update the DeepSeek Harness CLI (dsh) via npm.
#   pipelines/install-dsh.sh [--check] [--force] [--version X]
#
# --check   report installed vs latest and exit, change nothing
# --force   reinstall even if versions match
# default   install the latest @deepseek-ai/dsh release
#
# DEVELOPER PREVIEW: upstream may ship compatibility-breaking changes.
# Update deliberately, not casually.

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

PKG="@deepseek-ai/dsh"
MIN_NODE_MAJOR=26
MIN_NODE_MINOR=13
CHECK=0
FORCE=0
WANT=""

while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1 ;;
    --force) FORCE=1 ;;
    --version) [ -n "${2:-}" ] || die "--version needs a value"; WANT="${2#v}"; shift ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
  shift
done

resolve_bin() {
  command -v dsh 2>/dev/null || true
}
BIN="$(resolve_bin)"

installed_version() {
  [ -n "$BIN" ] || return 0
  "$BIN" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+[^ ]*' | head -1
}

latest_version() {
  command -v npm >/dev/null 2>&1 || return 0
  npm view "$PKG" version 2>/dev/null | tail -1
}

node_ok() {
  command -v node >/dev/null 2>&1 || {
    printf 'node missing (dsh needs Node >= %s.%s); install with:\n  pipelines/bootstrap-dev-env.sh --apply\n' \
      "$MIN_NODE_MAJOR" "$MIN_NODE_MINOR" >&2
    return 1
  }
  local v maj mi
  v="$(node -v 2>/dev/null | sed 's/^v//')"
  maj="${v%%.*}"; mi="${v#*.}"; mi="${mi%%.*}"
  if [ "$maj" -gt "$MIN_NODE_MAJOR" ] || { [ "$maj" -eq "$MIN_NODE_MAJOR" ] && [ "$mi" -ge "$MIN_NODE_MINOR" ]; }; then
    return 0
  fi
  printf 'node %s too old (dsh needs >= %s.%s); upgrade with:\n  pipelines/bootstrap-dev-env.sh --apply\n' \
    "$v" "$MIN_NODE_MAJOR" "$MIN_NODE_MINOR" >&2
  return 1
}

have="$(installed_version)"
[ -n "$WANT" ] || WANT="$(latest_version)"

log "dsh"
info "installed: ${have:-none} (${BIN:-not found})"
info "target:    ${WANT:-latest (resolved by npm)}"

if [ -n "$have" ] && { [ -z "$WANT" ] || [ "$have" = "$WANT" ]; }; then
  info "already up to date"
  [ "$FORCE" -eq 0 ] && exit 0
fi

if [ "$CHECK" -eq 1 ]; then
  node_ok || { log "cannot install: node requirement not met"; exit 0; }
  log "update available: ${have:-none} -> ${WANT:-latest}"
  exit 0
fi

node_ok || { warn "dsh needs Node >= $MIN_NODE_MAJOR.$MIN_NODE_MINOR; see pipelines/bootstrap-dev-env.sh --apply"; exit 1; }
need npm

# Prefer npm's global prefix; fall back to a user prefix when it is not
# writable (e.g. system node in /usr on Arch/Debian).
NPM_ARGS=(install -g)
prefix="$(npm prefix -g 2>/dev/null || true)"
if [ -n "$prefix" ] && [ ! -w "$prefix" ]; then
  info "npm prefix $prefix is not writable; installing into $HOME/.local"
  NPM_ARGS+=(--prefix "$HOME/.local")
fi
npm "${NPM_ARGS[@]}" "${PKG}@${WANT:-latest}"

BIN="$(resolve_bin)"
[ -n "$BIN" ] || die "install finished but dsh is not runnable"

new="$(installed_version)"
[ -n "$new" ] || die "install finished but $BIN --version reported nothing"
log "installed dsh $new"
# tolerate PATH entries with a trailing slash
case ":$PATH:" in
  *":$(dirname "$BIN"):"*|*":$(dirname "$BIN")/:"*) ;;
  *) warn "add $(dirname "$BIN") to PATH" ;;
esac
