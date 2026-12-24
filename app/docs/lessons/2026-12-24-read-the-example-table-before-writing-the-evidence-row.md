---
date: 2026-12-24
spec: "111"
tags: [verification, testing, evidence]
---

# Lesson: Read the example table before writing the evidence row

## Context

Spec 111's `verification.md`, written after the last task, one row per acceptance criterion with the examples that prove it.

## What happened

The row for AC-3.1 said the largest memory sample was tested at the start, at a batch and at a removal slice. The example's
table had two places, a batch and a removal slice. The row was written from the plan's list of cases and the criterion's
wording, not from the spec file. The implementation review found it: a `memory_at_start` that skipped the peak would have
passed the whole suite, and the record said otherwise.

## What to do next time

Write each evidence row with the example open: name the case the file has, and for a criterion that lists places or cases,
match them one by one against the table. A grep for the criterion's number finds the example, not what it covers.

## Signals to watch for

A criterion with "at least at each …", "the largest", or a list of positions; a row that reads like the criterion restated.
