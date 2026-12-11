{
  config,
  lib,
  ...
}: {
  options.windows.programs.flow-launcher.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Provision native Flow Launcher and expose it through GlazeWM.";
  };

  config = lib.mkIf (config.windows.enable && config.windows.programs.flow-launcher.enable && config.appApproved.flow-launcher) {
    windows.packages.flow-launcher = {
      id = "Flow-Launcher.Flow-Launcher";
      scope = "user";
    };
    home.desktop.wm.keybinds = [
      {
        key = "cmd+alt+ctrl-r";
        glazewm = ''shell-exec --hide-window powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%LOCALAPPDATA%/system-nix/desktop/desktop.ps1" -Mode Launcher'';
        description = "Application Launcher";
      }
    ];
  };
}
