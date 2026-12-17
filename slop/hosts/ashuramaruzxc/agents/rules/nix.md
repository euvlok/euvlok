---
description: Nix style and default static analysis tooling
globs: ["**/*.nix"]
---

# Nix

- Default tooling (unless repo config overrides): `nixfmt`, `statix`, and
  `deadnix`.
- Follow existing module and pinning conventions, keep operational effects clear
  and repeatable, and never embed secrets in Nix expressions.
