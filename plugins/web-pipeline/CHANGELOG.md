# Changelog

All notable changes to the web-pipeline plugin. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
versions follow [Semantic Versioning](https://semver.org/). Each release is tagged `web-pipeline-vX.Y.Z` (factory
ADR 0015).

## [0.3.4] - 2026-12-30

- Fixed: an unattended build could end with "the agent committed nothing" while a subagent was still working. Claude
  Code stops background subagents 10 minutes after the main agent's last turn and drops their work; post-studio's
  first build lost its test-writer that way. The runner now waits up to an hour
  (`CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS`); the job's 120-minute timeout still applies.

**Upgrading:** copy `.github/scripts/factory-run.sh` from the template; set `ref` to `web-pipeline-v0.3.4`.

## [0.3.3] - 2026-12-29

- Security: a build run refuses to publish anything shaped like a secret (claude-factory ADR 0040). The gate scans
  the lines the change adds (binary files too), the file names, the commit messages and authors, and the report;
  if the scan can't run, the run is refused. It looks for Anthropic keys,
  GitHub tokens, private keys, AWS access keys, and the exact values of the credentials the job holds. On a finding
  nothing is pushed or posted, and the failure names the kind and the place, never the value. The agent runs with
  the Claude credential in reach, on issue text, so a prompt injection could have had it committed. Nothing is
  known to have leaked.

**Upgrading:** copy `.github/scripts/factory-run.sh` from the template; set `ref` to `web-pipeline-v0.3.3`.

## [0.3.2] - 2026-12-11

- Fixed: CI signs the image and attests its SBOM up to five times over about 8 minutes. Sigstore's public log fails
  now and then (HTTP 500), and cosign gave up after two quick tries, failing the image job. The image job's
  timeout goes from 20 to 30 minutes.

**Upgrading:** copy the step "Sign the pushed index and its images, and attest the SBOM" and the image job's
`timeout-minutes` from the template's `.github/workflows/ci.yml`.

## [0.3.1] - 2026-12-11

- Changed: an unattended run may delete a test together with the code it tests (`Foo.test.tsx` with `Foo.tsx`,
  `FooTest.java` with `Foo.java`); the pull request lists those tests. A test deleted alone is still refused
  (factory ADR 0018, amendment of 2026-12-11).

**Upgrading:** copy `.github/scripts/factory-run.sh` from the template and set `ref` to `web-pipeline-v0.3.1`.

## [0.3.0] - 2026-12-11

Unattended runs (factory ADR 0035, the build half of step F6), for market-rates' UI.

- Template: `.github/workflows/factory-feature.yml`, `factory-chain.yml` and `.github/scripts/factory-run.sh`, the
  same files as java-pipeline's templates: label an issue `factory:spec` to draft a spec, merge it approved and
  the build starts; the run ends in a pull request. Node comes from `.nvmrc`.
- Template: `.github/factory.conf` tells the runner how: `npm ci`, then `npm run verify`. Owner-only files: `.nvmrc`,
  `.npmrc`, the architecture, lint and TypeScript configs, `vite.config.ts` (the coverage floor), the bundle
  budget, `Dockerfile`, `nginx.conf`, `security-headers.conf`. A run may not delete a test, redefine a build script
  in `package.json` or add `--passWithNoTests`.
- Not yet: risk tiers and the independent reviewer (`risk-tier.yml`, `factory-review.yml`): every pull request
  waits for the owner.

**Upgrading:** projects made from 0.2.0 copy the four files above from the template, then set `ref` to
`web-pipeline-v0.3.0`.

## [0.2.0] - 2026-11-29

Deploy (factory ADR 0035, step F3).

- Template: `security-headers.conf` sends a Content-Security-Policy (`default-src 'self'`, no inline code, no
  framing), `nosniff`, a referrer policy, COOP/CORP and a permissions policy on every answer, including 404s and the
  probe. `/healthz` for Kubernetes. `scripts/check-bundle.mjs` fails the build on inline code in `index.html`.
- Template: `deploy/k8s` base and staging/prod overlays: read-only root filesystem, uid 101, no capabilities,
  `/tmp` and `/var/cache/nginx` as emptyDirs, a NetworkPolicy with ingress from the ingress namespaces only and no
  egress, a PodDisruptionBudget.
- Template CI: the image of each platform is scanned; the `manifests` check runs the deploy gate; on `main`, the
  image is pushed for amd64 and arm64, signed keylessly and its SBOM (npm's, runtime dependencies) attested.
  `check-deploy.sh`, `deploy.sh`, `ci-tools.sh`, `promote.yml` and `post-deploy.yml` are java-pipeline's, unchanged.
- Agents: the architect and code reviewers check that a change works under the Content-Security-Policy.

**Upgrading:** for a project created from 0.1.0, copy `security-headers.conf`, `nginx.conf`, `Dockerfile`,
`.dockerignore`, `.prettierignore`, `scripts/check-bundle.mjs`, `deploy/`, `.github/scripts/` and
`.github/workflows/{ci,promote,post-deploy}.yml` from `templates/skeleton`, replace `app-skeleton` with the
project's name, and set `ref` to `web-pipeline-v0.2.0`. Add `manifests` to the required checks.

## [0.1.0] - 2026-11-29

First release (factory ADR 0035, step F2).

- Agents: `architect-reviewer`, `test-writer`, `code-reviewer`, and `accessibility-reviewer` (WCAG 2.2 AA). They
  carry no domain rules: a project's own `CLAUDE.md` and ADRs supply those.
- Skills: `intake` (UI spec template with screens and their loading, empty, error and filled states),
  `new-feature`, `write-adr`, `new-project`.
- Hooks: Prettier on edited files; a Stop gate running `npm run verify`, at most three attempts.
- Template `skeleton` gains `.claude/settings.json` (plugin pinned by `new-project`), `template.properties` and
  `docs/specs/_template.md`.
