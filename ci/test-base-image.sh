#!/usr/bin/env bash
# Tests .github/scripts/base-image.sh (factory ADR 0009, amendment of 2026-12-11) on copies of the real files: a new
# digest bumps factory-parent's patch version, opens a changelog section and moves the templates to it, so merging
# the PR releases; when the current version isn't released yet, it is added to that version instead.
#   ci/test-base-image.sh        (from the repo root)
set -euo pipefail

[[ -f .github/scripts/base-image.sh ]] || { echo "run from the repo root" >&2; exit 2; }
root="$PWD"
work="$(mktemp -d "${TMPDIR:-/tmp}/base-image-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT
fails=0
ok() { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; fails=1; }
expect() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

pom=parents/factory-parent/pom.xml
log=parents/factory-parent/CHANGELOG.md
templates=(plugins/java-pipeline/templates/*/pom.xml)
digest="sha256:$(printf 'a%.0s' {1..64})"
version_of() { sed -n '/<artifactId>factory-parent<\/artifactId>/{n;s|.*<version>\(.*\)</version>.*|\1|p}' "$1" | sed -n 1p; }

fresh() { # fresh <dir>: copies of the files the script edits
  rm -rf "$1"; mkdir -p "$1"
  (cd "$root" && cp --parents "$pom" "$log" "${templates[@]}" "$1/")
}
current="$(version_of "$pom")"
IFS=. read -r major minor patch <<<"$current"
next="$major.$minor.$((patch + 1))"

# --- released: bump the patch version
d="$work/released"; fresh "$d"
(cd "$d" && "$root/.github/scripts/base-image.sh" "$digest" yes 2026-12-31) > "$work/out" \
  || bad "released: script failed: $(cat "$work/out")"
expect "released: digest pinned" "grep -q '<factory.image.base>[^<]*@$digest</factory.image.base>' '$d/$pom'"
expect "released: version $current -> $next" "[[ \$(version_of '$d/$pom') == '$next' ]]"
expect "released: only the version and the digest change in the pom" \
  "[[ \$(diff '$root/$pom' '$d/$pom' | grep -c '^>') == 2 ]]"
expect "released: newest changelog section is $next, dated" "[[ \$(grep -m1 '^## \[' '$d/$log') == '## [$next] - 2026-12-31' ]]"
expect "released: the section names the digest" \
  "sed -n '/^## \[$next\]/,/^## \[$current\]/p' '$d/$log' | grep -q '${digest:0:19}'"
expect "released: older sections are kept" "grep -q '^## \[$current\]' '$d/$log'"
for t in "${templates[@]}"; do
  expect "released: $(basename "$(dirname "$t")") builds on $next" "[[ \$(version_of '$d/$t') == '$next' ]]"
done
expect "released: prints the new version" "grep -qx 'version=$next' '$work/out'"

# --- not released yet: add to the current version
d="$work/unreleased"; fresh "$d"
(cd "$d" && "$root/.github/scripts/base-image.sh" "$digest" no 2026-12-31) > "$work/out" \
  || bad "unreleased: script failed: $(cat "$work/out")"
expect "unreleased: version stays $current" "[[ \$(version_of '$d/$pom') == '$current' ]]"
expect "unreleased: digest pinned" "grep -q '@$digest</factory.image.base>' '$d/$pom'"
expect "unreleased: no new changelog section" "[[ \"\$(grep -m1 '^## \[' '$d/$log')\" == \"\$(grep -m1 '^## \[' '$root/$log')\" ]]"
expect "unreleased: the digest is added to $current's section" \
  "sed -n '/^## \[$current\]/,/^## \[/p' '$d/$log' | grep -q '${digest:0:19}'"
for t in "${templates[@]}"; do
  expect "unreleased: $(basename "$(dirname "$t")") unchanged" "cmp -s '$root/$t' '$d/$t'"
done

# --- refusals change nothing
d="$work/refuse"; fresh "$d"
for args in "sha256:xyz yes" "$digest maybe" "$digest"; do
  # shellcheck disable=SC2086
  if (cd "$d" && "$root/.github/scripts/base-image.sh" $args >/dev/null 2>&1); then bad "refuses '$args'"; else ok "refuses '$args'"; fi
done
expect "refusals: nothing changed" "cmp -s '$root/$pom' '$d/$pom' && cmp -s '$root/$log' '$d/$log'"

# --- the workflow uses the script and says merging releases
wf=.github/workflows/base-image.yml
expect "workflow: runs the script" "grep -q '.github/scripts/base-image.sh' '$wf'"
expect "workflow: checks whether the current version is tagged" "grep -q 'refs/tags/factory-parent-v' '$wf'"

exit "$fails"
