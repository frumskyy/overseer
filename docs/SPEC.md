# Timetracking App — Spec

Consolidated design decisions resulting from grilling the original idea in `BRIEF.txt`. This is the shared understanding to build from.

## Overview

A lightweight, single-user timetracking desktop app. Time is tracked at a flexible timeslot level — a given ticket/task can have many timelog entries across a day, week, or month. The app has no server and no hosted backend; instead, a spreadsheet (local Excel file or Google Sheets) acts as the cross-machine sync mechanism and as a deliberate fallback interface for when the app itself isn't available.

## Platform

Electron desktop app.

## Storage & Sync

**Pluggable storage abstraction**, built in from day one — every backend implements the same "read all rows / write all rows" interface.

- **v1 backends**: local Excel file, Google Sheets.
- **Deferred**: SharePoint with corporate credentials. Feasibility depends on the target org's Azure AD app-registration policy, which is outside our control — build against the same abstraction later rather than blocking v1 on it.
- **Local cache**: all writes land in a local cache instantly (fast, works fully offline). The cache syncs to whichever backend is active rather than writing through live on every change.
- **Backend switching**: supported as a migration — read all rows from the old backend, write them to the new one, then flip which backend is active. Cheap to build since it reuses the same interface every backend already implements.

### Sync model: 3-way merge

The spreadsheet/file is not just a sync channel — it's a deliberate **fallback interface**. The user expects to open and edit it directly by hand on a machine where the app itself isn't available, then have those edits merge back in later. This rules out simpler models (app always overwrites the backend, or the backend always overwrites the app) and requires a real 3-way merge, uniform across both backends:

- The local cache remembers the **last-synced snapshot** of each row.
- On sync: diff local cache vs. snapshot (what changed locally) and backend vs. snapshot (what changed externally).
- Non-overlapping changes auto-merge with no prompt.
- A row changed on **both** sides since the last sync is a true conflict — surfaced with a "keep mine / keep external" choice.

### Row identity: hidden `_row_id` column

Each row carries a UUID in a **genuinely hidden** column (native hide-column feature in both Excel and Sheets), so merge logic matches rows by ID rather than position — reordering, inserting, or sorting rows by hand doesn't break sync. This scheme must be documented in-repo (column name, format, semantics of blank/duplicate/missing values) so it's troubleshootable by hand.

Edge cases:

| Situation | Behavior |
|---|---|
| Row has no `_row_id` (added by hand externally) | Treated as new. App generates a UUID and writes it back. No prompt — this is the expected fallback-editing workflow. |
| A previously-synced row's ID is missing from the backend | External deletion. Honored silently if not also edited locally since last sync. If also edited locally, surfaced as a conflict: keep the edit (restores the row) or confirm the deletion. |
| Two rows share the same ID (e.g. copy-pasted row) | First (top-most) occurrence keeps the ID; later occurrence(s) get a fresh ID and are treated as new rows. No prompt. |

## Data Model

Per timelog entry:

| Field | Notes |
|---|---|
| Ticket / Ref ID | Freeform text with autocomplete against previously-used values. No enforced/managed list — keeps entry low-friction while still nudging toward consistent IDs for rollups. |
| Description | Freeform text. |
| Start time | Optional. |
| End time | Optional. |
| Duration | Derived as `end − start` and **locked/read-only** whenever either start or end is filled. Becomes manually editable only once both start and end are cleared. Prevents a manual value silently disagreeing with the displayed times. |
| Logged externally (Y/N) | Per-entry, all-or-nothing — no partial/split amounts. A ticket partially logged externally is represented as multiple rows, one marked Y and one N. |

**Overlapping timeslots** on the same day (e.g. two entries with overlapping start/end ranges) are **warned, not blocked** — real interruptions happen, but the user should be alerted since overlaps inflate the daily "time recorded" total.

## Editing & Deletion

Any historical entry is freely editable or deletable, no matter its age — no time-based locking. A confirmation prompt is shown on delete only (destructive/irreversible); edits require no confirmation.

## Dashboard

- **Daily / weekly / monthly totals**, each showing **time recorded** (sum of all entries in the period) vs. **time logged** (sum of entries flagged Y — i.e. actually pushed into an external system).
- **Goals** are optional and independently configurable at each level (day/week/month). No auto-derivation between levels — three plain numbers, none implied by another. When a goal is set, the dashboard shows hours remaining or a "goal met" state; when unset, nothing is shown for that level.
- Daily goal is a **single flat number** (not per-weekday) — simplest model that matches the independent-fields approach.

## Reporting by Ticket

- A filter on the main timelog table, scoped to one ticket ID, with a live running total.
- A separate **Summary tab** listing every ticket touched in the selected period with its total — no need to filter one ticket at a time.
- No CSV/export in v1 — the underlying spreadsheet backend already serves that purpose directly.

## Scope

Strictly single-user: no accounts, no login, no multi-tenancy. The only "identity" involved is whatever credential is needed to reach the active storage backend (e.g. a Google OAuth token, or plain filesystem access to a local Excel file). The app itself is freely distributable — another person would run their own copy pointed at their own storage.

## Deferred / Future

- SharePoint storage backend (corporate credentials).
- Direct write-back integrations to external platforms (e.g. auto-logging time to Jira). Keep the storage/data layer abstracted so an "external logger" plugin could hook in the same way the spreadsheet backends do.
- CSV/Excel export from within the app.
