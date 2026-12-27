---
date: 2026-12-26
spec: "164"
tags: [css, focus, firefox]
---

# Lesson: a scroll margin has to cover the stuck part and the control itself

## Context

Spec 164 keeps focused controls clear of the stuck count block and foot bar with `scroll-margin` on the targets. The plan set each margin to about the height of what is stuck.

## What happened

- Firefox leaves a focused control where it is while part of it still shows inside its margins, so a button could stay mostly under the bar.
- Every margin had to be 44px more than planned, the height of a control. Names that wrap to four lines needed more again at the top.
- One focus example, run before the other screens were built, showed this while it was still cheap to change. Five later tasks rested on those margins.

## What to do next time

Size a clearance as the stuck part plus the tallest control that can take focus there. When several screens will rest on a browser behaviour, prove it with one example in the first task that uses it.

## Signals to watch for

A focus criterion met by `scroll-margin` or `scroll-padding` set to exactly the bar's height; a control left partly hidden after Tab.
