# 0034. The cluster pulls deploys; a commit status is the post-deploy check

- Status: Accepted
- Date: 2026-11-15
- Deciders: Noel Abi Abdallah
- Builds on: [ADR 0012](0012-deploy-safety.md) (promotion is a pull request),
  [ADR 0029](0029-scope-freeze-and-definition-of-done.md) (C1's cluster)

## Context
Roadmap step C1 gives the factory its first cluster: one ARM VM on Oracle Cloud Always Free, single-node k3s
(ADR 0029, amended 2026-11-15). Until now a promotion pull request changed a tag in git and nothing carried it
further: no CD job, no check after a deploy, no way for a failed rollout to reach the owner. The service images
were built for amd64 only, which an ARM node can't run. market-rates, the first real application, has no
database, no login and no secrets, and it, its image and claude-factory are public.

## Decision
The owner approved these on 2026-11-15 (`docs/plans/C1.md`, all seven recommendations).
- **The cluster pulls.** Flux runs in the cluster and applies each environment's overlay from the service's
  default branch. Merging the promotion pull request is the deploy. GitHub holds no cluster credentials, and
  the cluster's API is not opened to the internet.
- **The rollout's result is a commit status.** Flux waits for the new pods to be ready and posts
  `flux/<service>-<env>` on the commit it applied. The token it uses can set commit statuses on the service
  repositories and nothing else; the owner creates it and stores it in the cluster.
- **A failed rollout becomes an issue.** `post-deploy.yml` in the service turns a red status into the issue
  "Deploy failed: <context>" (label `deploy-failed`): one per environment, one comment per further failing
  commit, closed by the next green status. The status' text is treated as text from outside.
- **Promotions are opened by a workflow a person starts.** `promote.yml` picks the newest commit on the default
  branch whose image exists for every platform (or takes a named commit), and opens the pull request as the
  factory's App. `check-deploy.sh` judges it like a hand-made one, and deploy files stay `risk:high`: a person
  merges every promotion.
- **Images are built for `linux/amd64` and `linux/arm64`** under one tag, by a flag in the service's CI (no
  factory-parent release). cosign signs the index and both images; Trivy scans both. The push is in Docker's
  manifest format (amended 2026-11-15, 0.22.1): Jib 3.5 refuses to build an OCI index, which 0.22.0's first real
  push showed. Factory CI now makes that push to a throwaway registry.
- **Staging and prod are two namespaces on the one VM**, with the overlays as they are.
- **The cluster's own configuration lives in `cluster/` of claude-factory** (second half of C1): the VM's
  cloud-init, and one file per service that registers it with Flux under a service account limited to that
  service's namespaces. The owner creates the VM from it in the Oracle console.
- **No public ingress yet.** market-rates is reached over an SSH port-forward.

## The cluster side (second half of C1)
- **`cluster/bootstrap.sh`** makes a fresh Ubuntu arm64 VM the cluster: k3s v1.36.6 and Flux v2.10.0, each pinned
  by version and sha256, no ingress controller and no service load balancer. `cluster/cloud-init.yaml` runs it at
  first boot from this repository's `main`. It holds no credential.
- **`cluster/flux/`** is what Flux applies from this repository, itself included: one file per service. A service
  gets a namespace per environment (pods held to the "restricted" standard) and a service account that is admin
  of those namespaces only; Flux applies the service's overlays as that account, so a merged pull request in a
  service's repository can't reach the rest of the cluster. The directory itself is applied with Flux's
  cluster-wide rights, which is why `cluster/` is `risk:high`.
- **The status is named by us:** `commitStatusExpr` makes it `flux/<service>-<env>`. Without it Flux 2.10 would
  post `kustomization/<name>/<provider uid>`, which `post-deploy.yml` also accepts.
- **`ci/check-cluster.sh`** checks the pins, the firewall edit, and that every registered service is confined and
  reported; in CI also the schemas of Kubernetes and of the pinned Flux release.

## Sizing for a shared test cluster (amendment, 2026-12-01, owner's choice)
The cluster is where the owner tests many applications, on one Always Free VM: 2 OCPUs and 12 GB if Oracle's
reported 2026 cut of the A1 allowance applies (4 and 24 before). The scheduler places pods by their requests, so
the Java templates' requests decided how many services fit: 250m CPU per pod and 1 + 3 pods per service filled
2 OCPUs with one or two services, while the memory sat unused and the CPU idle. Now:
- **Java services:** requests 100m CPU and 384Mi memory per pod (what an idle Spring Boot service uses); the memory
  limit stays 768Mi, because the JVM sizes its heap from it (75%); no CPU limit, so startup still bursts.
