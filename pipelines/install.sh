#!/usr/bin/env bash
# Install the current repo state onto this machine.
#   1. link tool configs declared in tools/<name>/tool.json (.sync[])
#   2. link vendored skills declared by each tool's .skills block
# Dry-run by default; pass --apply to make changes.
# Existing non-symlink targets are backed up as <target>.bak.<timestamp>.

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

APPLY=0
case "${1:-}" in
  --apply) APPLY=1 ;;
  -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
  "") ;;
  *) die "unknown argument: $1 (use --apply)" ;;
esac

need jq

STAMP="$(date +%Y%m%dT%H%M%S)"
BACKUP_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/ai_workspace/backups/$STAMP"
changes=0
skipped=0

same_link() { [ -L "$1" ] && [ "$(readlink -f "$1")" = "$(readlink -f "$2")" ]; }

# Backups never live next to the target: a stray SKILL.md in the skills dir
# would be discovered as a duplicate skill.
backup_or_remove() {
  local dst=$1 rel b
  if [ -L "$dst" ]; then
    rm -f "$dst"
    return
  fi
  if [ -e "$dst" ]; then
    case "$dst" in
      "$HOME"/*) rel="${dst#"$HOME"/}" ;;
      *) rel="${dst#/}" ;;
    esac
    b="$BACKUP_DIR/$rel"
    mkdir -p "$(dirname "$b")"
    mv "$dst" "$b"
    info "backup $dst -> $b"
  fi
}


link() {
  local src=$1 dst=$2 label=$3
  if same_link "$dst" "$src"; then
    info "ok $dst"
    skipped=$((skipped + 1))
    return
  fi
  info "link $label -> $dst"
  if [ "$APPLY" -eq 1 ]; then
    mkdir -p "$(dirname "$dst")"
    backup_or_remove "$dst"
    ln -s "$src" "$dst"
  fi
  changes=$((changes + 1))
}

for name in $(tool_names); do
  manifest="$TOOLS_DIR/$name/tool.json"
  [ -f "$manifest" ] || { warn "$name: no tool.json, skipping"; continue; }

  log "tool: $name"

  # --- configs ---------------------------------------------------------
  count="$(jq '.sync | length' "$manifest")"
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
        backup_or_remove "$dst"
        cp -a "$src" "$dst"
      fi
      changes=$((changes + 1))
    else
      link "$src" "$dst" "$from"
    fi
    i=$((i + 1))
  done

  # --- skills ----------------------------------------------------------
  target="$(jq -r '.skills.target // empty' "$manifest")"
  if [ -z "$target" ]; then
    continue
  fi
  skill_dir="$(expand_path "$target")"

  for s in "$SKILLS_DIR"/*/; do
    [ -d "$s" ] || continue
    sk="$(basename "$s")"
    case "$sk" in .*) continue ;; esac

    selected="$(jq -r --arg n "$sk" '
      (((.skills.include // ["*"]) | any(. == "*" or . == $n))
       and (((.skills.exclude // []) | any(. == $n)) | not))' "$manifest")"
    [ "$selected" = "true" ] || continue

    link "$s" "$skill_dir/$sk" "skills/$sk"
  done
done

if [ "$APPLY" -eq 0 ]; then
  log "dry-run: $changes change(s), $skipped already in place. Re-run with --apply."
else
  log "applied: $changes change(s), $skipped already in place."
fi
