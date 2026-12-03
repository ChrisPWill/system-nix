{
  config,
  lib,
  pkgs,
  ...
}: let
  enabled = config.isWorkMachine && config.appApproved.mise;
  shims = "${config.xdg.dataHome}/mise/shims";
in {
  # The Claude desktop app launches MCP servers without a shell and searches a
  # fixed list of directories (including ~/.nix-profile/bin) for `npx`. It
  # ignores launchd's PATH, so mise's shims are invisible to it. This wrapper
  # puts `npx` in a directory it does search. The explicit shim path avoids
  # the wrapper calling itself.
  home.packages = lib.optionals enabled [
    (pkgs.writeShellScriptBin "npx" ''
      export PATH="${shims}:$PATH"
      exec "${shims}/npx" "$@"
    '')
  ];

  programs.mise = lib.mkIf enabled {
    enable = true;

    globalConfig = {
      tools = {
        node = "latest";
        pnpm = "latest";
        # Without a global python, the mise `python3` shim falls through to
        # Apple's /usr/bin/python3 stub. Inside a nix shell (DEVELOPER_DIR set
        # to the nix apple-sdk) that stub runs nix's `xcrun python3`, which finds
        # the shim again and forks forever, flooding PerfPowerServices.
        # Matches the already-installed 3.14.x so nothing needs downloading.
        python = "3.14";
      };
      settings.idiomatic_version_file_enable_tools = ["node"];
    };
  };
}
