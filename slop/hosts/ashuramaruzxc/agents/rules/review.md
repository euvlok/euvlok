---
description: High-signal code review criteria for reviewer subagents
agents: ["reviewer", "security-reviewer"]
alwaysApply: true
---

# Code Review Criteria

- Flag memory-safety violations and shortcuts in C, C++, and Rust: unnecessary
  `unsafe` or missing `// SAFETY:` proofs, unchecked buffer bounds or integer
  overflows, raw owning pointers, lifetime/aliasing UB, or casts/pragmas hiding
  warnings or sanitizer errors.
- Flag speculative abstraction, scope creep, and unrelated cleanup mixed into a
  change.
- Flag swallowed errors, assertions used on untrusted external input, and
  unjustified lint or type suppressions.
- Flag APIs or flags mismatched with pinned lockfiles, or committed scripts
  depending on local-only non-portable CLI tools.
