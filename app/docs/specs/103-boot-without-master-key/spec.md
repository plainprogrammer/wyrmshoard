# Feature 103: The Production Image Boots Without `config/master.key`

**Type:** bounded
**Status:** Draft (v1.2.1, revised after the second `fable` review and the implementation review; Gate A was given to v1.0.0 on 2026-12-23 on the conditions that the review finds nothing blocking or major and that the upgrade requirement is added)
**Version:** 1.2.1
**Created:** 2026-12-23
**Branch:** `103-boot-without-master-key`
**Issue:** [#442](https://github.com/plainprogrammer/wyrmshoard/issues/442)
**Frozen:** the current rules are in [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (whole spec); see the [specs index](../README.md)

## Problem

An operator who runs the published image has no `config/master.key`: the image leaves it out on purpose
(`.dockerignore`, and `bin/image-smoke` fails an image that holds it). The Compose path already needs only
`SECRET_KEY_BASE`, and none of the app's own code reads an encrypted credential. Two things still say otherwise.

- The Kamal path asks for the key: `config/deploy.yml` lists `RAILS_MASTER_KEY` under `env: secret:`, `.kamal/secrets` reads
  it from `config/master.key`, the README tells a Kamal operator to supply it, and the `Dockerfile`'s comments tell a
  reader to run the image with it. An operator deploying the published image with Kamal needs a file they cannot get.
- `config/storage.yml` holds a commented-out S3 example whose lines are live ERB: Rails renders ERB over the whole file
  before it reads the YAML, so `Rails.application.credentials.dig(:aws, …)` runs on every boot. It returns nil without a
  key, so nothing fails, but it is the one place the app's configuration reaches for credentials.

Nothing in the suite or in `bin/image-smoke` says that the production boot is free of the key, so the paths can drift apart
again unnoticed.

## Decisions

Taken by the worker; 1 to 4 were confirmed by the coordinator at Gate A (2026-12-23). The rest answer the first and second reviews.

1. **`SECRET_KEY_BASE` is the one secret, and no other variable is added.** Nothing else is read from credentials, so
   there is nothing else to replace: the issue's "every other secret the app needs at boot" is the empty set today. A
   future feature that needs a secret reads it from an environment variable, and the guard (AC-1.1) fails the one that
   reaches for credentials instead. (Rails itself reads credentials at boot for Active Record encryption; the app configures
   none, and without a key that read returns nothing.)
2. **No ADR.** Nothing about how the image takes its secrets changes: the image already takes `SECRET_KEY_BASE`
   (spec 001, spec 012). What changes is that the Kamal path, the docs and the comments stop naming a second, unused way.
3. **`config/credentials.yml.enc` stays.** The file is the maintainer's (agents may not edit it), nothing needs it deleted,
   and it is what keeps an instance that has not yet moved to `SECRET_KEY_BASE` booting (its `secret_key_base` comes from
   the file). The follow-up that deletes or re-keys it, and the one that stops the development setup from copying
   `config/master.key` into worktrees (`lib/wyrms_hoard/worktree_setup.rb`), are owed to the maintainer, and the first must
   not ship before operators have moved.
4. **`.kamal/secrets` is changed by the maintainer, not by this branch.** It is a secrets file, off-limits to agents for
   reading and editing. The branch states the exact change (AC-3.2); the pull request stays a draft, not ready to merge,
   until the maintainer has committed that change to the branch, because after the merge `config/deploy.yml` asks Kamal for
   `SECRET_KEY_BASE` and a secrets file that does not define it makes `bin/kamal` stop with "Secret 'SECRET_KEY_BASE' not
   found" (worse than today). The suite does not read the file; the maintainer's check stands in for a guard, and it is not `bin/kamal config`, which never resolves secrets (it passed with the old file in spec 012, `docs/lessons/2026-10-08-validation-that-skips-secrets-proves-nothing.md`): it is the anchored, masked grep of AC-3.2.
5. **The commented S3 and GCS examples leave `config/storage.yml`.** They are the stock template's, the app has no cloud
   storage service (the only upload is the import preview's stored file on local disk, ADR 0022), and a commented example
   that is live ERB is the trap the first review found. All three commented examples go (S3, GCS and the `mirror` that names them); the `test` and `local` services stay.
6. **The upgrade note carries the old secret over and names rotation as the alternative.** Carrying over keeps every
   operator signed in; rotating costs one sign-in. What a changed secret invalidates in this app is enumerated (AC-4.2), and
   it is not data: nothing in the database is encrypted with the secret (spec 030 AC-4.4).
7. **An empty or missing `SECRET_KEY_BASE` keeps Rails' own messages.** The README documents what they say (AC-4.1); the app
   adds no check of its own (`start:check` is unchanged).

**Supersedes** (recorded in `docs/specs/README.md`, both directions; the shipped specs are not edited): the part of spec 012's
security note that has a Kamal deployment supply `RAILS_MASTER_KEY` at runtime, the "under Kamal, `RAILS_MASTER_KEY`" wording of spec 030's
decision on what to keep outside the backup, and its AC-4.4's requirement that the documents say a lost secret costs the
sessions and nothing else (this spec says what else it costs, AC-4.2 (c)), and spec 001 FR-6 and AC-4.3 as the area doc cites them for "the master key
from `config/master.key`".

## Acceptance Criteria

### Story 1: nothing reads encrypted credentials, and the boot says nothing about a key

- [ ] **AC-1.1** Given the tracked files of `app/`, `config/`, `db/` and `lib/` (Ruby and rake files, the ERB files of `app/`, and the YAML and ERB
  files of `config/` outside `config/locales/`) When a spec scans their lines Then none matches
  `/credentials|require_master_key|master[_.]key|EncryptedConfiguration|EncryptedFile|\bencrypts\b|\bencrypted\(|\bcreds\b/i`, except in a comment.
  A comment is a line whose first non-blank character is `#`, and a YAML or ERB line that holds an ERB tag (`<%`) is never
  a comment. The scanned files also include `config.ru`, `Rakefile`, `bin/docker-entrypoint` and `.yaml` files, and the
  pattern also matches `EncryptedFile` and `encrypted(` (`Rails.application.encrypted` defaults to the master key). `lib/wyrms_hoard/worktree_setup.rb`, the development setup (decision 3), is the one named exception. A negative
  control in the same file shows the scan flags a commented ERB line such as `# key: <%= Rails.application.credentials.x %>`
  and a plain `Rails.application.credentials.dig(:a)`, and passes a `#`-comment with no ERB tag.
- [ ] **AC-1.2** Given `RAILS_ENV=production`, `SECRET_KEY_BASE` set to a real-looking value, no `RAILS_MASTER_KEY` and no
  `config/master.key` When `bin/rails runner` boots the application Then it exits 0, and neither its standard output nor its
  standard error matches `/master[ _.]?key|credentials/i`. The example skips on a machine that has a `config/master.key`,
  as the existing boot examples do, but fails instead of skipping when `GITHUB_ACTIONS` is set (GitHub's runner has no key;
  `CI` is no test, because `bin/ci` sets it for every local run and a maintainer's worktree holds the key; AC-2.1 proves
  the same in the image).

### Story 2: the image smoke proves the boot without a key

- [ ] **AC-2.1** Given `bin/image-smoke` boots the image with `SECRET_KEY_BASE` and nothing else secret When it checks the
  running container Then it fails, naming what it found, unless all of these hold: the container's environment has neither
  `RAILS_MASTER_KEY` nor `SECRET_KEY_BASE_DUMMY` (tested inside the container with `sh -c`, so no value is printed and no
  fourth `printenv` is added); `/rails/config/master.key` and `/rails/config/credentials/*.key` do not exist; the
  container's whole log, captured first and then tested with no pipe into `grep -q`, does not match
  `/master[ _.]?key|credentials/i`; and `bin/rails runner 'puts Rails.application.credentials.config.empty?'` prints `true`.
  `spec/image_publishing_spec.rb` has a file-shape example for these lines, as it has for the other smoke checks.

### Story 3: no deployment file asks for a key

- [ ] **AC-3.1** Given `config/deploy.yml`, `compose.yaml`, the `Dockerfile` and every workflow under the repository root's
  `.github/workflows/` When a spec reads them Then none contains `RAILS_MASTER_KEY` (comments included), and
  `config/deploy.yml`'s `env.secret` is exactly `["SECRET_KEY_BASE"]`. The site's workflow is not an app trigger, so a change
  to it alone does not run this spec; the area doc's rule (AC-4.3) says so and says it must not name the key.
- [ ] **AC-3.2** Given the tracked `.kamal/secrets`, which agents may not read When the maintainer commits the edit and
  runs, in the checkout, an anchored grep that prints no secret (for example `grep -c '^SECRET_KEY_BASE=' .kamal/secrets`
  and `grep -c '^RAILS_MASTER_KEY=\|master\.key' .kamal/secrets`) Then the first prints 1 and the second prints 0: the file
  defines `SECRET_KEY_BASE=$SECRET_KEY_BASE` and holds no `RAILS_MASTER_KEY` line and no read of `config/master.key`,
  which Kamal would still run, because it parses the whole file. The maintainer pastes the two counts into
  `verification.md` and commits the edit to the branch before the merge (decision 4); until then the verification record and
  the pull request give the exact line as owed. `bin/kamal config` is no check: it resolves no secret.
- [ ] **AC-3.3** Given the `Dockerfile` When it is read Then its header's example run passes `-e SECRET_KEY_BASE=<a secret>`
  and no `RAILS_MASTER_KEY`, and the comment on the asset precompile step says `SECRET_KEY_BASE_DUMMY` stands in for the
  secret. These are comments; no instruction of the file changes. Verified by reading, recorded in `verification.md`.
- [ ] **AC-3.4** Given `config/storage.yml` When it is read Then it defines the `test` and `local` services and nothing
  else, and AC-1.1's scan passes it with no exception.

### Story 4: the docs list the variables and carry an operator over

- [ ] **AC-4.1** Given the README's Kamal section and its "What to keep outside the backup" paragraph When they are read
  Then neither names `RAILS_MASTER_KEY` except in the upgrade instruction of AC-4.4; the Kamal section says `.kamal/secrets`
  takes `SECRET_KEY_BASE` and the registry password from the environment, that both must be exported in the shell for every `bin/kamal` command that deploys or boots the app (`setup`, `deploy`,
  `redeploy`, `rollback`, `app boot`), that `bin/kamal config` checks no secret, and shows how to generate the secret; it says which rows of the Compose table apply under Kamal
  (`SECRET_KEY_BASE` is the secret, the rest are settings for `env: clear:`) and points to that table as the one list of
  variables; and it says what Rails prints for an empty `SECRET_KEY_BASE` (Kamal's usual case) and for a missing one (a plain `docker run`,
  whose message suggests `credentials:edit`, which doesn't apply) (decision 7). Verified by reading.
- [ ] **AC-4.2** Given `docs/releasing.md` When it is read Then its upgrade notes have a section, under the first heading
  for the release that ships this change, that says in order: (a) a Kamal instance that boots today on `RAILS_MASTER_KEY`
  and passes no `SECRET_KEY_BASE` takes its `secret_key_base` from its credentials, so the operator sets `SECRET_KEY_BASE`
  to the value in use, read from the running instance (`bin/kamal app exec --reuse "bin/rails runner 'puts
  Rails.application.secret_key_base'"`, read before the deploy that changes anything, and printing the secret to the
  terminal) or, on their own machine with their key, with `bin/rails credentials:show`; an
  instance that already passes `SECRET_KEY_BASE` keeps that value and changes nothing in this step; (b) the operator
  changes their own deploy file's `env: secret:` and `.kamal/secrets` (the pulled ones, or their private copies) from
  `RAILS_MASTER_KEY` to `SECRET_KEY_BASE`; (c) a different secret signs everyone out, closes open forms (the form's token is
  in the session) and drops what a session holds (a bulk selection in progress and the Undo of a recent bulk removal), and
  nothing else, because nothing in the database is
  encrypted with it, and rotating is therefore a choice that costs one sign-in; (d) the check after the deploy is that the
  operator is still signed in, and a value copied with quotes or a trailing newline is a different secret; (e) a Compose
  operator does nothing, and an operator who still passes a correct `RAILS_MASTER_KEY` is not harmed (the environment's
  `SECRET_KEY_BASE` is read first) while a stale or malformed one stops the boot. Verified by reading.
- [ ] **AC-4.3** Given the [release and deploy](../../architecture/release-and-deploy.md) area doc When it is read Then
  the bullet "No real host, registry credential or secret is committed" says `.kamal/secrets` reads `SECRET_KEY_BASE` and
  the registry password from the environment (not the master key from `config/master.key`), and a bullet states the rule
  this spec adds: the production image needs no key file, `bin/image-smoke` proves it, and the guards of AC-1.1 and AC-3.1
  keep the app and the deployment files from asking for one, and states that the site's workflow, which is not an app
  trigger, must not name the key either; the doc's Sources list this spec and #442. Verified by reading.
- [ ] **AC-4.4** Given the README's Kamal section When it is read Then it carries the instruction of AC-4.2 (a) to (d) for a
  Kamal operator who already has a running instance, beside the new setup steps, and its "What to keep outside the backup"
  paragraph says what a lost or changed secret invalidates (AC-4.2 (c)) and not only "signed-in sessions". Verified by reading.

## Contracts

- **Production secrets:** `SECRET_KEY_BASE` (required, a long random string; `openssl rand -hex 64`). None of the app's own
  code reads `RAILS_MASTER_KEY` or encrypted credentials, and no deployment file requires or passes the key; the deployment
  docs name it only in the upgrade instruction (AC-4.2, AC-4.4). A rake task that needs no secret keeps taking
  `SECRET_KEY_BASE_DUMMY=1` (spec 030), unchanged.
- **No behaviour change for a running instance:** no migration, no new variable, no change to what a request or a job does.
- **Files this branch edits:** `spec/` (the guard, the boot example, the deployment-file examples, the smoke's file-shape
  example), `bin/image-smoke`, `config/deploy.yml`, `config/storage.yml`, `config/environments/production.rb` (its commented SMTP example reads
  `ENV`, not credentials), the `Dockerfile` (comments only, away from its
  `FROM` line), `README.md`, `docs/releasing.md`, `docs/architecture/release-and-deploy.md`, `docs/specs/README.md`, and the three agent
  instructions that told an agent to use credentials (`.claude/rules/security.md`,
  `.claude/rules/external-data-and-portability.md`, `.claude/memory/steering/tech-stack.md`).
  `.kamal/secrets` is the maintainer's (decision 4).

## Out of Scope

- Deleting `config/credentials.yml.enc`, and changing the development setup that copies `config/master.key` into worktrees
  (decision 3): owed to the maintainer as follow-ups.
- Editing `.kamal/secrets`, and a spec that reads it (decision 4).
- A check of the app's own for an empty `SECRET_KEY_BASE` (decision 7), a way to rotate the secret without signing users
  out, and any encryption of data in the database.
