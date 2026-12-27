---
date: 2026-12-26
spec: "163"
tags: [specification, scanner, review]
---

# Lesson: a step that narrows a set must define its words over the wider one

## Context

Spec 163 added a language step after the scanner's reading: it swaps each read printing for one in the sitting's
language, chosen among the card's searchable printings.

## What happened

The spec defined "twin" and "no printing" over searchable printings. The reading offers more than that: a collector line
can resolve to a token or an art card, which is active and not searchable. So an English token in an English sitting
would have said "No English printing of this card." Two rounds of spec review and two of plan review passed it. The
implementer of the selection tasks found it while reading what reaches the step, and the spec was patched (1.0.3).

## What to do next time

When a new step filters or replaces what an earlier step produces, write its terms over the earlier step's whole output,
and say what happens to an item the filter would never have chosen itself. In review, compare the query that produces
the input with the query the step chooses from, scope by scope.

## Signals to watch for

A later step using a narrower scope (`searchable`, `kept`, `active`) than the step feeding it, and a sentence on screen
that asserts something does not exist.
