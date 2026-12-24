---
date: 2026-12-23
spec: "103"
tags: [erb, yaml, config, guards, credentials]
---

# Lesson: A commented-out YAML line can still run, because ERB renders first

## Context

Spec 103 (#442) made the production image boot without a master key. A search for what reads credentials found
`Rails.application.credentials` only in comments, and the spec's first draft said so ("only in commented-out examples").

## What happened

`config/storage.yml` held the stock template's commented S3 example, with lines such as
`#   access_key_id: <%= Rails.application.credentials.dig(:aws, :access_key_id) %>`. Rails renders ERB over the whole
file before it reads the YAML, so the `#` hides the line from YAML and not from ERB: the call ran on every boot (it
returned nil without a key, so nothing failed). The first spec review found it by reading `ActiveSupport::ConfigurationFile`.
A guard that skips lines starting with `#` would have certified that file as clean.

## What to do next time

When a guard, a search or a review treats a `#` line as a comment, treat a line in a YAML or ERB file that also holds an
ERB tag (`<%`) as code. Delete a commented example that holds a live ERB tag rather than keeping it as documentation.

## Signals to watch for

- A stock Rails config file with commented examples that contain `<%= ... %>` (`storage.yml`, `database.yml`, `cable.yml`).
- A claim that something is "only in comments" in a `.yml` file.
- A scan or ratchet that strips comments before matching.
