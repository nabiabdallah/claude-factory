# 0029. Scope freeze and a definition of done

- Status: Accepted
- Date: 2026-11-14
- Deciders: Noel Abi Abdallah

## Context
Twelve days in (first commit 2026-11-02), the factory has 28 merged pull requests and 28 ADRs, and it has built
one thing: a greeting endpoint on demo-service. The work felt stuck for three reasons:
- **The end kept moving.** Seven hardening items, then the audit of 2026-11-10 (A1–A6), then the audit of
  2026-11-12 (B0–B7), then C1. Each audit found real gaps, and each added steps.
- **Nothing outside the factory needed it yet.** With no real application, no step could be judged "good enough",
  and defects showed only at acceptance (0.19.1, 0.19.2, 0.20.1, the B6 runner failure).
- **The roadmap had a goal but no finish line**, so "how long until it is done" had no answer.

## Decision
The owner froze the scope on 2026-11-14.
- **Done means:** one real application of the owner's goes from a spec to running on a cluster, built by the
  factory, and gets one week of unattended maintenance.
- **The queue to get there is B6, B7 and a minimal C1** (a small cluster, a CD job, a post-deploy check). Nothing
  is added to it before done.
- **Deferred until the real application shows a need:** A6 (evals), A4 (orchestrator and implementer split), A5
  (domain rules out of the agents), the frontend and Python pipelines, more roles, the learning loop. Their rows
  stay in the roadmap marked "(deferred)", which the chain does not run.
- **The first real application starts now**, in parallel: the spec-to-PR path already works for a Java backend.
  The owner names it.
- A defect that blocks the frozen queue or the real application is fixed when found; that is not new scope.

## Alternatives considered
- **Finish the whole roadmap first** (A4–A6, the frontend pipeline): five to seven more weeks by the pace so far,
  still with no application to judge it by.
- **Stop factory work now and only build the application:** deploy and maintenance are the two parts of the
  owner's goal that don't exist yet; B7 and C1 are what provide them.

## Consequences
- Positive: there is a finish line, about two weeks of work by the pace so far (an estimate, not a measurement).
- Positive: what comes after is chosen from what the real application needed, not from another audit.
- Negative: once B5 auto-merges, agent behaviour is still unmeasured until A6. The required checks and the
  independent reviewer are the only guard.
- Negative: an application that needs a UI has no pipeline for it; the UI is built outside the factory or waits.

## Amendment (2026-11-15): C1's choices, and the frontend during the maintenance week
- The owner chose C1's cluster: Oracle Cloud Always Free (an Ampere A1 ARM VM, EU region, single-node k3s), with
  Flux in the cluster pulling deploys from the service repo. GitHub holds no cluster credentials; deploying is
  merging a promotion PR. Reasons: free while the factory is still an experiment, and an EU region, where Binance
  (market-rates' provider) answers.
- The owner moved the frontend pipeline forward: it may be planned and built during the week of unattended
  maintenance, which is mostly waiting. It is a separate plugin and must not change market-rates or the
  maintenance setup that week. It still needs its own plan and the owner's OK.

## Amendment (2026-11-15, later): the frontend pipeline starts while C1 waits for its VM
- The owner approved the frontend plan and said to start now ([ADR 0035](0035-web-pipeline.md)): the cluster's VM
  is waiting for capacity at Oracle, and that wait is as idle as the maintenance week would be. C1's acceptance
  still comes first once the VM exists.

## Amendment (2026-12-10)
Amended by [ADR 0037](0037-apps-first-and-lighter-process.md): after done, apps first; A4, A5 (except a light version) and A6 leave the roadmap until an application needs them.

## Amendment (2026-12-11): one maintenance cycle instead of a week
The owner replaced the week of unattended maintenance with one cycle, which proves the same loop in a day or two
and doesn't need an always-on host. Done now means:
- market-rates rolls out to the cluster from a merged promotion pull request, and Flux's status for it is posted
  on the service's commit (C1's acceptance); and
- one maintenance change on market-rates (a Dependabot or base-image pull request) goes through with nobody
  stepping in beyond what the factory asks for: labelled by its risk tier, merged by the App if `risk:low` or by
  the owner from the inbox if `risk:high`, promoted, and rolled out with a green status. A manual fix anywhere in
  that chain fails the cycle.
The `Risk tier` workflow, failing to start since 2026-12-07, has to work again first.
