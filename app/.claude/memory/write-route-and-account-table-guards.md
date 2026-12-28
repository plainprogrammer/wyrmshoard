---
name: write-route-and-account-table-guards
description: A plan that adds a write route of a collection, or a table with account_id or user_id, names these guard specs in its tasks
metadata:
  type: project
---

A new write route of a collection, or a new table with `account_id` or `user_id`, has guard specs that fail a run which
never touched their files: `spec/requests/borrowed_lot_closed_spec.rb`, `spec/requests/household_result_lines_spec.rb`
(spec 127's table of what each write says in the household collection), `spec/requests/drawn_for_forms_spec.rb` with
`spec/support/collection_pages.rb`, `spec/export_format_document_spec.rb`, `spec/script/upgrade/seeds_spec.rb`
(`script/upgrade/seeds/next.rb`), and `spec/deck_core_spec.rb` for a deck file.

**Why:** spec 173's plan and its two reviews missed `household_result_lines_spec.rb`, which only `bin/ci fast` caught.

**How to apply:** list them in the plan's Files for the task that adds the route or table, and run them in that task.
