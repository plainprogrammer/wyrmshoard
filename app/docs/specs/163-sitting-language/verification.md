# Verification: spec 163, a language for a scanner sitting

## In the browser (Task T7, 2026-12-26)

`spec/system/scanner_language_spec.rb`, 6 examples, 0 failures, headless Firefox with the synthetic camera.

| Criterion | Example |
|-----------|---------|
| AC-1.2, AC-3.1 | sets a language and adds a printing in it |
| AC-3.3 | drops the result when the language changes |
| AC-3.4 | keeps the result when only the condition changes |
| AC-3.5 | adds the printing on the button after a change elsewhere |
| AC-1.8 | keeps the code whole at 360px |
| FR-3 (360px) | keeps the pane and the sheet inside 360px |

Each of these was seen to fail with its behaviour broken, then restored: the hidden `shown` field sent empty (AC-3.3), the after-add line without the printing's language (AC-3.5), `c-scan__dest-lang` allowed to shrink (AC-1.8) and `c-scanpane__meta--language` set to `nowrap` (FR-3, the pane scrolled sideways). "Keeps the result" and the sheet's width were not broken on purpose.

## Screenshots (FR-3)

Factory data with placeholder printings (no card images), sitting on Japanese, Near mint, "Blue binder". Taken from a same-origin frame at the width named, light and dark with `data-theme`, by a throwaway spec that isn't committed.

| State | Light | Dark |
|-------|-------|------|
| Top bar with "JA", 360 × 640 | [light](screenshots/top-bar-360-light.png) | [dark](screenshots/top-bar-360-dark.png) |
| Destination sheet with the Language field, 360 × 640 | [light](screenshots/destination-sheet-360-light.png) | [dark](screenshots/destination-sheet-360-dark.png) |
| A result with the read-language warning, 360 × 640 | [light](screenshots/result-note-360-light.png) | [dark](screenshots/result-note-360-dark.png) |
| Possible cards, both notes, 360 × 640 | [light](screenshots/possible-cards-360-light.png) | [dark](screenshots/possible-cards-360-dark.png) |
| The same, scrolled to the end | [light](screenshots/possible-cards-360-scrolled-light.png) | [dark](screenshots/possible-cards-360-scrolled-dark.png) |
| Possible cards, both notes, 390 × 844 | [light](screenshots/possible-cards-390-light.png) | [dark](screenshots/possible-cards-390-dark.png) |

Read by eye: nothing scrolls sideways, no control is cut at its side, and the band, the tags and the notes are readable in both themes. What the shots do show:

- With possible cards at 360 × 640 the add buttons are below the fold until the pane's body is scrolled.
- With a language set, a possible card's "All printings" wraps to a line of its own, at 360px and at 390px.
- At 360 × 640 the placeholder names in the possible cards' missing images break mid-word ("Lightnin / g Helix"). This is how a missing image draws at that width, not something the language adds.

## A departure from spec 088 AC-5.2 while a language is set

Measured on the not-sure pane, images' height and how far the pane's body scrolls:

| Viewport | No language | Japanese, no note | Japanese, both notes |
|----------|-------------|-------------------|----------------------|
| 390 × 844 | 288px, 0 | 266px, 0 | 218px, 0 |
| 360 × 640 | 122px, 0 | 96px, 2px | 96px, 50px |

The details line is 72px with a language and 44px without one. AC-5.2 asks for 278px or 288px images at 390 × 844, and 122px with no scrolling in the pane at 360 × 640; with a language set neither holds. Spec 163 supersedes AC-5.2 while a language is set; the wrap was accepted at Gate B (2026-12-26). With no language set the pane is unchanged.

## Implementation review

SPEC-ALIGNED: 0 Critical, 0 Important, 6 Minor (one read-only reviewer on Opus, 2026-12-26, `6b310de5..d1eae5ef`; it read and ran nothing).

It checked patch 1.0.3 by name and found it holds in a printings row, a possible-cards row and the frame, with no path contradicting it. Only the three allowed existing spec files changed, and the first merge of `main` kept both sides of the specs index.

| Finding | What it was | How it closed |
|---------|-------------|---------------|
| M1 | No example for a first language set while a result shows | Example added (`spec/requests/scanner/sitting_language_spec.rb`); seen to fail with the drop made to need an earlier language |
| M2 | "No ‹language› printing" was not followed through "Show 20 more" | Example added (`spec/requests/scanner/selection_language_spec.rb`); seen to fail with the second request losing the language |
| M3 | The catalog docs named neither `languages` nor the held languages | A sentence and a Sources line in `catalog-core.md` and in `catalog-operations.md` |
| M4 | No upgrade note for the migration | Added to `docs/releasing.md` |
| M5 | A result drawn before a change made elsewhere can stay | Accepted limit (spec 1.0.5) |
| M6 | A token or art card with an unsearchable printing in the language is said to have none | Accepted limit (spec 1.0.5); its add is refused already (#623) |

`main` moved again after the review (spec 162). The second merge conflicted in `db/schema.rb`'s version line (kept `2026_12_26_180000`, the later) and in the specs index (both rows kept); all of `spec/migrations` then ran, 128 examples, 0 failures.

## Distillation

2026-12-26, before the merge: into [scanner](../../architecture/scanner.md) (with Task T8), [catalog core](../../architecture/catalog-core.md) and [catalog operations](../../architecture/catalog-operations.md), each with a Sources line and a Distillation log row naming "spec 163's pull request"; the area list in `docs/architecture/README.md`; the index row (Frozen, plan retirement owed). No ADR: no new decision of lasting weight.
