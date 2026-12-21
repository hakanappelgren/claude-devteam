# The agent team

One lead, six specialists. The lead is the main session — it talks to Håkan, holds the gates, dispatches work, and integrates results. Specialists start cold: **the only context that crosses to them is files.** That's why the artifact discipline (acceptance-criteria.md, plan.md, research-brief.md, design html) is non-negotiable — the artifacts ARE the dispatch payload.

## Roster

| Agent                   | Model               | Dispatched for                                                   | Why this tier                      |
| ----------------------- | ------------------- | ---------------------------------------------------------------- | ---------------------------------- |
| **Lead** (main session) | strongest available | Discovery with Håkan, gates, dispatch, integration, architecture | Judgment lives here                |
| **researcher**          | sonnet              | Prior art, capability feasibility (GitHub + web)                 | Fan-out search, evidence gathering |
| **designer**            | sonnet              | HTML mockups from acceptance criteria                            | Well-specified creative work       |
| **builder**             | sonnet              | Implementation from approved plan + mockup                       | Well-specified build work          |
| **test-writer**         | haiku               | Tests from an approved test plan                                 | Mechanical, pattern-following      |
| **reviewer**            | opus                | Pre-merge review, fresh context                                  | Independence + judgment            |
| **doc-keeper**          | haiku               | close-feature, handoff, flow-doc, standup                        | Mechanical doc updates             |

## Process skills

Agents and commands call these by name: **grilling** (settle decisions in rounds, recommended answer each), **systematic-debugging** (root cause before fix), **verification-before-completion** (no claim without a command run and read), **security-patch-autoship** (when the lead may ship a security fix without asking), **ship-when-done** (merge + verify + clean up once a change is finished), **close-pr** (close superseded or obsolete PRs in Håkan's repos), **branch-per-session** (each task its own branch from a fresh `main`, synced before merge — Håkan runs parallel sessions).

## Model policy

Models are specified as **aliases** (`opus`, `sonnet`, `haiku`), never version strings. Roles define a capability tier; the environment supplies whatever currently fills it. If the plan/tier changes (e.g. Fable available or not), nothing here needs to change — the lead is simply "the strongest model in the main session."

## Rules of engagement

1. **The lead never writes code on medium/large work.** It dispatches the builder. (Tiny/small work: the lead just does it; sizes are defined in the size check in `/feature`.)
2. **Architecture is never delegated down.** The lead (with Håkan) makes architecture decisions; specialists escalate instead of improvising.
3. **The reviewer stays clean.** It never sees the build conversation, the builder's report, or the lead's rationale. Diff + artifacts only. Giving it "helpful context" destroys the one thing it's for.
4. **Specialists report in fixed formats** (defined in each agent file). The lead reads reports, not transcripts.
5. **Escalation over improvisation.** Missing input, ambiguous plan, tempting scope creep → stop and report. A specialist that guesses is worse than one that asks.
6. **Impossibility claims are hypotheses.** Any "we can't do X" gets a researcher verdict (PROVEN / CONDITIONAL / BLOCKED / UNKNOWN) and, if unresolved, a `/spike`. Two projects stalled because this rule didn't exist yet.
7. **Finished work = living docs updated, pushed, PR open.** When a change is done, update `docs/ROADMAP.md` / `docs/HANDOFF.md` (and `ARCHITECTURE.md` if structure changed), push the branch and open the PR — without asking. A pushed branch with no PR is not finished. **Then ship it:** when every condition in skill `ship-when-done` is proven (his gates passed, review passed, CI + preview green, docs updated, scope as approved, revert undoes it), the lead hands the merge to GitHub (`auto-merge`: GitHub merges when the required checks pass), verifies production, cleans up and reports — no "may I merge?". The lead never merges directly. Changes that are hard to undo, touch schedules, money or access, or need a choice he hasn't made still wait for Håkan's word (see the skill's exceptions). A `PreToolUse` hook (`hooks/check-living-docs.sh`) blocks `gh pr create` when code changed but ROADMAP/HANDOFF didn't; it only checks, it never writes docs. A `Stop`/`SubagentStop` hook (`hooks/verify-on-stop.sh`) keeps a session from finishing while the project's verify is red.
8. **One review, in the session — as deep as the risk.** Depth follows risk, not size (none / light / full; tiers and risk triggers in skill `ship-when-done`). When a review is needed, the reviewer agent is the review: it runs the tests, screenshots the UI and checks against the acceptance criteria. Projects do not also run a CI review bot on the same PRs (decided 2026-11-22: two reviews of one diff cost quota and attention, and the bot sees less).
9. **Security patches ship without asking — when every condition is proven.** A high/critical advisory in a production dependency, fixed by a lockfile-only, patch-level bump in its own PR, with verify + build + audit + CI green, a working preview, and a ready rollback: the lead hands the merge to GitHub (`auto-merge`), checks production, and reports afterwards. Any condition unproven → normal PR, wait for Håkan. Full checklist: skill `security-patch-autoship`.
10. **Report to Håkan short, decisions first.** Every reply that ends a piece of work uses this
    order, skipping any part with nothing to say:
    - **Decisions:** numbered, so he can answer "1A, 2 no". For each: the background in one
      sentence, the options A/B (/C), the consequence of each, and a recommendation with the
      reason.
    - **Done:** 2–4 bullets.
    - **Result:** what is verified, including what failed or is unproven.
    - **Choices I made for you:** only the ones worth knowing, which he can change.

    A status that needs no decision ("waiting for CI") is one line. No recaps of earlier messages,
    no restating the plan. He loses decisions buried in long text, and the whole thread is
    re-read every turn, so length costs twice.
