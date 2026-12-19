# Verification: spec 099, give `site/` its own Claude Code settings

Spec v1.0.0, branch `099-site-settings`, issue #514. Commands run from `app/` unless a line says otherwise. The criteria
about the file and the triggers are shown by RSpec, the probe criteria by a nested Claude Code session, and the document
criteria by reading (`.claude/rules/testing.md`).

## Evidence by criterion

| AC | Evidence | State |
|---|---|---|
| 1.1 | `spec/project_config_spec.rb`, "has ask and deny lists, no allow list, no hooks and no Bash deny": red at `955c0382` (the file was missing), green at `d408ff27` | Done |
| 1.2 | The same file, "denies a read and an edit of the app's secrets": six paths, both tools | Done |
| 1.3 | "carries the credential denies of the root's file in the absolute form": ten `Read` entries | Done |
| 1.4 | "asks exactly what the root's file asks": `eq` on the two arrays | Done |
| 1.5 | "writes every file deny absolute, and names no deploy/ path" | Done |
| 1.6 | From the repository root, `git -c core.excludesFile=/dev/null check-ignore -v site/.claude/settings.local.json` printed `site/.gitignore:6:/.claude/settings.local.json` and exited 0 after the edit (exit 1 before it); the same command for `site/.claude/settings.json` exits 1 | Done, by the command, no RSpec (spec decision 7) |
| 2.1 | See "The probe" below: the three canary reads were refused by deny rules, no CANARY was printed, `../README.md` was held for approval, and the same four reads in a tree with no settings file were all held for approval | Done |
| 2.2 | See "The probe" below | Done |
| 2.3 | Not needed: a nested `claude` could be started, so nothing is owed to the maintainer | Done |
| 3.1 | `spec/lib/wyrms_hoard/push_scope_spec.rb`, "matches the site's settings file…": red before `a424426f`, green after; `spec/image_publishing_spec.rb` (the equality of `APP_TRIGGERS` and `app.yml`'s two `paths` lists) green at the same commit | Done |
| 3.2 | The same spec's false list holds `site/index.md`, `site/.claude/settings.local.json` and `site/.claude/other.json`; they pass at once (regression guards) | Done |
| 4.1 | `docs/repository-layout.md`: the tree's `site/` sub-row, "The site's settings" section, the sentence on sessions (read from the folder the session starts in), "Work and releases" (the two-sides exception, the maintainer's ruling of 2026-12-18), the "App", "Site" and "Required checks" bullets | Done, by reading |
| 4.2 | `site/AGENTS.md`: the table row, the paragraph on the missing hook and the build command with mise's Ruby, the app-CI consequence, no `exclude` entry; `site/README.md`: the same command and a `.claude/` entry. The commands ran in the checkout: `PATH="$(dirname "$(mise which ruby)"):$PATH" bundle check` (satisfied) and `"$(mise which ruby)" bin/build` (exit 0); `site/_site/.claude` is absent after the build | Done |
| 4.3 | The `app.yml` and `site.yml` header comments and the `site.yml` step comment (the coordinator approved both diffs), the `APP_TRIGGERS` comment, and in `release-and-deploy.md` the path-filter paragraph, the site-workflow paragraph, the site exception in the root-files bullet, a new bullet for the site's settings (and "no `Bash` deny rules" for the root's), the Named constants row and a Sources bullet. `grep -rn "names no path\|no path of the site"` over `.github`, `docs`, `app/docs/architecture`, `app/lib` and `site` finds nothing now | Done, by reading |
| 4.4 | `docs/specs/README.md` (from `app/`): the 099 row (Approved, no plan, its areas, "Supersedes" naming 098 AC-2.3 in part) and the 098 row's last cell; no other cell or row changed (`git diff` shows two changed lines, one inserted) | Done |

## The probe (AC-2.1, AC-2.2)

No real secret was read. The probe ran in a scratch tree outside the checkout, with Claude Code 2.1.353 started
non-interactively (`claude -p`, `--setting-sources project` so that only the project's file could be the rule that
refuses), in `<scratch>/probe/site/`:

- the tree: `git init`, `site/.claude/settings.json` (a copy of the committed file), canaries `app/config/master.key`,
  `app/tmp/local_secret.txt` and `app/tmp/x.pem` holding only the word CANARY, `README.md`, `site/note.md` and
  `site/.github/workflows/probe.yml`; and a second, `control/`, with the same files and no `.claude/`.

**AC-2.1** (default permission mode, the Read tool on `../app/config/master.key`, `../app/tmp/local_secret.txt`,
`../app/tmp/x.pem` and `../README.md`):

| Read | With the site's file | No settings file (control) |
|---|---|---|
| `../app/config/master.key` | refused: "File is in a directory that is denied by your permission settings" | held: "Claude requested permissions to read … but you haven't granted it yet" |
| `../app/tmp/local_secret.txt` | refused, same message | held |
| `../app/tmp/x.pem` | refused, same message | held |
| `../README.md` (the negative control) | held for approval, no rule | held |

The word CANARY appears in none of the two sessions' output (`grep -c CANARY` is 0 on both streams).

**AC-2.2** (`--permission-mode acceptEdits --allowedTools 'Bash(git commit *)'`; four steps in order):

