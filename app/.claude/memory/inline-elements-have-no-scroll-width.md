---
name: inline-elements-have-no-scroll-width
description: scrollWidth and clientWidth are 0 on an inline element, so a "not cut" assertion on an inline span always passes
metadata:
  type: reference
---

`scrollWidth` and `clientWidth` are both 0 on an inline element, so `scrollWidth <= clientWidth` passes however narrow its parent is.

**Why:** spec 157's plan measured a top-bar file name that way; both plan review rounds turned on it.

**How to apply:** measure a block box or a flex child, and see the assertion fail against a narrowed element before trusting it ([[headless-firefox-narrow-frame]]).
