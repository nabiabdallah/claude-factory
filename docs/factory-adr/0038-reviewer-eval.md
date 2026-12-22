# 0038. The independent reviewer is measured on cases with known answers

- Status: Accepted
- Date: 2026-12-22
- Deciders: Noel Abi Abdallah (plan [A6-reviewer-eval](../plans/A6-reviewer-eval.md), all five recommendations,
  2026-12-22)
- Picks up: A6 (evals), dropped from the roadmap by [ADR 0037](0037-apps-first-and-lighter-process.md) until an
  application needed it. Builds on [ADR 0033](0033-service-review-and-risk-tiers.md).

## Context
Every pull request in a service gets an independent review (ADR 0033), and the owner reads it before merging any
`risk:high` change. Nothing measures that reviewer. Its brief, the review prompt, the pinned CLI and the model behind
it can all change, and nobody would know whether it got better or worse. market-rates PR #5 showed what that costs:
the reviewer inside the build run passed two real defects. ADR 0033 keeps features from merging by themselves until
the reviewer is measured, and the owner's next goal is fewer interventions (roadmap, 2026-12-11).

## Decision
- **Cases with known answers**, in `evals/reviewer/cases/`: a repository, a base and a head commit, an optional
  patch (a planted defect), the expected verdict, and the defects a review must name. The first five come from
  market-rates' history: PR #5 as first built and as merged, PR #11, PR #30 and PR #28. Planted cases follow.
  A real defect the reviewer misses later becomes a case.
- **The reviewer under test is the production one.** `ci/reviewer-eval.sh` calls the java-pipeline template's
  `risk-tier.sh review`, with the brief from the same checkout, on a checkout of each case. A pull request that
  changes the brief or the review is measured as changed. No copy of the prompt exists to drift.
- **Each case runs 3 times.** The report gives, per case, how many runs were right, and two rates: the **catch rate**
  (bad cases where the review asked for changes) and the **false-alarm rate** (good cases where it asked anyway). A
  missing verdict counts as wrong.
- **Whether a review named the defect** is graded by a second Claude call with a fixed rubric (step 3 of the plan).
  Until then, the catch rate counts verdicts only, and the report says so.
- **It runs by hand only** (step 3's workflow is dispatched, never triggered by a change), never on a branch from
  another repository. The reviews run on the owner's Pro subscription, whose five-hour and weekly limits are shared
  with everything else he uses Claude for, so he chooses when to spend them. (The plan recommended running on every
  change to the reviewer; the owner changed that on 2026-12-22, once the subscription's limits were weighed.)
- **Two brakes.** A total budget, `EVAL_MAX_BUDGET_USD` (default 20, set by the owner on 2026-12-22), after which no
  new review starts. The figure is
  the CLI's estimate at API list prices: on a subscription it measures work, it is not billed. And the usage limit:
  when a review stops at it (detected as `factory-step.sh` does, ADR 0030), no further review starts, the runs not
  done are reported as such, never as wrong, and the report gives the reset time.
- **The first baseline is one run per case** (`EVAL_RUNS=1`). What a review costs on the subscription is not
  measured yet; the first baseline's report gives its estimated cost, and three runs per case follow once that is
  known.
- **Advisory.** The report is a comment and a results file; no merge rule reads it. Making it a required check with a
  minimum score, or letting a score allow features to merge by themselves, is a later decision with its own ADR, once
  a baseline exists.

## Alternatives considered
- **Copy the review prompt into the eval:** simpler to run, but it measures a copy that can drift from what services
  run. Rejected.
- **Keyword matching for "named the defect":** cheap and deterministic, but it marks correct reviews in other words as
  misses. Kept for nothing; the rubric grader replaces it.
- **Only planted cases:** easy to make, but they test what we thought of. Real history tests what actually went wrong.
  Both are used.

## Consequences
- Positive: a change to the reviewer comes with numbers, and a real miss turns into a regression case.
- Positive: a baseline from which the owner can later set a minimum score.
- Negative: a full run is 5 reviews per run-per-case today (10 with the planted cases), plus grading, all from the
  owner's subscription limits. Running by hand, the budget cap and the usage-limit stop keep that his choice.
- Negative: a change to the reviewer is not measured unless the owner runs the eval. The PR that changes it should
  say so.
- Negative: 10 cases are few; one case is 10 points. The first numbers are a baseline, not a verdict.
- Java only: web-pipeline has no independent reviewer yet (ADR 0035).
