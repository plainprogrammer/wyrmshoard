---
name: request-spec-household-write-needs-kind
description: in a request spec for a member of a household of two, a write sent without drawn_for_own or drawn_for_household is refused with a 303, so a probe that reads only the status takes a refusal for success
metadata:
  type: feedback
---

A write posted by a member of a household of two without the `kind` its page carries is refused before the action runs, with a 303 and no notice (spec 123 decision 7). Pass `**drawn_for_own` or `**drawn_for_household`, and assert the notice or the rows, never the status alone.

**Why:** while checking #548's follow-up (2026-12-26), a probe that sent Move copies twice without `kind` answered 303 twice and moved nothing, which read as "a second send is safe". With `kind: "personal"` it moved the copies twice (#594). A member of a household of one is not refused, so the same request passes in most specs.

**How to apply:** in any request example or probe on `household_of_two`, send the `kind` and check what changed. See [[mutation-proof-when-behaviour-already-built]].
