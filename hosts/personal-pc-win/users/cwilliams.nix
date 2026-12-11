{
  inputs,
  pkgs,
  ...
}: {
  disabledModules = [
    ../../../modules/home/ops/sops.nix
  ];

  imports = [
    inputs.self.homeModules.home-shared
    inputs.self.homeModules.standalone
    inputs.self.homeModules.graphical-windows
  ];

  windows = {
    enable = true;
    profile = "cwilliams@personal-pc-win";
  };

  nix.package = pkgs.nix;

  programs.home-manager.enable = true;
  services.logseq-capture.enable = false;
}
