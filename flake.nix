{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # https://github.com/numtide/blueprint
    # Used for managing flake via standard folder structure
    blueprint.url = "github:numtide/blueprint";
    blueprint.inputs.nixpkgs.follows = "nixpkgs";

    envoluntary = {
      # https://github.com/dfrankland/envoluntary
      # direnv-like matcher that avoids needing to create gitignored nix files in projects
      url = "github:dfrankland/envoluntary";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # https://github.com/ivankovic/omnidiff
    # Syntax-aware diff viewer; not in nixpkgs. AGPL-3.0-only.
    omnidiff = {
      url = "github:ivankovic/omnidiff";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Darwin things
    nix-darwin.url = "github:LnL7/nix-darwin";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    nix-homebrew.url = "github:zhaofengli-wip/nix-homebrew";
    # Wraps nixpkgs .app bundles in trampolines so Spotlight, the Dock and
    # TCC permissions keep working across store path changes. Without it,
    # GUI apps installed from nixpkgs are worse than their Homebrew casks.
    mac-app-util.url = "github:hraban/mac-app-util";
    mac-app-util.inputs.nixpkgs.follows = "nixpkgs";
    # Held back: later cl-nix-lite fetches closer-mop from codeberg.org,
    # which returns 403 on this network, so the sbcl build behind
    # mac-app-util fails. Unpin once codeberg is reachable again.
    mac-app-util.inputs.cl-nix-lite.url = "github:hraban/cl-nix-lite/eb584721e5e799bafe0c6210a8a1a398f90e8ac0";

    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    # Migrating to nixCats
    nixCats.url = "github:BirdeeHub/nixCats-nvim";

    niri.url = "github:sodiboo/niri-flake";
    niri.inputs.nixpkgs.follows = "nixpkgs";

    dankMaterialShell.url = "github:AvengeMedia/DankMaterialShell";
    dankMaterialShell.inputs.nixpkgs.follows = "nixpkgs";
    dankGreeter.url = "github:AvengeMedia/dank-greeter";
    dankGreeter.inputs.nixpkgs.follows = "nixpkgs";

    stylix.url = "github:nix-community/stylix";
    stylix.inputs.nixpkgs.follows = "nixpkgs";

    treefmt-nix.url = "github:numtide/treefmt-nix";
    treefmt-nix.inputs.nixpkgs.follows = "nixpkgs";

    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    nix-monitor.url = "github:antonjah/nix-monitor";

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    knowledge-base.url = "github:ChrisPWill/knowledge-base";
    knowledge-base.inputs.nixpkgs.follows = "nixpkgs";

    # Agent skill collections, linked into each harness by
    # modules/home/ai/shared-skills.nix.
    skills-janestreet = {
      url = "github:janestreet/agent_skills";
      flake = false;
    };
    skills-mattpocock = {
      url = "github:mattpocock/skills";
      flake = false;
    };

    plugins-neotest-kotlin = {
      url = "github:codymikol/neotest-kotlin";
      flake = false;
    };
  };

  # Load config via blueprint https://github.com/numtide/blueprint
  outputs = inputs:
    inputs.blueprint {
      inherit inputs;
      # A path rather than blueprint's default of `inputs.self`, which makes
      # it export modules and templates as strings. `nix flake check` rejects
      # those.
      prefix = ./.;

      nixpkgs.config.allowUnfree = true;
      # TODO: delete once nothing depends on EOL electron-39.8.10 (e.g.
      # logseq 0.10.15).
      nixpkgs.config.permittedInsecurePackages =
        inputs.nixpkgs.lib.warn
        "flake.nix permits insecure electron-39.8.10; remove it once no package needs it"
        [
          "electron-39.8.10"
        ];
    };
}
