#!/usr/bin/env bash
# Install or update the Claude Code CLI into ~/.local/bin.
#   pipelines/install-claude.sh [--check] [--force] [--version X]
#
# --check   report installed vs latest and exit, change nothing
# --force   reinstall even if versions match
# default    update with `claude update` if installed, else run the native installer

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

need curl

BIN="$HOME/.local/bin/claude"
INSTALLER="https://claude.ai/install.sh"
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

find_claude() {
  local c
  c="$(command -v claude 2>/dev/null || true)"
  if [ -z "$c" ] && [ -x "$BIN" ]; then c="$BIN"; fi
  [ -z "$c" ] || printf '%s\n' "$c"
}

installed_version() {
  local c
  c="$(find_claude)"
  [ -n "$c" ] || return 0
  "$c" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+[^ ]*' | head -1 || true
}

latest_version() {
  command -v npm >/dev/null 2>&1 || return 0
  npm view @anthropic-ai/claude-code version 2>/dev/null | tail -1
}

have="$(installed_version)"
[ -n "$WANT" ] || WANT="$(latest_version)"

log "claude"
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

if existing="$(find_claude)" && [ -n "$existing" ]; then
  "$existing" update
else
  TMP="$(mktemp)"
  trap 'rm -f "$TMP"' EXIT
  curl -fsSL "$INSTALLER" -o "$TMP" || die "cannot download installer"
  bash "$TMP"
fi

new="$(installed_version)"
[ -n "$new" ] || die "install finished but $BIN is not runnable"
log "installed claude $new"
# tolerate PATH entries with a trailing slash
case ":$PATH:" in
  *":$HOME/.local/bin:"*|*":$HOME/.local/bin/:"*) ;;
  *) warn "add $HOME/.local/bin to PATH" ;;
esac
