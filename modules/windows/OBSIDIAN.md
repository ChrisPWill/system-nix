# Obsidian on a replacement Windows PC

The personal Windows profile offers recovery during `sw --windows --setup`. To run just this step, run `sw --windows --obsidian` from an interactive WSL terminal after updating the profile with `sw`. The installed tasks run in Windows with WSL shut down.

## Before switching PCs

- Check the latest backup logs in `%LOCALAPPDATA%\ObsidianVault`. Compare the last successful pushes with the private repositories. Pause Personal on the old PC and phone before restoring.
- Transfer **Family** including its hidden `.git` directory and the **Local Only** directories inside Career and Journal via private local storage. These copies are required for recovery. Keep them out of this repository.
- Use the same GitHub account on the new PC. In native Windows PowerShell, install the prerequisites if missing and configure Git authentication.

```powershell
winget install --id Git.Git --exact
winget install --id GitHub.cli --exact
winget install --id Obsidian.Obsidian --exact
```

Open a new Windows terminal after installation. Run `gh auth login`, `gh auth setup-git` and `gh auth status`. Check that Git has a commit name and email with `git config user.name` and `git config user.email`. Use your GitHub no-reply address if you want to keep your email private.

## Restore

1. Copy Family to `%USERPROFILE%\Documents\Family` with its Git history. Run the guided recovery. Confirm the account and select which missing vaults to clone. Setup checks repository visibility before cloning and preserves existing directories. It checks the branch, push destination and exclusions before registering tasks. Rerun it after restoring any skipped vault.
2. Restore the two Local Only directories inside their respective vaults. Check that `git check-ignore -- "Local Only/exclusion-test.md"` prints the path in each. Open each vault using **Open folder as vault** in Obsidian.
3. For Personal, enter the existing folder ID shown on the phone. Setup installs the pinned x64 Syncthing and generates a new local identity, with a two-way Personal share and six months of staggered versions. Start **Obsidian Syncthing** in Task Scheduler and open [the local interface](http://127.0.0.1:58644/). The Windows instance uses TCP and QUIC 22001 with automatic port mapping disabled.
4. Compare the restored files with the phone before resuming. Verify the new device ID on both ends, share **Personal Obsidian** with the phone and select that same folder on the phone. Check the phone's ignore rules against the [Windows rules](obsidian/stignore). Resume sync and wait for **Up to Date**. Review any conflicts before editing. [Syncthing device pairing](https://docs.syncthing.net/intro/getting-started.html)

## Verify the tasks

| Vault | Task | History | Log |
| --- | --- | --- | --- |
| Personal | Obsidian Vault Backup | Private GitHub and phone sync | backup.log |
| Writing | Obsidian Writing Backup | Private GitHub | Writing.log |
| Career | Obsidian Career Backup | Private GitHub, excluding Local Only | Career.log |
| Journal | Obsidian Journal Backup | Private GitHub, excluding Local Only | Journal.log |
| Family | Obsidian Family Local History | Local Git | Family.log |

Backups run on sign-in and hourly. Personal requires the Syncthing folder marker before its first backup. Check **Push OK** or **Local history OK** in the corresponding log. A failed push retains the commit for retry. If the remote has advanced, review the histories before reconciling them. Avoid running two backup writers against the same branch.

```powershell
Get-ScheduledTask -TaskName 'Obsidian *' | Select-Object TaskName, State
Get-Content "$env:LOCALAPPDATA\ObsidianVault\backup.log" -Tail 10
```

Existing tasks and a previous backup installation are preserved. To migrate an older installation on the same PC, first disable its tasks, shut down Syncthing from its interface and archive the installation directory privately. Review the old task actions before removing those registrations and running recovery again. Keep the original vaults and their Git histories in place. The desktop rollback only covers desktop configuration. Disable the Obsidian tasks separately to suspend automation.
