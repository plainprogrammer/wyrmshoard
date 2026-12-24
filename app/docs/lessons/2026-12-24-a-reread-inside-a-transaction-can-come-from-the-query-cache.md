---
date: 2026-12-24
spec: "120"
tags: [sqlite, transactions, query-cache, concurrency]
---

# Lesson: A re-read inside a transaction can come from the query cache

## Context

Spec 120's join reads whether the person is alone and whether the code still works, inside one write transaction, so that
two requests can't both act on what was true before. The plan review found the gap before the code was written.

## What happened

A web request runs with Active Record's query cache on. A SELECT with the same SQL and binds as one run earlier in the
request is answered from the cache, inside a transaction too: another process's commit doesn't clear it, and opening a
transaction doesn't either. So a "check, then lock and check again" can check the same stale rows twice. A model spec
doesn't show it, because the cache is off there.

## What to do next time

Preconditions read inside a write go through `ActiveRecord::Base.uncached` (`Household::Joining#join!`,
`Household::Invitation.create_or_keep_by!`). Prove it with an example that runs inside `ActiveRecord::Base.cache` and
changes the data through a second `SQLite3::Database` connection, tagged `:backup, :committed`.

## Signals to watch for

A method that checks something and then, inside `transaction`, reads it again to be safe.
