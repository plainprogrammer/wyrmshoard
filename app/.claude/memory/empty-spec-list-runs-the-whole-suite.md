---
name: empty-spec-list-runs-the-whole-suite
description: bin/rspec with an empty file list runs the whole suite, system specs included; in zsh one unmatched pattern empties the list (spec 126)
metadata:
  type: feedback
---

Before passing a built file list to `bin/rspec`, check that it isn't empty (and about the size you expect). Build it in bash with `shopt -s nullglob`, or name the files.

**Why:** with no arguments `bin/rspec` runs every spec, `spec/system/` included, which in a parallel run needs a suite slot. In spec 126 one pattern matched nothing, zsh dropped the whole `ls`, and the empty list started the suite without a slot (2026-12-24).

**How to apply:** any command of the form `bin/rspec $files` or `$(ls ...)`; a count printed beside it is not a guard unless the command stops on it.
