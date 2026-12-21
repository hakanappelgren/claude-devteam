---
name: verification-before-completion
description: Use when about to claim work is complete, fixed, or passing, before committing or creating PRs - requires running verification commands and confirming output before making any success claims; evidence before assertions always
---

# Verification Before Completion

Adapted from obra/superpowers `verification-before-completion` (MIT, © 2025 Jesse Vincent): the
checks are kept, the wording is rewritten in a plain register for current models.

## The principle

A claim about the state of the work ("tests pass", "fixed", "done") is backed by a command you ran
after the last change to the code it covers, and whose output you read. Håkan does not read the
diff, so your report is what he relies on; a claim without evidence is a guess presented as a fact.

For each claim:

1. Name the command that would prove it.
2. Run it in full, fresh, not a subset and not an earlier run.
3. Read the whole output and the exit code; count the failures.
4. Report what it shows. If it shows a failure, report the failure with its output.

A check that only parses the code, or one that failed to start, proves nothing about behaviour.
When the evidence is partial, say which part is proven and which is not.

## Common failures

| Claim | Requires | Not sufficient |
|-------|----------|----------------|
| Tests pass | Test command output: 0 failures | Previous run, "should pass" |
| Linter clean | Linter output: 0 errors | Partial check, extrapolation |
| Build succeeds | Build command: exit 0 | Linter passing, logs look good |
| Bug fixed | Test original symptom: passes | Code changed, assumed fixed |
| Regression test works | Red-green cycle verified | Test passes once |
| Agent completed | VCS diff shows changes | Agent reports "success" |
| Requirements met | Line-by-line checklist | Tests passing |
| UI looks right | Screenshot of every changed screen (light + dark) that you opened and looked at | Tests passing, HTTP 200, grepping CSS for class names |

## Patterns

**Tests:** run the test command, see "34/34 pass", then say "all tests pass". Not "should pass now".

**Regression tests (red-green):** write the test, run it (passes), revert the fix, run it (must
fail), restore the fix, run it (passes). A regression test that was never seen failing is not
known to test anything.

**Build:** run the build and see exit 0. A passing linter does not show that the code compiles.

**Requirements:** re-read the plan or acceptance criteria, make a checklist, check each item, then
report the gaps or completion. Passing tests are not the same as met requirements.

**Delegated work:** a subagent's "success" is a report, not evidence. Check the diff and run the
checks yourself before you pass it on.

## When it applies

Before any statement that the work is done, fixed or passing, however it is worded, and before
committing, opening a PR, marking a task complete, moving to the next task or reporting to Håkan.
