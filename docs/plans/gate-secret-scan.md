# Plan: the build runners refuse to publish secrets

Status: approved by the owner on 2026-12-28 ("do the security enhancement … consider that you have confirmation to
proceed"), as proposed in the session that built ADR 0039: a secret scan in the gate, the stronger split as a later
phase. [ADR 0040](../factory-adr/0040-gate-secret-scan.md). This file is deleted when the PR merges.

## Goal
Close the hole ADR 0039 (Consequences) left open. The build runners give an agent every tool, with the Claude
credential in its environment, on text an issue's author controls. They then publish what it made: commits pushed to
a branch, a report posted as the pull request's body. A prompt injection in the issue could make the agent write the
credential into a file, a commit message or the report, and the factory would publish it, on a public repository.

Application and gap (ADR 0037): market-rates' build runs (`factory-run.sh`) and the factory's own step runs
(`factory-step.sh`) both have this path. Nothing is known to have leaked.

## What I checked
- `factory-run.sh` (the same file in the three templates): the agent job holds the Claude credential; the gate job
  holds no write token and runs the build; the publish job holds the App token and runs the gate again
  (`FACTORY_GATE_BUILD=0`) before pushing. Both runs of the gate use the same `problems` list.
- `factory-step.sh`: the gate runs in the publish job, from the base's runner (the agent can't rewrite it), before
  anything is pushed or posted.
- The redaction already in `diagnose.sh` and `risk-tier.sh` (0.24.0, 0.24.1) rewrites text Claude wrote. A build's
  output is code and history: rewriting it would change commits. So the gate refuses instead.

## Steps (one PR)
1. `secret_findings` in both runners: scans the lines the change adds (binary files as text), the commit messages
   and the report, for Anthropic keys, GitHub tokens, private keys and AWS access keys, and for the exact values of
   the credentials the job holds. It names the kind and the place, never the value.
2. Both gates refuse on any finding: no push, no pull request, the run fails with the usual failure comment.
3. Tests in `ci/test-factory-run.sh` and `ci/test-factory-step.sh`: a secret in a file, a binary file, a commit
   message and the report; the publish token's own value; look-alikes that must pass; the refusal never repeats the
   secret. Checked to fail with the scan turned off.
4. java-pipeline 0.24.3, web-pipeline 0.3.3; market-rates copies `factory-run.sh` in its own PR.

## Not in this PR (phase 2, its own plan)
Keep the credential out of the agent's shell altogether ("decouple the brain from the hands"): the agent's tools run
in a sandbox without it. The scan stays useful after that, for secrets that come from elsewhere.
