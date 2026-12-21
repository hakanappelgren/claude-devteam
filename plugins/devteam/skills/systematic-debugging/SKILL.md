---
name: systematic-debugging
description: Use when encountering any bug, test failure, or unexpected behavior, before proposing fixes
---

# Systematic Debugging

Adapted from obra/superpowers `systematic-debugging` (MIT, © 2025 Jesse Vincent): the method is
kept, the wording is rewritten in a plain register for current models.

## The principle

Find the root cause before changing code. A fix aimed at a symptom tends to move the bug rather
than remove it, and every guessed change makes the next diagnosis harder. This holds for simple
bugs and urgent ones too: a short investigation is usually faster than a series of guesses.

Use it for test failures, production bugs, unexpected behaviour, performance problems, build
failures and integration issues.

## 1. Investigate the root cause

- **Read the error in full:** the whole message and stack trace, with line numbers, file paths
  and error codes. It often names the cause.
- **Reproduce it reliably** and note the exact steps. If it does not reproduce, gather more data
  instead of guessing.
- **Check what changed:** the diff, recent commits, new dependencies, config, environment.
- **In a system with several components** (CI → build → signing, API → service → database), log
  what enters and leaves each boundary and whether config and environment reach it. Run once to
  see where it breaks, then investigate that component. Example:

  ```bash
  # Layer 1: workflow
  echo "IDENTITY: ${IDENTITY:+SET}${IDENTITY:-UNSET}"
  # Layer 2: build script
  env | grep IDENTITY || echo "IDENTITY not in environment"
  # Layer 3: signing
  security find-identity -v
  codesign --sign "$IDENTITY" --verbose=4 "$APP"
  ```

- **When the error surfaces deep in a call stack,** trace the bad value backwards to where it
  originates and fix it there (`root-cause-tracing.md` in this directory).

## 2. Compare with what works

Find similar code in the same codebase that works. If you are following a reference
implementation, read all of it. List every difference between the working and the broken case,
including the ones that look irrelevant, and what each depends on (settings, config,
environment, assumptions).

## 3. One hypothesis at a time

State it: "I think X is the root cause because Y." Test it with the smallest change that can
confirm or refute it, one variable at a time. If it is refuted, form a new hypothesis rather
than adding another change on top. If you do not understand something, say so and research it.

## 4. Fix the cause

1. Write a failing test that reproduces the bug first (an automated test where there is a
   framework, a script otherwise). TDD rules: `${CLAUDE_PLUGIN_ROOT}/agents/builder.md`.
2. Make one change that addresses the root cause: no bundled refactoring or side improvements.
3. Verify: the new test passes, no other test broke, and the original symptom is gone. Use the
   `verification-before-completion` skill before reporting success.
4. If the fix does not work, go back to step 1 with what you learned.

**After three failed fixes, stop fixing.** When each fix exposes a new problem somewhere else,
needs a large refactor, or creates new symptoms, the likely problem is the design, not the
latest hypothesis. Stop and report to the lead what you tried, what each attempt showed and why
you suspect the design. A lead in the main session takes it to Håkan, because changing the
design is his and the lead's decision.

## Signs you have drifted into guessing

- planning to fix now and investigate later
- changing several things before one test run
- proposing a fix before tracing where the bad value comes from
- "it's probably X" without evidence for X
- each fix revealing a new problem in a different place

## When there is no root cause in the code

If the investigation shows the cause is truly environmental, timing-dependent or external,
document what you investigated, add appropriate handling (retry, timeout, clear error) and
logging for the next time. Before concluding this, check that the investigation was complete:
this conclusion is more often an unfinished investigation than a real external cause.

## Supporting techniques in this directory

- `root-cause-tracing.md`: trace a bug backwards through the call stack to its trigger
- `defense-in-depth.md`: where to add validation once the root cause is found
- `condition-based-waiting.md`: replace arbitrary timeouts with condition polling
