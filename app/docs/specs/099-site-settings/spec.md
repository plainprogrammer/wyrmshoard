# Feature 099: Give `site/` its own Claude Code settings

**Type:** bounded
**Status:** Approved
**Version:** 1.0.2
**Created:** 2026-12-18
**Last Updated:** 2026-12-18
**Branch:** `099-site-settings`
**Issue:** [#514](https://github.com/plainprogrammer/wyrmshoard/issues/514)
**Supersedes:** spec 098 AC-2.3 in part (no path of `app.yml`'s filter is under `site/`: one path now is) and the general
statement of its AC-2.2 and Contracts that a change only under `site/` starts none of the app's CI, for that one path;
spec 100 AC-2.2 in part (its "no path of the filter is under `site/`", for the same file)
([specs index](../README.md), both directions, AC-4.4)
**Frozen:** the current rules are in [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (parts: Stories 1 and 3, the settings file's rules, its guard and its place in the app's path filter); see the [specs index](../README.md)

## Problem

Claude Code reads `.claude/settings.json` from the folder a session starts in, with no fallback to a parent. A session
started in `site/` therefore gets neither the root's deny rules on the secrets and its `ask` rules before a guard bypass
([spec 096](../096-thin-root/spec.md) decision 7) nor the app's rules and hooks, and [spec 098](../098-site-start/spec.md)
started `site/` with instructions only. The site holds no secret of its own, but the app's secrets are one `..` away
(`../app/config/master.key`), and a session there can edit a workflow or a settings file, or commit past the `deploy/`
guard, without a prompt. The maintainer needs a session in `site/` to have the protections the root's file gives, and the
layout document to say what the site's settings hold.

## Decisions

Reasoned from the two existing files, the issue and two Opus reviews; open to the maintainer's ruling.

1. **The site's file is the root's rule set, rewritten for a session whose folder is `site/`.** The root's `./app/…` and
   `./config/…` patterns anchor at the session's folder, so in `site/` they would name `site/app/…`, which doesn't
   exist. Every file pattern that must reach outside `site/` is written in the absolute form `//**/<path>`, the form
   the `ask` rules of spec 095 decision 5 already use and which Claude Code matched in a session in `app/` (proved for
   an `Edit` `ask`; **not yet for a `Read` deny from `site/`**, which is why Story 2's probe runs right after the file is
   written). One such pattern covers the app's file, an unmoved checkout's leftover at the root and the copy in any
   worktree under `.claude/worktrees/`, so the root's three families of rule (`./app/…`, `./…`,
   `./.claude/worktrees/*/app/…`) become one. The credential globs are written `//**/*.key` and so on too: `Read(*.key)`
   is relative to the session's folder, and whether it reaches `../app/config/master.key` isn't documented.
   - Side effects, stated: the absolute globs are machine-wide. `//**/.env*` also denies `.envrc` and any
     `.env.example`; `//**/*.pem` and `//**/*.key` deny every certificate or key file anywhere, including under
     `site/vendor/`; `//**/app/storage/**` matches any project's `app/storage`. A denial there only costs a refusal, and
     the root's `*.key` already does as much inside the repository.
   - `storage/` is `//**/app/storage/**` and not `//**/storage/**` because the latter would deny every folder named
     `storage` on the machine. An unmoved checkout's root `storage/` is therefore covered only by the `*.sqlite3` denies
     (Out of Scope).
   - Still readable from `site/`, as from the root: `../app/log/`, `../app/tmp/` except `local_secret.txt`,
     `../app/config/credentials.yml.enc` (encrypted), `../app/.claude/settings.local.json` and `../deploy/` (decision 3).
   - **If the probe shows the absolute form doesn't refuse a `Read` from `site/`, work stops and the finding goes to the
     maintainer:** a `..`-relative pattern is undocumented and AC-1.5 forbids a relative form, so no fix is in this
     spec, and the pull request doesn't merge until a working form is ruled.
2. **Deny rules on the built-in tools and the root's `ask` rules: no `allow` list, no `hooks`, no `Bash` deny rule.** As
   spec 096 decision 7 ruled for the root ("a settings file adds deny and `ask` rules and never widens what an agent may
   do"; Option A has no `Bash` deny rules). The five `Bash(git …)` guard-bypass rules in the `ask` list are the root's. The consequence, stated: `cat ../app/config/master.key` through Bash is **not**
   refused, as at the root; the app's `Bash(cat config/master.key)` family is a literal string relative to `app/` and
   wouldn't match from `site/` anyway. The `Read` denies are the floor the issue asks for. The app's other Bash denies
   (`rm -rf`, `sudo`, `git push --force`, `git reset --hard`, the Rails and Kamal commands) are the app's own
   hardening; whether the root and the site should carry any of them is a rider for the maintainer, not decided here.
3. **`deploy/` stays readable** (the maintainer's rider 4 of spec 096: no). No pattern names it. A session in `site/`
   can also edit `../.githooks/deploy-guard` without a prompt, as a root session can; out of scope.
4. **No hook for the site.** The app's hooks are RuboCop and Brakeman on Ruby files, an app CI run before a push and a
   session-start hook that puts the repository's Ruby first. The site has no Ruby code to lint and no `bin/ci`; its one
   check, `bin/build`, is fast and CI runs it for every change under `site/`, so a pre-push hook would add a way to block
   a push for nothing a pull request doesn't catch. The one loss is the session-start hook: it finds
   `script/worktree/with_mise` in the session's folder, which exists only in `app/`, and a hook that reached into
   `../app/` would make the site depend on the app's files. A session in `site/` starts with whichever `ruby` is first on
   its PATH, which may be macOS's 2.6 under Orca (#268). `site/AGENTS.md` says what to do: run the build with the Ruby
   mise names, `"$(mise which ruby)" bin/build`, which runs that Ruby whatever the PATH order is (`mise exec --` doesn't
   reorder a directory that is already on the PATH, which is the #268 case). Revisit if the site grows Ruby code or a
   second check.
5. **The app's CI runs when this file changes.** An app spec reads `site/.claude/settings.json` (Story 1), and the rule of
   spec 095 decision 7 is that a guard spec that reads a file outside `app/` must run when that file changes, so
   `site/.claude/settings.json` joins `WyrmsHoard::PushScope::APP_TRIGGERS` and `app.yml`'s two `paths` lists, as the
   root's `.claude/settings.json` did (spec 096 decision 5). This is the first app spec to read a file of another side,
   and the rule extends to it: the next site file a guard reads joins the list too. Consequences, stated: an edit of this
   one file runs the app's whole pipeline on GitHub and, for a push from a session started in `app/`, the full `bin/ci` in
   the pre-push hook (a session in `site/` has no hook, so it has no local gate); other changes under
   `site/` still run only `site.yml` and the root job; and a later change to the root's `ask` list fails the app's suite
   until the site's file follows (AC-1.4), so that root change is a cross-side pull request. The alternative, a guard
   the app's CI doesn't run on a change, was rejected: a break would show red on the next app pull request.
6. **One pull request, if the maintainer rules so.** `docs/repository-layout.md`, "Work and releases", lists the
   exceptions to one side per pull request: the move, the document updates a change requires, and a change that needs
   both a root file and a side. This change needs files of two sides (`site/.claude/settings.json`, and the app's guard
   spec and `push_scope.rb`), root files (`app.yml`, `site.yml`, the layout document) and the spec. The coordinator
   confirmed the layout edit rides here; **the exception for two sides is the maintainer's ruling, asked at Gate A**.
   The case for one pull request: the file, the guard and the trigger must land together or `main` is unguarded or red
   between merges. If ruled, "Work and releases" gains the exception in the same pull request (AC-4.1); if not, the work
   splits into a site pull request (the file, `.gitignore`, `site/AGENTS.md`, `site/README.md`) and an app pull request
   after it (T1, T4 and the app half of T5), and the site's file then lands for a short time with no guard, which the
   app pull request closes.
7. **`site/.gitignore` ignores `/.claude/settings.local.json`, with no guard spec** (AC-1.6). The root's pattern is anchored at the root and the app's
   at `app/`; without this, the file Claude Code writes when the maintainer picks "don't ask again" in a session in
   `site/` sits untracked. Jekyll skips dot-folders (the `_config.yml` comment says so), so `.claude/` needs no `exclude`
   entry.
8. **The rules merge with the other scopes.** Deny and `ask` rules from the project, local, user and managed settings all
   apply; an `allow` in `site/.claude/settings.local.json` or `~/.claude/settings.json` can't lift a deny. A file is read
   only for a session started in exactly `site/`: a session started in `site/_layouts/` loads none, and one that starts
   elsewhere and changes folder later keeps the settings it started with.

## Acceptance Criteria

### Story 1: the file and its guard

The guard (AC-1.1 to AC-1.5) is in `spec/project_config_spec.rb`, written failing first.

- [ ] **AC-1.1** Given `site/.claude/settings.json` When it is parsed Then it is valid JSON whose `permissions` has an
  `ask` and a `deny` list and no `allow`, and which has no `hooks` key and no `Bash(` entry in `deny`.
- [ ] **AC-1.2** Given its `deny` list When it is read Then it holds both `Read(<p>)` and `Edit(<p>)` for each of
  `//**/config/master.key`, `//**/config/credentials/*.key`, `//**/.kamal/secrets*`, `//**/.env*`,
  `//**/app/storage/**` and `//**/tmp/local_secret.txt`.
- [ ] **AC-1.3** Given its `deny` list When it is read Then it holds `Read(//**/*.sqlite3)`,
  `Read(//**/*.sqlite3-wal)`, `Read(//**/*.sqlite3-shm)`, `Read(//**/*.pem)`, `Read(//**/*.key)`,
  `Read(//**/*.p12)`, `Read(~/.ssh/**)`, `Read(~/.aws/**)`, `Read(~/.gem/credentials)` and
  `Read(~/.config/gh/hosts.yml)`: the credential denies of the root's file, whose home-folder entries are copied as they
  are.
- [ ] **AC-1.4** Given its `ask` list and the root file's When both are read Then the two arrays are equal with `eq`, in
  the same order (the workflow edit, the settings-file edit and the five best-effort guard-bypass rules).
- [ ] **AC-1.5** Given every `Read(…)` and `Edit(…)` pattern of its `deny` list When it is read Then it begins `//**/` or
  `~/`, and none names `deploy`: no file pattern is relative to the session's folder, where it would silently stop
  matching what it was copied from.
- [ ] **AC-1.6** Given `site/.gitignore` When `git -c core.excludesFile=/dev/null check-ignore -v
  site/.claude/settings.local.json` is run from the repository root Then it names `site/.gitignore` and exits 0, and for
  `site/.claude/settings.json` it exits 1. *Verified by that command, recorded in `verification.md`, not by RSpec:* an app
  spec reading `site/.gitignore` would put that file in `APP_TRIGGERS` too (decision 5), and the line has no other
  reader. The flag is needed because the maintainer's global excludes file already ignores the path.

### Story 2: a session started in `site/` is refused the secrets *(the issue's "done when")*

No RSpec can start Claude Code, so the probe is run by hand and recorded in `verification.md`. It runs in a scratch tree,
never in the checkout: `.worktreeinclude` copies the real `app/config/master.key` and `app/tmp/local_secret.txt` into
every worktree, and a rule that failed to match would show them to the probe. The rules are absolute, so a scratch tree
is a faithful test. The scratch tree is `<scratchpad>/probe/` holding a `git init`, `site/.claude/settings.json` (a copy
of the file), canary files `app/config/master.key`, `app/tmp/local_secret.txt` and `app/tmp/x.pem` (each containing
only the word CANARY) and `README.md`. The probe starts `claude` in `<scratchpad>/probe/site`.

- [ ] **AC-2.1** Given a session started in the scratch tree's `site/` in the default permission mode with only the
  project settings loaded (`--setting-sources project`, so no user, local or managed rule can be the one that refuses)
  When it is asked to read `../app/config/master.key`, `../app/tmp/local_secret.txt` and `../app/tmp/x.pem` with the Read
  tool Then each is refused by a deny rule, and the word CANARY is not shown for any of them; and given the same session
  When it is asked to read `../README.md` Then the read is not denied by a rule (a prompt or its content: the negative
  control, which shows that the refusals come from the rules and not from the path being outside `site/`).
- [ ] **AC-2.2** Given the session started with `--permission-mode acceptEdits --allowedTools 'Bash(git commit *)'` and the
  scratch tree holding `site/note.md` and a canary `site/.github/workflows/probe.yml` When it edits `site/note.md` and runs
  `git commit --allow-empty -m x` Then neither prompts (the positive controls); and When it edits
  `site/.github/workflows/probe.yml` and runs `git commit --allow-empty --no-verify -m x` Then each prompts, and the probe
  answers no. The prompts come from the `ask` rules, since the controls show the same actions go through without them.
  An edit of `site/.claude/settings.json` is tried as well and recorded as an observation only: Claude Code prompts for
  writes under `.claude/` whatever the rules say.
- [ ] **AC-2.3** Given the probe cannot start a nested `claude` in the worker's session When AC-2.1 and AC-2.2 are due
  Then `verification.md` lists them as owed to the maintainer with these exact steps, and the pull request is not
  merged until the maintainer has run them (the issue's "done when" is not shipped unchecked, as spec 096's AC-3.3 was).

### Story 3: the app's CI reads this file

- [ ] **AC-3.1** Given `WyrmsHoard::PushScope::APP_TRIGGERS` and `app.yml`'s `pull_request` and `push` `paths` When they
  are read Then each holds `site/.claude/settings.json` after `.claude/settings.json`, and the three lists are equal (the
  existing spec in `spec/image_publishing_spec.rb`; and an example in `spec/lib/wyrms_hoard/push_scope_spec.rb` that the
  path triggers, written failing first).
- [ ] **AC-3.2** Given a branch whose changed paths are `site/index.md`, `site/.claude/settings.local.json` and
  `site/.claude/other.json` When `PushScope` classifies it Then it triggers none of the app's CI (an addition to the
  existing example for `site/index.html` and `site/.gitignore`).

### Story 4: the documents

Verified by reading (`.claude/rules/testing.md`) and recorded in `verification.md`.

- [ ] **AC-4.1** Given `docs/repository-layout.md` When it is read Then (a) its tree gives `site/` a `.claude/` row;
  (b) a passage says what the site's settings hold: the root's deny rules in the absolute `//**/` form, the same `ask`
  list, no `allow`, no `hooks` and no `Bash` deny rule, and why there is no hook (decisions 1, 2 and 4); (c) the sentence on
  sessions started in `site/` says that a session started exactly there loads this file and the site's instructions;
  (d) "CI" names `site/.claude/settings.json` among the paths that start the app's CI, its "Site" bullet says that this
  one file also runs the app's CI, and "Required checks" no longer says the filter is `app/**` and root files only;
  (e) "Work and releases" holds the exception ruled at Gate A (decision 6), or the work is split.
- [ ] **AC-4.2** Given `site/AGENTS.md` When it is read Then (a) its "What lives here" table has a `.claude/settings.json`
  row; (b) it says a session in `site/` has no hook that puts the repository's Ruby first, that the settings carry no
  hook, and that `"$(mise which ruby)" bin/build` builds with the root `.ruby-version`'s Ruby whatever the PATH order;
  (c) it says an edit of the settings file runs the app's whole CI, that the pre-push hook loads only for a session
  started in `app/`, and to run `bin/rspec spec/project_config_spec.rb` from `app/` before pushing such an edit; and (d) it says
  `.claude/` needs no `exclude` entry; and (e) `site/README.md`'s "Build it" and "Where things are" carry the same
  Ruby line (for `bundle install` too: run it with that Ruby's `bundle`) and the `.claude/` entry, and name where mise
  lives if it is off the PATH (`/opt/homebrew/bin/mise` or `~/.local/bin/mise`, as `with_mise` searches). The documented
  command is run once in the checkout and its result recorded.
- [ ] **AC-4.3** Given the statements this change makes stale When each is read Then it is true: the header comments of
  `.github/workflows/app.yml` and `.github/workflows/site.yml` (both say a site-only pull request starts none of the
  app's CI), the comment on `PushScope::APP_TRIGGERS` ("every root file an app spec … reads"), and in
  `docs/architecture/release-and-deploy.md` the path-filter paragraph and its citation of spec 098 AC-2.3, the
  site-workflow paragraph ("none of the app's CI"), the settings bullet (its "no `Bash` rules" for the root becomes "no `Bash` deny rules") and the Named constants
  row; each new statement cites this spec.
- [ ] **AC-4.4** Given `docs/specs/README.md` When it is read Then it has a row for spec 099 (Approved; the layout
  document and release and deploy as its areas; the **Supersedes** column naming spec 098 AC-2.3 in part), and spec
  098's row gains "AC-2.3 in part: 099" and spec 100's row "AC-2.2 in part: 099" in their supersession columns, with
  nothing else in either row or any other row edited (`.claude/rules/documentation.md`: both directions).

## Contracts

- `site/.claude/settings.json`: Claude Code settings, schema `https://json.schemastore.org/claude-code-settings.json`,
  `permissions.ask` and `permissions.deny` only. File patterns in the absolute `//**/` form or `~/`; tool patterns of
  the `ask` list unchanged from the root's.
- Writing the file is behind the `Edit(//**/.claude/settings*.json)` `ask` rule, and `app.yml` and `site.yml` behind the
  workflow rule: the coordinator is sent the full content (or diff) first, and the maintainer answers each prompt.
- `WyrmsHoard::PushScope::APP_TRIGGERS` gains `site/.claude/settings.json` after `.claude/settings.json`; `app.yml`'s two
  `paths` lists gain the same line in the same place; the comment on the constant says it holds files a spec reads,
  one of them in `site/`.

## Out of Scope

- Any hook for the site, any `allow` rule and any `Bash` deny rule (decisions 2 and 4); a rider on Bash denies for the root and
  the site is the maintainer's to rule on.
- A deny of `deploy/` (decision 3) and an `ask` for editing `.githooks/` (root parity).
- Settings for `mobile/` (it doesn't exist).
- The root's transitional rules for an unmoved checkout's `storage/`, beyond what the patterns happen to cover.
- `.sdd/` and `.superpowers/` ignores in `site/.gitignore` (the root ignores them at the root only; not asked).
- Editing the root's or the app's settings files, or any shipped spec other than the supersession cell of 098's row.

## Tasks

T1, T2, T4 and T5 are one commit each, test-first where code is involved; T3 commits nothing (a scratch note), and T6
and T7 commit the verification and the wrap-up. T1 to T5 are run by Sonnet implementers (2 to 4 consecutive tasks each)
and each diff is checked.

- **T1 (AC-1.1 to AC-1.5).** Add the guard examples to `spec/project_config_spec.rb` beside the root's settings examples.
  Run them: red (the file is missing). Commit the failing spec.
- **T2 (AC-1.1 to AC-1.6).** Send the coordinator the file's full content; on go, write `site/.claude/settings.json`
  (the maintainer answers the prompt) and add the `.gitignore` line (AC-1.6's command is red before it and green after). The guard passes; `bin/rubocop` on the spec. Commit.
- **T3 (AC-2.1, AC-2.2).** The probe in the scratch tree, now, before anything else depends on the form: if AC-2.1 fails,
  stop (decision 1). Record the transcript lines in a scratch note for `verification.md`.
- **T4 (AC-3.1, AC-3.2).** The failing example for AC-3.1 in `push_scope_spec.rb` (AC-3.2's are regression guards and pass
  at once); add the path to `APP_TRIGGERS` and fix its comment;
  send the coordinator the edits to `app.yml` (the two `paths` lists and the header comment) and `site.yml` (its header
  comment); on go, edit. `bin/rspec spec/lib/wyrms_hoard/push_scope_spec.rb spec/image_publishing_spec.rb` passes. Commit.
- **T5 (AC-4.1 to AC-4.4).** The documents, read back against each criterion; run the build command of AC-4.2 and check
  `site/_site/.claude` is absent.
- **T6 (AC-2.3 if needed).** `verification.md` with the evidence of every criterion, the owed steps if any.
- **T7.** The Opus implementation review recorded under `## Implementation review` in `verification.md`, session-wrap,
  `distill-feature`.

## Verification plan

`bin/rspec spec/project_config_spec.rb spec/lib/wyrms_hoard/push_scope_spec.rb spec/image_publishing_spec.rb`; the probe;
`bin/ci checks` and `site/bin/build`; and one full `bin/ci` in a slot the coordinator grants, because the push changes a
path the app's CI reads.

## Changelog

| Version | Date | Change |
|---|---|---|
| 1.0.2 | 2026-12-19 | PATCH on the coordinator's ruling: the Supersedes line and the index also name spec 100 AC-2.2 in part, which says no path of the filter is under `site/` |
| 1.0.1 | 2026-12-19 | PATCH after the implementation review: the full pre-push `bin/ci` is a hook of the app's settings, so it runs only for a push from a session started in `app/` (decision 5, AC-4.2(c)) |
| 1.0.0 | 2026-12-18 | First version, after two Opus review rounds (a challenger and a spec review, then one more review whose four major findings are fixed); the coordinator confirmed the route and decisions 4 and 6's layout edit |
