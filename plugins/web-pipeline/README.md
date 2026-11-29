# web-pipeline

Claude Code plugin for single-page web apps (React, TypeScript, Vite, Tailwind CSS; factory ADR 0035). It runs a
gated pipeline: spec → plan → architect review → failing tests → implementation → `npm run verify` → code and
accessibility review.

Install from the claude-factory marketplace:

    /plugin install web-pipeline@claude-factory

- Skills: `/web-pipeline:intake <idea>` (idea → spec with screens, states and open questions),
  `/web-pipeline:new-feature`, `/web-pipeline:write-adr`, `/web-pipeline:new-project <name> [--template <name>]`
- Agents: `web-pipeline:architect-reviewer`, `web-pipeline:test-writer`, `web-pipeline:code-reviewer`,
  `web-pipeline:accessibility-reviewer`. They carry the web stack's rules only (layering, states, browser
  security, accessibility); rules about a product's domain come from that project's `CLAUDE.md` and ADRs (factory
  ADR 0035, amendment of 2026-11-29)
- Hooks: PostToolUse Prettier format of edited files; Stop gate running `npm run verify`. Both act only in a
  project whose `package.json` has a `verify` script
- Templates: `templates/skeleton` (default), copied by `new-project`: app shell, routing, error boundary, API client
  layer, one example screen; architecture rules (dependency-cruiser), ESLint strict with jsx-a11y, coverage floor
  80/70 (raise-only), bundle budget, unprivileged nginx image, CI. Add one by creating a directory with a
  `template.properties`
- New projects pin the plugin to the release that created them (`web-pipeline-vX.Y.Z`, factory ADR 0015)
- Deploy (0.2.0+, step F3): nginx as uid 101 with a read-only root filesystem, a strict same-origin
  Content-Security-Policy and security headers on every answer (`security-headers.conf`), staging and prod
  overlays with no egress, the deploy gate (`check-deploy.sh`), promotions (`promote.yml`) and rollout reports
  (`post-deploy.yml`) shared with java-pipeline, and a signed amd64 + arm64 image with an SBOM on every push to
  `main`

Not yet: the generated API client (F4), the OIDC login skill (F5), and the unattended `factory:spec` /
`factory:build` runs in web projects (F6).

Requires `jq`, `git`, and Node with `npm` (the version in the template's `.nvmrc`).
