#!/usr/bin/env bash
# Installs pinned CI tools, each verified against a sha256 recorded here (claude-factory ADR 0009).
# Dependabot can't update these: bump version + sha256 together (the sha256 is the "digest" of the
# release asset in the GitHub API, or the tool's published checksums file).
#   .github/scripts/ci-tools.sh cosign trivy kubeconform
set -euo pipefail

cosign_version=v3.1.4
cosign_sha256=424e2c97d0b45fd7a6b608a87f090f35633f4c23ece5f092d48bba11aaf4bbfa
trivy_version=0.76.1
trivy_sha256=c7cbe3137fb8a48a17574bede3dd6beb16742d1e9772929940fc90082c39d9c0
kubeconform_version=v0.8.0
kubeconform_sha256=9bc2bffbf71f261128533edaf912153948b7ff238f9a531ae6d34466ec287883
# The Kubernetes schemas every check uses, fetched once per job (raw.githubusercontent.com often refuses CI runners
# by the third download): the version all checks pass to -kubernetes-version, and the kinds the manifests use.
k8s_schema_version=v1.31.0
k8s_schemas="deployment-apps-v1 service-v1 networkpolicy-networking-v1 poddisruptionbudget-policy-v1 serviceaccount-v1
  namespace-v1 configmap-v1 secret-v1 role-rbac-v1 rolebinding-rbac-v1 horizontalpodautoscaler-autoscaling-v2
  ingress-networking-v1"

bin="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ci-bin"
mkdir -p "$bin"

fetch() { # url sha256 output
  # Abort a stalled download (< 10 KB/s for 30s) and retry, instead of hanging the job.
  curl -sSfL --connect-timeout 20 --speed-limit 10240 --speed-time 30 --retry 4 --retry-all-errors -o "$3" "$1"
  echo "$2  $3" | sha256sum -c --quiet -
}

# fetch_schema <name> <dir>: from GitHub, else the same file through jsDelivr's CDN; patient retries; never fatal
# (kubeconform falls back to downloading a schema it doesn't find here).
fetch_schema() {
  local path="$k8s_schema_version-standalone-strict/$1.json" tmp="$2/.$1.json"
  for url in "https://raw.githubusercontent.com/yannh/kubernetes-json-schema/master/$path" \
             "https://cdn.jsdelivr.net/gh/yannh/kubernetes-json-schema@master/$path"; do
    if curl -sSfL --connect-timeout 20 --max-time 120 --retry 4 --retry-all-errors --retry-delay 3 -o "$tmp" "$url" \
      && jq -e 'type == "object"' "$tmp" >/dev/null 2>&1; then
      mv "$tmp" "$2/$1.json"; return 0
    fi
  done
  rm -f "$tmp"; echo "warning: no local schema $1; kubeconform will download it" >&2
}

for tool in "$@"; do
  case "$tool" in
    cosign)
      fetch "https://github.com/sigstore/cosign/releases/download/$cosign_version/cosign-linux-amd64" \
        "$cosign_sha256" "$bin/cosign"
      chmod +x "$bin/cosign"
      ;;
    trivy)
      archive="$bin/trivy.tar.gz"
      fetch "https://github.com/aquasecurity/trivy/releases/download/v$trivy_version/trivy_${trivy_version}_Linux-64bit.tar.gz" \
        "$trivy_sha256" "$archive"
      tar -xzf "$archive" -C "$bin" trivy
      rm "$archive"
      ;;
    kubeconform)
      archive="$bin/kubeconform.tar.gz"
      fetch "https://github.com/yannh/kubeconform/releases/download/$kubeconform_version/kubeconform-linux-amd64.tar.gz" \
        "$kubeconform_sha256" "$archive"
      tar -xzf "$archive" -C "$bin" kubeconform
      rm "$archive"
      # The binary stays as kubeconform-bin; `kubeconform` on PATH reads the schemas fetched here first.
      mv "$bin/kubeconform" "$bin/kubeconform-bin"
      mkdir -p "$bin/k8s-schemas/$k8s_schema_version-standalone-strict"
      for schema in $k8s_schemas; do fetch_schema "$schema" "$bin/k8s-schemas/$k8s_schema_version-standalone-strict"; done
      cat > "$bin/kubeconform" <<'WRAPPER'
#!/usr/bin/env bash
# kubeconform with the schemas ci-tools.sh fetched once for this job; a kind not there is downloaded as before.
here="$(cd "$(dirname "$0")" && pwd)"
exec "$here/kubeconform-bin" \
  -schema-location "$here/k8s-schemas/{{ .NormalizedKubernetesVersion }}-standalone{{ .StrictSuffix }}/{{ .ResourceKind }}{{ .KindSuffix }}.json" \
  -schema-location default "$@"
WRAPPER
      chmod +x "$bin/kubeconform"
      ;;
    *)
      echo "unknown tool: $tool" >&2
      exit 2
      ;;
  esac
  echo "installed $tool"
done

[[ -n "${GITHUB_PATH:-}" ]] && echo "$bin" >> "$GITHUB_PATH"
exit 0
