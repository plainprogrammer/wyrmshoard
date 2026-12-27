# Evidence: spec 163, a language for a scanner sitting

**Status:** PASS
**SHA:** 3595ef3877e9fb3e9c50689b69f8a6989ed05542

The full `bin/ci`, at `3595ef38`: exit 0, `8524 examples, 0 failures, 2 pending` over four workers (1872, 2277, 2103, 2272;
seed 45864), checks included.

One read-only `code-reviewer` on Opus reviewed `6b310de5..d1eae5ef`: SPEC-ALIGNED, no Critical or Important finding, six
Minor (`verification.md`, "Implementation review").

## Changes after the reviewed head

After `d1eae5ef` this branch changed two request examples, documents, `.claude/memory/` and the spec folder, and merged
`main` once more (spec 162); it changed no product code of its own. The commands below ran at `55a8ceeb`, and the
full `bin/ci` above ran both groups again at the SHA.

## Acceptance Criteria

SM = `spec/models/scanner/selection_language_spec.rb`, SR = `spec/requests/scanner/selection_language_spec.rb`,
LR = `spec/requests/scanner/sitting_language_spec.rb`, SY = `spec/system/scanner_language_spec.rb`,
LM = `spec/models/scanner/languages_spec.rb`, SI = `spec/models/scanner/sitting_spec.rb`,
HL = `spec/helpers/scanners_language_helper_spec.rb`, MG = `spec/migrations/add_language_to_scanner_sittings_spec.rb`.

Command A, at `55a8ceeb`: `bin/rspec spec/models/scanner spec/models/mtg/collecting_languages_spec.rb
spec/requests/scanner spec/helpers/scanners_language_helper_spec.rb
spec/migrations/add_language_to_scanner_sittings_spec.rb spec/scanner_sitting_core_spec.rb`: `361 examples, 0 failures`.
Command B, at `55a8ceeb`: `bin/rspec spec/system/scanner_*_spec.rb`: `164 examples, 0 failures`.

| AC | Test (file:line) | Command |
|----|------------------|---------|
| AC-1.1 | LR:27, LM:10 | A |
| AC-1.2 | LR:37, LR:116, LR:144, LR:165, SY:52 | A, B |
| AC-1.3 | LR:37, LR:158, HL:11, HL:22 | A |
| AC-1.4 | LR:72, SI:277 | A |
| AC-1.5 | SI:283 | A |
| AC-1.6 | LR:54, LR:64 | A |
| AC-1.7 | SI:289 | A |
| AC-1.8 | SY:119 | B |
| AC-1.9 | LR:144 | A |
| AC-2.1 | SM:40 | A |
| AC-2.2 | SM:63, SM:67 | A |
| AC-2.3 | SM:158, SR:70 | A |
| AC-2.4 | SM:166, SR:58 | A |
| AC-2.5 | SM:196, SM:216, SR:79 | A |
| AC-2.6 | SR:97, SR:108, SR:119, SR:128, SR:139, SM:223 | A |
| AC-2.7 | SM:174 | A |
| AC-2.8 | SR:58, SR:70, SR:79 | A |
| AC-2.9 | SM:261, SR:166 | A |
| AC-3.1 | LR:196, SY:52 | A, B |
| AC-3.2 | LR:201, HL:38 | A |
| AC-3.3 | LR:88, LR:95, LR:102, SY:72 | A, B |
| AC-3.4 | LR:108, SY:87 | A, B |
| AC-3.5 | LR:206, SY:97 | A, B |
| AC-4.1 | LR:222, LR:229, LM:22 | A |
| AC-4.2 | LR:242, LR:144, SR:178, SR:194 | A |
| AC-4.3 | LR:248, LM:27 | A |
| AC-4.4 | SR:194 | A |
| AC-4.5 | LR:254 | A |
| AC-5.1 | SR:211, SR:229, SM:236, SM:249, SM:256, LR:48, LR:172, LR:216, HL:33 | A |
| AC-5.2 | SR:221, SM:245 | A |
| AC-5.3 | `git diff origin/main --stat -- spec`: among existing files only the three the plan names | read |

## Diff Branch Coverage

- Coverage command: `unsupported` (the test-strategy steering file declares none); the reviewer enumerated the changed
  branches by hand.
