#!/usr/bin/env bash
# Show OpenCode Go subscription allowance.
#   scripts/usage.sh [--json]
# --json prints the raw usage endpoint response.

source "$(dirname "${BASH_SOURCE[0]}")/../pipelines/lib/common.sh"

need jq

JSON=0
for arg in "$@"; do
  case "$arg" in
    --json) JSON=1 ;;
    -h|--help) sed -n '2,4p' "$0"; exit 0 ;;
    *) die "unknown argument: $arg" ;;
  esac
done

if [ -z "${OPENCODE_API_KEY:-}" ]; then
  die "OPENCODE_API_KEY is not set"
fi
command -v curl >/dev/null 2>&1 || die "missing dependency: curl"

usage_url="https://opencode.ai/inference/go/v1/usage"
resp="$(curl -sS -m 15 -w $'\n%{http_code}' \
  -H "Authorization: Bearer $OPENCODE_API_KEY" "$usage_url" 2>/dev/null)" \
  || die "failed to reach usage endpoint"
http="${resp##*$'\n'}"
body="${resp%$'\n'*}"

case "$http" in
  200) ;;
  401|403) die "HTTP $http: bad key or no subscription" ;;
  *) die "usage endpoint returned HTTP ${http:-error}" ;;
esac

if ! jq -e '.usage | type == "object"' >/dev/null 2>&1 <<<"$body"; then
  die "unexpected response from usage endpoint"
fi

if [ "$JSON" -eq 1 ]; then
  printf '%s\n' "$body"
  exit 0
fi

printf 'OpenCode Go allowance\n'
for w in rolling weekly monthly; do
  line="$(jq -r --arg w "$w" '
    .usage[$w] // empty |
    [ (.percent // 0 | tostring),
      ((.resetsAt // "") | if length >= 16 then .[0:16] + "Z" else . end),
      (.status // "") ] | @tsv' <<<"$body")"
  if [ -z "$line" ]; then
    printf '  %-8s n/a\n' "$w"
    continue
  fi
  IFS=$'\t' read -r pct resets status <<<"$line"
  if [ -n "$status" ] && [ "$status" != "ok" ]; then
    printf '  %-8s %s%% used, resets %s (%s)\n' "$w" "$pct" "$resets" "$status"
  else
    printf '  %-8s %s%% used, resets %s\n' "$w" "$pct" "$resets"
  fi
done
