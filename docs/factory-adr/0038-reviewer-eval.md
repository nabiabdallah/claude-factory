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
- **It runs when the brief, the review part of `risk-tier.sh` or the CLI pin changes, and by hand** (step 3), never
  on a branch from another repository, with a total budget (`EVAL_MAX_BUDGET_USD`, default 50) after which no new
  review starts.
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
- Negative: each full run costs about 15 reviews today (30 with the planted cases), plus grading. The budget cap and
  the narrow trigger keep it to changes that need it.
- Negative: 10 cases are few; one case is 10 points. The first numbers are a baseline, not a verdict.
- Java only: web-pipeline has no independent reviewer yet (ADR 0035).
