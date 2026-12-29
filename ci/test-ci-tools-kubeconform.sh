#!/usr/bin/env bash
# Tests ci-tools.sh's kubeconform: it fetches the Kubernetes schemas once, and the `kubeconform` on PATH validates
# the kinds the manifests use with the network blocked (no download per check: raw.githubusercontent.com refuses CI
# runners often enough to fail builds). A kind it didn't fetch still falls back to a download.
#   ci/test-ci-tools-kubeconform.sh [<ci-tools.sh>]    (default: the Java skeleton's; needs the network to install)
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
tools="${1:-$root/plugins/java-pipeline/templates/skeleton/.github/scripts/ci-tools.sh}"
work="$(mktemp -d "${TMPDIR:-/tmp}/ci-tools-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT
fails=0
ok() { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; fails=1; }

RUNNER_TEMP="$work" GITHUB_PATH="" "$tools" kubeconform > "$work/install.log" 2>&1 || { cat "$work/install.log"; exit 1; }
kc="$work/ci-bin/kubeconform"
[[ -x "$kc" && -x "$work/ci-bin/kubeconform-bin" ]] && ok "installs kubeconform and its wrapper" || bad "install: $(cat "$work/install.log")"
n="$(find "$work/ci-bin/k8s-schemas" -name '*.json' | wc -l)"
(( n >= 12 )) && ok "fetches the schemas of the kinds the manifests use ($n)" || bad "schemas fetched: $n"
! grep -q 'warning: no local schema' "$work/install.log" && ok "every schema was fetched" || bad "missing: $(grep warning "$work/install.log")"

cat > "$work/manifests.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: app}
spec:
  selector: {matchLabels: {app: app}}
  template:
    metadata: {labels: {app: app}}
    spec: {containers: [{name: app, image: "ghcr.io/o/app:0123456789abcdef0123456789abcdef01234567"}]}
---
apiVersion: v1
kind: Service
metadata: {name: app}
spec: {selector: {app: app}, ports: [{port: 80, targetPort: 8080}]}
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: app}
spec: {podSelector: {}, policyTypes: [Ingress]}
---
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata: {name: app}
spec: {minAvailable: 1, selector: {matchLabels: {app: app}}}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata: {name: app}
roleRef: {apiGroup: rbac.authorization.k8s.io, kind: Role, name: app}
subjects: [{kind: ServiceAccount, name: app}]
EOF
# A proxy that refuses everything: any download fails, so success can only come from the local schemas.
offline() { HTTPS_PROXY=http://127.0.0.1:9 HTTP_PROXY=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9 http_proxy=http://127.0.0.1:9 "$@"; }
if offline "$kc" -strict -summary -kubernetes-version 1.31.0 "$work/manifests.yaml" > "$work/out" 2>&1 \
  && grep -q 'Valid: 5, Invalid: 0, Errors: 0' "$work/out"; then
  ok "validates Deployment, Service, NetworkPolicy, PodDisruptionBudget, RoleBinding offline"
else
  bad "offline validation: $(cat "$work/out")"
fi
sed 's/minAvailable: 1/minAvailable: 1, notAField: true/' "$work/manifests.yaml" > "$work/bad.yaml"
if offline "$kc" -strict -summary -kubernetes-version 1.31.0 "$work/bad.yaml" > "$work/out" 2>&1; then
  bad "an unknown field passed -strict offline"
else
  grep -q 'Invalid: 1' "$work/out" && ok "the local schemas are strict: an unknown field fails" || bad "strict: $(cat "$work/out")"
fi
printf 'apiVersion: batch/v1\nkind: CronJob\nmetadata: {name: c}\nspec: {schedule: "* * * * *", jobTemplate: {spec: {template: {spec: {containers: [{name: c, image: x}], restartPolicy: Never}}}}}\n' > "$work/cron.yaml"
if offline "$kc" -strict -summary -kubernetes-version 1.31.0 "$work/cron.yaml" > "$work/out" 2>&1; then
  bad "a kind with no local schema validated offline"
else
  grep -q 'raw.githubusercontent.com' "$work/out" && ok "a kind with no local schema falls back to the download" || bad "fallback: $(cat "$work/out")"
fi
# Callers that pass their own -schema-location (check-cluster.sh: Flux's schemas) still work.
if offline "$kc" -strict -summary -kubernetes-version 1.31.0 -schema-location default "$work/manifests.yaml" > "$work/out" 2>&1 \
  && grep -q 'Valid: 5' "$work/out"; then
  ok "an extra -schema-location from the caller still finds the local schemas first"
else
  bad "extra location: $(cat "$work/out")"
fi

[[ $fails -eq 0 ]] && echo "ci-tools kubeconform: OK" || { echo "ci-tools kubeconform: failures"; exit 1; }
