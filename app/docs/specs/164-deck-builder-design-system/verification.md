# Verification: spec 164, Design System: the Deck Builder

## Where each criterion is checked

| Criteria | How |
|---|---|
| AC-1.1 to AC-1.4 | Reading, quoted below |
| AC-2 to AC-7 | `spec/system/design_system_deck_builder_spec.rb`, in headless Firefox |
| AC-8.1 | The screenshots listed below |
| AC-8.2 | The throwaway run's figures below |
| AC-8.3 | `spec/design_system_files_spec.rb`, "the deck builder blocks (spec 164)" |
| AC-8.4 | A search, below |

## AC-1: the design system's README, read

- AC-1.1, "Build mode (spec 164)" under the Decks section: "**Build mode:** a mode of the deck page in which a deck is changed, entered with "Build" and left with "Done". The reading deck page is unchanged." "**Buttons take every action.** Every card has a visible "Cut" and move button, and nothing needs a gesture or a hover. A swipe only browses, and always has Previous and Next buttons beside it."
- AC-1.2, same section: build mode, "**Cut:**", "**Cuts place:** where cut copies go, named on screen ("Cuts go to …")", "**Planned:** … A planned card is never counted as owned.", "**"To pull":**", "**"To get":**", "**Pull list:**".
- AC-1.3, the Charts rule: "In a deck's curve the hatched part is every slot not held, proxies and planned cards together, and the split is given in text (spec 164)."
- AC-1.4, Households: ""Add my copy" reads "Add a household copy"; "My free copies" reads "Free household copies"; "Free in your collection" reads "Free in the household collection"; "Your 1 copy is in …" reads "The household owns 1; it is in …"; "You own none." reads "The household owns none."; "where your free copies are" reads "where the household's free copies are"; and every last-action line names the collection."

## AC-8.4: no view, helper or script uses a new class

Every name in `DeckBuilderMarkup::CLASSES` (112) searched as a whole class name in `app/views`, `app/helpers` and `app/javascript` (246 files): no hit.

## AC-8.2: no preview scrolls sideways at 360px

A throwaway browser run (not committed) opened every preview at 360, 390 and 1280px in both themes, 66 measurements: `scrollWidth` never passed `clientWidth`. At 360px:

| Preview | Viewport | scrollWidth, light | scrollWidth, dark | Smallest control, px |
|---|---|---|---|---|
| PlanTags | 360 | 360 | 360 | no control |
| BuildMode | 360 | 360 | 360 | 44 |
| BuildModePhone | 360 | 360 | 360 | 44 |
| BuildCards | 360 | 360 | 360 | 44 |
| BuildCardsPhone | 360 | 360 | 360 | 44 |
| OneCard | 360 | 360 | 360 | 44 |
| OneCardPhone | 360 | 360 | 360 | 44 |
| AddCards | 360 | 360 | 360 | 44 |
| AddCardsPhone | 360 | 360 | 360 | 44 |
| PullList | 360 | 360 | 360 | 44 |
| PullListPhone | 360 | 360 | 360 | 44 |

## AC-8.1: screenshots

In `screenshots/`, each preview at 390 and 1280px, light and dark (`<Preview>-<width>-<theme>.png`): PlanTags, BuildMode, BuildModePhone, BuildCards, BuildCardsPhone, OneCard, OneCardPhone, AddCards, AddCardsPhone, PullList, PullListPhone. `tags-side-by-side.png` shows Proxy, To pull, To get and Borrowed together in both themes.

The previews show the rows unfocused and the card row of One card as it is served, without the swipe.

## Departures from the mock-ups

Each is the spec's choice, for the maintainer's eye:

- The view switch is the existing `ViewSwitch`, its pressed choice filled, not tinted.
- The small curve has a count over each column and a caption naming its two fills.
- The Add cards page on a phone has no "Done": the way out is the back arrow.
- One card does not swipe until #352's script turns it on.
- The Undo line is in the foot bar, also when Add cards is a panel.

