---
status: active
value: [me]
vault:
horizon:
size: S
---

# Roadmap — claude-devteam

_Last updated: 2026-12-29_

## NOW — Active sprint
- [ ] Verify in a fresh cloud session and on the Mac: is `close-pr` (plugin `bin/`) on PATH, and does the `close-pr` skill run it without a permission prompt? Also check that output redirection (`close-pr r 1 --check > file`) still prompts under that grant. Record the results in the skill's 'Not yet proven' note.
- [ ] Fresh cloud session: confirm `devteam:*` loads from the setup script (unproven until a new container starts)
- [ ] Decide on the local agents/commands left in an older project (`.claude/agents`, kickoff-quick/full) and another (`.claude/commands`)

## NEXT — Queued
- Auto-merge rollout: done in workout-app, training-coach, change engine and li-whisperer; transcriber (#35, Swift on macOS CI) and this repo (CI added 2026-12-29) wait for Håkan's ruleset; research-pod waits for `/feature data off main` (deny rules only until then).
- Prove `verify-on-stop` fires on SubagentStop for the builder in a real `/feature` run (main-session Stop proven 2026-12-21).
- Decide TEAM.md rule 1 ("the lead never writes code on medium/large work"): prompt-audit F8 suggests saying when delegating pays off instead.

## LATER — Horizon
- Two-axis review (standards vs spec) as parallel reviewer subagents
- Weekly architecture-health scheduled task (dead modules, layer breaks, docs that disagree with code)
- Impeccable as a mockup reviewer (scan with skillspector first)
- Plugin evals (`claude plugin eval`) for the core commands

## Done
| Feature | Shipped |
| ------- | ------- |
| Grilling in /feature, /explore, /plan | 2026-09-27 |
| systematic-debugging + verification-before-completion skills | 2026-09-27 |
| Builder finish loop (verify + acceptance criteria, max 10 rounds) | 2026-09-27 |
| Handoff: next-session focus, point-don't-copy, redaction | 2026-09-27 |
| Visual check required for UI work (builder, reviewer, verification) | 2026-10-08 |
| Living-docs PR check hook + "finished = PR open" rule | 2026-11-10 |
| Designer uses the project's design system (personal / company) instead of hardcoded company teal | 2026-11-15 |
| Security-patch autoship rule (TEAM.md rule 8 + skill) | 2026-11-12 |
| Ship-when-done: lead merges finished work, verifies, cleans up | 2026-11-12 |
| Always-on: setup script (cloud), user scope (Mac), all 11 repos aligned | 2026-11-22 |
| Process review; size-based gates, design alternatives, branch-per-session, one review | 2026-11-22 |
| Review depth by risk: none / light / full + risk triggers (ship-when-done) | 2026-12-02 |
| close-pr skill: lead closes superseded/obsolete PRs in every session | 2026-12-02 |
| Report format: short, decisions first (TEAM.md rule 10) | 2026-12-02 |
| Public and shareable: MIT licence, clean history | 2026-12-21 |
| GitHub decides merges (auto-merge), verify-on-stop hook, prompt-audit fixes | 2026-12-21 |
| Software board: one read-only board across repos (`tools/software-board`) | 2026-12-22 |

## Changelog
- 2026-12-29: This repo gets CI (`.github/workflows/ci.yml`): Syntax & JSON, and Tests (`tests/*.sh`, software-board unittest), on every PR, docs included, since skills are Markdown. With a ruleset on `main` the plugin's own PRs merge through `auto-merge` too. Deny list in `.claude/settings.json`. Not part of the plugin, so no version bump.
- 2026-12-29: v1.11.1 — first real auto-merge (workout-app #91: GitHub merged on green, tree identical to the reviewed head). `auto-merge` now prints check names that contain commas or `&` in full. training-coach set up the same way (#26, merged by GitHub). README: Håkan sets rulesets and Allow auto-merge himself (the cloud proxy refuses those writes); deny-rule example updated to the reviewed workout-app list, with its text-only limits.
- 2026-12-22: `tools/software-board` — generator and page for a private board artifact with one tab per repo, refreshed daily. Not part of the plugin, so no version bump.
- 2026-12-21: v1.11.0 — after "Rethinking Claude Code best practices" (claude.dev, 2026-12) and `/doctor prompt-audit`. GitHub decides merges: `bin/auto-merge` + `ship-when-done`/`security-patch-autoship` hand the merge to GitHub auto-merge and refuse without required checks; the lead never merges directly. `verify-on-stop` Stop/SubagentStop hook (main session and builder). Audit fixes: design gate and reviewer verdict consistent across files, stale references, superpowers skills rewritten in a plain register.
- 2026-12-21: Made shareable — MIT licence (Håkan Appelgren), full third-party MIT notice, process review removed from `docs/`, private project names replaced, history rewritten without them.
- 2026-12-02: v1.10.0 — TEAM.md rule 10: reports to Håkan are short and decisions-first (numbered decisions with background, options, consequences and recommendation; then done / result / choices made); a status is one line.
- 2026-12-02: v1.9.0 — skill `close-pr` + validating script `plugins/devteam/bin/close-pr <repo> <n> [--check]`. The skill grants only `Bash(close-pr *)`; the script validates its arguments, uses fixed gh calls, and refuses PRs outside hakanappelgren, by untrusted authors, drafts, or non-bot PRs with activity in the last 72 h. A first `gh api` wildcard grant failed review: it also matched merge, ref force-move and repo delete. ship-when-done cleanup invokes the skill.
- 2026-12-02: v1.8.0 — review depth follows risk, not size. `ship-when-done` condition 2 has three tiers (none: docs/data/deps → CI + smoke; light: small fix → lead's own diff read + tests first; full: medium/large or any risk trigger → reviewer agent). Risk triggers: security/secrets, data writes/migrations, pipeline core or scheduled output, cost/external services, anything a revert doesn't undo. TEAM.md rule 8 points to it.
- 2026-11-22: Always-on — cloud setup script installs devteam at user scope; every repo declares it and checks it loaded at session start; README documents the three layers.
- 2026-11-22: v1.7.0 — Håkan's gates cut to idea + acceptance criteria; design gate only for large UI changes, then 3–5 alternatives; plan gate only for large work. New skill `branch-per-session` (parallel sessions branch from fresh `main`, sync before merge, HANDOFF/ROADMAP conflict rule; worktrees locally). TEAM.md rule 8: one review (reviewer agent), no CI review bot; old rule 8 is now 9. Grilling asks the verification question; plan.md slices are tracer bullets; kickoff creates `main` first.
- 2026-11-22: plugin verified loading in cloud sessions since the repo went public (2026-11-20).
- 2026-11-12: v1.5.0 — skill `ship-when-done`; TEAM.md rule 7 and /feature: after review passes and CI/preview are green, the lead merges, verifies production, cleans up and reports. Håkan's word is still needed for hard-to-undo, schedule, cost/access changes, and open choices.
- 2026-11-12: v1.4.0 — skill `security-patch-autoship` + TEAM.md rule 8: high/critical prod-dependency advisories with a lockfile-only patch bump ship without asking once 8 conditions are proven; production is smoke-checked after merge, reverted on failure, and reported.
- 2026-11-10: v1.3.0 — PreToolUse hook blocks `gh pr create` when code changed without a ROADMAP/HANDOFF update; TEAM.md rule: finished work = docs updated, pushed, PR open; merge on Håkan's word.
- 2026-10-08: v1.2.0 — screenshot + visual check required before UI work counts as done; style-applied E2E guard.
- 2026-09-27: v1.1.0 — grilling, debugging/verification skills, builder finish loop, handoff upgrades.
- 2026-09-27: Created — team imported from an earlier project (the most current copy).
