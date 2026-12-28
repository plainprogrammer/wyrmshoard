---
date: 2026-12-27
spec: "none"
tags: [idempotency, jobs, catalog, prices]
---

# Lesson: A skip as "already applied" compares with the last run that wrote

## Context

Wyrm's Hoard's refresh jobs skip a source's file when it is already applied. Both the catalog refresh (#630) and the
price refresh (#632, a direct fix) decided that by finding any past run of the same version and languages.

## What happened

A later run could change what the data held, or what a reader trusted, and the older matching run still caused a skip.
A language removed and added back left the catalog's entries retired, and left a printing with no English twin showing
no price, because `Prices::Reader` reads the languages of the latest finished run. A run that failed part way through
writing had the same effect. Once the price refresh could apply one file twice, a rule in `prices.md` that grouped run
rows by version and languages was wrong too; the implementation review caught it.

## What to do next time

When a job skips work as already done, compare with the latest run that could have written: finished, or failed after
its write point. Pass over runs that wrote nothing. Make the answer agree with whatever a reader takes from the run rows.
When one input can then be applied twice, check every document and query that groups run rows by that input.

## Signals to watch for

- An `exists?` or `.first` over every past run in a skip check.
- A reader that takes the *latest* run beside a writer that asks about *any* run.
- A setting that changes and changes back while the source offers the same file.
