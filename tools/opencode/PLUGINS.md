# OpenCode plugins

Verified 2026-12-11 against:
- `~/.config/opencode/opencode.json` (`plugins` array)
- installed packages under `~/.cache/opencode/packages/` and `~/.cache/opencode/npm/`
- `opencode v2.5.1`

Config enablement lives in `config/opencode.json`. This file is the state of
record for what is installed vs enabled.

## Enabled (in `plugins`)

Versions read from the live npm cache (`~/.cache/opencode/npm/`).

| Plugin spec | Live version | Upstream |
| --- | --- | --- |
| `opencode-handoff` | 0.7.0 | `joshuadavidthomas/opencode-handoff` |
| `cc-safety-net` | 2.9.5 | `kenryu42/claude-code-safety-net` |
| `oh-my-opencode-slim` | 3.0.9 | `alvinunreal/oh-my-opencode-slim` |
| `opencode-snip@latest` | 3.0.1 | `VincentHardouin/opencode-snip` |
| `@chenlongapps/opencode-token-usage@latest` | 0.5.37 | npm only, no repo recorded |

## Cache layout

- `~/.cache/opencode/npm/` — live v2 plugin installs.
- `~/.cache/opencode/packages/` — legacy v1 plugin installs were deleted on
  2026-12-11; only language servers remain (`bash-language-server`, `pyright`,
  `svelte-language-server`, `yaml-language-server`).

## Disabled (negative prefix in `plugins`)

| Plugin spec | Installed | Note |
| --- | --- | --- |
| `-opencode.home-memory` | no | disabled and not present on this machine |

## Removed

Deleted on 2026-12-11 at the owner's request, including their npm cache entries:
`opencode-mem` and `opencode-devcontainers`.

Also dropped from the old notes because they were never installed:
`opencode-dynamic-context-pruning`, `Opencode-Context-Analysis-Plugin`.
`web-forager` is an MCP server, not a plugin (see below).

## Drift check

```sh
scripts/plugins-status.sh            # config vs installed vs npm latest
scripts/plugins-status.sh --offline  # skip the npm registry lookup
```

Exit status is non-zero on missing, outdated, or installed-but-unused plugin
packages. `scripts/doctor.sh` runs the offline variant.

## Plugin install notes

`oh-my-opencode-slim` and `opencode-mem` declare `prepare: bun run build` but
ship pre-built `dist/`, and the source is excluded from the npm tarball. Install
them with npm directly and `--ignore-scripts`:

```sh
rm -rf ~/.cache/opencode/packages/<pkg>@latest
npm install <pkg>@latest --prefix ~/.cache/opencode/packages/<pkg>@latest --ignore-scripts
```

This produces the nested `node_modules/<name>/` layout OpenCode expects. The
old `npm pack` + `tar xzf` workaround is wrong: it puts code at the root.

## MCP servers (from `opencode.json`)

| Name | Type | Command / URL |
| --- | --- | --- |
| `web-forager` | local | `uvx --python ">=3.10,<3.14" web-forager serve` |
| `serena` | remote | `http://127.0.0.1:8765/sse` |

Disabled agent definitions: `explore`, `general`.

## Skills

Managed by this repo: vendored under `skills/`, linked into
`~/.config/opencode/skills/` by `pipelines/install.sh --apply`.

## Not captured

`service.json` holds a password and is intentionally absent from this repo.
