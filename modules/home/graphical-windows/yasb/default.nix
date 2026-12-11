{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.windows.programs.yasb;
  yaml = pkgs.formats.yaml {};
  defaults = import ./config.nix {
    glazewm = config.windows.programs.glazewm.enable && config.appApproved.glazewm;
  };
  keys = ["base00" "base01" "base04" "base05" "base0D" "base08"];
  styles =
    builtins.replaceStrings
    (map (name: "var(--${name})") keys)
    (map (name: "#${config.lib.stylix.colors.${name}}") keys)
    (builtins.readFile ./styles.css);
  file = name: {
    root = "profile";
    path = ".config/yasb/${name}";
    owner = "yasb";
    activation = "yasb";
  };
in {
  options.windows.programs.yasb = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Include the native YASB status bar.";
    };
    settings = lib.mkOption {
      inherit (yaml) type;
      default = {};
      description = "Native YASB settings. Override widgets, screens or bars with mkForce where needed.";
    };
  };

  config = lib.mkIf (config.windows.enable && cfg.enable && config.appApproved.yasb) {
    windows = {
      programs.yasb.settings = defaults;
      packages.yasb = {
        id = "AmN.yasb";
        # The release MSI installs to Program Files for all users. WinGet omits its scope.
        scope = "machine";
      };
      files = {
        yasb = file "config.yaml" // {source = yaml.generate "yasb.yaml" cfg.settings;};
        yasb-style = file "styles.css" // {text = styles;};
      };
    };
  };
}
