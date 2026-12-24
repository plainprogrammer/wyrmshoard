# Verification: 113 Design System: Households

**Spec:** [spec.md](spec.md) (v0.5.0) · **Date:** 2026-12-24

The maintainer ruled Q1 to Q4 on 2026-12-24, each as the documents already read; the pending marks are cleared. The full `bin/ci` runs at the push, with a slot.

## Runs

| Run | Result |
|---|---|
| `bin/rspec` of the households, wish-list, design-system-files and small-controls specs and `spec/requests/households_invisible_spec.rb`, before the last CSS fix | 124 examples, 0 failures |
| `bin/rspec` of the households and design-system-files specs, after it | 59 examples, 0 failures |
| `bin/ci checks` (RuboCop, YARD, comment ratchet, Brakeman, audits, licences, old name) | passed |

The [screenshots](screenshots/) are the previews of AC-5.1 in headless Firefox, light and dark, at 1280px and in a 390px frame, 16 images, each looked at: none scrolls sideways (measured by the script) and none is clipped.

## Acceptance criteria

The verdicts of the implementation review, with the fixes it led to.

| AC | Verdict | Evidence |
|---|---|---|
| AC-1.1 | Met | `CollectionSwitch.md` |
| AC-1.2, AC-1.3 | Met | `spec/system/design_system_households_spec.rb`, "the collection switch" |
| AC-1.4 | Met | `previews/CollectionSwitch.html` |
| AC-2.1, AC-2.2 | Met | `HouseholdPage.md` and its two previews |
| AC-2.3 | Met | the same spec file, "a household page" |
| AC-2.4 | Met | `ConfirmPage.md` |
| AC-3.1, AC-3.2 | Met | `MoveBetweenCollections.md` and its two previews |
| AC-3.3 | Met | the same spec file, "a result line" |
| AC-4.1 | Met | README |
| AC-4.2 | Met | A search of the three documents and five previews for every word of decision 9's third column: none names its thing. The hits mean something else: `value="shared"` and `role="group"`, "gives", "admin pages" (the account holders' pages), the contract's "user id" and "signed-in user", the ADR's file name, and "everyone shares one more" |
| AC-4.3 | Met | The twelve documents |
| AC-5.1 | Met | [screenshots](screenshots/) |
| AC-5.2 | Met | `spec/design_system_files_spec.rb`, "the households block (spec 113)" |
| AC-5.3 | Met | The diff against the merge base under `app config db lib` lists only `additions.css` |

The accessibility requirement's coarse-pointer reading is measured, not only read: the switch's buttons stay whole and at least 44px high under `apply_coarse_rules` at 345px.

## Implementation review

**SPEC-ALIGNED** (read-only Opus, high effort, HEAD `dd1b0349` against `ab5ddd90`): 0 blocking, 2 major, 9 minor, 5 nits. All were fixed in one pass, with a failing example first for the three in the CSS.

| Finding | Fix |
|---|---|
| M1: the household page had no drawing between #381 and #384, and a part was given to an issue that can't build it | Spec 0.4.3 and `HouseholdPage.md`, "Before #384"; the parts table moves state 2, the refusal and the counts to #384 |
| M2: the README said no URL names a collection, against the Export link's `kind` | Reworded |
| m1 to m3: menu items underlined on hover; a deck's confirmation lost the 44px buttons and others stood 38px; plain paragraphs drew at the browser's defaults | CSS, with examples |
| m4 to m7, m9: where each move lands; the price line's place; the plural remainder; which confirmations delete; `#bulk` carries the kind | Documents |
| m8: two Q2 passages unmarked | Marked |
| n1 to n5: index status; assertions that could not fail; a stale example name; titles and header; sample place names | Fixed |

## Deviations from the plan

- One control of the plan's browser proof could not fail (`.c-household p` also wrapped the code); the implementer rewrote it to measure `c-code`'s own rule.
- CSS beyond the plan, each found by looking at the previews or by review, each with an example: the member menu's colours, the sections' spacing, `c-menu__note`, the plain paragraphs, the code at the mono face's only weight (400).
- The plan asked for curly apostrophes; the app writes them straight, so the documents do too.

Changes after the review: its fix pass, and the rulings' text (spec 0.5.0: the pending marks removed from the spec, documents and two preview comments). No rule, word or CSS changed with the rulings.

## Owed

- After the merge, the issue changes of the spec's "Issues the rulings change" table.

## Distillation (2026-12-24)

The design system documents, previews and `additions.css` are the feature's home, as for spec 105: the README's Households section and the three component documents carry the rules, with the neighbouring documents' lines. The index row is frozen by them, its plan owed retirement after the merge, and the supersessions of spec 090 and spec 105 are recorded in both directions. No area doc under `docs/architecture/` changes: no household behaviour exists yet. No ADR is proposed.
