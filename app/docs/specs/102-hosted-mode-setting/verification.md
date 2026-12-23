# Verification: spec 102, hosted mode as one operator setting

Verified at `a7e72e48` (spec 1.0.1), 2026-12-23.

## Evidence

| AC | How | Result |
|---|---|---|
| AC-1.1 | `spec/models/hosted_spec.rb` (the parser's values) | pass |
| AC-1.2 | `spec/models/hosted_spec.rb`: `x.hosted` is exactly `false` in the test environment with `ENV` stubbed to `true`; `Hosted.on?` is true only for `true` | pass; the example was seen failing before the initializer existed |
| AC-1.3 | By reading `config/initializers/hosted.rb`: `!Rails.env.test? && Hosted.enabled_in?(ENV)` in `after_initialize` | pass |
| AC-1.4 | `spec/hosted_reads_spec.rb` | pass; the allowed files are the four of the spec plus `spec/image_publishing_spec.rb` (1.0.1) |
| AC-2.1 to AC-2.3 | `spec/hosted_mode_support_spec.rb` (a failing nested example's restore runs in `RSpec::Core::Sandbox`) | pass; a mutation that drops the restore fails 4 examples |
| AC-3.1 | `spec/requests/hosted_mode_spec.rb` (sign-in page and `/up`, 200 in both modes); `git grep -n "Hosted\.on?" -- app lib config ':!app/models/hosted.rb'` finds one line, a comment in `config/initializers/hosted.rb`, and no caller | pass |
| AC-4.1, AC-4.2 | `spec/image_publishing_spec.rb` | pass |
| AC-4.3 | By reading `README.md`: the table row and the "Hosted mode" section | pass |
| AC-4.4 | By reading `docs/architecture/tenancy-and-accounts.md` (invariant, constants row, source), `release-and-deploy.md` (Deployment bullet, source) and `CLAUDE.md` (tenancy bullet) | pass |
| AC-5.1 | `ruby script/old_name/check.rb` passes; `bin/ci checks`: every step passes but "Security: Gem audit", which fails on `main` too (rubyzip 3.7.1, GHSA-fmhr-2h97-2qjq; fixed by PR #531) | pass, with that one known failure |

## Runs

- `bin/ci fast` (every spec outside `spec/system/`): 1150 examples, 0 failures, seed 54399.
- The full `bin/ci` (system specs included) runs at the push, in the coordinator's slot.
