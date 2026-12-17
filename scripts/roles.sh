#!/usr/bin/env bash
# Role table: one source of truth (shared/roles.json) driving opencode and pi.
#
#   roles.sh check   compare opencode presets.custom.<role>.model vs pi
#                    profiles/online.json agentOverrides.<role>.model and
#                    verify every model id exists in `opencode models`.
#   roles.sh apply   rewrite role model/level fields in both tools from
#                    shared/roles.json via jq, leaving all other keys intact.
#
# Hot-reload note: both targets are symlinks into this repo
# (~/.config/opencode/oh-my-opencode-slim.json and ~/.pi/agent/settings.json,
# plus ~/.pi/agent/profiles/*), so edits here are live without re-linking;
# opencode and pi pick them up on their next launch/reload.

source "$(dirname "${BASH_SOURCE[0]}")/../pipelines/lib/common.sh"

ROLES_FILE="$ROOT/shared/roles.json"
OPENCODE_FILE="$ROOT/tools/opencode/config/oh-my-opencode-slim.json"
PI_SETTINGS_FILE="$ROOT/tools/pi/config/settings.json"
PI_ONLINE_FILE="$ROOT/tools/pi/config/profiles/online.json"

need jq

[ -f "$ROLES_FILE" ] || die "missing role table: $ROLES_FILE"

apply_one() {
  local file=$1 filter=$2
  [ -f "$file" ] || die "missing config file: $file"
  local tmp
  tmp="$(mktemp "$(dirname "$file")/.roles.XXXXXX")"
  if ! jq --slurpfile roles "$ROLES_FILE" "$filter" "$file" >"$tmp"; then
    rm -f "$tmp"
    die "jq failed rewriting $file"
  fi
  mv "$tmp" "$file"
  info "updated ${file#"$ROOT"/}"
}

cmd_apply() {
  local opencode_filter pi_overrides_filter pi_settings_filter
  opencode_filter='
    reduce ($roles[0].roles | to_entries[]) as $e (.;
      .presets.custom[$e.key].model = ($roles[0].provider + "/" + $e.value.model)
      | .presets.custom[$e.key].variant = $e.value.level
    )'
  pi_overrides_filter='
    .agentOverrides = (
      (.agentOverrides // {})
      | reduce ($roles[0].roles | to_entries[]) as $e (.;
          if has($e.key) then
            .[$e.key] = ((.[$e.key] // {})
              | .model = ($roles[0].provider + "/" + $e.value.model)
              | .thinking = $e.value.level)
          else . end
        )
    )'
  pi_settings_filter='
    .subagents.agentOverrides = (
      (.subagents.agentOverrides // {})
      | reduce ($roles[0].roles | to_entries[]) as $e (.;
          if has($e.key) then
            .[$e.key] = ((.[$e.key] // {})
              | .model = ($roles[0].provider + "/" + $e.value.model)
              | .thinking = $e.value.level)
          else . end
        )
    )'

  log "roles: applying $ROLES_FILE"
  apply_one "$OPENCODE_FILE" "$opencode_filter"
  apply_one "$PI_ONLINE_FILE" "$pi_overrides_filter"
  apply_one "$PI_SETTINGS_FILE" "$pi_settings_filter"
  log "roles: applied"
}

cmd_check() {
  local opencode_models role oc_model oc_variant pi_model pi_thinking want_model want_level
  local failures=0
  opencode_models="$(opencode models 2>/dev/null || true)"

  printf '%-13s %-38s %-38s %s\n' "role" "opencode model" "pi model" "status"
  printf '%-13s %-38s %-38s %s\n' "-------------" "--------------------------------------" \
    "--------------------------------------" "------"

  while IFS= read -r role; do
    [ -n "$role" ] || continue
    oc_model="$(jq -r --arg r "$role" '.presets.custom[$r].model // ""' "$OPENCODE_FILE")"
    oc_variant="$(jq -r --arg r "$role" '.presets.custom[$r].variant // ""' "$OPENCODE_FILE")"
    pi_model="$(jq -r --arg r "$role" '.agentOverrides[$r].model // ""' "$PI_ONLINE_FILE")"
    pi_thinking="$(jq -r --arg r "$role" '.agentOverrides[$r].thinking // ""' "$PI_ONLINE_FILE")"
    want_model="$(jq -r --arg r "$role" '(.provider + "/" + .roles[$r].model) // ""' "$ROLES_FILE")"
    want_level="$(jq -r --arg r "$role" '.roles[$r].level // ""' "$ROLES_FILE")"

    local status="ok"
    local notes=()
    if [ -z "$oc_model" ] || [ -z "$pi_model" ]; then
      status="MISMATCH"
      notes+=("missing model")
    elif [ "$oc_model" != "$pi_model" ]; then
      status="MISMATCH"
      notes+=("models differ")
    fi
    if [ "$oc_model" != "$want_model" ] || [ "$pi_model" != "$want_model" ]; then
      status="MISMATCH"
      notes+=("differs from shared/roles.json ($want_model)")
    fi
    if [ "$oc_variant" != "$want_level" ] || [ "$pi_thinking" != "$want_level" ]; then
      status="MISMATCH"
      notes+=("level differs (opencode=$oc_variant pi=$pi_thinking want=$want_level)")
    fi
    if [ -n "$oc_model" ] && ! printf '%s\n' "$opencode_models" | grep -Fxq "$oc_model"; then
      status="MISMATCH"
      notes+=("opencode model id not in 'opencode models'")
    fi
    if [ -n "$pi_model" ] && ! printf '%s\n' "$opencode_models" | grep -Fxq "$pi_model"; then
      status="MISMATCH"
      notes+=("pi model id not in 'opencode models'")
    fi

    if [ "$status" = "ok" ]; then
      printf '%-13s %-38s %-38s %s\n' "$role" "${oc_model:-<unset>}" "${pi_model:-<unset>}" "ok"
    else
      failures=$((failures + 1))
      printf '%-13s %-38s %-38s %s (%s)\n' "$role" "${oc_model:-<unset>}" "${pi_model:-<unset>}" \
        "$status" "${notes[*]}"
    fi
  done < <(jq -r '.roles | keys_unsorted[]' "$ROLES_FILE")

  if [ "$failures" -gt 0 ]; then
    die "roles check: $failures role(s) out of sync"
  fi
  log "roles check: OK"
}

case "${1:-}" in
  check) cmd_check ;;
  apply) cmd_apply ;;
  -h|--help)
    printf 'usage: %s {check|apply}\n' "$0"
    ;;
  *)
    die "usage: $0 {check|apply}"
    ;;
esac
