# Feature 119: An Operator Chooses How Much Price History the Instance Keeps

**Type:** architectural
**Status:** Approved (Gate A, by the coordinator under the maintainer's delegation, 2026-12-24, after two read-only review rounds on Fable; the maintainer ruled decisions 1 and 2 and decision 5's timing on 2026-12-24)
**Version:** 1.0.3
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Branch:** `119-price-history-level`
**Plan:** retired in `5f95f87f36079c43303c8d9467e0318d87b1883d`; read it with `git show 5f95f87f36079c43303c8d9467e0318d87b1883d^:./docs/specs/119-price-history-level/plan.md`
**Issue:** [#368](https://github.com/plainprogrammer/wyrmshoard/issues/368)
**Builds on:** [`prices.md`](../../architecture/prices.md), [spec 089](../089-daily-price-refresh/spec.md) (the daily refresh and its writes), [spec 111](../111-price-refresh-run-record/spec.md) (what a run records), [spec 101](../101-market-price-display/spec.md) (the twin rule), rulings 38 and [41](../../../../docs/roadmap.md#2026-11-13-prices-on-non-english-printings-research-083), the [price data design](../../superpowers/specs/2026-11-13-price-data-design.md) ("History levels"), [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md)
**Supersedes:** spec 089 decisions 4 and 6 and FR-1 in part (a history row is written only for a printing the level covers, and a run also writes the rows of decision 5); spec 111 decision 2 in part (history rows written is no longer `repriced + added + removed`, and has a column)
**Frozen:** the current rules are in [`prices.md`](../../architecture/prices.md), [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) and [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

The daily refresh records a history row for every price of every printing that changes. History is what grows: a household's instance pays for the whole catalog's history when it cares about the cards it owns, and an operator who wants only today's price can't ask for that. History can't be downloaded again, so what an instance records has to be the operator's deliberate choice, and changing the choice must never destroy what is already recorded.

## Goals

- An operator sets one of three history levels for a self-hosted instance: **off**, **tracked** or **full**.
- Current prices refresh the same at every level.
- Changing the level never deletes a history row and never writes one for an earlier day.
- What "tracked" covers is defined in one named place that the wish list (#493) can add to.
- Each run records the level it ran at, so the cost per level can be read from the run records (#370).

## Non-Goals

- The operator's cost documentation (#370) and the admin's log page (#367).
- Tracking wished printings (#493). This feature leaves the seam and reads no wish.
- Thinning, deleting or downsampling history, and any way for an operator to delete it.
- Backfill: no row is ever written for a day before the file that writes it.
- A marker for days a printing was not recorded.
- Any page, chart or reader of history.
- A level per account or per printing.

## Users and Context

**Primary users:** the operator of a self-hosted instance, who sets the level in the instance's configuration. A hosted instance records full history (ruling 38).
**Secondary users:** #367, #370 and #493, which read the run records and add to the tracked set. A collector sees nothing: the current price shown on a page is the same at every level.
**Usage context:** set once when the instance is set up, changed rarely. It acts inside the daily `Prices::RefreshJob`; no request reads it.
**User mental model:** "off" keeps today's price only; "tracked" also remembers how the price of my cards moved; "full" remembers it for every card.

**Vocabulary.** *Current price*, *history row*, *quote*, *series*, *candidate*, *withheld*, *applied* (a finished run), *twin* and *reference language* are as in [`prices.md`](../../architecture/prices.md).

- A printing is **owned** when a lot of any account names it.
- A printing is **tracked** when it is in the tracked set: owned (from #493 also wished), or the twin of such a printing.
- A level **covers** a printing when the printing's history is recorded: none at off, the tracked printings at tracked, every printing at full.
- A run **reads a file** when it gets past its skips and starts on the file's quotes.
- A run **catches up** when, having read the file to its end with at least one quote, it writes the rows decision 5 asks for.

## Decisions

### 1. The level is an environment variable, `WYRMS_HOARD_PRICE_HISTORY` [ruled 2026-12-24]

Named under ADR 0032's `WYRMS_HOARD_` spelling, as `WYRMS_HOARD_HOSTED` and `WYRMS_HOARD_PUBLIC_CATALOG` are. The level decides what the instance's disk and its daily job cost, so it is the operator's choice and not a collector's (north star, hosted-door rule 3), it is visible in the deployment's configuration and it needs no page. It is parsed once at boot and a change needs a restart. The boot logs one line that names the level in force and whether it was set or defaulted.
**Alternative:** a setting in the app (a column of `instance_settings` with a control on an admin page): changeable without a restart, but it needs a page, design-system work and a migration of the primary database, and it lets any app admin, who may not be the person paying for the disk, grow the instance.

### 2. A self-hosted instance with nothing set records `tracked` [ruled 2026-12-24]

**What it costs on an upgrade:** release 0.4.0 records full history. An upgraded instance with nothing set stops recording history for printings nobody owns, from its first run. What is recorded stays; the days not recorded can't be fetched later. The upgrade notes say so and name `WYRMS_HOARD_PRICE_HISTORY=full` as the way to keep 0.4.0's behaviour.
**Alternatives:** `full` (nothing changes on upgrade; history grows with the whole catalog, estimated at 0.3 to 0.6 GB a year and not yet measured); `off` (smallest, records no history until the operator acts); `tracked` for a new instance and `full` for one that already has runs from before this change (no silent change, but the default then depends on what is in the database).

### 3. A hosted instance records `full`

Ruling 38 keeps history for the whole catalog on a hosted instance, and only a self-hosted one chooses. With `Hosted.on?` and no level set, or `full` set, the level is `full`; with `off` or `tracked` set, the start fails. The one reader of the level also answers `full` whenever `Hosted.on?`, so a missed check can't record less. Tracked on a hosted instance would also tell anyone who later reads a card's history that somebody on the service owned it (decision 8).

### 4. The values, and what else is refused

`off`, `tracked` and `full`, with surrounding spaces ignored and in any case. Any other non-blank value stops the start with a message that names the variable, the value and the three levels, as an unsupported `WYRMS_HOARD_CURRENCY` does: a misspelt `full` that quietly became the default would lose history for good. The check runs where the app boots, so a container with a bad value stops at `db:prepare`, before it serves. It runs in an `after_initialize` hook that loads after the one that sets hosted mode (`config/initializers/hosted.rb`), and asks `Hosted.on?`: an earlier hook would see hosted mode off. The suite loads the file again as `spec/models/hosted_spec.rb` does; the order of a real boot is verified by reading. The backup tasks boot nothing and still run.

### 5. One rule writes every row that isn't a change: history agrees with the current price [timing ruled 2026-12-24]

For every covered printing and every series the source declares, the latest history row **of the run's source** must say what the current price says. Where it doesn't, the run writes one row for its date: the current price's cents, or no cents when there is no current price and the latest row has some. Where there is no current price and no history row, or the latest row already agrees, nothing is written. "No cents" is a null; 0 cents is a price and compares as one.

That one rule is the first row of a newly owned printing, the row of a printing owned again after its price moved unrecorded, the rows of a raised level, and the repair after any day that recorded nothing. So adding a card writes nothing to the prices database: the printing's history starts with the current price at the next run that catches up, dated that run's file (Known Limits).

**Alternatives to that timing:** (a) write the first row when the lot is made: the row has the day of adding, but every path that makes a lot (`Lot.add!`, the import's bulk insert, which runs no callbacks, number entry, the scanner's confirm, a deck's proxy replaced by a new copy) must write to a second database file without a shared transaction, and date a row from the clock, not from a price file; (b) queue a job after each such write that catches up the new printings: the same paths to hook, and jobs that carry what an account added.

**When it runs.** Once per run at tracked or full, never at off: after the file was read to its end and yielded at least one quote, its quotes written, and before the removals, so a run that fails its removal ceiling has still caught up. A run that fails `no valid quotes`, or whose file is cut short, writes no such row. A newly covered printing whose price the same file removes gets one row for that date with no cents (the removal replaces the catch-up row).

**What it walks.** The covered printings that are catalog entries of the source's collectible type in a language the run read, retired or not: at full all of them, at tracked the tracked set narrowed the same way. A printing the primary lacks, a language not read and a series the source no longer declares are left alone, as they are for removals. It works in slices of `BATCH_SIZE` printings: the primary is read outside any transaction, each slice writes in one short transaction on the prices database, and each touches the run as progress and samples memory.

**Changes and removals** keep their own rows, in the same transaction as the current price they go with, for covered printings only.

### 6. The tracked set is one named place

One object answers the tracked set for a collectible type, as the union of named parts listed in one place. A part is a name and a way to answer the catalog entry ids of that type it wants tracked. One part exists: the printings of any account's lots. To the union the object adds each member's twin, by the same rule and the same code as the price reader (spec 101 decision 5: the reference language of the type's first source), looking them up in slices of `BATCH_SIZE`, so history exists for the price a collector is shown (ruling 41, the issue's comment). The owned printing is tracked as well as its twin. #493 adds a part for wishes and may expand a wished card into printings; twins follow with no further change.

Proxies are not owned. A lot in any deck zone is.

The set is read once per run, after the skips and before the first quote is judged, so the whole run judges one set. A card added or removed during a run counts from the next one.

### 7. The twin rule has one home

The reader's choice of a twin (same set, number and kind in the reference language; an active printing first, then the lowest id) moves to one method that the reader and the tracked set both call. It needs no more of a printing than its id, set, number, kind and language, so the tracked set doesn't load whole records. The reader keeps its statement ceiling.

### 8. Reading what is owned stays inside the tenancy rules

The refresh reads across accounts which printings are owned. It is inside `.claude/rules/multi-tenancy.md` because:

- It selects only the distinct `catalog_entry_id` of lots, a key of the global catalog. No account id, quantity, finish, condition, price paid or location is read.
- It runs only in the price refresh, which has no `Current.account` and no request: nothing a user sends reaches it, and no page or response shows the set.
- The set is held in memory for the run. Nothing stores it, and nothing records which account owns what. The run record keeps its size alone.
- It is a named query with a comment saying why it crosses accounts, as the rule requires of any cross-tenant query.

What is stored does depend on collections: at tracked, a printing has history only if it was covered, which tells someone who reads the prices database that somebody on the instance owned it. It names no one, deleting an account leaves the rows (they are market data), and a hosted instance, where strangers share one instance, records full. A self-hosted instance with an open catalog will tell its visitors the same once a page shows history; that is accepted, as it is the operator's own instance, and the README says so.

### 9. What a run records

Three nullable columns of `price_refresh_runs`, nil meaning "not recorded" (spec 111 decision 1):

- `history_level`: the level in force, set when the run is opened, on every run opened.
- `history_rows`: the rows the run wrote to history, on a run that reads a file.
- `tracked_printings`: the size of the tracked set, on a run at tracked that reads a file.

Both are first written together, once the tracked set is read (where there is one) and before the first quote: `history_rows` as 0. A run that stops before that has both nil.

They are neither counts that default to 0 nor spec 111's measurements (`tracked_printings` is nil at off and full by design), so `PriceRefreshRun` lists them on their own. A run from before this change has all three nil, and recorded at full.

### 10. No ADR

The decisions are this spec's, and `prices.md` carries the rules, as for specs 089 and 111.

## User Stories

### Story 1: An operator sets the level

**As** an operator **I want** to set how much history my instance keeps **So that** I decide what it costs

**Acceptance criteria:**

- [ ] **AC-1.1** Given an environment with `WYRMS_HOARD_PRICE_HISTORY` unset or blank When it is parsed Then no level is configured; and Given `off`, `Tracked` or ` FULL ` Then that level is configured.
- [ ] **AC-1.2** Given any other non-blank value When it is parsed Then it raises with a message naming `WYRMS_HOARD_PRICE_HISTORY`, the value given and `off`, `tracked` and `full`; and Given hosted mode on and `off` or `tracked` Then it raises with a message saying a hosted instance keeps full history.
- [ ] **AC-1.3** Given hosted mode off When the level is asked Then it is the configured level, or `tracked` with none configured; and Given hosted mode on Then it is `full` whatever is configured.
- [ ] **AC-1.4** Given the initializer loaded outside the test environment When the environment has a value Then it is parsed by the parser of AC-1.1 and AC-1.2 with hosted mode from `Hosted.on?` (so `tracked` with hosted mode on raises), and the level and whether it was defaulted are logged; in the test environment the process's environment is never read, an example sets the level by a tag, and an untagged example has no level configured.
- [ ] **AC-1.5** Given `compose.yaml` When `spec/image_publishing_spec.rb` reads it Then Compose passes the variable through and its header names it; and Given `README.md` Then it says how to set the variable under Kamal, by adding it under `env: clear:`, and this spec (Owed to the Maintainer) and the pull request list the two commented lines `config/deploy.yml` doesn't yet offer (verified by reading).
- [ ] **AC-1.6** Given the code under `app/`, `lib/`, `config/` and `spec/` When a guard reads it Then the variable's name and the configuration key appear only in the parser, the initializer, the test support and their specs.

### Story 2: At off, only current prices are kept

**As** an operator **I want** no history recorded **So that** the prices database stays as small as it can

**Acceptance criteria:**

- [ ] **AC-2.1** Given level off and a file with new, changed and unchanged prices When it is applied Then the current prices are as at any level, no history row is written, `quotes_seen`, `unchanged`, `repriced` and `added` are as at full, `history_rows` is 0, and no statement names `lots`.
- [ ] **AC-2.2** Given level off and a current price the trusted file no longer carries When it is applied Then the current price is removed, `removed` counts it and no history row is written.

### Story 3: At tracked, owned printings have history

**As** an operator of a household's instance **I want** history for the cards the household owns **So that** it stays small and useful

**Acceptance criteria:**

- [ ] **AC-3.1** Given level tracked, a printing in an account's lot and a printing in no lot, neither with a current price When the file is applied Then both have current prices, and only the owned one has history rows, one for each series it is priced in (the owned finish or not).
- [ ] **AC-3.2** Given a printing with a current price and no history, added to a collection after the last run When the next run catches up with the same price Then each of its priced series has one history row with that price, dated that file's date.
- [ ] **AC-3.3** Given a printing owned by two accounts When the file is applied Then its rows are written once and `tracked_printings` counts it once.
- [ ] **AC-3.4** Given an owned printing of another language with a twin in the reference language When the file is applied Then both the printing and the twin, which no lot names, have history; Given an owned printing of another language with no twin Then it alone; and Given an unowned one Then neither.
- [ ] **AC-3.5** Given a tracked printing When its price changes Then one history row has the new price, and when its price is gone from a trusted file Then one row with no cents; and Given an untracked printing whose price is gone Then the current price is removed and no row is written.
- [ ] **AC-3.6** Given a printing that is only a deck's proxy When the file is applied Then it has no history; Given a lot of it in a deck zone Then it has.
- [ ] **AC-3.7** Given a tracked printing whose last copy is removed When later files change its price Then no row is written for it, and its earlier rows stay.
- [ ] **AC-3.8** Given a printing owned again after its price changed while nobody owned it When the next run catches up Then one row has the current price; Given its price is as the latest row says Then none; and Given its price went away meanwhile and the latest row has cents Then one row with no cents.
- [ ] **AC-3.9** Given a second part added to the list of parts in an example, as #493 will add wishes When the file is applied Then the printings it names, and their twins, have history, with no change to the refresh.
- [ ] **AC-3.10** Given lots in two accounts When the tracked set is read Then the statement on `lots` selects `catalog_entry_id` alone, and it runs with no `Current.account`; and Given the code under `app/` Then only the refresh refers to the tracked set.
- [ ] **AC-3.11** Given a card added to a collection while a run is reading its file When that run catches up Then it writes no row for it, and the next run does.
- [ ] **AC-3.12** Given a current price of 0 cents and a latest history row of 0 cents When the run catches up Then no row is written; and Given a latest row with no cents and a current price of 0 cents Then one row with 0.

### Story 4: At full, every priced printing has history

**As** an operator of a hosted instance, or one who wants everything **I want** history for every priced printing **So that** nothing is missed

**Acceptance criteria:**

- [ ] **AC-4.1** Given level full When files are applied to an instance with no rows Then history is as spec 089 records it (its AC-2.1 to AC-2.4; the history examples of specs 089 and 111 run tagged `full`), and no statement names `lots`.
- [ ] **AC-4.2** Given level full and an instance whose history already agrees with its current prices (an upgraded 0.4.0 instance) When a file with no changes is applied Then no history row is written.

### Story 5: Changing the level

**As** an operator **I want** to change the level later **So that** my first choice isn't permanent

**Acceptance criteria:**

- [ ] **AC-5.1** Given recorded history When a run happens at a lower level Then no history row of an earlier date is deleted or changed, and none is added for a printing the level no longer covers.
- [ ] **AC-5.2** Given a level raised from off to tracked, off to full, or tracked to full When the next run catches up Then every newly covered printing whose history didn't agree has a row dated that file's date, and no row is dated earlier.
- [ ] **AC-5.3** Given a raised level and the day's file already applied When the job runs again Then the run is skipped as before and writes no row; the next file's run writes them.
- [ ] **AC-5.4** Given a covered printing in a language the run didn't read, one the primary lacks, or a current price of a series the source no longer declares When the run catches up Then no row is written for it.
- [ ] **AC-5.5** Given a covered printing with no history and a file that breaches the removal ceiling When the run fails Then the printing has its row.
- [ ] **AC-5.6** Given level tracked or full and a file with no quote, or one cut short, When the run fails Then no history row exists that a quote of that file didn't write.
- [ ] **AC-5.7** Given a newly covered printing with a current price that the same trusted file no longer carries When the run finishes Then its history is one row for that date with no cents.
- [ ] **AC-5.8** Given two sources of one collectible type, and history of a printing from the first only When the second source's run catches up Then the second source's current price gets its own row.

### Story 6: A run records its level and what it wrote

**As** the maintainer **I want** each run to say its level and its rows **So that** I can see what each level costs

**Acceptance criteria:**

- [ ] **AC-6.1** Given any run that is opened (finished, skipped, failed or `already running`) When it is read Then `history_level` is the level in force when it opened.
- [ ] **AC-6.2** Given a run that reads a file When it finishes Then `history_rows` is the number of rows it wrote to history, changes, removals and catch-up rows together, a replaced row of the same day counted each time it is written; a failed run has the number written by then, the run's progress writes carry it, and a run that reads no file has nil.
- [ ] **AC-6.3** Given a run at tracked that reads a file Then `tracked_printings` is the size of the tracked set; at off or full, or with no file read, it is nil.
- [ ] **AC-6.4** Given a prices database with runs of spec 111's shape When migrated Then every row is kept with the three columns nil, the migration reverses without losing a row, `db/prices_structure.sql` matches, and `current_prices` and `price_changes` are still `WITHOUT ROWID`; `spec/backup_guards_spec.rb` and `ruby script/upgrade/guard.rb` pass, the upgrade seed of the next release fills the three columns, and `bin/upgrade-smoke` passes in CI's image job.
- [ ] **AC-6.5** Given a run that catches up, with `BATCH_SIZE` stubbed small When its statements are recorded (spec 089 AC-4.4's method) Then each history write is inside a span of at most `BATCH_SIZE` printings, no statement on the primary arrives while a prices span is open, and each slice touches the run.
- [ ] **AC-6.6** Given the new core files When the core guard reads them, comments included Then none names a collectible, source or marketplace.
- [ ] **AC-6.7** Given the timing example of spec 089 AC-5.6 When it runs Then it records a run at each of the three levels, the tracked one with 10,000 owned printings, some of another language with a twin.
- [ ] **AC-6.8** Given `prices.md`, `tenancy-and-accounts.md` (its list of cross-account reads and of jobs that touch tenant data), `release-and-deploy.md`, `README.md`, `docs/releasing.md`'s upgrade notes, `docs/specs/README.md`, `CLAUDE.md` and `../docs/roadmap.md` When read Then they state the levels, the setting, the default, the cross-account read and the upgrade's effect, with their sources, and `prices.md` says that a gap between two history rows is not evidence the price held unless the level was full throughout (verified by reading, recorded in `verification.md`).

## Functional Requirements

### FR-1: The level

**Must:** have one reader of the level, asked at run time; a run uses one level from start to end.
**Must not:** read the environment anywhere but at boot; read it in the test environment; let a collector, an account or a page change it.

### FR-2: Writing history

**Must:** write current prices identically at every level; write history rows only for covered printings; keep a removal's current price and its history row (where covered) in one transaction; follow decision 5.
**Must not:** delete or rewrite a history row of an earlier date; write a row dated other than the run's date; read the primary inside a transaction on the prices database; join the two files.

### FR-3: The tracked set

**Must:** be answered by one object with one named part for each reason to track, twins added to their union by the same code as the price reader.
**Must not:** read a wish; read anything of a lot but its printing; store the set; name a collectible, source or marketplace in a core file.

## Design and Contracts

### Data Model

| Column of `price_refresh_runs` | Type | Meaning |
|---|---|---|
| `history_level` | string, nullable | `off`, `tracked` or `full`; nil on a run from before this change |
| `history_rows` | integer, nullable | Rows this run wrote to `price_changes` |
| `tracked_printings` | integer, nullable | Distinct catalog entries of the source's collectible type in the tracked set, twins included |

No table is added and `current_prices` and `price_changes` don't change. One new migration in `db/prices_migrate/`, adding columns only.

### Interface Contracts

- **The parser:** given an environment and whether the instance is hosted, the configured level or nil, or a raise (AC-1.1, AC-1.2).
- **The level:** one method answering `off`, `tracked` or `full` from the configured level and hosted mode.
- **The tracked set:** given a collectible type, the set of catalog entry ids. Its comment says what a part is and how to add one.
- **The twin rule:** given printings of one collectible type, the twin of each that has one.

## Non-Functional Requirements

### Performance

- At tracked, a run adds one query over `lots`, the twin lookups for printings of other languages, and a fixed number of statements per 1,000 tracked printings. The cost grows with what is owned.
- At full, catching up adds a fixed number of statements per 1,000 printings of the catalog in the languages read, each price looked up by key. Its cost grows with the number of printings, not with the length of history. It is not yet measured: AC-6.7 records it.
- At off, a run does less than today.
- Cost per account: at tracked, history for the printings the account owns, shared with every account owning the same; at full and off, nothing depends on accounts.

### Security

Decision 8. No new request surface; the level comes from the operator's environment alone.

### Reliability

The refresh stays safe to run twice: catching up a second time writes nothing, and history rows are keyed by day. A run that stops before it catches up leaves nothing that the next one doesn't write.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| An unsupported level, or `off` or `tracked` on a hosted instance | The start fails, saying why |
| The primary is busy while the tracked set is read | The run fails and the job retries, as for any `ActiveRecord::StatementTimeout` (spec 089 decision 7) |
| A lot names a printing with no current price and no history | Nothing is written for it |
| A tracked printing is missing from the file | As spec 089 decides; a removal writes its blank row because the printing is covered |
| The run fails before catching up (a cut-short file, no valid quotes) | The changes written stand with their rows; the next run that catches up writes what is missing |
| The level changes between a failed run and its retry | The retry runs at the new level |

## Known Limits

- **A printing's history starts at the next run that catches up, not at the moment it is added.** That is usually within a day. It is longer while runs fail before catching up; the price recorded is that later run's; the date is the file's, so a retry just after midnight UTC can date the row the day before the card was added; a raised level waits for the next file the same way; and a printing added and removed between two runs gets no row.
- **History has no marker for a pause.** While a printing isn't covered (the level is off, or nobody owns it at tracked) its price can move unrecorded, and nothing in the rows says so. A later reader must not take a gap as "the price held" unless the level was full throughout. The run records tell the days at each level; they don't tell when a printing was owned.
- At tracked, a printing bought later has no history from before.

## Open Questions

None. The maintainer ruled the three that were open on 2026-12-24, each as recommended:

- **Decision 1:** the level is the environment variable `WYRMS_HOARD_PRICE_HISTORY` (`off`, `tracked`, `full`).
- **Decision 2:** `tracked` is the default for a self-hosted instance with nothing set, and the upgrade note says to set `full` to keep what 0.4.0 recorded.
- **Decision 5's timing:** a tracked card's history starts at the next daily refresh after it is first owned.

## Out of Scope (Future Considerations)

- #493's wish part, #370's documentation, #367's page, a history chart and thinning.

## Owed to the Maintainer

`config/deploy.yml` is not edited by this feature (the coordinator's ruling at Gate B, 2026-12-24, as for spec 112). Its `env: clear:` block should offer the setting, after the line `# WYRMS_HOARD_HOSTED: true` and a blank line, indented as its neighbours:

```yaml
    # How much price history the daily refresh records: off, tracked (owned cards; the default) or full (see the README).
    # Keep the quotes: unquoted, YAML reads off as false.
    # WYRMS_HOARD_PRICE_HISTORY: "full"
```

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-24 | Initial draft; review round 1 (Fable): terms for reading and catching up, the parts' contract, the test level, hosted keeps full (ruling 38), ACs for the pass. Round 2 (Fable): where the hosted check runs and that the reader of the level fails closed, the timing's alternatives, the guards; not re-reviewed (two rounds is the limit) |
| 1.0.1 | 2026-12-24 | PATCH (Gate B): AC-1.5 is met by Compose, the README and the owed note; `config/deploy.yml` is not edited |
| 1.0.2 | 2026-12-24 | PATCH (implementation review): the owed lines and the README quote the value, since YAML reads an unquoted `off` as false |
| 1.0.3 | 2026-12-24 | PATCH: the maintainer's rulings on decisions 1 and 2 and decision 5's timing are recorded; nothing else changes |
