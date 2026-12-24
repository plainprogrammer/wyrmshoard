# Verification: spec 103 (the production image boots without `config/master.key`)

Spec: [`spec.md`](spec.md) v1.2.0. Issue [#442](https://github.com/plainprogrammer/wyrmshoard/issues/442).

## Criteria

| Criterion | How it is verified | Evidence |
|---|---|---|
| AC-1.1 | `spec/config/no_encrypted_credentials_spec.rb`, with its negative control. Seen failing first on `config/deploy.yml:48` and the three live-ERB lines of `config/storage.yml` (12, 13, 21), passing after the edits. | commits `a9e8a9ce`, `03d1da3e` |
| AC-1.2 | `spec/backup_boot_spec.rb`, "boots with a real SECRET_KEY_BASE and no key at all": a production boot in a subprocess prints `booted` and `true` (the credentials file reads as empty) and nothing matching the key pattern. Not seen failing first: the boot was already clean, so this example is a lock, not a fix. It raises on `GITHUB_ACTIONS` when a key exists and skips otherwise. This worktree has no `config/master.key`, so it ran here. | commit `a6f58a58`, `03d1da3e` |
| AC-2.1 | `bin/image-smoke` ("boots without a master key (spec 103)") and its file-shape example in `spec/image_publishing_spec.rb`. The shape example was written with the script, not before it. The smoke ran in CI's image job on both architectures at `63e0b7d4` (run 51374797971, PR #535): "== boots without a master key (spec 103)" and "OK: … passed the smoke test" on linux/amd64 and linux/arm64. | commit `a6f58a58` |
| AC-3.1 | `spec/image_publishing_spec.rb`: no deployment file names `RAILS_MASTER_KEY`, and `env.secret` is `["SECRET_KEY_BASE"]`. Seen failing first on `config/deploy.yml` and the `Dockerfile`. | commit `a9e8a9ce` |
| AC-3.2 | The maintainer made the edit and ran the two counts in the checkout on 2026-12-24: `1` and `0`. No agent read the file. See "Owed to the maintainer" below. | commit `dcd2b14b` |
| AC-3.3 | Read: the `Dockerfile`'s header example passes `-e SECRET_KEY_BASE=<a secret, openssl rand -hex 64>`, and the precompile comment says `SECRET_KEY_BASE_DUMMY` stands in for it. Comments only; the `FROM` line (branch 104's) is untouched. | commit `a9e8a9ce` |
| AC-3.4 | Read, and by AC-1.1's scan: `config/storage.yml` defines `test` and `local` and ends in a comment saying why there is no cloud service. | commit `a9e8a9ce` |
| AC-4.1 to AC-4.4 | Read: README's Kamal steps and upgrade paragraph and its "What to keep outside the backup" paragraph, `docs/releasing.md`'s "Unreleased (after 0.4.0)" section, the area doc's bullets, Sources and the specs index (both directions for 001, 012 and 030). The area doc's distillation-log row is written by `distill-feature`. | commits `1609d0b5`, `03d1da3e` |

## Owed to the maintainer

`.kamal/secrets` is tracked (`app/.kamal/secrets`) and off limits to agents, so it was not read or edited. It needs one change
before this pull request is marked ready, because after the merge `config/deploy.yml` asks Kamal for `SECRET_KEY_BASE` and a
file that doesn't define it stops `bin/kamal` with "Secret 'SECRET_KEY_BASE' not found":

- replace the `RAILS_MASTER_KEY=…` line (the one that reads `config/master.key`) with exactly
  `SECRET_KEY_BASE=$SECRET_KEY_BASE`, and keep the registry password line;
- then run these two counts in the checkout and paste the output here (neither prints a secret). `bin/kamal config` is no
  check, because it resolves no secret:
  `grep -c '^SECRET_KEY_BASE=' .kamal/secrets` must print `1`, and
  `grep -c '^RAILS_MASTER_KEY=\|master\.key' .kamal/secrets` must print `0` (Kamal parses the whole file, so a leftover
  `cat config/master.key` line would still run).

Counts, as the maintainer reported them on 2026-12-24 after commit `dcd2b14b` (the coordinator wrote them here; no agent ran
the commands or read the file): `1` for the first and `0` for the second.

