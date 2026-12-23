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

### Moving from `ucsd-memory` and `ucsd-memory-create`

Removing these skills from the catalog leaves installed copies, scheduled jobs and notes in place. Harness's built-in Memory serves Codex agents when enabled. If you use another client or keep Memory off, you can keep your existing installation. The retired skills no longer receive updates.

1. In Harness, open **Settings → Maintenance → Memory**. Check that Memory is on for the intended environment. Under **Manage environments**, choose **Open folder**.
2. Harness does not import the old vault automatically. Review the Markdown notes you want to keep for private details before copying them into `Notes/` in the folder you opened. If OneDrive sync is on, it includes `Notes/`. Leave the originals in place.
3. Start a fresh Codex chat in that environment. Ask about a known fact and verify the answer cites the copied note. Keep the old setup until this works. Removing an old skill or chat does not erase copies in existing summaries or synced files.
4. Stop only the legacy jobs that write to your old vault. Its default location is `~/.agents/ucsd/data/memory` or `%USERPROFILE%\.agents\ucsd\data\memory` on Windows. Check the target before running the commands below.

   - **Harness automations** — Disable the legacy daily sync and weekly cleanup jobs for that vault.
   - **macOS LaunchAgents**
     ```sh
     launchctl bootout "gui/$(id -u)/edu.ucsd.tritonai.memory.daily" 2>/dev/null || true
     launchctl bootout "gui/$(id -u)/edu.ucsd.tritonai.memory.weekly" 2>/dev/null || true
     rm -f "$HOME/Library/LaunchAgents/edu.ucsd.tritonai.memory.daily.plist" \
           "$HOME/Library/LaunchAgents/edu.ucsd.tritonai.memory.weekly.plist"
     ```
   - **Windows Task Scheduler (PowerShell)**
     ```powershell
     Unregister-ScheduledTask -TaskName 'TritonAI Memory Daily' -Confirm:$false
     Unregister-ScheduledTask -TaskName 'TritonAI Memory Weekly' -Confirm:$false
     ```
   - **Linux (`crontab -e` or systemd user timers)** — Remove any entries targeting `~/.agents/ucsd/data/memory/.memory/prompts/daily-sync.md` or `weekly-cleanup.md`.

5. Remove only `ucsd-memory` and `ucsd-memory-create` through **Settings → Skills** or from their installation folders. Check the Codex home's `skills/` directory, `~/.agents/skills/`, `~/.agents/ucsd/skills/` and repository-local `.agents/skills/`. Leave Harness's generated `tritonai-memory-*` skills in place.
