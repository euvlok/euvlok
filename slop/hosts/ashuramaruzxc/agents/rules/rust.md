---
description: Rust strict memory safety, error handling, rustdoc, and tooling
globs: ["**/*.rs", "**/Cargo.toml"]
---

# Rust

## Memory Safety (No Shortcuts or Hacks)

- Write 100% safe Rust by default. Never introduce `unsafe`, `transmute`, raw
  pointers, `MaybeUninit`, `get_unchecked`, `from_raw_parts`, or manual
  `Send`/`Sync` impls to bypass the borrow checker, work around lifetime errors,
  or take shortcuts.
- Use `unsafe` only when strictly required (FFI, OS/hardware boundaries, or a
  proven bottleneck with no safe equivalent). Keep every `unsafe` block minimal,
  encapsulate it behind a sound safe API, prove every invariant (alignment,
  validity, aliasing, initialization, lifetime, bounds) in a `// SAFETY:`
  comment, and document caller obligations in `# Safety` rustdoc.
- Handle arithmetic overflow and indexing explicitly (`checked_*`,
  `saturating_*`, `.get(...)`); avoid `unwrap`/`expect` on externally
  influenced values.
- Never silence borrow-checker, Clippy, or Miri/sanitizer findings with
  `#[allow(...)]` or unsound hacks—fix the root cause. Run `cargo miri test`
  (when available) on changes involving `unsafe`.

## Contracts, Tooling & Docs

- Default tooling: `cargo fmt --check`, `cargo clippy`, `cargo test` (respect
  repo workspace and feature flags; keep toolchain components aligned).
- Express contracts with enums, traits, `Option`, and `Result`; propagate with
  `?`. Document intentional panics explicitly.
- Docs: use rustdoc (`///`) with `# Errors`, `# Panics`, and `# Safety` sections
  on public APIs where applicable.
