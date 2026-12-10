# Spec: <feature name>

- Status: Draft | Approved
- Owner: <you>
- Related ADRs: <links or "none">

## Problem

Who needs this and why. 2–5 sentences. No solution yet.

## Scope

**In:**

- ...

**Out (explicitly not doing):**

- ...

## Screens

One entry per screen or part of a screen: its route (the URL a person can bookmark), what it shows, and what a
person can do there. For each, every state and what it looks like:

- **Loading:** what shows while data comes (and after how long, if not at once).
- **Empty:** what shows when there is nothing yet, and the way forward.
- **Error:** what the person reads and can do (retry, go back); which server answers lead here.
- **Filled:** the normal view, including long text, many items and missing optional fields.

## Contract

The backend calls this feature makes: method, path, request and response fields with types, and the status codes
the UI handles. Link the service's OpenAPI document and its version; agents build against it. A field the UI
starts reading must exist in the running service first, or be optional here.

## Authorization

Who may see each screen and do each action, and what a person sees when the server says no (401: sign in again;
403: not allowed; 404: same as not found). The UI hides what a person can't do; the server decides.

## Acceptance criteria

Numbered, testable, one behaviour each, written as a person uses the screen. The test-writer agent maps one or
more tests to each.

1. Given ..., when ..., then ...
2. ...

## Accessibility

Keyboard path through the main interaction, where focus goes after it (and after errors), what is announced, and
anything beyond the defaults (WCAG 2.2 AA, an axe check per screen state).

## Failure modes

What happens on: invalid input, a problem document from the server (its `title` is shown, never the body), a
network failure, a slow answer, a double submit, navigating away mid-request, a session that expired.

## Rollout

The UI ships separately from the service. Which service version it needs, and how it behaves against the version
running now while either side rolls out. "None" needs a reason ("no new API call").

## Non-functional

Bundle size (the budget in `scripts/check-bundle.mjs`), what may be cached, personal data shown or stored (none in
URLs or `localStorage`), supported browsers and screen sizes.

## Open questions

- ...
