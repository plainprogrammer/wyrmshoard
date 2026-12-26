---
date: 2026-12-25
spec: "142"
tags: [import, sqlite, bulk-writes]
---

# Lesson: A value that passes every check can still fail a multi-row insert

## Context

Spec 142's import writes a household's borrowed lots, and makes their loan locations with `Location.insert_all!` from the borrower's name in the file.

## What happened

The final review found that a name holding U+0000 passed the schema and the preview, then the apply answered 500, every time. `insert_all!` writes its values as quoted literals and not as binds, and SQLite refuses U+0000 inside a statement. A single `create!` binds its values and would have stored the same name. The wish notes had already met this (`CollectionImport::WishRows`), but nothing carried it to a new string field.

## What to do next time

When a string from a file, or one a user can set, reaches `insert_all` or `upsert_all`, the check before it must refuse U+0000, and an export that writes such a value must leave the character out, so that an instance's own file stays well-formed.

## Signals to watch for

A new string field in the export format; a new bulk insert of a value that until then was only saved one record at a time; a schema pattern that says what a string must contain but nothing about what it must not.
