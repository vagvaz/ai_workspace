#!/usr/bin/env bash
# Install or update the T3 Code CLI (t3) into ~/.local/bin.
#   pipelines/install-t3code.sh [--check] [--force]
#
# --check   report installed vs latest and exit, change nothing
# --force   reinstall even if versions match
# default    install the latest t3 release from t3.codes
#
# Also available without this script: npx t3@latest

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

need curl

BIN="$HOME/.local/bin/t3"
INSTALLER="https://t3.codes/install.sh"
CHECK=0
FORCE=0
WANT=""

while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1 ;;
    --force) FORCE=1 ;;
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
  npm view t3 version 2>/dev/null | tail -1
}

have="$(installed_version)"
[ -n "$WANT" ] || WANT="$(latest_version)"

log "t3code"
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
bash "$TMP"

new="$(installed_version)"
[ -n "$new" ] || die "install finished but $BIN is not runnable"
log "installed t3 $new"
# tolerate PATH entries with a trailing slash
case ":$PATH:" in
  *":$HOME/.local/bin:"*|*":$HOME/.local/bin/:"*) ;;
  *) warn "add $HOME/.local/bin to PATH" ;;
esac
