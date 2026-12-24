---
name: app-writes-straight-apostrophes
description: UI copy uses straight apostrophes ('), with curly double quotes around names; never tell an implementer to write curly ’
metadata:
  type: project
---

Views, notices and messages write straight apostrophes (`can't`), and curly double quotes around a name (`Added “Goblins”.`). The one `’` in `app/` is a name normaliser, not copy.

**Why:** the spec 113 plan told implementers to use curly apostrophes, and the new documents and previews had to be rewritten.

**How to apply:** check the live strings before a plan or brief states a typographic rule.
