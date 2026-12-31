# ai_workspace

Personal workspace for AI tool configuration: tool configs, reusable skills,
and the pipelines that keep them in sync with their upstream sources.

The repo is intentionally tool-agnostic. Each tool (opencode, claude, codex,
...) is one directory under `tools/`; adding a tool never requires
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

Missing or outdated (npm/nvm included)? `pipelines/bootstrap-dev-env.sh`
checks and, with `--apply`, installs them. On machines where distro packages
are stale, `nix develop` supplies the base tools and every CLI; see
`docs/DEVENV.md`.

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

# config vs installed vs npm-latest plugin versions
scripts/plugins-status.sh

# role-to-model table across opencode and pi, checked against the catalog
scripts/roles.sh check

# OpenCode Go allowance windows (rolling, weekly, monthly)
scripts/usage.sh

# t3 headless on LAN + Tailscale Serve HTTPS (defaults: 3773 / 8443)
scripts/t3-headless.sh
```

## Pipelines

| Script                      | Direction            | Does                                                        |
| --------------------------- | -------------------- | ----------------------------------------------------------- |
| `pipelines/setup.sh`        | machine -> latest    | One command: bootstrap deps, run each tool's installer, link configs + skills, then doctor. Dry-run unless `--apply`. |
| `pipelines/install.sh`      | repo -> machine      | Link tool configs + all vendored skills. Dry-run unless `--apply`. |
| `pipelines/install-opencode.sh` | binary install   | Install/update the OpenCode v2 CLI; `--check` to report only. |
| `pipelines/install-t3code.sh` | binary install   | Install/update the t3 CLI from t3.codes; `--check` to report only. |
| `pipelines/install-pi.sh`   | binary install     | Install/update the Pi coding agent via npm (needs Node >= 22); `--check` to report only. |
| `pipelines/bootstrap-dev-env.sh` | machine -> ready | Check/install repo dependencies incl. missing/outdated npm/nvm. Dry-run unless `--apply`. |
| `pipelines/pull.sh`         | origin -> checkout   | Fast-forward pull; refuses on a dirty tree.                 |
| `pipelines/fetch-skills.sh` | upstream -> repo     | Re-vendor skills at latest `ref`, rewrite `lock/skills.lock.json`. |
| `pipelines/publish.sh`      | checkout -> origin   | Commit changed skills/lock, push to origin.                 |
| `pipelines/update.sh`       | all of the above     | pull -> fetch -> publish. Never installs.                   |

Typical flows:

```bash
# bring a new machine to the latest setup
pipelines/setup.sh
pipelines/setup.sh --apply

# apply the repo to this machine
pipelines/install.sh --apply

# install/update the OpenCode binary itself
pipelines/install-opencode.sh --check
pipelines/install-opencode.sh

# pull upstream skill changes into the repo and push them
pipelines/update.sh

# get this machine to match the repo at its newest state
pipelines/pull.sh && pipelines/install.sh --apply
```

Install never silently overwrites: an existing non-symlink target is moved to
`${XDG_STATE_HOME:-~/.local/state}/ai_workspace/backups/<timestamp>/` (outside
any directory a tool scans), then replaced by a symlink.

## Design rules

- **Vendored + locked** skills: usable offline, upstream changes show up as
  diffs.
- **Secrets never enter the repo.** Auth tokens, `.env`, and caches are
  gitignored; sanitize configs when capturing them.
- **Adding a tool is a directory**, not a pipeline edit. See
  `docs/ADDING-A-TOOL.md`.
- **Dry-run by default** for anything that touches `$HOME`.
- **`sources/skills.json` is the source of truth** for what gets vendored.
  `SKILLS_INDEX.md` in `~/Projects/ai/vagvaz_skills` was audit input only.

