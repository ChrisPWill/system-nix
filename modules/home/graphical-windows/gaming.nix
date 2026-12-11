{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.windows.desktop;
  enabled = name: config.windows.programs.${name}.enable && config.appApproved.${name};
  components = lib.filter enabled ["glazewm" "yasb" "kanata"];
  flowLauncher = enabled "flow-launcher";
  desktopFile = name: {
    root = "localappdata";
    path = "system-nix/desktop/${name}";
    owner = "desktop";
  };
  gamingShortcut =
    pkgs.runCommand "toggle-gaming-mode.lnk" {
      nativeBuildInputs = [pkgs.python3];
    } ''
      python ${./gaming-shortcut.py} "$out"
    '';
  command = mode:
    lib.replaceStrings ["\n"] ["\r\n"] ''
      @echo off
      "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\system-nix\desktop\desktop.ps1" -Mode ${mode}${lib.optionalString (mode == "Startup") " > \"%LOCALAPPDATA%/system-nix/desktop/startup.log\" 2>&1"}
      exit /b %errorlevel%
    '';
in {
  options.windows.desktop = {
    startOnSignIn = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Start the enabled native desktop components from the user Startup folder.";
    };
    gamingMode = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Provide a native manual mode that stops desktop input hooks and the bar.";
    };
  };
  config = lib.mkIf (config.windows.enable && (components != [] || flowLauncher)) {
    windows.files =
      {
        desktop-script = desktopFile "desktop.ps1" // {source = ./desktop.ps1;};
        desktop-apps = desktopFile "native-apps.ps1" // {source = ../../windows/scripts/native-apps.ps1;};
        desktop-settings =
          desktopFile "desktop.json"
          // {
            text = builtins.toJSON {
              inherit components flowLauncher;
              gaming = cfg.gamingMode;
            };
          };
        desktop-mode = desktopFile "windows-desktop-mode.cmd" // {text = command "Desktop";};
      }
      // lib.optionalAttrs cfg.startOnSignIn {
        desktop-startup = {
          root = "startup";
          path = "system-nix-desktop.cmd";
          owner = "desktop";
          text = command "Startup";
        };
      }
      // lib.optionalAttrs cfg.gamingMode {
        gaming-mode = desktopFile "windows-gaming-mode.cmd" // {text = command "Gaming";};
        toggle-mode = desktopFile "windows-toggle-mode.cmd" // {text = command "Toggle";};
        gaming-shortcut = {
          root = "programs";
          path = "Toggle Gaming Mode.lnk";
          owner = "desktop";
          source = gamingShortcut;
        };
      };
  };
}
