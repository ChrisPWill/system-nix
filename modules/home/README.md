# Home Configuration Architecture

This directory implements a **Domain-Driven Design (DDD)** approach to Home Manager configuration.

## Philosophy

### 1. Intent over Syntax

Configuration is organized by the user's **intent**—what they are trying to achieve—rather than Nix-specific implementation details. Whether a tool is installed via a simple package list or a complex program module, it is grouped with other tools that serve the same functional purpose.

### 2. Compositional Orchestration

Each domain directory contains an entry point (usually `default.nix`) that acts as an orchestrator, composing the various components within that domain. This keeps the top-level configuration clean and focused on high-level domain toggling.

### 3. Encapsulation

Tool-specific settings, plugins, and init scripts are encapsulated within their respective domain modules. This ensures that configuration logic remains localized and that removing a tool or domain cleans up all associated logic automatically.

## Domain Definitions

- **[core/](./core)**: The foundational shell environment, prompts, and system-wide font declarations.
- **[cli/](./cli)**: Modern enhancements to the standard Unix toolset, providing high-performance and feature-rich command-line utilities.
- **[dev/](./dev)**: The primary software engineering environment, including text editors, multiplexers, and version control systems.
- **[ops/](./ops)**: Operational utilities for system administration, process monitoring, and advanced filesystem manipulation.
- **[knowledge/](./knowledge)**: The "Second Brain" domain, focused on information ingestion, note-taking, and long-term knowledge organization. Logseq is installed here, while the Logseq Capture service is opt-in via `services.logseq-capture.enable` in a host or role module.
- **[media/](./media)**: Digital signal processing and leisure-focused applications for multimedia manipulation and entertainment.
- **[desktop/](./desktop)**: Cross-platform graphical applications, terminal emulators, and macOS window management through OmniWM/skhd.
- **[graphical-nixos/](./graphical-nixos)**: NixOS Home Manager integration for Niri, DankMaterialShell, portals, and Linux desktop applications. Hosts import this explicitly rather than through `home-shared.nix`.
- **[graphical-windows/](./graphical-windows)**: Native Windows shell, sign-in startup, and gaming mode. The WSL host imports this explicitly. GlazeWM and WezTerm live in the shared desktop domain.
- **[ai/](./ai)**: Integration and orchestration of artificial intelligence services and local machine learning models.

## Role and Host Modules

- **`personal-machine.nix`**: Sets the `isPersonalMachine` role flag consumed by domain modules. Work hosts get `isWorkMachine` from `sequence/`.
- **`approvedApps`** (from [`modules/shared/approved-apps.nix`](../shared/approved-apps.nix), imported by both Home Manager and nix-darwin): Locked-down machines, such as `cwilliams-intuit-laptop`, list the apps IT has approved, one name per tool, command-line tools included. Unset, every app is installed. Modules check `config.appApproved.<name>` or use `config.filterApproved` for package lists, and every new tool goes in the `gatedApps` list. `checks/approved-apps.nix` fails if a tool installs without a gate.
- **`standalone.nix`**: Adds Stylix and shared theming for standalone Home Manager profiles such as WSL2.
- **[sequence/](./sequence)**: Applies the employer-specific work role, email, GitHub settings, and envoluntary mappings.
