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
  manager itself — with none detected it prints per-OS manual commands and
  exits non-zero.
- Installs node when missing, older than major 20, or npm absent: `nvm` at
  `~/.nvm` if present, else the official nvm installer then `nvm install
  --lts`. If only npm is unhealthy it runs `npm install -g npm@latest`.
- Changes nothing on a satisfied machine.

## bash, not zsh

Scripts are `bash` with `set -euo pipefail`, sourced from
`pipelines/lib/common.sh`, portable to Linux and macOS. Do not run them under
`zsh`; use `bash pipelines/...` if your login shell differs.

## Outdated npm/nvm strategy, and PATH

`npm view node` is not used to guess LTS. Rules are explicit: node major below
20, node missing, or npm missing → nvm LTS; npm present but structurally broken
→ npm self-repair. Version and registry errors from `npm doctor` are ignored,
so offline machines are not misreported as broken.

The script never appends to shell config. If node/npm came from nvm it prints
the exact `NVM_DIR` / `nvm.sh` lines to add yourself and marks the summary
"nvm, not on PATH". Afterwards re-run `--check`, then
`pipelines/install.sh --apply` to link tool configs.
