---
date: 2026-12-26
spec: "167"
tags: [model-specs, rule-change]
---

# Lesson: an example that stays green can still state the old rule

## Context

Spec 167 changed which radio a refused Add to deck checks: `Deck::Addition#chosen` no longer picks a lone option after a refusal. The brief named one request example that expected the old behaviour.

## What happened

A model example also asserted the old rule, and the planned code would have left it green. It built an addition with a choice that was no longer offered, never called `#save`, and expected the lone option. The first condition planned looked only at errors, which only `#save` adds. The read-only spec review found the example; running the suite would not have.

## What to do next time

When a rule changes, read every example that calls the changed method, not only the ones that fail. For an example that stays green, ask whether what it sets up can happen in the app, and whether what it asserts is still the rule.

## Signals to watch for

A model example that sets an object's input and reads a derived value without the step the app always runs in between.
