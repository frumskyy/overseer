---
name: trd-writer
description: Converts a resolved ticket (post /to-tickets, post /prototype) into a test-first Technical Requirements Document — a JSON checklist of granular, ordered implementation steps, each paired with a concrete failing test (unit, integration, or Playwright) that must exist before the corresponding code is written. Use this immediately after a ticket's design questions have been resolved and before handing off to the implementation orchestrator. Trigger whenever the user says "write the TRD", "break this into implementation steps", "turn this prototype/decision into tasks", or hands off a resolved ticket for implementation. Do not use this for the initial ticket breakdown (that's /to-tickets) or for open design exploration (that's /prototype) — this skill only runs once a ticket's approach is already decided.
---

# TRD Writer

Turns one resolved ticket into a JSON checklist that an implementation subagent can execute one entry at a time, in a fresh context window, without needing to re-derive the design decisions that already happened in `/prototype` or the grilling session.

## Why JSON, not Markdown

Markdown TRDs get silently rewritten, reworded, or "cleaned up" by implementation agents mid-task. JSON is far more resistant to that — agents are much less likely to inappropriately restructure a JSON file than a Markdown one. Every step in the checklist has a `status` field that is the *only* field an implementation subagent is allowed to mutate. Treat this as a hard rule and say so explicitly in the file's own `_instructions` field (see schema below) so any agent that opens the file sees the constraint before it sees the content.

## When to run this

Only after:
1. The ticket exists (via `/to-tickets` or equivalent) and its blocking relationships are known.
2. Any open design questions have been resolved — either via `/prototype` (a design question needed a runnable exploration) or because the ticket was simple enough not to need one.

If either precondition isn't met, stop and route back to `/prototype` or a grilling session first. Writing a TRD against an unresolved design question just encodes the ambiguity into a false sense of certainty.

## Process

1. **Read inputs**: the ticket description + acceptance criteria, any ADR or prototype decision produced in the prior step, and the project's `CONTEXT.md` / domain glossary if one exists (use its vocabulary in step titles — don't invent new names for concepts that already have one).
2. **Decompose by architectural layer**, in dependency order: Domain → Application → Infrastructure → API → End-to-end (Playwright). This mirrors the Clean Architecture layering and keeps each step's blast radius small — a step should touch one layer, not thread through all of them.
3. **One behavior per step.** If a step's description needs "and" to describe what it does, split it. A step should be completable and independently testable in well under one context window.
4. **Attach a concrete test to every step before any implementation step**, not after. For Domain/Application steps this is a unit or integration test file path; for the final step(s) in a ticket, it's a Playwright spec exercising the behavior end-to-end the way a real user would.
5. **Order by `depends_on`,** not just array position — an implementation agent working from a fresh context window needs to be able to tell what's safe to start without re-deriving the dependency graph.
6. **Every step starts at `"status": "failing"`.** Never pre-mark anything as passing. The whole point of the checklist is that a later agent can't declare victory without the status fields actually reflecting reality.

## Output schema

Write to `tickets/<ticket-id>/trd.json`:

```json
{
  "_instructions": "Implementation agents may ONLY mutate the 'status' field of each step, from 'failing' to 'passing'. Do not edit, remove, reorder, or reword steps. If a step turns out to be wrong or unnecessary, flag it in a new 'blocked' status with a 'blocked_reason' field and stop — do not silently skip it.",
  "ticket_id": "CONC-142",
  "ticket_title": "Reconcile import batch against prior batch by (list_name, scope_id)",
  "acceptance_criteria": [
    "Reconciliation is scoped per (list_name, scope_id)",
    "Manually-added entities (source_import_id = NULL) are immune to reconciliation",
    "Three buckets surfaced: new, existing, removed"
  ],
  "steps": [
    {
      "id": "CONC-142-01",
      "layer": "domain",
      "title": "ReconciliationDiff value object computes new/existing/removed sets",
      "test_type": "unit",
      "test_file": "tests/domain/test_reconciliation_diff.py",
      "description": "Given two sets of entity IDs (previous batch, current batch), returns a ReconciliationDiff with .new, .existing, .removed frozensets. Pure function, no I/O.",
      "depends_on": [],
      "status": "failing"
    },
    {
      "id": "CONC-142-02",
      "layer": "application",
      "title": "ReconcileImportHandler finds most recent prior ImportBatch by (list_name, scope_id)",
      "test_type": "integration",
      "test_file": "tests/application/test_reconcile_import_handler.py",
      "description": "Uses in-memory SQLite. Verifies manually-added entities (source_import_id NULL) are excluded from the removed set even if absent from the current file.",
      "depends_on": ["CONC-142-01"],
      "status": "failing"
    },
    {
      "id": "CONC-142-03",
      "layer": "e2e",
      "title": "Operator sees three-bucket reconciliation view after import",
      "test_type": "playwright",
      "test_file": "e2e/reconciliation.spec.ts",
      "description": "Upload a second batch with the same list_name; assert the UI renders new/existing/removed sections with correct counts.",
      "depends_on": ["CONC-142-02"],
      "status": "failing"
    }
  ]
}
```

## Rules for step granularity

- If you can't estimate a step's test in one sentence, it's too big — split it.
- Domain-layer steps should never mention SQLAlchemy, FastAPI, or any infrastructure concern. If a domain step's description needs one of those nouns, it belongs in a different layer.
- The final step (or steps) in every ticket must be a Playwright e2e spec — this is the step the antagonistic QA verifier will lean on hardest, so don't skip it even for "obviously backend-only" tickets. If there's truly no user-facing surface for a ticket, say so explicitly in that step's description rather than omitting the e2e step silently.
- Don't write more than ~15 steps per ticket. If you're past that, the ticket itself was too large and should have been split further at the `/to-tickets` stage — flag this back to the user rather than plowing ahead with an oversized TRD.

## Handoff

Once the TRD is written, tell the user (or the orchestrator, if invoked non-interactively) which step is first-in-line by dependency order, and stop. Do not begin implementation — that's the orchestrator's job, working one step at a time in its own fresh context window.