---
date: 2026-12-24
spec: "116"
tags: [import, security, validation, testing]
---

# Lesson: bound every string a regexp reads, and assert what it is handed, not how long it took

## Context

A direct fix of spec 116, the day it merged: `main` failed twice on "refuses a price of millions of digits without converting it" with `Regexp::TimeoutError`, though the pull request's own runs had passed.

## What happened

- Spec 116 learned to [bound an uploaded string before a pattern](2026-12-24-bound-an-uploaded-string-before-a-pattern-a-query-or-a-conversion.md), and applied it to the field that had raised (the note), not to `max_price`, whose pattern read all 30,000,000 digits.
- Its test held the whole preview to 20 seconds. A fast machine finished the pattern within the 1 s regexp timeout, so the test passed; a slow runner, and a loaded Mac, did not.
- After the schema check was bounded, the review found the same string class one step later: the preview's line runs `humanize` and `presence`, whose regexps have the same timeout.

## What to do next time

When one field needs bounding, bound every field under every pattern, and follow each value to the view. To prove it, assert the length of what the validator or the helper is handed, which fails the same way on any machine. A wall-clock bound proves nothing about a timeout.

## Signals to watch for

A test about a hostile size that asserts elapsed time; a fix that names one field of a row; `humanize`, `presence`, `squish` or `strip`-like calls on text read from a file.
