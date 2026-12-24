---
date: 2026-12-24
spec: "117"
tags: [rails, parameters]
---

# Lesson: Read a request parameter as text before a URL helper

## Context

Spec 117 (Got it): the chooser's set and page carried on to the form's address and its links.

## What happened

The views passed `params[:set].presence` straight to a URL helper. An address with a nested value (`set[a]=b`) makes that an
`ActionController::Parameters`, and the helper raises on unpermitted parameters: a 500. The final review found it by reading.

## What to do next time

Read a carried parameter once in the controller as text (`params[:set].to_s.presence`) and give the views that value. Give it
a request example with a nested value.

## Signals to watch for

`params[...]` inside a view, or passed to a `*_path` helper.
