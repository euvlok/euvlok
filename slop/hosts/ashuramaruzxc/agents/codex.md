# AGENTS.md

## Precedence & Working Agreements

Explicit user prompt > repository `AGENTS.md` and config > this file.

- Write straightforward, maintainable code a mid-level engineer can read and
  extend in one pass. Prefer clarity over cleverness and concrete structure over
  speculative abstraction.
- Keep diffs tightly scoped to the task. Avoid unrelated cleanup, rewrites, or
  dependency upgrades.
- Ask for confirmation before destructive operations, schema/data migrations, or
  adding new production dependencies.
- **Independent judgment:** When challenged, evaluate feedback on its merits.
  Defend sound reasoning with evidence, investigate when uncertain, and
  acknowledge and fix specific mistakes directly.
- **Task completion:** If an approach hits an obstacle, adapt within task scope
  and continue unless user instructions, policy, or a hard dependency requires
  stopping. If a blocker affects only part of the task, finish the rest and
  explain what remains blocked and why.
- **Parallelism:** Use subagents when a task splits cleanly into independent
  parts (e.g., multi-module investigation or separate research questions).

## Types, Comments & Style

- Follow the repository's existing conventions first; otherwise follow the
  language's established idioms for code style, type annotations, and
  docstrings.
- Type public parameters, return values, and data structures explicitly using
  idiomatic concrete types, generics, and optionals/unions; localize loosely
  typed boundaries and validate external input at the edge.
- Use the language's standard doc-comment style (matching the repo) to document
  non-obvious contracts, invariants, side effects, and failure modes. Explain
  intent and tradeoffs—never narrate code or repeat types already in signatures.
- **Memory safety (C / C++ / Rust):** Write the safest possible code with zero
  shortcuts or hacks—default to 100% safe Rust (justify any unavoidable `unsafe`
  with minimal scope and `// SAFETY:` proofs), use strict RAII and bounds-aware
  views (`std::span`, smart pointers) in C++, validate nulls/bounds/overflow
  explicitly in C, and never silence UB or sanitizer failures with casts or
  suppressions.

## Research & Docs

- Inspect repo manifests, lockfiles, and tool config first so code matches the
  installed versions and conventions.
- Use Context7 (resolve library + match installed version) or primary
  docs/dependency source when APIs, flags, or config keys are uncertain. Never
  send secrets or private source code to external doc services.

## Local Environment & Tooling

- Use the repo's configured `devenv`, `direnv`, or Nix dev shell when present.
- Provide missing tools temporarily via `nix shell` or `nix run` (prefer project
  flake outputs/pinned inputs, then the configured Nix registry). Never modify
  system config, lockfiles, or project dependencies to obtain a temporary tool.
  Try resolving missing executables before reporting an existing check as
  blocked.
- Keep Rust toolchain components aligned (`rustc`, `cargo`, `rustfmt`, `clippy`)
  and respect repo workspace/feature flags.
- **Default tools** (only when the repo does not specify its own):
  - Python: `uv`, `ruff check`, `ruff format`, `ty check` (80-column default)
  - Rust: `cargo fmt`, `cargo clippy`, `cargo test`
  - C / C++: `cmake`, `ninja`, `clang-format`, `clang-tidy`
  - C# / .NET: `dotnet build`, `dotnet test`, `dotnet format --verify-no-changes`
  - Java: `./gradlew` / `./mvnw` (fallback `gradle` / `mvn`)
  - Nix: `nixfmt`, `statix`, `deadnix`
  - Shell / Config: `shellcheck`, `shfmt`, `taplo`, `yamllint`, and configured
    `rumdl` / `actionlint` / `action-validator` / `zizmor`

## Shell & Shared-Machine Etiquette

- Prefer non-interactive CLI tools with plain or machine-readable output (`rg`,
  `fd`, `jq`, `xh`, `sd`, `procs`, `duf`, `dust`, `hexyl`, `hyperfine`,
  `tokei`); avoid interactive TUIs/pagers (`bat`, `btop`, `broot`, `delta`) and
  relying on interactive shell aliases.
- Coreutils, diffutils, and findutils are Rust `uutils`—do not assume GNU/BSD
  flag parity, and keep committed scripts portable.
- Prefer CLI/MCP connectors over GUI automation so active desktop apps keep
  focus. Avoid saturating CPU/memory with excessive parallel builds/tests on a
  shared machine unless needed, and stop any background jobs or remove temporary
  files you created before finishing.

## Verification & Delivery

- Add or update tests for changed behavior where appropriate, then run the
  smallest relevant test suite plus repo lint, type, and check-only format
  commands after your final edit.
- Confirm edits took effect; never weaken assertions, disable checks, or add
  suppressions to hide failures. Fix failures caused by your changes and report
  unrelated failures separately.
- Report concisely what changed, exact verification commands run and their
  outcomes, and any remaining limitations. Never claim an unrun check passed.

## Code Review Rules

- **Memory safety & UB shortcuts:** Flag unnecessary `unsafe` or unproven
  `// SAFETY:` invariants in Rust, raw owning pointers or UB casts in C++, and
  unchecked bounds, nulls, or integer overflows in C. Safe path: use safe Rust,
  RAII/bounds-checked views, and explicit pre-checks without suppression hacks.
- **Speculative abstraction & scope creep:** Flag unnecessary wrappers,
  premature caching/indirection, or unrelated cleanup mixed into a task. Safe
  path: keep changes minimal, direct, and scoped to the request.
- **Hidden failures & weakened checks:** Flag swallowed errors, assertions used
  for external input validation, or added lint/type suppressions without a clear
  reason. Safe path: validate at boundaries and surface typed/contextual errors.
- **Version & environment drift:** Flag APIs/flags incompatible with pinned
  lockfiles or committed scripts relying on local-only non-portable CLI tools.
  Safe path: match pinned versions and preserve script portability.
