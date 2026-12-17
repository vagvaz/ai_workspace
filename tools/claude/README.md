# claude

Config for **Claude Code** (`claude`), Anthropic's coding agent CLI, wired to
talk to OpenCode Go directly.

- Upstream: <https://github.com/anthropics/claude-code>
- Install: `pipelines/install-claude.sh` — updates an existing `claude` with
  `claude update`, otherwise runs the native installer from
  `https://claude.ai/install.sh` into `~/.local/bin`.
- Config root: `~/.claude/` (`~/.claude.json` is separate runtime state).

## Files synced

| Repo file              | Target                     |
| ---------------------- | -------------------------- |
| `config/settings.json` | `~/.claude/settings.json`  |
| `config/CLAUDE.md`     | `~/.claude/CLAUDE.md`      |
| `skills/<name>/`       | `~/.claude/skills/<name>/` |

## Captured gateway config

`config/settings.json` is the captured gateway config with the token kept out.
It sets `ANTHROPIC_BASE_URL` to the OpenCode Go Anthropic endpoint and maps the
model aliases (`ANTHROPIC_MODEL`, `ANTHROPIC_DEFAULT_SONNET_MODEL`,
`ANTHROPIC_DEFAULT_OPUS_MODEL`, `ANTHROPIC_DEFAULT_HAIKU_MODEL`). The previous
capture pointed at the `127.0.0.1:3456` routatic gateway, which is retired, and
carried `CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY` and an empty
`ANTHROPIC_API_KEY`; both are dropped.

Settings `env` values are copied as written, since no shell expands them (see
the [env docs](https://code.claude.com/docs/en/env-vars#set-variables-in-settings-files)),
so `${OPENCODE_API_KEY}` cannot be used inside `settings.json`. The token is
never committed: export it from your shell profile instead, as
`export ANTHROPIC_AUTH_TOKEN="$OPENCODE_API_KEY"`.

Re-capture the *sanitized* settings here after changing the configuration: keep
the keys and drop any literal secrets, tokens or machine-specific paths.

## Never vendor

- `~/.claude.json` — runtime state (includes `machineID`).
- `sessions/`, `transcripts/`, `projects/` — session history and transcripts.
- `downloads/`, `backups/`, `todos/` — per-machine state.
- Any auth token, API key or credential helper output.

## Skills

`~/.claude/skills/` is first-party; the workspace's vendored skills are
symlinked in per `tool.json`. The 41 pre-existing Claude skills are being moved
to backup by another lane.
