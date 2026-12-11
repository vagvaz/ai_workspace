# OpenCode plugins

Verified 2026-12-11 against:
- `~/.config/opencode/opencode.json` (`plugins` array)
- installed packages under `~/.cache/opencode/packages/` and `~/.cache/opencode/npm/`
- `opencode v2.5.1`

Config enablement lives in `config/opencode.json`. This file is the state of
record for what is installed vs enabled.

## Enabled (in `plugins`)

| Plugin spec | Package version | Upstream |
| --- | --- | --- |
| `opencode-handoff` | 0.5.0 | `joshuadavidthomas/opencode-handoff` |
| `cc-safety-net` | 1.0.6 | `kenryu42/claude-code-safety-net` |
| `oh-my-opencode-slim` | 2.0.5 | `alvinunreal/oh-my-opencode-slim` |
| `opencode-snip@latest` | 1.6.1 | `VincentHardouin/opencode-snip` |
| `@chenlongapps/opencode-token-usage@latest` | 0.5.37 | npm only, no repo recorded |

## Disabled (negative prefix in `plugins`)

| Plugin spec | Installed | Note |
| --- | --- | --- |
| `-opencode.home-memory` | no | disabled and not present on this machine |

## Installed but not enabled

| Package | Version | Upstream |
| --- | --- | --- |
| `opencode-mem` | 2.17.3 | `tickernelz/opencode-mem` |
| `opencode-devcontainers` | 0.3.3 | `athal7/opencode-devcontainers` |

## Stale leftovers

`~/.cache/opencode/packages/` keeps older duplicate installs next to the live
ones. These are not loaded, only disk usage:

| Directory | Version inside |
| --- | --- |
| `cc-safety-net@latest` | 0.8.2 (live: 1.0.6) |
| `opencode-mem@latest` | 2.13.0 (live: 2.17.3) |
| `oh-my-opencode-slim@latest` | 2.0.5 (duplicate) |
| `opencode-handoff@latest` | 0.5.0 (duplicate) |
| `opencode-devcontainers@latest` | 0.3.3 (duplicate) |

## Removed from the old notes

Not installed on this machine, so dropped from the install list:
`opencode-dynamic-context-pruning`, `Opencode-Context-Analysis-Plugin`.
`web-forager` is an MCP server, not a plugin (see below).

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
