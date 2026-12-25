---
name: no-forced-index-for-a-small-linear-read
description: Don't name an index in a statement to save a small linear read; accept it and record the figure and the query plan in the area doc (spec 125 Gate A)
metadata:
  type: feedback
---

Don't force an index by name (`INDEXED BY`) to save a small read that grows linearly and runs rarely. Accept the cost, and record the measured figure and the plan SQLite chose in the area doc, so a later regression can be seen.

**Why:** ruled at spec 125's Gate A (coordinator under the maintainer's delegation, 2026-12-24), against my recommendation: a forced index breaks the query if the index is ever renamed, and the saving was about 15 ms once a day.

**How to apply:** when a plan reads more than it needs, weigh how the cost grows and how often it runs before pinning a plan. A cost that grows with the square of the catalog, or per slice, is another matter: spec 119 keeps `NOT INDEXED` for those (`docs/architecture/prices.md`).
