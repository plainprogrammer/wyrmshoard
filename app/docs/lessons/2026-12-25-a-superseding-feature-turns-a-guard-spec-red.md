---
date: 2026-12-25
spec: "139"
tags: [planning, specs, tests]
---

# Lesson: a feature that supersedes "still to come" turns a guard spec red

## Context

Spec 139 built the move between a member's collection and the household's, which earlier specs had left for later.

## What happened

`spec/requests/households_reads_spec.rb` asserted that no page says "Move to household" or "Move to my collection". Neither the plan nor two rounds of review traced it, and `bin/ci fast` failed on it after every task had passed its own files.

## What to do next time

When planning a feature, grep `spec/` for the new labels and for comments that say the feature is still to come, and name each such spec in the task that adds the words.

## Signals to watch for

`not_to include` or `have_no_text` of a label the feature introduces; "still to come" in a spec's comment.
