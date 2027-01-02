# claude-factory

Personal software factory: a Claude Code plugin marketplace whose plugins implement an
agentic coding pipeline, plus the templates that new projects are created from.

Public to read, not to reuse: see [License](#license).

New here? [docs/ONBOARDING.md](docs/ONBOARDING.md) goes from an empty machine to a deployed change.
Status and next steps: [docs/ROADMAP.md](docs/ROADMAP.md). Changes: [java-pipeline](plugins/java-pipeline/CHANGELOG.md),
[web-pipeline](plugins/web-pipeline/CHANGELOG.md), [factory-parent](parents/factory-parent/CHANGELOG.md).

## Layout

```
claude-factory/
├── .claude-plugin/marketplace.json      marketplace "claude-factory"
├── plugins/java-pipeline/
│   ├── .claude-plugin/plugin.json       plugin manifest (version lives here)
│   ├── CHANGELOG.md                     one section per release (tag java-pipeline-vX.Y.Z)
│   ├── agents/                          architect-reviewer, test-writer, code-reviewer
│   ├── skills/                          intake, new-feature, write-adr, new-project, add-postgres, add-resource-server
│   ├── hooks/                           hooks.json, format-java.sh, verify-gate.sh
│   ├── bin/mvnw-sandboxed               ./mvnw + sandbox proxy (on PATH while enabled)
│   └── templates/                       what /java-pipeline:new-project copies
│       ├── skeleton/                    default: empty hexagonal service
│       └── payments-example/            the original payments starter, as a worked example
├── plugins/web-pipeline/               React + TypeScript + Vite single-page apps (ADR 0035; tag web-pipeline-vX.Y.Z)
│   ├── agents/                          architect-reviewer, test-writer, code-reviewer, accessibility-reviewer
│   ├── skills/                          intake, new-feature, write-adr, new-project
│   ├── hooks/                           hooks.json, format-web.sh (Prettier), verify-gate.sh (npm run verify)
│   └── templates/skeleton/              what /web-pipeline:new-project copies
├── parents/factory-parent/             shared Maven build every service inherits (GitHub Packages)
├── cluster/                            the cluster: VM bootstrap (k3s, Flux) and each service's registration
├── docs/ONBOARDING.md                   empty machine → deployed change
├── docs/CLUSTER.md                      the cluster's runbook
├── docs/factory-adr/                    decisions about the factory itself
├── evals/reviewer/cases/               the independent reviewer's eval: cases with known answers (ADR 0038)
├── ci/                                 factory CI checks (supply chain, deploy gate, build rules, releases, docs, unattended runs)
└── README.md
```

Templates sit inside the plugin because only the plugin directory is copied into the
plugin cache on install (see `docs/factory-adr/0001-pipeline-as-plugin.md`).

## Install

From a shell (or the same commands prefixed with `/plugin` inside a session):

```bash
claude plugin validate ~/dev/factory/claude-factory          # optional sanity check
claude plugin marketplace add ~/dev/factory/claude-factory   # local directory marketplace
claude plugin install java-pipeline@claude-factory
claude plugin list                                           # java-pipeline@claude-factory ✔ enabled
```

Once the repo is on GitHub, add it by `owner/repo` instead:
`claude plugin marketplace add <owner>/claude-factory`.

Projects created by `new-project` also declare the marketplace and enable the plugin in their
own `.claude/settings.json`, so opening the project prompts to install it if it's missing.

## Use

```
/java-pipeline:new-project customer-service com.example.customers                 # skeleton
/java-pipeline:new-project ledger-demo com.example.ledger --template payments-example
cd ~/dev/projects/customer-service && claude
/java-pipeline:add-postgres                     # optional: Postgres, Flyway, embedded-Postgres tests
/java-pipeline:add-resource-server              # optional: OAuth2/JWT auth (AUTH_ISSUER_URI), test tokens
/java-pipeline:intake Customers can look up their own profile by id       # idea → spec with open questions
/java-pipeline:new-feature Add GET /customers/{id}. Write the spec first.
```

Unattended, from a service repo on GitHub (ADRs 0018, 0019, 0026): the label `factory:spec` on an issue turns its
idea into a spec pull request; merging that pull request with the spec approved starts the build, which ends in a
pull request with the code. The label `factory:build` does the same for an issue that names a spec you wrote
([ONBOARDING.md](docs/ONBOARDING.md), step 7).

Agents are available as `java-pipeline:architect-reviewer`, `java-pipeline:test-writer` and
`java-pipeline:code-reviewer`. Hooks: PostToolUse formats edited Java files with Spotless;
Stop runs `./mvnw verify` when Java/POM files changed and blocks finishing while it's red
(gives up after 3 attempts). Both hooks do nothing outside Maven projects.

For a web UI: `claude plugin install web-pipeline@claude-factory`, then `/web-pipeline:new-project customer-portal`
(needs Node and npm), `/web-pipeline:intake <idea>` and `/web-pipeline:new-feature <spec>`. Its agents add an
`accessibility-reviewer`; its hooks format with Prettier and gate on `npm run verify`, only in projects whose
`package.json` has a `verify` script. Its agents carry no domain rules: the project's `CLAUDE.md` and ADRs do.

## Shared build: factory-parent

Services inherit `io.github.nabiabdallah.factory:factory-parent`, published to GitHub Packages in
this repo (see `docs/factory-adr/0003-shared-parent-pom-on-github-packages.md`).

Machine setup (read token, sandbox domains) and the per-repo secrets: [ONBOARDING.md](docs/ONBOARDING.md), steps 2 and 5.

**Release a new parent:** see [Releases](#releases).

## Images and Kubernetes

Services build their image with Jib (configured in `factory-parent` 1.2.0+: distroless, non-root) and CI
pushes `ghcr.io/nabiabdallah/<service>:<sha>` and `:main` on pushes to `main`. Each service has a Kustomize
base in `deploy/k8s/`. Factory CI validates the templates' manifests with kubeconform and builds the
skeleton image with `jib:buildTar` (ADR 0007).

## Supply chain

`factory-parent` 1.3.0+ pins the base image to a digest; Spring Boot writes the SBOM
(`META-INF/sbom/application.cdx.json`). Template CI scans
every image with Trivy (fails on fixable HIGH/CRITICAL) and, on `main`, signs the pushed digest with cosign
(keyless) and attests the SBOM. Actions are pinned to commit SHAs. `ci/check-supply-chain.sh` enforces all of it
in factory CI; `base-image.yml` opens a weekly PR when distroless publishes a new digest (ADR 0009). Turn on
**Settings → Actions → General → Allow GitHub Actions to create and approve pull requests** for that PR.

## Dependency updates (Dependabot)

Every repo has `.github/dependabot.yml` (the templates carry it to new services): weekly PRs, minor/patch
grouped, majors separate, all through normal CI (ADR 0005). Each repo needs the **Dependabot** secret
`FACTORY_PACKAGES_TOKEN` as well as the Actions one ([ONBOARDING.md](docs/ONBOARDING.md), step 5).

Spring Boot or plugin bump: Dependabot PR on `factory-parent` → merge → tag a new parent → Dependabot
opens a parent-version PR in every service.

`factory-parent` 2.0.0 is Spring Boot 4.1. Moving a service from 1.x is a code change. The checklist is in
`docs/factory-adr/0010-spring-boot-4-migration.md`.

`factory-parent` 2.1.0 adds build rules (`docs/factory-adr/0013-build-hygiene-enforcer-coverage.md`): Maven
Enforcer at `validate` (Java 21+, Maven 3.9+, pinned plugins, no SNAPSHOT or banned dependencies, no dependency
compiled for Java 22+) and a JaCoCo coverage floor at `verify` (80% lines, 70% branches; a service may raise it,
not lower it). A service that misses either fails on the upgrade PR: add tests or drop the dependency.

## Releases

Every component uses semver tags and a Keep a Changelog file; `ci/check-release-notes.sh` fails any PR whose
version and newest changelog section disagree (ADR 0015). Tags are never moved or reused.

- **java-pipeline:** bump `version` in `plugins/java-pipeline/.claude-plugin/plugin.json` and add its section to
  `plugins/java-pipeline/CHANGELOG.md` (with an **Upgrading** note if projects must act) in the PR. After the
  merge, `release-tag.yml` creates the tag `java-pipeline-vX.Y.Z` on the merge commit (ADR 0026);
  `release-plugin.yml` checks the tag and creates the GitHub Release from the changelog section. New projects pin the tag (`ref` in their
  `.claude/settings.json`); existing ones move by bumping it. With the local directory marketplace, edits take
  effect at the next session or `/reload-plugins`.
- **web-pipeline:** the same, with `plugins/web-pipeline/` and the tag `web-pipeline-vX.Y.Z`.
- **factory-parent:** bump `<version>` in `parents/factory-parent/pom.xml`, update the templates'
  `<parent><version>`, add the section to `parents/factory-parent/CHANGELOG.md`. After the merge,
  `release-tag.yml` creates the tag `factory-parent-vX.Y.Z`; `publish-parent.yml` checks the tag and the changelog
  and deploys to GitHub Packages; Dependabot then opens upgrade PRs in services.

## Repo guardrails

The factory and its services are public repositories, because rulesets and secret scanning are free only there
(ADR 0016). `ci/protect-repo.sh <owner/repo> <factory|service>` applies the guardrails with your admin `gh` login,
idempotently: `main` changes only through a PR with the required checks green and the branch up to date (0
approvals; admins may bypass only through a PR); release tags can't be moved or deleted (factory); secret
scanning with push protection, Dependabot alerts and security updates, private vulnerability reporting, CodeQL;
fork-PR workflows wait for approval; the workflow token is read-only. `--dry-run` prints the requests;
`ci/test-protect-repo.sh` checks them in factory CI. Report vulnerabilities as described in
[SECURITY.md](SECURITY.md). Commit with your GitHub noreply address.

## Develop

```bash
claude plugin validate ~/dev/factory/claude-factory             # marketplace + plugin
claude plugin validate ~/dev/factory/claude-factory/plugins/java-pipeline
claude --plugin-dir ~/dev/factory/claude-factory/plugins/java-pipeline   # try without installing
```

Record factory-level decisions in `docs/factory-adr/`.

## License

Copyright © 2026 Noel Abi Abdallah. All rights reserved. The code is public so it can be read, not reused
(ADR 0016). Beyond what GitHub's terms allow, such as viewing it and forking it on GitHub, don't use, copy, modify or
distribute it without my written permission. To ask, open an issue. Third-party files keep their own licenses.
