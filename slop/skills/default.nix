{
  config,
  lib,
  pkgs,
  ...
}:
let
  astGrepSkillSource = pkgs.fetchFromGitHub {
    owner = "ast-grep";
    repo = "agent-skill";
    rev = "eeaf83b410a230308f611dccdb8c701c1c667e20";
    hash = "sha256-ShhAUE04pn/Rj1L2B0z31fg6cO7V3vAzrYV8ub90QU4=";
  };
  sharedSkills = {
    ast-grep = "${astGrepSkillSource}/ast-grep/skills/ast-grep";
    forgejo = ./forgejo;
  };
  # Keep the skill directories traversable without evaluating a fetched
  # derivation to enumerate its contents
  skillFiles = {
    "ast-grep/SKILL.md" = "${sharedSkills.ast-grep}/SKILL.md";
    "ast-grep/references" = "${sharedSkills.ast-grep}/references";
    "forgejo/SKILL.md" = ./forgejo/SKILL.md;
  };
in
{
  config = lib.modules.mkMerge [
    (lib.modules.mkIf config.programs.codex.enable {
      programs.codex.skills = sharedSkills;
    })
    (lib.modules.mkIf config.programs.claude-code.enable {
      programs.claude-code.skills = skillFiles;
    })
    (lib.modules.mkIf config.programs.antigravity.enable {
      programs.antigravity.skills = skillFiles;
    })
  ];
}
