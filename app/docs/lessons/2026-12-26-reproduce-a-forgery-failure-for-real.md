---
date: 2026-12-26
spec: "none (issue #609)"
tags: [testing, csrf, javascript, turbo]
---

# Lesson: a forgery-token failure can be reproduced for real in a system example

## Context

Issue #609, the card scanner's reading answered by Rails' error page at 422. The issue was found by reading and had not been reproduced, and the suite runs with forgery protection off.

## What happened

A throwaway system example switched protection on in an `around` block, before sign-in so the pages carried a token, then made the meta token stale in the page. The scanner's `fetch` got the real 422 `text/html` answer. With the form's hidden `authenticity_token` inputs made stale too, the same example showed that Turbo reloads the page for a form (#612), which reading the script would not have shown.

## What to do next time

Reproduce a token mismatch this way: set `ActionController::Base.allow_forgery_protection = true` in an `around` block that restores it. The committed regression example can still stub `fetch` (spec 157).

## Signals to watch for

"No example can see it, forgery protection is off in the test environment."
