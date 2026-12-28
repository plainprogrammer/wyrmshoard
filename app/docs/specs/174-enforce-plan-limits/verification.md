# Verification: 174 A Plan's Limits Are Enforced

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
