---
date: 2026-12-24
spec: "110"
tags: [process, roadmap, subagents]
---

# Lesson: check each changed line of a ruled document against the ruling

## Context

Spec 110, recording the ruling that wishlists are in 1.0 in the roadmap and the north star.

## What happened

The implementer was asked to change what put wishlists after 1.0, and also rewrote the north star's market-prices line,
because it was out of date since an earlier ruling. The north star changes only on the maintainer's ruling, so the line was
restored and reported instead.

## What to do next time

After a delegated edit of `docs/north-star.md` or the decision log, read the diff line by line and ask which words of the
ruling cover each one. Restore any line none of them covers, and report it as owed.

## Signals to watch for

A report that says a document "also" or "now" says something, or a diff of a ruled document with more hunks than the task named.
