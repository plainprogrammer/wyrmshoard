---
date: 2026-12-19
spec: "100"
tags: [ci, probe, pre-push-hook, coordination]
---

# Lesson: run a probe meant to fail from main, after the merge

## Context

Spec 100 (#515) added an old-name check step to the `Site` workflow. AC-2.3 asked for a probe on GitHub: a pull
request whose only change is an old-name form in a site page, with the `Site` step red.

## What happened

The worker based its probe branch on the feature branch `100-old-name-site`. The branch's diff from `origin/main` then
held the feature's `app/script/` and `app/spec/` changes as well as the probe line, so the pre-push hook ran the full
`bin/ci`, the old-name step failed on the probe line (as it should), and the hook blocked the push. The only ways round
were `git push --no-verify` or pushing through the GitHub API, both of which route round a guard; the worker took
neither and PATCHed AC-2.3 to accept the local failing run instead.

After #522 merged, the same one-line commit cherry-picked onto `main` had a diff under `site/` only. The hook found no
path the app's CI reads and ran nothing, the push went through, and probe pull request #523 showed the `Site` run red
on the old-name step alone (run 50491082229), with no `App` run.

## What to do next time

When a probe commit must fail a check that the pre-push hook also runs, don't base it on the feature branch. Merge the
feature first, then branch the probe from `main` so its diff holds only the probe line, and record the GitHub half of
the criterion as owed after the merge (as spec 098 did for its push run). Never bypass the hook to get a red run.

## Signals to watch for

- A criterion that asks for a deliberately red CI run on a branch that also changes app code.
- A probe push blocked by the pre-push hook on the very failure it is meant to show.
- A worker proposing `--no-verify` or an API push "just for the probe".
