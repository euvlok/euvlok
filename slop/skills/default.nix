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
    rev = "0613dc7f82bbfb3b557380b54726b92f73358460";
    hash = "sha256-HFZVX/UYsct8EMtkczBGJNr9RjjDz77zY6SHS1WlKkc=";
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
