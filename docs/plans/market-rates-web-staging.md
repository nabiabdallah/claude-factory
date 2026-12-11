# Plan: market-rates-web on staging

Status: approved by the owner on 2026-12-11 (Traefik, host `market-rates-staging.localhost`). This file is deleted
when the last step merges.

## Goal
The UI of market-rates runs on the laptop cluster's staging, on one origin with its API: `/` goes to the UI and
`/api` to market-rates, as ADR 0035 requires (the UI's Content-Security-Policy allows this origin only).

## Found
- The cluster has no ingress controller: `bootstrap.sh` turns off k3s's Traefik and service load balancer, and
  services are reached by port-forward only.
- Both templates' NetworkPolicies already admit traffic from a namespace labelled `claude-factory/ingress=true`.

## Steps
1. **claude-factory (cluster, owner merges):** `cluster/flux/ingress.yaml`, Traefik from a digest-pinned OCI
   chart with a digest-pinned image, in the namespace `ingress` (labelled), Ingress provider only, ClusterIP, no
   dashboard, no CRDs; `cluster/flux/market-rates-web.yaml` registers the UI; `ci/check-cluster.sh` allows exactly
   that release; runbook; ADR 0034 amendment.
2. **market-rates:** an Ingress in the staging overlay, host `market-rates-staging.localhost`, path `/api`.
3. **market-rates-web:** an Ingress in the staging overlay, same host, path `/`.
4. **Roll out:** once the UI's first image is signed (Sigstore was down on 2026-12-11), `promote.yml -f
   env=staging` in market-rates-web and merge the promotion.
5. **Owner:** add market-rates-web to the Flux status token (CLUSTER.md §2); port-forward Traefik and open
   `http://market-rates-staging.localhost:8080`: the rates table fills.

## Rejected
The UI's nginx proxying `/api` to the service: no cluster-wide component, but it changes protected template files,
opens the UI's egress, ties the UI to one backend address, and reverses ADR 0035. An always-on host needs an
ingress anyway.

## Later
The Ingress moves into the templates' overlays when a second application needs one (ADR 0037).
