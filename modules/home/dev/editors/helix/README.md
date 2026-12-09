# Helix Configuration

A Helix configuration aligned with the project's **Hybrid Philosophy** to provide a seamless transition between Helix and Neovim (`meow`).

## 󰘦 Alignment Strategy

- **LSP & Tooling Parity:** Helix is configured to use the same LSPs and formatters as the Neovim setup (e.g., `nixd`, `basedpyright`, `ruff`, `rust-analyzer`).
- **UI/UX Sync:** Visual settings (Relative lines, cursor shapes, theme) should be kept in sync with the Neovim UX to minimize context switching friction.
- **Auto-Formatting:** Enabled by default for all supported languages using the same tools as Neovim.

For Kotlin, Helix uses JetBrains' official alpha `kotlin-lsp` for diagnostics and formatting. The LSP's IntelliJ code-style engine applies the closest EditorConfig settings, including `ij_kotlin_*` properties and EditorConfig files outside source roots. No editor-side `ktlint` formatter or check is configured; repository Gradle lint tasks remain available separately.

Helix starts the server through `kotlin-lsp-managed` (`kotlin-lsp-managed.nix`), which mirrors the Neovim setup: the workspace root is the nearest Gradle or Maven build file rather than the VCS root, each workspace gets its own state directory (separate from Neovim's, so the server's exclusive lock never collides), the heap is raised from the bundled 2g to 6g, and `GRADLE_USER_HOME` is pinned to `~/.gradle`. The wrapper looks for the build file upward from the directory the server is started in. Heap size and the rationale for the rest live in `neovim/docs/kotlin.md`; if you change one editor's values, change the other's.

## 󱄅 Nix Implementation

The configuration is managed in `modules/home/dev/editors/helix/default.nix`. It explicitly:

1.  Declares all necessary LSP and formatter binaries in `home.packages`.
2.  Configures `programs.helix.languages` to map these binaries to their respective languages.
3.  Overrides default styling targets (like Stylix) where necessary to ensure precise manual alignment with the "Hybrid" UX.
