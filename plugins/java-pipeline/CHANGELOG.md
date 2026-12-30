# Changelog: java-pipeline

All notable changes to the plugin, newest first ([Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
[semver](https://semver.org/); before 1.0.0 a minor version may need action in projects: see **Upgrading**).
Each version is tagged `java-pipeline-vX.Y.Z`; projects pin the tag in `.claude/settings.json` (`ref`).
Decisions are in `docs/factory-adr/`.

## [0.25.1] - 2026-12-30

- Fixed: an unattended build could end with "the agent committed nothing" while a subagent was still working. Claude
  Code stops background subagents 10 minutes after the main agent's last turn and drops their work; post-studio's
  first build lost its test-writer that way. The runner now waits up to an hour
  (`CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS`); the job's 120-minute timeout still applies.

**Upgrading:** copy `.github/scripts/factory-run.sh` from the template; set `ref` to `java-pipeline-v0.25.1`.

## [0.25.0] - 2026-12-29

- Changed: the agents carry no domain (claude-factory ADR 0041). `architect-reviewer`, `code-reviewer` and
  `test-writer` keep the stack's checks and apply the project's `## Domain rules` in `CLAUDE.md` as their own:
  BLOCKING in a plan, a MUST FIX in a change, a case to test. The banking checks they made by themselves (money with a
  currency, no rounding of stored amounts, concurrent debits, account numbers in logs, insufficient funds) are now
  the banking profile, `profiles/banking.md`.
- Added: `profiles/` (the banking profile and a README); a `## Domain rules` section in both templates' `CLAUDE.md`
  (empty in the skeleton, the banking profile in `payments-example`). The skeleton's logging rule no longer names
  account numbers.

**Upgrading:** set `ref` to `java-pipeline-v0.25.0`. Add a `## Domain rules` section to `CLAUDE.md`. A project
that handles money movement or accounts copies `profiles/banking.md`'s list into it; a project whose `## Rules`
already state what it needs can leave the section at "(none yet)".

## [0.24.3] - 2026-12-29

- Security: a build run refuses to publish anything shaped like a secret (claude-factory ADR 0040). The gate scans
  the lines the change adds (binary files too), the file names, the commit messages and authors, and the report;
  if the scan can't run, the run is refused. It looks for Anthropic keys,
  GitHub tokens, private keys, AWS access keys, and the exact values of the credentials the job holds. On a finding
  nothing is pushed or posted, and the failure names the kind and the place, never the value. The agent runs with
  the Claude credential in reach, on issue text, so a prompt injection could have had it committed. Nothing is
  known to have leaked.

**Upgrading:** copy `.github/scripts/factory-run.sh` from the template; set `ref` to `java-pipeline-v0.24.3`.

## [0.24.2] - 2026-12-28

- Fixed: the diagnosis of a red CI run got no job log on its first real run (market-rates, replay of run
  43760856473). The evidence said only "(no log)", and the diagnosis had to guess at the cause. Now:
  - When `gh` can't fetch the log, the redirect address is asked for and the log is fetched from it without sending
    the token to storage.
  - When neither works, the evidence says why ("no log: …"), so the diagnosis and the owner see it.
  - The log's error lines are kept wherever they are, not only the last 12 kB, which cleanup steps can fill.

**Upgrading:** copy `.github/scripts/diagnose.sh` from the template; set `ref` to `java-pipeline-v0.24.2`.

## [0.24.1] - 2026-12-28

- Security: the independent review redacts secrets from the reviewer's output before writing `review.md`, the only
  thing it posts or uploads. Covered: the credential values it runs with, and anything shaped like an Anthropic key
  or a GitHub token. The reviewer reads files a pull request's author controls, with the Claude credential in its
  environment, so a prompt injection could have made it repeat that credential in a public comment. The diagnosis
  (0.24.0) already does the same; no review is known to have leaked anything.

**Upgrading:** copy `.github/scripts/risk-tier.sh` from the template; set `ref` to `java-pipeline-v0.24.1`.

## [0.24.0] - 2026-12-28

- Added: `factory-diagnose.yml` and `.github/scripts/diagnose.sh` (factory ADR 0039). When Flux reports a rollout as
  failed, or CI fails on main, a read-only Claude diagnosis is posted on the "Deploy failed" issue, or on a "CI red
  on main" issue. It gives what failed, the likely cause, a confidence and the next step, classed as code, config,
  transient, infrastructure or unknown. A code defect also gets a "Draft spec" issue labelled `factory:draft`, which
  starts nothing until you add `factory:spec`. Each failure is diagnosed once, at most 3 a day
  (`FACTORY_DIAGNOSE_MAX_PER_DAY`), never while `FACTORY_PAUSED` is true; a diagnosis has a $3 budget
  (`FACTORY_DIAGNOSE_BUDGET_USD`). Pull requests are not diagnosed. A past failure can be replayed by hand.

**Upgrading:** copy `.github/workflows/factory-diagnose.yml` and `.github/scripts/diagnose.sh` from the template; set
`ref` to `java-pipeline-v0.24.0`. It uses the `CLAUDE_CODE_OAUTH_TOKEN` secret the review already has.

## [0.23.9] - 2026-12-23

- Changed: the code-reviewer goes through the spec's acceptance criteria one by one, judging what the code does in
  each criterion's situation (past the test fixtures: more configuration entries, a failing or slow provider), and
  lists each as met, not met, or met but untested. Both not met and untested are a MUST FIX (the eval showed that
  "untested" as a SHOULD FIX let a weakened test through). It also checks
  what HTTP clients, observations and error handlers record by themselves. Found by the reviewer eval (factory ADR
  0038): two real defects from market-rates' history were missed in all 12 runs, a fourth asset failing startup
  and a criterion's missing asset id in failure logs.

**Upgrading:** nothing to copy: the brief comes from the pinned plugin. Set `ref` to `java-pipeline-v0.23.9`.

## [0.23.8] - 2026-12-22

- Changed: the independent review's verdict follows its MUST FIX list alone. REQUEST CHANGES if it has an item,
  APPROVE if it is empty; what the reviewer could not verify is reported for the owner and no longer decides the
  verdict. Instructions found in the diff still mean REQUEST CHANGES. Found by the reviewer eval (factory ADR 0038):
  a clean factory-parent bump (market-rates PR #28) was rejected with "MUST FIX: none" because the reviewer could
  not see the parent's contents, which it never can.

**Upgrading:** copy `.github/scripts/risk-tier.sh` from the template; set `ref` to `java-pipeline-v0.23.8`.

## [0.23.7] - 2026-12-22

- Changed: both templates build on factory-parent 2.2.2 (Spring Boot 4.2.1), whose Tomcat fixes CVE-2026-118028.
  New projects start on it.

**Upgrading:** nothing to copy. Existing services get factory-parent 2.2.2 through their Dependabot PR; set `ref`
to `java-pipeline-v0.23.7` to pin this release.

## [0.23.6] - 2026-12-11

- Fixed: CI signs the image and attests its SBOM up to five times over about 8 minutes. Sigstore's public log fails
  now and then (HTTP 500), and cosign gave up after two quick tries, failing the image job. The image job's
  timeout goes from 20 to 30 minutes.

**Upgrading:** copy the step "Sign the pushed index and its images, and attest the SBOM" and the image job's
`timeout-minutes` from the template's `.github/workflows/ci.yml`.

## [0.23.5] - 2026-12-11

- Changed: an unattended run may delete a test together with the code it tests (`Foo.test.tsx` with `Foo.tsx`,
  `FooTest.java` with `Foo.java`); the pull request lists those tests. A test deleted alone is still refused
  (factory ADR 0018, amendment of 2026-12-11).

**Upgrading:** copy `.github/scripts/factory-run.sh` from the template and set `ref` to `java-pipeline-v0.23.5`.

## [0.23.4] - 2026-12-11

- Changed: `factory-run.sh` reads an optional `prepare` command from `.github/factory.conf` and runs it before the
  agent and before the gate's build (the web template uses `npm ci`). `factory-feature.yml` sets up Java only
  where there is a `pom.xml`, and Node from `.nvmrc` where there is one, so one file serves both plugins.

**Upgrading:** optional; a Java service behaves as before. To stay identical to the template, copy
`.github/scripts/factory-run.sh` and `.github/workflows/factory-feature.yml`, and set `ref` to
`java-pipeline-v0.23.4`.

## [0.23.3] - 2026-12-11

- Changed: both templates build on factory-parent 2.2.1, whose base image fixes CVE-2026-136270 (glibc, HIGH).
  New projects start on it.

**Upgrading:** nothing to copy. Existing services get factory-parent 2.2.1 through their Dependabot PR; set `ref`
to `java-pipeline-v0.23.3` to pin this release.

## [0.23.2] - 2026-12-01

- Changed: both templates are sized for a small shared test cluster (factory ADR 0034, amendment of 2026-12-01):
  requests 100m CPU and 384Mi memory per pod (were 250m and 512Mi; the memory limit stays 768Mi), and prod runs
  one replica (was three). Six or more services now fit on the Always Free VM instead of one or two.

**Upgrading:** optional. To fit more services on the cluster, make the same change in
`deploy/k8s/base/deployment.yaml` (`resources.requests`) and `deploy/k8s/overlays/prod/kustomization.yaml`
(`count: 1`) in a reviewed PR, and set `ref` to `java-pipeline-v0.23.2`.

## [0.23.1] - 2026-11-29

- Changed: both templates build on factory-parent 2.2.0 (Spring Boot 4.2.0, Maven 3.10.2, JaCoCo 0.8.16,
  Spotless 3.12.0, the current distroless base). New projects start on it.

**Upgrading:** nothing to copy. Existing services get factory-parent 2.2.0 through their Dependabot PR; set `ref`
to `java-pipeline-v0.23.1` to pin this release.

## [0.23.0] - 2026-11-15

- Changed: the unattended runner (`factory-run.sh`) is no longer tied to Java. A project may say in
  `.github/factory.conf` which plugin runs, which command must be green, which files are protected, where its
  tests are and what may not be added to its build file (the script's header lists the keys). The file is read
  from the base commit, never from the agent's tree. Without it, everything is as before: a Java service of
  `java-pipeline`. This is step F0 of the frontend pipeline (factory ADR 0035).
- Changed: a red build's reason names the command ("the build (./mvnw -B -q verify) is red on the agent's
  change"), and the pull request's footer names the plugin and the command.

**Upgrading:** copy `factory-run.sh` (`.github/scripts/`) from `templates/skeleton/.github/` and set `ref` to
`java-pipeline-v0.23.0`. Don't add a `factory.conf`: a Java service needs none.

## [0.22.1] - 2026-11-15

- Fixed: the `image` job of 0.22.0 failed on its first push to `main` ("Build an OCI image index is not yet
  supported", market-rates run 43760479499). Jib builds a multi-platform image only in Docker's manifest format,
  so the push now passes `-Djib.container.format=Docker`. The image's content, tags and signatures are as
  described for 0.22.0; the tarballs that are scanned stay OCI.
- In claude-factory: CI now makes the same two-platform push, with the flags read from the template's `ci.yml`,
  to a throwaway registry, and checks that both platforms are under the tag. Before, nothing pushed.

**Upgrading:** copy `ci.yml` (`.github/workflows/`) from `templates/skeleton/.github/` and set `ref` to
`java-pipeline-v0.22.1`. A commit whose `image` job failed under 0.22.0 has no image: the next push to `main`
builds one.

## [0.22.0] - 2026-11-15

First half of roadmap step C1, a real cluster (factory ADR 0034): what a service needs to be deployed by a cluster
that pulls from git.

- Changed: CI pushes the image for `linux/amd64` and `linux/arm64` under one tag (the first cluster's nodes are
  ARM). cosign signs the index and each platform's image; the SBOM attestation is on the index. The Trivy scan
  runs on each platform's image.
- Added: `promote.yml`, started by hand (`gh workflow run promote.yml -f env=staging [-f commit=<sha>]`). It opens
  the promotion pull request as the factory's App: the newest commit on `main` whose image has both platforms, or
  the commit you name. `check-deploy.sh` judges it as before, and you merge it (deploy files are `risk:high`).
- Added: `post-deploy.yml`. Flux reports each rollout as a commit status; a failed one opens the issue "Deploy
  failed: <context>" (label `deploy-failed`, one per environment, a comment per further failing commit), and the
  next success closes it.
- Added: `.github/scripts/deploy.sh` holds both; `ci/test-deploy.sh` in claude-factory tests it on both templates.

**Upgrading:** copy `ci.yml`, `promote.yml` and `post-deploy.yml` (`.github/workflows/`) and `deploy.sh`
(`.github/scripts/`, executable) from `templates/skeleton/.github/`, and set `ref` to `java-pipeline-v0.22.0`. If
your `ci.yml` has changes of your own, take only the two image steps of `verify` and the `image` job. Images
pushed before the upgrade are amd64 only: `promote.yml` skips them, and an ARM node can't run them. Nothing
changes for a cluster you deploy to with `kubectl apply`.

## [0.21.2] - 2026-11-15

- Fixed: a pull request merged in the seconds between the review's `pick` and `review` jobs turned the review red
  ("could not produce the diff"): main already held its head, so the diff was empty (market-rates PR #10). The
  review now reports `skipped` when the head is already on main, and posts and merges nothing.
- In claude-factory: the factory's own auto-merge reviewer had the same race and gets the same fix.

**Upgrading:** copy `risk-tier.sh` (`.github/scripts/`) from `templates/skeleton/.github/` and set `ref` to
`java-pipeline-v0.21.2`. Nothing else changes.

## [0.21.1] - 2026-11-14

- Fixed: the independent review never ran. Its prompt began with the code-reviewer file's `---` front matter, and
  the Claude CLI read that as an unknown option and exited at once (market-rates PR #7, the 0.21.0 acceptance
  run). The prompt is now the file's body, without the front matter, behind a plain first line.
- In claude-factory: the factory's own auto-merge reviewer had the same defect; it had not yet reached a review.

**Upgrading:** copy `risk-tier.sh` (`.github/scripts/`) from `templates/skeleton/.github/` and set `ref` to
`java-pipeline-v0.21.1`. Nothing else changes.

## [0.21.0] - 2026-11-14

- Every pull request from a branch of the repository gets an independent review (ADR 0033). When CI passes, the
  new `factory-review.yml` runs a fresh `code-reviewer` (the brief from the plugin release the project is pinned
  to, read-only tools, the head checked out as data) on the final diff and posts the review on the pull request,
  replacing its earlier one on each new head. It is advisory: on a `risk:high` pull request, which every feature
  is, it merges nothing. You merge, with the review in front of you.
- Risk tiers in services: the new `risk-tier.yml` labels each pull request `risk:low` (docs other than specs,
  tests other than architecture tests, Dependabot patch and minor bumps other than factory-parent) or `risk:high`
  (everything else, and any path it doesn't know).
- A `risk:low` pull request merges by itself on an APPROVE, at the reviewed commit, once every required check of
  `main` is green; as the factory's App when the repository has its key, else with the workflow's token.
  `FACTORY_PAUSED=true` stops reviews and merges.
- In claude-factory: provisioning creates the `risk:low` label too.

**Upgrading:** copy `risk-tier.sh` (`.github/scripts/`), `risk-tier.yml` and `factory-review.yml`
(`.github/workflows/`) from `templates/skeleton/.github/`, and set `ref` to `java-pipeline-v0.21.0`. Create the
labels: `gh label create risk:low --color 0E8A16` and `gh label create risk:high --color B60205` (the workflow
also creates them on first use). The workflow needs `CLAUDE_CODE_OAUTH_TOKEN`, which a factory-provisioned service
has. GitHub's code scanning may flag the review job (`actions/untrusted-checkout`): it checks out the pull
request's head in a job that holds the Claude credential; nothing from that checkout runs (ADR 0033). Your
`ci.yml` must still be named `CI`. Nothing else changes.

## [0.20.1] - 2026-11-14

- Fixed: pull requests opened by the runner did not get CI by themselves, despite 0.20.0's note. The CI run the
  runner dispatched passed, but GitHub doesn't count a dispatched run for a pull request's required checks, so the
  PR stayed blocked until someone closed and reopened it.
- The runner now opens its pull requests as the factory's GitHub App when the repository has the App's key
  (ADR 0028): such a PR starts CI like anyone's. `FACTORY_PR_TOKEN` still works. With neither, the PR is opened
  with the workflow's token as before, and the issue comment says to close and reopen it.
- The publish job no longer dispatches `ci.yml` and no longer asks for `actions: write`.
- In claude-factory: provisioning gives a new service the App and its key; the `Service app` workflow does it for
  an existing one.

**Upgrading:** copy `factory-run.sh` (`.github/scripts/`) and `factory-feature.yml` (`.github/workflows/`) from
`templates/skeleton/.github/`, and set `ref` to `java-pipeline-v0.20.1`. Then give the repository the App: in
claude-factory, run the `Service app` workflow with the repository's name (it sets the secrets `FACTORY_APP_KEY`
and `FACTORY_APP_CLIENT_ID`; if it says it could not add the repo to the App, add it with the link it prints and
run it again). `ci.yml` is unchanged.

## [0.20.0] - 2026-11-13

- An approved spec starts its own build (ADR 0026). The new `factory-chain.yml` runs when the pull request of a
  `factory:spec` run is merged with `- Status: Approved`: it puts `factory:build` on the issue and starts the
  build. The variable `FACTORY_PAUSED=true` stops it. Specs approved any other way still need the label.
- `factory-feature.yml` can be dispatched with an issue number and a label (that is how the chain starts it; you
  can too, from the Actions tab).
- Pull requests opened by the runner now get CI by themselves: the publish job starts `ci.yml` on the branch, and
  `ci.yml` accepts `workflow_dispatch`. No close-and-reopen, and no `FACTORY_PR_TOKEN` needed.
- In claude-factory: merging a version bump creates its release tag, and merging a step's PR starts the next
  queued step.

**Upgrading:** copy `factory-run.sh` (`.github/scripts/`), `factory-feature.yml` and the new `factory-chain.yml`
(`.github/workflows/`) from `templates/skeleton/.github/`. In your `ci.yml`, add `workflow_dispatch:` under `on:`
and replace the `manifests` job's last step with the template's (or copy `ci.yml` if you never changed it). Set
`ref` to `java-pipeline-v0.20.0`. No new label, secret or setting.

## [0.19.2] - 2026-11-13

- Fixed: when GitHub refused the pull request or the push, the run's issue comment only said "the step failed before
  it could say why". It now gives GitHub's reason, and for "not permitted to create or approve pull requests" the
  setting that fixes it. Credentials are stripped from the reason, because issue comments aren't masked.
- claude-factory's `ci/protect-repo.sh` now allows Actions to open pull requests in services too (the runner needs
  it; the first acceptance run on demo-service was refused). Re-run it on existing services.

**Upgrading:** copy `factory-run.sh` from `templates/skeleton/.github/scripts/` again, set `ref` to
`java-pipeline-v0.19.2`, and re-run `ci/protect-repo.sh <owner/repo> service` from claude-factory.

## [0.19.1] - 2026-11-13

- Fixed: `factory-feature.yml` of 0.19.0 did not load on GitHub: the gate and publish jobs used `${{ runner.temp }}`
  in job-level `env`, where GitHub doesn't allow the runner context, so no unattended run could start. The jobs
  now use `$RUNNER_TEMP` in their commands. Factory CI now lints every workflow with actionlint (ADR 0025).
- Templates inherit factory-parent 2.1.1, whose base image digest fixes two HIGH zlib CVEs that fail the image scan
  of a service on 2.1.0.

**Upgrading:** services on 0.19.0: copy `factory-run.sh` and `factory-feature.yml` from `templates/skeleton/.github/`
again, set `ref` to `java-pipeline-v0.19.1`, and set the factory-parent version in `pom.xml` to 2.1.1 (or merge the
Dependabot PR for it). No new label, secret or permission is needed.

## [0.19.0] - 2026-11-12

- The unattended runner is split in four jobs (ADR 0023): the agent hands over a git bundle and its report; the
  gate (including `./mvnw verify`) runs on a fresh checkout of the base commit with a read-only token; the publish
  job runs on another, with the write token and no build, and pushes only the commit the gate verified. A rewritten
  `factory-run.sh` can no longer pass its own gate or publish with the write token. A failed, cancelled or
  timed-out run is reported to the issue by a fourth job.
- Fixed: `factory-feature.yml` of 0.17.0 and 0.18.0 was not valid YAML (an unquoted `spec: ` in a step name), so the
  workflow could not start.

**Upgrading:** services that copied the 0.17.0 or 0.18.0 runner: copy `factory-run.sh` and `factory-feature.yml` from
`templates/skeleton/.github/` again (they are one pair: the new workflow needs the new script's phases), and set
`ref` to `java-pipeline-v0.19.0`. No new label, secret or permission is needed.

## [0.18.0] - 2026-11-11

- New skill `/java-pipeline:intake <idea>`: drafts a spec in `docs/specs/` from the template, grounded in the
  project's rules, ADRs and code, with every undecided point as an open question and a recommended answer (ADR 0019).
- Unattended intake: the label `factory:spec` on an issue runs it in GitHub Actions and ends in a pull request
  that adds exactly one spec. No open questions → it arrives `Approved` and merging approves it; otherwise `Draft`.
- `factory:build` also finds the spec path in the issue's comments (the workflow's own, or from people who can
  push), so one issue can go idea → spec → code.

**Upgrading:** services that copied the 0.17.0 runner: copy `factory-run.sh` and `factory-feature.yml` from
`templates/skeleton/.github/` again, set `ref` to `java-pipeline-v0.18.0` and create the label `factory:spec`.

## [0.17.0] - 2026-11-10

- Unattended feature runs (ADR 0018): the templates carry `.github/workflows/factory-feature.yml` and
  `.github/scripts/factory-run.sh`. The label `factory:build` on an issue that names an approved spec runs
  `new-feature` in GitHub Actions and ends in a pull request. The agent holds no GitHub token; the workflow
  refuses the run if protected files changed, a test was deleted, a build rule was loosened or `./mvnw verify`
  is red, and only then pushes the branch and opens the PR.
- `new-feature` has a "Headless runs" section: no waiting for approval, stop and report instead.

**Upgrading:** to use it in an existing service, copy both files from `templates/skeleton/.github/`, set `ref` to
`java-pipeline-v0.17.0`, create the label `factory:build`, and add the secret `CLAUDE_CODE_OAUTH_TOKEN` (from
`claude setup-token`) or `ANTHROPIC_API_KEY` (ONBOARDING, step 7). Nothing changes for services that don't.

## [0.16.0] - 2026-11-05

- New projects are pinned to the plugin version that created them: `new-project` writes
  `"ref": "java-pipeline-v<version>"` and `"sparsePaths": [".claude-plugin", "plugins"]` into the marketplace
  entry of `.claude/settings.json` (ADR 0015).
- This changelog, a factory-parent changelog, release tags with GitHub Releases, and `docs/ONBOARDING.md`.

**Upgrading:** projects created earlier follow `main`. Pin one by adding `"ref": "java-pipeline-v0.16.0"` to
`extraKnownMarketplaces.claude-factory.source` in its `.claude/settings.json`.

## [0.15.0] - 2026-11-05

- Templates: Actuator on its own management port 8081 (probes and `/actuator/prometheus` only); Prometheus
  metrics with latency histograms and URI templates; OpenTelemetry traces over OTLP (JDK sender), staging 100% /
  prod 10% sampling, raw URLs stripped from spans, trace ids in logs; NetworkPolicy opens metrics and OTLP only to
  `claude-factory/monitoring` namespaces (ADR 0014).
- add-resource-server permits `/actuator/prometheus` and requires the 0.15.0+ runtime tests.

**Upgrading:** probes and scrapers move to port `management` (8081). add-resource-server refuses projects
without the management port.

## [0.14.0] - 2026-11-05

- Templates on factory-parent 2.1.0: Maven Enforcer rules and a raise-only coverage floor (80% lines,
  70% branches); CI uploads the coverage report; `CLAUDE.md` and code-reviewer forbid weakening them (ADR 0013).
- Skeleton: two more `ErrorHandler` tests (it was below the branch floor).

**Upgrading:** a project below the floor or with a banned dependency fails on factory-parent 2.1.0: add tests or
drop the dependency.

## [0.13.0] - 2026-11-04

- Templates: `deploy/k8s` is base + `overlays/staging|prod` (pinned to commits on `main`, `newTag: unreleased`
  until promoted) + `components/recreate`; PodDisruptionBudget; default-deny NetworkPolicy (ADR 0012).
- `check-deploy.sh` and a `manifests` CI job: schemas, no mutable tags, the migration rollout rule on promotions.
- add-postgres: `MigrationRolloutTest` (risky DDL needs a `-- rollout:` header).
- Spec template Rollout section; reviewers check rollout compatibility.

**Upgrading:** deploy with `kubectl apply -k deploy/k8s/overlays/<env>`; promote by PR.

## [0.12.0] - 2026-11-04

- add-resource-server: https-only issuer (loopback http allowed), tokens need a usable `sub` (ADR 0011).
- Spec template Authorization section; reviewers and test-writer check caller isolation and per-caller
  idempotency keys.

## [0.11.0] - 2026-11-04

- Spring Boot 4.1 (factory-parent 2.0.0): templates and both add-* skills migrated (ADR 0010).

**Upgrading:** services on factory-parent 1.x need the code changes in ADR 0010's checklist.

## [0.10.0] - 2026-11-03

- Supply chain: digest-pinned base image (factory-parent 1.3.0), SBOM, Trivy image scan on every CI run,
  keyless cosign signing and SBOM attestation on `main`, Actions pinned to SHAs, pinned CI tools (ADR 0009).

## [0.9.1] - 2026-11-03

- add-resource-server hardened: blank audience refused, 3s identity-provider timeouts, HEAD needs the read scope;
  `StartupGuardsTest`, `IdentityProviderTimeoutTest`; exact 404/401 actuator cases.
- Template tests independent of test order.

## [0.9.0] - 2026-11-03

- add-resource-server skill: OAuth2 resource server with JWT (`AUTH_ISSUER_URI`, audience, scopes
  `<service>:read|write`), real signed test tokens from a local stand-in issuer (ADR 0008).

## [0.8.0] - 2026-11-03

- Container images with Jib on distroless (factory-parent 1.2.0), CI `image` job on `main`, Kustomize base for
  Kubernetes (ADR 0007).

## [0.7.0] - 2026-11-03

- Runtime basics: health probes only (no details), ECS JSON logs (plain text with the `local` profile),
  graceful shutdown (ADR 0006).

## [0.6.0] - 2026-11-03

- Dependabot for Maven and GitHub Actions in both templates (ADR 0005).

## [0.5.0] - 2026-11-03

- Lessons from the first persistence feature folded into the agents (concurrency tests that force overlap,
  mutation checks, PII in driver errors) and into add-postgres (`DbLocks`, lock timeout).

## [0.4.0] - 2026-11-03

- add-postgres skill: JdbcClient + Flyway, one transaction per use case, embedded Postgres for tests
  (factory-parent 1.1.0, ADR 0004).

## [0.3.0] - 2026-11-03

- Templates inherit factory-parent 1.0.0 from GitHub Packages (ADR 0003).

## [0.2.0] - 2026-11-03

- `templates/skeleton` is the default for new-project; the old template became `payments-example`;
  `--template` and `--list` (ADR 0002).

## [0.1.2] - 2026-11-02

- Spring context tests pass inside the Claude Code sandbox (Mockito as a Java agent, sandbox TMPDIR).

## [0.1.1] - 2026-11-02

- The template's settings reference the GitHub marketplace.

## [0.1.0] - 2026-11-02

- First version: architect-reviewer, test-writer and code-reviewer agents; new-feature, write-adr and new-project
  skills; Spotless and verify-gate hooks; the claude-factory marketplace (ADR 0001).
