# .system-nix

[![NixOS](https://img.shields.io/badge/NixOS-unstable-blue.svg?logo=nixos&logoColor=white)](https://nixos.org)
[![nix-darwin](https://img.shields.io/badge/nix--darwin-unstable-blue.svg?logo=apple&logoColor=white)](https://github.com/LnL7/nix-darwin)
[![Home Manager](https://img.shields.io/badge/Home%20Manager-unstable-blue.svg?logo=nixos&logoColor=white)](https://github.com/nix-community/home-manager)
[![Neovim LSP](https://github.com/ChrisPWill/system-nix/actions/workflows/neovim-lsp.yml/badge.svg?branch=master)](https://github.com/ChrisPWill/system-nix/actions/workflows/neovim-lsp.yml)
[![Installer ISO](https://github.com/ChrisPWill/system-nix/actions/workflows/installer-iso.yml/badge.svg?branch=master)](https://github.com/ChrisPWill/system-nix/actions/workflows/installer-iso.yml)
[![Last Commit](https://img.shields.io/github/last-commit/ChrisPWill/system-nix?logo=git&logoColor=white)](https://github.com/ChrisPWill/system-nix/commits/master)

A **Domain-Driven** Nix system configuration managed with [numtide/blueprint](https://github.com/numtide/blueprint). This repository provides a unified, "Intent-over-Syntax" approach for NixOS, nix-darwin, and Home Manager across personal and work environments.

---

## 🧭 Quick Links

| Guide                                    | Description                                                                   |
| :--------------------------------------- | :---------------------------------------------------------------------------- |
| **[INSTALLATION.md](./INSTALLATION.md)** | Fast macOS bootstrap, platform setup, Windows VM notes, and ISO installation. |
| **[AGENTS.md](./AGENTS.md)**             | **Developer Guide:** Architectural mandates and conventions.                  |
| **[SECRETS.md](./SECRETS.md)**           | Guide for managing encrypted secrets with `sops-nix`.                         |
| **[PERFORMANCE.md](./PERFORMANCE.md)**   | Instructions for profiling evaluation and system speed.                       |

---

## 🏗️ Architecture: Intent Over Syntax

Following a **Domain-Driven Design (DDD)** approach, configuration is organized by the user's **intent**—what they are trying to achieve—rather than Nix-specific implementation details.

### 🌐 Functional Domains

- 🛠️ **[core/](./modules/home/core)**: Foundational shell, prompts, and fonts.
- 🐚 **[cli/](./modules/home/cli)**: Modern enhancements to the standard Unix toolset.
- 💻 **[dev/](./modules/home/dev)**: Engineering environment (Editors, VCS, Multiplexers).
- ⚙️ **[ops/](./modules/home/ops)**: System administration, monitoring, search, and secrets tooling.
- 🖥️ **[desktop/](./modules/home/desktop)**: Cross-platform GUI applications, terminals, and macOS window management.
- 🐧 **[graphical-nixos/](./modules/home/graphical-nixos)**: Niri, DankMaterialShell, and Linux desktop integration.
- 🧠 **[knowledge/](./modules/home/knowledge)**: Note-taking and information organization.
- 🎬 **[media/](./modules/home/media)**: Multimedia processing and entertainment.
- 🤖 **[ai/](./modules/home/ai)**: Coding agents, AI command-line workflows, and local LLM services.

---

## 🖥️ Machine Matrix

| Hostname                  | OS                    | Role                                                                                                                        |
| :------------------------ | :-------------------- | :-------------------------------------------------------------------------------------------------------------------------- |
| `cwilliams-laptop`        | **NixOS**             | Primary Personal Machine (CachyOS kernel, Niri).                                                                            |
| `cwilliams-work-laptop`   | **macOS**             | Work Environment (nix-darwin).                                                                                              |
| `cwilliams-intuit-laptop` | **macOS**             | Locked-down work laptop; Home Manager first, nix-darwin later. See [its README](./hosts/cwilliams-intuit-laptop/README.md). |
| `personal-pc-win`         | **Windows 11 + WSL2** | Native GlazeWM desktop and standalone Home Manager. See [Windows desktop](./modules/home/graphical-windows/README.md).      |
| `installer`               | **ISO**               | Custom installation media with pre-baked settings.                                                                          |

---

## 🤖 Automation

- A daily GitHub Actions workflow, [`installer-iso.yml`](./.github/workflows/installer-iso.yml), builds `.#nixosConfigurations.installer.config.system.build.isoImage` and uploads the resulting ISO as a workflow artifact.
- The workflow skips the build when the current default-branch `HEAD` matches the commit from the previous completed installer ISO run.
- Manual dispatch supports a `force` toggle when a rebuild is needed without a new commit.

---

## ✨ Key Features

### ⌨️ Global Leader

The system implements a **Global Leader** capability using **Kanata** for hardware-level keyboard layers, with platform window-manager bindings handled by **skhd/OmniWM** on macOS, **Niri** on NixOS, and **GlazeWM** on Windows.

- **Caps Lock** acts as the Leader: **Tap** for `Esc`, **Hold** for `Win/Cmd+Alt`, **Double-tap hold** for `Win/Cmd+Alt+Shift`, and **Triple tap** to toggle Caps Lock.
- This enables consistent, mnemonic hotkeys across all environments.

### 🌓 Hybrid Development Philosophy

- **Neovim & Helix Parity:** Neovim (`meow`) uses Helix-inspired navigation (`g` prefix) and selection modes while retaining its native "Verb-Noun" model.
- **Unified Tooling:** Both editors share synchronized LSPs (nixd, ruff, etc.) and themes for zero-friction switching.

### 🏗️ Project Templates

Bootstrap new projects instantly using pre-configured flake templates:

```bash
# List all flake outputs, including templates
nix flake show

# Initialize a new project
nix flake init -t .#rust-simple
```

### 🧰 Modern Workflows

- **[envoluntary](https://github.com/dfrankland/envoluntary):** A direnv-like matcher used for work-project development shells without per-project Nix files.
- **Jujutsu (`jj`):** The preferred VCS for this repository (supports git operations with a more powerful model).

---

## 🚀 Common Commands

| Alias       | Command                | Description                                         |
| :---------- | :--------------------- | :-------------------------------------------------- |
| `sw`        | `nh <platform> switch` | Smart switch using this flake and the current host. |
| `nd <name>` | `nix develop .#<name>` | Enter a devshell (e.g., `nd node24`).               |

---

## 🤝 Contribution & Development

This repository uses [numtide/blueprint](https://github.com/numtide/blueprint), which automatically exports NixOS configurations, Home Manager profiles, and devshells based on the folder structure.

Please refer to **[AGENTS.md](./AGENTS.md)** for detailed contribution rules and architectural mandates before submitting changes.
