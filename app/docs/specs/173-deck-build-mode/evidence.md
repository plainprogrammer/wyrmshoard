# Evidence: spec 173, build mode on the deck page

**Status:** PASS
**SHA:** 32410cce0fa9c50593dacfd022a1dcbf46ff1539

`bin/ci checks` passed at `f5b9af2d`, the last commit that changed product code or a spec file. `bin/ci fast` ran before
the fix pass: one failure, `spec/requests/household_result_lines_spec.rb`, closed in `2be4b073`; its other group was
`1987 examples, 0 failures`. The commands below ran at the SHA. The full `bin/ci` runs on the final head, in the pre-push
hook and on GitHub; its result is in the pull request.

One read-only reviewer on Opus reviewed the branch: aligned after the one fix pass (`verification.md`, "Implementation
review").

## Acceptance Criteria

A = `spec/requests/deck_build_actions_spec.rb`, U = `spec/requests/deck_build_undo_spec.rb`,
P = `spec/requests/deck_builds_spec.rb`, B = `spec/models/deck/build_spec.rb`, M = `spec/models/mtg/deck_build_spec.rb`,
C = `spec/models/catalog/copy_limits_spec.rb`, H = `spec/helpers/deck_builds_helper_spec.rb`,
S = `spec/system/deck_build_spec.rb`, L = `spec/system/deck_build_layout_spec.rb`,
BL = `spec/requests/borrowed_lot_closed_spec.rb`, BS = `spec/models/deck/build_sitting_spec.rb`. AC-5.8 is
`spec/deck_core_spec.rb`.

Command A, at the SHA: `bin/rspec` on the eight request files `deck_build_actions`, `deck_build_undo`, `deck_builds`,
`household_result_lines`, `borrowed_lot_closed`, `drawn_for_forms`, `household_wording` and `deck_pages`, on
`spec/models/deck`, `lot/transfer`, `lot/free_copies`, `mtg/deck_build`, `catalog/deck_build`, `catalog/copy_limits`,
the helper spec and `spec/deck_core_spec.rb`: `548 examples, 0 failures`.
Command B, at the SHA: `bin/rspec spec/system/deck_build_spec.rb spec/system/deck_build_layout_spec.rb`:
`19 examples, 0 failures`.

| AC | Test (file:line) | Command |
|----|------------------|---------|
| AC-1.1 | P:191, L:209 | A, B |
| AC-1.2 | P:35, P:46 | A |
| AC-1.3 | P:87, B:92 | A |
| AC-1.4 | S:191 | A, B |
| AC-1.5 | L:182 | A, B |
| AC-1.6 | P:118 | A |
| AC-1.7 | M:12, M:16, B:57 | A |
| AC-1.8 | P:147 | A |
| AC-1.9 | P:158 | A |
| AC-1.10 | P:168, P:178, M:30 | A |
| AC-1.11 | P:61, B:31 | A |
| AC-1.12 | P:283, S:249 | A, B |
| AC-1.13 | P:137 | A |
| AC-1.14 | P:158, P:168 | A |
| AC-1.15 | P:105, B:31, B:137 | A |
| AC-2.1 | A:208 | A |
| AC-2.2 | A:225 | A |
| AC-2.3 | A:235 | A |
| AC-2.4 | A:247 | A |
| AC-2.5 | A:260, A:276 | A |
| AC-2.6 | A:195, B:112 | A |
| AC-2.7 | A:182, A:329, B:101 | A |
| AC-2.8 | A:167 | A |
| AC-2.9 | A:310, A:344 | A |
| AC-2.10 | A:296, A:296, A:386 | A |
| AC-2.11 | P:229, P:240, S:223 | A, B |
| AC-2.12 | P:274 | A |
| AC-2.13 | P:240, BS:17 | A |
| AC-2.14 | A:287, A:368, A:572 | A |
| AC-2.15 | B:65, B:137, L:198 | A, B |
| AC-2.16 | S:124, S:144, S:156 | A, B |
| AC-2.17 | S:169 | A, B |
| AC-2.18 | A:67, A:770 | A |
| AC-3.1 | A:409, B:122 | A |
| AC-3.2 | A:427, B:122 | A |
| AC-3.3 | A:528, A:542 | A |
| AC-3.4 | A:555 | A |
| AC-3.5 | B:112, A:195 | A |
| AC-3.6 | A:441, A:459 | A |
| AC-3.7 | A:474, B:163 | A |
| AC-3.8 | A:489, B:149, C:28, C:58, H:41 | A |
| AC-3.9 | A:441, A:459, A:489, B:188, H:54 | A |
| AC-3.10 | A:474, A:489 | A |
| AC-3.11 | A:506 | A |
| AC-3.12 | A:506, B:174 | A |
| AC-4.1 | U:331 | A |
| AC-4.2 | U:91, U:97, U:103, U:110, U:119, U:220 | A |
| AC-4.3 | U:169, U:178, U:186 | A |
| AC-4.4 | U:135, U:148 | A |
| AC-4.5 | U:196, U:208 | A |
| AC-4.6 | U:232 | A |
| AC-4.7 | U:246, U:258, U:289, U:274 | A |
| AC-4.8 | U:297, U:320, U:308 | A |
| AC-5.1 | A:581, A:608, A:621, A:631, A:642 | A |
| AC-5.2 | A:592, A:654, A:669 | A |
| AC-5.3 | A:689, A:702, A:356, P:264, P:297, U:349 | A |
| AC-5.4 | A:754, U:402, P:348 | A |
| AC-5.5 | A:762, U:394, P:359, H:20 | A |
| AC-5.6 | A:779, U:411, P:371 | A |
| AC-5.7 | A:260, A:344, U:126, BL:231, BL:244 | A |
| AC-6.1 | S:213 | A, B |
| AC-6.2 | S:41, S:63, S:82, S:93, S:112 | A, B |
| AC-6.3 | L:77, L:89, L:154, L:170 | A, B |
| AC-6.4 | P:326, B:226 | A |
| AC-6.5 | A:729, U:370 | A |
| AC-5.8 | `spec/deck_core_spec.rb` | A |

## Diff Branch Coverage

- Coverage command: `unsupported` (the test-strategy steering file declares none); the reviewer enumerated the changed
  branch outcomes by hand.
- Threshold: `90`
- Result: `94%`: 260 of 275 outcomes have an example. The reviewer counted 254 of 271; the fix pass added examples for
  two of the uncovered ones and four outcomes, each with an example.

## Uncovered Branches

| Branch | Test or Ruling |
|--------|----------------|
| `Deck::BuildSitting#undoable?`, a sitting with no action yet | Ruling: a sitting made by saving a cuts place draws no Undo, and a forged send reads `NOTHING` by the same path the no-sitting example takes |
| `Deck::Build#others`, a target for a zone the deck lacks | Ruling: every format's deck is made with its targets' zones; the arm only skips the figure |
| `Deck::Build#targets_from`, a deck with no Considering zone | Ruling: every deck has Considering; the arm yields no move button |
| `Deck::Build#saveable?`, a free copy with a finish whose printing has no extension record | Ruling: such a copy is refused as not offered, as a finish the printing lacks is, which has an example |
| `Deck::Build::Undo`, a proxy line gone entirely | Ruling: the same refusal as a line with too few, which has an example |
| `build_rows_controller.js`, ten outcomes: a submit that is not a row button; Undo's focus with no earlier action or no row; a send with no answer; a page changed meanwhile; "Undo" as the last focus target; a click during the guard off a build button or after an Undo; a repeated Space or another repeated key | Ruling: each only moves focus or lets a press through; no write depends on the script, which the server judges |

## Rulings

- `Ruling:` every finding of the two Fable spec review rounds is taken — round 2 found nothing blocking or major — a wrong resolution is caught at Gate A or the implementation review
- `Ruling:` Gate A approved by the coordinator under the maintainer delegation, D3-D11 included, with AC-2.16 added (a double tap never acts on the row that took the place) — the in-place update moves the next row under the pointer — a wrong means shows at the implementation review
- `Ruling:` Execution mode Native — the tasks are sequential on the same views, routes and guard lists, built by Sonnet implementers 2 to 4 at a time as the brief sets — slower than parallel waves, no other cost
- `Ruling:` plan review by Opus, two rounds — 3 blocking, 6 major and the minors of round 1 taken; round 2 found nothing open — a wrong trace shows at the failing test of its task
- `Ruling:` the baseline before T0 is the targeted spec files each task names, not the full suite — the full suite needs the coordinator's slot — a failure elsewhere shows at the slotted bin/ci
- `Ruling:` spec MINOR v1.1.0: AC-2.17, a held key acts once (Gate B, coordinator under the maintainer delegation) — focus moves to the next row, so key repeat would cut row after row — a wrong means shows at the implementation review
- `Ruling:` Sonnet implementers build the tasks in order though the mode is Native, as general-purpose agents — the brief sets the model split, 2-4 tasks each, and the plugin's implementer agent runs the full suite, which needs the coordinator's slot — none beyond dispatch time
- `Ruling:` the implementation review runs before the full bin/ci — the run takes one system-suite slot and should cover the fixes too; bin/ci checks and bin/ci fast run first — a failure found there is fixed after the review, unreviewed
- `Ruling:` spec MINOR v1.2.0: AC-2.18, a row button acts on at most 300 lots (coordinator: 500, lowered to fit its bar of about 1 second for the slowest action) — one write holds the write lock — a row over the limit is moved in bulk mode
- `Ruling:` I3's rule-file line (.claude/rules/multi-tenancy.md) is left as it is — an agent's report is no authority to edit the agent's instructions, and the area doc holds the fact — the maintainer adds the line if wanted
- `Ruling:` M1, M2, M7 fixed and examples added for M3, M4, M5 though the skill defers Minors — the repository's rules require true documents and comments, and the examples prove approved behaviour — a few sentences and three examples to revert

## Deferred Minors

- `Finding:` M6 a move reads the whole deck page to judge a zone pair — deferred
- `Finding:` M8 a phone has no Check deck in build mode, as drawn — deferred
- `Finding:` M9 the last-action line is cut with an ellipsis at 360px, as drawn, so a long sentence's end is read aloud and not seen — deferred
- `Finding:` M10 Check deck stands about 2px taller than Done, the shared link and button styles — deferred

## User Approval

- Approved by: the coordinator under the maintainer's delegation
- Date: 2026-12-27
- Lists approved: Rulings, Deferred Minors
