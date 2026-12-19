---
date: 2026-12-19
spec: "099"
tags: [ci, path-filter, specs, documentation]
---

# Lesson: A file an app spec reads joins the app's trigger list, and frozen specs say the opposite

## Context

Spec 099's guard spec (`spec/project_config_spec.rb`) reads `site/.claude/settings.json`. Spec 095 decision 7's rule is that a guard spec that reads a file outside `app/` must run when that file changes, so the file has to be in `WyrmsHoard::PushScope::APP_TRIGGERS` and in both `paths` lists of `app.yml`, which `spec/image_publishing_spec.rb` holds equal.

## What happened

Adding the path was three lines. What it cost was everything that said a site-only change starts none of the app's CI: spec 098 AC-2.3 and spec 100 AC-2.2 (both frozen, so recorded in the index in both directions and in the new spec's header, with a PATCH of the new spec when the second was found late), the header comments of `app.yml` and `site.yml`, a step comment from a merged pull request that landed while the branch was open, the `APP_TRIGGERS` comment, two area doc paragraphs and a Named constants row, the layout document's CI bullets, and about 48 `app.yml:N` line references that every inserted line shifts. The reviews found the supersession of 098 in round one and the Named constants row and the line references only in the implementation review. A second claim also turned out false: the "full `bin/ci` in the pre-push hook" is a hook of the app's settings, so a session started in `site/` has none.

## What to do next time

Before adding a file to the trigger list, `git grep` the repository (excluding `deploy/` and `.kamal/secrets`) for "names no path", "none of the app's CI", "no path of the", "every root file" and the file's folder name next to "filter", and for `app.yml:` line references; list each hit in the spec's tasks, and record any frozen spec it contradicts as a supersession in both directions in the index. Update the Named constants row and the line references in the same commit as the two `paths` lists.

## Signals to watch for

A new `RepositoryRoot.path(...)` or `Rails.root.join("..", ...)` read of a file outside `app/`; a comment that says one folder "starts none of the app's CI"; a frozen spec's acceptance criterion that quotes the filter's contents; an area doc that holds a line range of a workflow.
