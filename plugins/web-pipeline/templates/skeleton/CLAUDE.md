# app-skeleton

A single-page web UI: React, TypeScript and Vite, styled with Tailwind CSS. Built by the claude-factory
`web-pipeline` (factory ADR 0035).

## Commands

- `npm ci`: install exactly what `package-lock.json` says. Never `npm install` in CI.
- `npm run dev`: local server; `/api` goes to the service on `localhost:8080`.
- `npm run verify`: typecheck, lint (zero warnings), architecture rules, tests with coverage, build, bundle
  budget. Run it before calling anything done, and report the real result.

## Architecture

The rules are in `.dependency-cruiser.cjs` and `eslint.config.js`, and they fail the build. Never loosen a rule or
delete a test to get green; if a rule blocks you, stop and explain.

- `src/api/`: the only code that talks to the backend. Nothing else calls `fetch`.
- `src/components/`: shared, presentational components. They know nothing of the API, features or shell.
- `src/features/<name>/`: one folder per feature. A feature never imports another feature.
- `src/app/`: the shell (layout, routes, error boundary). Nothing imports it except `src/main.tsx`.

## Rules

- Tests first: write or update the failing test, then the code. Every screen has a test for its states (loading,
  empty, error, filled) and an axe check.
- The coverage floor (80% lines, 70% branches, in `vite.config.ts`) is raise-only.
- The bundle budget in `scripts/check-bundle.mjs` is raised only in a reviewed change that says why.
- Exact versions only (`.npmrc` has `save-exact`). Don't add a dependency without saying why.
- Never put secrets, tokens or personal data in the code, the bundle or the logs. Show a problem's `title` to
  people, never the whole document.
- Decisions go in `docs/adr/`, specs in `docs/specs/`.

## Deploy

- The image is nginx serving `dist/` as uid 101 on port 8080 (`Dockerfile`, `nginx.conf`). On every push to `main`, CI
  pushes it for amd64 and arm64, signed, with an SBOM, tagged with the commit.
- `deploy/k8s/overlays/{staging,prod}` pin the image to a commit on `main` (`newTag`). `promote.yml` opens the pull
  request that changes it; the `manifests` check (`.github/scripts/check-deploy.sh`) judges it; the cluster pulls
  the merge, and `post-deploy.yml` reports the rollout.
- Every answer carries the headers in `security-headers.conf`, including a Content-Security-Policy that allows
  this origin only. So: no inline scripts or styles, no `eval`, and the API is called on the same origin (`/api`,
  routed by the ingress). A new origin is a reviewed change to that file with an ADR, never a workaround in code.
- The pods make no outbound connections (the NetworkPolicy denies all egress) and hold no secrets: nothing secret
  belongs in a static bundle.

## Pipeline

- `/web-pipeline:intake <idea>` drafts a spec from `docs/specs/_template.md`; `/web-pipeline:new-feature <spec>`
  builds an approved one: plan, architect review, failing tests, code, `npm run verify`, code and accessibility
  review.
- Unattended: label an issue `factory:spec` (or `factory:build` with an approved spec) and
  `.github/workflows/factory-feature.yml` runs the same skills; `.github/factory.conf` says how this project is
  built and which files only the owner changes.
- The agents know the web stack, not this product. Rules about the product's domain (what data is sensitive, who
  may see what, business rules the screens must respect) go in this file or an ADR; the agents apply what is
  written here and invent none.

## Product rules

- (none yet)
