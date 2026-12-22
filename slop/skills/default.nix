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

  writingProseSource = pkgs.fetchFromGitHub {
    owner = "kylehughes";
    repo = "writing-prose-like-a-human-for-agents";
    rev = "6833d540ada45592d6d08e7b4743008770d00615";
    hash = "sha256-bpLZs5JozvS1LNaT0V7PcTX754qor9FSflt/6wnTwgU=";
  };

  humanizerSource = pkgs.fetchFromGitHub {
    owner = "blader";
    repo = "humanizer";
    rev = "a7d8ee075f06e624024beac0d4485b179a5e16ab";
    hash = "sha256-68wIor6AOHc5s49HX4872VFlnTpNkgplGIlDMzSQqjg=";
  };

  avoidAiWritingSource = pkgs.fetchFromGitHub {
    owner = "conorbronsdon";
    repo = "avoid-ai-writing";
    rev = "e9a4c02c021c4e0246de1865e4864e4448d093e4";
    hash = "sha256-ZHS/Y/FZFu6VoECFQGUM/qA8bcA5gkfmNmyseyfgGAA=";
  };

  # Keep writing-prose-like-a-human explicit-only across harnesses.
  writingProseSkillMd =
    pkgs.runCommand "writing-prose-like-a-human-SKILL.md"
      {
        src = "${writingProseSource}/skills/writing-prose-like-a-human/SKILL.md";
      }
      ''
        sed -e 's|^description: .*|& ONLY activate when the user explicitly requests this skill by name.\ndisable-model-invocation: true|' "$src" > "$out"
        grep -q '^disable-model-invocation: true$' "$out"
      '';

  writingProseOpenaiYaml =
    pkgs.runCommand "writing-prose-like-a-human-openai.yaml"
      {
        src = "${writingProseSource}/skills/writing-prose-like-a-human/agents/openai.yaml";
      }
      ''
        cat "$src" > "$out"
        printf '\npolicy:\n  allow_implicit_invocation: false\n' >> "$out"
        grep -q 'allow_implicit_invocation: false' "$out"
      '';

  writingProseSkill = pkgs.linkFarm "writing-prose-like-a-human" {
    "SKILL.md" = writingProseSkillMd;
    "REFERENCE.md" = "${writingProseSource}/skills/writing-prose-like-a-human/REFERENCE.md";
    "ATTRIBUTION.md" = "${writingProseSource}/skills/writing-prose-like-a-human/ATTRIBUTION.md";
    "agents/openai.yaml" = writingProseOpenaiYaml;
  };

  humanizerSkill = pkgs.linkFarm "humanizer" {
    "SKILL.md" = "${humanizerSource}/SKILL.md";
    "agents/openai.yaml" = "${humanizerSource}/agents/openai.yaml";
  };

  # Enable implicit invocation for avoid-ai-writing (upstream defaults to false).
  avoidAiWritingOpenaiYaml =
    pkgs.runCommand "avoid-ai-writing-openai.yaml"
      {
        src = "${avoidAiWritingSource}/skills/avoid-ai-writing/agents/openai.yaml";
      }
      ''
        sed -e 's|allow_implicit_invocation: false|allow_implicit_invocation: true|' "$src" > "$out"
        grep -q 'allow_implicit_invocation: true' "$out"
      '';

  avoidAiWritingSkill = pkgs.linkFarm "avoid-ai-writing" {
    "SKILL.md" = "${avoidAiWritingSource}/skills/avoid-ai-writing/SKILL.md";
    "agents/openai.yaml" = avoidAiWritingOpenaiYaml;
    "detector" = "${avoidAiWritingSource}/skills/avoid-ai-writing/detector";
    "examples" = "${avoidAiWritingSource}/skills/avoid-ai-writing/examples";
    "references" = "${avoidAiWritingSource}/skills/avoid-ai-writing/references";
    "scripts" = "${avoidAiWritingSource}/skills/avoid-ai-writing/scripts";
  };

  sharedSkills = {
    ast-grep = "${astGrepSkillSource}/ast-grep/skills/ast-grep";
    avoid-ai-writing = avoidAiWritingSkill;
    forgejo = ./forgejo;
    humanizer = humanizerSkill;
    writing-prose-like-a-human = writingProseSkill;
  };
  # Keep the skill directories traversable without evaluating a fetched
  # derivation to enumerate its contents
  skillFiles = {
    "ast-grep/SKILL.md" = "${sharedSkills.ast-grep}/SKILL.md";
    "ast-grep/references" = "${sharedSkills.ast-grep}/references";
    "avoid-ai-writing/SKILL.md" = "${avoidAiWritingSkill}/SKILL.md";
    "avoid-ai-writing/agents/openai.yaml" = "${avoidAiWritingSkill}/agents/openai.yaml";
    "avoid-ai-writing/detector" = "${avoidAiWritingSkill}/detector";
    "avoid-ai-writing/examples" = "${avoidAiWritingSkill}/examples";
    "avoid-ai-writing/references" = "${avoidAiWritingSkill}/references";
    "avoid-ai-writing/scripts" = "${avoidAiWritingSkill}/scripts";
    "forgejo/SKILL.md" = ./forgejo/SKILL.md;
    "humanizer/SKILL.md" = "${humanizerSkill}/SKILL.md";
    "humanizer/agents/openai.yaml" = "${humanizerSkill}/agents/openai.yaml";
    "writing-prose-like-a-human/SKILL.md" = "${writingProseSkill}/SKILL.md";
    "writing-prose-like-a-human/REFERENCE.md" = "${writingProseSkill}/REFERENCE.md";
    "writing-prose-like-a-human/ATTRIBUTION.md" = "${writingProseSkill}/ATTRIBUTION.md";
    "writing-prose-like-a-human/agents/openai.yaml" = "${writingProseSkill}/agents/openai.yaml";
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
