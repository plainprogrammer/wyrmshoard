---
name: run-request-specs-after-markup-change
description: After changing a view's markup or classes, run spec/requests too, not only the system specs
metadata:
  type: feedback
---

After a change to a view's markup or classes, run `bin/rspec spec/requests` as well as the system specs for that page.

**Why:** #536 (2026-12-24) added a modifier class to the collection table. The targeted system specs passed, and four
request examples that matched the literal `<table class="c-table">` were broken; the implementation review found them.

**How to apply:** in a new request spec, match by selector (`page_html.at_css("table.c-table")`), not by a whole tag.
