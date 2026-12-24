---
date: 2026-12-23
spec: "103"
tags: [ci, environment, specs, pre-push]
---

# Lesson: `ENV["CI"]` is set by `bin/ci` itself, so it can't tell GitHub from a maintainer's machine

## Context

Spec 103 added a no-key production boot example that skips on a machine holding `config/master.key`. To keep GitHub's
runner from skipping it silently, the first draft made it fail "when `CI` is set".

## What happened

The second spec review found that `ActiveSupport::ContinuousIntegration.run`, which `config/ci.rb` calls, sets
`ENV["CI"] = "true"` for every run. Every maintainer worktree holds the key (`.worktreeinclude` copies it), so the rule
would have failed every local `bin/ci`, and with it the pre-push gate for every code branch, this one included.

## What to do next time

To mean "on GitHub's runner", test `ENV["GITHUB_ACTIONS"]`, which only the runner sets. Use `CI` only for behaviour that is right for a local `bin/ci` run too.

## Signals to watch for

- A spec or script that skips, relaxes or tightens a check "in CI" by reading `CI`.
- A guard whose purpose is to catch a skip on the runner.
