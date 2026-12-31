# Dev environment bootstrap

`pipelines/bootstrap-dev-env.sh` makes a machine able to run this workspace and
never edits dotfiles (shell rc files belong to the separate dotfiles repo).

```bash
pipelines/bootstrap-dev-env.sh --check   # default: report only, exit 0
pipelines/bootstrap-dev-env.sh --apply   # install what is missing or broken
```

## What it does

- Checks `git`, `jq`, `rsync`, `python3` (presence + version), `node` (major
  20 minimum), `npm` (presence + `npm doctor`), and the package manager
  (`apt-get`, `dnf`, `apk`, `pacman`, or `brew` on macOS).
- Installs missing packages with that manager; never installs a package
  manager itself. With none detected it prints per-OS manual commands and
  exits non-zero.
- Installs node when missing, older than major 20, or npm absent: `nvm` at
  `~/.nvm` if present, else the official nvm installer then `nvm install
  --lts`. If only npm is unhealthy it runs `npm install -g npm@latest`.
- Changes nothing on a satisfied machine.

## Workspace tools

Also checked and installed: `uv` (serena / web-forager MCP via `uvx`),
`bubblewrap` (binary `bwrap`; capwrap, Claude Code sandbox), `fuse-overlayfs`
(capwrap), `socat` (Claude Code sandbox), `gitleaks` (secret scanning). All
map to packages on `pacman`, `brew`, `apt`, `dnf`, `apk`, except `uv`, absent
from apt/dnf/apk repos: there `--apply` runs the official installer
`https://astral.sh/uv/install.sh` into `~/.local/bin` (no rc edits); `--check`
reports only. If a tool stays missing and `nix` is present, the script prints
the flake shell command instead of failing silently.

## Nix shell and CLI packages

`flake.nix` pins the base toolchain (`bash jq python3 rsync curl git gnupg uv
bubblewrap fuse-overlayfs socat gitleaks gh`) on `nixos-25.05`. Node 26 and
the nixpkgs CLI packages (`claude-code`, `pi`) come from a separately pinned
`nixos-unstable` input (claude-code is unfree, so that import allows unfree).
`opencode`, `t3code`, and `dsh` are packaged in the flake from their published
release artifacts; the dsh npm lockfile lives under `nix/dsh/`.

Run `nix develop` from the repo root for the `ai` devShell (also default), or
`nix develop .#ai`. It puts the base tools and every CLI (`claude`,
`opencode`, `pi`, `t3`, `dsh`) on PATH. Prefer it when distro packages are too
old or `uv` is unavailable.

The clis are also exposed as packages: `.#claude-code`, `.#opencode`, `.#pi`,
`.#t3code`, `.#dsh`, and `.#default` (alias `.#ai-workspace-clis`) combining
all of them. Deploy them into a user profile with `nix profile install .`.
The pipelines remain the fallback for machines without nix.

## bash, not zsh

Scripts are `bash` with `set -euo pipefail`, sourced from
`pipelines/lib/common.sh`, portable to Linux and macOS. Do not run them under
`zsh`; use `bash pipelines/...` if your login shell differs.

## Outdated npm/nvm strategy, and PATH

`npm view node` is not used to guess LTS. Rules are explicit: node major below
20, node missing, or npm missing → nvm LTS; npm present but structurally broken
→ npm self-repair. `npm doctor` version and registry errors are ignored, so
offline machines are not misreported as broken.

The script never appends to shell config. If node/npm came from nvm it prints
the exact `NVM_DIR` / `nvm.sh` lines to add and marks the summary "nvm, not
on PATH". Afterwards re-run `--check`, then `pipelines/install.sh --apply`.
