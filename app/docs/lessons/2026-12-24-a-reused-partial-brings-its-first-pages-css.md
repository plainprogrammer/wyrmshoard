---
date: 2026-12-24
spec: "124"
tags: [design-system, css]
---

# Lesson: A reused partial brings the CSS written for its first page

## Context

Spec 124, the wish list's market price, which reused the collection table's source and date note under the list.

## What happened

The note's class had a hide rule meant for the collection table's 640 to 899px band. The rule named the class alone, so it
would have hidden the wish list's note at those widths too. The rule was narrowed to a note that follows the table.

## What to do next time

Before reusing a partial on another page, search the stylesheets for each class it renders, and give the new page a width
test that asserts the part is shown.

## Signals to watch for

A `display:none` whose selector names a partial's class without the page or component it was written for.
