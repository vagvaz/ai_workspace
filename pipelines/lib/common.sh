#!/usr/bin/env bash
# Shared helpers for ai_workspace pipelines. Source, do not execute.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TOOLS_DIR="$ROOT/tools"
SKILLS_DIR="$ROOT/skills"
SOURCES_DIR="$ROOT/sources"
LOCK_DIR="$ROOT/lock"

log()  { printf '%s\n' "$*"; }
info() { printf '  %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

need() {
  local bin
  for bin in "$@"; do
    command -v "$bin" >/dev/null 2>&1 || die "missing dependency: $bin"
  done
}

# Expand a leading ~ and make the path absolute-ish without requiring existence.
expand_path() {
  local p=$1
  case "$p" in
    "~") p=$HOME ;;
    "~/"*) p="$HOME/${p#\~/}" ;;
  esac
  printf '%s\n' "$p"
}

# Deterministic hash of a directory's file contents and relative paths.
dir_hash() {
  local dir=$1
  ( cd "$dir" && find . -type f -print0 \
      | sort -z \
      | xargs -0 -r sha256sum \
      | sha256sum \
      | cut -d' ' -f1 )
}

# Iterate tool directory names, skipping the template.
tool_names() {
  local d
  for d in "$TOOLS_DIR"/*/; do
    [ -d "$d" ] || continue
    [ "$(basename "$d")" = "_template" ] && continue
    printf '%s\n' "$(basename "$d")"
  done
}
