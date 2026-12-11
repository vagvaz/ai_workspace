#!/usr/bin/env bash
# Verify repo wiring: manifests parse, vendored skills match the lock,
# and any applied symlinks point inside this repo.

source "$(dirname "${BASH_SOURCE[0]}")/../pipelines/lib/common.sh"

need jq
problems=0
note() { printf '  %s\n' "$*"; }
bad()  { printf '  FAIL: %s\n' "$*"; problems=$((problems + 1)); }

log "repo: $ROOT"

log "tools"
for name in $(tool_names); do
  manifest="$TOOLS_DIR/$name/tool.json"
  if [ ! -f "$manifest" ]; then
    bad "$name: missing tool.json"
  elif ! jq -e . "$manifest" >/dev/null 2>&1; then
    bad "$name: invalid JSON"
  else
    note "$name: $(jq -r '.sync | length' "$manifest") sync entr(y/ies)"
  fi
done

log "skills"
lock="$LOCK_DIR/skills.lock.json"
if [ ! -f "$lock" ] || ! jq -e . "$lock" >/dev/null 2>&1; then
  bad "lock/skills.lock.json missing or invalid"
else
  while IFS=$'\t' read -r name hash; do
    [ -n "$name" ] || continue
    dest="$SKILLS_DIR/$name"
    if [ ! -d "$dest" ]; then
      bad "$name: locked but not vendored"
    elif [ "$(dir_hash "$dest")" != "$hash" ]; then
      bad "$name: content differs from lock"
    else
      note "$name: ok"
    fi
  done < <(jq -r '.skills | to_entries[] | [.key, .value.hash] | @tsv' "$lock")
fi

log "symlinks"
for name in $(tool_names); do
  manifest="$TOOLS_DIR/$name/tool.json"
  [ -f "$manifest" ] || continue
  while IFS=$'\t' read -r from to; do
    dst="$(expand_path "$to")"
    [ -L "$dst" ] || continue
    target="$(readlink -f "$dst")"
    case "$target" in
      "$ROOT"/*) note "$dst -> ${target#"$ROOT"/}" ;;
      *) bad "$dst points outside repo: $target" ;;
    esac
  done < <(jq -r '.sync[] | [.from, .to] | @tsv' "$manifest")
done

log "skill links"
for name in $(tool_names); do
  manifest="$TOOLS_DIR/$name/tool.json"
  [ -f "$manifest" ] || continue
  target="$(jq -r '.skills.target // empty' "$manifest")"
  [ -n "$target" ] || continue
  tdir="$(expand_path "$target")"
  [ -d "$tdir" ] || continue
  for l in "$tdir"/*; do
    [ -L "$l" ] || continue
    resolved="$(readlink -f "$l")"
    case "$resolved" in
      "$SKILLS_DIR"/*)
        if [ -e "$resolved" ]; then
          note "$l -> ${resolved#"$ROOT"/}"
        else
          bad "$l is a broken link into skills/"
        fi
        ;;
    esac
  done
done

log "plugins"
if "$ROOT/scripts/plugins-status.sh" --offline >/dev/null 2>&1; then
  note "config matches installed plugins"
else
  bad "plugin drift (run scripts/plugins-status.sh for details)"
fi

if [ "$problems" -eq 0 ]; then
  log "doctor: OK"
else
  log "doctor: $problems problem(s)"
  exit 1
fi
