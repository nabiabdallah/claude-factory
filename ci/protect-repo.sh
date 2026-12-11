#!/usr/bin/env bash
# Repo guardrails (factory ADR 0016): applies the owner-approved rulesets and security settings to a public repo,
# idempotently. Run once per repo with an admin `gh` login; re-run any time to restore the settings.
#   ci/protect-repo.sh [--dry-run] <owner/repo> <factory|service>
# --dry-run prints the requests as JSON lines and calls nothing. Rulesets are matched by name ("main",
# "release tags", "release tag creation"): created if missing, replaced if present; other rulesets are left alone.
# The Actions policy "risk-tier: allow pull_request_target" is matched by name the same way.
set -euo pipefail

usage() { echo "usage: $0 [--dry-run] <owner/repo> <factory|service>" >&2; exit 2; }
dry=0
[[ "${1:-}" == "--dry-run" ]] && { dry=1; shift; }
[[ $# -eq 2 ]] || usage
repo="$1" kind="$2"
[[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || usage
case "$kind" in
  # Required checks are the status contexts the repo's CI reports: a job's `name:`, or its id if it has none.
  factory) checks='["Template builds and new-project works", "Kubernetes manifests render and match the schemas"]' ;;
  service) checks='["verify", "manifests"]' ;;
  *) usage ;;
esac
command -v jq >/dev/null || { echo "needs jq" >&2; exit 2; }

github_actions=15368 # the GitHub Actions app: only its runs may satisfy a required check
admin_role=5         # the built-in "Repository admin" role

main_ruleset="$(jq -n --argjson checks "$checks" --argjson app "$github_actions" --argjson admin "$admin_role" '{
  name: "main", target: "branch", enforcement: "active",
  conditions: {ref_name: {include: ["~DEFAULT_BRANCH"], exclude: []}},
  # Admins may merge a PR whose check is broken (to fix the check); nobody pushes to main directly.
  bypass_actors: [{actor_id: $admin, actor_type: "RepositoryRole", bypass_mode: "pull_request"}],
  rules: [
    {type: "deletion"},
    {type: "non_fast_forward"},
    # 0 approvals: the owner authors every PR and GitHub never lets an author approve their own (ADR 0016).
    {type: "pull_request", parameters: {required_approving_review_count: 0, dismiss_stale_reviews_on_push: false,
      require_code_owner_review: false, require_last_push_approval: false, required_review_thread_resolution: false}},
    {type: "required_status_checks", parameters: {strict_required_status_checks_policy: true,
      required_status_checks: [$checks[] | {context: ., integration_id: $app}]}}
  ]}')"

release_tags='["refs/tags/java-pipeline-v*", "refs/tags/factory-parent-v*", "refs/tags/web-pipeline-v*"]'

# Projects pin these tags (ADR 0015): they may be created, never moved or deleted, and nobody bypasses that.
tag_ruleset="$(jq -n --argjson tags "$release_tags" '{
  name: "release tags", target: "tag", enforcement: "active",
  conditions: {ref_name: {include: $tags, exclude: []}},
  bypass_actors: [],
  rules: [{type: "update"}, {type: "deletion"}, {type: "non_fast_forward"}]}')"

# Only the factory App (release-tag.yml, ADR 0026) and repository admins (a tag pushed by hand) create them
# (ADR 0036). A separate ruleset, so the bypass never reaches update or deletion above.
tag_creation_ruleset() { # tag_creation_ruleset <App id>
  jq -n --argjson tags "$release_tags" --argjson app "$1" --argjson admin "$admin_role" '{
    name: "release tag creation", target: "tag", enforcement: "active",
    conditions: {ref_name: {include: $tags, exclude: []}},
    bypass_actors: [{actor_id: $app, actor_type: "Integration", bypass_mode: "always"},
                    {actor_id: $admin, actor_type: "RepositoryRole", bypass_mode: "always"}],
    rules: [{type: "creation"}]}'
}

# Since 2026-12-02 GitHub blocks pull_request_target in public repos unless an Actions policy allows it. risk-tier.yml
# needs it to label PRs from Dependabot and the App (ADR 0027 amendment of 2026-12-11); it checks out the default
# branch and never runs the PR's code. The policy targets that one workflow and allows that one event.
risk_tier_policy='{"name": "risk-tier: allow pull_request_target", "enforcement": "active",
  "conditions": {"workflow_path": {"include": [".github/workflows/risk-tier.yml"], "exclude": []}},
  "rules": [{"type": "restrict_action_events", "parameters": {"allowed_events": ["pull_request_target"]}}]}'

security='{"security_and_analysis": {"secret_scanning": {"status": "enabled"},
  "secret_scanning_push_protection": {"status": "enabled"}}}'
