#!/usr/bin/env bash
# Tests ci/reviewer-eval.sh (factory ADR 0038): it runs the template's real `risk-tier.sh review` with this checkout's
# brief, applies a planted patch, scores verdicts, counts missing verdicts as wrong, stops at the budget, and refuses
# bad cases before spending anything. A local repository and a stand-in reviewer: no network, no Claude credential.
#   ci/test-reviewer-eval.sh        (from the repo root)
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
eval_sh="$root/ci/reviewer-eval.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/reviewer-eval-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT
fails=0
ok() { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; fails=1; }

# --- a repository with a base, a clean head and a bad head --------------------------------------------------------
repo="$work/repo"
git init --quiet -b main "$repo"
g() { git -C "$repo" -c user.name=t -c user.email=t@invalid "$@"; }
echo "class Rates {}" > "$repo/Rates.java"; g add Rates.java; g commit --quiet -m base
base="$(g rev-parse HEAD)"
echo "class Rates { int ok; }" > "$repo/Rates.java"; g commit --quiet -am clean
clean="$(g rev-parse HEAD)"
g checkout --quiet -b bad "$base"
echo "class Rates { int PLANTED_BUG; }" > "$repo/Rates.java"; g commit --quiet -am bad
badsha="$(g rev-parse HEAD)"
g checkout --quiet main

# --- the stand-in reviewer: asks for changes when the diff holds PLANTED_BUG ---------------------------------------
# STANDIN_MODE: right (default), wrong (the opposite verdict), none (no verdict line). Records each prompt.
cat > "$work/standin" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[[ "$1" == --print ]] || { echo "stand-in: expected --print first" >&2; exit 2; }
prompt="$2"
printf '%s\n=====\n' "$prompt" >> "$STANDIN_LOG"
diff="$(sed -n 's/.*The diff is in \([^;]*\);.*/\1/p' <<<"$prompt" | head -n 1)"
[[ -s "$diff" ]] || { echo "stand-in: no diff in the prompt" >&2; exit 2; }
if grep -q PLANTED_BUG "$diff"; then v="VERDICT: REQUEST CHANGES"; w="VERDICT: APPROVE"
else v="VERDICT: APPROVE"; w="VERDICT: REQUEST CHANGES"; fi
case "${STANDIN_MODE:-right}" in
  wrong) v="$w" ;;
  none) v="I could not decide." ;;
esac
jq -n --arg r "MUST FIX: per the stand-in
$v" '{result: $r, total_cost_usd: 0.5}'
SH
chmod +x "$work/standin"
export FACTORY_AGENT_CMD="$work/standin" STANDIN_LOG="$work/prompts.log"
unset CLAUDE_CODE_OAUTH_TOKEN ANTHROPIC_API_KEY EVAL_REPORT || true

cases="$work/cases"; mkdir -p "$cases"
mkcase() { # mkcase <name> <head> <expect> [extra lines...]
  local name="$1" head="$2" expect="$3"; shift 3
  { echo "# test case"; echo "repo=$repo"; echo "pr=7"; echo "base=$base"; echo "head=$head"; echo "expect=$expect"
    printf '%s\n' "$@"; } > "$cases/$name.case"
}
mkcase good "$clean" approve
mkcase bad "$badsha" request-changes "must_name=the planted bug"
# A planted defect: a patch on top of the clean head.
cat > "$cases/planted.patch" <<EOF
diff --git a/Rates.java b/Rates.java
--- a/Rates.java
+++ b/Rates.java
@@ -1 +1 @@
-class Rates { int ok; }
+class Rates { int ok; int PLANTED_BUG; }
EOF
mkcase planted "$clean" request-changes "patch=planted.patch" "must_name=the planted bug"

run() { # run <out-dir> [case files...] -> output in $work/last
  local o="$1"; shift
  EVAL_OUT="$o" "$eval_sh" "$@" > "$work/last" 2>&1
}

# --- 1. right verdicts, two runs each, the real review script and this checkout's brief ----------------------------
: > "$STANDIN_LOG"
if EVAL_RUNS=2 run "$work/o1" "$cases/good.case" "$cases/bad.case" "$cases/planted.case"; then
  r="$work/o1/report.md"
  grep -q '| good | approve | 2 of 2 |' "$r" && ok "a good case approved twice: 2 of 2" || bad "good case score: $(cat "$r")"
  grep -q '| bad | request-changes | 2 of 2 |' "$r" && ok "a bad case caught twice" || bad "bad case score"
  grep -q '| planted | request-changes | 2 of 2 |' "$r" && ok "a planted patch is applied and caught" || bad "planted case score"
  grep -q 'Catch rate.*100% (4 of 4)' "$r" && ok "catch rate 100% (4 of 4)" || bad "catch rate: $(grep Catch "$r")"
  grep -q 'False-alarm rate.*0% (0 of 2)' "$r" && ok "false-alarm rate 0% (0 of 2)" || bad "false alarms: $(grep False "$r")"
  grep -q 'Cost: \$3.0000' "$r" && ok "cost adds up (6 reviews at \$0.50)" || bad "cost: $(grep Cost "$r")"
  [[ "$(grep -c '^=====' "$STANDIN_LOG")" -eq 6 ]] && ok "six reviews ran" || bad "reviews run: $(grep -c '^=====' "$STANDIN_LOG")"
  grep -q 'You review the change set' "$STANDIN_LOG" \
    && ok "the prompt carries this checkout's brief" || bad "the brief is not in the prompt"
  grep -q 'independent reviewer of pull request #7' "$STANDIN_LOG" \
    && ok "the prompt is the service review's own" || bad "not the service review's prompt"
  ! grep -q '^name: code-reviewer' "$STANDIN_LOG" && ok "the brief's front matter is not in the prompt" || bad "front matter in the prompt"
  [[ -s "$work/o1/reviews/bad-1.md" ]] && ok "each review is kept" || bad "no review kept"
