# Verification: spec 102, hosted mode as one operator setting

Verified at the branch head after the implementation review's fixes (spec 1.0.2), 2026-12-23.

## Evidence

| AC | How | Result |
|---|---|---|
| AC-1.1 | `spec/models/hosted_spec.rb` (the parser's values) | pass |
| AC-1.2 | `spec/models/hosted_spec.rb`: `x.hosted` is exactly `false` in the test environment; `Hosted.on?` is true only for `true`; the initializer, loaded again with `ENV` stubbed to `true` and `Rails.env` `test`, leaves it `false` | pass; seen failing before the initializer existed, and failing with the test-environment guard removed from the initializer |
| AC-1.3 | `spec/models/hosted_spec.rb` ("the initializer"): loaded again with `Rails.env` stubbed to production and development, it takes the setting from `ENV` | pass |
| AC-1.4 | `spec/hosted_reads_spec.rb` | pass; the allowed files are the four of the spec plus `spec/image_publishing_spec.rb` (1.0.1) |
| AC-2.1 to AC-2.3 | `spec/hosted_mode_support_spec.rb` (a failing nested example's restore, and a `hosted: false` example that starts with the mode on, run in `RSpec::Core::Sandbox`) | pass; a mutation that drops the restore fails 4 examples; the `hosted: false` example failed until the filter matched any set value |
| AC-3.1 | `spec/requests/hosted_mode_spec.rb` (sign-in page and `/up`, 200 in both modes); `git grep -n "Hosted\.on?" -- app lib config ':!app/models/hosted.rb'` finds one line, a comment in `config/initializers/hosted.rb`, and no caller | pass |
| AC-4.1, AC-4.2 | `spec/image_publishing_spec.rb` | pass |
| AC-4.3 | By reading `README.md`: the table row and the "Hosted mode" section | pass |
| AC-4.4 | By reading `docs/architecture/tenancy-and-accounts.md` (invariant, constants row, source), `release-and-deploy.md` (Deployment bullet, source) and `CLAUDE.md` (tenancy bullet) | pass |
| AC-5.1 | `ruby script/old_name/check.rb` passes; `bin/ci checks`: every step passes but "Security: Gem audit", which fails on `main` too (rubyzip 3.7.1, GHSA-fmhr-2h97-2qjq; fixed by PR #531) | pass, with that one known failure |

## Runs

- `bin/ci fast` (every spec outside `spec/system/`), before the review's fixes: 1150 examples, 0 failures, seed 54399; after them: 0 failures in every worker, `bin/ci fast` passed. `bin/ci checks` passes but "Security: Gem audit" (the rubyzip advisory, fixed on `main` by PR #531, which the merge brings in).
- The full `bin/ci` (system specs included) runs at the push, in the coordinator's slot.

## Implementation review

SPEC-ALIGNED WITH NOTES

Read-only review on `opus` (effort high) of the branch at `9c64b5c7`, 2026-12-23: no Critical findings; the shipped behaviour matches the spec and nothing calls `Hosted.on?`, so an instance is unchanged with the setting on or off.

| Finding | Disposition |
|---|---|
| Important 1: `hosted: false` did nothing; RSpec's `:hosted` filter doesn't match a false value, and the off examples passed only because the default is off | Fixed in `62ce3d0e`: the hook filters on any set value; a new example starts with the mode on and failed first |
| Important 2: the stated reason for the route-draw rule was wrong (routes are drawn after the hook) | Fixed: `Hosted`'s comment, the area doc and spec decision 3 (1.0.2) give the real reasons: a class body is evaluated by eager loading before the hook, and routes are drawn once |
| Important 3: AC-1.2's example stubbed `ENV` after boot and could not fail | Fixed in `036d5443`: specs load the initializer again with `ENV` and `Rails.env` stubbed; removing the test guard from the initializer fails one example; AC-1.3 is now a spec too |
| Minor 1, 2: the area doc's bullet nested the next heading in a list item; "read-only at boot" | Fixed |
| Minor 3: the guard missed `Hosted::ENV_NAME` and `Hosted.enabled_in?` | Fixed in `036d5443` |
| Minor 4: AC-1.4 said `RSpec.describe Hosted` | Spec 1.0.2 names the guard's file and its `RSpec/DescribeClass` exclusion |
| Minor 5: the specs index said Draft | Now Approved |
| Minor 6: "nothing reads it yet" would go stale | Removed from `Hosted`'s comment and the area doc's bullet; kept in the README and the spec, where #393 will change it |

Owed, not defects: the area docs' distillation log rows and the architecture README entry belong to `distill-feature`; the north-star's list of operator settings is owed to the maintainer.

## Full run

`bin/ci fast` and the targeted hosted specs pass after the fixes; the full `bin/ci` (system specs included) runs at the push, in the coordinator's slot, and its result is recorded in the pull request.

## Distillation

Distilled on 2026-12-23 into [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the setting, its one reader, the run-time rule, the test support, the rule for plans, limits and billing, a Named constants row, Sources and a Distillation log row) and [release and deploy](../../architecture/release-and-deploy.md) (the Compose and Kamal pass-through, Sources and a log row); the area README lists spec 102 under both; the index row reads Frozen, with its plan "none" (bounded); `CLAUDE.md`'s tenancy bullet points to the area doc. No ADR is proposed: the decisions (own reader outside `Catalog`, run-time-only reads, independence from the open catalog) are in the area doc's invariant. The log rows read "spec 102's pull request" until the pull request has a number.
