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
  ];

  nix.package = pkgs.nix;

  programs.home-manager.enable = true;
  services.logseq-capture.enable = false;
}
