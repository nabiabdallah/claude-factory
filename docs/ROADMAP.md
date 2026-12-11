# Factory roadmap

Read this first in every session, then `CLAUDE.md`. History is in the ADRs ([factory-adr/](factory-adr/)), the
changelogs and git; this page is status only (ADR 0037). Update it when the status changes.

## Goal
**Done (ADR 0029, amended 2026-12-11):** market-rates, built by the factory, rolls out to the cluster from a merged
promotion, and one maintenance change on it goes through with nobody stepping in beyond what the factory asks.
Both ran on 2026-12-11 (see "Acceptance" below); the owner confirms. From here: apps first (ADR 0037). The factory
changes only when an application hits a gap or a defect blocks one.

## Blocked on the owner (first)
- **Confirm done** from the acceptance below, including its two caveats.
- **Next applications:** name 1–3, one line each; a session turns them into `factory:spec` issues.

## Next
1. **Release base-image fixes automatically.** Twice now (factory-parent 2.1.1, 2.2.1) a new base image digest sat on
   `main` unreleased while every service's image scan failed. `base-image.yml` should bump factory-parent's patch
   version and changelog in its PR, so merging it releases.
2. **New applications** through `new-service.yml`, then `factory:spec` → owner approves → `factory:build`.
3. **A5-light** before the first non-finance domain: the banking checks move into a project profile.

## Acceptance (2026-12-11)
- **Deploy (C1 step 4):** market-rates promotion PR #21 (staging to `807607f`) merged at 00:07 UTC; Flux on the
  laptop cluster ([CLUSTER.md](CLUSTER.md) §0) posted `flux/market-rates-staging` red at 00:12 (the 5-minute
  health check ran out while the image downloaded over a slow link), which opened issue #22, then green at 00:14,
  which closed it. Prod reconciled green (unchanged, still `82b7428`).
- **Maintenance cycle:** Dependabot PR #19 (factory-parent 2.2.1) was labelled `risk:high`, verify and image scan
  green, merged on the owner's standing go-ahead, image built, promoted in #21, rolled out as above.
- **Caveats:** (1) the cycle needed a factory release first (2.2.1, the glibc fix of PR #70, factory PR #73): a
  factory gap, now item 1 of "Next"; (2) a session asked Dependabot to recreate #19 and dispatched `promote.yml`,
  where the schedule and the owner would have.
- Also fixed on the way: `Risk tier` blocked by GitHub since 2026-12-02 (ADR 0027 amendment, PR #72).

## Queue
`factory-chain.yml` runs only a row with a bare A or B id; there is none now (ADR 0037).

| # | Step | Status |
|---|---|---|
| B7 (one check left) | Maintenance agent and decision inbox | Done when a stopped run shows in inbox issue #36 |
| C1 ✅ | A real cluster | Done 2026-12-11 on the laptop (WSL2, amd64); an always-on host comes before an application people use |

Built: A1–A3, B0–B6, C1, web-pipeline F0–F3 (web-pipeline 0.2.0, ADR 0035). Dropped until an application needs
them (ADR 0037): A4, A5 (except the light version), A6, and F4–F6 (contract, OIDC login, acceptance;
[plans/frontend-pipeline.md](plans/frontend-pipeline.md)).

## Applications
| App | State | Open |
|---|---|---|
| market-rates | Specs 0001, 0002; factory-parent 2.2.1; staging at `807607f`, prod at `82b7428`, both on the laptop cluster | PR #18 (sizing: one prod replica) and Dependabot #17 wait for review. From PR #11's review: failure logs miss the asset id (criterion 11); the context test doesn't check both poll tasks |
| demo-service | Factory test bed | — |

## Owner's to-dos (not blocking)
- If not done since F2 merged: re-apply the tag rulesets with `ci/protect-repo.sh` (factory mode, as for ADR 0036)
  so `web-pipeline-v*` tags get the same protection as the others.
- Update the local plugin (`/plugin`), still at 0.9.1.
- Set the noreply commit email in the local clones (`git config user.email
  99053318+nabiabdallah@users.noreply.github.com`); the sandbox can't write `.git/config`.
