#!/usr/bin/env bash
# Commit the current repo state and push it to origin.
# Used by update.sh after fetching upstream skills; safe to run by hand.

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

need git jq

cd "$ROOT"

if [ -z "$(git status --porcelain)" ]; then
  log "nothing to publish"
  exit 0
fi

OLD_LOCK="$(mktemp)"
trap 'rm -f "$OLD_LOCK"' EXIT
if git rev-parse --verify HEAD >/dev/null 2>&1 \
   && git cat-file -e HEAD:lock/skills.lock.json 2>/dev/null; then
  git show HEAD:lock/skills.lock.json > "$OLD_LOCK"
else
  printf '{"skills":{}}\n' > "$OLD_LOCK"
fi

body="$(jq -rn --slurpfile o "$OLD_LOCK" --slurpfile n "$LOCK_DIR/skills.lock.json" '
  ($o[0].skills // {}) as $old |
  ($n[0].skills // {}) as $new |
  [ $new | to_entries[] |
    .key as $k | .value as $v |
    select(($old[$k].commit != $v.commit) or ($old[$k].hash != $v.hash)) |
    (if $old[$k] then "  \($k): \($old[$k].commit[0:7]) -> \($v.commit[0:7])"
     else "  \($k): added \($v.commit[0:7])" end)
  ] + [ $old | to_entries[] | select($new[.key] == null) | "  \(.key): removed" ]
  | join("\n")')"

git add -A

if [ -z "$body" ]; then
  subject="Refresh workspace state"
  body="  config or lock changes"
else
  subject="Update skills from upstream"
fi

git commit -q -m "$subject" -m "$body"

branch="$(git rev-parse --abbrev-ref HEAD)"
log "committed on $branch:"
printf '%s\n' "$body"

if git push origin "$branch"; then
  log "pushed to origin/$branch"
else
  warn "push failed (remote moved?). Run pipelines/pull.sh then git push."
  exit 1
fi
