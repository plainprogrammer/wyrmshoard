---
name: check-a-changed-table-at-820px
description: A changed table is screenshot at 820px too, not only at phone and desktop widths
metadata:
  type: feedback
---

A `c-table` cell is `nowrap`, and a table of five columns that wraps its cells breaks words and addresses in the middle
between 640 and 899px of container.

**Why:** spec 131's users table read well at 390px and 1280px and broke "Admin" and an email address at 820px; no spec
saw it, since nothing scrolled sideways.

**How to apply:** when a table gains a column or a cell starts to wrap, screenshot it at 820px as well (see
[[headless-firefox-narrow-frame]]).
