{
  config,
  lib,
  pkgs,
  ...
}: let
  flake = lib.escapeShellArg config.nixConfigDir;
  attribute = lib.escapeShellArg ''homeConfigurations.${builtins.toJSON config.windows.profile}.config.windows.bundle'';
in {
  config = lib.mkIf config.windows.enable {
    dev.nix.windowsSwitch = pkgs.writeShellApplication {
      name = "windows-switch";
      runtimeInputs = [config.nix.package];
      text = ''
        build_only=false
        setup=false
        obsidian=false
        args=()
        for arg in "$@"; do
          case "$arg" in
            --build) build_only=true ;;
            --setup) setup=true ;;
            --obsidian) setup=true; obsidian=true ;;
            --dry-run) args+=(-DryRun) ;;
            --install) args+=(-Install) ;;
            --rollback) args+=(-Rollback) ;;
            --force) args+=(-Force) ;;
            *)
              printf 'Usage: windows-switch [--setup | --obsidian | --build | --dry-run | --install | --rollback] [--force]\n' >&2
              exit 2 ;;
          esac
        done

        if "$setup" && { "$build_only" || (( ''${#args[@]} )); }; then
          printf '%s\n' '--setup takes no other options.' >&2
          exit 2
        fi
        if "$setup" && ! test -t 0; then
          printf '%s\n' 'Run --setup from an interactive WSL terminal.' >&2
          exit 2
        fi
        if "$build_only" && (( ''${#args[@]} )); then
          printf '%s\n' '--build takes no other options.' >&2
          exit 2
        fi
        bundle=$(nix build --no-link --print-out-paths "${flake}/.#"${attribute})
        if "$build_only"; then
          printf '%s\n' "$bundle"
          exit
        fi

        for exe in wslpath powershell.exe; do
          if ! command -v "$exe" >/dev/null; then
            printf 'Windows deployment requires WSL interoperability (%s missing).\n' "$exe" >&2
            exit 1
          fi
        done
        if "$setup"; then
          script=$(wslpath -w "$bundle/setup.ps1")
          if "$obsidian"; then
            exec powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "$script" -Obsidian
          fi
          exec powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "$script"
        fi
        script=$(wslpath -w "$bundle/deploy.ps1")
        exec powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$script" "''${args[@]}"
      '';
    };
  };
}
