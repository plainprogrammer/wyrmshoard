---
date: 2026-12-26
spec: "154"
tags: [request-specs, forms, hidden-fields]
---

# Lesson: a hand-built post can't show that a page sends its guard field

## Context

Spec 154 added hidden fields for what a page showed, which its write judges. A send without them is not checked (#594).

## What happened

The request specs of these routes build their params by hand. All of them pass whether or not the page has the hidden fields, and with a field missing the guard is silently off.

## What to do next time

For a behaviour that depends on what a form carries, `get` the page, collect its form's inputs and selected options, and post those (`drawn_form` in `spec/requests/moves_sent_twice_spec.rb`).

## Signals to watch for

A hidden field whose absence the server accepts: a shown value, a stamp, a token of what the page saw.
