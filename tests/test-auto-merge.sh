#!/usr/bin/env bash
# Tests for plugins/devteam/bin/auto-merge against a stub `gh` (no network).
# The stub answers by endpoint from environment variables and logs every call, so each case can
# check both the exit code and which GitHub calls were (not) made.
# Run: bash tests/test-auto-merge.sh

SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/plugins/devteam/bin/auto-merge"
HEAD=0123456789abcdef0123456789abcdef01234567
fails=0
stubdir=$(mktemp -d)
LOG="$stubdir/calls.log"
export LOG

cat >"$stubdir/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$LOG"
args="$*"
case "$args" in
  *"api graphql"*)              [ "${GQL:-ok}" = ok ] && { echo '{}'; exit 0; }; echo 'GraphQL refused' >&2; exit 1 ;;
  *"/ccr/auto_merge"*)          [ "${CCR:-ok}" = ok ] && { echo '{}'; exit 0; }; echo 'refused' >&2; exit 1 ;;
  *"-X PUT"*"/merge"*)          [ "${MERGE:-ok}" = ok ] && { echo "mergedsha"; exit 0; }; echo '{"message":"Required status check is expected"}'; exit 1 ;;
  *"/pulls/"*)                  printf '%s\t%s\thakanappelgren/app\tmain\tmain\t%s\t%s\tNODE\t%s\tA title\n' \
                                  "${STATE:-open}" "${DRAFT:-false}" "${HEADREPO:-hakanappelgren/app}" "$HEAD_SHA" "${MSTATE:-clean}"; exit 0 ;;
  *"/enforce_admins"*)          [ "${EA:-true}" = fail ] && { echo '{"message":"Forbidden"}'; exit 1; }; echo "${EA:-true}"; exit 0 ;;
  *"/rulesets/"*)               [ "${CB:-never}" = fail ] && { echo '{"message":"Forbidden"}'; exit 1; }; echo "${CB:-never}"; exit 0 ;;
  *"/rules/branches/"*"ruleset_id"*) printf '%b' "${RULESET_IDS:-}"; exit 0 ;;
  *"/rules/branches/"*)         [ "${RULES_FAIL:-no}" = yes ] && { echo '{"message":"Forbidden"}'; exit 1; }
                                printf '%b' "${RULES:-}"; exit 0 ;;
  *"/branches/"*)               [ "${PROT_FAIL:-no}" = yes ] && { echo '{"message":"Forbidden"}'; exit 1; }
                                printf '%b' "${PROT:-}"; exit 0 ;;
  *"repos/hakanappelgren/app"*) echo "${ALLOW:-true}"; exit 0 ;;
esac
echo "stub: unexpected call: $args" >&2; exit 1
STUB
chmod +x "$stubdir/gh"
export PATH="$stubdir:$PATH" HEAD_SHA="$HEAD"

# expect <name> <exit-code> [VAR=value ...] — runs `auto-merge app 7` with those variables.
expect() {
  local name=$1 want=$2; shift 2
  : >"$LOG"
  out=$(env PROT='build\n' "$@" bash "$SCRIPT" app 7 2>&1); code=$?
  if [ "$code" = "$want" ]; then echo "PASS  $name"; else echo "FAIL  $name (exit $code, want $want): $out"; fails=$((fails+1)); fi
}
called()     { if grep -q -- "$2" "$LOG"; then echo "PASS  $1"; else echo "FAIL  $1: no call matching '$2'"; fails=$((fails+1)); fi; }
not_called() { if grep -q -- "$2" "$LOG"; then echo "FAIL  $1: unexpected call matching '$2'"; fails=$((fails+1)); else echo "PASS  $1"; fi; }

expect "protection lookup fails: refused" 2 PROT_FAIL=yes
not_called "  ...and nothing was merged or enabled" "pulls/7/merge\|graphql\|ccr"
expect "ruleset lookup fails: refused" 2 RULES_FAIL=yes
not_called "  ...and nothing was merged or enabled" "pulls/7/merge\|graphql\|ccr"
expect "no required checks: refused" 2 PROT=''
not_called "  ...and nothing was merged or enabled" "pulls/7/merge\|graphql\|ccr"

