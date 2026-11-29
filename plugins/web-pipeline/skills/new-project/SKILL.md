---
name: new-project
argument-hint: <project-name> [--template <name>]
description: Create a new React + TypeScript + Vite single-page app in ~/dev/projects from a web-pipeline template. Names the project everywhere, git init, npm ci, npm run verify, first commit. Use when the user asks to start, create or scaffold a new web UI, frontend or single-page app.
disable-model-invocation: true
---

# New project

Arguments: $ARGUMENTS

1. Parse the arguments: a kebab-case project name (e.g. `customer-portal`) and optionally `--template <name>`.
   If the name is missing or malformed, ask the user; do not guess.
2. Templates (list them with the script's `--list` if the user asks which exist):
   - `skeleton` (default): app shell with routing, error boundary, not-found page, API client layer, one example
     screen with tests and an axe check; architecture rules, coverage floor, bundle budget, image, CI.
3. Run the scaffolding script exactly once:

   ```bash
   "${CLAUDE_PLUGIN_ROOT}/skills/new-project/scripts/new-project.sh" [--template <name>] <project-name>
   ```

   It copies `${CLAUDE_PLUGIN_ROOT}/templates/<name>` to `~/dev/projects/<project-name>` (without
   `node_modules`, `dist` or `coverage`), names the project after `<project-name>` (`package.json`, the lockfile,
   the page title, `CLAUDE.md`), pins the plugin to the release that created it, runs `git init`, `npm ci` and
   `npm run verify`, and makes the first commit. It refuses to overwrite an existing directory. It needs Node (the
   version in the template's `.nvmrc`) and `npm` on the PATH.
4. If the script fails, report its error output verbatim. Do not patch the template, loosen a rule in
   `.dependency-cruiser.cjs` or `eslint.config.js`, lower the coverage floor, or delete tests to get it green.
5. On success, report the path, the template, the commit hash, and the next step:
   `cd ~/dev/projects/<project-name> && claude`, then `/web-pipeline:intake ...` or `/web-pipeline:new-feature ...`.
