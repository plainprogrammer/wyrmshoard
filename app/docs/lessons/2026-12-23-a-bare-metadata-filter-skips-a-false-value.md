---
date: 2026-12-23
spec: "102"
tags: [rspec, test-support, metadata, vacuous-spec]
---

# Lesson: A bare RSpec metadata filter skips a false value

## Context

Spec 102 (hosted mode, #392) added test support: `:hosted` turns hosted mode on for an example and `hosted: false`
turns it off, through `config.around(:each, :hosted)`, as `:public_catalog` does for the open catalog.

## What happened

RSpec matches a bare symbol filter against a metadata value by comparing the value with `true`, so
`MetadataFilter.filter_applies?(:hosted, true, { hosted: false })` is false: the hook never ran for `hosted: false`.
The mode is off by default, so every example for the off branch passed, and so did the "when not hosted" half of the
`in_both_hosted_modes` macro. The Opus implementation review found it by running the filter; the suite could not.

## What to do next time

When a hook or setting has an off value as well as an on value, filter on any set value
(`config.around(:each, hosted: ->(value) { !value.nil? })`), and write the failing example from the opposite state:
an example that starts with the mode on and runs a `hosted: false` example inside RSpec's sandbox. A spec for a
switch is only a proof if it fails when the switch does nothing.

## Signals to watch for

A new metadata tag that takes `false` or another non-true value; an "off" example whose expected value is also the
default; a support hook with no example that begins from the other state.
