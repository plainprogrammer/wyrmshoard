---
date: 2026-12-24
spec: "113"
tags: [design-system, spec]
---

# Lesson: Draw every state a shipping issue can reach

## Context

Spec 113, the households design system, written ahead of the issues that build households.

## What happened

The household page was designed for the end of the lane, where a household collection exists. #381 to #383 can ship before #384 makes one, and only the implementation review found that the page before it was undrawn.

## What to do next time

When a design serves several issues, list what exists after each one ships, and draw the page for every such state.

## Signals to watch for

A design lane whose issues merge one at a time, and a page that depends on a record a later issue creates.
