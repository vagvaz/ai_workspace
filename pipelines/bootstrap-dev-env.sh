#!/usr/bin/env bash
# Bootstrap the tools needed to run this AI dev environment.
#   pipelines/bootstrap-dev-env.sh [--check | --apply]
#
# --check  (default) report each dependency: present/absent, version, and what
#          --apply would install. Changes nothing and always exits 0.
# --apply  install only what is missing or broken: package manager for
#          git/jq/rsync/python3 and workspace tools (uv, bubblewrap,
#          fuse-overlayfs, socat, gitleaks; uv via official installer on
#          apt/dnf/apk); nvm + LTS node; npm self-repair.
# Never installs a package manager and never edits shell rc files. Sourcing
# lines for nvm/PATH/nix hints are printed for you to add yourself.

# shellcheck disable=SC1091  # lib path is derived at runtime
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

APPLY=0
case "${1:-}" in
  --check) CHECK=1 ;;
  --apply) APPLY=1; CHECK=0 ;;
  -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
  "") CHECK=1 ;;
  *) die "unknown argument: $1 (use --check or --apply)" ;;
esac
CHECK=${CHECK:-0}

# Minimum acceptable node major. Anything older gets replaced with nvm LTS.
MIN_NODE_MAJOR=20
# npm doctor does network work; keep it bounded when timeout(1) exists.
TMO=60

tmo() { if command -v timeout >/dev/null 2>&1; then timeout "$TMO" "$@"; else "$@"; fi; }

# ---------------------------------------------------------------------------
# package manager detection (never installs one)
# ---------------------------------------------------------------------------
PM=""
PKG_UPDATE=""
SUDO=""

detect_pm() {
  PM=""
  if [ "$(uname -s)" = "Darwin" ]; then
    command -v brew >/dev/null 2>&1 && PM=brew
    return 0
  fi
  if   command -v apt-get >/dev/null 2>&1; then PM=apt-get
  elif command -v dnf     >/dev/null 2>&1; then PM=dnf
  elif command -v apk     >/dev/null 2>&1; then PM=apk
  elif command -v pacman  >/dev/null 2>&1; then PM=pacman
  fi
  return 0
}

if [ "$APPLY" -eq 1 ] && [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
  SUDO=1
fi

as_root() { if [ -n "$SUDO" ]; then sudo "$@"; else "$@"; fi; }

# Package name differs per manager for a few tools.
pkg_name() {
  case "$PM:$1" in
    pacman:python3) printf 'python\n' ;;
    *) printf '%s\n' "$1" ;;
  esac
}

run() {
  if [ "$APPLY" -eq 1 ]; then "$@"; else info "would: $*"; fi
}

pm_install() {
  local pkg
  pkg="$(pkg_name "$1")"
  case "$PM" in
    apt-get)
      [ -n "$PKG_UPDATE" ] || { run as_root apt-get update; PKG_UPDATE=1; }
      run as_root apt-get install -y "$pkg" ;;
    dnf)    run as_root dnf install -y "$pkg" ;;
    apk)    run as_root apk add --no-cache "$pkg" ;;
    pacman) run as_root pacman -Sy --noconfirm --needed "$pkg" ;;
    brew)   run brew install "$pkg" ;;
    *)      die "no package manager detected" ;;
  esac
}

# ---------------------------------------------------------------------------
# version probes
# ---------------------------------------------------------------------------
# Command name differs from the tool/package name for bubblewrap (bwrap).
tool_bin() {
  case "$1" in
    bubblewrap) printf 'bwrap\n' ;;
    *)          printf '%s\n' "$1" ;;
  esac
}

has() {
  local b
  b="$(command -v "$(tool_bin "$1")" 2>/dev/null)" || return 1
  [ -n "$b" ] && [ -x "$b" ]
}

