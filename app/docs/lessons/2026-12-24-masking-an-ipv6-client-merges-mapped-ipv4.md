---
date: 2026-12-24
spec: "126"
tags: [security, rate-limiting, review]
---

# Lesson: masking a client address to /64 puts every IPv4-mapped address in one bucket

## Context

Spec 126 (password reset by email), planning its rate limits. A plan review had found that one IPv6 host could use up
the instance's limit, since each of its addresses counted as a client.

## What happened

The fix, "mask an IPv6 address to /64", was applied as written. The next review round found that `::ffff:203.0.113.9` is
IPv6 to `IPAddr`, and that masking it zeroes the low 64 bits where the IPv4 address sits, so every IPv4 visitor of a
dual-stack listener became one client: one person could switch asking off for everyone. Each round on these limits had
found a new way to switch the feature off or to merge clients, in the code the previous round's fix touched.

## What to do next time

When a client key is derived from `request.remote_ip`, take `IPAddr#native` before any mask, rescue `IPAddr::Error` to
the raw string (`remote_ip` can be `""`), and test a mapped address against the plain one. Treat a fix to a limit's key
or order as new code: have it read again.

## Signals to watch for

A rate limit, block list or log grouping that normalises addresses; a review fix that changes who counts as one client.
