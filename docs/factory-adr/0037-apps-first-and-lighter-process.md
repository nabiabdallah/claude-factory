# 0037. Apps first, and a lighter process

- Status: Accepted
- Date: 2026-12-10
- Deciders: Noel Abi Abdallah
- Amends: [ADR 0017](0017-autonomous-mode.md) (plans for work outside the queue),
  [ADR 0029](0029-scope-freeze-and-definition-of-done.md) (what comes after done),
  [ADR 0035](0035-web-pipeline.md) (F4–F6)

## Context
Five and a half weeks in (first commit 2026-11-02), the factory has 36 ADRs, 13 workflows, 21 CI scripts and
about 10.6k lines of shell and YAML, and it has built one real application (market-rates, two specs). A review on
2026-12-10 found the work slow for reasons that aren't the agents:
- **The critical path waited on the owner, unflagged.** C1 step 3 (create the VM) has waited since 2026-11-15;
  the first attempt on 2026-12-01 needs redoing and Oracle's EU region is short of capacity. Meanwhile the work
  went sideways: about 90 commits from 2 to 17 November, then mostly the frontend pipeline (F2, F3) and
  dependency updates, none of which moves the definition of done.
- **Machinery ahead of use.** Risk tiers, auto-merge, the chain, the ledger and the inbox exist; the ledger holds
  one unattended run.
- **Ceremony per step.** Plan file, the owner's OK, ADR, roadmap update, PR, CI, merge, tag, one step per session.
  About a third of all commits are docs, ADRs or the roadmap; the roadmap had grown past 200 lines.
- **Defects show only in real use** (0.19.1, 0.19.2, 0.20.1, 0.22.1): more factory work without applications
  doesn't find them.

## Decision
The owner approved these on 2026-12-10.
- **Apps first.** After C1's acceptance the factory gets no planned feature work. A factory change is made when a
  real application hits a gap (as ADR 0033 was) or a defect blocks one; the PR names the application and the gap.
- **The queue shrinks.** A4, A5, A6 and F4–F6 leave the roadmap (F0–F3 are built). Their ADRs and `docs/plans/frontend-pipeline.md`
  stay as the record, to be picked up when an application needs them. One exception is expected: a light A5
  (banking checks moved into a project profile) before the factory builds a second, non-finance domain.
- **New applications start from issues, not sessions:** `new-service.yml`, then an issue labelled `factory:spec`,
  the owner approves the spec, then `factory:build`. The owner reviews specs and `risk:high` PRs.
- **ADRs only for decisions that change the architecture, the guardrails (the never list, rulesets, the tier
  classifier, the App's permissions, secrets), or a public contract of the templates or the plugin.** Version
  bumps, fixes, dependency updates and docs go in the PR description and the changelogs.
- **No plan files for routine work.** The plan is the PR description, and the owner's merge is the approval. A plan
  file in `docs/plans/` and the owner's OK before code are kept for: a new plugin or template, the cluster,
  anything touching the guardrails, and anything on the never list.
- **The roadmap is a short status page**: goal, what blocks it, what's next, active applications. History lives in
  the ADRs, the changelogs and git. A session updates it only when that status changes.
- **Not one step per session.** A session may carry several related changes, as small focused PRs.
- **Standing yes for mechanical merges.** A session may merge, on green required checks, without asking each time:
  Dependabot minor and patch PRs, docs-only and roadmap-only PRs, and version bumps whose content already merged.
  It reports what it merged afterwards. Feature PRs, `risk:high` PRs other than those above, and everything else on
  the never list still wait for the owner.
- **Owner blockers are flagged.** When the next step waits on the owner, the roadmap puts it first, with the date
  it started waiting, and a session that finds it still waiting says so first in its report.

## Alternatives considered
- **Keep the process and just finish C1.** It ends the freeze but leaves the same per-step cost on every app
  after it.
- **Drop the guardrails as well.** Rejected: the never list, rulesets and the risk tiers are cheap at run time and
  are what lets the factory act without the owner. The cost is in the ceremony around them, not in them.

## Consequences
- Positive: the owner's time goes to specs and feature reviews; the factory's to applications.
- Positive: fewer, smaller docs to keep in step; a fresh session reads a 30-line roadmap.
- Negative: less written reasoning for small decisions; the PR description is the only record. Accepted.
- Negative: web, evals and the orchestrator split wait for an application to need them, so the first application
  with a UI will be slower.
- The roadmap no longer has a bare A or B id, so `factory-chain.yml` finds no step and does nothing; the
  machinery stays, for a step the owner queues later.
