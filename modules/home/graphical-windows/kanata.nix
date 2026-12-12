{
  config,
  lib,
  pkgs,
  ...
}: {
  imports = [../../kanata/global-leader.nix];
  options.windows.programs.kanata.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Include the native Kanata global leader configuration.";
  };
  config = lib.mkIf (config.windows.enable && config.windows.programs.kanata.enable && config.appApproved.kanata) {
    windows.setup.kanataX64 =
      pkgs.runCommand "kanata-windows-x64-1.12.0.exe" {
        nativeBuildInputs = [pkgs.unzip];
      } ''
        unzip -p ${pkgs.fetchurl {
          url = "https://github.com/jtroo/kanata/releases/download/v1.12.0/windows-binaries-x64.zip";
          hash = "sha256-E5R+14z6MoS/74VOPFQsdKs2Yja3L9n34Dn4Y43urZ0=";
        }} kanata_windows_gui_winIOv2_x64.exe > "$out"
      '';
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
