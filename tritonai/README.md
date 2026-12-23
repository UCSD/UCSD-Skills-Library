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

- `ucsd-memory` and `ucsd-memory-create`: Superseded by TritonAI Harness's built-in **Memory** feature (**Settings → Memory**), which manages its own vault automatically. Before deleting older local skill copies (`~/.agents/skills/`, `~/.agents/ucsd/skills/`, or repository-local `<repo>/.agents/skills/`), disable or remove any legacy scheduled sync/cleanup jobs that still write to `~/.agents/ucsd/data/memory` (or `%USERPROFILE%\.agents\ucsd\data\memory` on Windows):
  - **TritonAI Harness:** Disable or delete any scheduled memory automations in Harness.
  - **macOS LaunchAgents:**
    ```sh
    launchctl bootout "gui/$(id -u)/edu.ucsd.tritonai.memory.daily" 2>/dev/null || true
    launchctl bootout "gui/$(id -u)/edu.ucsd.tritonai.memory.weekly" 2>/dev/null || true
    rm -f "$HOME/Library/LaunchAgents/edu.ucsd.tritonai.memory.daily.plist" \
          "$HOME/Library/LaunchAgents/edu.ucsd.tritonai.memory.weekly.plist"
    ```
  - **Windows Task Scheduler (PowerShell):**
    ```powershell
    Unregister-ScheduledTask -TaskName 'TritonAI Memory Daily' -Confirm:$false
    Unregister-ScheduledTask -TaskName 'TritonAI Memory Weekly' -Confirm:$false
    ```
  - **Linux (`crontab -e` or systemd user timers):** Remove any entries targeting `~/.agents/ucsd/data/memory/.memory/prompts/daily-sync.md` or `weekly-cleanup.md`.

  Once background jobs are stopped and any notes you want to keep are migrated, you can remove the old skill folders so recall triggers do not split notes across two vaults.
