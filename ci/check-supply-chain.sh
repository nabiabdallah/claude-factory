#!/usr/bin/env bash
# Supply-chain checks for the factory and its templates (factory ADR 0009). Run from the repo root.
#   ci/check-supply-chain.sh            static checks (pins, workflow steps)
#   ci/check-supply-chain.sh <project>  also checks a built project: its SBOM (Spring Boot's, in the jar) lists its dependencies
set -euo pipefail

fail=0
problem() { echo "FAIL: $*"; fail=1; }

workflows=$(find .github/workflows plugins/*/templates/*/.github/workflows -name '*.yml')

# 1. Every Action is pinned to a full commit SHA (tags can be moved; a SHA can't).
while IFS= read -r line; do
  problem "Action not pinned to a commit SHA: $line"
done < <(grep -HnE '^\s*-?\s*uses:' $workflows | grep -vE 'uses:\s*[^@[:space:]]+@[0-9a-f]{40}(\s+#\s*v[0-9][^[:space:]]*)?\s*$' || true)

# 2. The base image is pinned to a digest.
base=$(sed -n 's|.*<factory.image.base>\(.*\)</factory.image.base>.*|\1|p' parents/factory-parent/pom.xml)
[[ "$base" =~ @sha256:[0-9a-f]{64}$ ]] || problem "factory.image.base is not pinned to a digest: $base"
# The web templates build their image from a Dockerfile (factory ADR 0035): every FROM is pinned the same way.
while IFS= read -r line; do
  problem "Dockerfile base not pinned to a digest: $line"
