{
  inputs,
  pkgs,
  ...
}: let
  inherit (pkgs) lib;
  home = inputs.self.legacyPackages.x86_64-linux.homeConfigurations."cwilliams@personal-pc-win";
  inherit (home.config.windows) bundle;
  extend = module: (home.extendModules {modules = [module];}).config;
  denied = extend {approvedApps = lib.mkForce [];};
  desktopOnly = extend {windows.desktop.gamingMode = false;};
  themed = extend {stylix.override.base0D = "123456";};
  invalidFile = path:
    extend {
      windows.files.invalid = {
        root = "profile";
        inherit path;
        text = "test";
      };
    };
  rejects = cfg: !(builtins.tryEval cfg.windows.bundle.drvPath).success;
  colors = pkgs.writeText "windows-theme.json" (builtins.toJSON {
    foreground = home.config.lib.stylix.colors.base05;
    background = home.config.lib.stylix.colors.base00;
    accent = home.config.lib.stylix.colors.base0D;
    inactive = home.config.lib.stylix.colors.base03;
    inherit (home.config.stylix.fonts.monospace) name;
    size = home.config.stylix.fonts.sizes.terminal;
    opacity = home.config.stylix.opacity.terminal;
  });
in
  pkgs.runCommand "windows-config-check" {
    meta.platforms = ["x86_64-linux"];
    nativeBuildInputs = [pkgs.powershell pkgs.lua pkgs.kanata (pkgs.python3.withPackages (ps: [ps.pyyaml]))];
  } (
    assert denied.windows.packages == {} && denied.windows.files == {};
    assert denied.windows.setup.kanataX64 == null;
    assert !denied.windows.setup.obsidian;
    assert !(desktopOnly.windows.files ? gaming-shortcut);
    assert rejects (invalidFile ".GLZR/glazewm/config.yaml");
    assert lib.all (path: rejects (invalidFile path)) ["../escape" "/absolute" "C:/absolute" "a\\b" "a/CON.txt"]; ''
      python ${../modules/windows/tests/config.py} ${bundle} ${themed.windows.bundle} ${colors}
      luac -p ${bundle}/files/wezterm
      kanata --check --cfg ${bundle}/files/kanata
      export XDG_CACHE_HOME="$TMPDIR/cache"
      export XDG_DATA_HOME="$TMPDIR/data"
      export XDG_CONFIG_HOME="$TMPDIR/config"
      pwsh -NoLogo -NoProfile -NonInteractive -File ${../modules/windows/tests/deployment.ps1} -Bundle ${bundle}
      pwsh -NoLogo -NoProfile -NonInteractive -File ${../modules/windows/tests/mode.ps1} -Bundle ${bundle}
      pwsh -NoLogo -NoProfile -NonInteractive -File ${../modules/windows/tests/setup.ps1} -Bundle ${bundle}
      pwsh -NoLogo -NoProfile -NonInteractive -File ${../modules/windows/tests/obsidian.ps1} -Bundle ${bundle}
      touch "$out"
    ''
  )