- **prod runs one replica, like staging.** On one node more replicas add no availability, and a rolling update
  (`maxUnavailable: 0`, `maxSurge: 1`) still starts the new pod before stopping the old one. The PDB
  (`maxUnavailable: 1`) still lets the node drain. Amends ADR 0012's three prod replicas.
- **Web UIs** keep their sizes (20m, 32Mi, two prod replicas): about 0.1 CPU in all.
A service then needs about 0.2 CPU and 0.8 to 1.5 GB for both environments, so six or more fit next to k3s and
Flux. Existing services change their own overlays (a reviewed PR); a real production cluster would size them up
again in its overlays. Rejected: a bigger or second VM (not free), and keeping the sizes and removing staging (the
promotion path needs both environments).

## Alternatives considered
- **A CD job in Actions that runs `kubectl apply`:** GitHub would hold a credential that can change the cluster,
  and the cluster's API would have to be reachable from GitHub's runners.
- **A workflow that polls a public URL of the service for the new version:** needs ingress, TLS and a version
  endpoint, all of which are deferred.
- **Open a promotion pull request after every merge to `main`:** most merges are docs or dependency bumps; a pull
  request each is noise while a person merges them all.
- **Terraform for the VM, run by a session:** an Oracle credential in a session, for a VM that is created once.
- **A separate repository for the cluster's configuration:** one more repository to protect, for one cluster.

## Consequences
- Positive: a merged promotion rolls out and reports back with no cluster credential outside the cluster.
- Positive: the "Deploy failed" issue is the first piece of the alert-to-issue loop, in a place the weekly digest
  can count.
- Negative: Flux polls, so a rollout starts up to about a minute after the merge.
- Negative: the status token expires (a year at most). Rollouts still happen after that, but report nothing,
  until it is replaced.
- Negative: one node. A reboot is an outage; prod replicas give rolling updates, not availability (one is enough, see
  the amendment below).
- Negative: images pushed before java-pipeline 0.22.0 are amd64 only and can't be promoted to this cluster.
- Still open, on the roadmap's cluster list: admission check of the cosign signature, GitHub Environments,
  ingress, narrowed egress, HPA, the OpenTelemetry Collector, dashboards and alerts, automatic promotion,
  registering a service from `new-service.yml`, and k3s and Flux upgrades.

## Amendment (2026-12-11): the first host is the owner's laptop
- Oracle's Always Free ARM shape was out of capacity in all three Frankfurt availability domains, and the usual
  fix, upgrading to Pay As You Go, places a US$100 authorization on the card that the owner won't accept.
- The owner chose to run the cluster on the laptop: Ubuntu 24.04 under WSL2, x86_64. `bootstrap.sh` now also pins
  the amd64 build of k3s (sha256 from the release asset's digest, checked against the release's
  `sha256sum-amd64.txt`) and stops when systemd isn't running. Nothing else changes: the images are already
  built for amd64, Flux still pulls, GitHub still holds no cluster credential, and nothing is published.
- Consequence: the cluster runs only while the laptop and WSL do. Fine for acceptance (ADR 0029, amendment of
  2026-12-11); an always-on host (a VM or a small machine at home, arm64 or amd64) is needed before an
  application people use, and `bootstrap.sh` runs there unchanged.

## Amendment (2026-12-11): one ingress controller
A UI and its API must share an origin (ADR 0035), and the cluster had no ingress controller. `cluster/flux/
ingress.yaml` adds Traefik, applied by the `cluster` Kustomization: chart and image pinned by digest (ADR 0009),
in the namespace `ingress`, the only one labelled `claude-factory/ingress=true` (the services' NetworkPolicies admit
it alone), reading Ingress resources only (no CRDs, Gateway API or dashboard), and published nowhere: its Service is
ClusterIP, opened by port-forward. Each service adds its own Ingress in its own namespaces; Traefik joins those of
one host into one site, so `/` and `/api` can come from two services. Traefik reads Ingresses, Services and
endpoints across the cluster: the one exception to "a service is confined to its namespaces", which
`ci/check-cluster.sh` allows for exactly this release. Rejected: the UI's nginx proxying `/api` (template change,
egress from the UI, one backend address baked in) and re-enabling k3s's own Traefik (in `kube-system`, a tag
rather than a digest, and a load balancer that binds the host's ports). Plan: `docs/plans/market-rates-web-staging.md`.