- Threshold: `90`
- Result: `96%`: 74 of 77 enumerated arms have an example, counting the one added for M1.

## Uncovered Branches

| Branch (file:line) | Test or Ruling |
|--------------------|----------------|
| `Scanner::Selection.possible_card`, a line read in the sitting's own language (`read == language`) | Ruling: the same comparison is covered in a printings row (SM:40) and its `read` nil arm in a possible card (SM:212); a wrong note would show on a card whose language matches |
| The frame's `head(:not_found)` for an unknown `match` while a language is set | Ruling: the line is unchanged and its no-language examples stand; the language is read after it |
| The migration's `down` with the column already gone | Ruling: the same guard as the condition column's migration; a wrong one fails a repeated rollback, which changes no data |

## Rulings

- `Ruling:` 21c runs ahead of spikes 52 to 55, ruled by the maintainer on 2026-12-26 — the language is applied after recognition and ranking, so no spike forces rework — a spike that moves language into ranking would redo the selection's language step only
- `Ruling:` Spec review, read-only Fable, two rounds — round 1 0 blocking, 6 major, closed in the rewrite; round 2 0 blocking, 0 major, 5 minor, closed in the spec — a fix that introduced an error shows at the implementation review
- `Ruling:` The add-time language guard of the first draft is cut — an add names the printing on its button and the after-add line names a differing language — a wrong-language add after a change on another device is told after the tap, not before
- `Ruling:` Gate A approved spec v1.0.0 at 47a51e1a, the coordinator under the maintainer's delegation, 2026-12-26; the read-language warning stays and the cross-tab refusal stays out — the coordinator lists decision 3 step 3, decision 7's last line and the first accepted limit for the maintainer — a changed ruling reworks the selection's bands or rows
- `Ruling:` Spec 1.0.1, the drop and Scan the card again apply while a selection shows, sent as a shown field tied to the sheet's form — decision 8 and AC-1.2 disagreed when no result is on screen — the server cannot otherwise know that a result shows without script-held state
- `Ruling:` Execution mode Native — every wave is one task and the tasks share the helper, the views and the scanner controllers; Sonnet implementer subagents take them in batches of consecutive tasks, as the run sets — a batch with a wrong contract is redone
- `Ruling:` Plan review, read-only Opus, two rounds — round 1 0 blocking, 2 major, closed; round 2 0 blocking, 0 major, 2 minor, closed in the plan; spec 1.0.2 rewords one frame sentence — a fix that introduced an error shows at execution or the implementation review
- `Ruling:` Gate B approved the plan at 69024666 and spec patches 1.0.1 and 1.0.2, the coordinator under the maintainer's delegation, 2026-12-26; only the two forced spec edits and the support line may touch existing specs, a third is asked first; tell the coordinator at once of any departure from the spec — the maintainer approved merging the pull request once CI is green — a departure merged unseen
- `Ruling:` Spec 1.0.3, a read printing already in the sitting's language and not retired is kept with its evidence band, searchable or not — a token or art card read by its collector line would otherwise say there is no English printing of an English card — a PATCH and a few lines in OtherPrintings#offer to undo
- `Ruling:` the layout cost is accepted as built by the coordinator, 2026-12-26, with the supersession of spec 088 AC-5.2 limited to a sitting with a language; the pull request states it under known limits with the possible-cards 360 screenshot — a shorter single line would save about 24 of the 50px and not lift the buttons above the fold — the maintainer may still ask for a change
- `Ruling:` M1 to M4 were closed although the review skill defers Minors — the repository's rules require M3 and M4 and the other two are missing proof of approved behaviour — two examples and four sentences to revert
- `Ruling:` the implementation review ran before the full bin/ci — the run takes one system-suite slot and the push hook runs it on the final code — a failure found there is fixed after the review, unreviewed

## Deferred Minors

- `Finding:` M5 and M6, recorded as accepted limits in the spec (1.0.5) rather than fixed — deferred
- `Finding:` a token or art card read by its collector line shows add buttons the add refuses, issue #623, predating this branch — deferred

## User Approval

- Approved by: the coordinator, under the maintainer's delegation, 2026-12-26
- Date: 2026-12-26
- Lists approved: Rulings (the 12 above); the three uncovered-branch rulings; Deferred Minors (M5, M6, #623)
