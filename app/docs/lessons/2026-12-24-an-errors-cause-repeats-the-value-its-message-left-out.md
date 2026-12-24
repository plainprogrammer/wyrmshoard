---
date: 2026-12-24
spec: "112"
tags: [secrets, errors, boot, ruby]
---

# Lesson: An error's cause repeats the value its message left out

## Context

Spec 112 reads mail settings, a password among them, and stops the boot on a mistake with a message that names the
variable and holds no value, so two swapped lines can't put the password in a log.

## What happened

The spec review found that the promise failed anyway. The mail library's parse error quotes what it was given. Raising an
`ArgumentError` from inside the `rescue` of that error attaches it as `cause`, and Ruby prints an uncaught exception's
cause at boot. A test of the raised error's message alone would have passed.

## What to do next time

Where a message must hold no value, raise outside the `rescue` or with `cause: nil`, assert that the error's cause is
nil, and for a boot, assert that the child process's whole standard output and error hold none of the values given.
Check `inspect` too, on any object that keeps what it parsed.

## Signals to watch for

A `rescue` around a parser or `Integer()` that raises a friendlier error, on input that may be a secret or sits next to
one.
