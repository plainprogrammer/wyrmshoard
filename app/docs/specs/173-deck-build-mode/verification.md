# Verification: spec 173, build mode on the deck page

## Implementation review

SPEC-ALIGNED after the fix pass, 2026-12-27.

One read-only reviewer on Opus read the branch against the spec and the plan, the screenshots included, and ran no tests.
Its verdict at the head it read was not yet aligned, with one criterion not met.

| Grade | Found | Closed | Deferred |
|---|---|---|---|
| Critical | 0 | 0 | 0 |
| Important | 3 | 3 | 0 |
| Minor | 10 | 6 | 4 |

There was one fix pass and no second review. Of the three lines of the Important findings' documents, one, in
`.claude/rules/multi-tenancy.md`, is left to the maintainer. The deferred Minors are in `evidence.md`.

The reviewer counted 254 of 271 changed branch outcomes covered at the head it read; `evidence.md` has the count after
the fix pass and each uncovered one.

Review Focus: the five entries hold after the fix pass.

## In the browser (tasks T9 and T10)

`spec/system/deck_build_spec.rb` (focus, the double-tap and held-key guards, a refusal in view, scripting off) and
`spec/system/deck_build_layout_spec.rb` (360px and wide, both themes, touch targets, focus clearance), headless Firefox.
A phone width is a same-origin frame 360px wide.

## Screenshots

Made-up cards and places, light and dark set with `data-theme`, by a throwaway spec that isn't committed.

| State | Light | Dark |
|---|---|---|
| The build page, 360px: a stepper, a disabled "+" with its reason, the last-action line, the cuts line | [light](screenshots/build-360-light.png) | [dark](screenshots/build-360-dark.png) |
| The build page, wide: zones in columns, the count and shape panel | [light](screenshots/build-wide-light.png) | [dark](screenshots/build-wide-dark.png) |
| The Considering zone, 360px, with its two move buttons | [light](screenshots/build-considering-360-light.png) | |
| The cuts place page, 360px | [light](screenshots/cuts-place-360-light.png) | |
| The deck page's head with "Build", 360px | [light](screenshots/deck-head-360-light.png) | |

## Not verified

- A real phone: a double tap, the sticky bar over the tab bar and safe-area insets.
- A screen reader, and Safari or Chrome: the browser examples run in Firefox.

## Distillation

2026-12-27: into `docs/architecture/collection-and-lots.md`, `data-portability.md` and `tenancy-and-accounts.md`, with
their Distillation logs and the specs index row (Frozen, plan retirement owed). No decision of this spec needs an ADR.
