#!/usr/bin/env bash
# Verify repo wiring: manifests parse, vendored skills match the lock,
# and any applied symlinks point inside this repo.

source "$(dirname "${BASH_SOURCE[0]}")/../pipelines/lib/common.sh"

need jq
problems=0
note() { printf '  %s\n' "$*"; }
warn() { printf '  WARN: %s\n' "$*"; }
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

if [ -n "${OPENCODE_API_KEY:-}" ]; then
  log "subscription"
  usage_url="https://opencode.ai/inference/go/v1/usage"
  if command -v curl >/dev/null 2>&1; then
    resp="$(curl -sS -m 15 -w $'\n%{http_code}' \
      -H "Authorization: Bearer $OPENCODE_API_KEY" "$usage_url" 2>/dev/null || true)"
    http="${resp##*$'\n'}"
    body="${resp%$'\n'*}"
    if [ "$http" = "401" ] || [ "$http" = "403" ]; then
      bad "subscription: HTTP $http (bad key or no subscription)"
    elif [ "$http" != "200" ]; then
      bad "subscription: usage endpoint HTTP ${http:-error}"
    elif ! jq -e '.usage | type == "object"' >/dev/null 2>&1 <<<"$body"; then
      bad "subscription: unexpected response from usage endpoint"
    else
      for w in rolling weekly monthly; do
        line="$(jq -r --arg w "$w" '
          .usage[$w] // empty |
          [ (.percent // 0 | tostring),
            ((.resetsAt // "") | if length >= 16 then .[0:16] + "Z" else . end),
            (.status // "") ] | @tsv' <<<"$body")"
        if [ -z "$line" ]; then
          warn "$w: missing from usage response"
          continue
        fi
        IFS=$'\t' read -r pct resets status <<<"$line"
        note "$w ${pct}% (resets ${resets})"
        if [ "$status" = "rate-limited" ]; then
          warn "$w: rate-limited"
        elif [ -n "$status" ] && [ "$status" != "ok" ]; then
          warn "$w: status $status"
        fi
      done
    fi
  else
    warn "subscription: curl not available"
  fi
fi

log "global instructions"
shared_agents="$ROOT/shared/AGENTS.md"
for link in \
  "$HOME/.config/opencode/AGENTS.md" \
  "$HOME/.pi/agent/AGENTS.md" \
  "$HOME/.claude/CLAUDE.md"; do
  resolved="$(readlink -m "$link" 2>/dev/null || true)"
  if [ "$resolved" = "$shared_agents" ]; then
    if [ -f "$shared_agents" ]; then
      note "$link -> shared/AGENTS.md"
    else
      warn "$link: resolves to shared/AGENTS.md (missing in repo)"
    fi
  elif [ ! -e "$link" ] && [ ! -L "$link" ]; then
    warn "$link: missing"
  else
    bad "$link points to ${resolved:-nowhere} (expected shared/AGENTS.md)"
  fi
done

log "skills outside repo"
for sdir in \
  "$HOME/.config/opencode/skills" \
  "$HOME/.pi/agent/skills" \
  "$HOME/.claude/skills"; do
  [ -d "$sdir" ] || continue
  outside=()
  for entry in "$sdir"/*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    resolved="$(readlink -f "$entry" 2>/dev/null || true)"
    case "$resolved" in
      "$SKILLS_DIR"/*) ;;
      *) outside+=("$(basename "$entry")${resolved:+ -> $resolved}") ;;
    esac
  done
  if [ "${#outside[@]}" -gt 0 ]; then
    warn "${#outside[@]} entry(ies) in $sdir do not resolve into repo skills/"
    for e in "${outside[@]}"; do
      printf '    %s\n' "$e"
    done
  else
    note "$sdir: all entries inside repo skills/"
  fi
done

log "claude code"
if command -v claude >/dev/null 2>&1; then
  ver="$(claude --version 2>/dev/null | head -1 || true)"
  if [ -n "$ver" ]; then
    note "claude $ver"
  else
    bad "claude --version failed"
  fi
else
  bad "claude not found on PATH"
fi
claude_settings="$HOME/.claude/settings.json"
if [ -L "$claude_settings" ]; then
  resolved="$(readlink -m "$claude_settings" 2>/dev/null || true)"
  case "$resolved" in
    "$ROOT"/*) note "$claude_settings -> ${resolved#"$ROOT"/}" ;;
    *) warn "$claude_settings is a symlink outside repo: $resolved" ;;
  esac
else
  warn "claude settings symlink missing ($claude_settings)"
fi

if [ "$problems" -eq 0 ]; then
  log "doctor: OK"
else
  log "doctor: $problems problem(s)"
  exit 1
fi