expect "clean, checks required: merged by GitHub" 0
called "  ...squash, pinned to the head SHA" "pulls/7/merge -f merge_method=squash -f sha=$HEAD"
expect "check required via a ruleset only: merged" 0 PROT='' RULES='ci / verify\n'
expect "GitHub refuses the merge: reported, exit 2" 2 MERGE=no
expect "check name with commas is kept whole" 0 PROT='' RULES='Lint, typecheck, test (hard fail)\nBuild\n'
if printf '%s' "$out" | grep -q 'required checks on main: Build; Lint, typecheck, test (hard fail) '; then echo "PASS  ...and printed in full"; else echo "FAIL  ...and printed in full: $out"; fails=$((fails+1)); fi
expect "check name with & is kept whole" 0 PROT='' RULES='Lint & format\nUnit & integration tests\n'
if printf '%s' "$out" | grep -q 'required checks on main: Lint & format; Unit & integration tests '; then echo "PASS  ...and printed in full"; else echo "FAIL  ...and printed in full: $out"; fails=$((fails+1)); fi

expect "checks pending: auto-merge on, pinned via GraphQL" 0 MSTATE=blocked
called "  ...GraphQL with the head pinned" "oid=$HEAD"
not_called "  ...and no direct merge" "pulls/7/merge"
expect "GraphQL refused: session endpoint, not pinned" 0 MSTATE=blocked GQL=no
called "  ...used the ccr endpoint" "ccr/auto_merge"
expect "both refused: exit 2" 2 MSTATE=blocked GQL=no CCR=no
expect "checks pending, auto-merge off in repo: refused" 2 MSTATE=blocked ALLOW=false

expect "admins can bypass classic protection: refused" 2 EA=false
not_called "  ...and nothing was merged or enabled" "pulls/7/merge\|graphql\|ccr"
expect "enforce_admins unreadable: refused" 2 EA=fail
expect "caller can bypass a ruleset: refused" 2 PROT='' RULES='ci\n' RULESET_IDS='42\n' CB=always
not_called "  ...and nothing was merged or enabled" "pulls/7/merge\|graphql\|ccr"
expect "ruleset bypass unreadable: refused" 2 PROT='' RULES='ci\n' RULESET_IDS='42\n' CB=fail
expect "ruleset binds the caller: merged" 0 PROT='' RULES='ci\n' RULESET_IDS='42\n' CB=never
expect "non-required check red (unstable): refused" 2 MSTATE=unstable
expect "draft: refused" 2 DRAFT=true
expect "closed: refused" 2 STATE=closed
expect "fork head: refused" 2 HEADREPO=someone/app
expect "behind base: refused" 2 MSTATE=behind
expect "merge conflict: refused" 2 MSTATE=dirty
expect "odd check names are not counted as checks" 2 PROT='$(touch /tmp/x)\n' RULES=''

: >"$LOG"
for bad in "../x 7" "app 0" "app 7 --force" "app abc"; do
  # shellcheck disable=SC2086
  if bash "$SCRIPT" $bad >/dev/null 2>&1; then echo "FAIL  bad arguments '$bad' accepted"; fails=$((fails+1)); else echo "PASS  bad arguments '$bad' refused"; fi
done
not_called "  ...without any GitHub call" "api"

: >"$LOG"
if env PROT='build\n' MSTATE=blocked bash "$SCRIPT" app 7 --check >/dev/null 2>&1; then echo "PASS  --check exits 0"; else echo "FAIL  --check exits 0"; fails=$((fails+1)); fi
not_called "  ...no merge or enable call" "pulls/7/merge\|graphql\|ccr"

rm -rf "$stubdir"
echo
[ "$fails" -eq 0 ] && echo "All tests passed." || { echo "$fails test(s) failed."; exit 1; }
