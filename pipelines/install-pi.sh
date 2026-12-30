#!/usr/bin/env bash
# Install or update the Pi coding agent (pi) via npm.
#   pipelines/install-pi.sh [--check] [--force] [--version X]
#
# --check   report installed vs latest and exit, change nothing
# --force   reinstall even if versions match
# default    install the latest @earendil-works/pi-coding-agent release
#
# Requires Node >= 22: run pipelines/bootstrap-dev-env.sh --apply if missing.
# Manual alternative: https://pi.dev/install.sh (interactive; not used here).

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

PKG="@earendil-works/pi-coding-agent"
MIN_NODE_MAJOR=22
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

# pi may live in its managed dir (~/.pi/agent/bin) or on PATH via npm.
resolve_bin() {
  local b
  for b in "$HOME/.pi/agent/bin/pi" "$(command -v pi 2>/dev/null || true)"; do
    [ -n "$b" ] && [ -x "$b" ] && { printf '%s\n' "$b"; return 0; }
  done
  return 0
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

node_major() {
  command -v node >/dev/null 2>&1 || return 0
  node -v 2>/dev/null | sed 's/^v//' | cut -d. -f1
}

# 0 when node is present and new enough, 1 otherwise; reports why on stderr.
node_ok() {
  local mj
  mj="$(node_major)"
  if [ -z "$mj" ]; then
    printf 'node missing (pi needs Node >= %s); install with:\n  pipelines/bootstrap-dev-env.sh --apply\n' \
      "$MIN_NODE_MAJOR" >&2
    return 1
  fi
  case "$mj" in ''|*[!0-9]*) mj=0 ;; esac
  if [ "$mj" -lt "$MIN_NODE_MAJOR" ]; then
    printf 'node %s too old (pi needs Node >= %s); upgrade with:\n  pipelines/bootstrap-dev-env.sh --apply\n' \
      "$(node -v 2>/dev/null)" "$MIN_NODE_MAJOR" >&2
    return 1
  fi
  return 0
}

have="$(installed_version)"
[ -n "$WANT" ] || WANT="$(latest_version)"

log "pi"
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

node_ok || { warn "pi needs Node >= $MIN_NODE_MAJOR; see pipelines/bootstrap-dev-env.sh --apply"; exit 1; }
need npm

# Prefer npm's global prefix; fall back to a user prefix when it is not
# writable (e.g. system node in /usr on Arch/Debian).
NPM_ARGS=(install -g --ignore-scripts)
prefix="$(npm prefix -g 2>/dev/null || true)"
if [ -n "$prefix" ] && [ ! -w "$prefix" ]; then
  info "npm prefix $prefix is not writable; installing into $HOME/.local"
  NPM_ARGS+=(--prefix "$HOME/.local")
fi
npm "${NPM_ARGS[@]}" "${PKG}@${WANT:-latest}"

BIN="$(resolve_bin)"
[ -n "$BIN" ] || die "install finished but pi is not runnable"
chmod +x "$BIN" 2>/dev/null || true

new="$(installed_version)"
[ -n "$new" ] || die "install finished but $BIN --version reported nothing"
log "installed pi $new"
# tolerate PATH entries with a trailing slash
case ":$PATH:" in
  *":$(dirname "$BIN"):"*|*":$(dirname "$BIN")/:"*) ;;
  *) warn "add $(dirname "$BIN") to PATH" ;;
esac
