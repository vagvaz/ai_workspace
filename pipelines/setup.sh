#!/usr/bin/env bash
# Bring this machine to the latest configuration setup in one command.
#   pipelines/setup.sh [--apply] [--tool NAME]... [--pull]
#
#   (no flags)  report-only plan: show the exact sequence, change nothing
#   --apply     run the sequence for real
#   --tool N    restrict installers and linking to tool N (repeatable)
#               default: every tool directory in tools/
#   --pull      fast-forward the checkout first; skipped with a warning when
#               the working tree is dirty
#
# Apply order: bootstrap-dev-env.sh --apply, each selected tool's installer,
# install.sh --apply, then scripts/doctor.sh. A failing installer is reported
# and remembered, but never stops the remaining tools or the linking step.
#
# Per-tool specialized setup lives in that tool's own pipeline script, named by
# install.command in tools/<name>/tool.json. This script only dispatches what
# the manifests declare; it never hardcodes tool names, so adding a tool stays
# "add a directory", not "edit a pipeline".

# shellcheck disable=SC1091  # lib path is derived at runtime
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

APPLY=0
PULL=0
RESTRICTED=0
REQUESTED=()

usage() {
  awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --apply) APPLY=1 ;;
    --pull)  PULL=1 ;;
    --tool)
      [ -n "${2:-}" ] || die "--tool needs a tool name"
      REQUESTED+=("$2")
      RESTRICTED=1
      shift
      ;;
    --tool=*)
      [ -n "${1#--tool=}" ] || die "--tool needs a tool name"
      REQUESTED+=("${1#--tool=}")
      RESTRICTED=1
      ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown argument: $1 (see --help)" ;;
  esac
  shift
done

cd "$ROOT" || die "cannot enter $ROOT"

# ---------------------------------------------------------------------------
# tool selection: default to every manifest directory, validate explicit names
# ---------------------------------------------------------------------------
if [ "${#REQUESTED[@]}" -eq 0 ]; then
  while IFS= read -r name; do
    REQUESTED+=("$name")
  done < <(tool_names)
fi

TOOLS=()
seen=""
for name in "${REQUESTED[@]}"; do
  case " $seen " in
    *" $name "*) continue ;;
  esac
  if [ ! -d "$TOOLS_DIR/$name" ]; then
    die "unknown tool: $name (valid: $(tool_names | tr '\n' ' ' | sed 's/ *$//'))"
  fi
  seen="$seen $name"
  TOOLS+=("$name")
done

manifest_of() { printf '%s\n' "$TOOLS_DIR/$1/tool.json"; }

# install.sh takes the same explicit selection, so linking narrows with it.
INSTALL_ARGS=()
for name in "${TOOLS[@]}"; do
  INSTALL_ARGS+=(--tool "$name")
done

have_jq() { command -v jq >/dev/null 2>&1; }

# Run a command, echo its output live, and return the command's own status.
# Always call from an `if`/`||` so errexit stays suspended for the body.
run_capture() {
  "$@" 2>&1 | tee "$STEP_OUT"
  return "${PIPESTATUS[0]}"
}

# ---------------------------------------------------------------------------
# report-only plan
# ---------------------------------------------------------------------------
plan() {
  log "setup plan (report only; nothing changes)"
  log "repo: $ROOT"
  log "tools: ${TOOLS[*]}"
  log ""

  if [ "$PULL" -eq 1 ]; then
    log "step 0: update checkout (pipelines/pull.sh)"
    if command -v git >/dev/null 2>&1 \
       && [ -z "$(git -C "$ROOT" status --porcelain 2>/dev/null || true)" ]; then
      info "would fast-forward this checkout from origin"
    else
      info "would skip: working tree dirty (or git missing)"
    fi
    log ""
  fi

  log "step 1: bootstrap dependencies (pipelines/bootstrap-dev-env.sh --check)"
  if bs_out="$("$ROOT/pipelines/bootstrap-dev-env.sh" --check 2>&1)"; then
    :
  else
    warn "bootstrap-dev-env --check reported a problem"
  fi
  if [ -n "$bs_out" ]; then
    printf '%s\n' "$bs_out" | sed 's/^/  /'
  fi
  log ""

  log "step 2: tool installers"
  for name in "${TOOLS[@]}"; do
    manifest="$(manifest_of "$name")"
    if [ ! -f "$manifest" ]; then
      warn "$name: no tool.json, skipping"
      continue
    fi
    if ! have_jq; then
      info "$name: manifest unreadable (jq missing)"
      continue
    fi
    itype="$(jq -r '.install.type // "manual"' "$manifest")"
    icmd="$(jq -r '.install.command // empty' "$manifest")"
    ihint="$(jq -r '.install.hint // empty' "$manifest")"
    if [ "$itype" = "script" ] && [ -n "$icmd" ]; then
      if [ -x "$ROOT/$icmd" ] || [ -f "$ROOT/$icmd" ]; then
        info "$name: $icmd"
      else
        warn "$name: declared installer not found: $icmd"
      fi
    else
      info "$name: no installer script (install.type=$itype${ihint:+ - $ihint})"
    fi
  done
  log ""

  log "step 3: link configs and skills (pipelines/install.sh, dry-run)"
  if have_jq; then
    if links_out="$("$ROOT/pipelines/install.sh" "${INSTALL_ARGS[@]}" 2>&1)"; then
      printf '%s\n' "$links_out" | grep '^WARN:' >&2 || true
      link_summary="$(printf '%s\n' "$links_out" | grep -E '^dry-run:' | tail -1 || true)"
      info "${link_summary:-dry-run summary unavailable}"
    else
      warn "install.sh dry-run failed; link summary unavailable"
    fi
  else
    warn "jq missing: cannot compute the link summary (run bootstrap --apply first)"
  fi
  if [ "$RESTRICTED" -eq 1 ]; then
    info "note: --tool narrows installers and linking to the selected tools"
  fi
  log ""

  log "step 4: verify (scripts/doctor.sh)"
  log ""
  log "plan only: nothing changed. Re-run with --apply to execute."
}

