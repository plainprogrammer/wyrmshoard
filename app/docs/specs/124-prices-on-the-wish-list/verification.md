# Verification: spec 124 (prices on the wish list)

Spec: [`spec.md`](spec.md) v1.0.0. Issue [#491](https://github.com/plainprogrammer/wyrmshoard/issues/491).

## Implementation review

SPEC-ALIGNED (read-only review on Opus, high effort, at `6e5745a3`, 2026-12-24): no blocking or major finding, two minor, one
nit. All three are fixed in one pass, with no second review:

| # | Finding | Fix |
|---|---|---|
| 1 (minor) | `Wish::List#rows`' comment said the market price order always loads every kept wish | Comment: only up to `PRICE_SORT_LIMIT` |
| 2 (minor) | No test reached a source with no reference language, two priced collectible types, or a price in another currency within the sort | One example each in `model` and `list`; each was seen to fail with its branch broken |
| 3 (nit) | The `WishlistPage` previews showed the currency sentence under rows of a USD account | The sentence is left out of both previews (`MarketPrice`'s preview shows it) |

## Coordinator rulings

Gate A (2026-12-24) ruled the three open questions, each open to the maintainer's veto before the merge. Each is kept in one
place:

| Ruling | Where it lives |
|---|---|
| 1a: build the Market price sort, up to 1,200 wishes kept by the filter | `Wish::List::PRICE_SORT_LIMIT` and `Wish::List#over_price_sort_limit?` (commit `20d10f26`) |
| 2a: cheapest first, wishes with no price last | `Wish::List::PRICE_DIRECTION` |
| 3a: source and date in a note under the list | the partial `collections/_price_note`, rendered by `wishes/index` |

## Criteria

`model` is `spec/models/wish/market_prices_spec.rb`, `list` is `spec/models/wish/list_spec.rb`, `requests` is
`spec/requests/wishes_spec.rb`, `counts` is `spec/requests/query_counts_spec.rb`, `guard` is
`spec/price_display_guard_spec.rb`, `system` is `spec/system/wishlist_prices_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1, AC-1.2 | `model`, `requests` |
| AC-1.3 to AC-1.7 | `model` (AC-1.7's tie in both creation orders), `requests` (AC-1.3, AC-1.6, AC-1.7) |
| AC-1.8 | `model`, `requests` (GBP and EUR accounts) |
| AC-1.9, AC-1.11 | `requests` |
| AC-1.10 | `requests` (not loaded, no row priced, and page 2 of the price sort) |
| AC-1.12 | `list` (no statement on the prices database), `requests` |
| AC-1.13 | `requests` (two accounts, one printing, different limits) |
| AC-1.14 | `requests` in both hosted modes, both roles; `guard` (no role, plan or hosted setting in the price object and partial) |
| AC-1.15, AC-1.16 | `model`; `requests` (AC-1.15) |
| AC-1.17 | `model`, with a second fake source |
| AC-2.1 to AC-2.5 | `list`, `requests` |
| AC-2.6 | `list`, `requests`, with the limit lowered; `list` pins 1,200 |
| AC-3.1 | `counts`: the same count, 27, at both list sizes in each sort |
| AC-3.2 | `guard`: the Wishlist in each sort among its price pages |
| AC-3.3 | `spec/wish_core_spec.rb`, `spec/price_source_core_spec.rb` |
| AC-3.4 | `system` at 313, 639, 640, 899 and 900px of container, in USD (both tags on one row) and GBP (two currencies). A GBP account has no one-currency row, since the source declares USD and EUR only |
| AC-3.5 | `system` (token colours and a 4.5 contrast floor at 1280px and 390px) and the screenshots below |
| AC-3.6 | `model` (no twin statement; the Japanese printing's finish asked of the English one) |
| FR-1 to FR-4 | As their criteria above. FR-4's documents, read against the code: `WishRow`, `WishlistPage`, `MarketPrice` and their previews, the design system README, the collection and lots, prices and catalog core area docs, `CLAUDE.md`, the specs index |

## Performance

`GET /wishlist` in the test environment on the development machine, 2026-12-24, median of three requests after one warm one
(load average 6 to 30 from sibling work). The seed: any-printing wishes of cards with 50 printings each, every tenth card
with 25 English and 25 Japanese printings, a price on every English printing. The throwaway spec was not committed.

| Wishes | Printings | Name order | Market price order |
|---|---|---|---|
| 120 | 6,000 | 0.35 s | 0.36 s |
| 1,200 (the limit) | 60,000 | 0.33 s | 3.28 s |

The spec sets no threshold. The second row is the limit's worst case.

## Screenshots

Factory data with placeholder pictures; the limit is lowered to 3 so the over-limit line shows.

![1280px, light](screenshots/light-1280.png)
![1280px, dark](screenshots/dark-1280.png)
![390px, light](screenshots/light-390.png)
![390px, dark](screenshots/dark-390.png)
![313px of container, USD](screenshots/container-313-usd.png)
![640px of container, GBP](screenshots/container-640-gbp.png)

The three changed design previews (`WishRow`, `WishlistPage`, `WishlistPagePhone`) were rendered in headless Firefox and
read; no spec renders them.

## Evidence

Run on this machine, 2026-12-24:

- `bin/ci fast` with `PARALLEL_TEST_PROCESSORS=2`, at `452756dc`: 2,854 and 3,114 examples in two workers, 0 failures,
  1 pending.
- After merging `origin/main` (`1c92ca5b`, PR #562), at `2513c320`: `bin/ci checks` passed; the specs of the merged files
  with the wish model and request specs, 291 examples, 0 failures; `spec/system/wishlist_prices_spec.rb`,
  `wishlist_spec.rb`, `market_price_spec.rb` and `design_system_wish_list_spec.rb`, 61 examples, 0 failures.
- The full `bin/ci` runs in the pre-push hook on the pushed commit, and the image and upgrade checks run in CI; their
  figures are recorded in the pull request body.

## Not done

- No browser check against a real catalog's card images.

## Distillation

2026-12-24: the current rules are in [collection and lots](../../architecture/collection-and-lots.md) (the wish list's
market price, tag, note and price sort), [prices](../../architecture/prices.md) (the wish list as a caller of the reader) and
[catalog core](../../architecture/catalog-core.md) (the vocabulary's `finishes_by_entry`), each with its Distillation log row.
The design system's documents were changed with the code. The specs index reads Frozen, plan retirement owed.
