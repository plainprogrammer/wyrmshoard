---
date: 2026-12-19
spec: "099"
tags: [claude-code, settings, verification, security]
---

# Lesson: Prove a permission rule with a nested session in a scratch tree, with canaries and controls

## Context

Spec 099 gave `site/` its own `.claude/settings.json`: deny rules on the app's secrets, which a session in `site/` reaches as `../app/config/master.key`. The issue's "done when" was that a session started there is refused a read of them. No RSpec can start Claude Code, and the checkout's own `app/config/master.key` is a real key (`.worktreeinclude` copies it into every worktree), so a probe that read it would expose it the moment a rule failed to match.

## What happened

The reviews of the spec found the first probe plan unsafe and unconvincing: it named the real files, and a refusal alone doesn't show which rule refused, or that the path being outside the session's folder isn't what refused it. The probe that worked ran in a scratch tree outside the checkout: `git init`, a copy of the settings file under `site/.claude/`, canary files (the word CANARY) at the same relative paths (`app/config/master.key`, `app/tmp/local_secret.txt`, `app/tmp/x.pem`), a `README.md`, and a second tree with the same files and no `.claude/`. Each was driven with `claude -p --setting-sources project --output-format stream-json --verbose`, and the tool results were read from the stream, not from the model's summary. The refusals read "File is in a directory that is denied by your permission settings"; the control with no file read "you haven't granted it yet" for all four reads, and `../README.md` read the same in both, so the refusals came from the rules. `ask` rules were shown the same way: `--permission-mode acceptEdits --allowedTools 'Bash(git commit *)'` makes an edit and a commit go through, a workflow edit and `--no-verify` held, and the control tree let those two through. A write under `.claude/` prompts whatever the rules say, so it proves nothing about an `ask` rule.

## What to do next time

To show that a deny or `ask` rule works: build a scratch tree outside the repository with canary files and a copy of the settings, start `claude -p --setting-sources project` in the session folder, read the tool results from `stream-json`, and always run a control (a path no rule names, and the same actions with no settings file). Never aim the probe at a real secret. Keep `rm -rf` out of the setup, which auto mode denies; use a fresh path and `test ! -e`.

## Signals to watch for

A criterion that says a session "is refused" or "is prompted"; a probe plan that names a real secret; a refusal presented without a control; a relative `Read` pattern that must reach a path outside the session's folder (the absolute `//**/` form is the one this probe showed working from `site/`).
