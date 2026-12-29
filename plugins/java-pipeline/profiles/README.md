# Domain profiles

The java-pipeline agents (`architect-reviewer`, `code-reviewer`, `test-writer`) carry no domain's rules. They apply
whatever the project's `CLAUDE.md` lists under `## Domain rules`, as if each line were one of their own checks: a
plan that breaks one is BLOCKING, a change that breaks one is a MUST FIX, and the tests cover the cases it names
(claude-factory ADR 0041).

A profile is a starting set of those rules for one kind of product. Copy its list into the project's
`## Domain rules` section, then keep what applies and add the product's own. The project owns its copy: a later
change to a profile reaches a project only when someone copies it.

| Profile | For | Used by |
|---|---|---|
| [banking.md](banking.md) | money movement, accounts, balances | the `payments-example` template |

A new domain gets a profile when a second project would copy the same rules; until then its rules live in that
project's `CLAUDE.md` alone.
