---
date: 2026-12-24
spec: "none (issue 536)"
tags: [css, tables, system-specs, fit, measurement]
---

# Lesson: A table row's width depends on the account, not only on the card

## Context

Issue #536, a direct fix: the collection table scrolled sideways at an 800px window.

## What happened

The first fix was measured on the issue's row in GBP and passed its examples. The review calculated, and a measurement
confirmed, that ordinary rows still overflowed by 1 to 34px: a longer currency symbol (`CHF `, `CA$`), the `nowrap`
"No location" cell (wider than the "Location" header) and the finish badge each widen a row.

## What to do next time

Before calling a table width fix done, measure the row across those three as well as the name, place and price, and
seed them in the fit examples. See
[the worst-row lesson](2026-12-23-prove-a-fit-with-the-worst-row-not-a-plain-one.md).

## Signals to watch for

A fit example seeded in one currency, with every lot placed.
