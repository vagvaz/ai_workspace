# OpenCode plugins

Captured from `~/.config/opencode/install_plugins.md`. Plugin enablement lives
in `config/opencode.json` (`plugins` array); this file is the install notes.

## Plugins to install

Go through the following plugins and install them:
- https://github.com/alvinunreal/oh-my-opencode-slim
- https://github.com/CyranoB/web-forager.git
- https://github.com/IgorWarzocha/Opencode-Context-Analysis-Plugin.git
- https://github.com/athal7/opencode-devcontainers
- https://github.com/Opencode-DCP/opencode-dynamic-context-pruning
- https://github.com/joshuadavidthomas/opencode-handoff.git
- https://github.com/tickernelz/opencode-mem
- https://github.com/kenryu42/claude-code-safety-net
- https://github.com/VincentHardouin/opencode-snip

## Plugins with broken prepare scripts (oh-my-opencode-slim, opencode-mem)
These have `prepare: bun run build` but ship pre-built `dist/`. The source files
are excluded from the npm tarball. Install by running npm directly with
`--ignore-scripts`:

```sh
rm -rf ~/.cache/opencode/packages/<pkg>@latest
npm install <pkg>@latest --prefix ~/.cache/opencode/packages/<pkg>@latest --ignore-scripts
```

This creates the correct nested structure that opencode expects (plugin code
inside `node_modules/<name>/`). The v1 fix using `npm pack` + `tar xzf` is
**wrong** — it puts plugin code at the root level instead of nested.

## oh-my-opencode-slim config
After installing, fix the Librarian agent's MCPs:
- Replace `websearch` with `web-forager` in all presets (websearch is disabled)
- Set `"preset": "custom"` for the custom model assignments (see oh-my-opencode-slim.json)

## MCP servers
- web-forager: `uvx --python ">=3.10,<3.14" web-forager serve`
- serena: `serena start-mcp-server --context agent --daemon --daemon-port 8765 --auto-register`
- websearch: disabled (renamed to websearch_duckduckgo.ts.disabled)

## Skills
Managed by this repo now: vendored in `skills/`, linked into
`~/.config/opencode/skills/` by `pipelines/install.sh --apply`.

## Not captured
`service.json` holds a password and is intentionally not in this repo.
