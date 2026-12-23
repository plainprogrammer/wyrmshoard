# Feature 102: Hosted Mode, One Operator Setting

**Type:** bounded
**Status:** Approved (Gate A, by the coordinator under the maintainer's delegation, 2026-12-23, after one read-only Fable review round with no blockers)
**Version:** 1.0.2
**Created:** 2026-12-23
**Branch:** `102-hosted-mode-setting`
**Issue:** [#392](https://github.com/plainprogrammer/wyrmshoard/issues/392)
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) (whole spec but AC-4.1 and AC-4.2) and [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (AC-4.1 and AC-4.2); see the [specs index](../README.md)

## Problem

The hosted service ([households and hosted service design](../../superpowers/specs/2026-11-13-households-and-hosted-service-design.md), decision 17) is the same AGPL code as a self-hosted instance, switched on by configuration. Its features (plans, limits, billing: #393 onward) need one agreed switch to hang from, and one place the whole code asks, before the first of them is written. Without it each would invent its own test, some would read the environment, and a self-hosted instance could change by accident. This spec delivers the switch, its one reader, the operator's documentation and the test support that lets later specs prove a hosted-only path with the mode on and with it off. It builds no plan, limit or billing, and an instance behaves exactly as today with the setting on or off, because nothing reads it yet.

## Decisions

1. **The setting is `WYRMS_HOARD_HOSTED`.** The issue and the design call it `COLLECTOR_HOSTED`, which predates the rename (spec 092, ADR 0032): every setting is read under `WYRMS_HOARD_`, and the old-name check (`script/old_name/check.rb`) stays green (the old name appears in no code, spec comment or agent instruction). It is off unless it is `1`, `true`, `yes` or `on` (any case, surrounding spaces ignored), the values `WYRMS_HOARD_PUBLIC_CATALOG` takes; the list is `Hosted::TRUE_VALUES`, its own, as `MTG::Art` has its own, so `Hosted` doesn't depend on `Catalog`.
2. **One reader, `Hosted.on?`, in `app/models/hosted.rb`.** It is not part of `Catalog` (spec 023's home for the open catalog): hosted mode is about the instance, its plans and its households, not about a catalog, and the catalog core keeps naming no collectible. As `Catalog.public?` does, it reads `Rails.configuration.x.hosted`, which an `after_initialize` initializer (`config/initializers/hosted.rb`) sets once at boot from a pure parser, `Hosted.enabled_in?(env)`. There is no default in `config/application.rb` (an unset key answers nothing equal to `true`, and a default there would be a second place that names the key). All code (views, helpers, models, controllers, jobs, mailers, routes) asks `Hosted.on?`, never the environment and never the configuration key. A change needs a restart.
3. **Ask at run time only.** `Hosted.on?` is asked inside a method, an `if:` lambda or a route constraint lambda (the shape of `allow_unauthenticated_access if: -> { Catalog.public? }` in `OpenCatalog`). It is never asked in a class body, an initializer or at route-draw time: eager loading evaluates a class body before the `after_initialize` hook sets the mode, so a class-body `if Hosted.on?` would always see it off; and routes are drawn once, so a check at draw time is fixed for the process and the test support (decision 5) could not switch it.
4. **The test environment never reads the variable**, so a developer's exported value can't change the suite; the configuration is `false` there, and an example turns hosted mode on or off by metadata (decision 5).
5. **Test support in `spec/support/hosted.rb`:** the metadata `:hosted` sets hosted mode on for an example, and `hosted: false` sets it off (in a group tagged `:hosted`, say), each restoring the previous value after the example, also when it fails (as `:public_catalog` does); and a group macro, `in_both_hosted_modes { |hosted| … }`, which defines its block twice, once in a context "when hosted" tagged `:hosted` and once in one "when not hosted" tagged `hosted: false`, yielding the mode (`true`, `false`) as the block's argument. **The rule for a later spec that adds a hosted-only path:** an example tagged `:hosted` for what the path does, and an example for its absence with the mode off (a 404, no link, no limit). The macro is for what must hold in both modes, or for a table of expected outcomes keyed by the yielded mode; a spec never sets `Rails.configuration.x.hosted` itself.
6. **It is an operator setting, not a collector's or an admin's choice** (hosted-door rule 3): no `InstanceSetting` column, no admin toggle, no per-account or per-household value. The rule it sets for later specs, recorded in the area doc: **without it there are no plans, every household is unlimited, no billing route matches (a request for one answers 404; a hosted-only route sits under a request-time constraint, decision 3) and there is no plan or billing page**; with it, those specs add what the design says. A self-hosted instance loses nothing. Checked against the hosted-door rules: it costs nothing per account, stores nothing per account or user, gives an admin no view into a collection, and is the operator's choice.
7. **Documentation.** The README's Compose table and a "Hosted mode" section say what the setting is and that it turns on nothing yet; `compose.yaml` passes it through (empty unless set); `config/deploy.yml` offers it commented out; `docs/architecture/tenancy-and-accounts.md` holds the rules and the constant, `release-and-deploy.md` names the pass-through, and `CLAUDE.md`'s tenancy bullet points to the area doc. A hosted instance also sets `WYRMS_HOARD_PUBLIC_CATALOG` (ruling 27, design decision 7), and neither implies the other here: whether a hosted instance may run with the catalog closed is owed to #390 and #393, and the README says a hosted service opens the catalog and links to "Open catalog".

## Acceptance Criteria

- [ ] **AC-1.1** Given an environment hash When `Hosted.enabled_in?` reads it Then it is false for `WYRMS_HOARD_HOSTED` unset, empty, `false`, `0` or `maybe`, and true for `1`, `true`, `yes`, `on` and ` TRUE `
- [ ] **AC-1.2** Given no example sets hosted mode When `Hosted.on?` is asked in the test environment Then it is false and `Rails.configuration.x.hosted` is exactly `false`, even with `WYRMS_HOARD_HOSTED=true` in the test process's environment (the example stubs `ENV`); and `Hosted.on?` is true only when the key is `true` (an example in `spec/models/hosted_spec.rb`, the one spec that sets the key directly, sets it to `true`, `"true"`, `1` and `nil`)
- [ ] **AC-1.3** Given the initializer When it runs with `Rails.env` stubbed to a non-test environment Then `Rails.configuration.x.hosted` is `Hosted.enabled_in?(ENV)`, and with `Rails.env` `test` it is `false` whatever the variable is (a spec loads `config/initializers/hosted.rb` again, which runs its `after_initialize` block at once, with `ENV` stubbed and the previous value restored; the test environment's `false` at boot is AC-1.2, which fails until the initializer exists, since an unset key answers empty options and not `false`)
- [ ] **AC-1.4** Given the code When a guard spec (`spec/hosted_reads_spec.rb`, which describes a string and is excluded from `RSpec/DescribeClass` like the other guards) reads the `.rb`, `.erb`, `.rake` and `.yml` files of `app/`, `lib/`, `config/` (not `config/deploy*.yml`) and `spec/` Then the setting's name (`Hosted::ENV_NAME`'s value) the key (`\bx\.hosted\b`, `x[:hosted]`) and the constant's and parser's uses (`Hosted::ENV_NAME`, `Hosted.enabled_in?`) appear only in `app/models/hosted.rb`, `config/initializers/hosted.rb`, `spec/support/hosted.rb` `spec/models/hosted_spec.rb` and `spec/image_publishing_spec.rb`, which names the setting only to check that `compose.yaml` and `config/deploy.yml` carry it (the guard spec's own file is excepted from its scan)
- [ ] **AC-2.1** Given an example tagged `:hosted` When it runs Then `Hosted.on?` is true in it, and the previous value is restored after it, also when the example fails (proved by an example that checks the value after a nested group's example has run, as `spec/support/public_catalog.rb`'s hook allows)
- [ ] **AC-2.2** Given an example tagged `hosted: false` inside a group tagged `:hosted` When it runs Then `Hosted.on?` is false in it
- [ ] **AC-2.3** Given a group written with `in_both_hosted_modes { |hosted| … }` When the suite runs Then its examples run twice: in "when hosted" with the block's argument `true` and `Hosted.on?` true, and in "when not hosted" with `false` and `Hosted.on?` false
- [ ] **AC-3.1** Given the macro in a request spec When the sign-in page and `/up` are requested in each mode Then each answers 200 in both; and no code in `app/`, `lib/` or `config/` calls `Hosted.on?` yet (a grep recorded in `verification.md`), so the switch changes nothing; the example is a smoke guard that later specs replace with their own mode examples
- [ ] **AC-4.1** Given `compose.yaml` When it is read Then it passes `WYRMS_HOARD_HOSTED: "${WYRMS_HOARD_HOSTED:-}"` and names the setting in its header comment, and `spec/image_publishing_spec.rb` checks both, its `contain_exactly` list of Compose environment keys gaining the new one
- [ ] **AC-4.2** Given `config/deploy.yml` When it is read Then it holds a comment line saying what the setting does and `# WYRMS_HOARD_HOSTED: true` under `env: clear:` after the open catalog's pair, and `spec/image_publishing_spec.rb` checks it
- [ ] **AC-4.3** Given the README When an operator reads it Then its Compose variable table lists `WYRMS_HOARD_HOSTED` (off by default), and a "Hosted mode" section says it is the operator's setting, how to set it for Compose and Kamal, that it is read at boot, that without it an instance has no plans, limits or billing, that it turns on nothing yet, that a self-hosted instance should leave it off, and that a hosted service also opens the catalog (a link to "Open catalog") (verified by reading)
- [ ] **AC-4.4** Given the area docs and `CLAUDE.md` When a later spec reads them Then `tenancy-and-accounts.md` states the setting, its reader, the run-time rule (decision 3), the test support, the rule of decision 6 and a Named constants row for `Hosted::ENV_NAME`, each with this spec as the source; `release-and-deploy.md` names the pass-through through Compose and Kamal; and `CLAUDE.md`'s tenancy bullet points to the tenancy doc for `Hosted.on?` and the `:hosted` metadata (verified by reading)
- [ ] **AC-5.1** Given the old-name check When `ruby script/old_name/check.rb` runs Then it passes, and `bin/ci checks` passes

## Contracts

- `Hosted::ENV_NAME` is `"WYRMS_HOARD_HOSTED"`; `Hosted::TRUE_VALUES` is `%w[1 true yes on]`.
- `Hosted.enabled_in?(env)` → `true`/`false`: pure; reads the key `Hosted::ENV_NAME` from `env`, which answers `fetch(key, default)`.
- `Hosted.on?` → `true`/`false`: the one reader; needs no `Current.account`; no query; safe anywhere at run time (decision 3), including a job; never in a class body, an initializer or at route-draw time.
- `Rails.configuration.x.hosted`: written only by the initializer and by `spec/support/hosted.rb`; read only by `Hosted.on?`; set directly in a spec only by `spec/models/hosted_spec.rb`.
- Specs: `:hosted`, `hosted: false` and `in_both_hosted_modes { |hosted| … }`.
- Comments (spec 056): `Hosted`, `.on?` and `.enabled_in?` carry a summary with `@param` and `@return`; the macro's module and method in `spec/support/hosted.rb` do too.

## Out of Scope

- Plans, limits, billing routes and pages, a household's plan, Stripe (#393 to #398): nothing reads `Hosted.on?` yet.
- Email, public sign-up, off-host backups (#395, #396, #399), which depend on this setting but are their own specs.
- Any page that shows whether the instance is hosted, and any change to `WYRMS_HOARD_PUBLIC_CATALOG`.
- An admin toggle or per-account value (decision 6).
- Adding the setting to the north star's list of operator settings (`../docs/north-star.md`): owed to the maintainer, named in the pull request.

## Tasks

1. `Hosted` and its parser, the initializer, and `spec/models/hosted_spec.rb` (AC-1.1 to AC-1.3), test first.
2. `spec/support/hosted.rb` and its examples (AC-2.1 to AC-2.3), the guard spec (AC-1.4) and the smoke request spec (AC-3.1).
3. `compose.yaml`, its spec, and the README's table and section (AC-4.1, AC-4.3).
4. `config/deploy.yml` and its spec (AC-4.2): a task of its own, because an edit to `config/deploy*.yml` asks for permission in a worker session; the coordinator gets the exact lines first.
5. The area docs, `CLAUDE.md`'s pointer, the specs index and the old-name check (AC-4.4, AC-5.1).

## Verification plan

Specs in `spec/models/hosted_spec.rb`, `spec/hosted_mode_support_spec.rb` (the support's own examples; not under `spec/support/`, which `rails_helper` requires whole), `spec/requests/hosted_mode_spec.rb` and `spec/image_publishing_spec.rb`; `bin/ci checks` and `bin/ci` for the gate; the README, the area docs and `CLAUDE.md` by reading, and the grep of AC-3.1, recorded in `verification.md`.

## Changelog

| Version | Date | Change |
|---|---|---|
| 1.0.0 | 2026-12-23 | Written from issue #392 and the households and hosted service design, with the findings of the read-only Fable review (round 1) applied: symbol metadata for "on", the macro yields the mode and the hosted-only-path rule, run-time reads only, no default in `config/application.rb`, the `deploy.yml` task apart, the guard's scope, the tasks and the verification plan |
| 1.0.1 | 2026-12-23 | During execution: AC-1.4's allowed files gain `spec/image_publishing_spec.rb` (it names the setting to check AC-4.1 and AC-4.2 and reads nothing); the support's examples live in `spec/hosted_mode_support_spec.rb` (a `_spec.rb` under `spec/support/` would load twice), and `.rubocop.yml` excludes the guard from `RSpec/DescribeClass` as it does the other guards |
| 1.0.2 | 2026-12-23 | From the implementation review: decision 3 gives the right reasons for the run-time rule (a class body is evaluated by eager loading before the hook; routes are drawn once); AC-1.3 is proved by a spec that loads the initializer again; AC-1.4 names the guard's file and also forbids the constant's and the parser's uses elsewhere; `hosted: false` examples were not switched off until the support's filter matched any set value (a defect of the code, not of the spec) |
