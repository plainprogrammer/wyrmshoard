---
date: 2026-12-23
spec: "102"
tags: [rails, initializers, rspec, vacuous-spec]
---

# Lesson: A spec for an initializer loads the initializer

## Context

Spec 102's AC-1.2 said hosted mode is off in the test environment whatever `WYRMS_HOARD_HOSTED` is in the process.
`config/initializers/hosted.rb` sets `Rails.configuration.x.hosted` once, in `after_initialize`, and takes the
variable only outside the test environment.

## What happened

The first example stubbed `ENV` inside the example and checked `Rails.configuration.x.hosted`. The initializer had run
at boot, long before the stub, so the example passed whatever the initializer did: deleting `!Rails.env.test? &&` from
it left the spec green unless the variable was really exported. The Opus review caught it.

## What to do next time

To prove what an initializer does with the environment, stub `ENV` (and `Rails.env`) and `load` the initializer file
again inside the example: an `after_initialize` block added after boot runs at once. Restore the configuration in an
`ensure`, and mutation-check the spec by removing the guard under test and seeing it fail. Also assert the exact value
(`be(false)`), not nil or empty, because an unset `config.x` key answers empty options.

## Signals to watch for

An example that stubs `ENV` and then reads configuration set at boot; a criterion "verified by reading" that a re-load
could turn into a spec; a spec that passes before the initializer exists.
