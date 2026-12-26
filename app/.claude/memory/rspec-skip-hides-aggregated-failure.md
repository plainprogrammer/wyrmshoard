---
name: rspec-skip-hides-aggregated-failure
description: In an :aggregate_failures example, a failed expectation followed by a runtime skip is reported as pending, so the failure is hidden
metadata:
  type: reference
---

In an `:aggregate_failures` example, a failed expectation followed by `skip` in the body ends as **pending**, and the suite
passes. `skip` marks the example pending at once, the collected failure is raised only when the block ends, and RSpec files
what a pending example raises as its expected failure (#553, rspec-core 3.13.7). Without the tag, the failed expectation
raises first and the example fails.

**How to apply:** before a runtime `skip` in an example that may be aggregating, check that nothing has failed yet, as
`TimingLoad#failed_already?` does (`spec/support/timing_load.rb`), or keep every expectation after the decision to skip.

To test such a helper, run the example in `RSpec::Core::Sandbox` and give the sandbox its own failure notifier
(`spec/timing_load_spec.rb`, `sandboxed_apart`): otherwise an aggregating outer example collects the inner failures, and
the inner example looks as if it passed.
