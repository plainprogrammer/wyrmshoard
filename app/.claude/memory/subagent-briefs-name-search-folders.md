---
name: subagent-briefs-name-search-folders
description: A subagent brief names the folders to search and forbids a recursive search from the top or over config/
metadata:
  type: feedback
---

A subagent's brief says: search `app/`, `lib/`, `spec/`, `script/` and `docs/` by name; never search recursively from
`.` or over `config/` (read `config/routes.rb` by its path). See [[secret-files-user-verified]].

**Why:** a recursive search walks past the files a read rule names.

**How to apply:** put it beside the off-limits list in every dispatch, reviewers included.
