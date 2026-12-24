---
name: request-spec-second-sign-in-only-redirects
description: In request specs, sign_in_as while already signed in only redirects, so a loop over several users tests only the first one
metadata:
  type: reference
---

`sign_in_as` (`spec/support/authentication_helpers.rb`) posts to sign-in, which only redirects when a session already exists. A loop such as `[ sam, noor ].each { sign_in_as(it); ... }` stays signed in as Sam, so every later assertion is about Sam and passes for the wrong reason (spec 120: the "an admin's too" half of a 404 example never ran).

**How to apply:** `delete session_path` before each further `sign_in_as`, and when an example claims to cover a second kind of user, break the rule for that user once and see the example fail.