# ---------------------------------------------------------------------------
# apply
# ---------------------------------------------------------------------------
apply() {
  local bs_result link_result doc_result
  local name manifest itype icmd path st link_summary i
  local -a r_name=() r_status=() r_detail=() failed=()

  STEP_OUT="$(mktemp)"
  trap 'rm -f "$STEP_OUT"' EXIT

  log "setup apply"
  log "repo: $ROOT"
  log "tools: ${TOOLS[*]}"
  log ""

  if [ "$PULL" -eq 1 ]; then
    log "== 0/4 update checkout"
    if ! command -v git >/dev/null 2>&1; then
      warn "git missing; skipping pull"
    elif [ -n "$(git -C "$ROOT" status --porcelain 2>/dev/null || true)" ]; then
      warn "working tree is dirty; skipping pull (commit or stash first)"
    elif run_capture "$ROOT/pipelines/pull.sh"; then
      log "checkout up to date"
    else
      warn "pull failed; continuing with the current checkout"
    fi
    log ""
  fi

  log "== 1/4 bootstrap dependencies"
  if run_capture "$ROOT/pipelines/bootstrap-dev-env.sh" --apply; then
    bs_result=ok
  else
    bs_result=failed
    failed+=("bootstrap")
    warn "bootstrap failed; continuing so later steps still report"
  fi
  log ""

  log "== 2/4 tool installers"
  for name in "${TOOLS[@]}"; do
    manifest="$(manifest_of "$name")"
    if [ ! -f "$manifest" ]; then
      warn "$name: no tool.json, skipping"
      r_name+=("$name"); r_status+=(skipped); r_detail+=("no manifest")
      continue
    fi
    if ! have_jq; then
      warn "$name: jq missing, cannot read manifest"
      r_name+=("$name"); r_status+=(skipped); r_detail+=("jq missing")
      continue
    fi
    itype="$(jq -r '.install.type // "manual"' "$manifest")"
    icmd="$(jq -r '.install.command // empty' "$manifest")"
    if [ "$itype" != "script" ] || [ -z "$icmd" ]; then
      info "$name: no installer script (install.type=$itype)"
      r_name+=("$name"); r_status+=(skipped); r_detail+=("$itype")
      continue
    fi
    path="$ROOT/$icmd"
    if [ ! -f "$path" ]; then
      warn "$name: declared installer missing: $icmd"
      r_name+=("$name"); r_status+=(FAILED); r_detail+=("missing $icmd")
      failed+=("$name installer")
      continue
    fi
    log "install $name: $icmd"
    st=0
    if [ -x "$path" ]; then
      run_capture "$path" || st=$?
    else
      run_capture bash "$path" || st=$?
    fi
    r_name+=("$name"); r_detail+=("$icmd")
    if [ "$st" -eq 0 ]; then
      r_status+=(ok)
    else
      r_status+=(FAILED)
      failed+=("$name installer")
      warn "$name: installer failed; continuing with the remaining tools"
    fi
  done
  log ""

  log "== 3/4 link configs and skills"
  if run_capture "$ROOT/pipelines/install.sh" --apply "${INSTALL_ARGS[@]}"; then
    link_result=ok
  else
    link_result=failed
    failed+=("linking")
    warn "install.sh failed"
  fi
  link_summary="$(grep -E '^applied:' "$STEP_OUT" | tail -1 || true)"
  if [ -n "$link_summary" ]; then
    log "  $link_summary"
  fi
  log ""

  log "== 4/4 verify"
  if run_capture "$ROOT/scripts/doctor.sh"; then
    doc_result=ok
  else
    doc_result=failed
    failed+=("doctor")
  fi
  log ""

  log "summary"
  printf '  %-18s %-8s %s\n' STEP RESULT DETAIL
  printf '  %-18s %-8s %s\n' bootstrap "$bs_result" "pipelines/bootstrap-dev-env.sh"
  i=0
  while [ "$i" -lt "${#r_name[@]}" ]; do
    printf '  %-18s %-8s %s\n' "${r_name[$i]} installer" "${r_status[$i]}" "${r_detail[$i]}"
    i=$((i + 1))
  done
  printf '  %-18s %-8s %s\n' linking "$link_result" "${link_summary:-pipelines/install.sh}"
  printf '  %-18s %-8s %s\n' doctor "$doc_result" "scripts/doctor.sh"
  log ""

  if [ "${#failed[@]}" -gt 0 ]; then
    warn "setup incomplete; failed: ${failed[*]}"
    exit 1
  fi
  log "setup complete"
}

if [ "$APPLY" -eq 1 ]; then
  apply
else
  plan
fi