tool_version() {
  case "$1" in
    git)     has git && git --version 2>/dev/null | sed 's/^git version //' ;;
    jq)      has jq && jq --version 2>/dev/null ;;
    rsync)   has rsync && rsync --version 2>/dev/null | head -1 | awk '{print $3}' ;;
    python3) has python3 && python3 --version 2>/dev/null | awk '{print $2}' ;;
    node)    has node && node -v 2>/dev/null | sed 's/^v//' ;;
    npm)     has npm && npm -v 2>/dev/null ;;
    uv)      has uv && uv --version 2>/dev/null ;;
    bubblewrap) has bubblewrap && bwrap --version 2>/dev/null ;;
    fuse-overlayfs) has fuse-overlayfs && fuse-overlayfs --version 2>/dev/null | awk '/^fuse-overlayfs: version/ {print $3; exit}' ;;
    socat)   has socat && socat -V 2>/dev/null | awk '/^socat version/ {print $3; exit}' ;;
    gitleaks) has gitleaks && gitleaks version 2>/dev/null | head -1 ;;
  esac
  : # a missing tool is a normal answer, not an error
}

# True for package families where uv is not packaged and needs the official
# astral.sh installer into ~/.local/bin.
uv_via_script() {
  case "$PM" in
    apt-get|dnf|apk) return 0 ;;
    *) return 1 ;;
  esac
}

major_of() {
  local s=${1#v}
  s=${s%%.*}
  case "$s" in
    ''|*[!0-9]*) printf '0\n' ;;
    *)           printf '%s\n' "$s" ;;
  esac
}

node_major() {
  local v
  v="$(tool_version node)" || return 1
  [ -n "$v" ] || return 1
  major_of "$v"
}

node_state() {
  if ! has node; then printf 'missing\n'; return 0; fi
  local mj
  mj="$(node_major)" || mj=0
  if [ "$mj" -lt "$MIN_NODE_MAJOR" ]; then printf 'old\n'; else printf 'ok\n'; fi
}

# npm counts as broken only when doctor fails on something structural.
# Benign blocks are skipped: version freshness, registry reachability (may be
# offline) and root-owned system prefixes, which only mean global installs
# need sudo -- that is normal, not a broken npm.
npm_broken() {
  has npm || return 1
  local out
  out="$(tmo npm doctor 2>&1)" || true
  [ -n "$out" ] || return 1
  printf '%s\n' "$out" | awk '
    /^Checking / { head = $0 }
    /^Not ok$/ {
      if (head ~ /node version|npm version|configured npm registry/) next
      if (head ~ /global node_modules|global bin folder/) next
      bad = 1
    }
    END { exit bad ? 0 : 1 }'
}

npm_state() {
  if ! has npm; then printf 'missing\n'; return; fi
  if npm_broken; then printf 'broken\n'; else printf 'ok\n'; fi
}

# ---------------------------------------------------------------------------
# nvm helpers (sourced in a subshell; we never touch rc files)
# ---------------------------------------------------------------------------
NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
NVM_SH="$NVM_DIR/nvm.sh"

nvm_installed() { [ -s "$NVM_SH" ]; }
nvm_node_version() {
  [ -d "$NVM_DIR/versions/node" ] || return 0
  # shellcheck disable=SC2012  # nvm only ever writes vX.Y.Z names here
  ls -1 "$NVM_DIR/versions/node" 2>/dev/null \
    | awk -F. 'NF >= 2 { maj = $1; sub(/^v/, "", maj); maj += 0
                if (maj > best) { best = maj; line = $0 } }
               END { print line }'
}

run_nvm() {
  # nvm.sh is not set -eu safe; isolate it.
  # shellcheck disable=SC1090,SC1091  # path is built from $HOME at runtime
  ( set +e +u; set +o pipefail; . "$NVM_SH" >/dev/null 2>&1; nvm "$@" )
}

fetch_to() {
  local url=$1 dest=$2
  if has curl; then curl -fsSL "$url" -o "$dest"
  else wget -qO "$dest" "$url"
  fi
}

install_nvm() {
  local url tmp
  url="https://raw.githubusercontent.com/nvm-sh/nvm/master/install.sh"
  tmp="$(mktemp)"
  log "install nvm -> $NVM_DIR"
  fetch_to "$url" "$tmp" || { rm -f "$tmp"; die "cannot download nvm installer"; }
  PROFILE=/dev/null "${BASH:-bash}" "$tmp" --no-modify-path \
    || { rm -f "$tmp"; die "nvm install script failed"; }
  rm -f "$tmp"
  nvm_installed || die "nvm install finished but $NVM_SH is missing"
}

