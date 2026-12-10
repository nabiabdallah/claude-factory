#!/usr/bin/env bash
# PostToolUse: format a file with the project's own Prettier right after Claude edits it.
# Never blocks: a formatting problem is reported, not fatal.
set -uo pipefail

input="$(cat)"
file="$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty')"

case "$file" in
  *.ts|*.tsx|*.js|*.jsx|*.mjs|*.cjs|*.json|*.css|*.html|*.md|*.yml|*.yaml) ;;
  *) exit 0 ;;
esac
[[ -f "$file" ]] || exit 0

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
# Plugin hooks fire in every project; only act on a web-pipeline project (a package.json with a verify script).
[[ -f package.json ]] && jq -e '.scripts.verify' package.json >/dev/null 2>&1 || exit 0
prettier=./node_modules/.bin/prettier
[[ -x "$prettier" ]] || exit 0   # not installed yet (npm ci): the verify gate reports it

# Only files inside the project; Prettier honours .prettierignore and skips what it can't parse.
abs="$(realpath -m -- "$file")"
[[ "$abs" == "$(pwd -P)/"* ]] || exit 0
if ! out="$("$prettier" --write --ignore-unknown --log-level warn -- "$abs" 2>&1)"; then
  echo "format-web: prettier failed on $file (non-blocking)" >&2
  printf '%s\n' "$out" | tail -n 15 >&2
fi
exit 0
