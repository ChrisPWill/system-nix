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
        args=()
        for arg in "$@"; do
          case "$arg" in
            --build) build_only=true ;;
            --dry-run) args+=(-DryRun) ;;
            --install) args+=(-Install) ;;
            --rollback) args+=(-Rollback) ;;
            --force) args+=(-Force) ;;
            *)
              printf 'Usage: windows-switch [--build | --dry-run | --install | --rollback] [--force]\n' >&2
              exit 2 ;;
          esac
        done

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
        script=$(wslpath -w "$bundle/deploy.ps1")
        exec powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$script" "''${args[@]}"
      '';
    };
  };
}
