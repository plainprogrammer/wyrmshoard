---
name: sdd-has-no-spec-lint
description: sdd lint takes skills, plan, memory or progress only; for a spec it prints the usage line and exits 2, which is not a pass
metadata:
  type: reference
---

`sdd lint` takes `skills`, `plan <file>`, `memory <dir>` or `progress <file>`. There is no spec lint: `sdd lint <spec.md>` or `sdd lint spec <spec.md>` prints the usage line and exits 2.

**Why:** in a chain that ends in another command the exit status is lost, and the usage line reads like a quiet pass (spec 167, 2026-12-26).

**How to apply:** check a spec by the self-review list and its read-only review, and don't report it as linted.
