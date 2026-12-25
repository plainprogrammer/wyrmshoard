---
name: measure-with-a-spec-file-outside-the-tree
description: A Gate A figure needs no code in the tree: a throwaway spec in the scratchpad, run by absolute path, measures against a large test catalog and rolls back
metadata:
  type: reference
---

For a timing or a query plan before anything is approved, write a spec file in the session scratchpad that starts with `require "rails_helper"` and run it from `app/` as `bin/rspec /absolute/path/to/it_spec.rb`. It gets the factories, both test databases and the rollback, so a large seeded catalog (spec 125 seeded 127,000 entries in seconds with `insert_all`) leaves nothing behind.

The test stands in for a part not yet written with `stub_const` on the list it will join. A memory bar is another matter: [[separate-runner-memory-measurement]].

The session's RuboCop hook reports offenses on a `.rb` file written there; they don't matter for a file that is never committed.
