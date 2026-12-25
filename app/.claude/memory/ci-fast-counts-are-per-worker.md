---
name: ci-fast-counts-are-per-worker
description: bin/ci fast prints one example count per worker; add them before reporting a total
metadata:
  type: reference
---

`bin/ci fast` (and the parallel RSpec step) ends with one "N examples, M failures" line per worker. The run's total is
their sum, not either line. In spec 123 (2026-12-24) a baseline was first reported as 3167 examples, one worker's line,
when the run held 5913.
