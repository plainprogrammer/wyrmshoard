---
date: 2026-12-26
spec: "148"
tags: [rails, models, testing]
---

# Lesson: `normalizes` also runs on `update_column` and `update_all`

## Context

Spec 148, the rule for a user's and a household's name. Its Story 6 is about names stored before the rule, so the specs had to put such a name in a row.

## What happened

The specs wrote it with `update_column`, which skips validations but not `normalizes`: the type normalises on serialise as well as on assignment. The "stored" name was trimmed on its way in, so an example that should have been refused saved, and the others would have passed while proving nothing about an old name.

## What to do next time

When a spec needs a stored value that the attribute's normalising would change, write it in SQL (`spec/support/name_helpers.rb`), and add an example that the row holds it byte for byte.

## Signals to watch for

A `normalizes` attribute, and a test or a data fix that means to store exactly what it was given.
