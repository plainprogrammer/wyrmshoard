---
date: 2026-12-24
spec: "116"
tags: [import, security, sqlite, validation]
---

# Lesson: bound an uploaded string before a pattern, a query or a conversion

## Context

Spec 116 added wish rows to the import preview. Its tests gave hostile files bad types, missing keys and wrong values, and every one became a problem row. The final review then made the preview raise with two files whose values were only odd in size or content.

## What happened

- A query with more than 999 bind parameters is run again by Active Record with the values quoted into the statement, and SQLite refuses a quoted U+0000 (`unrecognized token`). One `source_id` holding U+0000 in a slice of 1,000 raised.
- `json_schemer` runs `pattern` even after `maxLength` has failed. A backtracking pattern on a note of millions of characters raised `Regexp::TimeoutError` (Rails sets 1 s).
- `String#to_i` on a price of 28 million digits, which its pattern accepts, took about a minute.

Lots and proxies have the first and third faults on `main`, and place names the second (spec 116 `verification.md`).

## What to do next time

Before an uploaded string reaches a pattern, a query or a number conversion, bound it: cut or refuse by length first, and leave out of a lookup any value that can match nothing. A test with one bad value is not enough: give the lookup more than 999 values, and make the long value long enough to hit the timeout.

## Signals to watch for

A schema with `maxLength` beside `pattern`; a `where` over values read from a file in slices of 1,000; `to_i` on a string whose length the format does not limit.
