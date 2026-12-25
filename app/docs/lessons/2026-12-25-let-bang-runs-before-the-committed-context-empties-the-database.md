---
date: 2026-12-25
spec: none
tags: [rspec, hooks, committed-specs]
---

# Lesson: In a `:committed` group, an outer `let!` makes rows that are deleted before the example runs

## Context

The direct fix for #561: a model spec for `User#start_session` with one `:backup, :committed` group, which reads the
statements of a real transaction.

## What happened

The outer group had `let!(:user)`. A `let!` is a `before` hook of the group that declares it, so it ran before the
`before` hook that the `:committed` shared context adds to the inner group, which empties the database. The example then
ran against a deleted user: no insert happened, and the failure read as if the code under test were wrong.

## What to do next time

A group's `before` block is wiped the same way, also where `:committed` tags one example and not the group, since the tag's hooks belong to the example and run after the group's (spec 130).

In a file with a `:committed` group, use a lazy `let` for records and force it inside the example (or in a `before` of
the committed group itself).

## Signals to watch for

A `:committed` example where a record the spec made is missing, or a write that works elsewhere in the file silently
does nothing.
