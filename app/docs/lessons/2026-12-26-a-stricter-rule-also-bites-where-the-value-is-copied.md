---
date: 2026-12-26
spec: "148"
tags: [models, validation, testing]
---

# Lesson: a stricter rule on an attribute also bites where its stored value is copied

## Context

Spec 148 made the rule for a user's name stricter and left stored names as they were, judged only when they change.

## What happened

A departure from a household builds a new household named from the stored user name. That is a new record, so it was judged in full: an old name the rule refuses would have blocked leaving and removal. `Household.of_one` now leaves the refused characters out. Two specs that forced a departure to fail with a blank stored name also stopped failing, because an unrelated save no longer judged the name.

## What to do next time

Before tightening a rule on an attribute, find every place its stored value goes into a new record or another validated field, and every spec that uses an invalid stored value to force a failure.

## Signals to watch for

A validation that runs only on change, and a method that builds one record's attribute from another's.
