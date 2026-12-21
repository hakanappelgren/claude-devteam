#!/usr/bin/env bash
# Tests for plugins/devteam/hooks/verify-on-stop.sh.
# Each case builds a throwaway repo with a local bare "origin" and a scripts/check.sh whose result
# is controlled by a file, then feeds the hook a fake Stop payload.
# Run: bash tests/test-verify-on-stop.sh

HOOK="$(cd "$(dirname "$0")/.." && pwd)/plugins/devteam/hooks/verify-on-stop.sh"
STOP='{"hook_event_name":"Stop","stop_hook_active":false}'
fails=0

# new_repo [check|npm|none] — fresh repo on main, pushed, then a feature branch.
new_repo() {
  local dir; dir=$(mktemp -d)
  git init -q --bare "$dir/origin.git"
  git init -q -b main "$dir/work"
  cd "$dir/work" || exit 1
  git config user.email t@t; git config user.name t
  git remote add origin "$dir/origin.git"
  echo app > app.js
  echo 0 > .result; echo .result > .gitignore; echo .count >> .gitignore
  case "${1:-check}" in
    check) mkdir scripts
           printf 'echo run >> .count\necho "check output"\nexit "$(cat .result)"\n' > scripts/check.sh ;;
    npm)   printf '{"name":"t","version":"1.0.0","scripts":{"verify":"sh verify.sh"}}\n' > package.json
           printf 'echo run >> .count\nexit "$(cat .result)"\n' > verify.sh ;;
  esac
  git add -A; git commit -qm init; git push -q origin main 2>/dev/null
  git remote set-head origin main >/dev/null 2>&1
  git checkout -qb feature
  export CLAUDE_PROJECT_DIR="$dir/work"
}

runs() { [ -f .count ] && wc -l < .count | tr -d ' ' || echo 0; }

# expect <name> <exit-code>
expect() {
  local out code
  out=$(printf '%s' "$STOP" | bash "$HOOK" 2>&1); code=$?
  if [ "$code" = "$2" ]; then echo "PASS  $1"; else echo "FAIL  $1 (exit $code, want $2): $out"; fails=$((fails+1)); fi
}
# expect_runs <name> <n> — scripts/check.sh ran n times in total
expect_runs() {
  if [ "$(runs)" = "$2" ]; then echo "PASS  $1"; else echo "FAIL  $1 (ran $(runs) times, want $2)"; fails=$((fails+1)); fi
}

new_repo none; echo x >> app.js
expect "no check command: passes" 0

new_repo check
expect "clean tree, nothing new vs origin: skipped" 0
expect_runs "  ...and the check did not run" 0

new_repo check; echo x >> app.js
expect "changed code, check green: passes" 0
expect_runs "  ...and the check ran once" 1
echo 1 > .result
expect "same code state again: not re-run" 0
expect_runs "  ...the check did not run again" 1

new_repo check; echo 1 > .result; echo x >> app.js
expect "changed code, check red: blocks" 2
expect "red again, attempt 2: blocks" 2
expect "red again, attempt 3: blocks" 2
expect "after 3 failures on the same state: lets it stop" 0
expect_runs "  ...and did not run a 4th time" 3
echo y >> app.js
expect "new code state: checks again and blocks" 2

new_repo check; echo 1 > .result; echo x >> app.js
expect "red: blocks" 2
echo 0 > .result; echo fix >> app.js
expect "fixed: passes" 0

new_repo check; echo 1 > .result; echo x > new-file.js
expect "untracked file counts as a change" 2

new_repo check; echo x >> app.js; git commit -qam work
expect "committed but unpushed work is checked" 0
expect_runs "  ...the check ran" 1

new_repo check; echo 1 > .result; echo x >> app.js
DEVTEAM_VERIFY_ON_STOP=0 expect "opt-out env var: passes without running" 0
expect_runs "  ...the check did not run" 0

new_repo check; echo 1 > .result; echo x >> app.js
out=$(printf '%s' "$STOP" | bash "$HOOK" 2>/dev/null)
if [ -n "$out" ]; then echo "PASS  a block also writes to stdout"; else echo "FAIL  a block also writes to stdout"; fails=$((fails+1)); fi

if command -v npm >/dev/null && command -v node >/dev/null; then
  new_repo npm; echo 1 > .result; echo x >> app.js
  expect "npm run verify red: blocks" 2
  echo 0 > .result; echo y >> app.js
  expect "npm run verify green: passes" 0
  expect_runs "  ...npm verify ran twice in total" 2
else
  echo "SKIP  npm cases (npm/node not installed)"
fi

cd /tmp && CLAUDE_PROJECT_DIR=/tmp expect "outside a git repo passes" 0

# Subagents: only the builder is held to a green verify.
new_repo check; echo 1 > .result; echo x >> app.js
STOP='{"hook_event_name":"SubagentStop","agent_type":"devteam:reviewer","stop_hook_active":false}'
expect "SubagentStop reviewer: never blocked" 0
STOP='{"hook_event_name":"SubagentStop","agent_type":"devteam:test-writer","stop_hook_active":false}'
expect "SubagentStop test-writer: never blocked" 0
expect_runs "  ...the check did not run for them" 0
STOP='{"hook_event_name":"SubagentStop","agent_type":"devteam:builder","stop_hook_active":false}'
expect "SubagentStop builder: blocked on red" 2

# The cwd in the hook input wins over the session start directory.
new_repo check; echo 1 > .result; echo x >> app.js; repo=$PWD
cd /tmp; export CLAUDE_PROJECT_DIR=/tmp
STOP='{"hook_event_name":"Stop","cwd":"'"$repo"'","stop_hook_active":false}'
expect "cwd from the hook input is used" 2

echo
[ "$fails" -eq 0 ] && echo "All tests passed." || { echo "$fails test(s) failed."; exit 1; }
