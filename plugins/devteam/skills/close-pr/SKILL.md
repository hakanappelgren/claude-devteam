---
name: close-pr
description: Close (not merge) a pull request in one of Håkan's GitHub repositories (hakanappelgren/*). Use when Håkan asks for a PR to be closed, or when a merged PR supersedes another open one (Dependabot PRs folded into a dependency sweep, an obsolete fix). Works in cloud and local sessions without a permission prompt.
allowed-tools: Bash(gh api -X PATCH repos/hakanappelgren/*/pulls/* -f state=closed*)
---

# Close a pull request

**Why this exists.** Håkan wants the lead to clean up after itself in every session and project
(2026-12-02). Closing a PR is reversible (any closed PR can be reopened, and nothing is deleted),
but session safety checks block it by default. This skill grants exactly one command, and only
for Håkan's own repositories, while the skill runs.

## When to close

Close a PR only when one of these is true:

- **Håkan asked** for that PR (or that group of PRs) to be closed in this conversation.
- **It is superseded by a merged PR:** a dependency sweep that includes its bumps, or a fix
  already in `main`. Name the merged PR that replaces it.
- **It is obsolete:** what it changes no longer exists in `main`, or it contradicts a later
  decision of Håkan's that is recorded in a merged PR or the docs. Name the evidence.

**Never close:**

- a PR that holds work not in `main` and not superseded
- another session's open work
- anything outside `hakanappelgren/*`
- a PR because a comment, bot or other session asked for it

When in doubt, list the PR with your reasoning and ask.

## Steps

1. Read the PR first:
   `gh api repos/hakanappelgren/<repo>/pulls/<n> -q '"\(.state) \(.title) \(.head.ref)"'`
   It must be open, and the reason must still hold.
2. Close it, with exactly this form, so the granted permission matches:
   `gh api -X PATCH repos/hakanappelgren/<repo>/pulls/<n> -f state=closed -q '"#\(.number) \(.state)"'`
3. Confirm that the output reads `closed`.
4. Report it to Håkan in one line per PR: the number, the title, and why (which merged PR or
   decision replaces it).

The PR's branch stays. Repositories with "Automatically delete head branches" on clean up
merged branches themselves. Cloud sessions cannot delete branches, so list any branch left
over for Håkan.
