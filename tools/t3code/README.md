# t3code

Config for **T3 Code** (`t3`), Theo Browne's open-source control plane for
coding agents — <https://t3.codes>,
<https://github.com/pingdotgg/t3code>.

- Upstream docs: <https://t3.codes>
- Install: `pipelines/install-t3code.sh` (runs the official
  `https://t3.codes/install.sh` into `~/.local/bin`). `npx t3@latest` also works.
- Linux config root: `~/.t3/` (not XDG; override with `T3CODE_HOME`).

## Files synced

| Repo file                       | Target                            |
| ------------------------------- | --------------------------------- |
| `config/settings.json`          | `~/.t3/userdata/settings.json`    |

## Sanitized starters

The files committed here are **sanitized starters**, not a capture of a real
install:

- `config/settings.json` holds only the top-level keys t3 recognizes
  (`mcpServers`, `disabledSkills`, `projectSettingsOverrides`) with empty
  values. No secrets, tokens or machine-specific paths.
- `~/.t3/userdata/desktop-settings.json` (desktop app only) is intentionally
  **not** synced. If you ever run the desktop build, add it back to `tool.json`
  `sync[]` with a sanitized copy under `config/`.

Once t3 is installed and you have configured it, re-capture the *sanitized*
real settings into these files (strip any API keys, tokens, absolute paths).

## Never vendor

`~/.t3/userdata/state.sqlite` is the live runtime database. It must **never**
be copied into this repo or synced from it.

`~/.t3/userdata/service.env` may contain secrets; do not vendor it either.

## Skills

t3 has no first-party user skills directory. It loads skills from the
underlying agents' own config (e.g. `~/.claude`), so `tool.json` deliberately
has **no** `skills` block.

## Per-project config

Each project can carry a `t3.json` in its root. Those are per-project files;
they are not managed by this workspace.
