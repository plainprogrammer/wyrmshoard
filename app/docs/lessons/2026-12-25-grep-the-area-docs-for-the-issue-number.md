---
date: 2026-12-25
spec: none
tags: [documentation, area-docs, issue-fix]
---

# Lesson: An area doc can still list a fixed bug as an accepted limit

## Context

The direct fix for #561 (a sign-in checked just before a password change kept its session), with no spec. Branch
`133-sign-in-rechecks-password`.

## What happened

The tenancy area doc was updated in the sections the change touched: the invariants, the Sign-in table, how a session is
created and the Sources. Its "Accepted limits and open issues" list, about 200 lines further down, still said a sign-in
could keep its session through a reset and named #561. Spec 126 had accepted the window and written it there. Only the
final review found it.

## What to do next time

When fixing an issue, search the area docs for its number before writing the doc change, and retire or rewrite every
place that describes the old behaviour.

## Signals to watch for

A fix for an issue that a spec's review raised, or that a spec accepted as a limit: the acceptance was probably copied
into an area doc.
