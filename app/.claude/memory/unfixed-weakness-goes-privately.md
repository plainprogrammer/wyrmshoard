---
name: unfixed-weakness-goes-privately
description: This repository is public, so a way to exhaust or break an instance that is not yet fixed is told to the maintainer privately, never written into commits, specs, pull requests or issues
metadata:
  type: feedback
---

A weakness that lets an input or a request exhaust or break a running instance, found and not yet fixed, goes to the maintainer privately (a worker tells its coordinator in a reply). Nothing public is filed for it, and no commit, spec, document, pull request text or issue states figures or the shape of the input, until the maintainer decides.

**Why:** the repository is public and people run these instances, so a written measurement or example is a recipe against them (coordinator's ruling, 2026-12-26).

**How to apply:** the rule covers an unfixed cost measured on a supported, honest file too, not only a hostile one (ruled 2026-12-26). Before filing an issue or writing an "out of scope" line about a limit that is missing, ask. If it is already committed and not pushed, rewrite those commits before the push. The same holds for a fix in the change itself: a comment, commit or spec never says how released code fails; write the fix as the new rule (2026-12-27).
