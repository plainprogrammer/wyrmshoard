---
name: ci-fast-outruns-the-foreground-limit
description: bin/ci fast with two workers takes longer than a foreground command may run on a loaded machine; run it in the background
metadata:
  type: reference
---

`PARALLEL_TEST_PROCESSORS=2 bin/ci fast` took 7 minutes at a 1-minute load of about 10 and 17 minutes at about 20
(spec 131, 2026-12-25). A foreground command is stopped at 10 minutes.

**How to apply:** start it with `run_in_background`, redirect its output to a file, and run no other spec in the
worktree until it ends.
