# Service — Agent Guide

Spring Boot service, Java 21, Maven wrapper. Hexagonal (ports & adapters) architecture.
Pipeline (agents, skills, hooks) comes from the `java-pipeline` plugin — not from this repo's `.claude/`.

## Commands
- Build + all gates: `mvnw-sandboxed -q verify` (plugin helper: `./mvnw` + sandbox proxy; same args)
- Unit tests only: `mvnw-sandboxed -q test`
- One test class: `mvnw-sandboxed -q test -Dtest=TransferMoneyServiceTest`
- Format: `mvnw-sandboxed -q spotless:apply`
- Run locally: `./mvnw spring-boot:run -Dspring-boot.run.profiles=local` (plain-text logs; default is ECS JSON)
- Actuator on management port 8081 only: probes `/actuator/health/liveness|readiness`, `/actuator/prometheus`.
  Metrics/spans use URI templates, never raw paths; don't add raw ids as tags or span attributes (ADR 0014).

- Image: built and pushed by CI on `main` only (Jib); don't add a Dockerfile. Manifests: `deploy/k8s/` (base +
  `overlays/staging|prod`); deploying = a PR setting an overlay's `newTag` to a commit on `main`. Never `main`/`latest`.

## Architecture (enforced by `ArchitectureTest` — the build fails if you break it)
```
com.example.payments
├── domain/                  pure Java: entities, value objects, domain exceptions. NO framework imports.
├── application/
│   ├── port/in/             use-case interfaces + command records
│   ├── port/out/            interfaces the app needs (repositories, gateways)
│   └── *Service             use-case implementations. NO Spring, NO adapter imports.
├── adapter/in/web/          REST controllers → call port/in only
├── adapter/out/persistence/ implementations of port/out
└── config/                  Spring wiring (@Configuration). Only place that knows everything.
```

## Rules
- Money is `Money` (BigDecimal + currency). Never `double`/`float` for amounts.
- Domain rule violations throw a domain exception; the web adapter maps it to an HTTP status.
- New external integration = new port in `port/out` + adapter in `adapter/out/<name>`. Never call an external system from `application` or `domain`.
- Idempotency: any operation that moves money takes a client-supplied idempotency key. Once callers are authenticated, the key is unique per
  (caller, key): another caller's same key is a separate request, never a replay of someone else's response.
- Never log full account numbers, amounts with customer identifiers, or tokens.
- Tests first. Every use case has a unit test with an in-memory adapter; no Spring context in unit tests.

## Domain rules
The checks this product's domain needs. The agents apply each line as one of their own (claude-factory ADR 0041).
From the java-pipeline plugin's banking profile (`profiles/banking.md`):
- Money is `BigDecimal` with a currency (a `Money` value object), never `double`/`float`. Scale and rounding mode
  are stated, and the currency is checked on every arithmetic operation.
- Stored amounts read into `Money` never round (`RoundingMode.UNNECESSARY`, so a mismatch is an error). A request
  amount with more decimals than its currency allows is a 400, not rounded.
- Anything that moves money takes a client-supplied idempotency key. Concurrent debits on one account are
  serialised, with the lock order stated in an ADR.
- Never log, or put in an exception message, a full account number, or a customer identifier together with an
  amount.
- Another customer's account answers exactly like an unknown one (404), never with a business error that
  reveals its state ("insufficient funds", "currency mismatch").
- Tests cover insufficient funds, currency mismatch, a duplicate idempotency key, an unknown account, and zero and
  negative amounts, for each operation that moves money.

## Workflow
1. Start features with `/java-pipeline:new-feature`. Every feature starts from a spec in `docs/specs/` (copy `_template.md`). No spec → draft one with `/java-pipeline:intake <idea>` and get it approved.
2. Plan before coding; get the plan reviewed by the `java-pipeline:architect-reviewer` agent.
3. Work is done only when `./mvnw verify` passes — the plugin's Stop hook enforces this.
4. Significant design decisions → an ADR in `docs/adr/` (use `/java-pipeline:write-adr`).

## Don't
- Don't edit `ArchitectureTest` to make a build pass. If a rule is wrong, stop and say so.
- Don't add dependencies without stating why in the plan.
- Don't lower `factory.coverage.*.minimum`, exclude classes from JaCoCo, skip Enforcer/JaCoCo
  (`-Denforcer.skip`, `-Djacoco.skip`) or exclude a banned dependency from the rule to get green: add tests or
  remove the dependency. The floor (80% lines, 70% branches) comes from factory-parent.
- Don't read `.env` or anything under `secrets/`.
- Stage files by path when committing; never `git add -A` / `git add .` (sandbox placeholders under `.claude/` break it).
