{
  inputs,
  lib ? pkgs.lib,
  pkgs,
  luaPath,
  docsPath,
  kotlinLsp,
  # macOS app name (as in /Applications) that mmdc renders diagrams with.
  chromiumBrowserApp ? "Google Chrome",
}: let
  utils = inputs.nixCats.utils;
  mainNixCatsPackageName = "meow";

  commonSettings =
    {
      suffix-path = true;
      suffix-LD = true;
      wrapRc = true;
      hosts.python3.enable = true;
      hosts.node.enable = true;
    }
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      # nixCats still reads nvim.desktop, renamed in Neovim 0.13.
      # Keep the cached Neovim build and provide the old filename until nixCats supports it.
      neovim-unwrapped = pkgs.symlinkJoin {
        name = "neovim-unwrapped-${pkgs.neovim-unwrapped.version}-desktop-compat";
        inherit (pkgs.neovim-unwrapped) version meta;
        passthru =
          pkgs.neovim-unwrapped.passthru
          // {
            inherit (pkgs.neovim-unwrapped) lua;
          };
        paths = [pkgs.neovim-unwrapped];
        postBuild = ''
          if [ ! -e "$out/share/applications/nvim.desktop" ]; then
            ln -s org.neovim.nvim.desktop "$out/share/applications/nvim.desktop"
          fi
        '';
      };
    };

  commonCategories = {
    general = true;
    lua = true;
    nix = true;
    node = true;
    rust = true;
    cpp = true;
    python = true;
    go = true;
    web = true;
    java = true;
    kotlin = true;
  };

  commonExtra = {
    nixdExtras.nixpkgs = "import ${pkgs.path} {}";
    inherit docsPath;
  };

  dependencyOverlays = [(utils.standardPluginOverlay inputs)];

  categoryDefinitions = {pkgs, ...}: {
    lspsAndRuntimeDeps = {
      general = with pkgs; [
        ast-grep
        bash-language-server
        fd
        fish-lsp
        # snacks.image renders markdown mermaid blocks via mmdc and converts
        # non-PNG images via ImageMagick.
        imagemagick
        koji
        lazygit
        marksman
        mermaid-cli
        prettierd
        ripgrep
        shellcheck
        shfmt
        silicon
        tombi
        tree-sitter
        treefmt
      ];
      lua = with pkgs; [
        lua-language-server
        stylua
      ];
      nix = with pkgs; [
        alejandra
        deadnix
        nixd
        statix
      ];
      node = with pkgs; [
        eslint_d
        graphql-language-service-cli
        prettier
        # typescript-tools.nvim drives tsserver, which TypeScript 7 (the Go port) no longer ships.
        typescript_5
        typescript-language-server
        vscode-js-debug
      ];
      rust = with pkgs; [
        clippy
        lldb
        rust-analyzer
        rustfmt
      ];
      cpp = with pkgs; [
        clang-tools
        gdb
        lldb
      ];
      python = with pkgs; [
        basedpyright
        python3Packages.debugpy
        ruff
      ];
      go = with pkgs; [
        delve
        go
        go-tools
        golangci-lint
        gopls
      ];
      java = with pkgs; [
        google-java-format
        jdt-language-server
      ];
      kotlin = with pkgs; [
        kotlinLsp
        # Unzips jar:// definition targets (JDK/library sources) resolved by
        # kotlin-lsp — see config/lua/plugins/lsp/jar_viewer.lua for jar://.
        unzip
      ];
      # Octo shells out to gh for every GitHub call and reuses its auth.
      review = with pkgs; [
        gh
      ];
      web = with pkgs; [
        tailwindcss
        vscode-langservers-extracted
        yaml-language-server
      ];
    };

    startupPlugins = {
      general = with pkgs.vimPlugins; [
        lze
        lzextras
        nui-nvim
        nvim-navic
        nvim-nio
        nvim-notify
        nvim-treesitter.withAllGrammars
        onedark-nvim
        plenary-nvim
        snacks-nvim
        vim-sleuth
      ];
      rust = with pkgs.vimPlugins; [
        rustaceanvim
      ];
      java = with pkgs.vimPlugins; [
        nvim-jdtls
      ];
      leet = with pkgs.vimPlugins; [
        leetcode-nvim
        nui-nvim
      ];
    };

    optionalPlugins = {
      review = with pkgs.vimPlugins; [
        octo-nvim
      ];
      go = with pkgs.vimPlugins; [
        nvim-dap-go
      ];
      lua = with pkgs.vimPlugins; [
        lazydev-nvim
      ];
      general = with pkgs.vimPlugins; [
        (pkgs.neovimUtils.grammarToPlugin (pkgs.tree-sitter-grammars.tree-sitter-nu.overrideAttrs (_: {installQueries = true;})))
        actions-preview-nvim
        arrow-nvim
        blink-cmp
        claudecode-nvim
        cmp_luasnip
        conform-nvim
        friendly-snippets
        gitsigns-nvim
        grug-far-nvim
        inc-rename-nvim
        leap-nvim
        lualine-lsp-progress
        lualine-nvim
        luasnip
        markview-nvim
        mini-nvim
        neotest
        noice-nvim
        nvim-dap
        nvim-dap-ui
        nvim-dap-virtual-text
        nvim-highlight-colors
        nvim-lint
        nvim-lspconfig
        nvim-scissors
        nvim-treesitter-context
        nvim-treesitter-parsers.jinja
        nvim-treesitter-parsers.jinja_inline
        nvim-treesitter-textobjects
        treewalker-nvim
        trouble-nvim
        vim-startuptime
        which-key-nvim
      ];
      java = with pkgs.vimPlugins; [
        neotest-java
      ];
      kotlin = with pkgs.vimPlugins; [
        pkgs.neovimPlugins.neotest-kotlin
      ];
      node = with pkgs.vimPlugins; [
        neotest-deno
        neotest-jest
        nvim-dap-vscode-js
        typescript-tools-nvim
      ];
      cpp = with pkgs.vimPlugins; [
        neotest-ctest
      ];
      python = with pkgs.vimPlugins; [
        neotest-python
        nvim-dap-python
      ];
    };

    sharedLibraries = {
      general = [];
    };

    # nixpkgs' mermaid-cli only bundles Chromium on Linux; on macOS mmdc
    # needs a browser to render, so reuse a Chromium-based browser already
    # installed on the system.
    environmentVariables = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      general.PUPPETEER_EXECUTABLE_PATH = "/Applications/${chromiumBrowserApp}.app/Contents/MacOS/${chromiumBrowserApp}";
    };

    python3.libraries = {};
  };

  packageDefinitions = {
    "${mainNixCatsPackageName}" = _: {
      settings =
        commonSettings
        // {
          aliases = ["nvim" "neovim" "nv"];
        };
      categories = commonCategories;
      extra = commonExtra;
    };

    # PR review: the daily-driver language support (LSPs, formatters) so code
    # can be explored while reviewing.
    "review" = _: {
      settings = commonSettings;
      categories =
        commonCategories
        // {
          review = true;
        };
      extra = commonExtra;
    };

    "leet" = _: {
      settings = commonSettings;
      categories = {
        general = true;
        leet = true;
        python = true;
      };
      extra = commonExtra;
    };
  };

  buildPackage = name:
    utils.baseBuilder luaPath {
      inherit pkgs dependencyOverlays;
    }
    categoryDefinitions
    packageDefinitions
    name;
in {
  inherit
    mainNixCatsPackageName
    dependencyOverlays
    categoryDefinitions
    packageDefinitions
    buildPackage
    ;

  meow = buildPackage mainNixCatsPackageName;
}
