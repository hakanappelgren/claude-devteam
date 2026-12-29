# claude-devteam

Håkan's Claude Code dev team, packaged as a plugin so every project uses **one** copy.
Before this, the agents and commands were copied into each project and the copies drifted apart.

## What's in it

`plugins/devteam/` — six specialist agents (researcher, designer, builder, test-writer, reviewer,
doc-keeper), the slash commands that run the gated feature process, and the process skills they
call. `TEAM.md` holds the rules of engagement. `hooks/` holds two checks that live in the machine,
not in the prompt:

- **Living docs:** `gh pr create` is blocked when code changed but `docs/ROADMAP.md` /
  `docs/HANDOFF.md` did not (docs-only branches and repos without a ROADMAP pass).
- **Verify on stop:** a session or subagent cannot finish while the project's check is red. It runs
  `scripts/check.sh`, or else `npm run verify`, only when the code changed since the last green
  run, and lets go after 3 failures on the same code state so the failure is reported, not looped.
  Subagents: only the builder is held to it (identified by `agent_type` in the hook input, which
  older Claude Code versions do not send: there the builder is not held); the reviewer and test-writer report a red verify.
  A verify that is red for reasons outside the code (dependencies not installed in a fresh
  container) also blocks, up to 3 times. Turn it off with `DEVTEAM_VERIFY_ON_STOP=0`. It runs
  outside any sandbox, like any hook.

Tests: `bash tests/test-check-living-docs.sh`, `bash tests/test-verify-on-stop.sh` and
`bash tests/test-auto-merge.sh` (stub `gh`, no network).

`bin/` holds two validating scripts the skills grant instead of raw `gh api`: `close-pr` and
`auto-merge` (see below).

## Always on — three layers (2026-11-22)

The plugin used to load only when a session started inside one repo whose settings declared it,
so multi-repo cloud sessions and older projects ran without it. Now:

1. **Cloud (claude.ai app, web/desktop/phone):** the Default environment's setup script installs
   devteam at user scope before Claude starts, in every fresh session, whichever repos are attached:
   `claude plugin marketplace add hakanappelgren/claude-devteam && claude plugin install devteam@hakan-devteam --scope user`.
   Other environments need the same script added in Settings.
2. **Mac (VS Code, terminal, desktop app):** run that same pair of commands once in a terminal.
   User scope means every folder, not only repos that declare it.
3. **Each repo:** `.claude/settings.json` declares the marketplace and enables the plugin, and
   CLAUDE.md's `## Process` section has Claude check at session start that `devteam:*` loaded and
   say so if not. All of Håkan's repos were aligned on 2026-11-22.

## Using it in a project

Add to the project's `.claude/settings.json` (the `new-project` and `sync-project` skills do this):

```json
"extraKnownMarketplaces": {
  "hakan-devteam": { "source": { "source": "github", "repo": "hakanappelgren/claude-devteam" } }
},
"enabledPlugins": { "devteam@hakan-devteam": true }
```

Commands are namespaced by the plugin: type `/devteam:feature`, `/devteam:handoff` and so on
(the command menu autocompletes from `/feature`).

## Repo setup for auto-merge

The lead never merges itself: `ship-when-done` runs `auto-merge`, which turns on GitHub's
auto-merge, and GitHub merges once the required checks pass. Each repo needs, once:

1. **A CI job with a stable name** that runs the project's verify and build on every PR (not behind
   a condition: a skipped job counts as passed).
2. **A branch rule on the default branch** (Settings → Rules → Rulesets, or Branches) that requires
   a PR and that job by name, tied to the GitHub Actions app (otherwise a commit status anyone with
   write access posts can satisfy it), with the branch up to date before merging, and with no
   bypass for admins: the session acts as Håkan. On a private repo this
   needs a paid GitHub plan; without it `auto-merge` refuses and the PR waits for Håkan.
