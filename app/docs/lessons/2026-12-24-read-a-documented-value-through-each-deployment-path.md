---
date: 2026-12-24
spec: "119"
tags: [deployment, documentation, configuration]
---

# Lesson: Read a documented setting value through each deployment path

## Context

Documenting `WYRMS_HOARD_PRICE_HISTORY` (`off`, `tracked`, `full`) for Compose and Kamal.

## What happened

The README said to add the value under `env: clear:` in `config/deploy.yml`. Unquoted, YAML reads `off` as `false`,\nKamal passes that on as the string `false`, and the app refuses to boot. Every test passed, since none reads the\nvalue the way Kamal does. The implementation review found it.

## What to do next time

For each value an operator may set, follow it through each documented path. In a YAML file, quote the value in the\nexample and say why.

## Signals to watch for

A setting whose values include `off`, `on`, `yes` or `no`, or look like a number or a date.
