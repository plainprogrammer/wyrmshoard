---
name: merge-one-line-paragraphs-by-sentence
description: When merging main conflicts inside a one-line paragraph (CLAUDE.md, the specs index, area docs), merge it sentence by sentence
metadata:
  type: feedback
---

A merge of `main` conflicts on whole lines, and `CLAUDE.md`, the specs index and the area docs hold paragraphs and table rows
of one line each, so two branches that added different sentences show as one unreadable conflict. Take the three versions
(`git show :1:path`, `:2:`, `:3:`), put a marker and a newline after each `. `, `; ` and `| `, run `git merge-file --diff3` on
them, and remove the markers. On spec 116's merge this left one real overlap in an area doc and three index cells.

**Why:** resolving a long line by eye risks dropping a sentence the other branch added.

**How to apply:** after rejoining, search for `<<<<<<<` anywhere in the line, not only at its start: a conflict marker that
follows a split point is joined to the sentence before it.
