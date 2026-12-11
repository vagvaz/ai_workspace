# Adding a skill

Skills are vendored into `skills/<name>/` and pinned in
`lock/skills.lock.json`.

1. Add an entry to `sources/skills.json`:

   ```json
   {
     "version": 1,
     "skills": {
       "agent-browser": {
         "repo": "https://github.com/vercel-labs/agent-browser.git",
         "ref": "main",
         "path": "skills/agent-browser"
       }
     }
   }
   ```

   - `ref` is a branch, tag, or commit. Use a tag/sha when you want stability.
   - `path` is the skill directory (or single file) inside the upstream repo.

2. Vendor and lock it:

   ```bash
   pipelines/fetch-skills.sh
   scripts/doctor.sh
   ```

   The pipeline copies the content into `skills/<name>/` and records the
   upstream commit and content hash. Re-running it is idempotent; unchanged
   skills are left alone.

3. Review the diff before committing. Upstream changes should be visible as
   normal file diffs, not opaque blobs.

Skills are intentionally **not** linked into `$HOME` by this repo; per-tool
config decides which skill directories a tool loads.
