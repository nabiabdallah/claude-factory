#!/usr/bin/env bash
# Scaffold a new single-page web app from a web-pipeline template (factory ADR 0035).
# Usage: new-project.sh [--template <name>] <project-name> [projects-dir]
#   --template   : a directory under templates/ (default: skeleton). See --list.
#   project-name : kebab-case, e.g. customer-portal
#   projects-dir : defaults to ~/dev/projects
# Each template declares the name it uses for itself (artifact.id) in template.properties.
set -euo pipefail

die() { echo "new-project: $*" >&2; exit 1; }

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
plugin_dir="$(cd "$script_dir/../../.." && pwd)"
templates_dir="$plugin_dir/templates"
[[ -d "$templates_dir" ]] || die "templates directory not found"

prop() { sed -n "s/^$1=//p" "$2" | head -n 1; }

template_name="skeleton"
case "${1:-}" in
  --list)
    for t in "$templates_dir"/*/template.properties; do
      printf '%-18s %s\n' "$(basename "$(dirname "$t")")" "$(prop description "$t")"
    done
    exit 0 ;;
  --template)
    [[ $# -ge 2 ]] || die "--template needs a name (see --list)"
    template_name="$2"; shift 2 ;;
  --template=*)
    template_name="${1#--template=}"; shift ;;
esac

[[ $# -ge 1 ]] || die "usage: new-project.sh [--template <name>] <project-name> [projects-dir]"
name="$1"; dest_root="${2:-$HOME/dev/projects}"

[[ "$name" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ ]] || die "project name must be kebab-case: '$name'"
(( ${#name} <= 64 )) || die "project name is longer than 64 characters"
[[ "$template_name" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "invalid template name: '$template_name'"

template="$templates_dir/$template_name"
props="$template/template.properties"
[[ -f "$props" ]] || die "unknown template '$template_name' (see --list)"
old_name="$(prop artifact.id "$props")"
[[ -n "$old_name" ]] || die "$props must set artifact.id"

command -v npm >/dev/null 2>&1 || die "npm is not on the PATH (install Node $(cat "$template/.nvmrc" 2>/dev/null || echo LTS))"

dest="$dest_root/$name"
[[ ! -e "$dest" ]] || die "$dest already exists; refusing to overwrite"

mkdir -p "$dest_root"
# Until the build runs, any failure removes the partial copy so a rerun isn't blocked.
cleanup_partial=1
trap '[[ $? -ne 0 && ${cleanup_partial:-0} -eq 1 ]] && rm -rf "$dest" && echo "new-project: removed partial copy $dest" >&2' EXIT
# The template as committed, without what a local build of it leaves behind.
mkdir "$dest"
tar -C "$template" --exclude=./node_modules --exclude=./dist --exclude=./coverage \
  --exclude=./.claude/.cc-writes --exclude=./.claude/settings.local.json --exclude=./.claude/.verify-gate-attempts \
  -cf - . | tar -C "$dest" -xf -
cd "$dest"
rm -f template.properties

# The template's name names the project everywhere (package.json and the lockfile, page title, CLAUDE.md, shell).
grep -rIl --exclude-dir=.git -F "$old_name" . | while IFS= read -r f; do
  sed -i "s/${old_name}/${name}/g" "$f"
done
if [[ "$name" != *"$old_name"* ]] && grep -rIq --exclude-dir=.git -F "$old_name" .; then
  die "leftover references to $old_name after rename"
fi
[[ "$(jq -r .name package.json)" == "$name" ]] || die "package.json is not named $name"

# Pin the plugin marketplace to the release that created this project (factory ADR 0015): the project keeps the
# agents, skills and hooks its tests were written for until someone bumps the ref.
plugin_version="$(jq -r .version "$plugin_dir/.claude-plugin/plugin.json")"
[[ "$plugin_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+ ]] || die "could not read the plugin version"
tmp="$(mktemp)"
jq --arg ref "web-pipeline-v${plugin_version}" '
  .extraKnownMarketplaces["claude-factory"].source.ref = $ref
  | .extraKnownMarketplaces["claude-factory"].source.sparsePaths = [".claude-plugin", "plugins"]' \
  .claude/settings.json > "$tmp" || die "could not pin the plugin in .claude/settings.json"
mv "$tmp" .claude/settings.json

cleanup_partial=0   # from here on, keep the directory so a failed build can be inspected
git init -q
npm ci --no-fund --no-audit || die "npm ci failed in $dest — project left in place, not committed"
# A longer or shorter name changes line lengths; re-format once so the lint stage of verify passes.
npm run --silent format >/dev/null || die "npm run format failed in $dest"
npm run --silent verify || die "npm run verify failed in $dest — project left in place, not committed"
git add -A
git commit -q -m "chore: create ${name} from web-pipeline ${template_name} template"

echo "new-project: created $dest from template '$template_name', npm run verify green, initial commit $(git rev-parse --short HEAD)"
