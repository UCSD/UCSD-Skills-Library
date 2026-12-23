# TritonAI Skills

This folder is for skills maintained by the TritonAI or UCSD AI Tools team.

Skills here should be safe to publish in the public UCSD Skills Library.

Each skill should live in its own folder:

```text
tritonai/
  example-skill/
    SKILL.md
    LICENSE
    references/
    assets/
    scripts/
```

Every skill must include `SKILL.md` and a `LICENSE` identical to the repository
MIT license. Add `references/`, `assets/`, or `scripts/` only when the skill
genuinely needs them.

Do not add per-skill `README.md`, installation guides, quick references, changelogs, or other auxiliary docs. Keep internal-only workflows, deployment procedures, private infrastructure details, and restricted data handling in `UCSD-Skills-Library-Secure` instead.

## Retired Skills

- `ucsd-memory` and `ucsd-memory-create`: Superseded by TritonAI Harness's built-in **Memory** feature (**Settings → Memory**), which manages its own vault automatically. Users with older local copies in `~/.agents/skills/` or `~/.agents/ucsd/skills/` can remove them after migrating any notes they want to keep so recall triggers do not split notes across two vaults.
