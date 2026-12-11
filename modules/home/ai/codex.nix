{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.home.ai;
  sharedRuleFiles = [
    ./shared-rules/code-style.md
    ./shared-rules/source-control.md
    ./shared-rules/graphiti-memory.md
    ./shared-rules/writing.md
  ];
  # Must stay a string of content: programs.codex.context only treats a Nix
  # path value as a file, so a store-path *string* would be written verbatim.
  sharedContext = lib.concatMapStringsSep "\n\n" builtins.readFile sharedRuleFiles;
in {
  config = lib.mkMerge [
    (lib.mkIf cfg.harnessEnabled.codex {
      programs.codex = {
        enable = true;
        package = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.codex;
        context = sharedContext;
      };
    })
    (lib.mkIf (cfg.neovimProvider == "codex" && config.appApproved.codex) {
      home.packages = [pkgs.codex-acp];
    })
  ];
}
