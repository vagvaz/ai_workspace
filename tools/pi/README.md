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
| `config/AGENTS.md`       | `~/.pi/agent/AGENTS.md`       |
| `skills/<name>/`         | `~/.pi/agent/skills/<name>/`  |

Other user-editable files that are safe to symlink once captured:
`keybindings.json`, `models.json`, `SYSTEM.md`, `APPEND_SYSTEM.md`, and the
`extensions/`, `prompts/`, `themes/` directories.

## Sanitized starters

The committed files are **sanitized starters**, not a capture of a real
install: `settings.json` only pins the schema URL, `mcp.json` holds only the
MCP servers mirrored from opencode (see below), and `AGENTS.md` holds generic
working guidelines. After the first real run, re-capture the *sanitized*
versions here (strip API keys, tokens, absolute paths and machine-specific
model picks).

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

## Mirrored from opencode

The servers in `tools/opencode/config/opencode.json` under `mcp.servers` are
mirrored into `config/mcp.json`, translated to Pi's schema:

- **web-forager** — stdio. opencode's `command` array is split into Pi's
  `command` (one executable, `uvx`) plus `args`. Same tool, `enabled: true`.
- **serena** — recorded as `{ "url": "...", "enabled": false }`. opencode
  reaches serena over SSE (`/sse`); Pi's `url` entry selects **streamable
  HTTP only**, and Pi rejects SSE. So the entry is inert until serena exposes
  a streamable endpoint — then flip `enabled` to `true`.

Deliberately **not** mirrored:

- the `plugins` list — opencode-plugin-specific, no Pi equivalent.
- the `agents` disable flags — opencode-specific agent names.
- the oh-my-opencode-slim model presets (see the next section).
- `tools/opencode/config/cli.json` — trivial, no Pi counterpart worth syncing.

## Model routing (when ready)

Pi reads providers from `~/.pi/agent/models.json` (not synced — no verified
values yet). Verified shape:

```json
{
  "providers": {
    "<id>": {
      "baseUrl": "https://...",
      "api": "openai-completions",
      "apiKey": "$ENV_VAR",
      "models": [{ "id": "<model-id>" }]
    }
  }
}
```

`api` is one of `openai-completions` or `anthropic-messages`. `apiKey`
supports interpolation: `$VAR`, `${VAR}`, or `!command` (shell out for the
value). Then mark the default in `settings.json` with plain strings:

```json
{
  "$schema": "https://pi.dev/schemas/settings.schema.json",
  "defaultProvider": "<id>",
  "defaultModel": "<model-id>"
}
```

**Fill-in example** (opencode's oh-my-opencode-slim orchestrator preset is
`opencode-go` / `glm-5.3`; the endpoint and auth are machine-local, so this is
a template, not a working config):

```json
{
  "providers": {
    "opencode-go": {
      "baseUrl": "https://<your-opencode-go-endpoint>/v1",
      "api": "openai-completions",
      "apiKey": "$OPENCODE_GO_API_KEY",
      "models": [{ "id": "glm-5.3" }]
    }
  }
}
```

opencode routes its other presets (kimi-k3.1-pro for oracle,
deepseek-v4.1-flash for explorer/fixer, ...) the same way, but those values
were not verified for Pi, so they are omitted rather than guessed.
