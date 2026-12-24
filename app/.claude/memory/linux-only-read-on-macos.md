---
name: linux-only-read-on-macos
description: To exercise a Linux-only file read on the macOS dev machine, point the default path at a fake file for one spec run, then restore it
metadata:
  type: reference
---

macOS has no `/proc`, so code that reads it answers nil in every local run while CI's Linux runners take the other branch.
Spec 111 (2026-12-24, `Prices::ProcessMemory`) pointed the constant for the default path at a small file in the scratchpad
for one run of every spec that reaches it, then restored it with `git checkout -- <file>`: a cheap check that no example
depends on the figure being nil, before the first push finds out.

**How to apply:** also give the default path one example of its own that skips where the file is missing, with the path
written out in the example, so a wrong constant fails on Linux and doesn't skip.
