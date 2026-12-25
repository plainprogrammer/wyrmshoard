---
date: 2026-12-24
spec: "123"
tags: [testing, privacy, request-specs]
---

# Lesson: a privacy example that expects 404 proves nothing until the record is shown to exist

## Context

Spec 123's privacy proofs: one member asks, by id, for each of another member's records and expects a 404. The behaviour
was built already, so the examples passed on their first run.

## What happened

A temporary mutation that unscoped the lookups left two of the rows still answering 404. The sign-in helper signed the
previous member out, which destroyed their session and with it the Got it record and the bulk removal, so those ids
named nothing whatever the code did.

## What to do next time

Before asserting a 404, assert that each record named is there. Start a new browser for the second person instead of
signing the first out. Show each proof failing once by breaking the lookup, and say which mutation did it.

## Signals to watch for

An example whose only expectation is a 404 or an absent string; records held by a session; a proof that passes on its
first run.
