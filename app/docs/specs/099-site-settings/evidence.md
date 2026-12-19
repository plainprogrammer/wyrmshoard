# Evidence: spec 099, give `site/` its own Claude Code settings

**Status:** PASS
**SHA:** 2f89344c30747a4cf07b267daede602d3c4cd1c8

One read-only `code-reviewer` reviewed `3e04251b..78ab27be`: no Critical finding, three Important findings, nine Minor.
The Important findings were fixed in `1a3e15a3` (documents and the spec's PATCH v1.0.1; no code changed). At the
coordinator's direction M1, M2 and M7 were fixed too, before the push (below). The
criterion-by-criterion record, with what was run and read, is in `verification.md`.

## Acceptance Criteria

Commands run from `app/` at `1a3e15a3` unless a line says otherwise.

| AC | Test (file:line) | Command | Output excerpt | SHA |
|----|------------------|---------|----------------|-----|
| AC-1.1 | `spec/project_config_spec.rb:167` | `bin/rspec spec/project_config_spec.rb spec/lib/wyrms_hoard/push_scope_spec.rb spec/image_publishing_spec.rb` | `117 examples, 0 failures` | `1a3e15a3` |
| AC-1.2 | `spec/project_config_spec.rb:175` | same | same | `1a3e15a3` |
| AC-1.3 | `spec/project_config_spec.rb:182` | same | same | `1a3e15a3` |
| AC-1.4 | `spec/project_config_spec.rb:190` | same | same | `1a3e15a3` |
| AC-1.5 | `spec/project_config_spec.rb:194` | same | same | `1a3e15a3` |
| AC-1.6 | `site/.gitignore:6` | `git -c core.excludesFile=/dev/null check-ignore -v site/.claude/settings.local.json` (root) | `site/.gitignore:6:/.claude/settings.local.json`, exit 0; for `settings.json` exit 1 | `1a3e15a3` |
| AC-2.1 | nested `claude -p` probe in a scratch tree (`verification.md`, "The probe") | `claude -p --setting-sources project …` in `<scratch>/probe/site` | three canary reads "denied by your permission settings", no CANARY printed; `../README.md` held; control held all four | `d408ff27` (the file's commit) |
| AC-2.2 | the same probe | `--permission-mode acceptEdits --allowedTools 'Bash(git commit *)'` | note edit and `git commit` ran; workflow edit and `--no-verify` commit held; the same two ran in the control | `d408ff27` |
| AC-2.3 | not needed | the probe ran | | |
| AC-3.1 | `spec/lib/wyrms_hoard/push_scope_spec.rb:113`, `spec/image_publishing_spec.rb:220` | same as AC-1.1 | `117 examples, 0 failures` | `a424426f` |
| AC-3.2 | `spec/lib/wyrms_hoard/push_scope_spec.rb:103-108` | same | same | `a424426f` |
| AC-4.1 to AC-4.4 | the documents named in the spec | read (`verification.md`); `bin/ci checks` | met; `bin/ci checks` "Continuous Integration passed in 22.90s" | `1a3e15a3` |

## Diff Branch Coverage

- Coverage command: `unsupported` (the test-strategy steering file declares none); the reviewer enumerated every
  changed branch by hand.
- Threshold: `90`
- Result: every changed code branch maps to an example: `triggers_app?` true for the settings file
  (`push_scope_spec.rb:113`) and false for `site/index.md`, `site/.claude/settings.local.json` and
  `site/.claude/other.json` (`:103-108`); the two `app.yml` lists (`image_publishing_spec.rb:220`); the settings file
  (`project_config_spec.rb:167-201`). The `.gitignore` line has the AC-1.6 command. Not covered: `PushScope.decide` for a
  branch whose only change is `site/.claude/settings.json` (the full `bin/ci` follows from `documentation?` being false,
  as for any non-documentation trigger).

## Uncovered Branches

| Branch (file:line) | Test or Ruling |
|--------------------|----------------|
| `PushScope.decide` for a branch that changed only `site/.claude/settings.json` | Ruling: it uses the existing non-documentation path, nothing in `decide` changed — a wrong choice would run `bin/ci checks` instead of the full `bin/ci` for an edit of that file, which the CI run on the pull request would still catch |
| the full `bin/ci` and the CI run on the pull request | Owed until the push: recorded in `verification.md` when they have run |

## Rulings

- `Ruling:` bounded mini-spec with the task list inside it and no `plan.md` — the coordinator confirmed the route.
- `Ruling:` T1 to T5 were implemented in this session and not by implementer subagents — each is a few lines and needed this session's context — a subagent per task if the coordinator wants one.
- `Ruling:` spec review ended after two rounds (a challenger and a review, then one more review) with no third round, as the run's rules say.
- `Ruling:` spec PATCH v1.0.2 — the Supersedes line and the index also name spec 100 AC-2.2 in part, on the coordinator's ruling — row 100's superseded-by cell is the only other edit.
- `Ruling:` spec PATCH v1.0.1 — decision 5 and AC-4.2(c) say the full pre-push `bin/ci` runs only for a push from a session started in `app/` — the review found the hook belongs to the app's settings — no code changed.
- `Ruling:` the probe used a scratch tree with canary files and never a real secret — a deny rule that failed to match would otherwise have shown the real key — none.

## Deferred Minors

- `Finding:` M3, the title of `push_scope_spec.rb:113` promises more than the example checks — deferred (the coordinator: leave).
- `Finding:` M6, the site's settings are described in full in the layout document and again in `release-and-deploy.md` — deferred (leave).
- `Finding:` M8 and M9, a 212-column comment line in `app.yml` (left so the maintainer isn't prompted again) and a comment wrapped inside backticks — deferred (leave).

Fixed after the review, at the coordinator's direction (the Ruling of spec PATCH v1.0.2 is in `progress.md`):

- M1, the 48 `app.yml:N` references in `release-and-deploy.md` moved by the two inserted `paths` lines; three checked
  against the workflow (`app.yml:36-37` the tag patterns, `:65` the image name, `:166` the shard command).
- M2, the `APP_TRIGGERS` comment now says root files and the one file of another side that a guard spec reads.
- M7, spec 100's row records AC-2.2 as superseded in part by 099, and 099's spec (v1.0.2) and row name it.
- M4 and M5, one line each, in the same edits as the Important findings.

## Changes after the reviewed head

The code review read `3e04251b..78ab27be`; the fix pass ended at `1a3e15a3`, and `17753d3d` fixed M1, M2 and M7 at the
coordinator's direction (the sign-off above covers them). After that the branch changed documents only: this folder, two
lessons under `docs/lessons/`, and the distillation, which added the area doc's Distillation log row and its link to the
pull request (`2f89344c`), froze the index row (`bfc1c321`) and added the spec's frozen line (`975b0ff4`). No file under
`site/` or `.github/` and no code changed. The SHA above is `2f89344c`, the last commit that changed a file outside this
folder and `docs/lessons/`. The approved lists did not change, so the approval below stands.

## User Approval

- Approved by: the coordinator, under the maintainer's delegation (message of 2026-12-19: "Approved by the coordinator under the maintainer delegation": the rulings list; fix M1, M2 and M7; leave M3, M6, M8 and M9)
- Date: 2026-12-19
- Lists approved: Rulings; Deferred Minors (M3, M6, M8, M9)
