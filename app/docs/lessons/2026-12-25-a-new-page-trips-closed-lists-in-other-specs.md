---
date: 2026-12-25
spec: "132"
tags: [planning, guard-specs]
---

# Lesson: A new page trips closed lists in specs outside its own files

## Context

Plan review of spec 132, a new admin page with its own controller.

## What happened

`spec/requests/drawn_for_spec.rb` lists, with `eq`, every controller that acts on no collection. A new `AdminOnly`
controller fails it, and no task of the plan edited it or ran it: it would have surfaced only at the full run.
`spec/requests/admin/navigation_spec.rb` compares the admin links as exact lists in the same way.

## What to do next time

When planning a new controller or navigation link, search `spec/` for closed lists (a sibling controller's name, a
sibling path helper), put each file in the task that adds the page, and run it in that task.

## Signals to watch for

A new controller, especially one that includes `AdminOnly`. A new item in the account menu or More.
