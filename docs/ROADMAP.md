# Factory roadmap

Read this first in every new session. Then read `CLAUDE.md`, and for history, the ADRs in `docs/factory-adr/`
and `~/dev/factory/BOOTSTRAP-LOG.md`. Update this file in the same PR that finishes a step.

## Goal
Make claude-factory a production-ready software factory: agents take a spec through tests, implementation,
review and a PR, and the owner approves. The work is on the factory itself. `payments-service` exists only to
validate the factory: don't port factory changes to it or build features on it unless the owner asks.

**Done (ADR 0029, scope frozen 2026-11-14):** one real application of the owner's goes from a spec to running on a
cluster, built by the factory, and gets one week of unattended maintenance. What is left to get there: B6, B7 and
a minimal C1. Nothing else is added to the queue before that; the real application decides what comes after.

## How we work
- Run one session per step. Start the session with "Read docs/ROADMAP.md and continue", and end it when the step's PR merges.
- Plan before code. Write the step's plan to `docs/plans/<step>.md`, get the owner's OK, then implement. Delete
  the plan when the PR merges: the ADR and the PR description keep the reasoning. Steps in the autonomous queue
  below skip the wait: their plan is the PR description and the owner's merge is the approval.
- Send broad investigations to subagents so the main session stays small.
- In a session: merge, tag, push to `main`, create a repo, or change GitHub settings only after the owner says
  yes. Pushing a branch and opening a PR for a queued step needs no further yes (ADR 0017). Once B0's rulesets
  are in place, factory workflows may do more, within the limits of ADR 0020 (see `CLAUDE.md`).

## Autonomous queue (ADRs 0017, 0020)
The owner starts a session with "Read docs/ROADMAP.md and continue" (or just "go"). Take the first step below
that isn't done, bring it to a PR with green factory CI, and stop. One step per session, one PR per step. Tick
the step in the PR that finishes it. The steps come from the architecture audit of 2026-11-10 (java-pipeline
0.16.0): the factory is one strong production line, and these are what it lacks to work as a department.
B0–B7 come from the audit of 2026-11-12 (ADR 0020): they remove the reasons the owner has to step in (no
identity of its own, the laptop sandbox, a person at every gate). They come before C1 and the A steps. From B2 on, a step can also
run unattended: `gh workflow run factory-step.yml` (ADR 0022). Once B4 is done, merging a
step's PR starts the next step, and "go" is no longer needed.
C1 and the order A6, A4, A5 are the owner's decision of 2026-11-14: "deploy and maintain" can't be shown
without a cluster, and the evals come before the agents are reshaped.
A6, A4 and A5 are deferred by the scope freeze (ADR 0029). Their rows say "(deferred)", which also keeps the
chain from starting them: it only runs a row with a bare id.

