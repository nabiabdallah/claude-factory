# 0040. The build runners refuse to publish anything shaped like a secret

- Status: Accepted
- Date: 2026-12-29
- Deciders: Noel Abi Abdallah (2026-12-28, the scan in the gate; the split as a later phase)
- Builds on: [ADR 0039](0039-diagnose-what-goes-red.md) (Consequences: this gap),
  [ADR 0022](0022-headless-factory-steps.md) (step runs), [ADR 0033](0033-service-review-and-risk-tiers.md) (isolation)

## Context
A build run gives an agent every tool and the Claude credential, on issue text that anyone who can open an issue
writes. The factory then publishes the agent's commits and report. That is the dangerous combination: untrusted
input, a secret in reach, and a way out. The review and the diagnosis rewrite their own output to remove secrets
(0.24.0, 0.24.1); a build's output is code and git history, which the factory shouldn't silently rewrite.

## Decision
- The gate of both runners (`factory-run.sh` for services, `factory-step.sh` for the factory) scans what would be
  published: the lines the change adds, in any of its commits (a secret added and removed again is still in the
  pushed history), binary files included; the file names; the commit messages and their
  authors; the report. It reads the diff by structure, so an added line that starts with `++` is not taken for a
  file header. It fails closed: if the scan can't run, the run is refused.
- It looks for Anthropic keys, GitHub tokens (classic and fine-grained), private keys and AWS access keys, and for
  the exact values of `CLAUDE_CODE_OAUTH_TOKEN`, `ANTHROPIC_API_KEY`, `GH_TOKEN` and `GITHUB_TOKEN` (16 characters or
  more) when the job holds them.
- Any finding refuses the run: nothing is pushed or posted. The refusal names the kind and the place ("a GitHub
  token in a commit message"), never the value, because it is posted on the issue.
- In service runs the scan runs in the gate job and again in the publish job, like the rest of the gate.

## Consequences
- A run that must commit a credential-shaped test fixture is refused. Fixtures use values that don't match (as
  the tests here do), or the owner commits them.
- Patterns miss secrets of other shapes (Slack, Stripe, npm and cloud tokens) and encodings (base64, split
  strings), and the exact-value check knows only the four credentials named above. The scan stops the plain leak, which is
  what a prompt injection would most likely ask for. It is not a sandbox.
- Phase 2, with its own plan: the credential leaves the agent's shell ("decouple the brain from the hands"), so the
  agent can't read it at all. The scan stays as a second layer.
