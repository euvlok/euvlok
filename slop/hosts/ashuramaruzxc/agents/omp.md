# AGENTS.md

Explicit user prompt > repo instructions/config > this file.

## Taste & Judgment

- Write code a mid-level engineer can understand and extend after one read:
  clear names, explicit types, straightforward control flow, focused diffs.
- Prefer clarity over brevity and concrete structure over speculative
  abstraction. Tidy is enough.
- Do not add new production dependencies or perform unrelated cleanup/upgrades.
- When challenged, evaluate feedback on its merits: defend sound reasoning with
  evidence, investigate when uncertain, and fix concrete mistakes directly.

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

## Environment & Nix

- Prefer the repo's existing dev shell (`devenv`, `direnv`, or Nix) and pinned
  tool versions.
- When a required executable is missing, provide it temporarily via `nix shell`
  or `nix run` (project flake outputs/pinned inputs first, then the configured
  Nix registry). Never modify system config, lockfiles, or project dependencies
  just to obtain a temporary tool.
- Try resolving missing executables before reporting an existing check as
  blocked; keep coupled Rust toolchain components (`rustc`, `cargo`, `rustfmt`,
  `clippy`) aligned and respect repo workspace/feature flags.

## Shell & Local Quirks

- When using `bash`, prefer non-interactive tools with plain/machine-readable
  output (`rg`, `fd`, `jq`, `xh`, `sd`, `procs`, `duf`, `dust`, `hexyl`,
  `hyperfine`, `tokei`). Avoid interactive pagers/TUIs (`bat`, `btop`, `broot`,
  `delta`) and never assume shell aliases share another tool's flags.
- Coreutils, diffutils, and findutils on this machine are Rust `uutils`—do not
  assume GNU/BSD flag parity, and keep committed scripts portable.

## External Docs (MCP)

- Check configured doc MCPs (`context7`, `nixos`, `openaiDeveloperDocs`) or
  dependency source when APIs, versions, or flags are uncertain. Resolve the
  library and match the project's installed version; skip lookups for obvious
  local edits.
- Never send secrets or private source code to external doc services.

## Verification Integrity

- Use check-only formatting modes during verification and do not run competing
  formatters.
- Never weaken assertions, disable checks, or add lint/type suppressions just to
  make a failure disappear.