# Install uv via the official astral.sh script into ~/.local/bin (no rc edits).
install_uv_official() {
  local url tmp dest
  url="https://astral.sh/uv/install.sh"
  dest="$HOME/.local/bin"
  tmp="$(mktemp)"
  log "install uv -> $dest via official installer"
  fetch_to "$url" "$tmp" || { rm -f "$tmp"; die "cannot download uv installer"; }
  mkdir -p "$dest"
  UV_INSTALL_DIR="$dest" UV_NO_MODIFY_PATH=1 sh "$tmp" \
    || { rm -f "$tmp"; die "uv install script failed"; }
  rm -f "$tmp"
  has uv || [ -x "$dest/uv" ] || die "uv install finished but $dest/uv is missing"
}

# Install nvm if needed, then LTS node. Apply mode only.
node_via_nvm() {
  nvm_installed || install_nvm
  if ! run_nvm install --lts; then
    die "nvm install --lts failed (network or disk?)"
  fi
  run_nvm alias default 'lts/*' >/dev/null 2>&1 || true
  local v; v="$(nvm_node_version)"
  log "installed node ${v:-?} under $NVM_DIR/versions/node"
}

nvm_source_hint() {
  cat <<EOF
  nvm is not on your PATH. Add these lines to your own shell config
  (this script never edits rc files):
    export NVM_DIR="\$HOME/.nvm"
    [ -s "\$NVM_DIR/nvm.sh" ] && . "\$NVM_DIR/nvm.sh"
EOF
}

# ---------------------------------------------------------------------------
# assessment
# ---------------------------------------------------------------------------
PKG_TOOLS="git jq rsync python3 uv bubblewrap fuse-overlayfs socat gitleaks"

missing_pkgs=""
for t in $PKG_TOOLS; do
  if ! has "$t"; then missing_pkgs="$missing_pkgs $t"; fi
done

detect_pm

log "bootstrap-dev-env ($([ "$APPLY" -eq 1 ] && echo apply || echo check))"
info "platform: $(uname -s) $(uname -m)"
info "package manager: ${PM:-none detected}"

log ""
log "dependencies"
for t in $PKG_TOOLS; do
  v="$(tool_version "$t")"
  if has "$t"; then
    info "$t: present (${v:-version unknown})"
  else
    info "$t: MISSING"
  fi
done

ns="$(node_state)"; nvs="$(npm_state)"
ndetail=""; nvdetail=""
if [ "$ns" = "ok" ]; then ndetail=" (v$(tool_version node))"; fi
if [ -n "$(tool_version npm)" ]; then nvdetail=" (v$(tool_version npm))"; fi
info "node: ${ns}${ndetail}"
info "npm:  ${nvs}${nvdetail}"
info "nvm:  $(nvm_installed && printf 'present (%s)' "$NVM_DIR" || printf 'absent')"

# ---------------------------------------------------------------------------
# plan
# ---------------------------------------------------------------------------
log ""
log "plan"
node_work=0
if [ "$ns" = "missing" ] || [ "$ns" = "old" ] || [ "$nvs" != "ok" ]; then
  node_work=1
fi

if [ -z "$missing_pkgs" ] && [ "$node_work" -eq 0 ]; then
  info "nothing to do"
else
  if [ -n "$missing_pkgs" ]; then
    if [ -z "$PM" ]; then
      info "would install:$missing_pkgs -- but no package manager detected"
    else
      info "would install:$missing_pkgs (via $PM)"
    fi
    case " $missing_pkgs " in
      *" uv "*)
        if uv_via_script; then
          info "uv: would install via official astral.sh installer into ~/.local/bin (not in $PM repos)"
        fi ;;
    esac
  fi
  if [ "$ns" = "missing" ]; then
    info "would install node LTS via nvm"
  elif [ "$ns" = "old" ]; then
    info "would replace node $(tool_version node) (< $MIN_NODE_MAJOR) with LTS via nvm"
  elif [ "$nvs" = "missing" ]; then
    info "would install node LTS via nvm (npm is missing)"
  elif [ "$nvs" = "broken" ]; then
    info "would repair npm: npm install -g npm@latest"
  fi
fi

