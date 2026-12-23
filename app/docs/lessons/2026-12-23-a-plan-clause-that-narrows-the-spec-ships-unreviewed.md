---
date: 2026-12-23
spec: "101"
tags: [sdd, plan, spec, phone, accessibility-of-meaning]
---

# Lesson: A plan clause that narrows the spec ships without the spec's review

## Context

Spec 101 shows a market price on the card page and in the collection table. Story 4 exists so that a non-English
printing priced through its English twin is never read as its own price, which the "English printing" tag prevents.
The plan's task for the table said the phone line under a row's name carries the price "and not the tag, the cell has
it".

## What happened

The spec said only that the cell carries the tag; the "no tag in the phone line" clause was written in the plan, passed
two plan reviews and an implementer, and shipped. The cell is `is-opt`, hidden on a phone, and the phone line is the only
place a price shows there, so at 390 px a Japanese row read "... · JA · $3.10" with the English price unlabelled: the
misreading Story 4 is for. The Opus implementation review caught it as blocking, and a comment that said "the cell has it"
was false at the only width the line shows.

## What to do next time

When a plan task decides something the spec doesn't say, and the decision removes or hides what a story is about (a
label, a warning, a unit), put it to the spec as a decision and an acceptance criterion, and check it against every
width and state where the thing it removes is the only carrier. A "not repeated here" clause needs the answer to "where
else is it shown at this width?".

## Signals to watch for

A plan clause with "not", "no" or "left out" about a label or tag; an `is-opt` or hidden cell that carries the only
statement of a fact; a code comment that justifies an omission with "the other element has it" without naming when that
element is visible.
