#!/usr/bin/env bash
# Tests the web-pipeline plugin (factory ADR 0035, step F2) on real projects: new-project creates and builds one per
# case, pins the plugin release, and refuses bad input; the Stop gate passes a clean tree, blocks a red build and
# gives up after three tries; the format hook formats an edited file and leaves other projects alone.
# Needs node and npm (the template's .nvmrc), jq and git.
#   ci/test-web-pipeline.sh [projects-dir]        (from the repo root; default: a throwaway directory)
set -euo pipefail

[[ -x plugins/web-pipeline/skills/new-project/scripts/new-project.sh ]] || { echo "run from the repo root" >&2; exit 2; }
root="$(pwd)"
plugin="$root/plugins/web-pipeline"
script="$plugin/skills/new-project/scripts/new-project.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/web-pipeline-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT
out="${1:-$work/projects}"
fails=0
ok() { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; fails=1; }

git config --global user.name >/dev/null 2>&1 || git config --global user.name "CI"
git config --global user.email >/dev/null 2>&1 || git config --global user.email "ci@users.noreply.github.com"

# --- new-project
"$script" --list | grep -q '^skeleton ' && ok "--list shows the skeleton" || bad "--list: $("$script" --list 2>&1)"

for args in "Bad_Name" "-x" "a--b"; do
  if "$script" "$args" "$out" >/dev/null 2>&1; then bad "accepted the project name '$args'"; else ok "refuses the project name '$args'"; fi
done
if "$script" --template nope ci-web "$out" >/dev/null 2>&1; then bad "accepted an unknown template"; else ok "refuses an unknown template"; fi
[[ ! -e "$out/ci-web" ]] && ok "a refused run leaves nothing behind" || bad "a refused run left $out/ci-web"

"$script" ci-web "$out"
p="$out/ci-web"
version="$(jq -r .version "$plugin/.claude-plugin/plugin.json")"
jq -e --arg ref "web-pipeline-v$version" '.extraKnownMarketplaces["claude-factory"].source
  | .ref == $ref and .repo == "nabiabdallah/claude-factory" and .sparsePaths == [".claude-plugin", "plugins"]' \
  "$p/.claude/settings.json" >/dev/null && ok "pins the plugin to web-pipeline-v$version" || bad "plugin pin: $(cat "$p/.claude/settings.json")"
jq -e '.enabledPlugins["web-pipeline@claude-factory"] == true' "$p/.claude/settings.json" >/dev/null \
  && ok "enables web-pipeline" || bad "web-pipeline is not enabled"
[[ "$(jq -r .name "$p/package.json")" == ci-web && "$(jq -r '.packages[""].name' "$p/package-lock.json")" == ci-web ]] \
  && ok "names package.json and the lockfile after the project" || bad "package names: $(jq -r .name "$p/package.json")"
grep -q '<title>ci-web</title>' "$p/index.html" && head -n 1 "$p/CLAUDE.md" | grep -qx '# ci-web' \
  && ok "names the page title and CLAUDE.md" || bad "title or CLAUDE.md not renamed"
! grep -rIq --exclude-dir=node_modules --exclude-dir=dist --exclude-dir=coverage --exclude-dir=.git -F app-skeleton "$p" \
  && ok "no reference to app-skeleton is left" || bad "app-skeleton left in: $(grep -rIl --exclude-dir=node_modules --exclude-dir=.git -F app-skeleton "$p")"
[[ ! -e "$p/template.properties" ]] && ok "template.properties is not copied" || bad "template.properties copied"
[[ "$(git -C "$p" rev-list --count HEAD)" == 1 && -z "$(git -C "$p" status --porcelain)" ]] \
  && ok "one commit, clean tree (node_modules, dist and coverage ignored)" || bad "git state: $(git -C "$p" status --porcelain | head -n 5)"
