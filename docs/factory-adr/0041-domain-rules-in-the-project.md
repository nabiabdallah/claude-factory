# 0041. The agents carry no domain; each project lists its domain rules

- Status: Accepted
- Date: 2026-12-29
- Deciders: Noel Abi Abdallah (2026-12-29, "start with A5-light")
- Builds on: [ADR 0037](0037-apps-first-and-lighter-process.md) (a light A5 before a second, non-finance domain),
  [ADR 0035](0035-web-pipeline.md) (the web agents already work this way)

## Context
The java-pipeline agents were written for a bank. The architect-reviewer introduced itself as "a principal
architect for a banking integration platform". The code-reviewer checked money, account numbers and concurrent
debits. The test-writer asked for "the unhappy paths a bank cares about". Every project got those checks, whatever
it was. The next application is a trading system: some of the checks fit (exact numbers, idempotency), some don't
(accounts, balances, currencies on every operation), and its own (order states, position limits) had nowhere to go.
The web agents (ADR 0035) never had this problem: they carry the stack's rules and read the product's from the
project's `CLAUDE.md`.

## Decision
- The three Java agents keep the stack's and the platform's checks only: layering, ports, failure handling,
  concurrency, caller isolation, idempotency keys, rollout, build rules, leaks into logs and telemetry, tests.
  Their wording is domain-neutral ("a caller's record", not "a customer's account").
- Each project's `CLAUDE.md` gets a `## Domain rules` section. The agents treat each line as one of their own
  checks: BLOCKING in a plan review, a MUST FIX in a code review, a case the tests cover.
- The banking checks that left the agents are kept, word for word in substance, in
  `plugins/java-pipeline/profiles/banking.md`. The `payments-example` template carries them in its section; the
  skeleton's is empty. A profile is copied, not referenced: the project owns its rules.
- The independent review (`risk-tier.sh review`) needs no change: it already gives the reviewer the head's
  `CLAUDE.md`, and the brief now tells it to apply that file's rules.

## Consequences
- A project that relied on the banking checks without listing them loses them until it copies the profile.
  market-rates loses nothing: its `## Rules` already state exact amounts, idempotency keys and no account numbers
  in logs.
- The reviewer eval's ten cases are market-rates defects (log leaks, timeouts, swallowed failures, weak tests, an
  injection), none of which depended on the banking wording. The owner's next eval run checks that.
- The trading system writes its own section, starting from its spec; a trading profile comes only if a second
  project would copy it.
- Not done (the rest of A5): a profile chosen by `new-project` or `new-service.yml`, profiles for the web
  plugin, and per-domain checks in the risk tiers.
