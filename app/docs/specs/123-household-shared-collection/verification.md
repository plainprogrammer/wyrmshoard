# Verification: spec 123 (work in the household's shared collection), pull request A

Spec: [`spec.md`](spec.md) v1.0.3. Issue [#384](https://github.com/plainprogrammer/wyrmshoard/issues/384). Story 8 (the
wording inside the household collection) is spec 127's, pull request B.

## Implementation review

SPEC-ALIGNED (read-only review on Opus, high effort, of `8d11d9ff..e96948a2`, 2026-12-24): no Critical or Important
finding, seven Minor. The reviewer read the code and tests and ran nothing. One fix pass, not reviewed again:

| # | Finding | Outcome |
|---|---|---|
| M-1 | A bulk-removal or Got it Undo of household copies survived a departure and worked again after a rejoin | A departure ends the departed person's selections and Undos in the household collection |
| M-2 | A request running while a removal commits can leave a list or sitting that a rejoin brought back; a doc line about it was wrong | A join discards what the person holds in the collection joined; the doc line is corrected. The write itself is still accepted (below) |
| M-3 | A `kind=shared` form of an old household, sent after joining another and switching, writes into the new one | No change: the spec's error scenario states it; for the maintainer |
| M-4 | Decision 13's preview sentences: a household's file says "This file holds a household collection" twice in the own collection, and any person's file says "This file holds your collection." in the household's | Reworded on the coordinator's word, test first (spec 1.0.2): one line for a household's file, and "a person's collection" |
| M-5 | Reversing the working-state migration could fail on a row with no member beside the account's own | The reversal removes such a row |
| M-6 | `Session` kept an unused `has_one :bulk_selection` that ignored the collection | Removed |
| M-7 | A departed member's selection and Undo rows lingered | As M-1 |

## Criteria

All under `spec/`: `joining` is `requests/household_joining_spec.rb` with `models/household/joining_spec.rb`, `switch` is
`requests/collection_switch_spec.rb` with `requests/working_collection_spec.rb` and `system/collection_switch_spec.rb`,
`members` is `requests/working_state_members_spec.rb`, `records` is `requests/collection_session_records_spec.rb`,
`drawn-for` is `requests/drawn_for_spec.rb` with `requests/drawn_for_forms_spec.rb`, `scanner` is
`requests/scanner/drawn_for_spec.rb` with `system/scanner_household_spec.rb`, `privacy` is
`requests/household_privacy_spec.rb`, `departures` is `requests/household_departures_spec.rb`, `page` is
`requests/households_spec.rb`, `export` is `requests/household_export_import_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1 | `joining`, `models/household_spec.rb` |
| AC-1.2 | `migrations/backfill_shared_accounts_spec.rb`, `script/upgrade/households_spec.rb` |
| AC-1.3 | `models/account_spec.rb` |
| AC-1.4 | `requests/admin/users_spec.rb` |
| AC-2.1 to AC-2.8 | `switch`, `models/current_spec.rb`, `models/user_spec.rb` |
| AC-3.1, AC-3.2 | `privacy` |
| AC-3.3, AC-3.6 | `members` |
| AC-3.4, AC-3.5 | `records` |
| AC-3.7 | `members`, `departures`, `models/user_spec.rb` |
| AC-4.1, AC-4.2 | `privacy`, each example seen to fail under a temporary change of the code |
| AC-4.3 | `switch`, `drawn-for` |
| AC-5.1 to AC-5.3 | `drawn-for`; AC-5.2 crawls every page and fails a write route no form posts to |
| AC-5.4 | `scanner` |
| AC-6.1 | `page` |
| AC-6.2, AC-6.3 | `joining` |
| AC-6.4 | `requests/admin/users_spec.rb`, `models/user_spec.rb` |
| AC-7.1 to AC-7.4 | `export`, `export_format_examples_spec.rb`, `models/collection_import/round_trip_spec.rb` |
| AC-8.1, AC-8.2 | Not in this pull request: spec 127 |
| AC-9.1, AC-9.2, AC-9.4 to AC-9.6 | `departures` |
| AC-9.3 | `joining`, `requests/admin/users_spec.rb` |
| FR-1, FR-2 | As Stories 2 to 5; `drawn-for` lists the unchecked controllers and fails a new one |
| FR-3 | Read: no new CSS rule, token or class; `third_party_licences.yml` gains the house icon |
| FR-4 | The `*_core_spec.rb` guards |

## Evidence

Run on 2026-12-24 on the branch with `main` at `8d11d9ff` (spec 122) merged in, after the review's fixes:

| Command | Result |
|---|---|
| `bin/ci checks` | Passed, every step |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (every spec outside `spec/system/`) | 6314 examples, 0 failures, 1 pending (`Prices::ProcessMemory`, Linux only) |
| `bin/rspec` on the eleven household, switch, scanner, number-entry, import and export files of `spec/system/` | 106 examples, 0 failures |
| After the preview's rewording (spec 1.0.2): `bin/ci checks` | Passed, every step |
| After it: `bin/rspec` on the household export and import and the preview request specs, and the preview and apply system specs | 67 examples, 0 failures |

The full `bin/ci`, with every system spec, runs in the pre-push hook, and the image, backup and upgrade checks
(`bin/image-smoke`, `bin/backup-smoke`, `bin/upgrade-smoke`) run in CI. Their figures are recorded in the pull request
body.

## Merge of spec 126

`main` with spec 126 (password reset by email) was merged after the review. It added no reader of `Current.account`, but its
`PasswordResetsController` did not say it acts on no collection, so the drawn-for rule (decision 7) applied to it: the form
guard failed on its two write routes, and an added example showed a signed-in member who had switched collections losing a
password change. The controller now says so (spec 126's behaviour is unchanged). No second review read this change.

## Distillation

Distilled on 2026-12-24, before the pull request (`distill-feature`): into
[tenancy and accounts](../../architecture/tenancy-and-accounts.md), [data portability](../../architecture/data-portability.md),
[collection and lots](../../architecture/collection-and-lots.md), [scanner](../../architecture/scanner.md) and
[release and deploy](../../architecture/release-and-deploy.md), with the specs index and the spec's frozen line. The plan's
retirement is owed after the merge.

## Rulings

All ruled by the maintainer, 2026-12-25, as the spec recommended and as built: Q2 (every member edits the household collection), Q3 (its file's
`profile` is the household's name), Q4 (version 5 is amended, no version 6), Q5 (an admin can't delete the only member of
a household whose collection holds something), which is also spec 122's O3, and Q6 (one list, sitting and upload per
member and collection). Taken during execution: [`progress.md`](progress.md).

## Accepted limits

- A write request already being answered when a removal commits can finish into the household collection, as a write made
  a moment earlier would have. A list or sitting it leaves is reached by no page and goes at a rejoin.
- M-3 above, stated in the spec's Error Scenarios.

## Deviations

- AC-3.6 was corrected to v1.0.1: the apply takes no id, so another member's previewed apply is no 404.
- A scanner "Set" or a number-entry line naming another's location, and a proxy replacement naming another's lot, answer
  422 in the form, not 404, as before this work.
- `docs/releasing.md` holds releases until spec 127 merges: the spec's Delivery forbids a release between the two pull
  requests, and spec 122 had lifted the hold it relied on.
- "My collection" pressed by a session already in its own collection writes nothing, so a departed session is still told.
