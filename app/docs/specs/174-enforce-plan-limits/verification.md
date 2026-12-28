# Verification: 174 A Plan's Limits Are Enforced

## Implementation review

SPEC-ALIGNED, after one fix pass over the findings below (the review itself answered SPEC-ALIGNED WITH FINDINGS).

A read-only Opus subagent read HEAD `66176fff` against base `dbd6c474` on 2026-12-27 and ran no specs: no Critical
finding, one Important and five Minor. It found every way a new printing can come to exist in a household judged as the
spec says, no edit, move, removal, deck or export path restricted, every sentence as the spec words it, and nothing an
admin learns of a collection. Fixed in `2aa9877f`, each behaviour change with an example that failed first:

- Important: with hosted mode off, asking for an invitation code read the household once more than before (AC-6.3).
- Minor: the recount after a write used the household loaded with the session; an example did not prove that a count is
  stored only while none is; three writers' comments did not name the refusal; four comments were unwrapped or unclear.

The fifth Minor was this file's missing evidence, below. The review ran once; the fix pass was not reviewed again.

## Evidence

| Criteria | Examples |
|---|---|
| AC-1.1 to AC-1.6, AC-5.2, AC-5.4 (the banner) | `spec/requests/entry_limit_banner_spec.rb`, `spec/helpers/entry_limit_helper_spec.rb` |
| AC-1.7 (the banner on a phone) | `spec/system/entry_limit_banner_spec.rb` |
| AC-2.1 to AC-2.6, AC-5.1 (the six adds) | `spec/requests/entry_limit_adds_spec.rb`, `entry_limit_ways_spec.rb`, `entry_count_spec.rb` |
| AC-2.7, AC-2.8 (the gate, two at once) | `spec/models/household/entry_limit_spec.rb`, `entry_limit_racing_spec.rb` |
| AC-2.9 to AC-2.13 (imports) | `spec/requests/entry_limit_import_spec.rb`, the model spec above |
| AC-3.1 to AC-3.5 (never restricted) | `spec/requests/entry_limit_unrestricted_spec.rb` |
| AC-3.6 to AC-3.9 (Undo) | `spec/requests/entry_limit_undo_spec.rb` |
| AC-4.1 to AC-4.7 (a full household) | `spec/requests/entry_limit_members_spec.rb`, `spec/models/household/joining_spec.rb` |
| AC-5.3 (the recount task) | `spec/tasks/households_rake_spec.rb` |
| AC-6.1 to AC-6.3 (hosted mode off, query cost) | the specs above in both modes, `spec/requests/entry_limit_queries_spec.rb` |

Runs on 2026-12-27: `bin/ci fast` (every spec outside `spec/system/`) at `66176fff`, 7,834 examples, 0 failures, 1
pending; `bin/ci checks` at the same commit, passed; after the fix pass, the household, limit and count specs, 509
examples, 0 failures. The full suite, system specs included, runs in the pre-push hook and on GitHub, and its result is
in the pull request.

## Screenshots

Factory data, taken in headless Firefox: a Free household of one with 550 printings. The banner is on the Locations
page; the refusal is the add form after an add of a new printing. Phone shots are a 390px frame.

| | Light | Dark |
|---|---|---|
| Banner, 390px | [shot](screenshots/banner-390-light.jpg) | [shot](screenshots/banner-390-dark.jpg) |
| Banner, 1280px | [shot](screenshots/banner-1280-light.jpg) | [shot](screenshots/banner-1280-dark.jpg) |
| Refusal, 390px | [shot](screenshots/refusal-390-light.jpg) | [shot](screenshots/refusal-390-dark.jpg) |
| Refusal, 1280px | [shot](screenshots/refusal-1280-light.jpg) | [shot](screenshots/refusal-1280-dark.jpg) |

The purple of "Add a location" in the refusal shots is a visited hint link with no style of its own, from before this
feature (#640).

## Not verified

- `script/upgrade/seeds/next.rb` as changed: only `bin/upgrade-smoke` runs it.
- The `households:recount` commands `README.md` gives for a container.

## Query budget

Statements each request ran in hosted mode beyond the same request with hosted mode off, counted by
`spec/requests/entry_limit_queries_spec.rb` (cached statements, schema lookups and transaction statements left out).
"Limited" is Free; "no limit" is Family. Measured 2026-12-27.

| Request | Limited | No limit | Made of |
|---|---|---|---|
| A page of a collection, count stored | 1 | 1 | the banner's read of the household |
| A page of a collection, nothing stored | 3 | not measured | the read, the counting store, the read of what was stored |
| A copy merged into a held lot | 1 | 2 | the read after the write; with no limit also the write that forgets the count |
| An add of a held printing as a new lot | 3 | 3 | limited: the gate's household lookup and "held?", the read after; no limit: the lookup, the read, the forgetting |
| An add of a new printing | 5 | 3 (2 with nothing stored) | limited: lookup, "held?", live count, the read and the write after; no limit: lookup, read, forgetting |
| A write that adds nothing (a new place) | 1 | 2 | the read after; with no limit also the forgetting |
| An import preview | 4 | 4 | limited: lookup, the household's lot keys, the read after, the page's banner; no limit: lookup, read, forgetting, banner |
| An import apply (count unchanged) | 3 | 3 | limited: lookup, lot keys, read after; no limit: lookup, read, forgetting |
| A bulk removal | 3 | 3 | the count before the removal, the read after, the write or the forgetting |
| A bulk removal's Undo | 4 | 3 | limited: lookup, the household's printing ids, read after, write; no limit: lookup, read, forgetting |

Against the spec's Performance table: every figure is within the sum of the rows that apply to the request (the row for
the action, the row for "after a non-`GET` request" and, where the answer draws a page, the row for a page).
With hosted mode off, no statement of an add or a page names `households`, and no count is stored (AC-6.3).

## Distillation

2026-12-27, before the merge. The area docs tenancy and accounts, collection and lots, data portability and scanner state
the rules this spec established, each with a Sources line and a Distillation log row; the design system's `StatusMessage`,
`HouseholdPage` and `ImportPreview` documents do. The index marks the spec Frozen with its plan's retirement owed, with
its supersessions in both directions, and the spec has its frozen line. `CLAUDE.md`'s Project Status phrase was updated.
No decision needed an ADR.

