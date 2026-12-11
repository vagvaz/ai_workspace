#!/usr/bin/env bash
# Report drift between the opencode plugin config and what is installed.
#   scripts/plugins-status.sh [--offline] [config.json]
# --offline skips the npm registry comparison (config vs installed only).
#
# Only top-level plugin installs are considered: cache/packages/<pkg>/ and
# cache/npm/<pkg>@<ref>/<ts>/. Transitive dependencies are ignored.

source "$(dirname "${BASH_SOURCE[0]}")/../pipelines/lib/common.sh"

need jq python3

OFFLINE=0
CFG="$TOOLS_DIR/opencode/config/opencode.json"
for arg in "$@"; do
  case "$arg" in
    --offline) OFFLINE=1 ;;
    -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
    *) CFG="$arg" ;;
  esac
done
[ -f "$CFG" ] || die "config not found: $CFG"

CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/opencode"
ALLOW_EXTRA="bash-language-server pyright svelte-language-server yaml-language-server debug"
problems=0
outdated=0

name_of() {
  local spec=$1
  case "$spec" in
    @*) printf '@%s\n' "$(printf '%s' "${spec#@}" | cut -d@ -f1)" ;;
    *) printf '%s\n' "${spec%%@*}" ;;
  esac
}

INSTALLED="$(python3 - "$CACHE" <<'PY'
import glob, json, os, sys

cache = sys.argv[1]
found = {}

def key(v):
    return [(0, int(x)) if x.isdigit() else (1, x) for x in v.split(".")]

def add(path):
    try:
        d = json.load(open(path))
    except Exception:
        return
    name, ver = d.get("name"), d.get("version")
    if not name or not ver:
        return
    root = path.split("/node_modules/")[0]
    if name not in found or key(ver) > key(found[name][0]):
        found[name] = (ver, root)

for entry in glob.glob(f"{cache}/packages/*"):
    if not os.path.isdir(entry):
        continue
    base = os.path.basename(entry)
    if base.startswith("@"):
        continue
    name = base.split("@")[0]
    add(f"{entry}/node_modules/{name}/package.json")

def npm_entry(entry, name):
    for sub in glob.glob(f"{entry}/*/node_modules/{name}/package.json"):
        add(sub)

for entry in glob.glob(f"{cache}/npm/*@*"):
    base = os.path.basename(entry)
    if base.startswith("@"):
        continue
    npm_entry(entry, base.rsplit("@", 1)[0])

for entry in glob.glob(f"{cache}/npm/@*/*@*"):
    scope = os.path.basename(os.path.dirname(entry))
    pkg = os.path.basename(entry).rsplit("@", 1)[0]
    npm_entry(entry, f"{scope}/{pkg}")

for name, (ver, root) in sorted(found.items()):
    print(f"{name}\t{ver}\t{root}")
PY
)"

lookup_version() {
  printf '%s\n' "$INSTALLED" | awk -F'\t' -v n="$1" '$1 == n { print $2; exit }'
}

log "plugin config: $CFG"
refs=()
while IFS= read -r spec; do
  case "$spec" in
    -*) info "disabled: ${spec#-}"; continue ;;
  esac
  pkg="$(name_of "$spec")"
  refs+=("$pkg")
  have="$(lookup_version "$pkg")"
  if [ -z "$have" ]; then
    printf '  %-42s MISSING\n' "$spec"
    problems=$((problems + 1))
    continue
  fi
  if [ "$OFFLINE" -eq 0 ]; then
    latest="$(npm view "$pkg" version 2>/dev/null | tail -1)"
    if [ -n "$latest" ] && [ "$have" != "$latest" ]; then
      printf '  %-42s %-10s OUTDATED (npm %s)\n' "$spec" "$have" "$latest"
      outdated=$((outdated + 1))
    else
      printf '  %-42s %-10s ok\n' "$spec" "$have"
    fi
  else
    printf '  %-42s %-10s installed\n' "$spec" "$have"
  fi
done < <(jq -r '.plugins[]' "$CFG")

log "installed but not in config"
extras=0
while IFS=$'\t' read -r name ver root; do
  [ -n "$name" ] || continue
  skip=0
  for r in "${refs[@]}"; do [ "$name" = "$r" ] && skip=1; done
  for a in $ALLOW_EXTRA; do [ "$name" = "$a" ] && skip=1; done
  [ "$skip" -eq 1 ] && continue
  printf '  %-42s %-10s %s\n' "$name" "$ver" "$root"
  extras=$((extras + 1))
done <<< "$INSTALLED"
[ "$extras" -eq 0 ] && info "none"

if [ "$problems" -gt 0 ] || [ "$outdated" -gt 0 ] || [ "$extras" -gt 0 ]; then
  log "drift: $problems missing, $outdated outdated, $extras extra"
  exit 1
fi
log "plugins: in sync"
