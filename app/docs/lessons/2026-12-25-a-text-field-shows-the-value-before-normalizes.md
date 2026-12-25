---
date: 2026-12-25
spec: "143"
tags: [rails, forms, models]
---

# Lesson: a text field shows the value from before `normalizes` ran

## Context

Spec 143, the household's Rename page. `Household` strips its name with `normalizes`, and a refused save draws the page again with what was sent.

## What happened

`form.text_field :name` filled the field from the value before the type cast, so a refused name of three spaces came back as three spaces, though the model held the empty name and said "Enter a name.". The page looked right for every other input. Only an example that sent spaces caught it.

## What to do next time

On a form over a `normalizes` attribute, pass `value: record.attribute` to the field, and give the refusal examples one input that normalising changes.

## Signals to watch for

`normalizes` on an attribute that has a form, and a field that is drawn again after a 422.
