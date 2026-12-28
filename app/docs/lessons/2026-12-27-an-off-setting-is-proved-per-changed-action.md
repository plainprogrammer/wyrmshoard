---
date: 2026-12-27
spec: "174"
tags: [testing, hosted-mode, query-bounds]
---

# Lesson: A promise about a setting that is off is proved per changed action

## Context

Spec 174 promises that with hosted mode off no page and no write runs a query it did not run before (AC-6.3).

## What happened

The query specs covered adds, pages and imports. A later task put a full-household check in front of creating an
invitation code, reading the household before anything asked the mode. Every spec passed; only the implementation review
saw the extra read.

## What to do next time

List the actions a change touches, not the ones the feature is about, and give each an example with the setting off.
Ask the setting before the read: `household = ... if Hosted.on?`.

## Signals to watch for

A `before_action` or a pre-check added to an existing controller for a behaviour that only some instances have.
