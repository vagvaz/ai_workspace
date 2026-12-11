#!/usr/bin/env bash
# Bring the local checkout up to date with origin (fast-forward only).
# Refuses to run on a dirty tree so nothing is silently merged over edits.

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

need git

cd "$ROOT"

if [ -n "$(git status --porcelain)" ]; then
  die "working tree is dirty; commit or stash first (see pipelines/publish.sh)"
fi

branch="$(git rev-parse --abbrev-ref HEAD)"
log "pulling origin/$branch"
git pull --ff-only
git --no-pager log --oneline -1
