---
date: 2026-12-25
spec: "127"
tags: [upgrades, sessions]
---

# Lesson: a flash written by one release is read by the next

## Context

Spec 127: the end of a scanner sitting kept its count of cards in `flash[:sitting_summary]`, and now keeps the whole
sentence, written where the sitting was.

## What happened

The flash lives in the session cookie, so a sitting ended just before an upgrade is shown by the new release. It would
have read as a bare "3". The final review found it; the plan and the suite had not, since each example writes and reads
with one version of the code.

## What to do next time

When a flash or session key changes type or meaning, read the old shape too, or take a new key. Pin it with an example
that writes the old value into the session.

## Signals to watch for

A diff that changes what is assigned to a `flash` or `session` key that already existed in a release.
