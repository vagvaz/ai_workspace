# Plan: add capwrap to the workspace

Status: proposed (not yet implemented). Owner: this repo; upstream is the
user's fork `vagvaz/capwrap`, checked out at `~/Projects/ai/capwrap`.

## What capwrap is

A multi-agent sandbox orchestrator (Python, bwrap + fuse-overlayfs):
each agent runs in its own container over shared data — a git worktree
(writes integrate via `git merge`) or a private overlay — with an
L4Re-style capability daemon (rights only shrink on delegation,
recursive revocation) and one web console with a single approval queue.

## What is missing today

1. **No sandboxing layer in the workspace at all.** opencode/pi/t3code
   configs are managed, but nothing provisions or checks the ability to
   run agents safely (bwrap, fuse-overlayfs, user namespaces).
2. **capwrap itself is unmanaged.** It lives as a local editable checkout
   (`pip install -e .` in a venv inside the checkout). No other machine
   can reproduce this; the checkout's commit is unknown to this repo;
   `setup.sh` cannot bring a machine to "AI-dev ready" including
   sandboxing.
3. **Agent configs are scattered.** The container TOMLs (dev-a.toml,
   pi-agent.toml, claude-agent.toml, ...) live only in capwrap's
   `examples/agents/`. A user's real per-project agent setups have no
   versioned home.
4. **Doctor is blind to it.** `scripts/doctor.sh` cannot tell whether
   this machine can sandbox at all.

## Why it helps

- **One-command onboarding.** `pipelines/setup.sh --apply` becomes the
  full story: deps → CLIs → configs → *sandbox capability*. capwrap's
  own `doctor` output tells us exactly what to check.
- **Reproducibility across OSes.** capwrap's README documents the hard
  part (bwrap varies by distro: AppArmor exemptions, nix-store paths,
  capability-restricted profiles). An install pipeline encodes that
  knowledge once, in the repo whose job this is.
- **Versioned agent setups.** TOML container configs are the "config"
  capwrap consumes; vendoring the user's templates into the repo gives
  them the same git-tracked, diffable life as every other tool config.
- **Skills integration.** The vendored `skills/` tree can be mounted
  read-only into containers (`[[mounts]] mode = "ro"`), so sandboxed
  agents get the same skill library as the host tools.

## What gets added

```
tools/capwrap/
  tool.json             install.type script -> pipelines/install-capwrap.sh
                        (no sync[] to $HOME: capwrap reads config per-run)
  README.md             the 4 standard sections + "how it runs as agents"
  config/agents/*.toml  template library: the user's proven agent TOMLs,
                        copied from the checkout, sanitized
pipelines/install-capwrap.sh
  1. ensure bwrap + fuse-overlayfs (package manager, like bootstrap-dev-env)
  2. clone vagvaz/capwrap to ~/Projects/ai/capwrap if the checkout is missing
  3. python3 -m venv .venv && pip install -e .   (editable: HEAD tracking)
  4. run capwrap doctor; report pass/fail per check
sources/tools.json      vagvaz/capwrap fork entry
```

`capwrap doctor` is the verification gate, the same role `t3 --version`
plays for t3: install is only green when the host can actually sandbox.

## How it stays up to date

- **Editable install tracks HEAD of the fork.** capwrap is an actively
  developed local project, not a released dependency — pinning a tag
  would go stale immediately. The tradeoff (no lockfile guarantee) is
  accepted and documented; `pipelines/update.sh` stays out of it.
- **Template library is captured, not synced.** When a real agent TOML
  proves out in capwrap, copy it back to `tools/capwrap/config/agents/`
  (same capture convention as the pi config). Templates never
  auto-write into the checkout.
- **Drift visibility.** `install-capwrap.sh --check` reports: checkout
  present? venv current? `capwrap doctor` passing? — the same
  report-only shape as the other installers, invocable from `setup.sh`.

## How it works as agents

The template TOMLs are the interface between this workspace and
capwrap's capability model:

- `runtime.command` picks the agent — `claude`, `opencode`, `pi` — the
  same CLIs this repo installs; settings (gateway env, skills links)
  flow in because the containers mount the same `$HOME` configs
  capwrap merges (e.g. `~/.claude/settings.json` per its upgrade note).
- `[[mounts]] mode = "worktree"` for repos (private branch per agent,
  `git merge` to integrate), `mode = "overlay"` for shared data.
- `[[mounts]] src = "~/Projects/ai_workspace/skills"` read-only brings
  the vendored skill library into every container.
- `[caps]` scopes what each agent may touch; `approvals = "capwrap"`
  routes human prompts to the console queue instead of N terminals.

## Phases

1. **Provisioning** — tool dir, install pipeline (deps + clone + venv +
   doctor), sources entry, README. Validation: `install-capwrap.sh`
   passes doctor on this machine; `setup.sh` plan lists capwrap.
2. **Template library** — copy the proven agent TOMLs in; one new TOML
   demoing the skills-dir mount. Validation: `capwrap up` on one
   template in a scratch project.
3. **Optional later** — `scripts/doctor.sh` gains a sandbox section
   (bwrap present, `capwrap doctor` green) so machine readiness covers
   sandboxing like it covers plugins.

Not in scope: managing capwrap's source code, its CI, or its agent
messaging protocol — this repo provisions and configures it, nothing
more.
