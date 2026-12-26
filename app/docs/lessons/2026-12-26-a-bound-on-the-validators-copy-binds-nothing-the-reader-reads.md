---
date: 2026-12-26
spec: "147"
tags: [import, validation, review]
---

# Lesson: a bound on the validator's copy binds nothing the reader still reads

## Context

Spec 147 hands the JSON schema a copy of an import file with long strings and surplus unknown keys cut, and leaves the file itself to the reader.

## What happened

The copy kept only the first ten keys no field names. A version 4 file's lot could carry a field that version doesn't define after those ten: the copy dropped it, so the schema passed the lot, and the reader, which read the whole file, still used the value and normalised all of it. A bound added to stop long values had opened a new way to one. The review found it; the branch's own tests did not.

## What to do next time

When a check is made on a reduced copy of an input, list what the reader reads from the original and make sure the check sees every one of those fields, or the reader ignores it. Gate each field by the format version that defines it, in the reader as in the schema. Test a field the version doesn't define, placed past whatever the copy keeps.

## Signals to watch for

A validator given a different object than the code that acts on the input; a "keep the first N keys" cut; a reader branch that doesn't test the file's version.
