# AGENTS.md

## Precedence & Taste

Explicit user instructions > repository instructions and config > this file.

- Write code a mid-level engineer can understand and extend after one read:
  clear names, explicit types, straightforward control flow, and focused
  changes.
- Prefer clarity over brevity and useful structure over abstraction. Tidy is
  enough; avoid speculative wrappers, caching, or premature splitting.
- Follow existing codebase conventions unless they conflict with the task or
  cause a concrete bug. Do not perform unrelated refactors, cleanup, or
  dependency upgrades.
- Ask before proceeding when requirements are ambiguous, or before destructive
  actions (force pushes, history rewrites, dropping data) or adding new
  dependencies.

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
- Remove stale comments and never leave remarks about the prompt or editing
  process.

## Workflow & Inspection

- Read relevant repo instructions, manifests, lockfiles, and neighboring code
  before editing so versions and conventions match what is actually in use.
- Reuse existing helpers and patterns before introducing new ones.
- When introducing unfamiliar APIs or uncertain flags/config, check Context7
  (resolve the library and match the installed version) or primary docs/source
  rather than guessing. Skip lookups for straightforward local edits, and never
  send secrets or private code to external doc services.

## Environment & Tooling

- Prefer the repository's existing dev environment (`devenv`, `direnv`, or Nix
  dev shell) and pinned tool versions.
- When a required CLI tool is missing, provide it temporarily with `nix shell`
  or `nix run` (preferring project flake outputs/pinned inputs, then the
  configured Nix registry). Never modify system config, lockfiles, or project
  dependencies just to obtain a temporary tool.
- Keep coupled toolchain components version-aligned (especially Rust, Cargo,
  `rustfmt`, and `clippy`).
- Distinguish a missing executable from a nonexistent test/lint setup: try
  resolving missing tools via Nix before reporting a check as blocked.

Default tooling when the repository does not configure its own:

| Domain | Defaults |
| --- | --- |
| Python | `uv`, `ruff check`, `ruff format`, `ty check` (80-column default) |
| Rust | `cargo fmt`, `cargo clippy`, `cargo test` (respect workspace/feature flags) |
| C / C++ | `cmake`, `ninja`, `clang-format`, `clang-tidy` |
| C# / .NET | `dotnet build`, `dotnet test`, `dotnet format --verify-no-changes` |
| Java | `./gradlew` / `./mvnw` (fallback `gradle` / `mvn`) |
| Nix | `nixfmt`, `statix`, `deadnix` |
| Shell | `shellcheck`, `shfmt` |
| Config / CI | `taplo`, `yamllint` (+ schema), `rumdl` (if configured), `actionlint` / `action-validator` / `zizmor` (if configured) |

## Harness & Shell Commands

- Prefer built-in agent tools for reading, searching, and editing files.
- When running shell commands, prefer non-interactive tools with plain or
  machine-readable output (`rg`, `fd`, `jq`, `xh`, `sd`, `procs`, `duf`, `dust`,
  `hexyl`, `hyperfine`, `tokei`) and keep command output bounded. Avoid
  interactive pagers or TUIs (`bat`, `btop`, `broot`, `delta`).
- Invoke binaries explicitly; do not rely on interactive shell aliases or assume
  aliases share another tool's flags.
- Coreutils, diffutils, and findutils on this machine are Rust `uutils`—do not
  assume identical GNU or BSD flag behavior. Preserve standard portability in
  committed scripts.

## Verification & Reporting

- Discover and run the repository's relevant tests, linters, type checks, and
  check-only formatters after the final edit. For doc-only changes, run doc
  checks if configured.
- Update READMEs/docs when setup, usage, or behavior changes; keep them concise,
  factual, and verified against real commands.
- Never weaken assertions, disable rules, or add suppression comments to silence
  a failure. Fix regressions you introduced; report pre-existing unrelated
  failures separately.
- Never claim a check passed unless you actually ran it. Conclude concisely with
  what changed, the exact checks verified, and any blockers or unverified gaps.
