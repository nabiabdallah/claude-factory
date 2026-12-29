# Profile: banking

For products that move money between accounts or keep balances. Copy the list below into the project's
`## Domain rules` section in `CLAUDE.md` (see [README.md](README.md)). These are the checks the java-pipeline agents
made by themselves before ADR 0041.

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
