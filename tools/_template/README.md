# <name>

Config for **<Tool display name>** — <what it is, one line>.

- Upstream: <https://example.com>
- Install: `pipelines/install-<name>.sh` — the tool's own specialized install
  pipeline, referenced by `install.command` in `tool.json`. Describe what it
  runs here.
- Config root: `<~/.config/example/>` (note whether it follows XDG and any
  environment variable that overrides the root).

## Files synced

| Repo file            | Target                          |
| -------------------- | ------------------------------- |
| `config/example.json` | `~/.config/example/config.json` |
| `skills/<name>/`      | `~/.config/example/skills/<name>/` |

List every entry from `tool.json` `sync[]` (and the `skills` block, if any)
here. Add nearby files that are safe to symlink once captured.

## Sanitized starters

The committed files are **sanitized starters**, not a capture of a real
install: they hold only the keys <Tool> recognizes, with empty or generic
values.

After the first real run, re-capture the *sanitized* versions here — strip API
keys, tokens, absolute paths and machine-specific model picks before
committing. Never commit a verbatim copy of a configured install.

## Never vendor

- `<auth file>` — provider credentials / tokens.
- `<sessions/ or history dir>` — session history and transcripts.
- `<runtime DB, e.g. state.sqlite>` — live runtime state.
- `<bin/, install/, ...>` — runtime owned by the installer; symlinking breaks
  `<tool> update`.

## Skills

<!-- Delete this section (and the `skills` block in tool.json) if the tool
     has no first-party user skills directory. Otherwise describe where it
     lives and whether vendored skills are symlinked in. -->
