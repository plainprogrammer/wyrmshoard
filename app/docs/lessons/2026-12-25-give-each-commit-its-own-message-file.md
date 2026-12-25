---
date: 2026-12-25
spec: "143"
tags: [git, agents]
---

# Lesson: give each commit its own message file

## Context

Spec 143, committing one task at a time with `git commit -F <file>`, the file written and the paths staged by an earlier chained call.

## What happened

The chain failed at its first command, so it neither rewrote the message file nor staged. The files had been staged by the next call, and the commit took the previous task's message, still in the file. It was unpushed, so an amend fixed it.

## What to do next time

Name a new message file for each commit, so a chain that failed leaves a missing file, not the last step's words. Read the exit code of the preparing call before the commit call.

## Signals to watch for

One scratchpad file reused for every commit message, and a `&&` chain that writes it.
