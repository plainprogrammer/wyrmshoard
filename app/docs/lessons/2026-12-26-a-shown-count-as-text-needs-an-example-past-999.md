---
date: 2026-12-26
spec: "159"
tags: [forms, concurrency, testing]
---

# Lesson: a shown count compared as text needs an example past 999

## Context

The guards of specs 154 and 159 send what a page showed in a hidden field and compare it with the count the write reads, as text.

## What happened

Spec 159's page writes the same count twice: delimited in a radio's label ("1,000 free") and in plain digits in the hidden field. Every example had 5 copies or fewer, so formatting the hidden value like the label would have passed the suite and refused every send from 1,000 copies up, on each redrawn page too. The implementation review found it; an example with 1,000 copies holds it now.

## What to do next time

When a form sends back a count it showed, write one example at 1,000 or more that sends the form as the page drew it.

## Signals to watch for

A hidden `shown…` field beside a label that uses `number_with_delimiter`; a guard that compares strings.
