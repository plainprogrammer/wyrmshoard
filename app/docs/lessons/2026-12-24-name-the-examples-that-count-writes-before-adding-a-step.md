---
date: 2026-12-24
spec: "119"
tags: [planning, testing]
---

# Lesson: Name the examples that count writes before adding a step to the refresh

## Context

Planning spec 119, which adds a catch-up step and two counters to the daily price refresh.

## What happened

The refresh's specs count every write of the run row, every touch of a walk and every memory sample. The plan review\nfound that three of spec 111's memory examples would fail under the new step, and others depended on the counts too.\nNone of them was about price history. An implementer meeting them unwarned has to guess whether the example or the\nstep is wrong, and may bend the step to get green.

## What to do next time

A plan that adds a step to a job whose specs count its writes, touches or samples names those examples and says how\neach is handled (here: tagged `off`, or the count raised for a named write).

## Signals to watch for

A new slice walk or a new progress field in a job; examples that assert an exact number of statements.
