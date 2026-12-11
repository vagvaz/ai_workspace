# Adding a tool

A tool is a directory. Nothing in the pipelines enumerates known tools, so
adding one (t3code, piu, ...) is local work.

1. Copy the template.

   ```bash
   cp -r tools/_template tools/<name>
   rm tools/_template/tool.schema.json tools/<name>/tool.schema.json
   ```

2. Edit `tools/<name>/tool.json`:

   - `name` must match the directory name.
   - `sync[]` lists repo files -> absolute `$HOME` targets (`~` expands).
   - `skills.target` links vendored `skills/` into the tool's skill dir;
     `include`/`exclude` curate the list (`*` = all).
   - `mode` is `symlink` (default) or `copy`.
   - `install` is informational, except `command`, which names a pipeline that
     installs the tool (e.g. `pipelines/install-opencode.sh`).

3. Put config files under `tools/<name>/config/` and sanitize them (no tokens,
   no machine-specific auth paths).

4. Preview, then apply:

   ```bash
   pipelines/install.sh
   pipelines/install.sh --apply
   scripts/doctor.sh
   ```

5. Optionally record where the tool comes from in `sources/tools.json`.

## Tool manifest shape

```json
{
  "name": "t3code",
  "install": { "type": "manual", "hint": "..." },
  "sync": [
    { "from": "config/settings.json", "to": "~/.config/t3code/settings.json" }
  ]
}
```
