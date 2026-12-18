{
  config,
  lib,
  pkgs,
  ...
}:
let
  ompEnabled =
    (config.programs.ai.omp.enable or false) || (config.euvlok.home.codex.omp.enable or false);

  mkAgentsMd =
    name: base:
    pkgs.writeText "${name}-AGENTS.md" (
      lib.strings.concatStringsSep "\n" [
        (builtins.readFile base)
        (builtins.readFile ./tenjin-style.md)
      ]
    );

  ompRules = [
    "c-cpp"
    "csharp"
    "java"
    "nix"
    "python"
    "review"
    "rust"
    "typescript"
  ];

  skills = [
    "binary-re"
    "mesugaki-driven-development"
    "tsundere-driven-development"
    "whip-astra"
  ];
in
{
  config = lib.modules.mkMerge [
    (lib.modules.mkIf config.programs.antigravity.enable {
      files.".gemini/AGENTS.md" = {
        source = mkAgentsMd "gemini" ./gemini.md;
        clobber = true;
      };
      programs.antigravity.skills = lib.attrsets.genAttrs' skills (
        name: lib.attrsets.nameValuePair "${name}/SKILL.md" ./skills/${name}/SKILL.md
      );
    })
    (lib.modules.mkIf config.programs.codex.enable {
      files."codex/AGENTS.md" = {
        relativeTo = config.programs.codex.configDir;
        target = "AGENTS.md";
        source = mkAgentsMd "codex" ./codex.md;
        clobber = true;
      };
      programs.codex.skills = lib.attrsets.genAttrs skills (name: ./skills/${name});
    })
    (lib.modules.mkIf ompEnabled {
      files = {
        ".omp/agent/AGENTS.md" = {
          source = mkAgentsMd "omp" ./omp.md;
          clobber = true;
        };
      }
      // lib.attrsets.genAttrs' skills (
        name:
        lib.attrsets.nameValuePair ".omp/agent/skills/${name}/SKILL.md" {
          source = ./skills/${name}/SKILL.md;
          clobber = true;
        }
      )
      // lib.attrsets.genAttrs' ompRules (
        name:
        lib.attrsets.nameValuePair ".omp/agent/rules/${name}.md" {
          source = ./rules/${name}.md;
          clobber = true;
        }
      );
    })
  ];
}
