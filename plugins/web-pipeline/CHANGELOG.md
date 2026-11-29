# Changelog

All notable changes to the web-pipeline plugin. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
versions follow [Semantic Versioning](https://semver.org/). Each release is tagged `web-pipeline-vX.Y.Z` (factory
ADR 0015).

## [0.1.0] - 2026-11-29

First release (factory ADR 0035, step F2).

- Agents: `architect-reviewer`, `test-writer`, `code-reviewer`, and `accessibility-reviewer` (WCAG 2.2 AA). They
  carry no domain rules: a project's own `CLAUDE.md` and ADRs supply those.
- Skills: `intake` (UI spec template with screens and their loading, empty, error and filled states),
  `new-feature`, `write-adr`, `new-project`.
- Hooks: Prettier on edited files; a Stop gate running `npm run verify`, at most three attempts.
- Template `skeleton` gains `.claude/settings.json` (plugin pinned by `new-project`), `template.properties` and
  `docs/specs/_template.md`.
