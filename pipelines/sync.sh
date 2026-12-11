#!/usr/bin/env bash
# Sync tool configs from this repo into $HOME.
# Dry-run by default; pass --apply to make changes.
#
# Manifest: tools/<name>/tool.json -> .sync[] entries
# Existing non-symlink targets are backed up as <target>.bak.<timestamp>.

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

APPLY=0
case "${1:-}" in
  --apply) APPLY=1 ;;
  -h|--help) sed -n '2,7p' "$0"; exit 0 ;;
  "") ;;
  *) die "unknown argument: $1 (use --apply)" ;;
esac

need jq

STAMP="$(date +%Y%m%dT%H%M%S)"
changes=0
skipped=0

for name in $(tool_names); do
  manifest="$TOOLS_DIR/$name/tool.json"
  [ -f "$manifest" ] || { warn "$name: no tool.json, skipping"; continue; }

  log "tool: $name"
  count="$(jq '.sync | length' "$manifest")"
  if [ "$count" -eq 0 ]; then
    info "no sync entries"
    continue
  fi

  i=0
  while [ "$i" -lt "$count" ]; do
    from="$(jq -r ".sync[$i].from" "$manifest")"
    to="$(jq -r ".sync[$i].to" "$manifest")"
    mode="$(jq -r ".sync[$i].mode // \"symlink\"" "$manifest")"
    src="$TOOLS_DIR/$name/$from"
    dst="$(expand_path "$to")"

    if [ ! -e "$src" ]; then
      warn "$name: source missing: $from"
      i=$((i + 1))
      continue
    fi

    if [ "$mode" = "copy" ]; then
      info "copy $from -> $dst"
      if [ "$APPLY" -eq 1 ]; then
        mkdir -p "$(dirname "$dst")"
        [ -e "$dst" ] && cp -a "$dst" "$dst.bak.$STAMP"
        cp -a "$src" "$dst"
      fi
      changes=$((changes + 1))
    else
      if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
        info "ok $dst"
        skipped=$((skipped + 1))
      else
        info "link $from -> $dst"
        if [ "$APPLY" -eq 1 ]; then
          mkdir -p "$(dirname "$dst")"
          if [ -e "$dst" ] || [ -L "$dst" ]; then
            [ -L "$dst" ] && rm -f "$dst" || mv "$dst" "$dst.bak.$STAMP"
          fi
          ln -s "$src" "$dst"
        fi
        changes=$((changes + 1))
      fi
    fi
    i=$((i + 1))
  done
done

if [ "$APPLY" -eq 0 ]; then
  log "dry-run: $changes change(s), $skipped already in place. Re-run with --apply."
else
  log "applied: $changes change(s), $skipped already in place."
fi
