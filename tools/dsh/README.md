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

None yet. Run `dsh` once, note where it writes its config, then capture the
sanitized files here and add sync entries to `tool.json`. The docs site
(<https://deepseek-harness.github.io/deepseek-harness/>) is the reference for
the config layout.

## Sanitized starters

Nothing captured yet, by design: the harness has not been run on this
machine. Follow the standard capture rule: no API keys, tokens or
machine-specific paths; keys stay in the environment.

## Never vendor

- Whatever holds provider credentials (confirm the file names on first run).
- Session, log and cache state.
- Plugin caches and node_modules.

## OpenCode Go

OpenCode's Go docs list DeepSeek Harness as a **known problematic client**:
session information arrives on some model paths but is missing on others
(tracked in upstream discussion deepseek-ai/deepseek-harness#5495). Go
requests may work without session optimization until upstream ships the fix.
Check the discussion before relying on it.
