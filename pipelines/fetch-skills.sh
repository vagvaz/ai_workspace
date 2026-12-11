#!/usr/bin/env bash
# Vendor skills from their upstream sources and refresh lock/skills.lock.json.
#
# sources/skills.json entry:
#   "name": { "repo": "<git url>", "ref": "<branch|tag|sha>", "path": "<dir or file>" }
#
# Vendored copy lands in skills/<name>/ (folder contents flattened one level).

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

need git jq

SKILLS_JSON="$SOURCES_DIR/skills.json"
[ -f "$SKILLS_JSON" ] || die "missing $SKILLS_JSON"

names="$(jq -r '.skills | keys[]' "$SKILLS_JSON" | sort)"
if [ -z "$names" ]; then
  log "no skills declared in sources/skills.json"
  exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Lock file accumulates {name: {commit, hash, repo, ref, path}}.
LOCK_TMP="$TMP/lock.json"
jq -n '{version: 1, generatedAt: null, skills: {}}' > "$LOCK_TMP"

changed=0

for name in $names; do
  repo="$(jq -r ".skills[\"$name\"].repo" "$SKILLS_JSON")"
  ref="$(jq -r ".skills[\"$name\"].ref // \"HEAD\"" "$SKILLS_JSON")"
  sub="$(jq -r ".skills[\"$name\"].path" "$SKILLS_JSON")"
  src="$TMP/$name"
  dest="$SKILLS_DIR/$name"

  log "fetch: $name ($ref)"
  rm -rf "$src"

  if ! git clone --quiet --depth 1 --branch "$ref" "$repo" "$src" 2>/dev/null; then
    # ref may be a commit sha: full clone then checkout, still cheap enough for skills
    git clone --quiet --filter=blob:none "$repo" "$src" \
      || die "$name: cannot clone $repo"
    git -C "$src" checkout --quiet "$ref" 2>/dev/null \
      || die "$name: ref not found: $ref"
  fi

  commit="$(git -C "$src" rev-parse HEAD)"
  [ -e "$src/$sub" ] || die "$name: path not found in repo: $sub"

  staging="$TMP/stage-$name"
  rm -rf "$staging"
  if [ -d "$src/$sub" ]; then
    mkdir -p "$staging"
    cp -a "$src/$sub/." "$staging/"
  else
    mkdir -p "$staging"
    cp -a "$src/$sub" "$staging/$(basename "$sub")"
  fi

  hash="$(dir_hash "$staging")"

  if [ -d "$dest" ] && [ "$(dir_hash "$dest")" = "$hash" ]; then
    info "unchanged"
  else
    rm -rf "$dest"
    mkdir -p "$dest"
    cp -a "$staging/." "$dest/"
    info "updated -> skills/$name"
    changed=$((changed + 1))
  fi

  jq --arg n "$name" --arg c "$commit" --arg h "$hash" \
     --arg r "$repo" --arg f "$ref" --arg p "$sub" \
     '.skills[$n] = {repo: $r, ref: $f, path: $p, commit: $c, hash: $h}' \
     "$LOCK_TMP" > "$LOCK_TMP.next" && mv "$LOCK_TMP.next" "$LOCK_TMP"
done

jq --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
   '.generatedAt = $ts | .skills = (.skills | to_entries | sort_by(.key) | from_entries)' \
   "$LOCK_TMP" > "$TMP/lock.final.json"

if [ -f "$LOCK_DIR/skills.lock.json" ] \
   && diff -q <(jq -S '.skills' "$LOCK_DIR/skills.lock.json") \
              <(jq -S '.skills' "$TMP/lock.final.json") >/dev/null; then
  info "lock unchanged"
else
  mv "$TMP/lock.final.json" "$LOCK_DIR/skills.lock.json"
  info "lock updated"
fi

log "done: $changed skill(s) changed."
