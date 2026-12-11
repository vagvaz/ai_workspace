# ai_workspace

Personal workspace for AI tool configuration: tool configs, reusable skills,
and the pipelines that keep them in sync with their upstream sources.

The repo is intentionally tool-agnostic. Each tool (opencode, claude, codex,
t3code, piu, ...) is one directory under `tools/`; adding a tool never requires
changing the pipelines.

## Layout

```
tools/<name>/       tool manifest (tool.json) + config files
skills/<name>/      vendored skill content, one directory per skill
sources/            where skills and tools come from (JSON, jq-friendly)
lock/               resolved upstream commits + content hashes
pipelines/          fetch / sync / update automation
scripts/            doctor and helpers
docs/               how-to notes
```

Config files are **JSON** on purpose: no yq/PyYAML dependency, everything is
parsed with `jq`.

## Requirements

`git`, `jq`, `python3`, `rsync`, `sha256sum`.

## Quickstart

```bash
# show what would be linked, change nothing
pipelines/sync.sh

# link configs into $HOME (backs up anything it replaces)
pipelines/sync.sh --apply

# refresh vendored skills from upstream, then sync
pipelines/update.sh --apply

# sanity check repo state
scripts/doctor.sh
```

## Pipelines

| Script                  | Does                                                        |
| ----------------------- | ----------------------------------------------------------- |
| `pipelines/sync.sh`     | repo -> `$HOME` symlinks. Dry-run unless `--apply`.         |
| `pipelines/fetch-skills.sh` | upstream -> `skills/`, updates `lock/skills.lock.json`. |
| `pipelines/update.sh`   | fetch skills, then sync. Reports what changed.              |

Sync never silently overwrites: an existing non-symlink target is moved to
`<target>.bak.<timestamp>` first.

## Design rules

- **Vendored + locked** skills: usable offline, upstream changes show up as
  diffs.
- **Secrets never enter the repo.** Auth tokens, `.env`, and caches are
  gitignored; sanitize configs when capturing them.
- **Adding a tool is a directory**, not a pipeline edit. See
  `docs/ADDING-A-TOOL.md`.
- **Dry-run by default** for anything that touches `$HOME`.
