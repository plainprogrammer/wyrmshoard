# 0035: Wishes make the export format version 5

## Status

Accepted (2026-12-24). Written with spec 116. The maintainer ruled on 2026-12-24 that version 5 carries the price as `max_price`, that an applied file replaces the wish list, removals confirmed, that `added_at` and `changed_at` travel, and that a wish that can't resolve stops the whole file (spec 116 decisions 1, 2, 4 and 7). The finish rule below was ruled with the spec's approval.

**Date:** 2026-12-24
**Feature:** 116-wishes-in-export-import

## Context

[ADR 0020](0020-export-format.md) and the format document's "Versions" section raise the version for "a new field that holds data the collector owns", because a reader of the earlier version ignores fields it doesn't know and would drop the data without a word. Spec 110 added the wish list (the `wishes` table) and left it out of the export until issue #490, with a hold on any release until then. Spec 094 decision 8 ruled that wishes make version 5, with a `wishes` array keyed by external keys.

Facts that shape the choice:

- A file carries no internal id (ADR 0020), so a wish names its card and its printing by the catalog source's ids, as a lot names its entry.
- A wish already holds the price the collector would pay (`max_price_cents`), typed on the add and edit forms, though no page shows market prices beside it yet (issue #491).
- The app's match of two wishes is the printing and finish for a printing wish, and the card and finish for an any-printing wish (spec 110 decision 1); a source may move a printing to another card.
- The export always writes the newest version (spec 029 decision 2), so the preview and apply read it in the same change.

## Options considered

### Option A: Version 5 with a required `wishes` list, the price included (chosen)

**Pros:** each released shape is final; an older instance refuses the file as newer instead of dropping the list; no version 6 for the price. **Cons:** instances on version 4 can't read new exports, even for a collector with no wishes.

### Option B: Version 5 without the price; #491 adds it as version 6

**Pros:** leaves the price to the issue that shows it. **Cons:** contradicts spec 094 decision 8, which lists it; every export between the two loses a price a collector typed, and spends a version on one field.

### Option C: An optional `wishes` field in version 4, no new version

**Pros:** older instances keep reading new exports. **Cons:** they would ignore the list and drop it on apply without a word, which the format's versioning rule exists to prevent; version 4 is released.

### Option D: Write version 4 for an account with no wishes, 5 otherwise

**Pros:** older instances can read some exports. **Cons:** two shapes to write and test; the maintainer ruled that the export writes the newest version (spec 029 decision 2).

## Decision

- **Version 5** adds one required top-level list, `wishes`, possibly empty. Each wish has `identity` (the card: collectible type, source id and name), `entry` (the printing as a lot's, or `null` for any), `finish` (or `null`), `quantity` (1 to 9,999), `max_price` (in the file's currency, in the form of `price_paid`, or `null`), `note` (at most 200 characters, or `null`), `added_at` and `changed_at`. Versions 1 to 4 and their schemas are unchanged.
- **A wish's identity in a file** is its printing and finish for a printing wish, and its card and finish for an any-printing wish, the app's own match; the file never holds two of one identity (`duplicate_wish`, a rule a schema can't state). A printing wish's `identity` is information only.
- **The preview and apply read versions 1 to 5.** A version 5 file replaces the collector's wishes; a version 1 to 4 file says nothing about them and leaves them alone, because a missing list is never read as "none".
- **A wish's finish is resolvable when the instance knows it,** as one of the collectible's own finishes or one the catalog lists for any printing of that type; it need not be one the wish's printing lists today, so a stored wish restores, and a file's wishes stay bounded by the catalog.

## Consequences

- An instance that reads only version 4 can't read exports written from now on; the file says it is newer, as the format requires.
- The Coverage tables list `wishes` and its columns as exported, and the suite fails if a column is added without a line.
- The release hold of spec 110 decision 12 is lifted.
- A wish whose card or printing a catalog no longer has stops the whole file, as a lot's entry does.
- Planned cards (2.0) take a later version (spec 094 decision 8).
- No migration: the table is unchanged.
