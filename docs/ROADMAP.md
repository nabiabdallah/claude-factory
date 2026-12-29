# Factory roadmap

Read this first in every session, then `CLAUDE.md`. History is in the ADRs ([factory-adr/](factory-adr/)), the
changelogs and git; this page is status only (ADR 0037). Update it when the status changes.

## Goal
**Done (ADR 0029, amended 2026-12-11):** market-rates, built by the factory, rolls out to the cluster from a merged
promotion, and one maintenance change on it goes through with nobody stepping in beyond what the factory asks.
Both ran on 2026-12-11 (see "Acceptance" below); the owner confirmed it the same day. From here: apps first (ADR 0037). The factory
changes only when an application hits a gap or a defect blocks one.

## Blocked on the owner (first)
- Nothing.

## Next
1. **Reviewer eval** (A6, first part; [plan](plans/A6-reviewer-eval.md), ADR 0038): built. 10 cases (5 from
   market-rates' history, 5 planted), the rubric grader, `reviewer-eval.yml` (by hand only: it spends the owner's Pro
   limits). First baseline (2026-12-22, one run per case, about $1.45 estimated): planted defects 5 of 5,
   real defects 0 of 2 (cases 01, 02), one false alarm (case 05, a parent bump rejected with "MUST FIX: none").
   java-pipeline 0.23.8 ties the verdict to MUST FIX. Measured 2026-12-23, three runs per case: false alarms 22% (2 of
   9) on `main`, 0% (0 of 9) with the change; catch rate 71% (15 of 21) both, planted 15 of 15 both. Cases 01 and 02
   are missed in all 12 runs: a systematic gap, not luck. java-pipeline 0.23.9: the reviewer walks the spec's criteria one by
   one, on behaviour (an untested criterion is a MUST FIX), and checks what the framework records by itself. Measured
   2026-12-23: catch rate 71% to 76% (verdict only 81%), case 02 from 0 to 1 of 3, false alarms still 0%, planted 15
   of 15. Case 01 (a fourth asset failing startup, the URL in spans) is still missed in every run: next, if it's worth
   it, is a reviewer that can run the code rather than only read it.
2. **Closing the loop, phase 1** (ADR 0039, java-pipeline 0.24.0 to 0.24.2): done, in market-rates since
   2026-12-28. A red rollout or a red CI run on main gets a read-only diagnosis on its issue; a code defect gets a
   draft spec that starts nothing until the owner adds `factory:spec`. Replays by hand: issue #22 diagnosed
   "transient" (right); CI run 43760856473 "config, medium confidence", quoting Jib's error. Phase 2 (metrics with
   a baseline) needs an always-on host or a way to get metrics out of the cluster: a plan file first.