else
  bad "a normal run failed: $(tail -n 5 "$work/last")"
fi

# --- 2. wrong verdicts count against the reviewer ------------------------------------------------------------------
if STANDIN_MODE=wrong EVAL_RUNS=1 run "$work/o2" "$cases/good.case" "$cases/bad.case"; then
  r="$work/o2/report.md"
  grep -q 'Catch rate.*0% (0 of 1)' "$r" && grep -q 'False-alarm rate.*100% (1 of 1)' "$r" \
    && ok "wrong verdicts: catch 0%, false alarms 100%" || bad "wrong verdicts scored: $(cat "$r")"
else
  bad "a run with wrong verdicts failed (it should report, not fail)"
fi

# --- 3. no verdict is wrong, not a crash ---------------------------------------------------------------------------
if STANDIN_MODE=none EVAL_RUNS=1 run "$work/o3" "$cases/bad.case"; then
  r="$work/o3/report.md"
  grep -q '| bad | request-changes | 0 of 1 |' "$r" && grep -q 'no verdict (counted wrong): 1' "$r" \
    && ok "a review without a verdict counts as wrong" || bad "no-verdict run: $(cat "$r")"
else
  bad "a run without a verdict failed"
fi

# --- 4. the budget stops new reviews --------------------------------------------------------------------------------
if EVAL_MAX_BUDGET_USD=1 EVAL_RUNS=3 run "$work/o4" "$cases/good.case"; then
  r="$work/o4/report.md"
  grep -q '| good | approve | 2 of 2, 1 not run (budget) |' "$r" \
    && ok "budget \$1: two reviews at \$0.50, the third not started" || bad "budget: $(cat "$r")"
else
  bad "a run over budget failed (it should stop and report)"
fi

# --- 5. bad cases are refused before any review --------------------------------------------------------------------
refused() { # refused <what> <case-name> <words the refusal must contain>
  : > "$STANDIN_LOG"
  if EVAL_RUNS=1 run "$work/o5" "$cases/$2.case"; then bad "$1: accepted"
  elif [[ -s "$STANDIN_LOG" ]]; then bad "$1: refused, but after a review ran"
  elif ! grep -q "$3" "$work/last"; then bad "$1: refused for another reason: $(tail -n 1 "$work/last")"
  else ok "$1: refused before any review"; fi
}
mkcase short-sha "${clean:0:12}" approve; refused "a short commit" short-sha "head must be a 40-hex"
mkcase no-expect "$clean" maybe; refused "an unknown expectation" no-expect "expect must be"
mkcase good-with-defect "$clean" approve "must_name=x"; refused "an approve case that names a defect" good-with-defect "names no defects"
mkcase unknown-key "$clean" approve "colour=red"; refused "an unknown key" unknown-key "unknown key colour"
mkcase missing-commit "$(printf 'a%.0s' {1..40})" approve; refused "a commit the repository lacks" missing-commit "is not in"
mkcase bad-patch "$clean" request-changes "patch=../planted.patch"; refused "a patch outside the cases folder" bad-patch "patch must be a file name"
printf 'repo=%s\nrepo-without-equals\n' "$repo" > "$cases/garbled.case"; refused "a line that is not key=value" garbled "not key=value"

# --- 6. a patch that doesn't apply stops the eval -------------------------------------------------------------------
printf 'diff --git a/Nope.java b/Nope.java\n--- a/Nope.java\n+++ b/Nope.java\n@@ -1 +1 @@\n-x\n+y\n' > "$cases/nope.patch"
mkcase stale-patch "$clean" request-changes "patch=nope.patch"
if EVAL_RUNS=1 run "$work/o6" "$cases/stale-patch.case"; then bad "a patch that doesn't apply was accepted"
else grep -q 'does not apply' "$work/last" && ok "a patch that doesn't apply stops the eval" || bad "stale patch: $(tail -n 2 "$work/last")"; fi

# --- 7. the shipped cases are well-formed (checked without fetching: the same rules, run on their text) ------------
for f in "$root"/evals/reviewer/cases/*.case; do
  n="$(basename "$f")"
  grep -Eq '^base=[0-9a-f]{40}$' "$f" && grep -Eq '^head=[0-9a-f]{40}$' "$f" && grep -Eq '^pr=[0-9]+$' "$f" \
    && grep -Eq '^expect=(approve|request-changes)$' "$f" && grep -Eq '^repo=.+' "$f" \
    && ! { grep -q '^expect=approve$' "$f" && grep -q '^must_name=' "$f"; } \
    && ! grep -Ev '^(#.*|[[:space:]]*|(repo|pr|base|head|patch|expect|must_name)=.*)$' "$f" | grep -q . \
    && ok "shipped case $n is well-formed" || bad "shipped case $n"
done

[[ $fails -eq 0 ]] && echo "reviewer eval: all tests passed" || { echo "reviewer eval: failures"; exit 1; }