done < <(grep -HnE '^FROM ' plugins/web-pipeline/templates/*/Dockerfile | grep -vE '^[^:]+:[0-9]+:FROM [^[:space:]]+@sha256:[0-9a-f]{64}(\s|$)' || true)

# 3. Downloaded tools are pinned by version and sha256.
for t in plugins/*/templates/*; do
  tools="$t/.github/scripts/ci-tools.sh"
  [[ -f "$tools" ]] || { problem "$t: no .github/scripts/ci-tools.sh"; continue; }
  for tool in cosign trivy kubeconform; do
    grep -qE "^${tool}_sha256=[0-9a-f]{64}$" "$tools" || problem "$tools: $tool has no pinned sha256"
  done
done

# 4. Template CI scans the image on every run and signs + attests what it pushes.
for t in plugins/java-pipeline/templates/*; do
  ci="$t/.github/workflows/ci.yml"
  flat=$(tr -s '\n' ' ' < "$ci" | sed 's/\\ / /g') # folded/continued commands on one line
  grep -q 'jib:buildTar' <<<"$flat" || problem "$ci: no image tarball to scan"
  grep -qE 'trivy image .*--input' <<<"$flat" || problem "$ci: no Trivy scan of the image"
  grep -qE 'trivy .*--exit-code 1' <<<"$flat" || problem "$ci: Trivy scan does not fail the build"
  grep -qE 'cosign sign ' <<<"$flat" || problem "$ci: pushed image is not signed"
  grep -qE 'cosign attest .*cyclonedx' <<<"$flat" || problem "$ci: SBOM is not attested to the image"
  grep -qE 'id-token: write' <<<"$flat" || problem "$ci: keyless signing needs id-token: write"
  grep -qE 'retry cosign sign .*retry cosign attest ' <<<"$flat" || problem "$ci: signing is not retried (Rekor fails now and then)"
done

# 4b. The web templates (factory ADR 0035, step F3): the image of each platform is scanned on every run; on main
#     both platforms are pushed, signed and attested; and the deploy files are the Java templates' own, unchanged.
for t in plugins/web-pipeline/templates/*; do
  ci="$t/.github/workflows/ci.yml"
  flat=$(tr -s '\n' ' ' < "$ci" | sed 's/\\ / /g')
  grep -qE 'docker buildx build --platform "linux/\$arch" .*--output "type=oci' <<<"$flat" || problem "$ci: no per-platform image to scan"
  grep -qE 'trivy image --input .*--exit-code 1' <<<"$flat" || problem "$ci: no Trivy scan of the image that fails the build"
  grep -qE 'docker buildx build --platform linux/amd64,linux/arm64 .*--push' <<<"$flat" || problem "$ci: the image job does not push linux/amd64 and linux/arm64"
  grep -qE 'cosign sign --yes --recursive ' <<<"$flat" || problem "$ci: pushed image is not signed"
  grep -qE 'cosign attest .*cyclonedx' <<<"$flat" || problem "$ci: SBOM is not attested to the image"
  grep -qE 'id-token: write' <<<"$flat" || problem "$ci: keyless signing needs id-token: write"
  grep -qE 'retry cosign sign .*retry cosign attest ' <<<"$flat" || problem "$ci: signing is not retried (Rekor fails now and then)"
  for f in scripts/deploy.sh scripts/check-deploy.sh scripts/ci-tools.sh workflows/promote.yml workflows/post-deploy.yml; do
    cmp -s "plugins/java-pipeline/templates/skeleton/.github/$f" "$t/.github/$f" \
      || problem "$t/.github/$f differs from the Java skeleton's (they are one file, kept identical)"
  done
  [[ -x "$t/.github/scripts/deploy.sh" && -x "$t/.github/scripts/check-deploy.sh" ]] || problem "$t: deploy scripts are not executable"
done

# 5. The unattended feature run (factory ADR 0018): pinned CLI, no write token within the agent's reach, issue
#    text never on a command line, and every template carries the same runner: the Java ones and, since F6, the
#    web skeleton. Risk tiers, the reviewer and Jib are the Java templates' only.
first=""
for t in plugins/java-pipeline/templates/* plugins/web-pipeline/templates/skeleton; do
  java=0; [[ "$t" == plugins/java-pipeline/* ]] && java=1
  wf="$t/.github/workflows/factory-feature.yml"; runner="$t/.github/scripts/factory-run.sh"
  flat_ci=$(tr -s '\n' ' ' < "$t/.github/workflows/ci.yml")
  [[ -f "$wf" && -x "$runner" ]] || { problem "$t: no factory-feature.yml or executable factory-run.sh"; continue; }
  grep -qE '^claude_code_version=[0-9]+\.[0-9]+\.[0-9]+$' "$runner" || problem "$runner: Claude Code CLI is not pinned to an exact version"
  grep -qE '^\s+persist-credentials: false$' "$wf" || problem "$wf: checkout leaves GitHub credentials for the agent"
  ! grep -qE '^\s+run:.*\$\{\{' "$wf" || problem "$wf: a run command interpolates an expression (pass it through env)"
  agent_step=$(sed -n '/factory-run.sh agent/,/^      - name:/p' "$wf")
  ! grep -qE 'GH_TOKEN|GITHUB_TOKEN|github\.token|FACTORY_PR_TOKEN' <<<"$agent_step" || problem "$wf: the agent step is given a GitHub token"
  # ADR 0023: the agent job can't write, and what runs on the agent's tree is only ever a copy from the base.
  agent_job=$(sed -n '/^  agent:/,/^  gate:/p' "$wf")
  ! grep -qE '^\s+[a-z-]+: write\b' <<<"$agent_job" || problem "$wf: the agent job asks for a write permission"
  ! grep -qE 'factory-run\.sh (unpack|gate|publish)' "$wf" || problem "$wf: unpack, gate and publish must run the copy kept outside the checkout"
  # ADR 0026: the chain runs the default branch's runner.
  grep -q 'factory-run.sh chain' "$t/.github/workflows/factory-chain.yml" 2>/dev/null || problem "$t: no factory-chain.yml that runs the chain phase"
  # ADR 0028: the App's key reaches only the token action of the publish job, which runs nothing the agent wrote.
  [[ "$(grep -c 'FACTORY_APP_KEY' "$wf")" == "$(grep -cE "^      FACTORY_APP: [$][{][{] secrets[.]FACTORY_APP_KEY != '' [}][}]$|^          private-key: [$][{][{] secrets[.]FACTORY_APP_KEY [}][}]$|^# .*FACTORY_APP_KEY" "$wf")" ]] \
    || problem "$wf: FACTORY_APP_KEY is used outside the token action"
  ! sed -n '/^  agent:/,/^  publish:/p' "$wf" | grep -qE 'secrets\.FACTORY_APP|steps\.app\.' || problem "$wf: the agent or gate job can reach the App"
  grep -q "GH_TOKEN: [$][{][{] steps.app.outputs.token || secrets.FACTORY_PR_TOKEN || github.token [}][}]" "$wf" || problem "$wf: the publish job doesn't open the pull request as the App"
  # ADR 0033: the review job holds the Claude credential only; the App's key reaches only the merge job's token action.
  rw="$t/.github/workflows/factory-review.yml"
  if [[ $java -eq 0 ]]; then :
  elif [[ -f "$rw" && -x "$t/.github/scripts/risk-tier.sh" && -f "$t/.github/workflows/risk-tier.yml" ]]; then
    review_job=$(sed -n '/^  review:/,/^  comment:/p' "$rw")
    ! grep -qE 'GH_TOKEN|github\.token|secrets\.FACTORY_APP|: write\b' <<<"$review_job" || problem "$rw: the review job holds a GitHub token, the App or a write permission"
    [[ "$(grep -c 'FACTORY_APP_KEY' "$rw")" == "$(grep -cE "^      FACTORY_APP: [$][{][{] secrets[.]FACTORY_APP_KEY != '' [}][}]$|^          private-key: [$][{][{] secrets[.]FACTORY_APP_KEY [}][}]$|^# .*FACTORY_APP_KEY" "$rw")" ]] \
      || problem "$rw: FACTORY_APP_KEY is used outside the token action"
    ! sed -n '/^  pick:/,/^  merge:/p' "$rw" | grep -qE 'secrets\.FACTORY_APP|steps\.app\.' || problem "$rw: a job before merge can reach the App"
    ! grep -qE '^\s+run:.*\$\{\{' "$rw" "$t/.github/workflows/risk-tier.yml" || problem "$t: a review or label run command interpolates an expression"
  else
    problem "$t: no factory-review.yml, risk-tier.yml and executable risk-tier.sh"
  fi
  # ADR 0034: the promotion opens its pull request as the App, whose key reaches only the token action; the
  # status' text reaches the script through the environment; the pushed image has both platforms.
  pw="$t/.github/workflows/promote.yml"; dw="$t/.github/workflows/post-deploy.yml"
  if [[ -f "$pw" && -f "$dw" && -x "$t/.github/scripts/deploy.sh" ]]; then
    [[ "$(grep -c 'FACTORY_APP_KEY' "$pw")" == "$(grep -cE "^      FACTORY_APP: [$][{][{] secrets[.]FACTORY_APP_KEY != '' [}][}]$|^          private-key: [$][{][{] secrets[.]FACTORY_APP_KEY [}][}]$" "$pw")" ]] \
      || problem "$pw: FACTORY_APP_KEY is used outside the token action"
    ! grep -qE '^\s+run:.*\$\{\{' "$pw" "$dw" || problem "$t: a promote or post-deploy run command interpolates an expression"
    ! grep -qE 'secrets\.|: write' <(grep -v 'issues: write' "$dw") || problem "$dw: it needs no secret and no permission but issues: write"
  else
    problem "$t: no promote.yml, post-deploy.yml and executable deploy.sh"
  fi
  [[ $java -eq 0 ]] || grep -q 'jib:build -Djib.from.platforms=linux/amd64,linux/arm64 -Djib.container.format=Docker ' <<<"$flat_ci" || problem "$t: the image job does not push linux/amd64 and linux/arm64 in Docker's manifest format (Jib builds no OCI index)"
  if [[ -z "$first" ]]; then first="$t"; else
    for f in scripts/risk-tier.sh workflows/risk-tier.yml workflows/factory-review.yml; do
      [[ $java -eq 1 ]] || continue
      cmp -s "$first/.github/$f" "$t/.github/$f" || problem "$t/.github/$f differs from $first's"
    done
    for f in scripts/deploy.sh workflows/promote.yml workflows/post-deploy.yml; do
      cmp -s "$first/.github/$f" "$t/.github/$f" || problem "$t/.github/$f differs from $first's"
    done
    cmp -s "$first/.github/scripts/factory-run.sh" "$runner" || problem "$runner differs from $first's"
    cmp -s "$first/.github/workflows/factory-feature.yml" "$wf" || problem "$wf differs from $first's"
    cmp -s "$first/.github/workflows/factory-chain.yml" "$t/.github/workflows/factory-chain.yml" || problem "$t's factory-chain.yml differs from $first's"
  fi
done

# 6. A built project has an SBOM that lists its real dependencies.
if [[ $# -gt 0 ]]; then
  bom="$1/target/classes/META-INF/sbom/application.cdx.json"
  if [[ ! -f "$bom" ]]; then
    problem "$bom missing"
  elif ! grep -q '"name" *: *"spring-core"' "$bom"; then
    problem "$bom does not list spring-core"
  fi
fi

[[ $fail -eq 0 ]] && echo "supply-chain checks: OK"
exit $fail
