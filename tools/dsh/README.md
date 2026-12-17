# dsh

Config for **DeepSeek Harness** (`dsh`), DeepSeek AI's agent harness with an
everything-is-a-plugin architecture, built on Cordis.

- Upstream: <https://github.com/deepseek-ai/deepseek-harness>
- npm: `@deepseek-ai/dsh`, binary `dsh`
- Install: `pipelines/install-dsh.sh` (npm, with a user-prefix fallback for
  system node). Requires Node >= 26.13 or 24.22.
- **Developer preview.** Upstream ships compatibility-breaking changes. Run
  `pipelines/install-dsh.sh --check` before updating and read the release
  notes; do not chain updates blindly.

## Files synced

The `web` profile, captured on first run and synced back into `~/.dsh/profiles/web/`:

| Repo file                        | Target                                  |
| -------------------------------- | --------------------------------------- |
| `config/profiles/web/cordis.yml` | `~/.dsh/profiles/web/cordis.yml`        |
| `config/profiles/web/cordis.patch.yml` | `~/.dsh/profiles/web/cordis.patch.yml` |
| `config/profiles/web/package.json` | `~/.dsh/profiles/web/package.json`    |
| `config/profiles/web/pnpm-workspace.yaml` | `~/.dsh/profiles/web/pnpm-workspace.yaml` |

Profile edits belong in `cordis.patch.yml` (the file's own comment says so):
the root `cordis.yml` stays an empty entry list and the tree is composed from
the bundle stack in `package.json`, then the patch layer, then `--patch`
overlays.

## Sanitized starters

Nothing captured yet, by design: the harness has not been run on this
machine. Follow the standard capture rule: no API keys, tokens or
machine-specific paths; keys stay in the environment.

## Never vendor

- `~/.dsh/.credentials.yaml` — browser session secrets and device
  credentials. Confirmed to hold live secrets.
- `~/.dsh/.anonymous-user-id` — machine identifier.
- `~/.dsh/storages/` and `~/.dsh/sessions/` — runtime and session state.
- Plugin caches and node_modules.

## OpenCode Go

OpenCode's Go docs list DeepSeek Harness as a **known problematic client**:
session information arrives on some model paths but is missing on others
(tracked in upstream discussion deepseek-ai/deepseek-harness#5495). Go
requests may work without session optimization until upstream ships the fix.
Check the discussion before relying on it.