git -C "$p" ls-files | grep -qE '^(node_modules|dist|coverage)/' && bad "build output committed" || ok "no build output committed"
if "$script" ci-web "$out" >/dev/null 2>&1; then bad "overwrote an existing project"; else ok "refuses to overwrite an existing project"; fi

# --- Stop gate (verify-gate.sh)
gate() { # gate <project> <stop_hook_active>: prints the exit code
  local code=0
  printf '{"stop_hook_active": %s}' "$2" | CLAUDE_PROJECT_DIR="$1" "$plugin/hooks/verify-gate.sh" >"$work/gate.out" 2>&1 || code=$?
  echo "$code"
}
[[ "$(gate "$p" false)" == 0 ]] && ok "gate: a clean tree stops freely" || bad "gate, clean: $(cat "$work/gate.out")"
mkdir -p "$p/src/features/broken"
cat > "$p/src/features/broken/Broken.test.tsx" <<'TS'
describe('broken', () => {
  it('fails', () => {
    expect(1).toBe(2);
  });
});
TS
code="$(gate "$p" false)"
[[ "$code" == 2 ]] && grep -q "npm run verify' failed (attempt 1/3)" "$work/gate.out" \
  && ok "gate: a red build blocks stopping" || bad "gate, red ($code): $(tail -n 5 "$work/gate.out")"
gate "$p" true >/dev/null
code="$(gate "$p" true)"
[[ "$code" == 0 ]] && grep -q 'still failing after 3 attempts' "$work/gate.out" && [[ ! -e "$p/.claude/.verify-gate-attempts" ]] \
  && ok "gate: gives up after three attempts and says the work is not done" || bad "gate, give up ($code): $(tail -n 3 "$work/gate.out")"
rm -r "$p/src/features/broken"
mv "$p/node_modules" "$work/node_modules"
echo "// changed" >> "$p/src/main.tsx"
code="$(gate "$p" false)"
[[ "$code" == 2 ]] && grep -q "run 'npm ci'" "$work/gate.out" && ok "gate: missing node_modules asks for npm ci" || bad "gate, no install ($code)"
mv "$work/node_modules" "$p/node_modules"; git -C "$p" checkout -q -- src/main.tsx; rm -f "$p/.claude/.verify-gate-attempts"
mkdir -p "$work/java"; echo '<project/>' > "$work/java/pom.xml"; git -C "$work/java" init -q; touch "$work/java/x.java"
[[ "$(gate "$work/java" false)" == 0 ]] && ok "gate: does nothing outside a web project" || bad "gate acted on a Java project"

# --- format hook (format-web.sh)
fmt() { jq -n --arg f "$2" '{tool_input: {file_path: $f}}' | CLAUDE_PROJECT_DIR="$1" "$plugin/hooks/format-web.sh"; }
f="$p/src/components/Ugly.tsx"
printf 'export const Ugly = ( ) => { return <p   >x</p> }\n' > "$f"
fmt "$p" "$f" && (cd "$p" && ./node_modules/.bin/prettier --check src/components/Ugly.tsx >/dev/null) \
  && ok "format: an edited file is formatted with the project's Prettier" || bad "format: $(cat "$f")"
rm "$f"
printf 'x  =  1\n' > "$work/java/x.js"; cp "$work/java/x.js" "$work/x.js.orig"
fmt "$work/java" "$work/java/x.js" && cmp -s "$work/java/x.js" "$work/x.js.orig" \
  && ok "format: leaves other projects' files alone" || bad "format touched a non-web project"
printf 'x  =  1\n' > "$work/outside.js"
fmt "$p" "$work/outside.js" && [[ "$(cat "$work/outside.js")" == 'x  =  1' ]] \
  && ok "format: leaves files outside the project alone" || bad "format touched a file outside the project"
[[ -z "$(git -C "$p" status --porcelain)" ]] && ok "the hooks leave the project clean" || bad "left: $(git -C "$p" status --porcelain)"

[[ $fails -eq 0 ]] && echo "web-pipeline tests: OK" || echo "web-pipeline tests: FAILED"
exit $fails
