{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.windows.programs.glazewm;
  wm = config.home.desktop.wm;
  yaml = pkgs.formats.yaml {};
  color = name: "#${config.lib.stylix.colors.${name}}";
  glazeBindings = lib.filter (bind: bind.glazewm != null) wm.keybinds;
  sharedBindings =
    map (bind: {
      bindings = [(wm.lib.toGlazeKey bind.key)];
      commands = [bind.glazewm];
    })
    glazeBindings;
  keys = lib.concatMap (bind: map (key: lib.concatStringsSep "+" (lib.sort builtins.lessThan (lib.splitString "+" (lib.toLower key)))) bind.bindings) cfg.settings.keybindings;
in {
  imports = [../shared-keybinds.nix];

  options.windows.programs.glazewm = {
    settings = lib.mkOption {
      inherit (yaml) type;
      default = {};
      description = "Native GlazeWM settings. Override individual keys using mkForce where needed.";
    };
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Include GlazeWM in the native Windows desktop.";
    };
  };

  config = lib.mkIf (config.windows.enable && cfg.enable && config.appApproved.glazewm) {
    home.desktop.wm.keybinds = [
      {
        key = "cmd+alt+shift-r";
        glazewm = "wm-reload-config";
        description = "Reload GlazeWM";
      }
    ];
    windows = {
      programs.glazewm.settings = {
        general = {
          startup_commands = [];
          shutdown_commands = [];
          config_reload_commands = [];
          focus_follows_cursor = false;
          cursor_jump.enabled = false;
        };
        gaps = {
          scale_with_dpi = true;
          inner_gap = "4px";
          outer_gap = {
            top = "4px";
            right = "4px";
            bottom = "4px";
            left = "4px";
          };
        };
        window_effects = {
          focused_window.border = {
            enabled = true;
            color = color "base0D";
          };
          other_windows.border = {
            enabled = true;
            color = color "base03";
          };
        };
        workspaces = map (name: {inherit name;}) wm.lib.workspaceNames;
        window_rules = import ./window-rules.nix;
        keybindings = sharedBindings;
      };
      packages.glazewm = {
        id = "glzr-io.glazewm";
        scope = "machine";
        # The upstream bundle defaults to including Zebar alongside GlazeWM.
        setupInstallerOptions = ["Custom_InstallZebar=0"];
      };
      files = {
        glazewm = {
          root = "profile";
          path = ".glzr/glazewm/config.yaml";
          owner = "glazewm";
          activation = "glazewm";
          source = assert lib.assertMsg (lib.length keys == lib.length (lib.unique keys)) "Duplicate GlazeWM keybinding.";
            yaml.generate "glazewm.yaml" cfg.settings;
        };
        glazewm-shortcuts = {
          root = "localappdata";
          path = "system-nix/desktop/glazewm-shortcuts.txt";
          owner = "glazewm";
          text = import ./shortcut-guide.nix {
            inherit lib;
            bindings = glazeBindings;
            inherit (config.windows.desktop) gamingMode;
          };
        };
      };
    };
  };
}