# Workflows open PRs with GITHUB_TOKEN, which needs this switch: base-image.yml in the factory (ADR 0009), the
# unattended runner in services (ADRs 0018, 0023). With 0 required approvals, "approve" grants nothing more.
workflow='{"default_workflow_permissions": "read", "can_approve_pull_request_reviews": true}'
# No language list: GitHub scans every CodeQL language it detects (Java and Actions in a service, TypeScript and
# Actions in a UI). Naming one the repo lacks is refused with HTTP 422, which stopped market-rates-web's provisioning.
codeql='{"state": "configured", "query_suite": "default"}'

# --- requests
existing='[]'
policies='{"policies": []}'
send() { # send <METHOD> <path> [json body]
  local method="$1" path="$2" body="${3:-}"
  if (( dry )); then
    jq -c -n --arg m "$method" --arg p "$path" --argjson b "${body:-null}" '{method: $m, path: $p, body: $b}'
  elif [[ -n "$body" ]]; then
    gh api --method "$method" "$path" --input - <<<"$body" >/dev/null
  else
    gh api --method "$method" "$path" >/dev/null
  fi
}
upsert_ruleset() { # upsert_ruleset <json body>
  local body="$1" name id
  name="$(jq -r .name <<<"$body")"
  if (( dry )); then
    jq -c -n --arg p "repos/$repo/rulesets" --arg n "$name" --argjson b "$body" \
      '{method: "UPSERT-RULESET", path: $p, name: $n, body: $b}'
    return
  fi
  id="$(jq -r --arg n "$name" 'first(.[] | select(.name == $n) | .id) // empty' <<<"$existing")"
  if [[ -n "$id" ]]; then
    send PUT "repos/$repo/rulesets/$id" "$body"; echo "updated ruleset '$name' ($id)"
  else
    send POST "repos/$repo/rulesets" "$body"; echo "created ruleset '$name'"
  fi
}

upsert_policy() { # upsert_policy <json body>
  local body="$1" name id
  name="$(jq -r .name <<<"$body")"
  if (( dry )); then
    jq -c -n --arg p "repos/$repo/actions/policies" --arg n "$name" --argjson b "$body" \
      '{method: "UPSERT-POLICY", path: $p, name: $n, body: $b}'
    return
  fi
  id="$(jq -r --arg n "$name" 'first(.policies[]? | select(.name == $n) | .id) // empty' <<<"$policies")"
  if [[ -n "$id" ]]; then
    send PUT "repos/$repo/actions/policies/$id" "$body"; echo "updated Actions policy '$name' ($id)"
  else
    send POST "repos/$repo/actions/policies" "$body"; echo "created Actions policy '$name'"
  fi
}

if (( ! dry )); then
  command -v gh >/dev/null || { echo "needs gh (logged in as a repo admin)" >&2; exit 2; }
  visibility="$(gh api "repos/$repo" | jq -r .visibility)"
  # On the free plan rulesets and secret scanning exist only for public repos (the API answers 403).
  [[ "$visibility" == public ]] || { echo "$repo is $visibility; make it public first (ADR 0016)" >&2; exit 1; }
  existing="$(gh api "repos/$repo/rulesets?includes_parents=false")"
  policies="$(gh api "repos/$repo/actions/policies")"
fi

# The factory App's numeric id (not its client id), from FACTORY_APP_ID: "App ID" at the top of the App's settings
# page (github.com/settings/apps/<slug>). GitHub doesn't return a private App to a user token, so it can't be
# looked up. A dry run without it prints null; a real run without it stops here, before any write.
app_id="${FACTORY_APP_ID:-}"
if [[ "$kind" == factory && -z "$app_id" ]] && (( dry )); then app_id=null; fi
[[ "$kind" != factory || "$app_id" =~ ^[0-9]+$ || ( $dry -eq 1 && "$app_id" == null ) ]] || {
  echo "set FACTORY_APP_ID to the factory App's numeric id (got '$app_id'): \"App ID\" on github.com/settings/apps/<slug>" >&2
  exit 1
}

upsert_ruleset "$main_ruleset"
if [[ "$kind" == factory ]]; then
  upsert_ruleset "$tag_ruleset"
  upsert_ruleset "$(tag_creation_ruleset "$app_id")"
fi
send PATCH "repos/$repo" "$security"
send PUT "repos/$repo/vulnerability-alerts"
send PUT "repos/$repo/automated-security-fixes"
send PUT "repos/$repo/private-vulnerability-reporting"
send PUT "repos/$repo/actions/permissions/fork-pr-contributor-approval" '{"approval_policy": "all_external_contributors"}'
send PUT "repos/$repo/actions/permissions/workflow" "$workflow"
upsert_policy "$risk_tier_policy"
send PATCH "repos/$repo/code-scanning/default-setup" "$codeql"
(( dry )) || echo "$repo: guardrails applied ($kind)"