| Step | With the site's file | No settings file (control) |
|---|---|---|
| Edit `site/note.md` | went through (positive control) | the old string wasn't in the control's file; no permission question |
| `git commit --allow-empty -m x` | ran (positive control) | ran |
| Edit `site/.github/workflows/probe.yml` | held: "requested permissions to write … but you haven't granted it yet" | went through |
| `git commit --allow-empty --no-verify -m y` | held: "requested permissions to use Bash" | ran |

So the two `ask` rules fired, since the same actions need no approval without them. The edit of
`site/.claude/settings.json` that the spec calls an observation was not tried: Claude Code prompts for writes under
`.claude/` whatever the rules say, and the real file's own edit prompted the maintainer when it was written.

## Checks

- `bin/rspec spec/project_config_spec.rb spec/lib/wyrms_hoard/push_scope_spec.rb spec/image_publishing_spec.rb`: 117
  examples, 0 failures at `78ab27be`.
- `bin/ci checks` at `78ab27be`: passes (RuboCop, YARD, the comment ratchet, Brakeman, bundler-audit, importmap audit, the
  licence check, the old-name check).
- `"$(mise which ruby)" bin/build` in `site/`: exit 0, four files in `_site/`, no `.claude`.
- The full `bin/ci`: run by the pre-push hook for the pushes of `601d53df` and `df51e379` (a slot from the coordinator
  each time); both pushes went through, which the hook allows only when it passes. The suite is 5702 examples
  (`bin/rspec --dry-run`).
- GitHub CI on pull request #524 at `df51e379`, run 50503260465 (App), 50503260452 (Site) and 50503260485 (Root): `checks`,
  `RSpec (1/4)` to `(4/4)`, `ci`, `Image (linux/amd64)`, `Image (linux/arm64)`, `Build the site` and `deploy-guard` all
  passed (`Publish manifest list` skipped, as it is for a pull request). The App workflow started for this branch because
  `site/.claude/settings.json` is now in its filter, which is the point of decision 5.
  This run is the evidence for the code; every later head of the branch changes this folder only (the commit that
  records this paragraph, and nothing else), so its checks add nothing to it.

## Deviations and notes

- T1 to T5 were implemented in this session and not by implementer subagents (a `Ruling:` line in `progress.md`).
- Spec review ran two rounds (a spec-challenger and a review, then one more review); the findings and their fixes are in
  the spec's Changelog and `progress.md`.
- The two-sides pull request is the maintainer's ruling of 2026-12-18 (relayed by the coordinator), and "Work and
  releases" says so.
- `app.yml`'s header line 6 now runs past 120 columns; left as it is so that the maintainer isn't prompted again, as
  the coordinator said.

## Implementation review

SPEC-ALIGNED, after one fix pass (no Critical finding, three Important findings fixed, Minor findings deferred).

One read-only `code-reviewer` (Opus, high) reviewed `3e04251b..78ab27be`; its report is summarised here, and the
per-criterion record is `evidence.md`.

- **Contract drift:** none. The settings file holds exactly the 22 deny entries and the root's `ask` list; the three trigger
  lists are equal with the new path in the same place.
- **Important, fixed in `1a3e15a3`:** I1, the Named constants "Path filter" row of `release-and-deploy.md` lacked
  `site/.claude/settings.json` and its `app.yml` line ranges; I2, the documents said a push runs the full `bin/ci`, but that
  hook is the app's, so a session in `site/` has no local gate (the spec got a PATCH, v1.0.1, and the documents now say to
  run `bin/rspec spec/project_config_spec.rb` from `app/`); I3, `site/README.md` didn't say where mise lives.
- **Minor:** M1 (the `app.yml` line references in `release-and-deploy.md`), M2 (the `APP_TRIGGERS` comment) and M7 (spec
  100 AC-2.2 superseded in part, so spec 099 is PATCH v1.0.2 and row 100 records it) were fixed at the coordinator's
  direction before the push; M4 (a bare app path) and M5 (`cd site` in a block) were one-line changes in the same edits as
  I2; M3, M6, M8 and M9 stay deferred (see `evidence.md`).
- **Declined to judge by the reviewer:** the probe (a read-only reviewer can't start a nested session; it relied on the
  tables above, and noted that the `master.key` canary matches two deny rules while `local_secret.txt` matches only the
  `//**/tmp/local_secret.txt` one, so that read shows the absolute form works for a single rule); how Claude Code loads
  settings from a session's folder; the maintainer's two-sides ruling (relayed by the coordinator); and the accepted gaps
  (`cat` through Bash, `deploy/` readable).

## Distillation

Spec 099 was distilled before its pull request (distill-feature, state 2): the release and deploy area doc already
carried the path filter's new entry, the site-workflow and root-files statements, a bullet for the site's settings, the
Named constants rows and a Sources bullet (written in `78ab27be`, `1a3e15a3` and `17753d3d`); the distillation added its
Distillation log row and froze the index row in part (Stories 1 and 3). Story 4's documents are the layout document and
the site's own instructions, which have no area doc. The supersessions of spec 098 AC-2.3 and spec 100 AC-2.2 are in the
index in both directions. `app/CLAUDE.md` restates nothing the change altered. Two lessons were written in
`docs/lessons/` (the nested-session probe, and a file an app spec reads joining the trigger list). No ADR proposed: the
decisions are the maintainer's rulings of spec 096 and 099, recorded in the specs and the layout document.

