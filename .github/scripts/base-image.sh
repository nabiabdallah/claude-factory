#!/usr/bin/env bash
# Pins a new base image digest in factory-parent and makes the change a release (factory ADR 0009, amendment of
# 2026-12-11). Run from the repo root by base-image.yml.
#   base-image.sh <sha256:digest> <released: yes|no> [date YYYY-MM-DD]
# released=yes (the current version is tagged): bump the patch version, open its changelog section and move the
# Java templates to it, so merging the PR tags and publishes the release (release-tag.yml). released=no (the
# current version is not tagged yet): add the digest to that version's section and leave the versions alone.
# Prints version=<the version that will carry the digest>.
set -euo pipefail

digest="${1:-}" released="${2:-}" date="${3:-$(date -u +%F)}"
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || { echo "usage: $0 <sha256:digest> <yes|no> [date]" >&2; exit 2; }
[[ "$released" == yes || "$released" == no ]] || { echo "usage: $0 <sha256:digest> <yes|no> [date]" >&2; exit 2; }
[[ "$date" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || { echo "bad date '$date'" >&2; exit 2; }

pom=parents/factory-parent/pom.xml
log=parents/factory-parent/CHANGELOG.md
version_of() { sed -n '/<artifactId>factory-parent<\/artifactId>/{n;s|.*<version>\(.*\)</version>.*|\1|p}' "$1" | sed -n 1p; }
set_version() { # set_version <pom> <version>: the <version> right after <artifactId>factory-parent</artifactId>
  sed -i "/<artifactId>factory-parent<\/artifactId>/{n;s|<version>[^<]*</version>|<version>$2</version>|}" "$1"
}

base="$(sed -n 's|.*<factory.image.base>\(.*\)</factory.image.base>.*|\1|p' "$pom")"
name="${base%@*}"
[[ -n "$name" && "$base" == *@sha256:* ]] || { echo "no pinned <factory.image.base> in $pom" >&2; exit 1; }
current="$(version_of "$pom")"
[[ "$current" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]] || { echo "unexpected factory-parent version '$current'" >&2; exit 1; }
grep -q "^## \[$current\]" "$log" || { echo "$log has no section for $current" >&2; exit 1; }

sed -i "s|<factory.image.base>$name@sha256:[0-9a-f]*</factory.image.base>|<factory.image.base>$name@$digest</factory.image.base>|" "$pom"
entry="- Base image digest updated to the current \`${name##*/}\` build, \`${digest:0:19}…\`
  (the weekly base image PR; distroless republishes the tag for security fixes)."

if [[ "$released" == yes ]]; then
  version="${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.$((BASH_REMATCH[3] + 1))"
  set_version "$pom" "$version"
  for t in plugins/java-pipeline/templates/*/pom.xml; do set_version "$t" "$version"; done
  section="## [$version] - $date

$entry

**Upgrading:** merge the Dependabot PR. Nothing else changes.
"
  # The new section goes before the newest one.
  awk -v s="$section" '!done && /^## \[/ { print s; done = 1 } { print }' "$log" > "$log.new" && mv "$log.new" "$log"
else
  version="$current"
  # Appended to the bullets of the current version's section.
  # Blank lines inside the section are held, so the entry lands right under the last bullet.
  awk -v v="$current" -v e="$entry" '
    $0 ~ "^## \\[" v "\\]" { in_s = 1; print; next }
    in_s && (/^\*\*/ || /^## \[/) { print e; for (; held > 0; held--) print ""; in_s = 0 }
    in_s && /^$/ { held++; next }
    in_s { for (; held > 0; held--) print "" }
    { print }
    END { if (in_s) print e }' "$log" > "$log.new" && mv "$log.new" "$log"
fi
echo "version=$version"
