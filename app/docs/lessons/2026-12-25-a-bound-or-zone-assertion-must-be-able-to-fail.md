---
date: 2026-12-25
spec: "132"
tags: [testing, time-zones, query-bounds]
---

# Lesson: A bound or zone assertion must be able to fail

## Context

Plan review of spec 132, the price refresh log. The plan pinned "at most 31 run rows loaded" and "days are UTC dates".

## What happened

Both planned examples would have passed against broken code. `instantiation.active_record` fires once per result set
and carries `record_count`, so a subscriber that counts events sees 1 for a 200-row load. The app's zone is UTC, so
`started_at.to_date` is already the UTC date, and the usual builder gave `run_on` the same day as `started_at`.

## What to do next time

Sum `payload[:record_count]` for the class, and assert the exact figure so the counter is known to see rows. For a date
rule, run the example inside `Time.use_zone` of a zone far from UTC, pass a zoned time, and give any other date field a
value that disagrees.

## Signals to watch for

An assertion of "at most N" with no run that shows N. A UTC rule tested in an app whose zone is UTC.
