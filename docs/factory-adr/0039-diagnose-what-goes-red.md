# 0039. What goes red on main is diagnosed, read-only, and a code defect becomes a draft spec

- Status: Accepted
- Date: 2026-12-28
- Deciders: Noel Abi Abdallah (phase 1 only, no diagnoses of pull requests; 2026-12-28)
- Builds on: [ADR 0034](0034-pull-based-deploys.md) (the "Deploy failed" issue),
  [ADR 0033](0033-service-review-and-risk-tiers.md) (the review's isolation), [ADR 0038](0038-reviewer-eval.md)
  (eval cases from real defects)

## Context
The AI SDLC playbook's Maintain stage closes the loop. Deterministic monitoring detects a breach, Claude
diagnoses it read-only, a code fix comes back as a new intent, and a person triages each finding. The factory stopped
short of that. A red rollout opened a "Deploy failed" issue (ADR 0034) that said only what Flux said. A red CI
run on main said nothing at all. Both waited for the owner to read logs. market-rates' issue #22 ("health check
failed", green two minutes later) opened and closed with nobody knowing why.

The metrics the playbook watches live in Prometheus inside the laptop cluster, which GitHub cannot reach and which
is off when the laptop is. So this is phase 1: the signals GitHub already has.

## Decision
- **Two triggers, both already deterministic:** Flux's red rollout status (`flux/*`, `kustomization/*`), and CI
  completing red on a push to main. Pull requests are not diagnosed: their CI belongs to their author. That covers
  Dependabot's too, as the owner asked. A red image scan fails CI, so Trivy findings are covered. CodeQL alerts are not:
  they don't fail a run.
- **`factory-diagnose.yml`, three jobs, as the review is isolated (ADR 0033):**
  - `collect` holds no Claude credential. It gathers the evidence: the statuses, the commit, the change under
    `deploy/`, or the failed jobs with the end of their logs (colour codes and timestamps removed) and the
    changes since the last green run of the same workflow.
  - `agent` holds the Claude credential only. It reads that evidence and a checkout of the commit, which nothing
    runs, with `Read Grep Glob` and a budget (`FACTORY_DIAGNOSE_BUDGET_USD`, default 3). The prompt treats logs and
    files as data.
  - `publish` holds the workflow's token only.
- **One of five classes:** code, config, transient, infrastructure or unknown. The diagnosis says what failed, the
  likely cause with the decisive line, a confidence and the next step, short enough for a phone.
- **Where it goes:** on the "Deploy failed" issue, which `post-deploy.yml` opens from the same status (it waits for
  it), or on a "CI red on main: <workflow>" issue (label `ci-red`) that it opens or reuses.
- **A code defect becomes a draft spec, never a build.** When the diagnosis can state the fix as behaviour, it opens an
  issue "Draft spec: …" labelled `factory:draft`. Nothing listens to that label. Adding `factory:spec` is the owner's
  triage ("fix now"); closing it is "dismiss". The issue says to add the defect as a reviewer-eval case after the fix.
- **Only commits on the default branch.** A status can be set on any commit, so `collect` checks the commit is on
  main (the compare API) and refuses it otherwise. The agent job checks out only the default branch, with its history,
  and takes the commit from it (`diagnose.sh source`, which checks again). No checkout of an event's ref.
- **Brakes:**
  - Each failure is diagnosed once: a marker in the comment.
  - At most `FACTORY_DIAGNOSE_MAX_PER_DAY` a day (default 3).
  - Never while `FACTORY_PAUSED` is true.
  - A subscription usage limit means no diagnosis, said in the run.
- **One concurrency group per failure.** A second report or a replay of the same failure waits for the first and then
  finds it diagnosed. Every other event (a green status, a passing run) gets its own group, because a group keeps only
  one pending run and must never push a diagnosis out. Different failures arriving at once can each pass the cap
  check, so the cap can be exceeded by the number of failures that arrive together.
- **The marker first.** The diagnosis comment, with its marker, is posted before any draft-spec issue. If anything
  after it fails, the failure still counts as diagnosed, and no replay opens a second draft.
- **Every attempt leaves a marker.** When the agent job fails or the usage limit is reached, `publish` still runs and
  posts "Not diagnosed: …" with the marker. A diagnosis that keeps failing can't keep spending, because it counts as
  tried and toward the cap. A replay by hand (`workflow_dispatch`) runs even when the failure was tried before; it
  still counts toward the cap.
- **Only the factory's markers count.** The lookup reads comments by `github-actions[bot]` only, since anyone who can
  comment can type a marker. HTML comments in the model's text are defused before posting, so a log or a diagnosis
  can't carry a forged marker or hidden text.
- **Secrets never leave the agent job.** The agent reads text an attacker can influence (logs, commit messages,
  files), with the Claude credential in its environment. A prompt injection could make it read that environment.
  So everything it writes is redacted before it is kept: the credential values themselves, and anything shaped
  like an Anthropic key or a GitHub token. Only the redacted diagnosis, its class and its spec are uploaded; the CLI's
  raw output stays on the runner.
  (These points came from the independent reviews of market-rates PR #33.)
- **Replays by hand:** `workflow_dispatch` takes a past failure (a status and commit, or a run id) and an issue to
  post on.
- **Advisory:** it changes no code, closes nothing, merges nothing. Nobody is mentioned: an `@` in posted text is
  replaced by a fullwidth one.

## Alternatives considered
- **Diagnose inside `post-deploy.yml`:** one workflow fewer, but it would mix the Claude credential into a job that
  writes issues. Rejected for the same reason the review is split.
- **Trigger on the "Deploy failed" issue being opened:** it is opened with the workflow's token, which starts no
  workflow. Rejected; the status itself is the trigger.
- **Open the draft spec with `factory:spec`:** the loop would start builds by itself. Rejected: the playbook keeps
  triage human, and so does this.
- **Metrics now:** needs the cluster reachable or always on (phase 2, a cluster change with its own plan file).

## Consequences
- Positive: a red deploy or a red main comes with a reason, often within minutes, and a code defect comes with a
  draft spec one label away from the factory.
- Positive: each fixed defect is meant to become an eval case, so the eval grows from real incidents.
- Negative: each diagnosis spends the owner's subscription (one review's worth or so); the daily cap bounds it.
- Negative: the diagnosis is a model's reading of the evidence; it can be wrong. It says how confident it is, and it
  decides nothing.
- Java services only, as yet. web-pipeline has no diagnosis workflow.
- The independent review (`risk-tier.sh review`, ADR 0033) had the same exposure, and gets the same redaction in
  factory PR #98.
- Open: the build runners (`factory-run.sh`, `factory-step.sh`) run an agent with every tool, a shell included,
  with the credential in its environment, on issue text, and publish its commits and report. Redacting text is not
  enough there, because a shell can write the credential into a committed file. They need a secret scan of the
  agent's output in the gate job, which holds no Claude credential (roadmap; a plan first).
