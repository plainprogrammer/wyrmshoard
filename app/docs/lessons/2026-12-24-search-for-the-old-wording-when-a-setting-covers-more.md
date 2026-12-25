---
date: 2026-12-24
spec: "125"
tags: [documentation, specification, configuration]
---

# Lesson: When a setting covers more, search for the words that said what it covered

## Context

Writing spec 125's document criterion, when `tracked` price history grew from owned printings to owned and wished ones.

## What happened

The criterion listed the documents from memory. It missed three texts that the change made false: the header comment of
`compose.yaml`, a class comment in `Prices::Refresh`, and the lines a frozen spec (119) records as owed for
`config/deploy.yml`, which the maintainer would have pasted as they stood. The spec review found all three.

## What to do next time

Before writing the criterion, search the whole repository for the old wording ("owned cards", the setting's name), and
include deployment files, code comments and the owed notes of earlier specs. A frozen spec isn't edited: the new spec
records the corrected lines.

## Signals to watch for

A change that widens or narrows what an existing setting, level or word covers.
