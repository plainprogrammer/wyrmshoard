# Feature 147: An import file can't stall or break the preview through a lot or a proxy

**Type:** bounded
**Status:** Approved (Gate A, 2026-12-26, by the coordinator under the maintainer's delegation; v1.1.0 approved 2026-12-26 by the coordinator under the same delegation, on the maintainer's ruling of that day)
**Version:** 1.1.0
**Created:** 2026-12-26
**Last Updated:** 2026-12-26
**Branch:** `147-import-bounds-lots-and-proxies`
**Frozen:** the current rules are in [`data-portability.md`](../../architecture/data-portability.md) (whole spec); see the [specs index](../README.md)

## Problem

A signed-in collector's hostile or damaged export file can make the import preview or apply raise, time out or hold a worker for minutes: spec 116 bounded a wish's strings, and a lot's, a proxy's, the header's and the lists' are still unbounded ([#560](https://github.com/plainprogrammer/wyrmshoard/issues/560)). A version 1 or 2 file also raises through a field its version doesn't define (found while specifying). An account's own export can also be refused: a lot whose stored change time is before its added time is written as it is, and the reader refuses it.

## Terms

- **Long string:** a string of the file over 1,000 characters (`ExportFormat::Rules::LONGEST_PATTERNED`), or over the `maxLength` its field's schema states.
- **Number literal:** a JSON number as the file writes it, with its sign, point and exponent.

## Acceptance Criteria

### Story 1: a hostile or damaged file gets an answer, not an error or a wait

- [ ] **AC-1.1** Given a file with 999 or more lots, or as many proxies, one of whose `source_id` holds U+0000 or is over 1,000 characters When it is previewed Then that row is "Not in this instance's catalog", the other rows are judged as usual and nothing raises
- [ ] **AC-1.2** Given any string of the file that a schema judges (header, `profile`, `locations`, `decks`, a lot with its entry and either form of `location`, a proxy, a wish) is long When it is previewed Then no schema pattern is handed more than 1,000 characters, or more than one over the field's `maxLength`
- [ ] **AC-1.3** Given a long string in a field with a `maxLength` (a location or deck name, a lot's location, a proxy's deck, `borrowed_by`, `from`, a wish's note) When it is previewed Then it is judged once, as over that length, at the same field, whatever else is wrong with it; a long string in any other field is judged as a short string of its kind is (same rule, same field)
- [ ] **AC-1.4** Given an object of the file has a key over 60 characters that no field names When it is previewed Then a problem about that key names it cut to 60 characters and "…"; and a proxy or a lot's `location` with more than 10 keys no field names is reported for 10 of them at most
- [ ] **AC-1.5** Given a lot whose well-formed `price_paid` has 30,000,000 digits When it is previewed Then the row is "price_paid is too large to record" within the time a short price takes to judge, plus reading the file: the string is not converted to a number
- [ ] **AC-1.6** Given a row that has a problem and a long location, deck, zone or borrower name When it is previewed Then no long string is normalised or case folded, and the row's line holds at most 1,000 characters of each value
- [ ] **AC-1.7** Given a lot, proxy or held row with a long set code, number, language, finish, condition, price or card name When its line is written Then each value is cut to 1,000 characters before it is read by the page's text helpers
- [ ] **AC-1.8** Given a file holding a number literal of 1,001 characters or more anywhere (an integer, a decimal, an exponent form, negative or not, in a field the format defines or not) When it is previewed Then it is refused as not readable JSON, with the sentence such a file has today, and no number of it is converted
- [ ] **AC-1.9** Given a number literal of exactly 1,000 characters, or a run of more than 1,000 digits inside a string or a key, after an escaped quote or an escaped backslash When it is previewed Then the number rule says nothing: the string rules and the schema judge it as before
- [ ] **AC-1.10** Given a version 1 or 2 file whose lot has any value at all as `location` (an object naming a borrower, or a deck and zone, among them), with or without a `decks` key of any shape When it is previewed and applied Then the field is ignored: nothing raises and the lot is applied in no location
- [ ] **AC-1.11** Given a version 1, 2 or 3 file with a `decks` or `proxies` key, which its version doesn't define When it is previewed Then no value under it is read
- [ ] **AC-1.12** Given `locations` and `decks` over their limit When the file is previewed Then no name past the first 500 of a list is normalised, case folded or judged, by the schema or by any other rule
- [ ] **AC-1.13** Given a file whose `lots` is missing or isn't a list When it is previewed Then its lists are cut and its proxies and wishes checked one at a time, as when `lots` is a list
- [ ] **AC-1.14** Given a file with many problems outside its rows (thousands of repeated location names among them) When it is refused Then finding the first one costs in proportion to their number, not to its square
- [ ] **AC-1.15** Given a lot or a proxy whose `location` or itself has an unknown key holding a line break When it is previewed Then it is a problem row, as for any unknown key, not a refusal of the file
- [ ] **AC-1.16** Given a file with more than 1,000 rows (lots, proxies and wishes together) that the format's schema refuses When it is previewed or applied Then it is refused whole with "This file isn't a well-formed export: more than 1,000 of its rows have problems.", no row after the one that passes 1,000 is checked and no rule across rows is judged. A row the schema accepts doesn't count, whether its problem is a rule a schema can't state or something this instance's catalog can't resolve
- [ ] **AC-1.17** Given a file holding more than 1,000,000 objects and arrays When it is previewed or applied Then it is refused as not readable, before it is parsed, with "This file holds more than 1,000,000 objects and lists, so it can't be an export Wyrm's Hoard reads."

### Story 2: an account's own export always reads back

- [ ] **AC-2.1** Given a stored lot, borrowed or not, whose change time is before its added time When the account is exported Then its `changed_at` is its `added_at`
- [ ] **AC-2.2** Given such an export of a collection of one's own When it is previewed against the same collection Then no row has a problem, and the file has nothing to change; and so for a household collection's export of such a lot that isn't lent (a household applies no file while it lends)
- [ ] **AC-2.3** Given such a lot of a household collection that is borrowed When the household exports Then the file is well-formed

### Non-functional

- [ ] **AC-3.1** Given the 50,000-lot files of the existing timing specs When previewed and applied Then their bars still hold (preview under 30 s, apply under 30 s). A time is reported as a measurement only from a quiet machine

## Contracts

- `ExportFormat::Rules.parse(bytes)`: a number literal over `LONGEST_NUMBER` = 1,000 characters answers `not_json`, found by one pass over the text before it is parsed. The pass follows strings and their escapes, so a digit inside a string is never a number. It runs no regexp over the whole file, since one over 32 MB can pass the 1 s regexp timeout. **Why 1,000:** no field of the format needs more than a few dozen characters of number (a quantity has 4, a version 1; prices and times are strings); 1,000 converts in microseconds; it is the bound a string already has. A number too large for a float is refused the same way today. Ruled by the coordinator, 2026-12-26.
- Both of AC-1.16's and AC-1.17's numbers are this reader's limits, like its limit on a file's size, not rules of the format. `ExportFormat::Rules.parse` answers `too_many_values`, found by the same pass as the number rule, which counts no bracket or brace inside a string or a key. `ExportFormat::Rules.problems_in(data, most_bad_rows:)` answers `too_many_bad_rows` alone when the reader's limit is passed; a caller that gives none checks every row, as the format's examples need. An account's own export is within both: it writes no row the schema refuses, and at the size the reader takes it holds far fewer objects and arrays. Ruled by the maintainer, 2026-12-26.
- `ExportFormat::Rules`, the schema check: every string and object key it hands a schema is bounded first, whatever part of the file it is in. A string over its `maxLength` is handed as a stand-in that fails `maxLength` and passes the field's pattern. The file's own values are not changed.
- The rules a schema can't state read the lists as cut as the schema does, read a field only in a version that defines it, and find the first header problem in one pass.
- `CollectionImport`: a borrowed lot and a zone are read only from a version that has them (5 and 4); a lookup of source ids leaves out an id holding U+0000 or over 1,000 characters; a `price_paid` or `max_price` longer than the largest the column records is too large without conversion; a lot's and a proxy's `described` and `name` are cut as a wish's are.
- `CollectionExport` and the preview's reading of held lots: a lot's `changed_at` is the later of its two stored times, through the helper a wish uses.
- `docs/export-format/README.md` says what a writer or another reader meets: this reader reads no number over 1,000 characters, no file over the two limits of AC-1.16 and AC-1.17, and a lot's `changed_at` is written as `added_at` when the stored time is the earlier. No schema, version or example changes. `docs/architecture/data-portability.md` is updated.
- Supersedes: spec 116 FR-3 in part (a long wish note with a second fault was reported for both; now for its length only). From AC-1.16, also in part: spec 025 decision 10 (its whole-file refusals gain two), spec 068 decision 18 and spec 116 FR-3 (a row's problem never refused the file; past 1,000 rows the schema refuses, it is refused whole).

## Out of Scope

- Echoed values: the page still writes a long name, email address, type or finish that a reason, a refusal or a note quotes, at most the file's own size.
- A blank `finish` or `condition` written straight to the database: no write path of the app can store one.
- Another limit on the upload, a job for the preview, or a change of the regexp timeout.

## Changelog

| Version | Date | Change |
|---|---|---|
| 1.1.0 | 2026-12-26 | Added AC-1.16 and AC-1.17 and their contract; removed "The number of rows a file holds" from Out of Scope: rows the schema refuses and a file's objects and arrays are now bounded, and other rows by the file's size. The maintainer's ruling of 2026-12-26. |
