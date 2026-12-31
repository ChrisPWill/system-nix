{
  config,
  inputs,
  lib,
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
    setup.obsidian = config.appApproved.obsidian && config.appApproved.syncthing && config.appApproved.git && config.appApproved.gh;
    packages = lib.mkIf config.windows.setup.obsidian {
      git = {
        id = "Git.Git";
        scope = "machine";
      };
      gh = {
        id = "GitHub.cli";
        scope = "machine";
      };
      obsidian = {
        id = "Obsidian.Obsidian";
        scope = "user";
      };
    };
    profile = "cwilliams@personal-pc-win";
  };

  nix.package = pkgs.nix;

  # Keep gh authentication and preferences writable, including its Git credential setup.
  home.packages = config.filterApproved {inherit (pkgs) gh;};

  programs = {
    home-manager.enable = true;
    direnv.nix-direnv.enable = config.programs.direnv.enable;
  };
  services.logseq-capture.enable = false;
}
