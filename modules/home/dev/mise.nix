{
  config,
  lib,
  pkgs,
  ...
}: let
  enabled = config.isWorkMachine && config.appApproved.mise;
  shims = "${config.xdg.dataHome}/mise/shims";
in {
  # The Claude desktop app runs plugin hooks and MCP servers without a shell,
  # and searches a fixed list of directories (including ~/.nix-profile/bin)
  # for commands. It ignores launchd's PATH, so mise's shims are invisible to
  # it. These wrappers put the Node tools in a directory it does search. The
  # explicit shim path avoids a wrapper calling itself.
  #
  # Plugins such as sequence-logs and sequence-database start with `npx tsx`,
  # after a SessionStart hook runs `pnpm install` or `npm install`. Without
  # these wrappers the hook finds neither, installs nothing, and the server
  # dies with "Connection closed" (Cannot find package
  # '@modelcontextprotocol/sdk').
  #
  # NODE_USE_SYSTEM_CA is also set because the app doesn't pass launchd's copy
  # on, and on a TLS-intercepting network the package downloads fail with
  # UNABLE_TO_GET_ISSUER_CERT_LOCALLY.
  home.packages = lib.optionals enabled (map (name:
    pkgs.writeShellScriptBin name ''
      export PATH="${shims}:$PATH"
      export NODE_USE_SYSTEM_CA=1
      exec "${shims}/${name}" "$@"
    '') ["npx" "npm" "pnpm"]);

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
