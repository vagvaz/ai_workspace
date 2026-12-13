#!/usr/bin/env bash
# Install or update the OpenCode CLI (v2 line) into ~/.opencode/bin.
#   pipelines/install-opencode.sh [--check] [--force] [--version X]
#
# --check   report installed vs latest and exit, change nothing
# --force   reinstall even if versions match
# default    install the latest @opencode/cli release

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

need curl

BIN="$HOME/.opencode/bin/opencode"
INSTALLER="https://opencode.ai/v2/install"
CHECK=0
FORCE=0
WANT=""

while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1 ;;
    --force) FORCE=1 ;;
    --version) [ -n "${2:-}" ] || die "--version needs a value"; WANT="${2#v}"; shift ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
  shift
done

installed_version() {
  [ -x "$BIN" ] || return 0
  "$BIN" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+[^ ]*' | head -1
}

latest_version() {
  command -v npm >/dev/null 2>&1 || return 0
  npm view @opencode/cli version 2>/dev/null | tail -1
}

have="$(installed_version)"
[ -n "$WANT" ] || WANT="$(latest_version)"

log "opencode"
info "installed: ${have:-none} ($BIN)"
info "target:    ${WANT:-latest (resolved by installer)}"

if [ -n "$have" ] && { [ -z "$WANT" ] || [ "$have" = "$WANT" ]; }; then
  info "already up to date"
  [ "$FORCE" -eq 0 ] && exit 0
fi

if [ "$CHECK" -eq 1 ]; then
  log "update available: ${have:-none} -> ${WANT:-latest}"
  exit 0
fi

TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
curl -fsSL "$INSTALLER" -o "$TMP" || die "cannot download installer"

args=(--no-modify-path)
[ -n "$WANT" ] && args+=(--version "$WANT")
bash "$TMP" "${args[@]}"

new="$(installed_version)"
[ -n "$new" ] || die "install finished but $BIN is not runnable"
log "installed opencode $new"
# tolerate PATH entries with a trailing slash
case ":$PATH:" in
  *":$HOME/.opencode/bin:"*|*":$HOME/.opencode/bin/:"*) ;;
  *) warn "add $HOME/.opencode/bin to PATH" ;;
esac
