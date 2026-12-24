---
date: 2026-12-24
spec: "116"
tags: [export, import, round-trip]
---

# Lesson: an export writes only what the reader accepts, for every stored value

## Context

The export format refuses some things, and an account's own export must always preview. Spec 116 carried a wish's note and its two times.

## What happened

The spec and plan had covered a stored note that the format refuses (blank, or holding U+0000). Nobody had asked the same of the times: applying a file with times in the future and then editing a wish leaves `updated_at` before `created_at`, and the next export was refused as `changed_before_added`. A clock set back does the same. Lots still have this on `main`.

## What to do next time

For each field a new table adds to the export, take every rule the reader judges it by and ask which stored value would break it, including values no form produces. Normalise in the writer, through one helper that the preview's reading of held rows uses too, so "nothing to change" still holds. Test with a row written straight to the database.

## Signals to watch for

A reader rule that relates two fields (order, uniqueness); stored times that an import may set; a column the format limits more narrowly than the database does.
