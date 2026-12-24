# Households mock-ups

**Ruled by the maintainer on 2026-12-24: all seven choices as recommended.** The [spec](../spec.md) records the rulings.

Static pages over the app's real stylesheets, shot in headless Firefox. The HTML beside this file opens straight in a browser. Names are samples.

| Sheet | What it shows |
| --- | --- |
| [1-switch-options-phone.png](1-switch-options-phone.png) | The collection switch, options A, B and C, at 390px, in the household's collection and in your own |
| [1-switch-options-wide.png](1-switch-options-wide.png) | The same at 1280px |
| [1-switch-option-b-overflow-700.png](1-switch-option-b-overflow-700.png) | Option B with the six-link header at 700px: the account menu is pushed off the bar |
| [1-switch-option-a-dark.png](1-switch-option-a-dark.png) | Option A in dark |
| [2-household-page-phone.png](2-household-page-phone.png) | The household page as a manager, a member and a household of one, and the confirmations and refusals |
| [2-household-page-wide.png](2-household-page-wide.png) | The manager's page at 1280px |
| [3-transfer.png](3-transfer.png) | Moving copies (options A and B), the result line, bulk mode, and moving a deck |

## The choices

Each recommendation, marked (recommended), is the ruling.

1. **The switch and how a page says which collection it shows.**
   - A (recommended): a bar under the header with a two-way control, "My collection" and "Household collection", tinted in the household's. The same at every width, on every page that reads or writes a collection, and it says which one is shown where it is changed.
   - B: a menu button in the header ("Mine" or "Household"). With the six-link header (Wishlist) it overflows by 112px at 640px and by 105px at 795px, so the header would need a second rule or a second row.
   - C: a line in the account menu and in More; only the page title says which collection is shown. Least room, easiest to miss before a write.
2. **The two collections' names.** "My collection" and "Household collection" (recommended), never "shared collection" in the app. Or "Shared collection". Or the household's name ("Ada's household collection"), which is long on a phone.
3. **Where a household of one starts.** It shows no switch, no label and no household name anywhere. But someone must create the first code and someone must enter one. A "Household" item in the account menu and in More for everyone, whose page offers only the two (recommended). Or no item: then a code is entered from a link given with it.
4. **Managers.** Several allowed: "Make manager" and "Stop being a manager" (recommended). Or exactly one, with one "Hand over" action. #383 leaves this open, and the page's words depend on it.
5. **Moving between collections.** A separate "Move to household collection…" (or "Move to my collection…") action and page whose picker lists only the destination's places (recommended). Or a collection choice inside Move copies, which needs a second button without script.
6. **When a household falls back to one member and the household collection still holds copies.** The switch and the labels stay until it is empty (recommended), so the copies can be reached. Or they go, and the copies are out of reach until someone joins.
7. **The word "Member" on the admin users page.** It means a user without the admin flag today, and households use it for a role. When #389 adds households to that page, the admin page says "User" (recommended). Or both keep "Member".
