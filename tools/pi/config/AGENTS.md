# Agent Guidelines

- Prefer plain bash and the standard toolchain already on the machine.
- Dry-run destructive or `$HOME`-touching operations first; show the plan.
- Parse JSON with `jq`; keep structured config valid at all times.
- State assumptions and verification steps explicitly in reports.
