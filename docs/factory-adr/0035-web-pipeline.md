# 0035. A second pipeline for web frontends, and one runner for every pipeline

- Status: Accepted
- Date: 2026-11-15
- Deciders: Noel Abi Abdallah
- Amends: [ADR 0029](0029-scope-freeze-and-definition-of-done.md) (when the frontend pipeline may start)

## Context
The factory builds Java backends only. A product also needs a UI, and ADR 0029 noted that one would be built
outside the factory or wait. `docs/plans/frontend-pipeline.md` (proposed 2026-11-11) laid out a second plugin with
seven choices for the owner. ADR 0029's amendment allowed building it during the week of unattended maintenance.
That week has not started: the cluster's VM is waiting for capacity at Oracle, which is waiting, not work.

## Decision
The owner approved the plan with all seven recommendations on 2026-11-15, and said to start now.
- **A plugin `web-pipeline`** in the same marketplace, shaped like `java-pipeline`: spec, plan, review, failing
  tests, code, verify, review, pull request; the same guardrails and the same unattended runs.
- **The seven choices:** React + TypeScript + Vite, a single-page app; a UI lives in its own repository;
  it ships as a container (unprivileged nginx serving static files) on the same cluster; Tailwind CSS with
  shadcn/ui components copied into the repository; login by OIDC authorization code + PKCE, added by a skill;
  the UI generates a typed client from the service's OpenAPI document and fails the build on drift; end-to-end
  tests with Playwright against a mocked API. npm with a committed lockfile; Node LTS pinned.
- **One runner for every pipeline (step F0).** `factory-run.sh` stays one file, identical in every template of
  every plugin. What differs per project is in `.github/factory.conf`: the plugin, the verify command, the
  project's protected files, where its tests are, and its build file with what may not be added to it. The
  runner reads the file as committed on the base commit, never from the agent's tree, and `.github/` is
  protected in every project, so a run can't choose its own gate. Values are data: the verify command is run as
  arguments, not through a shell. Without the file a project is a Java service, as before.
- **Timing (amends ADR 0029):** the frontend pipeline may be built while C1 waits for its VM, not only during the
  maintenance week. The rest of that amendment stands: it is a separate plugin, and nothing in it changes
  market-rates or the maintenance setup.
- **Steps F0 to F6** are in the roadmap, outside the unattended queue. F2 (the agents) waits for the owner's
  word on its order with A5 (domain rules out of the agents), which the plan recommends first and ADR 0029 defers.

