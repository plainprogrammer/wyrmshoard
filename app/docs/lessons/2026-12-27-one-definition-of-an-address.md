---
date: 2026-12-27
spec: "175"
tags: [email, accounts, limits]
---

# Lesson: A rule keyed by an email address needs one definition of the address

## Context

Wyrm's Hoard, spec 175: public sign-up with a confirmed address, with rules and limits keyed by the address.

## What happened

A limit and a rule that are keyed by an email address depend on what counts as that address.

## What to do next time

Take one definition of an address from the library that sends the mail, not from a pattern of your own, and ask it
wherever an address is made or changed. Test the odd forms an address can be written in.

## Signals to watch for

A uniqueness rule, a rate limit, a lookup or a message keyed by an email address, or a second check of an address's
shape beside an existing one.