Also owed, as follow-ups outside this pull request (spec 103 decision 3): delete or re-key `config/credentials.yml.enc`, but
only after operators have moved to `SECRET_KEY_BASE`, and stop the development setup from copying `config/master.key` into
worktrees (`lib/wyrms_hoard/worktree_setup.rb`, `.worktreeinclude`). Also for the maintainer to run before the release: the
two commands of the upgrade note against their own instance (`bin/kamal app exec` is denied to agents, so no agent ran it).

## Deviations

- The no-key boot example (AC-1.2) is a lock and was not seen failing first (above). The smoke's file-shape example (AC-2.1)
  was written after the script.
- Branch 104's request, relayed by the coordinator, to also drop the commented builder `args:` sample from
  `config/deploy.yml`, was applied; the README sentence that pointed at that sample now says to add an `args:` block.
- `config/storage.yml` lost its commented S3, GCS and mirror examples (spec decision 5), which the spec's first draft did not
  plan; a review found the S3 lines are live ERB.

## Test runs

- `bin/ci checks` on the merged branch (after `origin/main` at `a9e2b0ea`): every step green (setup, migration guard, RuboCop, YARD, the comment ratchet, Brakeman, gem audit, importmap audit, the licence check, the old-name check).
- Targeted specs, one run at a time in this worktree: `spec/image_publishing_spec.rb`, `spec/config`, `spec/githooks/deploy_guard_spec.rb`, `spec/backup_boot_spec.rb`, `spec/backup_guards_spec.rb`, `spec/start_check_spec.rb`, `spec/project_config_spec.rb`, `spec/ruby_version_pin_spec.rb`, `spec/script/upgrade`: 362 examples, 0 failures; the import upload and Active Storage specs (storage.yml): 20 examples, 0 failures; after the review's fixes, `spec/config`, `spec/image_publishing_spec.rb`, `spec/backup_boot_spec.rb`: 113 examples, 0 failures.
- The push's full `bin/ci` passed (the push at `63e0b7d4` went through). The pull request's checks at `63e0b7d4` (run 51374797971): `checks`, RSpec 1/4 to 4/4, `ci`, `deploy-guard` and both image jobs all pass. `origin/main` was merged again afterwards (#533, `382fc18e`, two additive documentation conflicts kept both sides); that merge and this file are pushed with the next push.

## Implementation review

SPEC-ALIGNED WITH NOTES (Opus, read-only, 2026-12-23). No blocking defect in the code; every criterion MET in code except AC-3.2 (OWED to the maintainer) and the execution of AC-2.1's smoke (PENDING CI).

Findings and what became of them (commit `fix(deploy): the implementation review's notes`):

- Major: `verification.md` was untracked and claimed a CI run that did not exist. Committed; AC-2.1 is marked pending.
- Minor, fixed: the upgrade command in `docs/releasing.md` was wrapped inside its Ruby string, so a copy would have printed a blank line; it is now one line in a fenced block. README says `WYRMS_HOARD_PORT` and `WYRMS_HOARD_IMAGE` are Compose's own. The commented SMTP example in `config/environments/production.rb` read credentials; it reads `ENV` (spec v1.2.1 lists the file). The guard now also reads the ERB files of `app/` (no view matched). The boot example compares with `include`, not the whole stdout. The workflow glob takes `.yaml`. The builder comment says "secrets" only, and the smoke's header and the area doc's "fails an image" bullet name the key check.
- Not run by the reviewer, by instruction: tests, lint, coverage and the smoke (the runs above are mine). Branches without a test, by hand: the `GITHUB_ACTIONS` raise in the boot spec, and each `fail` path of the smoke's new block (the shape example checks text, not behaviour).

## Distillation

Distilled into the [release and deploy](../../architecture/release-and-deploy.md) area doc by `distill-feature`: the Kamal secrets bullet, the "production image needs no key file" rule, the smoke's check, Sources and a Distillation log row (the pull request's number is filled in once it exists). The index row is Frozen, with the supersessions of 001, 012 and 030 recorded in both directions. No ADR was proposed (spec decision 2). CLAUDE.md restates nothing this feature changed (its worktree sentence about the development `config/master.key` stays true). Two lessons were written (`docs/lessons/2026-12-23-*`).