3. **Settings → General → Allow auto-merge** on (and "Automatically delete head branches").
   Håkan sets steps 2 and 3 himself in GitHub: a cloud session's GitHub proxy refuses writes to
   rulesets and repo settings, and a local session should not hold that right anyway.
4. **Deny rules** in `.claude/settings.json`, so the rule above cannot be bypassed from a session.
   The `git *push` forms also catch `git -c x=y push` and `git -C dir push` (sessions use absolute
   paths, so `git -C` and `cat /abs/.env.local` are the normal forms, hence the `-C`/`*/` rules); `main` is matched
   exactly so a branch such as `maintenance-fix` still pushes:

```json
"permissions": {
  "deny": ["Bash(gh pr merge *)", "Bash(gh api *pulls/*/merge*)", "Bash(gh api *auto_merge*)",
           "Bash(gh api graphql*mergePullRequest*)", "Bash(gh api graphql*enablePullRequestAutoMerge*)",
           "Bash(git *push * main)", "Bash(git *push * main *)", "Bash(git *push *:main*)",
           "Bash(git *push *refs/heads/main*)", "Bash(git *push *+*)", "Bash(git *push *--force*)",
           "Bash(git *push -f*)", "Bash(git *push * -f*)", "Bash(git *push *--all*)",
           "Bash(git *push *--mirror*)", "Bash(git * --hard*)", "Bash(git clean *)",
           "Bash(git -C * clean *)", "Bash(git -c * clean *)",
           "Read(.env)", "Read(.env.local)", "Read(.env.*.local)",
           "Read(**/.env)", "Read(**/.env.local)", "Read(**/.env.*.local)",
           "Bash(* .env)", "Bash(* .env.local*)", "Bash(*/.env)", "Bash(*/.env.local*)"]
}
```

These match the command text only, not what a script does inside. A side effect: a `git commit -m`
whose message says "push" together with `+`, `--force`, ` -f` or a final ` main` is denied too;
use `git commit -F <file>` for such a message. The ruleset, not these rules, is what enforces the merge.

Check with `auto-merge <repo> <number> --check`: it prints the required checks GitHub will wait
for and whether the rule binds the session (it acts as Håkan; an admin bypass makes the script refuse).

## Changing the team

Edit here, never in a project. Then bump `version` in `plugins/devteam/.claude-plugin/plugin.json`,
open a PR. CI (Syntax & JSON, Tests) runs on every PR; with the `main` ruleset in place the PR goes through `auto-merge` like in the other repos (until then `auto-merge` refuses and Håkan merges). Then refresh the local copy — updating the marketplace alone is **not**
enough, each project keeps its installed version until it is reinstalled:

```bash
claude plugin marketplace update hakan-devteam
for p in ~/dev/projects/active/*/; do
  grep -q devteam@hakan-devteam "$p/.claude/settings.json" 2>/dev/null &&
    (cd "$p" && claude plugin install devteam@hakan-devteam --scope project && git checkout -q .claude/settings.json)
done
```

(`git checkout` undoes the key reordering the installer writes into settings.json.) Start a new
Claude Code session afterwards — plugins load at session start.
Project-specific rules belong in that project's `CLAUDE.md`, not in a fork of a command.

## Adding a third-party skill

Scan it first: `skillspector scan <path-or-url> --no-llm` (installed via `uv tool`).
The verdict is a triage signal, not a judgement — read every HIGH/CRITICAL line it points at.
In the first scans (2026-09-27) all four DO_NOT_INSTALL flags were benign: a debugging example
listing macOS keychains, and a plugin reading its own state file in `.claude/`. Copy only the
files you need, and record the source and licence in `plugins/devteam/THIRD_PARTY_NOTICES.md`.

## Licence

MIT, © 2026 Håkan Appelgren: see `LICENSE`. The adapted third-party skills keep their own MIT
notices in `plugins/devteam/THIRD_PARTY_NOTICES.md`.
