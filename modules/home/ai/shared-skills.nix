{
  config,
  lib,
  inputs,
  ...
}: let
  cfg = config.home.ai;

  # The `programs.*.skills` options validate their source inside the build
  # sandbox, which cannot follow an out-of-store symlink. Linking each skill
  # directly keeps SKILL.md editable without a rebuild, the same way rules are
  # wired.
  skillNames = builtins.attrNames (builtins.readDir ./shared-skills);

  linkSkillsInto = dir:
    builtins.listToAttrs (map (name:
      lib.nameValuePair "${dir}/${name}" {
        source = config.lib.file.mkOutOfStoreSymlink "${config.homeModuleDir}/ai/shared-skills/${name}";
      })
    skillNames);

  # Upstream collections are pinned in flake.lock and linked from the store, so
  # `nix flake update skills-*` is how they are upgraded.
  #
  # Matt Pocock's `in-progress` and `misc` buckets are skipped as unfinished or
  # niche. `code-review` is skipped because Claude Code ships a built-in skill
  # of that name.
  pocockSkills = let
    root = "${inputs.skills-mattpocock}/skills";
    skipped = ["code-review"];
    bucket = name:
      map (skill: {
        inherit skill;
        path = "${root}/${name}/${skill}";
      }) (lib.filter (s: !(lib.elem s skipped))
        (builtins.attrNames (builtins.readDir "${root}/${name}")));
  in
    lib.concatMap bucket ["engineering" "productivity"];

  upstreamSkills =
    [
      {
        skill = "socratic-tutor";
        path = "${inputs.skills-janestreet}/socratic-tutor";
      }
    ]
    ++ pocockSkills;

  linkUpstreamInto = dir:
    builtins.listToAttrs (map (s:
      lib.nameValuePair "${dir}/${s.skill}" {source = s.path;})
    upstreamSkills);
in {
  # Linking entry by entry rather than the whole directory leaves each agent's
  # skills/ as a real directory, so agent-installed skills can coexist.
  home.file =
    lib.optionalAttrs cfg.harnessEnabled.claude-code (linkSkillsInto ".claude/skills" // linkUpstreamInto ".claude/skills")
    // lib.optionalAttrs cfg.harnessEnabled.codex (linkSkillsInto ".codex/skills" // linkUpstreamInto ".codex/skills");
}
