---
date: 2026-12-24
spec: "112"
tags: [compose, configuration, spec, upgrades]
---

# Lesson: A new setting's spec says what Compose does with it

## Context

Spec 112 added nine environment variables and a rule that an unknown name under their prefix stops the boot, to catch a
misspelling.

## What happened

Under Compose only the variables `compose.yaml` lists reach the container. A misspelled name in `.env` never arrives, so
the rule can't see it, and an operator who keeps an older `compose.yaml` sets the new variables with no effect at all.
The README claimed otherwise. Two spec review rounds missed it; the implementation review found it.

## What to do next time

For each new setting, say in the spec what each deployment path does with it: what reaches the container under Compose,
what an older `compose.yaml` does after an image-only upgrade, and whether an upgrade note is owed.

## Signals to watch for

A check that depends on the app seeing a variable; an upgrade procedure that pulls the image and keeps the files.
