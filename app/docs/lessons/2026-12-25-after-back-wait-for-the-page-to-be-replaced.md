---
date: 2026-12-25
spec: none
tags: [system-specs, turbo, back-navigation, flaky]
---

# Lesson: After `page.go_back`, wait for the page to be replaced, not for how it looks

## Context

The fix for #573, a flake in `spec/system/households_spec.rb` (branch `136-household-back-spec-wait`).

## What happened

The helper went Back and asserted the h1 and the absence of the confirmation. The page it started from already had both,
so it returned before Back had landed, and the example typed into a page that was about to be replaced. Another of its
three uses passed with Back removed altogether. Holding Turbo's render, or running Back at the form's submit, did not
reproduce the failure; only a Back that landed about 30 ms late did (10 ms and 60 ms passed).

## What to do next time

Mark the page before going Back and wait for the mark to go: call `wait_for_turbo_idle` (so that a visit still on its
way doesn't take the mark with it), set `document.body.dataset.beforeBack`, call `page.go_back`, expect no
`body[data-before-back]`, call `wait_for_turbo_idle` again, then assert the destination. To reproduce such a flake, replace
`page.go_back` in an uncommitted copy with `setTimeout(() => history.back(), N)` run in the page, and sweep N.

## Signals to watch for

An assertion after `go_back` that was already true before it, and a later step whose typing or click "did nothing".
