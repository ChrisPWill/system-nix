{
  config,
  lib,
  ...
}: let
  cfg = config.windows.programs.wezterm;
  inherit (config) stylix;
  color = name: "#${config.lib.stylix.colors.${name}}";
  palette = {
    foreground = color "base05";
    background = color "base00";
    cursor_bg = color "base05";
    cursor_fg = color "base00";
    cursor_border = color "base05";
    selection_bg = color "base02";
    selection_fg = color "base05";
    ansi = map color ["base00" "base08" "base0B" "base0A" "base0D" "base0E" "base0C" "base05"];
    brights = map color ["base03" "base08" "base0B" "base0A" "base0D" "base0E" "base0C" "base07"];
  };
  wsl = ["wsl.exe"] ++ lib.optionals (cfg.wslDistribution != null) ["--distribution" cfg.wslDistribution] ++ ["--cd" "~"];
  lua = lib.generators.toLua {};
in {
  options.windows.programs.wezterm = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Include WezTerm in the native Windows desktop.";
    };
    wslDistribution = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "WSL distribution to open. Null uses the Windows default.";
    };
    fontFiles = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default =
        lib.genAttrs (map (style: "FantasqueSansMNerdFontMono-${style}.ttf") ["Regular" "Bold" "Italic" "BoldItalic"])
        (name: "${stylix.fonts.monospace.package}/share/fonts/truetype/NerdFonts/FantasqueSansM/${name}");
      description = "Native terminal font files. Override when changing the Stylix monospace family.";
    };
  };

  config = lib.mkIf (config.windows.enable && cfg.enable && config.appApproved.wezterm) {
    home.desktop.wm.keybinds = [
      {
        key = "cmd+alt+ctrl-t";
        glazewm = "shell-exec wezterm-gui.exe start";
        description = "Open Terminal";
      }
    ];
    windows = {
      packages.wezterm = {
        id = "wez.wezterm";
        scope = "machine";
      };
      files =
        {
          wezterm = {
            root = "profile";
            path = ".wezterm.lua";
            owner = "wezterm";
            text = ''
              local wezterm = require("wezterm")
              local config = (function()
              ${builtins.readFile ./wezterm.lua}
              end)()
              config.macos_window_background_blur = nil
              config.font = wezterm.font(${lua stylix.fonts.monospace.name})
              config.font_dirs = { wezterm.config_dir .. "/.system-nix-fonts" }
              config.font_size = ${toString stylix.fonts.sizes.terminal}
              config.window_background_opacity = ${toString stylix.opacity.terminal}
              config.colors = ${lua palette}
              config.default_prog = ${lua wsl}
              config.launch_menu = {
                { label = "Windows PowerShell", args = { "powershell.exe", "-NoLogo" } },
              }
              return config
            '';
          };
        }
        // lib.mapAttrs' (name: source:
          lib.nameValuePair "wezterm-font-${name}" {
            inherit source;
            root = "profile";
            path = ".system-nix-fonts/${name}";
            owner = "wezterm";
          })
        cfg.fontFiles;
    };
  };
}