3. **Secrets in what the factory publishes:** done. The review and the diagnosis redact secrets from their output
   (java-pipeline 0.24.0, 0.24.1). The build runners' gate (`factory-run.sh`, `factory-step.sh`) refuses to publish
   anything shaped like a secret (ADR 0040, java-pipeline 0.24.3, web-pipeline 0.3.3; market-rates #37, pinned at
   0.24.3 by #38). Phase 2, the Claude credential out of the agent's shell, needs its own plan.
4. **Fewer owner interventions** (the owner's next goal, 2026-12-11): a review that day proposed one approval per goal,
   continuous staging deploys with an in-cluster deploy check, a read-only cluster view for sessions, Flux reporting
   through the App, an approved spec's build merging itself, and automatic upgrade PRs after plugin releases.
   Nothing decided yet; the cluster and guardrail items need plan files.
5. **Signing during long Sigstore outages:** CI retries the signing over about 8 minutes (java-pipeline 0.23.6,
   web-pipeline 0.3.2), but Rekor failed for hours on 2026-12-11; images were signed by rerunning the jobs later.
   Options (ADR 0009, owner's decision): sign later from a scheduled job, or sign with our own key.
6. **Cluster CI doesn't check Helm values against the chart's schema:** Traefik's install failed on a misplaced key
   (factory #82 added a rule for that key only).
7. **market-rates-web follow-ups** deferred by its reviewers (PR #3): tab title per asset, row headers, h1 on 404,
   focus ring on the h1, one weak abort test. Open as an issue when wanted.
8. **A5-light** (ADR 0041, java-pipeline 0.25.0, 2026-12-29): the Java agents carry no domain and apply the project's
   `## Domain rules`; the banking checks are `profiles/banking.md`. Waiting on the owner: merge, then a
   reviewer-eval run to confirm no drop, then market-rates' pin.
9. **Dependabot's Maven Wrapper step can't see GitHub Packages:** on market-rates' factory-parent 2.2.2 bump (PR #28)
   Dependabot reported a configuration error: its wrapper run looks for factory-parent on Maven Central only. The
   bump PR itself was correct. Expect the same error on every factory-parent bump until this is looked at.

## Acceptance (2026-12-11)
- **Deploy (C1 step 4):** market-rates promotion PR #21 (staging to `807607f`) merged at 00:07 UTC; Flux on the
  laptop cluster ([CLUSTER.md](CLUSTER.md) §0) posted `flux/market-rates-staging` red at 00:12 (the 5-minute
  health check ran out while the image downloaded over a slow link), which opened issue #22, then green at 00:14,
  which closed it. Prod reconciled green (unchanged, still `82b7428`).
- **Maintenance cycle:** Dependabot PR #19 (factory-parent 2.2.1) was labelled `risk:high`, verify and image scan
  green, merged on the owner's standing go-ahead, image built, promoted in #21, rolled out as above.
- **Caveats:** (1) the cycle needed a factory release first (2.2.1, the glibc fix of PR #70, factory PR #73): a
  factory gap, closed since: the weekly base image PR is now a release (ADR 0009, amendment of 2026-12-11); (2) a session asked Dependabot to recreate #19 and dispatched `promote.yml`,
  where the schedule and the owner would have.
- Also fixed on the way: `Risk tier` blocked by GitHub since 2026-12-02 (ADR 0027 amendment, PR #72).

## Queue
`factory-chain.yml` runs only a row with a bare A or B id; there is none now (ADR 0037).

| # | Step | Status |
|---|---|---|
| B7 (one check left) | Maintenance agent and decision inbox | Done when a stopped run shows in inbox issue #36 |
| C1 ✅ | A real cluster | Done 2026-12-11 on the laptop (WSL2, amd64); an always-on host comes before an application people use |

Built: A1–A3, B0–B6, C1, web-pipeline F0–F3 and F6 (web-pipeline 0.3.0, ADR 0035; F6's acceptance: market-rates-web
issue #1, spec PR #2 and build PR #3 merged 2026-12-11). Dropped until an application needs them (ADR 0037): A4,
A5 (except the light version), A6, and F4–F5 (contract, OIDC login;
[plans/frontend-pipeline.md](plans/frontend-pipeline.md)).

## Applications
| App | State | Open |
|---|---|---|
| market-rates | Specs 0001, 0002; java-pipeline 0.24.3; factory-parent 2.2.2 (Spring Boot 4.2.1, fixes CVE-2026-118028; PR #28); staging at `af5fbae` (PR #29, green in Flux 2026-12-22), prod at `82b7428`, both on the laptop cluster | PR #18 (sizing: one prod replica) waits for the owner's decision. From PR #11's review: failure logs miss the asset id (criterion 11); the context test doesn't check both poll tasks |
| market-rates-web | Spec 0001 built (PR #3): rates list and detail; web-pipeline 0.3.2 | Staging and prod at `d0153f2` (signed), green in Flux; both behind Traefik with market-rates' `/api` (`market-rates-staging.localhost`, `market-rates.localhost`), checked by the owner in a browser on 2026-12-11 |
| demo-service | Factory test bed | — |
| Trading system | Planned (2026-12-29): the next application; a quant trading system, crypto first. A5-light (item 8) is built; the spec writes its own domain rules | Spec to draft with `/java-pipeline:intake` |

## Owner's to-dos (not blocking)
- If not done since F2 merged: re-apply the tag rulesets with `ci/protect-repo.sh` (factory mode, as for ADR 0036)
  so `web-pipeline-v*` tags get the same protection as the others.
- Update the local plugin (`/plugin`), still at 0.9.1.
- Set the noreply commit email in the local clones (`git config user.email
  99053318+nabiabdallah@users.noreply.github.com`); the sandbox can't write `.git/config`.
