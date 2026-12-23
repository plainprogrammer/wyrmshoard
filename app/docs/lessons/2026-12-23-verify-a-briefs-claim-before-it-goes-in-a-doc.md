---
date: 2026-12-23
spec: "none (#508)"
tags: [docs, review, process]
---

# Lesson: Verify a brief's factual claim before it goes in an area doc

## Context

Issue #508 and the maintainer's 2026-12-17 ruling say a Ruby upgrade changes `.ruby-version`, the `Dockerfile` and `Gemfile.lock` together. The brief asked for the area doc to say a Dependabot Ruby-image bump is red until `.ruby-version` and `Gemfile.lock` follow.

## What happened

The doc was written as briefed. The Opus review then showed that `Gemfile` and `Gemfile.lock` carry no Ruby version and the guard compares only `.ruby-version`, so the claim was wrong; the real extra files are the checksum in `session-start.sh` and the documents that name the version. Fixed in the same pull request.

## What to do next time

Before a brief's factual sentence goes into an area doc, grep the files it names for the thing it claims (here `grep -n "RUBY VERSION" Gemfile.lock`). A ruling's wording is a rule, not evidence of how the files behave; raise a mismatch with the maintainer.

## Signals to watch for

"X and Y follow" claims about files nobody has opened; a guard that reads one file while the prose names three.
