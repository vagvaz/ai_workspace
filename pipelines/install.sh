#!/usr/bin/env bash
# Install the current repo state onto this machine.
#   1. link tool configs declared in tools/<name>/tool.json (.sync[])
#   2. link vendored skills declared by each tool's .skills block
# Dry-run by default; pass --apply to make changes.
# --tool NAME restricts installers and linking to NAME (repeatable; also --tool=NAME).
# No --tool flags: every tool directory.
# Existing non-symlink targets are backed up as <target>.bak.<timestamp>.

# shellcheck disable=SC1091  # lib path is derived at runtime
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

APPLY=0
TOOL_FILTER=()
while [ $# -gt 0 ]; do
  case "$1" in
    --apply) APPLY=1 ;;
    --tool)
      [ -n "${2:-}" ] || die "--tool needs a tool name"
      TOOL_FILTER+=("$2")
      shift
      ;;
    --tool=*)
      [ -n "${1#--tool=}" ] || die "--tool needs a tool name"
      TOOL_FILTER+=("${1#--tool=}")
      ;;
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
    *) die "unknown argument: $1 (use --apply or --tool NAME)" ;;
  esac
  shift
done

need jq

# Validate an explicit selection up front so a typo never half-applies.
if [ "${#TOOL_FILTER[@]}" -gt 0 ]; then
  valid_tools="$(tool_names | tr '\n' ' ')"
  for t in "${TOOL_FILTER[@]}"; do
    case " $valid_tools " in
      *" $t "*) ;;
      *) die "unknown tool: $t (valid: ${valid_tools% })" ;;
    esac
  done
fi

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
  if [ "${#TOOL_FILTER[@]}" -gt 0 ]; then
    selected=0
    for t in "${TOOL_FILTER[@]}"; do
      if [ "$t" = "$name" ]; then
        selected=1
        break
      fi
    done
    [ "$selected" -eq 1 ] || continue
  fi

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
