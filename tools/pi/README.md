# pi

Config for **Pi**, the coding agent from <https://pi.dev>
(npm: `@earendil-works/pi-coding-agent`, binary `pi`).

- Upstream repo: <https://github.com/earendil-works/pi>
- Install: `pipelines/install-pi.sh` (runs
  `npm install -g --ignore-scripts @earendil-works/pi-coding-agent`).
  Requires Node >= 22; `pipelines/bootstrap-dev-env.sh --apply` installs it.
- Manual alternative: `https://pi.dev/install.sh` — **interactive**, so it is
  not used by the pipeline. Handy only when you want its guided setup.
- Config root: `~/.pi/agent/` (not `~/.pi`; no XDG support). Override the whole
  root with `PI_CODING_AGENT_DIR`.

## Files synced

| Repo file                | Target                        |
| ------------------------ | ----------------------------- |
| `config/settings.json`   | `~/.pi/agent/settings.json`   |
| `config/mcp.json`        | `~/.pi/agent/mcp.json`        |
| `config/models.json`     | `~/.pi/agent/models.json`     |
| `config/AGENTS.md`       | `~/.pi/agent/AGENTS.md`       |
| `skills/<name>/`         | `~/.pi/agent/skills/<name>/`  |

Other user-editable files that are safe to symlink once captured:
`keybindings.json`, `SYSTEM.md`, `APPEND_SYSTEM.md`, and the
`extensions/`, `prompts/`, `themes/` directories.

## Captured from the live install (Dec 2026)

The committed files are a **capture of the real machine config** (pi 1.10.0,
upgraded from a 0.85.1 install that already carried this config), sanitized:
provider auth stays in `auth.json` (never vendored); `settings.json` references
the key only via the `OPENCODE_API_KEY` env var name. The capture superseded
the earlier opencode mirror: the real config runs serena via `keep-alive` and
context7, and does not use web-forager in Pi.

## Never vendor

- `auth.json` — provider credentials.
- `mcp-auth.json` — MCP OAuth tokens; per-machine.
- `sessions/` — session history and transcripts.
- `bin/`, `install/` — runtime owned by the installer; symlinking breaks
  `pi update`.

## Skills

`~/.pi/agent/skills/` is first-party and user-editable. Pi discovers any
directory containing `SKILL.md` recursively, so the workspace's vendored
skills are symlinked in per `tool.json` — no copying needed.

## Mirrored from opencode (superseded)

The initial `mcp.json` mirrored opencode's servers (web-forager enabled,
serena recorded-but-disabled because Pi rejects SSE URLs). The live capture
above replaced it: the machine's real Pi config uses serena (keep-alive) and
context7 instead. Kept for the record; if serena's `/sse` endpoint breaks
under a future Pi that hard-rejects SSE, revisit the `lifecycle` entry.
