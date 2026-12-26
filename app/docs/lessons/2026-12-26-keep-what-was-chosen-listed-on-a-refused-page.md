---
date: 2026-12-26
spec: "154"
tags: [forms, select, refusal]
---

# Lesson: a redrawn select keeps what was chosen

## Context

Spec 154 made Move copies refuse a form sent twice and draw its page again from the lot as it now is (#594).

## What happened

The page's To field leaves the lot's own place out. After a first send had moved every copy, the redrawn page would have left out the destination the person had chosen, because the lot was now there. A select with no matching option falls back to another one, so one more press would have moved the lot somewhere nobody picked. The spec review caught it before any code.

## What to do next time

When a refused page is redrawn from current data, list every value the person had chosen, even one a fresh page would leave out, and let the write refuse it in words.

## Signals to watch for

A form whose options are filtered by the record's current state, redrawn after a 422 that the record's change caused.
