---
name: a-commit-between-two-statements
description: how to spec a guard against a concurrent write, by changing the row from a sql.active_record subscriber when the first statement runs
metadata:
  type: reference
---

To prove a guard against a write committed between two statements, subscribe to `sql.active_record` around the call and
change the row with `update_all` when the first statement passes (match the start of `payload[:sql]`, and act once).

Spec 174's "stores a count only while nothing is stored" example set the figure up before the call, never reached the
guarded `UPDATE`, and passed with the condition removed. The subscriber version fails without it
(`spec/models/household/entry_count_spec.rb`, `spec/requests/entry_count_spec.rb`). Run the example once with the guard
removed.

A race between two connections that hold the write lock needs real threads instead
(`spec/models/household/entry_limit_racing_spec.rb`).
