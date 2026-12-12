# Adding a tool

A tool is a directory. Nothing in the pipelines enumerates known tools, so
adding one (claude, codex, ...) is local work. Every tool follows the same
shape; `tools/pi/` and `tools/t3code/` are the reference implementations.

1. Copy the template.

   ```bash
   cp -r tools/_template tools/<name>
   rm tools/<name>/tool.schema.json
   ```

2. Edit `tools/<name>/tool.json`:

   - `name` must match the directory name; `description` is one human-facing line.
   - `install.type` is `script` and `install.command` names the tool's own
     specialized install pipeline (`pipelines/install-<name>.sh`). Orchestration
     pipelines dispatch whatever `install.command` declares; `install.hint` is
     informational. See `pipelines/install-opencode.sh`.
   - `sync[]` maps repo files -> absolute `$HOME` targets (`~` expands), with a
     per-entry `mode`: `symlink` (default) or `copy`.
   - `skills` is **optional**: include it only when the tool has a first-party
     user skills dir. `skills.target` links vendored `skills/` into it;
     `include`/`exclude` curate the list (`*` = all).

3. Fill in the directory and its docs.

   ```
   tools/<name>/
     tool.json
     README.md      required
     config/        sanitized starter config (referenced by sync[].from)
     skills/        only if the tool consumes vendored skills
   ```

   `config/` holds **sanitized starters**: minimal, generic files with the keys
   the tool recognizes and no secrets. After a real install, re-capture the
   *sanitized* versions here (strip API keys, tokens, absolute paths and
   machine-specific picks). Point `sync[].from` at the real file and delete the
   `config/example.json` placeholder.

   `README.md` is required, with these four sections (see `tools/pi/README.md`,
   `tools/t3code/README.md`):

   - **Files synced** — table of repo file -> target, mirroring `sync[]`.
   - **Sanitized starters** — what is deliberately generic, and the re-capture
     rule after real configuration.
   - **Never vendor** — secrets/auth, runtime state and DBs, session history,
     installer-owned dirs (`bin/`, `install/`).
   - **Skills** — where they live; omit the section if the tool has no
     first-party skills dir.

4. Preview, then apply:

   ```bash
   pipelines/install.sh
   pipelines/install.sh --apply
   scripts/doctor.sh
   ```

5. Optionally record where the tool comes from in `sources/tools.json`.

## Tool manifest shape

No first-party skills dir (t3code-style) — drop the `skills` block entirely:

```json
{
  "name": "t3code",
  "install": { "type": "script", "command": "pipelines/install-t3code.sh", "hint": "..." },
  "sync": [{ "from": "config/settings.json", "to": "~/.t3/userdata/settings.json" }]
}
```

With a first-party skills dir, add back
`"skills": { "target": "~/.pi/agent/skills", "include": ["*"], "exclude": [] }`.
