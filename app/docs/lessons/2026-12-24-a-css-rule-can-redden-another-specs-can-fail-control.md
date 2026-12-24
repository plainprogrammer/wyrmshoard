---
date: 2026-12-24
spec: "113"
tags: [css, testing]
---

# Lesson: An unscoped CSS rule can turn another spec's can-fail control red

## Context

Spec 113 added `overflow-wrap:anywhere` to every `.c-status__message`.

## What happened

Spec 105's control proved its measure could fail by showing that a long status line scrolled sideways. The new rule removed the scroll, so the control went red. It now injects the old value to make the failure.

## What to do next time

Before changing a shared class, search the system specs for controls that depend on the rule being absent, and make each inject the condition itself.

## Signals to watch for

An unscoped rule on a shared `c-*` class, or an example named "can fail".
