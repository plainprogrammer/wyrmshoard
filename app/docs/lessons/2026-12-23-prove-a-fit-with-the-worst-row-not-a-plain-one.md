---
date: 2026-12-23
spec: "101"
tags: [css, tables, system-specs, fit, measurement]
---

# Lesson: Prove a table fits with the worst row, not a plain one

## Context

Spec 101 added a Market column to the collection table, which already sized its name column for widths of 640 to 699 px
(issue 208) and its place column from 700 px (spec 048). The column was first hidden for a container of 640 to 799 px
because the existing fit specs failed there, and the docs said "from 800 px the column fits".

## What happened

The fit examples seeded lots with no price paid and a 14-character name. A tagged price in a GBP account, a place, a
paid price of 12.00 and a name such as "Swords to Plowshares" needed about 860 px of table, 55 px over a 805 px container
at a 900 px frame, so the table scrolled sideways although every example was green. The first fix (let the tag wrap)
only moved the failure by 22 px; the review computed the rest from the CSS, and measuring the real worst row set the
band at 899 px. The same row also overflows by 45 px at an 800 px frame with the new column hidden, which predates the
feature and is issue 536: the old specs had never seeded a long name together with a place.

## What to do next time

A claim of the form "from N px it fits" needs an example that seeds every variable-width cell at a realistic worst
value at once (longest name, place, price paid, the longest price text with its currency code, any tag), measured at the
first width the claim names, and the measured numbers (table, container, min-content) go in `verification.md`. Prove it
can fail by moving the bound. A comment or doc that says "the widest row" must be that row.

## Signals to watch for

A fit or overflow example whose lots come from the default factory; a doc that says "fits at N px" with no number; a
breakpoint chosen as the first width at which the old specs pass.