- **Dependency audit (amendment, 2026-11-17, owner's choice):** `npm audit --omit=dev --audit-level=high` is the
  gate, so only advisories in the runtime dependencies (what ships in the bundle) fail the build. The full audit
  still runs on every build and reports dev-tool advisories as a warning. Why: F1's first full run met
  GHSA-fc5q-39xc-vjpf (picomatch ReDoS). It affects every picomatch version, and through it vite, vitest,
  typescript-eslint and dependency-cruiser, with no fixed release. Gating on it would block every web project
  until upstream ships a fix, for a flaw in build tools that never reach the browser. This matches the Java side,
  where Trivy gates on the image, not on Maven plugins. Rejected: an allowlist with expiry (npm has none built in;
  it needs a script or a new dependency), and keeping the full gate and waiting.

- **Base image packages (amendment, 2026-11-17, owner's choice):** the web image runs `apk upgrade` at build time
  on top of the pinned `nginx-unprivileged` base, then drops back to uid 101. F1's first scan found 13 Alpine CVEs
  (1 critical, brotli) that were already fixed in Alpine, but the newest stable base (1.30.6, built 2026-10-19)
  still had them. The trade-off: two builds of one commit may differ in OS packages; the scan after every build
  (and, from F3, the signature) records what ships. Rejected: ignoring the CVEs with an expiry until upstream
  rebuilds, and a self-built base (left to F3).

- **Official nginx base (amendment, 2026-11-29, owner's choice):** the web image is built on the official
  `nginx:<stable>-alpine` image, pinned by digest, and made unprivileged in the Dockerfile: no `user` directive,
  the pid file in `/tmp`, `/var/cache/nginx` owned by uid 101, `USER 101`. It still listens on 8080 and runs as
  101. The reason: nginx published fixes for 7 CVEs (4 critical) in 1.30.7 and 1.31.9, and `nginx-unprivileged`
  had shipped neither by 2026-11-29, while the official image was at 1.30.8. Its nginx comes from nginx.org's
  package repository, so `apk upgrade` can't fix that, and the scan blocked every factory PR. Dependabot's
  `docker` ecosystem now updates the tag and digest weekly, so a stale base becomes a PR, not a red CI. Rejected:
  ignoring the CVEs with an expiry until `nginx-unprivileged` catches up (rejected on 2026-11-17 as well), and
  leaving CI red until then.

- **F2 before A5 (amendment, 2026-11-29, owner's choice):** the plugin's agents, skills and hooks are built now,
  and A5 (domain rules out of the agents) stays deferred under ADR 0029. The plan's worry was that the web agents
  would copy java-pipeline's banking checks or diverge from them. They do neither: the web agents carry only the
  web stack's rules (layering, screen states, browser security, accessibility, build rules), and each says that
  rules about the product's domain come from the project's `CLAUDE.md` and ADRs. The template's `CLAUDE.md` has a
  "Product rules" section for them. So A5, when it comes, changes java-pipeline only; the web agents already
  follow the shape it aims for. Also in F2: a fourth agent, `accessibility-reviewer`, runs beside the
  code-reviewer in `new-feature`; the hooks act only in a project whose `package.json` has a `verify` script, so
  both plugins can be enabled in one session; `new-project` pins `web-pipeline-vX.Y.Z` like the Java one, and
  the release tooling, the tag rulesets in `ci/protect-repo.sh` and `release-plugin.yml` know the new component.
  Not in F2: `factory-run.sh`, `factory-feature.yml` and `.github/factory.conf` in the web template. The
  unattended runs need Node in the gate job, and F6 adds them with the run that proves them.
  Rejected: A5 first (it is deferred, and nothing in the web agents depends on it), and copying the Java agents
  with the banking checks removed (they would still be written for a backend).

- **Deploy (amendment, 2026-11-29, step F3):** a web project deploys the way a Java service does (ADRs 0012,
  0034): staging and prod overlays pinned to a commit on `main`, the same `check-deploy.sh`, `deploy.sh`,
  `promote.yml`, `post-deploy.yml` and `ci-tools.sh`, byte for byte (`ci/check-supply-chain.sh` compares them), so
  one fix reaches both pipelines. With no migrations, every promotion is a rolling update. What is the UI's own:
  - **Content-Security-Policy, strict:** `default-src 'self'`, no inline code, no `eval`, no framing
    (`frame-ancestors 'none'`), `connect-src 'self'`: the browser calls the API on the same origin, which the
    ingress routes to the service. Sent with the other security headers from one file, `security-headers.conf`,
    included in every location (nginx drops server-level headers in a location that sets its own), so 404s and the
    probe carry them too. The build fails on inline code in `index.html`. A new origin (the identity provider of
    F5, a CDN) is a reviewed change to that file with an ADR. HSTS is left to the ingress, which terminates TLS.
  - **Pods:** uid 101, read-only root filesystem with emptyDirs for `/tmp` and `/var/cache/nginx`, no
    capabilities, probes on `/healthz`, and a NetworkPolicy that denies all egress, DNS included: the pods serve
    files and call nothing.
  - **Image:** built with Docker Buildx, amd64 and arm64 (QEMU for the arm64 `RUN` step), scanned per platform on
    every run, pushed on `main` as one index, signed keylessly with the SBOM from `npm sbom --omit=dev` attested.
    Two new actions, `docker/setup-qemu-action` and `docker/setup-buildx-action`, pinned by SHA: Buildx is the
    only way to build one multi-platform image from a Dockerfile, and the runner has no arm64 emulation without
    QEMU. Provenance attestations are off (`--provenance=false`), as Jib's images carry none either; the cosign
    signature and SBOM are the record.
  Rejected: a nonce-based CSP (needs a server that rewrites each answer; a static bundle has no inline code to
  allow), a CSP `<meta>` tag in `index.html` (can't set `frame-ancestors`, and doesn't cover other answers), and
  arm64 runners (not available to private repositories on every plan).

## Alternatives considered
The plan lists one per choice (Next.js or Vue; a monorepo; a static host; MUI; a backend-for-frontend; hand-written
fetch calls; end-to-end tests against the real service). For the runner:
- **A second runner script for web projects:** two copies of the gate to keep equally strict; a fix to one is
  forgotten in the other.
- **Environment variables in the workflow instead of a file:** the workflow is per template already, but the gate
  job would then take its rules from a file the same pull request can't change either way; a file read from the
  base commit is the one place both the workflow and a person look.

## Consequences
- Positive: the web templates get the unattended runs, the gate and the two-job isolation without new code paths.
- Positive: existing services need nothing: no `factory.conf` means the Java values.
- Negative: two pipelines double the release and upgrade work until template drift is automated (ADR 0032).
- Negative: the scope freeze of ADR 0029 is loosened a second time; C1's acceptance still comes first when the
  VM exists.

## Amendment (2026-12-10)
Amended by [ADR 0037](0037-apps-first-and-lighter-process.md): F4–F6 leave the roadmap until an application needs them; F0–F3 are built.

## Amendment (2026-12-11): unattended runs in the web template
market-rates needs a UI (owner, 2026-12-11), so the build half of F6 comes back under ADR 0037. The web skeleton
gets `factory-feature.yml`, `factory-chain.yml` and `factory-run.sh`, byte for byte the Java templates' files
(`ci/check-supply-chain.sh` compares them), and a `.github/factory.conf`.
- **One workflow, both stacks:** `factory-feature.yml` sets up Java where there is a `pom.xml` and Node from
  `.nvmrc` where there is one.
- **`prepare`, a new `factory.conf` key:** a command run before the agent and before the gate's build, never in
  the publish job. The web template's is `npm ci --no-audit --no-fund`; Java has none. It runs the agent's
  lockfile in the gate job, which holds no token that can write, as the build already does.
- **What a UI run may not change:** `.nvmrc`, `.npmrc`, the architecture, lint and TypeScript configs,
  `vite.config.ts` (the coverage floor), the bundle budget, `Dockerfile`, `nginx.conf`, `security-headers.conf`;
  no test deleted; no line in `package.json` that redefines a build script or adds `--passWithNoTests`. The
  lockfile and dependencies stay open: features need them, and the gate's `npm audit` in CI judges them.
- **Not yet:** risk tiers and the independent reviewer (ADR 0033) stay Java-only. `risk-tier.sh` is written for
  Maven and java-pipeline's reviewer; every UI pull request waits for the owner until an app needs more.
- F6's acceptance is market-rates-web's first `factory:spec` → `factory:build` run ending in a merged PR.
