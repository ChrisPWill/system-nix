{
  inputs,
  config,
  lib,
  pkgs,
  ...
}: let
  neovimPackage = import ./nixcats-package.nix {
    inherit inputs lib pkgs;
    luaPath = config.lib.file.mkOutOfStoreSymlink "${config.homeModuleDir}/dev/editors/neovim/config";
    docsPath = "${config.homeModuleDir}/dev/editors/neovim/docs";
    kotlinLsp = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.kotlin-lsp;
    chromiumBrowserApp = config.home.desktop.wm.macosBrowser;
  };

  inherit (neovimPackage) mainNixCatsPackageName;
  scriptDir = "${config.homeModuleDir}/dev/editors/neovim/scripts";
in {
  imports = [
    inputs.nixCats.homeModule
  ];

  config = lib.mkIf config.appApproved.neovim {
    programs = {
      zsh.shellAliases."nvimconfig" = "(cd ${config.homeModuleDir}/dev/editors/neovim; ${mainNixCatsPackageName} ./config/init.lua)";
      zsh.initContent = ''
        tv-nvim-widget() {
          zle -I
          tv-nvim < /dev/tty
          zle reset-prompt
        }

        zle -N tv-nvim-widget

        typeset -ga zvm_after_init_commands
        zvm_after_init_commands+=("zvm_bindkey viins '^[o' tv-nvim-widget")
      '';

      fish.interactiveShellInit = lib.mkAfter ''
        for mode in default insert
            bind --mode $mode \eo 'tv-nvim; commandline -f repaint'
        end
      '';

      nushell = {
        extraConfig = ''
          $env.config = (
            $env.config
            | upsert keybindings (
                $env.config.keybindings
                | append [
                    {
                        name: tv_nvim,
                        modifier: Alt,
                        keycode: char_o,
                        mode: [vi_normal, vi_insert, emacs],
                        event: {
                            send: executehostcommand,
                            cmd: "tv-nvim"
                        }
                    }
                ]
            )
          )
        '';
      };
    };

    home = {
      sessionPath = [scriptDir];

      sessionVariables = {
        EDITOR = "meow";
        SUDO_EDITOR = "meow";
      };

      file."${config.xdg.configHome}/nvim/docs".source = config.lib.file.mkOutOfStoreSymlink "${config.homeModuleDir}/dev/editors/neovim/docs";
    };

    nixCats = {
      enable = true;

      addOverlays = neovimPackage.dependencyOverlays;
      packageNames = [mainNixCatsPackageName "review"] ++ pkgs.lib.optionals config.isPersonalMachine ["leet"];
      luaPath = config.lib.file.mkOutOfStoreSymlink "${config.homeModuleDir}/dev/editors/neovim/config";

      categoryDefinitions.replace = neovimPackage.categoryDefinitions;
      packageDefinitions.replace = neovimPackage.packageDefinitions;
    };
  };
}
