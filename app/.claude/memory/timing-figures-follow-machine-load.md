---
name: timing-figures-follow-machine-load
description: The refresh timing example's figures follow the machine's load; check uptime and rerun before reading a slowdown
metadata:
  type: reference
---

`SCANNER_TIMING=1 bin/rspec spec/models/prices/refresh_timing_spec.rb` gave a first run of 25.2 s and a typical day of 11.4 s
with a load average of about 12 on the 8-core dev machine, and 15.3 s and 6.5 s minutes later at about 6, with the same code
(spec 111, 2026-12-24). The first pair looked like a regression against spec 089's 18.4 s and 7.4 s and was not one.

**How to apply:** run `uptime` beside any timing figure, and rerun on a quieter machine before reading a slowdown or writing
the figure into a document. Parallel workers on one machine make this the normal case.
