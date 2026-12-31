# Native Windows desktop

The `personal-pc-win` profile builds GlazeWM, YASB, Kanata and WezTerm settings in WSL. Windows PowerShell copies them to native user directories. GlazeWM, YASB, Kanata and Flow Launcher run during ordinary Windows use with WSL shut down. WezTerm starts WSL when it opens a Linux shell, and also offers a native Windows PowerShell session.

## First deployment

Keep this repository on the WSL filesystem. Run `sw` once to install the current wrapper, then run the guided setup from an interactive WSL terminal. Use a terminal other than native WezTerm if it has been holding `.wezterm.lua` open.

```sh
sw --windows --setup
```

The personal profile includes [Obsidian, vault sync and backups](../../windows/OBSIDIAN.md) in this setup. It checks for existing vaults and asks before cloning each missing private repository.

Setup skips apps that WinGet already detects and asks before launching each missing installer. It waits for the installer and checks the app again. For machine-wide apps, finish any installer dialogs and review the Windows administrator prompt as it appears. The GlazeWM install asks WinGet to exclude Zebar. Setup omits the scope filter on machine-wide installers so WinGet can select YASB's MSI, whose manifest omits scope. [WinGet install](https://learn.microsoft.com/en-us/windows/package-manager/winget/install)

Setup can copy the pinned Kanata GUI WinIOv2 executable on x64 Windows. It keeps any existing `kanata.exe` and walks you through adding the right binary on other architectures. It also walks through sign-in settings, shows the file changes for approval, and offers to start the desktop and open Flow Launcher settings. Quit at a prompt and rerun setup to resume. Package installations and the Kanata executable remain in place after configuration rollback. [Kanata v1.12.0](https://github.com/jtroo/kanata/releases/tag/v1.12.0), [Flow Launcher usage](https://github.com/Flow-Launcher/docs/blob/main/usage-tips.md)

WezTerm uses the Windows default WSL distribution. Set `windows.programs.wezterm.wslDistribution` to its exact name to select a different one. [WezTerm launch configuration](https://wezterm.org/config/launch.html)

The bundle provides Fantasque Sans Mono Nerd Font to native WezTerm in its private font directory. To use the same font in other Windows applications, select the four fonts in `%USERPROFILE%\.system-nix-fonts` in Explorer and install them for your Windows user. [WezTerm font directories](https://wezterm.org/config/lua/config/font_dirs.html)

## Commands

| Command                   | Effect                                                                                              |
| ------------------------- | --------------------------------------------------------------------------------------------------- |
| `sw`                      | Switch Home Manager as usual.                                                                       |
| `sw --windows --setup`    | Guide first-time provisioning, verify installs, deploy files, and offer to start the desktop.       |
| `sw --windows --build`    | Build the sealed bundle and print its store path.                                                   |
| `sw --windows --dry-run`  | Check package status, show proposed file changes and surface conflicts.                             |
| `sw --windows`            | Deploy files and reload running apps whose managed configuration changed.                           |
| `sw --windows --install`  | Install missing, declared user-scope packages, then deploy.                                         |
| `sw --all`                | Switch Home Manager, then deploy Windows configuration.                                             |
| `sw --windows --rollback` | Recover an interrupted generation or undo the last recorded deployment. Add `--dry-run` to preview. |

You can also run the wizard directly from WSL before switching Home Manager.

```sh
bundle=$(nix build --no-link --print-out-paths '.#homeConfigurations."cwilliams@personal-pc-win".config.windows.bundle')
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$bundle/setup.ps1")"
```

The wrapper passes a Windows path to PowerShell using `wslpath`. Its script policy applies to the PowerShell invocation. Windows applications load their files from NTFS once deployed. Save the path of a known-good bundle if you want to invoke its `rollback.ps1` from Windows PowerShell while the current Nix configuration cannot build. You can also store a copy of a trusted bundle on NTFS for use when WSL is unavailable. [WSL interoperability](https://learn.microsoft.com/en-us/windows/wsl/filesystems#run-windows-tools-from-linux)

## Keybindings

Caps Lock taps Escape, holds left Win+Alt, and double-tap-holds left Win+Alt+Shift. Tap it three times quickly to toggle Caps Lock. In the table, **Leader** means the held chord. To add Ctrl, hold Ctrl while using the Leader. Right Alt (AltGr) stays outside the Leader chord.

| Keys                                            | Action                                                                       |
| ----------------------------------------------- | ---------------------------------------------------------------------------- |
| Leader + H/J/L or Left/Right, Leader + Ctrl + K | Focus left/down/right or up with Ctrl+K.                                     |
| Shifted Leader + H/J/K/L or arrows              | Move the focused window.                                                     |
| Leader + 1–9, Q/W/E/A/S                         | Select workspaces 1–14.                                                      |
| Leader + Ctrl + D, or Leader + P                | Select workspace 15.                                                         |
| Shifted Leader + 1–9, Q/W/E/A/S/D               | Move the focused window to workspaces 1–15.                                  |
| Leader + U/I or Page Down/Page Up               | Focus the next or previous active workspace.                                 |
| Leader + Ctrl + U/I or Down/Up                  | Move the window to the next or previous workspace.                           |
| Leader + Ctrl + H/L or Left/Right               | Focus monitor 0/1 in GlazeWM's monitor order.                                |
| Shifted Leader + Ctrl + H/J/K/L                 | Move the workspace to a monitor in that direction.                           |
| Leader + F, Shifted Leader + F                  | Toggle maximized or borderless fullscreen.                                   |
| Shifted Leader + T, Shifted Leader + V          | Toggle floating, or cycle focus between tiling, floating and fullscreen.     |
| Leader + Minus/Equals, with Shift for height    | Shrink or grow by 10%.                                                       |
| Leader + Backspace                              | Close the focused window.                                                    |
| Leader + Ctrl + T/R/B/M                         | Open WezTerm, Flow Launcher, the default browser at Google, or Task Manager. |
| Leader + Period/Comma, Shifted Leader + N       | Open Explorer, Windows Settings, or Notepad.                                 |
| Leader + Space                                  | Switch between side-by-side and stacked tiling.                              |
| Shifted Leader + /                              | Open the generated shortcut guide.                                           |
| Shifted Leader + R                              | Reload GlazeWM.                                                              |
| Win + V, Win + L                                | Open Windows Clipboard History or lock the screen.                           |

Windows reserves several Win+Alt chords for Game Bar, Snap, the calendar and the microphone. GlazeWM handles the workspace number chords with its desktop keyboard hook. Verify them on your keyboard layout, including the OEM punctuation keys and the taskbar jump-list chords. GlazeWM uses split tiling. Column consumption, preset column widths, the overview, and the WSL notes capture service are deferred. Win+V may prompt you to enable clipboard history. [GlazeWM configuration](https://github.com/glzr-io/glazewm#config-documentation), [Windows keyboard shortcuts](https://support.microsoft.com/en-us/accessibility/windows/keyboard-shortcuts-in-windows)

## Gaming mode

Press **Ctrl+Alt+Shift+G** or search Start for **Toggle Gaming Mode**. The Start menu shortcut works with the desktop apps stopped. You can also run `windows-gaming-mode.cmd`, `windows-desktop-mode.cmd`, or `windows-toggle-mode.cmd` from `%LOCALAPPDATA%\system-nix\desktop`. Sign out and back in if Explorer has yet to pick up the shortcut key.

Gaming mode stops managed Kanata, asks YASB and GlazeWM to exit, and waits for the processes to close. Start it before opening a game. The desktop command restores the components that were running when you entered gaming mode. The selection persists across sign-ins. If a stop or restore fails, address the reported app and rerun that mode. Flow Launcher opens on demand. Use its tray **Exit** command before gaming if its own hotkeys or plugins are active.

Kanata and GlazeWM use user-space keyboard hooks. Games with raw input, elevated windows or anti-cheat can still behave differently with those apps running. Test the physical Caps Lock key and fullscreen behaviour in gaming mode before relying on it. GlazeWM excludes the Steam and Epic launcher windows, Game Bar, YASB, Flow Launcher, and browser picture-in-picture by default. Leave gaming mode on for titles where you want the desktop hooks absent. Driver, HDR, VRR, DLSS, fullscreen and anti-cheat settings stay under Windows and game control. Windhawk is deferred because its mods run in target processes and there is no selected shell change that justifies adding injection to this baseline. [Kanata Windows backends](https://github.com/jtroo/kanata/releases), [Windhawk injection targets](https://github.com/ramensoftware/windhawk/wiki/Injection-targets-and-critical-system-processes)

## Overrides and recovery

- Set `windows.programs.<app>.enable = false` to omit individual apps. Set `windows.desktop.startOnSignIn = false` to remove the managed Startup entry, or `windows.desktop.gamingMode = false` to omit the gaming and toggle commands. The profile also honours the application approval gates.
- Set `windows.programs.glazewm.settings` or `windows.programs.yasb.settings` in the host profile. Use `lib.mkForce` for keys or lists you want to replace. For YASB, change `bars.desktop.screens` or `bars.desktop.widgets` to choose monitors and layout. If the GPU widget picks the wrong adapter, set `widgets.gpu.options.gpu_index`. Right-click the default GPU widget to show temperature on drivers that report it. CPU, memory and network sample every five seconds, and GPU every ten. [YASB configuration](https://docs.yasb.dev/v2/configuration), [GPU widget](https://docs.yasb.dev/v2/widgets/gpu)
- Set `stylix.override` or change the shared Stylix theme to update the native accents and terminal palette on the next deployment. If changing the monospace family, point `windows.programs.wezterm.fontFiles` to its font files. Flow Launcher's theme remains a preference selected in its UI.
- If GlazeWM or YASB loads a different file, check `GLAZEWM_CONFIG_PATH` and `YASB_CONFIG_HOME`. The bundle uses upstream default destinations. Use `yasbc --config` and `yasbc log` to inspect YASB. Reloads apply only when the app is running and its managed files changed. After changing the Kanata configuration, exit Kanata from its tray menu and run Desktop mode to start it again.
- Existing or modified files require an explicit `--force` before deployment replaces them. The generation keeps their previous contents. Rollback checks hashes before writing and removes files that the generation created if they still match. Review any edit that the rollback reports before overriding it with `--force`. Re-sign in after removing a startup entry or restoring a generation from before an app had managed configuration.
- Deployment history lives in `%LOCALAPPDATA%\system-nix\deployment`. The default retains five generations, adjustable through `windows.retainGenerations`. `current.json` points to the latest completed and any pending generation. The generation records file hashes, backups and package results. If deployment fails or is interrupted after it starts writing, use `sw --windows --rollback`, correct the reported problem, and deploy again. Pre-existing files from a removed declaration are left in place. Files created by the bundle are removed when their declarations disappear and their hashes still match.
- WinGet reports version mismatches and installation errors. Make deliberate upgrades, downgrades and machine-wide installations outside the ordinary switch. Removing a declaration leaves the application installed. Rollback restores file configuration only. [WinGet list and install](https://learn.microsoft.com/en-us/windows/package-manager/winget/list)

If Windows reports it could not replace a file, use the destination in the error to identify the app or editor holding it open. For `.wezterm.lua`, save your terminal work and exit native WezTerm. Run rollback for the pending generation, then retry from another terminal. The deployer retries short-lived file locks and writes the sign-in entry after the app files. [Windows file replacement errors](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-replacefilew)

## How it fits together

The Blueprint host imports this Home Manager module explicitly and exposes `config.windows.bundle`. The desktop domain supplies shared workspace keys, GlazeWM and WezTerm. Kanata uses the same leader configuration as the other hosts. Native app modules declare packages, files and known reload actions. The bundle seals its payload hashes and source identity without a deployment timestamp.

PowerShell validates destinations against Windows known folders, case-insensitive collisions and reparse points. It journals file changes and backups before replacing files and supports recovery from an interrupted batch. WinGet handles provisioning. WinGet Configuration could provision apps through DSC, but the file checks, change-aware reloads and rollback would still need a backend. The direct WinGet workflow keeps those behaviours in one place. [WinGet Configuration](https://learn.microsoft.com/en-us/windows/package-manager/configuration/)

## Verification

Run `nix build .#checks.x86_64-linux.windows-config` from WSL. The check builds the bundle, parses the generated data and configurations, tests application approval and path validation, verifies workspace keys and Stylix propagation, and runs PowerShell fixtures for setup, deployment and mode changes. The setup fixture covers installer failure and manual retry, interrupted setup, replacement approval, and rerunning setup with the apps installed. These fixtures also run in Windows PowerShell with `-Bundle` pointing to the generated bundle. They use disposable directories and mock installers and application commands.

A live smoke test still needs to verify installer prompts, application parsing and reloads, native sign-in startup, the Caps Lock timings and reserved shortcuts, reconnecting the bar to GlazeWM, WSL and PowerShell tabs in WezTerm, and stopping and restoring the desktop before a fullscreen game. To verify independence from WSL, close the WezTerm WSL panes and shut down WSL from Windows during that test.
