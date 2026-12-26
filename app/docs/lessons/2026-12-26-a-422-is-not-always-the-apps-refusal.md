---
date: 2026-12-26
spec: "157"
tags: [javascript, fetch, csrf, testing]
---

# Lesson: a 422 is not always the app's refusal

## Context

Spec 157, measurement mode's store of a capture: a Stimulus controller sends a `fetch` and reads the answer.

## What happened

The script threw on any status that was neither success nor 422, and rendered the rest. A CSRF failure answers Rails' HTML error page at 422, so it was taken for the app's refusal: nothing was rendered, nothing was held and the capture was gone without a word. No example could see it, because the test environment has forgery protection off. The implementation review found it by reading. Its other case, a redirect to sign-in counted as success, did not happen: a POST sent with only the Turbo Stream `Accept` ends at a 406.

## What to do next time

When a script reads 422 as an answer of the app's, check the `Content-Type` too, and treat any other type as a failure. Test it by answering the request with an HTML page at 422.

## Signals to watch for

`response.status !== 422` beside `Turbo.renderStreamMessage`; a failure path that no request spec can reach because of a setting of the test environment.
