---
date: 2026-12-24
spec: "111"
tags: [spec, formulas, jobs, idempotency]
---

# Lesson: Walk a formula over run counters through retry, partial failure and kill paths

## Context

Spec 111 defines how to read the share of prices that changed or disappeared with a file from the counters each refresh run
stores. The job can fail partway, be retried, or be killed, and each attempt is its own row.

## What happened

The share formulas were wrong three times, each caught by a review: the first counted a retry's rows twice over; the second
lost the changes of a run that failed partway and was never read again; the final review found the share of absent prices
undercounted when an earlier run had removed some before failing. Each formula was right for one finished run.

## What to do next time

Before writing a figure computed from rows, take one file through: one run that finishes; one that fails after writing and is
retried; one killed and re-read; one killed and never re-read. Write down each row's counters and apply the formula to them.

## Signals to watch for

A ratio whose numerator and denominator come from different columns or different rows, in a job that commits in batches.
