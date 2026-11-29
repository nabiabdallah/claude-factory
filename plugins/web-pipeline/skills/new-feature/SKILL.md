---
name: new-feature
argument-hint: <feature description>
description: Run the full spec → plan → review → TDD → verify → review pipeline for a new screen or feature in a web UI project (React + TypeScript + Vite). Use when the user asks to build or add a screen, page, form, component or backend call to the UI.
---

# New feature pipeline

Feature request: $ARGUMENTS

Follow these stages in order. Do not skip a stage; stop and ask the user if one can't be completed.

## Headless runs
When `FACTORY_HEADLESS=1` (an unattended run started by `.github/workflows/factory-feature.yml`, factory ADR 0018)
nobody can answer a question or approve anything. The stages below still apply, with these changes:
- **Spec:** the request names it. It is already approved; never draft, edit or reinterpret a spec. If it is
  unclear, contradicts itself or the code, or can't be met, stop: write what is missing to the report file and
  end without committing. The run then fails and the owner fixes the spec.
- **Plan:** don't wait for approval. Resubmit to the architect-reviewer at most twice; if the verdict is still
  REJECT, stop the same way. The final plan and verdict go in the report.
- **Hand-off:** commit on the branch you are on (the runner created it). Don't push, don't open a PR, don't
  switch branches. Leave no uncommitted or untracked files. Write the stage 7 report as Markdown to the path in
  `$FACTORY_REPORT`: it becomes the pull request description.
- **Off limits:** `.github/`, `.claude/`, `CLAUDE.md`, `docs/specs/`, `.dependency-cruiser.cjs`,
  `eslint.config.js`, `tsconfig.json`, `.prettierrc.json`, `.prettierignore`, `.npmrc`, `.nvmrc`, `.gitignore`,
  `scripts/check-bundle.mjs`, `Dockerfile`, `nginx.conf`, `security-headers.conf`, `deploy/`, and anything in `vite.config.ts` or
  `package.json` that loosens a build rule (coverage thresholds, the `verify` script and the stages it runs). The
  runner refuses the whole run if one changes. If the feature truly needs such a change, say so in the report
  instead of making it.
- The runner runs `npm ci` and `npm run verify` itself after you finish; a red build fails the run whatever you
  reported.

## 1. Spec
- Find the spec in `docs/specs/`. If none exists, draft one with the `web-pipeline:intake` skill (it fills
  `docs/specs/_template.md` and lists open questions), and STOP for the user's approval before planning.
- The spec must have numbered acceptance criteria and its screens' states. If it doesn't, ask.

## 2. Plan
- Write a short plan: files per folder (`src/api/`, `src/components/`, `src/features/<name>/`, routes in
  `src/app/`), the backend calls and their response handling, the state of each screen and where it lives, new
  dependencies (with reason and bundle cost), and the test list mapped to acceptance criteria.
- Delegate the plan to the `web-pipeline:architect-reviewer` agent.
- Address every BLOCKING item. If the verdict is REJECT, revise and resubmit.
- Show the user the final plan and the verdict. Wait for approval if anything non-trivial changed.

## 3. Red
- Delegate to the `web-pipeline:test-writer` agent with the spec path and the approved plan.
- Confirm the new tests fail for the expected reason.

## 4. Green
- Implement the smallest code that makes the tests pass, from the edge in: `src/api/` (calls and response
  checks) → shared components → the feature's screens → routes in `src/app/`.
- Run `npm test` after each step.

## 5. Verify
- Run `npm run verify` (typecheck, lint with zero warnings, architecture rules, tests with coverage, build,
  bundle budget). Fix the cause of any failure; never loosen a rule, lower the coverage floor, raise the bundle
  budget, add `eslint-disable` or `@ts-ignore`, or delete a test to go green.
- Run it yourself even though the Stop hook also does: the hook only acts on the project the session was
  started in.
- **Mutation-check what protects people** (an error state, a refused-access path, input validation, an abort on
  unmount, a disabled double submit): for each one, temporarily remove it in production code, run the matching
  tests, and confirm at least one fails; then restore the code and confirm it is byte-identical to before (keep a
  backup). If a mutation survives, the tests are missing something: add or fix a test (not production code)
  until it is caught.

## 6. Review
- Delegate to the `web-pipeline:code-reviewer` and the `web-pipeline:accessibility-reviewer` agents (they are
  independent; run them side by side). Fix every MUST FIX item from both, then re-run `npm run verify`.

## 7. Hand-off
- Commit on a feature branch with a message referencing the spec. Stage files by path
  (`git add src/... docs/...`); never `git add -A` or `git add .` — inside the sandbox those
  pick up `/dev/null` placeholders under `.claude/` and fail.
- Report to the user: what was built, acceptance criteria → tests mapping, mutation checks and their results,
  reviewer findings you fixed (code and accessibility), anything deferred, and whether an ADR was written. Put the
  same in the PR description.