if [ "$CHECK" -eq 1 ]; then
  if [ -n "$missing_pkgs" ] && command -v nix >/dev/null 2>&1; then
    log ""
    log "nix detected: pinned toolchain without system packages:"
    log "  nix develop $ROOT#ai"
  fi
  log ""
  log "check only: nothing changed. Re-run with --apply to install."
  exit 0
fi

# ---------------------------------------------------------------------------
# apply
# ---------------------------------------------------------------------------
need_fetch() {
  if has curl; then need curl
  elif has wget; then need wget
  else need curl
  fi
}

log ""
log "apply"

# Fail fast before touching the machine: check prerequisites for the work
# that is actually planned.
if [ "$ns" = "missing" ] || [ "$ns" = "old" ] || [ "$nvs" = "missing" ]; then
  if ! nvm_installed; then need_fetch; fi
fi
if [ -n "$missing_pkgs" ]; then
  case " $missing_pkgs " in
    *" uv "*) if uv_via_script; then need_fetch; fi ;;
  esac
fi

if [ -n "$missing_pkgs" ]; then
  [ -n "$PM" ] || die "missing tools:$missing_pkgs and no package manager detected.
Install them manually, then re-run this script:
  Debian/Ubuntu: apt-get install -y$missing_pkgs
  Fedora:        dnf install -y$missing_pkgs
  Alpine:        apk add$missing_pkgs
  Arch:          pacman -S$missing_pkgs
  macOS:         brew install$missing_pkgs
  uv anywhere:   curl -LsSf https://astral.sh/uv/install.sh | sh"
  for t in $PKG_TOOLS; do
    has "$t" && continue
    if [ "$t" = uv ] && uv_via_script; then
      install_uv_official
    else
      pm_install "$t"
    fi
  done
fi

if [ "$ns" = "missing" ] || [ "$ns" = "old" ] || [ "$nvs" = "missing" ]; then
  node_via_nvm
elif [ "$nvs" = "broken" ]; then
  log "npm is unhealthy; repairing in place"
  run as_root npm install -g npm@latest
fi

# ---------------------------------------------------------------------------
# re-verify
# ---------------------------------------------------------------------------
log ""
log "summary"
printf '  %-14s %-8s %s\n' TOOL STATUS DETAIL
failed=0
for t in $PKG_TOOLS; do
  v="$(tool_version "$t")"
  if has "$t"; then
    printf '  %-14s %-8s %s\n' "$t" ok "${v:-version unknown}"
  else
    printf '  %-14s %-8s %s\n' "$t" MISSING "-"
    failed=1
  fi
done

nvm_v="$(nvm_node_version)"
path_v="$(tool_version node)"
path_mj="$(major_of "${path_v:-0}")"
nvm_mj="$(major_of "${nvm_v:-0}")"

if [ -n "$path_v" ] && [ "$path_mj" -ge "$MIN_NODE_MAJOR" ]; then
  printf '  %-14s %-8s %s\n' node ok "$path_v"
elif [ -n "$nvm_v" ] && [ "$nvm_mj" -ge "$MIN_NODE_MAJOR" ]; then
  printf '  %-14s %-8s %s\n' node ok "$nvm_v (nvm, not on PATH)"
elif [ -n "$path_v" ]; then
  printf '  %-14s %-8s %s\n' node old "$path_v (< $MIN_NODE_MAJOR)"
  failed=1
else
  printf '  %-14s %-8s %s\n' node MISSING "-"
  failed=1
fi

npmv="$(tool_version npm)"
if [ -z "$npmv" ]; then
  printf '  %-14s %-8s %s\n' npm MISSING "-"
  failed=1
elif npm_broken; then
  printf '  %-14s %-8s %s\n' npm broken "$npmv (see npm doctor)"
  failed=1
else
  printf '  %-14s %-8s %s\n' npm ok "$npmv"
fi

if nvm_installed; then
  case ":$PATH:" in
    *":$NVM_DIR/versions/node/$nvm_v/bin:"*) ;;
    *) log ""; nvm_source_hint ;;
  esac
fi

log ""
if [ "$failed" -eq 1 ]; then
  warn "some tools still missing; see summary above"
  if command -v nix >/dev/null 2>&1; then
    log "nix is available: enter the pinned toolchain shell instead of installing"
    log "system packages:"
    log "  nix develop $ROOT#ai"
  fi
  exit 1
fi
log "all dependencies present"
