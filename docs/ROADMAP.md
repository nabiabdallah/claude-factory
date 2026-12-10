# Factory roadmap

Read this first in every session, then `CLAUDE.md`. History is in the ADRs ([factory-adr/](factory-adr/)), the
changelogs and git; this page is status only (ADR 0037). Update it when the status changes.

## Goal
**Done (ADR 0029, amended 2026-12-11):** market-rates, built by the factory, rolls out to the cluster from a merged
promotion, and one maintenance change on it goes through with nobody stepping in beyond what the factory asks. After that: apps first (ADR 0037). The factory changes only when an application hits a
gap or a defect blocks one.

## Blocked on the owner (first)
- **C1 step 3, since 2026-11-15:** run the cluster on the laptop and add the status token
  ([CLUSTER.md](CLUSTER.md) §0 and §2; ADR 0034, amendment of 2026-12-11: Oracle had no ARM capacity in any
  Frankfurt AD, and its Pay As You Go upgrade holds US$100 on the card). Then say so; a session runs step 4.
- **Next applications:** name 1–3, one line each; a session turns them into `factory:spec` issues.

## Next
1. **C1 step 4, acceptance:** a merged promotion PR rolls market-rates out to the cluster and `post-deploy.yml`
   reports the result ([plans/C1.md](plans/C1.md), ADR 0034).
2. **Fix the `Risk tier` workflow** (fails to start since 2026-12-07), then **one maintenance cycle** on
   market-rates (ADR 0029, amendment of 2026-12-11). That is done.
3. **New applications** through `new-service.yml`, then `factory:spec` → owner approves → `factory:build`.
4. **A5-light** before the first non-finance domain: the banking checks move into a project profile.

## Queue
`factory-chain.yml` runs only a row with a bare A or B id; there is none now (ADR 0037).

| # | Step | Status |
|---|---|---|
| B7 (one check left) | Maintenance agent and decision inbox | Done when a stopped run shows in inbox issue #36 |
| C1 (step 3 is the owner's) | A real cluster | Steps 1–2 built; the first host is the laptop (WSL2, amd64) |

Built: A1–A3, B0–B6, web-pipeline F0–F3 (web-pipeline 0.2.0, ADR 0035). Dropped until an application needs them
(ADR 0037): A4, A5 (except the light version), A6, and F4–F6 (contract, OIDC login, acceptance;
[plans/frontend-pipeline.md](plans/frontend-pipeline.md)).

## Applications
| App | State | Open |
|---|---|---|
| market-rates | Specs 0001, 0002 merged; image signed for arm64 + amd64; staging and prod promotions at `82b7428` | Deploy (C1). From PR #11's review: failure logs miss the asset id (criterion 11); the context test doesn't check both poll tasks |
| demo-service | Factory test bed | — |

## Owner's to-dos (not blocking)
- If not done since F2 merged: re-apply the tag rulesets with `ci/protect-repo.sh` (factory mode, as for ADR 0036)
  so `web-pipeline-v*` tags get the same protection as the others.
- Update the local plugin (`/plugin`), still at 0.9.1.
- Set the noreply commit email in the local clones (`git config user.email
  99053318+nabiabdallah@users.noreply.github.com`); the sandbox can't write `.git/config`.
