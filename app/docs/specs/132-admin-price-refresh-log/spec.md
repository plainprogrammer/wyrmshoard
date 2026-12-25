# Feature 132: An Admin Reads the Price Refresh Log

**Type:** architectural
**Status:** Approved (Gate A, by the coordinator under the maintainer's delegation, 2026-12-25, after two read-only review rounds on Fable; no ADR). Decisions 1, 2, 5 and 6 are the coordinator's rulings, which the maintainer may veto before the merge
**Version:** 1.0.1
**Created:** 2026-12-25
**Last Updated:** 2026-12-25
**Branch:** `132-admin-price-refresh-log`
**Issue:** [#367](https://github.com/plainprogrammer/wyrmshoard/issues/367)
**Builds on:** [`prices.md`](../../architecture/prices.md), [spec 089](../089-daily-price-refresh/spec.md) (the daily refresh and its run record), [spec 111](../111-price-refresh-run-record/spec.md) (what a run measures; it leaves this page and the wording of its figures to #367), [spec 119](../119-price-history-level/spec.md) (what a run records of history), [spec 015](../015-admin-catalog-and-jobs/spec.md) (the admin catalog and jobs pages)
**Plan:** retired in `f15a2e2b34c51a1a1bf73868e28d85c4135c5341`; read it with `git show f15a2e2b34c51a1a1bf73868e28d85c4135c5341^:./docs/specs/132-admin-price-refresh-log/plan.md`
**Frozen:** the current rules are in [`prices.md`](../../architecture/prices.md), [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) and the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

The daily price refresh records every run, but an admin can only read the records from a command line. A guard that fires every day, a refresh that stopped running and a prices database that grows faster than expected all go unnoticed by someone who doesn't open a console. The price data design asks for an admin page that lists the runs, newest first.

## Goals

- An admin reads each price refresh, newest first, with what it changed and the size of the prices database after it, without a command line.
- A failed or skipped run is as visible as a finished one, and says why.
- Days on which no refresh ran are stated on the page, not left for the reader to work out from dates.
- The page's size and database work don't grow with the number of runs.

## Non-Goals

- Starting, retrying, stopping or removing a refresh, or changing a setting: the page only reads. Failed jobs are still retried and discarded on the jobs page.
- Charts, totals, averages, growth rates, and the shares of prices that changed or disappeared across a file's runs (the formulas are in `prices.md`; #370 and #542 use them).
- Keeping the page current by itself while a refresh runs. A reload shows the latest.
- A run of the catalog refresh on this page, or a price run on the catalog page.
- Any change to the refresh, its job, its schedule, its run record or the database's shape (the job's comment, which says there is no page yet, is corrected). No migration.
- A choice between price sources (decision 2).
- Reading the job queue: whether a failed job still waits is the jobs page's to say.
- Deleting old runs.

## Users and Context

**Primary users:** the instance's admin, who self-hosts it and looks when prices seem wrong or old, and the maintainer, measuring growth on the beta instance.
**Secondary users:** none. A collector who isn't an admin and a visitor see nothing of it.
**Usage context:** now and then, on a phone or a desktop. The refresh runs once a day.
**Vocabulary:** *run*, *price source*, *current price*, *price change*, *measurement* and *history level* are as in [`prices.md`](../../architecture/prices.md). A run's *day* is the UTC date it started. A *missed day* is a UTC date with no run of the source started on it.

## Decisions

1. **A page of its own**, "Price refreshes", at `/admin/price_refreshes`, not a part of `/admin/catalog` (ruled at Gate A). The catalog page is a panel per collectible type with things to start and refreshes itself while they run; this is a paged log per price source with nothing to start. Sharing a page would put two unrelated page numbers and reading habits on one address.
2. **The log is of the one price source the build registers.** A second source would need a choice on this page, and a merged list would hide one source's missed day behind the other's run. No instance can have a second today, so the choice isn't built, and the suite fails when a second is registered (AC-1.9). With no source registered, which no shipped build is, the page shows its empty state.
3. **30 runs a page**, about a month of days with one run each, newest first by the order they were opened. A failing day can open several runs, one a retry.
4. **Every run has the same shape whatever its end**: when it started, its status in a word and what happened in words, with the database's size by decision 6's rule. No status is collapsed, dimmed or hidden.
5. **The other recorded figures are one disclosure away**, per run, with no script needed. The issue asks for what changed and the database size; spec 111 and the design record more, and left their wording to this page. Showing them all inline would bury the two the issue asks for.
6. **A figure the run doesn't have is left out** of the disclosure, whether it doesn't apply or wasn't measured. The one exception is the database's size: every closed run shows it, and says "Not measured" when the run has none, which is what nil means on these rows (spec 111 decision 1). A running run doesn't show it, because it has none yet. This departs from the design system's `Details` rule, under which a fact the data doesn't have says "Unknown", and that document says why: a run's missing size is a figure nobody took, not a fact about the database that someone could look up (ruled at Gate A).
7. **A missed day is any day, not only a late one.** The line says the dates. Today is never counted, because today's run may not be due yet. The page states the fact and draws no conclusion: a day may be missed because the instance was off.
8. **A failure is told in plain words**, with the stored error as technical detail, as the catalog page does (`AdminCatalog`, issue #84).

## User Stories

### Story 1: Read the runs

**As** an admin **I want** the price refreshes newest first with what each changed and the database's size **So that** I can see that prices are kept up and how the database grows

**Acceptance criteria:**

- [ ] **AC-1.1** Given an admin When they open the account menu or More Then each holds a link "Price refreshes", after "Catalog" and before "Jobs", which opens the page.
- [ ] **AC-1.2** Given a signed-in collector who isn't an admin When they open More or the account menu Then neither holds the link; and When they request the page's address Then the response is 404. Given nobody signed in When the address is requested Then they are sent to sign in, on an open catalog too.
- [ ] **AC-1.3** Given several runs of a source When the page is opened Then they are listed newest first, each with its start as a UTC date and time and one of the words "Finished", "Failed", "Skipped" or "Running".
- [ ] **AC-1.4** Given a finished run that repriced 1,204, added 30, removed 12 and left 98,000 unchanged When listed Then it reads "1,204 changed", "30 newly priced", "12 removed" and "98,000 unchanged"; and Given it withheld 3 removals Then it also reads "3 removals withheld", which is otherwise left out (one reads "1 removal withheld").
- [ ] **AC-1.5** Given a run whose database size was recorded as 432,013,312 bytes When listed Then it reads "Prices database" with "412 MB"; Given a finished, skipped or failed run with no size recorded Then "Not measured"; Given a running run Then there is no such line.
- [ ] **AC-1.6** Given a run with every measurement and history figure recorded When its "Run details" disclosure is opened Then it lists the figures of Design and Contracts under their labels and in their formats; Given a run lacking some Then those labels aren't there; and the disclosure opens with scripting off.
- [ ] **AC-1.7** Given an instance with no run yet When the page is opened Then it says "No price refresh has run yet. Prices appear after the first daily refresh." and shows no list and no page links.
- [ ] **AC-1.8** Given runs of the registered price source When the page is opened Then it names the source, as its stored row does, and says how many runs it has; and Given runs of a source no build registers Then they aren't listed.
- [ ] **AC-1.9** Given the price sources the build's initializer registers (not those an example adds) When they are more than one Then an example of the suite fails and says that this page needs a choice of source.

### Story 2: See what went wrong

**As** an admin **I want** a failed or skipped run to stand in the list like any other and say why **So that** a refresh that does nothing for days doesn't look like one that works

**Acceptance criteria:**

- [ ] **AC-2.1** Given a run the refresh failed at its removal ceiling When listed Then it reads "Failed", "N of M current prices are missing from the file, more than the P percent a day may lose, so nothing was removed." (P from `MAX_REMOVED_SHARE`) and what it had written before it failed; its details hold the whole stored error under "Technical detail".
- [ ] **AC-2.2** Given a failed run for each row of the table of failure sentences When listed Then it reads that row's sentence, and no error class or constant name appears outside the technical detail.
- [ ] **AC-2.3** Given a skipped run for each reason the refresh records When listed Then it reads "Skipped:" and that reason as stored, and shows no price counts.
- [ ] **AC-2.4** Given a run that is running and not left behind (`PriceRefreshRun#left_behind?`, asked without a job) When listed Then it reads "Running" with the counts so far; Given one left behind Then it also says for how many minutes it has made no progress and that the next refresh closes it as interrupted. Reading the page changes no run.
- [ ] **AC-2.5** Given a failed or running run whose five listed counts are all 0 When listed Then no price counts are shown for it.
- [ ] **AC-2.6** Given the page Then its head links to Jobs; and Given a failed run Then it carries a link "Failed jobs" to the jobs page's failed list, which may no longer hold that run's job.

### Story 3: See the days with no refresh

**As** an admin **I want** the missed days stated **So that** I notice a refresh that stopped running

**Acceptance criteria:**

- [ ] **AC-3.1** Given consecutive runs on 17 and 20 December 2026 When listed Then a line between them says "No run for 2 days, 18 Dec 2026 to 19 Dec 2026."; Given runs on 17 and 19 December Then it says "No run on 18 Dec 2026."
- [ ] **AC-3.2** Given runs on consecutive days, several on one day, or a later-opened run whose day is not later than the one before it (a clock moved back) When listed Then there is no such line.
- [ ] **AC-3.3** Given today is 25 December and the newest run started on 22 December When the first page is opened Then a line above that run says "No run for 2 days, 23 Dec 2026 to 24 Dec 2026."; Given the newest run started on 24 December, or today, Then there is none.
- [ ] **AC-3.4** Given missed days between the last run of a page and the first of the next When both are opened Then the line is below the last run of the first of them and not repeated on the next.

### Story 4: The page stays small

**As** an admin of an instance that has run for years **I want** the page a month at a time **So that** it loads as fast as on the first week

**Acceptance criteria:**

- [ ] **AC-4.1** Given 31 runs When the page is opened Then it lists the newest 30 with "Page 1 of 2" and a link to the older one; Given page 2 Then it lists the remaining run; Given a page number past the last or not a number Then the nearest real page, or the first, is shown.
- [ ] **AC-4.2** Given 1 run and given 200 runs When the page is opened Then it sends the prices database the same number of statements, at most 3, and loads at most 31 run rows.
- [ ] **AC-4.3** Given a run with a long error and a long file version When the page is opened in a 360px-wide and a 375px-wide window, with its details closed and open Then the page doesn't scroll sideways.

## Functional Requirements

### FR-1: A read-only, admin-only log

**Must:**
- Show only what the run records and the price sources' rows hold, the current time, and the wording the build itself has for them (which source is registered, the failure sentences).
- Be reachable by admins only, as the other admin pages are.

- Keep the page's code in the guard that core price files name no collectible, source or marketplace (`spec/price_source_core_spec.rb`); a source's name reaches the page from its stored row.

**Must not:**
- Send a statement that writes to the prices database, queue a job or make a network call.
- Show anything of a collection, an account or a user.

### FR-2: One place for the current rules

**Must:** `Details.md`, which owns the word "Unknown", says why this page writes "Not measured"; `prices.md` says what the page shows, the missed-day rule and the failure sentences' home, and no longer says there is no prices page; the job's comment, `CLAUDE.md`, the design system (a component doc, the More page's doc) and the specs index say the same.

## Design and Contracts

### Data Model

No change. The page reads `price_refresh_runs` and `price_sources`.

### What a run shows

In the list, for every run: the start (UTC), the status word, then by status:

| Status | What follows |
|---|---|
| Finished | the counts |
| Failed | the failure sentence; the counts when any is above 0; a link "Failed jobs" |
| Skipped | "Skipped:" and the stored reason; no counts |
| Running | the counts when any is above 0; the no-progress sentence when left behind |

The counts are five: "changed" (`repriced`), "newly priced" (`added`), "removed" (`removed`) and "unchanged" (`unchanged`), plus "removals withheld" (`removals_withheld`) when above 0, "removal withheld" when it is 1. Then "Prices database" (`database_bytes`, decision 6).

"Run details", each only when the run has it (a nil column is "doesn't have"):

| Label | From | Format |
|---|---|---|
| Closed at | `finished_at` | date and time, UTC |
| File date | `run_on` | date ("18 Dec 2026") |
| File | `source_version` | as stored |
| Languages | `languages` | codes separated by ", " |
| Download time | `download_seconds` | seconds, one decimal ("0.0 s") |
| Processing time | `processing_seconds` | the same |
| File size | `file_bytes` | size |
| Lines read | `lines_read` | number |
| Prices seen | `quotes_seen`, when the counts are shown | number |
| Printings matched | `printings_matched` | number |
| Unknown printings skipped | `unknown_printings`, when above 0 | number |
| Unreadable records | `malformed`, when above 0 | number |
| Prices checked for removal | `removal_candidates` | number |
| History level | `history_level` | as stored |
| History rows written | `history_rows` | number |
| Tracked printings | `tracked_printings` | number |
| Current prices stored | `current_price_rows` | number |
| Price changes stored | `price_change_rows` | number |
| Free space in the database | `free_pages` × `page_size` | size |
| Write-ahead log | `wal_bytes` | size |
| Memory at start | `start_memory_bytes` | size |
| Peak memory | `peak_memory_bytes` | size |
| Technical detail | `error` of a failed or finished run that has one | as stored |

A number has thousands separators; a size is in binary units, as `number_to_human_size` writes it ("412 MB"). A run from before spec 119 has no history figures, so none are listed; `prices.md`'s rule for reading them from the counts is for readers of the rows.

### Failure sentences

One class of the prices core words a price run's error. It reuses `Catalog::FailureReason` for the shared sentences and changes neither it nor the catalog page.

| Stored error | Sentence |
|---|---|
| `Prices::Refresh::GuardError` | its message up to the first full stop followed by a space or the end of the text, or all of it when there is none, as a sentence |
| Any error under `Zlib::` | "The file is cut short or damaged, so it couldn't be read to the end." |
| `Catalog::Sources::ConfigurationError` | "A setting for the card data source isn't accepted. The technical detail names it." |
| `Prices::Sources::ConfigurationError` | "The price source is set up wrongly in this version of the app." |
| `Prices::Sources::IntegrityError` | "The source's file couldn't be understood." |
| The catalog source's other errors and a busy database | the sentences of `Catalog::FailureReason`, the catalog source's own included |
| `interrupted` | "Interrupted before it finished." |
| Anything else | "An unexpected error stopped it." |

### Interface Contracts

- `GET /admin/price_refreshes`, with an optional `page`. HTML only. 200 for an admin, 404 for another collector, a redirect to sign-in for nobody. A bad `page` is never an error (AC-4.1).

### Area docs changed

[`prices.md`](../../architecture/prices.md): the scope; a section for what an admin reads; the daily-failure section; and the reason nothing is discarded, which becomes that a failed job is what an admin sees without opening the log and is where the run is retried, neither of which the log does. No supersession of a shipped criterion: the menu and More gain one link.

## Non-Functional Requirements

### Performance

At most 3 statements on the prices database and 31 run rows a page, whatever the number of runs (AC-4.2). The runs table gains a few hundred rows a year, more on failing days, so no index is added.

### Security

Instance-level figures about global data. No account data. The stored error is shown to admins only and escaped as text.

### Reliability

The page renders with any run the record can hold: any status, any measurement nil.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| A stored source no build registers | Its runs aren't listed, as its prices aren't read |
| A run from before the measurements or history columns | Its list line shows; its details leave those figures out, and the database size says "Not measured" |
| A run row that changes while the page is read | The page shows what it read; a reload shows the latest |
| Days are UTC and the refresh is scheduled by the server's clock | On a server far from UTC, a late or retried run can cross midnight and leave a day with no run. Accepted: the line states the UTC days |

## Open Questions

None.

## Out of Scope (Future Considerations)

- Shares and growth figures across runs (#370, #542).
- A notice elsewhere in the app when refreshes fail or stop.
- A button to run a refresh now.
- A choice of price source on this page, with the second source.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-25 | Initial draft |
| 1.0.1 | 2026-12-25 | PATCH: a count of one reads "1 removal withheld" (AC-1.4, What a run shows) |
