#!/usr/bin/env bash
# Stop hook: Claude may not finish while the build is red.
# Runs `npm run verify` (typecheck, lint, architecture rules, tests with coverage, build, bundle budget) when
# files changed. Exit 2 = block stopping; stderr is fed back to Claude so it fixes the failure.
# Gives up after MAX_ATTEMPTS consecutive failures so a stuck agent can't loop forever.
set -uo pipefail

MAX_ATTEMPTS=3
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
# Plugin hooks fire in every project; only act on a web-pipeline project (a package.json with a verify script).
[[ -f package.json ]] && jq -e '.scripts.verify' package.json >/dev/null 2>&1 || exit 0
state_file=".claude/.verify-gate-attempts"

input="$(cat)"
active="$(printf '%s' "$input" | jq -r '.stop_hook_active // false')"

# Only gate when something changed (tracked or untracked) outside .claude/; chat-only turns stop freely.
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  changed="$(git status --porcelain -- . ':(exclude).claude' 2>/dev/null)"
  [[ -n "$changed" ]] || { rm -f "$state_file"; exit 0; }
fi

attempts=0
[[ "$active" == "true" && -f "$state_file" ]] && attempts="$(cat "$state_file")"

fail() { # fail <message> <output>
  attempts=$((attempts + 1))
  mkdir -p .claude && echo "$attempts" > "$state_file"
  if (( attempts >= MAX_ATTEMPTS )); then
    rm -f "$state_file"
    {
      echo "verify-gate: build still failing after $MAX_ATTEMPTS attempts. Stopping."
      echo "Tell the user clearly that the work is NOT done and summarise the failure."
    } >&2
    exit 0
  fi
  {
    echo "verify-gate: $1 (attempt $attempts/$MAX_ATTEMPTS). The task is not done."
    echo "Fix the cause — do not weaken tests, lint or architecture rules, the coverage floor or the bundle budget."
    if [[ -n "$2" ]]; then
      echo "Last output:"
      printf '%s\n' "$2" | grep -E 'error|Error|FAIL|✗|×|violation|Expected|Received|threshold|budget' | head -n 40
      echo "--- tail ---"
      printf '%s\n' "$2" | tail -n 25
    fi
  } >&2
  exit 2
}

command -v npm >/dev/null 2>&1 || fail "npm is not on the PATH, so 'npm run verify' can't run" ""
[[ -d node_modules ]] || fail "node_modules is missing: run 'npm ci' (never 'npm install'), then verify" ""

if out="$(npm run --silent verify 2>&1)"; then
  rm -f "$state_file"
  exit 0
fi
fail "'npm run verify' failed" "$out"