## What was built that the plan did not say

- The focus scroll margins are larger than planned: Firefox leaves a control where it is while part of it shows inside them. Card-name links take more at the top.
- From 992px only the count block is sticky; the panel scrolls with the page. A panel stuck whole kept its "Pull list" link below a 700px screen. So the mana curve scrolls out of view over long columns.
- Under 640px wide and under 360px high, the cuts line gives way while the bar holds a last action and One card's buttons (decision 5), so "Change" and "Add cards" are off screen there until the last action goes.
- One card's size allows 568px around the card on a phone, so the card at 390 × 844 is 198px wide.
- While a result's menu is open under 640px, the Add cards section makes room below for the list, so the page can shift when the menu closes.
- Under 640px the pull list's line naming the deck is not displayed: the back arrow, named for the deck, is the way back, and a link nobody sees would take focus. From 640px the deck's name is the link.
- With Add cards open from 992px there are no zone tabs, with `c-build--one` too, so the zone on screen cannot be switched there. #353 has to settle it.

## Test runs

On the merged tree (`main` at `0be5b470`):

- `bin/rspec spec/design_system_files_spec.rb spec/system/design_system_*_spec.rb`: 347 examples, 0 failures.
- `bin/ci checks`: passed.
- The full `bin/ci` runs in the pre-push hook on the coordinator's slot, and again on GitHub.

## Implementation review

**SPEC-ALIGNED after the one fix pass** (read-only Opus, `fd8ace0a..1eb87a3e`). The review's own verdict on that commit was NOT SPEC-ALIGNED: 0 blocking, 1 major, 11 minor, 5 nits, "fix M1 and it is aligned". All were fixed in `ca6940a4`; there was no second review.

| Finding | Fix |
|---|---|
| M1: no way into Add cards between a 640px viewport and the 992px container, against decision 22 | The zone's add field shows from 640px, with examples at 360, 640 and 1071 |
| m1: Add cards with the `--one` or `--bare` modifier put tabs and the pull line in the head's row | Hidden and ordered in the adding layout, with examples |
| m2: a swipe could stop on the empty place at an end | Not displayed while swiping, with examples at both ends |
| m3, m11: `OneCard` left part of #352's script out; the mini curve's borrowed form was not given | Documents |
| m4: the panel curve's text alternative did not read the values | One builder for both labels; previews updated |
| m5: the tags' text colour was not asserted | Asserted (it passed at once, so it was not watched failing) |
| m6: the phone clearances ignored the safe-area inset | Added; only a stylesheet guard proves it, headless Firefox has no inset |
| m7: the focus margins missed `select` and `textarea` | Added, with an example |
| m8: no way from the pull list to its deck from 640px | The deck's name is a link there |
| m9: the switch's pressed fill stopped short on a wide screen | The row centres it, with examples |
| m10: template whitespace defeats `:empty` on the status region | `:not(:has(*))`, with an example |
| n1 to n4: a wrong decision number, dead CSS, sample figures that disagreed, two buttons named only "Change" | Fixed |
| n5: this file was not yet committed | Committed |

The same pass fixed two failures from a test run: four helpers without a comment, and a focus walk that failed about once in 25 runs. The cause of the second was the test: from 640px no tab bar follows the footer, so Tab left the frame and the walk back ran in a page without focus. The walk now stops on the footer's last link and fails any step taken without focus.

## Not verified

- Nothing was tried on a real phone or in a browser other than headless Firefox.
- Focus is not promised under 320px of height.
- On a real app page the browser's 8px body margin stays outside One card's row.

## Distillation

2026-12-26. No area doc under `docs/architecture/` covers the design system, so none was written. The feature's rules and words are in the [design system](../../design-system/README.md) and its component documents, which this branch wrote; the specs index marks the spec Frozen there, and its plan's retirement is owed after the merge.
