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

Removing these skills from the catalog leaves installed copies, scheduled jobs and notes in place. When enabled, built-in Memory lets Codex use notes from the current Harness environment. You can keep the old skills for use in other clients. Turning off Harness Memory does not switch Codex back to the old vault. The retired skills no longer receive updates.

1. In Harness, open **Settings → Maintenance → Memory**. Check that Memory is on for the intended environment. Under **Manage environments**, choose **Open folder**.
2. Find your old vault. The default is `~/.agents/ucsd/data/memory` on macOS and Linux or `%USERPROFILE%\.agents\ucsd\data\memory` on Windows. If you chose a custom location, use the `root` recorded in that vault's `.memory/config.json` for all steps below.
3. Harness does not import the old vault automatically. Review the Markdown notes you want to keep for private details. Copy them into `Notes/` in the folder you opened, keeping the originals intact. If OneDrive sync is on, it includes `Notes/`.
4. Start a fresh Codex chat in that environment. Ask about a known fact and verify the answer cites the copy in `Notes/`. Keep the old setup until this works. Removing an old skill or chat does not erase copies in existing summaries or synced files.
5. Check the target of each scheduled job. Stop only the legacy jobs that write to your old vault. Use the commands below only for jobs you installed under those names. Let any active writes finish first.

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
     foreach ($name in 'TritonAI Memory Daily', 'TritonAI Memory Weekly') {
         $task = Get-ScheduledTask -TaskPath '\' -TaskName $name -ErrorAction SilentlyContinue
         if ($task) {
             $task | Disable-ScheduledTask -ErrorAction Stop | Out-Null
             $task | Stop-ScheduledTask -ErrorAction Stop
             $task | Unregister-ScheduledTask -Confirm:$false
         }
     }
     ```
   - **Linux (`crontab -e` or systemd user timers)** — Remove cron entries or stop and disable systemd user timers that run `.memory/prompts/daily-sync.md` or `.memory/prompts/weekly-cleanup.md` under your configured vault root, including custom locations. For each matching timer, run `systemctl --user disable --now <name>.timer` with its actual unit name.

6. Verify that no legacy job is still running. Check the old vault for any notes that changed during migration and copy any updates you want to keep. Remove only `ucsd-memory` and `ucsd-memory-create` through **Settings → Skills** or from their installation folders. Check the Codex home's `skills/` directory, `~/.agents/skills/`, `~/.agents/ucsd/skills/` and repository-local `.agents/skills/`. Leave Harness's generated `tritonai-memory-*` skills in place.
