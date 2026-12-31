#!/usr/bin/env bash
# Start t3 headless: LAN access plus Tailscale Serve HTTPS, then print a pairing code.
#   scripts/t3-headless.sh [--port PORT] [--tailscale-port PORT] [--no-pair] [--cwd DIR]
#
# Defaults: T3 HTTP/WS port 3773, Tailscale Serve HTTPS port 8443.
# Env overrides: T3_PORT, T3_TAILSCALE_PORT. Ctrl-C stops the server.
# --lan listens on the local network; --tailscale-serve targets 127.0.0.1/tailnet.

source "$(dirname "${BASH_SOURCE[0]}")/../pipelines/lib/common.sh"

PORT="${T3_PORT:-3773}"
TAILSCALE_PORT="${T3_TAILSCALE_PORT:-8443}"
PAIR=1
CWD=""

usage() { awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --port) [ -n "${2:-}" ] || die "--port needs a value"; PORT="$2"; shift ;;
    --port=*) PORT="${1#--port=}" ;;
    --tailscale-port) [ -n "${2:-}" ] || die "--tailscale-port needs a value"; TAILSCALE_PORT="$2"; shift ;;
    --tailscale-port=*) TAILSCALE_PORT="${1#--tailscale-port=}" ;;
    --no-pair) PAIR=0 ;;
    --cwd) [ -n "${2:-}" ] || die "--cwd needs a value"; CWD="$2"; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) die "unknown argument: $1 (see --help)" ;;
    *) [ -z "$CWD" ] || die "only one working directory may be given"; CWD="$1" ;;
  esac
  shift
done

is_port() {
  case "$1" in ''|*[!0-9]*) return 1 ;; esac
  [ "$1" -ge 1 ] && [ "$1" -le 65535 ]
}

is_port "$PORT" || die "invalid port: $PORT"
is_port "$TAILSCALE_PORT" || die "invalid tailscale port: $TAILSCALE_PORT"
[ "$PORT" != "$TAILSCALE_PORT" ] || die "T3 port and Tailscale Serve port must differ"

need t3 tailscale

if [ -n "$CWD" ]; then
  [ -d "$CWD" ] || die "working directory not found: $CWD"
  CWD="$(cd "$CWD" && pwd)"
else
  CWD="$PWD"
fi

LOG="$(mktemp "${TMPDIR:-/tmp}/t3-headless.XXXXXX.log")"
SERVE_PID=""

cleanup() {
  if [ -n "$SERVE_PID" ] && kill -0 "$SERVE_PID" 2>/dev/null; then
    kill "$SERVE_PID" 2>/dev/null || true
    wait "$SERVE_PID" 2>/dev/null || true
  fi
  rm -f "$LOG"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

log "starting t3 headless"
info "cwd:             $CWD"
info "T3 port:         $PORT"
info "Tailscale HTTPS: $TAILSCALE_PORT"

t3 serve --no-browser --lan \
  --tailscale-serve --tailscale-serve-port "$TAILSCALE_PORT" \
  --port "$PORT" "$CWD" > >(tee "$LOG") 2>&1 &
SERVE_PID=$!

ready=0
for _ in $(seq 1 60); do
  if ! kill -0 "$SERVE_PID" 2>/dev/null; then
    wait "$SERVE_PID" 2>/dev/null || true
    die "t3 serve exited before becoming ready"
  fi
  if grep -q 'T3 Code server is ready\.' "$LOG" 2>/dev/null; then
    ready=1
    break
  fi
  sleep 1
done
[ "$ready" -eq 1 ] || die "timed out waiting for t3 server on port $PORT"

if [ "$PAIR" -eq 1 ]; then
  log ""
  t3 pair --tailscale --tailscale-serve-port "$TAILSCALE_PORT" \
    || warn "t3 pair failed; server keeps running"
fi

log ""
log "t3 server is running (pid $SERVE_PID). Press Ctrl-C to stop."
wait "$SERVE_PID"