| # | Step | Gap it closes | Done when |
|---|---|---|---|
| A1 ✅ | Autonomous-mode rules | Every action needed the owner's yes | Done: ADR 0017, PR #13 |
| A2 ✅ | Headless runner | The pipeline only ran in an interactive session on the owner's machine | Done: ADRs 0018, 0023; java-pipeline 0.19.2. Accepted 2026-11-13 on demo-service: issue #3 with `factory:build` ended in feature PR #6 (run 43324062313, agent ~5 min, verify green in the gate and in the PR's CI), with an architect review, a test per criterion, and a code review |
| A3 ✅ | Intake skill | Nothing turned an idea into a spec | Done: ADR 0019. Accepted 2026-11-13: issue #3 with `factory:spec` ended in spec PR #5 (run 43323066029), approved with the owner's answers and merged |
| B0 ✅ | Guardrails applied, ADR 0020 | The never-list was a rule the agent followed, not one GitHub enforced | Done: ADR 0020, PR #17; `protect-repo.sh` applied 2026-11-12 (rulesets `main` and `release tags`, secret scanning, CodeQL, Dependabot security updates); a PR with a red required check showed `BLOCKED` (PR #18, closed). Release tags can't be moved or deleted; from ADR 0036 only the factory App and admins create them (applied by the owner, see "Waiting on the owner") |
| B1 ✅ | Factory identity | The factory acted as the owner, and PRs opened with `GITHUB_TOKEN` didn't start CI | Done: ADR 0021, PR #19. App `nabiabdallah-factory-bot` (contents, pull requests, issues, workflows), installed on claude-factory; the identity check was green on 2026-11-12 (bot PR #20 started CI by itself) |
| B2 ✅ | Factory steps run in Actions | Factory work ran on the owner's laptop, in a sandbox that blocks `gh`, Maven Central, Docker and release assets | Done: ADR 0022, PR #21. The first unattended run (2026-11-12, ~7 min) took B2a and opened bot PR #22, which had green CI and was merged |
| B2a ✅ | Two-job service runner | The service runner (ADR 0018) gates and publishes from the checkout the agent could rewrite, so a rewritten `factory-run.sh` would pass its own gate and publish with the write token | `factory-feature.yml` in both templates split like ADR 0022: the agent job hands over a bundle and the report; the gate (including `./mvnw verify`) and publish run on a fresh checkout of the base. `ci/test-factory-run.sh` covers an agent that rewrites the runner. New java-pipeline minor release with an Upgrading note. Done: ADR 0023, java-pipeline 0.19.0 (four jobs: agent, gate, publish, report; the tag follows the merge, see "Waiting on the owner") |
| B3 ✅ | Service provisioning | Every service needed a repo, secrets, labels and protection set up by hand | Done: ADR 0024, PRs #23, #24. `new-service.yml` provisioned demo-service (run 43314997086), where the A2/A3 acceptance run passed. The first real runs found five shipped defects, all fixed: 0.19.1 (workflow GitHub rejected; factory-parent 2.1.1 with the zlib-fixed base; actionlint in CI, ADR 0025) and 0.19.2 (services let Actions open PRs; publish reports GitHub's reason) |
| B4 ✅ | Chaining and releases | Every hop waits for a person: "go", relabelling after a spec merges, tagging | Done: ADR 0026, PR #28, java-pipeline 0.20.0. `factory-chain.yml` starts the next step when a merge changes this file (and once a day); `release-tag.yml` tags a merged version bump with the App's token; in services, a merged `factory:spec` PR with `- Status: Approved` labels its issue and dispatches the build. Accepted 2026-11-13/14: merging #28 tagged 0.20.0 and started B5 (PR #29); on demo-service, merging spec PR #9 alone led to feature PR #10. One part failed there: CI dispatched by the runner doesn't count on its PRs. Fixed in 0.20.1 (ADR 0028): the runner opens PRs as the App, and `service-app.yml` gives an existing service the App |
| B5 ✅ | Risk tiers and auto-merge | The owner merges every PR, including mechanical ones | Done: ADR 0027 (factory), ADR 0033 (services). Accepted 2026-11-14: on market-rates, docs PR #7 was labelled `risk:low`, got an independent APPROVE and was merged by the App; feature PRs stay `risk:high` and wait for the owner. `risk-tier.yml` labels each PR `risk:low`/`risk:high` from its changed paths (`.github/scripts/risk-tier.sh`; unknown paths are high, `risk:high` is sticky). `auto-merge.yml` runs after CI on a PR: a low PR with green required checks and an independent read-only `code-reviewer` run saying APPROVE is merged by the App on the reviewed sha. `ci/test-risk-tier.sh` covers each path class and each refusal. Done when, on real PRs, a docs-only one merges by itself and a workflow one waits (merging B5 shows the second; the first needs a docs PR after it) |
| B6 ✅ | Usage brake and ledger | Nothing records what runs cost or stops dispatch when the subscription runs out | Done: ADR 0030. Accepted 2026-11-14: the B7 run (43583829552) is on `factory-ledger` with its outcome, duration and usage. Each run's outcome, duration and usage are appended to `runs.jsonl` on the `factory-ledger` branch (new `ledger` job). A run that hits the usage limit ends as `usage-limit` (not a failure): nothing is published, and `resolve` and the chain refuse until the reset. `FACTORY_MAX_BUDGET_USD` stays as the runaway guard. `ci/test-factory-step.sh` simulates a limit. Done when the first real run after the merge shows in the ledger; the inbox line waits for B7 |
| B7 (built; one check left) | Maintenance agent and decision inbox | Dependabot PRs, plugin drift and expiring exceptions wait until the owner notices; questions arrive one at a time | Built: ADR 0032. `factory-maintenance.yml` posts a weekly digest (runs and usage from the ledger, auto-merges, what is waiting, Dependabot triage with a recommendation each, `.trivyignore.yaml` expiries, the yearly token via variable `CLAUDE_TOKEN_EXPIRES`) to the pinned "Factory inbox" issue; an `inbox` job in `factory-step.yml` posts every stopped run there. `ci/test-factory-inbox.sh`. Not built: template-drift and plugin-upgrade PRs to services (needs the App's permissions, see ADR 0032). Done when the first digest posts (done: inbox issue #36) and a stopped run shows up in the inbox (no run has stopped since) |
| C1 | A real cluster | Deploy and the runtime half of maintenance are untested: no CD job, no post-deploy check, no alert-to-issue loop | Not unattended: it starts with a plan in `docs/plans/C1.md` and the owner's OK. Decided 2026-11-15 (ADR 0029 amendment): Oracle Cloud Always Free, an ARM VM in an EU region, single-node k3s, Flux in the cluster pulling deploys (GitHub holds no cluster credentials). The service image must also build for arm64. The chain skips it (it only reads A and B ids), so A6 can run meanwhile. A small cluster that market-rates (the first real application) deploys to. Done when a CD job rolls a merged promotion PR out to it and a post-deploy check reports the result. That unblocks the list under "Waiting for a real cluster". Plan approved 2026-11-15 ([plans/C1.md](plans/C1.md), ADR 0034). Step 1 of 4 built: java-pipeline 0.22.0, fixed in 0.22.1 after the first real push failed (arm64 + amd64 image, `promote.yml`, `post-deploy.yml`, `ci/test-deploy.sh`). Step 2 built: `cluster/` (`bootstrap.sh` with k3s and Flux pinned, `cloud-init.yaml`, `flux/` registering market-rates, `ci/check-cluster.sh`) and the runbook [CLUSTER.md](CLUSTER.md). Next: step 3 is the owner's (create the VM, add the status token), then step 4, acceptance. 2026-12-01: the first VM was created with Oracle Linux and a key this machine doesn't hold, so it is being recreated with Ubuntu at 2 OCPUs / 12 GB; Frankfurt reported "Out of host capacity" (the runbook now covers both). The templates are sized for the shared test cluster (ADR 0034 amendment, java-pipeline 0.23.2) |
| A6 (deferred, ADR 0029) | Pipeline evals and metrics | CI tests scripts and templates, never agent behaviour; cost and cycle time aren't tracked | A benchmark spec runs through the pipeline on plugin changes and its result is recorded; each PR reports stages, attempts and reviewer findings. Comes before A4 and A5: once B5 auto-merges, agent behaviour has to be measured before the agents are restructured |
| A4 (deferred, ADR 0029) | Orchestrator and implementer split | The main session both conducts the stages and writes the code; a feature can't be resumed or split | An implementer agent; `new-feature` only orchestrates; per-feature state file so a new session resumes at the right stage |
| A5 (deferred, ADR 0029) | Domain rules out of the agents | Agents are hard-wired to banking (money, idempotency on transfers), which misfires on other software | Agents read a per-project profile; the banking checks become the `payments-example` profile; the skeleton gets a neutral one |

Built outside the queue under the freeze's exception (a gap the first real application showed): independent
review of every service PR and risk tiers in services (ADR 0033, java-pipeline 0.21.0). market-rates PR #5 had
reached the owner with no review but the builder's own; a fresh reviewer then found two defects the in-run
reviewer had passed.

### Frontend pipeline (ADR 0035; plan approved 2026-11-15, [plans/frontend-pipeline.md](plans/frontend-pipeline.md))
Outside the unattended queue (the chain only runs A and B ids): a session takes one step per PR. It may be built
while C1 waits for its VM; C1's acceptance comes first once the VM exists. Nothing here changes market-rates.

| # | Step | Done when |
|---|---|---|
| F0 ✅ | Runner reads the plugin, verify command and protected paths from the project | Done: java-pipeline 0.23.0. `.github/factory.conf`, read from the base commit; Java services need none. `ci/test-factory-run.sh` covers a non-Maven project |
| F1 ✅ | `web-pipeline` skeleton template (React, TypeScript, Vite) and its CI | Done 2026-11-17, PR #49: factory job `web-template` green (npm ci from the lockfile, `npm run verify` with 16 tests, audit, image run as uid 101, Trivy scan); the template has its own `verify` workflow. Two amendments to ADR 0035: the audit gates runtime dependencies only (picomatch GHSA-fc5q-39xc-vjpf has no fix), and the image runs `apk upgrade` on the pinned base (the newest stable nginx base carried 13 fixed Alpine CVEs). ESLint stays on 9 and TypeScript on 6.0 until `eslint-plugin-jsx-a11y` and `typescript-eslint` support the newer majors. Third amendment (2026-11-29): the image moved to the official `nginx` base made unprivileged in the Dockerfile, because `nginx-unprivileged` hadn't shipped the 1.30.7 security fixes and the scan blocked every factory PR; Dependabot's `docker` ecosystem now updates that base weekly |
| F2 ✅ | Plugin: agents, `new-project`, `new-feature`, `intake`, hooks | Done: web-pipeline 0.1.0. The owner chose F2 before A5 (2026-11-29, ADR 0035 amendment): the web agents carry no domain rules, the project's `CLAUDE.md` does. Four agents (with an `accessibility-reviewer`), four skills, Prettier and `npm run verify` hooks. Factory job `web-template` validates the plugins and runs `ci/test-web-pipeline.sh` (new-project on a fresh project, the Stop gate, the format hook); release tooling and the tag rulesets know `web-pipeline-v*`. The unattended runner in web projects comes with F6 |
| F3 ✅ | Deploy: nginx image, overlays, deploy gate, CSP | Done: web-pipeline 0.2.0 (ADR 0035 amendment). Strict same-origin CSP and security headers on every answer; read-only, unprivileged pods with no egress; staging/prod overlays and the Java templates' deploy gate, promotion and rollout report, unchanged. Factory job `web-template` runs the image as the cluster does and checks its headers, then kubeconform and `test-check-deploy.sh` on a generated project; `manifests` renders the web overlays |
| F4 (next) | Contract: OpenAPI from the Java template, generated client, drift check | A changed endpoint in the service fails the UI build until the client is regenerated |
| F5 | `add-oidc-login` skill | Login flow tested against a local stand-in issuer |
| F6 | Acceptance | A real `factory:spec` → `factory:build` run on a fresh UI repo ends in a merged PR |

Not queued, and not before the definition of done above is met (each then needs its own plan and the owner's
OK): more roles (security reviewer, end-to-end tester),
a learning loop from reviewer findings back into
the agents, and the frontend and Python pipelines already listed under "After #1". GitOps, post-deploy checks
and the alert-to-issue loop wait for the cluster of step C1.

Where the work runs: a cloud session can't download Maven dependencies, so factory CI on the PR is the judge
there. Use the owner's machine for steps that change the templates or factory-parent.

## Status (2026-11-15)

### Done
| Step | Result | Record |
|---|---|---|
| #2 Supply chain | Base image pinned to a digest; Actions pinned to SHAs; SBOM; Trivy image scan; cosign keyless signing and SBOM attestation (proven end to end on a throwaway repo); weekly base-image PR | ADR 0009, PR #2, factory-parent 1.3.0 |
| Spring Boot 4.1 | factory-parent 2.0.0 (Boot 4.1.2, Spring 7, Tomcat 11, Jackson 3); scan runs with no exceptions | ADR 0010, PR #3 |
| #5 Security defaults | https-only issuer (loopback http allowed), required `sub`, caller-isolation and per-caller idempotency checks in the spec template, reviewers and test-writer; java-pipeline 0.12.0 | ADR 0011, PR #4 |
| #3 Deploy safety | Base + staging/prod overlays pinned to commits on `main` (`newTag: unreleased` until promoted); promotion = PR, checked by `check-deploy.sh` (kubeconform, commit on main, migration rollout rule with a `recreate` component); `MigrationRolloutTest` in add-postgres; PDB `maxUnavailable: 1`; default-deny NetworkPolicy; java-pipeline 0.13.0 | ADR 0012, PR #5 |
| #6 Build hygiene | Maven Enforcer in factory-parent (Java 21+, Maven 3.9+, pinned plugins, no SNAPSHOT/banned/Java-22+ dependencies); JaCoCo floor 80% lines / 70% branches, raise-only; factory-parent 2.1.0, java-pipeline 0.14.0 | ADR 0013, PR #6, factory-parent 2.1.0 published |
| #4 Observability | Actuator on management port 8081 (probes, `/actuator/prometheus`), Prometheus metrics with latency histograms, OpenTelemetry traces over OTLP (staging 100%, prod 10%), raw URLs stripped from spans, trace ids in logs; NetworkPolicy opens metrics/OTLP only to `claude-factory/monitoring` namespaces; java-pipeline 0.15.0 | ADR 0014, PR #7 |
| #7 Factory as a product | Release tags `java-pipeline-vX.Y.Z` with GitHub Releases; new projects pinned to their plugin release (`ref`, `sparsePaths`); changelogs for the plugin and factory-parent, checked on every PR and release; `docs/ONBOARDING.md`; docs link check; java-pipeline 0.16.0 | ADR 0015, PR #8, tag `java-pipeline-v0.16.0` |

### Waiting on the owner
- **First real application: market-rates** (named 2026-11-14). Spec 0001 (crypto) and spec 0002 (gold, silver,
  EUR/USDT, Nvidia, SPY, all from Binance's keyless API) were built by the factory and merged (PRs #5, #11). Next
  for it: C1. Review follow-ups from PR #11: spec 0002 criterion 11 says failure logs carry the asset id, the code
  (like spot) logs provider and status only; the context test doesn't check both poll tasks are registered.
- **After F2 merges: re-apply the tag rulesets** with `ci/protect-repo.sh` (factory mode, as for ADR 0036), so
  `web-pipeline-v*` tags get the same protection as the others: never moved or deleted, created only by the App
  and admins. Merging F2 tags `web-pipeline-v0.1.0` by itself (`release-tag.yml`); until the rulesets are applied,
  that tag is unprotected.
- **C1 step 3: create the VM and the status token**, following [CLUSTER.md](CLUSTER.md) §1 and §2 (about 20
  minutes). A session can't: it has no Oracle login, and GitHub only issues the token in your browser. Then say
  so, and a session runs the acceptance (step 4).
- (done 2026-11-15) Oracle Cloud account created. C1's plan approved, all seven recommendations
  ([plans/C1.md](plans/C1.md), ADR 0034).
- (done 2026-11-15) market-rates is on java-pipeline 0.22.1 (PRs #12, #13); its `image` job pushed, signed and
  attested the two-platform image (run 43761587639). `promote.yml` opened the first promotions as the App; staging
  and prod are both at `82b7428` (PRs #14, #15), waiting for a cluster to pull them.
- (done 2026-11-17) `CLAUDE_TOKEN_EXPIRES` set to 2027-11-12; the digest warns from 30 days before.
- (done) B7 merged; the first digest posted to inbox issue #36; template-drift PRs to services wait (ADR 0032).
- (done) Merging B6's PR started step B7 unattended.
- (done) Merging B5's PR started step B6 unattended (as B4 did for B5); `FACTORY_PAUSED=true` holds it, and from now
  also holds auto-merge. B5 acts on real PRs only after the merge: open a docs-only PR to see `risk:low` merge by
  itself. If the reviewer's `--allowedTools` flags don't behave on the pinned CLI, the first run fails (red, not
  merged); say so and a session fixes it.
- (done 2026-11-17) demo-service has the App (`service-app.yml` run 44167305326, after adding it to the
  installation by hand) and PR #11's 0.20.1 files are merged.
- (done 2026-11-17) Release-tag creation ruleset (ADR 0036) applied: only the factory App (id 5734580) and repository
  admins create `java-pipeline-v*` / `factory-parent-v*` tags. The next tag from `release-tag.yml` is its first real
  test; if that run is refused, the App id or the bypass is wrong.
- (done 2026-11-17) demo-service PR #6's 4 review points, decided on the recommendations: names are a domain
  value `PersonName` (400 via `InvalidInputException`), a repeated `name` is 400, length stays code points, the
  commands take a `PersonName` (demo-service PR #14, merged).
- (done 2026-11-17) The two stale local demo-service clones were deleted (one scaffold commit each, never pushed).
  Still yours: update the local plugin (`/plugin`), which is at 0.9.1.
- (dropped 2026-11-17) payments-service: the owner doesn't care about it. It was only for testing the factory. It
  stays private, with no rulesets; PR #10 (spec 0005, reviewed in a PR comment) and later Dependabot PRs there are
  not followed up. The guardrails step below is done for claude-factory, which is what it needed.
- Set the noreply commit email in both clones (`git config user.email
  99053318+nabiabdallah@users.noreply.github.com`); the sandbox can't write `.git/config`.

### Next, in the owner's approved order
1. **#1 Repo guardrails.** Decisions made 2026-11-08 (public repos incl. payments-service, existing history
   kept and noreply email from now on, no license, 0 required approvals, CodeQL on). `ci/protect-repo.sh`,
   `SECURITY.md` and ADR 0016 are in the step's PR; the step is done once the GitHub changes above are applied
   and checked. Branch protection is what makes the #3 promotion-PR review mechanically required.

### After #1
Each new pipeline plugin gets its own plan for the owner's OK:
- A **frontend** pipeline, to complete the software.
- A **Python backend pipeline** for quant research.

The intake step (idea → spec → owner approval) is queue step A3 above.

### Waiting for a real cluster
Step C1 in the queue provides the cluster. Follow-ups from ADRs 0009, 0012 and 0014 that need a cluster to
build or test:
- Admission policy that verifies the cosign signature at deploy time (policy-controller or Kyverno). ADRs 0009, 0012
- A CD job. ADR 0012
- GitHub Environments for staging/prod. ADR 0012
- Ingress/Gateway. ADR 0012
- Real egress CIDRs to replace the open 443/5432 egress. ADR 0012
- HPA. ADR 0012
- The real OpenTelemetry Collector address (until then spans are dropped). ADR 0014
- Dashboards and alerts, PodMonitor. ADR 0014
- JDBC and outbound-client spans, exemplars, OTel logs. ADR 0014

## Ideas (not yet approved)
Enhancements the owner proposes go here. Each moves to "Next" once the owner approves it.
- (none yet)

## Working notes (this machine)
Moved to the troubleshooting section of [ONBOARDING.md](ONBOARDING.md#troubleshooting-this-machine-wsl--the-claude-code-sandbox).
