---
name: timing-figures-follow-machine-load
description: The refresh timing example's figures follow the machine's load; check uptime and rerun before reading a slowdown
metadata:
  type: reference
---

`SCANNER_TIMING=1 bin/rspec spec/models/prices/refresh_timing_spec.rb` gave a first run of 25.2 s and a typical day of 11.4 s
with a load average of about 12 on the 8-core dev machine, and 15.3 s and 6.5 s minutes later at about 6, with the same code
(spec 111, 2026-12-24). The first pair looked like a regression against spec 089's 18.4 s and 7.4 s and was not one.

The 1-minute load alone predicts badly (spec 116, 2026-12-24): an import apply missed its 4 s write transaction bar in a run
that started at a 1-minute load of 8 (5-minute 17), and met every bar in a run that started at 33. Since
[#553](https://github.com/plainprogrammer/wyrmshoard/issues/553) the deck, proxy and wish import timing specs print the
load and report a loaded miss as no measurement (`spec/support/timing_load.rb`); the other timing specs don't use it.

**How to apply:** run `uptime` beside any timing figure, read the 5-minute load as well as the 1-minute one, and rerun on a
quieter machine before reading a slowdown or writing the figure into a document. Parallel workers on one machine make this
the normal case.
