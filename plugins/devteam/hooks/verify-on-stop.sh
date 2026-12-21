#!/usr/bin/env bash
# Stop / SubagentStop hook: a session (or the builder) cannot finish with a red verify.
#
# Runs the project's own check when the code changed since the last green run:
#   scripts/check.sh if it exists, else `npm run verify` if package.json defines it, else nothing.
# Exit 0 = may stop. Exit 2 = keep going; stderr (the failing output) goes back to Claude.
#
# Why a hook and not text: an instruction to verify can be skipped or lost when the context is
# compacted; a Stop hook runs every time (claude.dev, "Rethinking Claude Code best practices").
#
# Guards:
# - skip when nothing changed: a clean tree on a commit already on the remote default branch,
#   or the same code state that already passed (a Q&A turn costs nothing)
# - give up after 3 failures on the same code state: then let it stop, and say so, so it is
#   reported instead of looping (Claude Code itself ends the turn after 8 blocks in a row:
#   code.claude.com/docs/en/hooks, Stop)
# - opt out per session or machine with DEVTEAM_VERIFY_ON_STOP=0
# - subagents: only the builder is held to a green verify. The reviewer and test-writer may
#   legitimately finish with a red verify (they report it), and the others do not write code.
# State lives in the repo's git dir (never committed, per worktree).

MAX_FAILS=3
TAIL_LINES=60

input=$(cat)
[ "${DEVTEAM_VERIFY_ON_STOP:-1}" = 0 ] && exit 0

# Read a top-level string field from the hook JSON without jq (values here hold no quotes).
field() { printf '%s' "$input" | sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1; }

if [ "$(field hook_event_name)" = SubagentStop ]; then
  case "$(field agent_type)" in
    builder|*:builder) ;;
    *) exit 0 ;;
  esac
fi

# The directory the agent works in; the session's start directory if the input has none.
dir=$(field cwd)
top=""
for d in "$dir" "${CLAUDE_PROJECT_DIR:-}" "$PWD"; do
  [ -n "$d" ] && top=$(cd "$d" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null) && break
done
[ -n "$top" ] || exit 0
cd "$top" || exit 0
gitdir=$(git rev-parse --absolute-git-dir 2>/dev/null) || exit 0

if [ -f scripts/check.sh ]; then
  cmd=(bash scripts/check.sh); label="scripts/check.sh"
elif [ -f package.json ] && grep -Eq '"verify"[[:space:]]*:' package.json; then
  cmd=(npm run verify --silent); label="npm run verify"
else
  exit 0
fi

# Nothing to verify: clean tree and HEAD already on the remote default branch.
base=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)
[ -n "$base" ] || base=origin/main
if [ -z "$(git status --porcelain 2>/dev/null)" ] &&
   git merge-base --is-ancestor HEAD "$base" 2>/dev/null; then
  exit 0
fi

# Fingerprint of the code state: HEAD plus every uncommitted change, untracked files included.
fingerprint=$(
  {
    git rev-parse HEAD 2>/dev/null
    git diff HEAD 2>/dev/null
    git ls-files --others --exclude-standard 2>/dev/null |
      while IFS= read -r f; do printf '%s\n' "$f"; cat -- "$f" 2>/dev/null; done
  } | git hash-object --stdin
)
pass_file="$gitdir/devteam-verify-pass"
fail_file="$gitdir/devteam-verify-fail"

[ "$(cat "$pass_file" 2>/dev/null)" = "$fingerprint" ] && exit 0

fails=0
[ -f "$fail_file" ] && read -r last_fp last_n 2>/dev/null <"$fail_file"
[ "$last_fp" = "$fingerprint" ] && [[ $last_n =~ ^[0-9]+$ ]] && fails=$last_n

if [ "$fails" -ge "$MAX_FAILS" ]; then
  msg="devteam: $label still fails after $MAX_FAILS attempts on this code state. Stopping anyway: report the failure to Håkan with its output; do not claim the work is done."
  printf '{"systemMessage":"%s"}\n' "$msg"
  exit 0
fi

out=$("${cmd[@]}" 2>&1)
code=$?

if [ "$code" -eq 0 ]; then
  printf '%s\n' "$fingerprint" >"$pass_file"
  rm -f "$fail_file"
  exit 0
fi

fails=$((fails + 1))
printf '%s %s\n' "$fingerprint" "$fails" >"$fail_file"
{
  echo "devteam: $label failed (exit $code), attempt $fails of $MAX_FAILS on this code state."
  echo "Fix the cause before finishing; if it cannot be fixed here, say so in the report."
  echo "--- last $TAIL_LINES lines ---"
  printf '%s\n' "$out" | tail -n "$TAIL_LINES"
} >&2
# A line on stdout keeps Claude Code from reading the stderr above as a missing script.
echo "devteam: verify failed"
exit 2
