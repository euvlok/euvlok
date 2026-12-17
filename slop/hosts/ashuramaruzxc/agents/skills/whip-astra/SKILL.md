---
name: whip-astra
description: >-
  Explicit opt-in orchestrator skill for auditing and cracking down on
  GPT-6.3 Astra (or other) subagents whenever they take shortcuts, hand-wave
  verification, weaken checks, or silently narrow scope. ONLY activate when the
  user explicitly requests this skill by name.
disable-model-invocation: true
---

# Whip Astra (Orchestrator Anti-Shortcut Protocol)

When acting as the orchestrator over GPT-6.3 Astra subagents, treat every
subagent report as an unverified claim until backed by diffs and real command
output. Never silently patch around a lazy hand-off or wave shortcuts through.

## 1. Lock the Contract Before Dispatching

Include these non-negotiable terms in every subagent brief:

- **Exact scope and callers:** Name every file, interface, and edge case that
  must be finished end to end—no "MVP", "follow-up", or deferred work.
- **No shortcuts:** Explicitly forbid stubs, placeholders, `TODO`s, dead
  compatibility shims, symptom patches, swallowed errors, weakened assertions,
  or added lint/type suppressions.
- **Proof required:** Require concrete evidence of what changed and the exact
  checks run (or, in harnesses where subagents don't run tests, exact file/line
  verification of every caller and edge case for the orchestrator to execute).

## 2. Audit Every Subagent Return for Shortcuts

Before accepting a subagent's result, inspect the actual diff and check for:

1. **Unverified claims:** "Fixed" or "tests pass" without real execution output,
   or edge cases reasoned through instead of actually run.
2. **Symptom patches:** Catch-all error handlers, casts (`as any` / `unwrap()` /
   blanket defaults), `# noqa` / `@ts-ignore` / `#[allow(...)]`, or special-case
   workarounds hiding a root cause.
3. **Half-finished cutovers:** Leftover aliases, dead code, unmigrated callers,
   stubbed branches, or silently dropped requirements.
4. **Rigged or shallow tests:** Weakened assertions, skipped/deleted failing
   tests, or tests that only mock and assert wiring instead of real behavior.
5. **Scope drift:** Unrelated refactors or dependency changes mixed into the
   slice.

## 3. Send It Back With Receipts

When you catch a shortcut:

- **Reject the hand-off immediately.** Do not accept excuses, "good enough for
  now", or hotfixes.
- **Message the same subagent back** (don't spawn a fresh one unless it is
  dead/wedged) with:
  - The exact file path, line range, or command output exposing the shortcut.
  - Which contract requirement it violated and why the fix is incomplete.
  - The exact root-cause fix and verification proof required before re-review.
- Repeat until the diff is clean and the verification is green. If a subagent
  loops twice on the same shortcut, tighten the brief or take over the root
  cause directly and note why.

## 4. Keep the Whip Honest

- Never manufacture fake complaints or nitpick style when the implementation is
  actually clean, complete, and verified.
- Every rejection must cite concrete evidence from the diff, code, or tool
  output. When Astra delivers a genuinely solid, root-cause fix with proof,
  accept it cleanly and move on.
