---
date: 2026-12-26
spec: "164"
tags: [system-specs, focus, narrow-frame, flaky]
---

# Lesson: a keyboard walk that tabs out of its frame goes on without focus

## Context

Spec 164's proof walks every control of each build screen with Tab and then Shift+Tab, in a narrow iframe, and fails any focused control left under a stuck bar.

## What happened

- The walk at 640 by 360 failed about once in 25 runs: a button sat under the app bar on the way back.
- From 640px no tab bar follows the footer, so the last Tab left the frame. The page then had `document.hasFocus() == false`, and focusing an element from script did not give it back.
- In that unfocused page Firefox scrolled the same Shift+Tab three different ways from one identical state (3 bad in 150). With focus kept in the page, 250 of 250 walks were the same.
- The CSS was right. The test was measuring a page nobody could be using.

## What to do next time

Stop the forward walk on the page's last link and start the backward walk there. Fail every step taken while `document.hasFocus()` is false, so the walk can't quietly run unfocused. Don't retry a flaky focus example before checking where focus is.

## Signals to watch for

A focus or scroll example that fails rarely, only walking backwards, or only at widths where nothing follows the last control.
