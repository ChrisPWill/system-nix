{
  config,
  lib,
  ...
}: {
  imports = [../../kanata/global-leader.nix];
  options.windows.programs.kanata.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Include the native Kanata global leader configuration.";
  };
  config = lib.mkIf (config.windows.enable && config.windows.programs.kanata.enable && config.appApproved.kanata) {
    windows.files = {
      kanata = {
        root = "localappdata";
        path = "system-nix/desktop/kanata.kbd";
        owner = "kanata";
        text = ''
          (defcfg
            ${config.kanata.globalLeader.defcfg}
          )
          ${config.kanata.globalLeader.config}
        '';
      };
      kanata-start = {
        root = "localappdata";
        path = "system-nix/desktop/kanata-start.ps1";
        owner = "kanata";
        source = ./kanata-start.ps1;
      };
    };
  };
}
