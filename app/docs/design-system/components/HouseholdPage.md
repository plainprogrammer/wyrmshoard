# HouseholdPage

The household page: who is in the household, the invitation code, joining and leaving, with its confirmations, refusals and result lines. Drawn by spec 113; the parts marked #381 below are live since spec 120, those marked #382 since spec 122 and those marked #384 since spec 123, and the rest are drawn only. Every name, date and code in this document is a sample (Ada, Sam, Noor; 31 December 2026), and the URLs in the markup and the previews are not contracts. The words are spec 113's and, for what specs 120 and 123 built, theirs; the names of things are the README's Households section.

The page is reached from the account menu and from More as "Household", never from the main navigation, and it carries no collection bar (`CollectionSwitch`); its forms, Rename and its confirmations carry no drawn-for kind. Its `main` carries `c-household`, and so does the `main` of the Rename page and of the household's confirmations and refusals: their headings and sentences hold names of up to 100 characters. Its sections are `c-section` with `c-section__title`.

**Which issue builds which part**

| Part | Issue |
|---|---|
| The "Household" item, the page and its member list, the household of one | #381 |
| The invitation code (create, expiry, withdraw), joining, its confirmation, the two code errors | #381 |
| State 2, the refusal over a household collection that isn't empty, and every count of the household collection | #384 (live, spec 123) |
| Leave, "Remove from household", their confirmations, the refusal to the only manager, the removed member's alert | #382 (live, spec 122) |
| "Make manager", "Stop being a manager", their confirmations | #383 |
| Rename | [#555](https://github.com/plainprogrammer/wyrmshoard/issues/555) (spec 120 ruling P5) |

**Named or not** (spec 123 decision 10, AC-6.1). The page is named, with the household's name, the stats line and Members, when the household has two or more members or households show (`CollectionSwitch`, When households show); else it is state 1. The stats line counts the household collection's copies, "0 copies" included; a household with no collection, which only a household that has never had a second member can be, shows the count of members alone.

## The four states

**1. A household of one, households not showing** (`CollectionSwitch`, When households show). The page is titled "Household" and offers only creating an invitation code and entering one. No household name, role or member list shows.

```html
<main class="c-main c-page c-household">
  <div class="c-pagehead"><div><h1 class="c-pagehead__title">Household</h1></div></div>
  <p>Your collection is private. In a household, each person keeps one, and everyone shares one more.</p>
  <section class="c-section">
    <h2 class="c-section__title">Invite someone</h2>
    <p>Create a code and pass it on yourself.</p>
    <form class="button_to" method="post" action="#"><button class="c-btn c-btn--secondary" type="submit">Create an invitation code</button></form>
  </section>
  <section class="c-section">
    <h2 class="c-section__title">Join a household</h2>
    <form class="c-form" action="#" method="post" data-turbo="false">
      <div class="c-field">
        <label class="c-field__label" for="invitation_code">Invitation code</label>
        <label class="c-input"><input type="text" id="invitation_code" name="invitation_code" autocomplete="off" autocapitalize="characters" autocorrect="off" spellcheck="false"></label>
      </div>
      <div class="c-form__actions"><button class="c-btn c-btn--primary" type="submit">Join</button></div>
    </form>
  </section>
</main>
```

Once a code exists, "Invite someone" shows the code in `c-code`, its expiry and "Withdraw code"; there is still no household name, and "Create a code and pass it on yourself." goes with the button. The code is eight symbols of `0123456789ABCDEFGHJKMNPQRSTVWXYZ` (no I, L, O or U), shown as two groups of four. It works once and lasts 7 days, and the line under it says so with its end in UTC (spec 120 decisions 1 to 3, 12).

```html
<section class="c-section">
  <h2 class="c-section__title">Invite someone</h2>
  <p class="c-code">K7QM-4TXB</p>
  <p class="c-list__meta">Works once, until 31 December 2026 at 14:05 UTC.</p>
  <form class="button_to" method="post" action="#"><button class="c-btn c-btn--secondary" type="submit">Withdraw code</button></form>
</section>
```

**2. One member, households showing** (the household collection holds something, or the reader works in it; #384). The title is the household's name. The stats line, "1 member · 312 copies in the household collection", and, for a manager once #555 builds it, "Rename"; Members with its one row and no menu; Invitation code; "Join a household", which leads to the refusal below. There is no Leave section.

**3. Two or more members, a manager.** The title is the household's name, which wraps.

```html
<main class="c-main c-page c-household">
  <div class="c-pagehead">
    <div>
      <h1 class="c-pagehead__title">Ada's household</h1>
      <p class="c-pagehead__stats">3 members · 312 copies in the household collection</p>
    </div>
  </div>
  <p><a class="c-btn c-btn--secondary c-btn--sm" href="#">Rename</a></p>
  <section class="c-section">
    <h2 class="c-section__title">Members</h2>
    <ul class="c-list c-members">
      <li>
        <div class="c-members__who">
          <span class="c-members__name">Ada <span class="c-list__meta">(you)</span></span>
          <span class="c-members__meta"><span class="c-tag">Manager</span> <span class="c-list__meta">joined 12 December 2026</span></span>
        </div>
      </li>
      <li>
        <div class="c-members__who">
          <span class="c-members__name">Sam</span>
          <span class="c-members__meta"><span class="c-tag">Member</span> <span class="c-list__meta">joined 12 December 2026</span></span>
        </div>
        <details class="c-menu" data-controller="menu">
          <summary class="c-btn c-btn--ghost c-btn--sm c-btn--icon" aria-label="Actions for Sam"><svg …three dots…></svg></summary>
          <div class="c-menu__list"><a class="c-menu__item" href="#">Make manager</a><div class="c-menu__sep"></div><a class="c-menu__item c-menu__item--danger" href="#">Remove from household</a></div>
        </details>
      </li>
      <li>
        <div class="c-members__who">
          <span class="c-members__name">Noor</span>
          <span class="c-members__meta"><span class="c-tag">Manager</span> <span class="c-list__meta">joined 12 December 2026</span></span>
        </div>
      </li>
    </ul>
  </section>
  <section class="c-section">
    <h2 class="c-section__title">Invitation code</h2>
    <form class="button_to" method="post" action="#"><button class="c-btn c-btn--secondary" type="submit">Create an invitation code</button></form>
  </section>
  <section class="c-section">
    <h2 class="c-section__title">Leave</h2>
    <p>You keep your own collection.</p>
    <p><a class="c-btn c-btn--secondary" href="#">Leave household</a></p>
  </section>
</main>
```

With a code, the Invitation code section holds the code, its expiry and "Withdraw code" (as in state 1) in place of "Create an invitation code".

**Who sees the Leave section** (spec 122 decision 6, ruling P2). It is the page's last section, for every plain member, and for a manager only when the household has another manager. The only manager of a household with others sees none; the sample above, and its previews, draw it for Ada beside a second manager, Noor, whose row has no menu. A household of one has neither it nor a row menu.

**4. Two or more members, a plain member.** State 3 without "Rename", the row menus and the Invitation code section.

**Until the later issues build them,** states 2 to 4 have no "Rename" (spec 120 decision 11), and a manager's row menu holds "Remove from household" alone, on each plain member's row.

**Only a person who is alone can join** (spec 120 decision 8). A page of a household with other members has no code field. A code sent anyway, by someone who gained a member meanwhile, brings them back to the page with the alert "Nothing was changed. You're already in a household with other members.", and the code is not used up.

## Member rows and roles

- A row is the name, "(you)" on your own, the role's `c-tag` ("Manager" or "Member"), a muted "joined 12 December 2026" and, for a manager, a menu. The join date tells apart two members with one name.
- No email address is on any household page.
- A household may have several managers. A manager's menu on a plain member holds "Make manager" (#383) and "Remove from household"; another manager's row offers no removal, since a manager goes only by their own act (spec 122 decision 3, ruling P1), and a manager is never demoted by someone else; on their own row, "Stop being a manager" (#383) when another manager exists. A row with nothing to offer has no menu.

```html
<div class="c-menu__list"><a class="c-menu__item" href="#">Stop being a manager</a></div>
<div class="c-menu__list"><a class="c-menu__item c-menu__item--danger" href="#">Remove from household</a></div>
```

## Rename

A one-field `Form` in the lot form's shape. The spec gives the link's word, "Rename", and the two errors, "Enter a name." and "A name can be at most 100 characters.". The heading, label and buttons below are a sample after the deck's Rename page; the issue that builds it settles them.

```html
<main class="c-main c-page c-household">
  <div class="c-pagehead"><div><h1 class="c-pagehead__title">Rename</h1><p class="c-pagehead__stats">Ada's household</p></div></div>
  <form class="c-form" action="#" method="post">
    <div class="c-field c-field--invalid">
      <label class="c-field__label" for="household_name">Name</label>
      <label class="c-input"><input type="text" id="household_name" name="household[name]" value="" autocomplete="off" aria-describedby="household_name-error"></label>
      <p class="c-field__error" id="household_name-error">Enter a name.</p>
    </div>
    <div class="c-form__actions"><button class="c-btn c-btn--primary" type="submit">Save</button><a class="c-btn c-btn--secondary" href="#">Cancel</a></div>
  </form>
</main>
```

## The invitation code and its errors

A code is shown as `XXXX-XXXX` (state 1). `c-code` is large, spaced and in the mono face, and holds up to 32 characters, breaking inside the word. What is entered is read forgivingly: case, spaces, hyphens and dashes don't matter, `O` reads as `0`, and `I` and `L` as `1`. The field's parameter is `invitation_code`, and its form is a full-page submit (spec 120 decisions 1, 5, 7).

The two errors go under the code field, as any `Form` error does:

| Error | When |
|---|---|
| "That code isn't valid. Ask for a new one." | The code is blank, not eight symbols, unknown, expired, withdrawn or already used; all read the same |
| "That code is for your own household." | The code is the reader's own household's; it still works |

Trying many codes is refused: past the limit the page shows the alert "Too many attempts. Try again in a few minutes." (spec 120 decision 10).

```html
<div class="c-field c-field--invalid">
  <label class="c-field__label" for="invitation_code">Invitation code</label>
  <label class="c-input"><input type="text" id="invitation_code" name="invitation_code" value="K7QM-4TXB" autocomplete="off" autocapitalize="characters" autocorrect="off" spellcheck="false" aria-describedby="invitation_code-error"></label>
  <p class="c-field__error" id="invitation_code-error">That code isn't valid. Ask for a new one.</p>
</div>
```

## Confirmations and refusals

Each is a `ConfirmPage` under `c-household`. Leave and Remove are destructive and take `c-btn--danger`; the others change who may do what and destroy nothing, and take the primary button.

| Confirmation | Heading | Sentence | Buttons |
|---|---|---|---|
| Leave | Leave Ada's household? | You keep your own collection, 1,204 copies. You will no longer see or change the household collection, 312 copies, which stays with the household. | Leave household (danger), Cancel |
| Remove | Remove Sam from Ada's household? | Sam keeps their own collection. Sam will no longer see or change the household collection, and nothing in it changes. Sam joined 12 December 2026. | Remove Sam (danger), Cancel |
| Make manager | Make Sam a manager? | A manager can create invitation codes, remove members, make other members managers and rename the household. You stay a manager. | Make Sam a manager, Cancel |
| Stop being a manager | Stop being a manager? | You stay in the household as a member. The other managers can still manage it. | Stop being a manager, Cancel |
| Join | Join Ada's household? | Your collection comes with you and stays private. You will see and change the household collection with its members. | Join household, Cancel |

Leave and Remove are live (spec 122 decision 5; their household-collection sentences since spec 123 decision 15): each is a detail page whose back arrow goes to the household page, titled "Leave household · Wyrm's Hoard" and "Remove Sam · Wyrm's Hoard". Each count in the Leave sentence is left out at zero: "You keep your own collection. You will no longer see or change the household collection, which stays with the household."

The Join confirmation shows the household's name and nothing else of it. No page shown to one person states a figure or a name from another member's own collection: counts are of the household collection or of the reader's own.

```html
<main class="c-main c-page c-household">
  <section class="c-confirm">
    <h1 class="c-pagehead__title">Remove Sam from Ada's household?</h1>
    <p>Sam keeps their own collection. Sam will no longer see or change the household collection, and nothing in it changes. Sam joined 12 December 2026.</p>
    <div class="c-form__actions">
      <form class="button_to" method="post" action="#"><input type="hidden" name="_method" value="delete"><button class="c-btn c-btn--danger" type="submit">Remove Sam</button></form>
      <a class="c-btn c-btn--secondary" href="#">Cancel</a>
    </div>
  </section>
</main>
```

The other confirmations take the same section with `c-btn--primary` on the button that goes ahead, where nothing is destroyed. Only Leave and Remove carry `_method=delete`; Join's form carries the entered code in a hidden field named `invitation_code`. A button that holds a name wraps and grows (`c-household`). Join is live: it is a detail page whose back arrow goes to the household page, and it is not kept in Turbo's cache, as the household page isn't (spec 120 decisions 5, 7).

The admin's user removal page takes the same shape when a user is the only manager of a household with others: "Ada can't be deleted yet", "Ada is the only manager of a household with Sam and Noor, and a household needs a manager." and "Back to users" (spec 120 decision 14); and when a user is the only member of a household whose household collection holds something: the same heading and button, "Ada is the only member of a household whose household collection isn't empty." (spec 123 decision 11).

| Refusal | Heading | Sentence | Action |
|---|---|---|---|
| The only manager leaving | You're the only manager | Make another member a manager before you leave. | Back to the household |
| Joining while your household collection holds something | The household collection isn't empty | It still holds 312 copies, 2 decks, 1 place and 1 wish. Move or remove them before you join another household. | Show the household collection (a switch form), Back |

**The only manager's refusal** is live (spec 122 decision 4, ruling P2). Nothing links to it: it answers the leave page's address, and a leave request from the only manager is sent to it. #383 owes two things: it decides whether and when the only manager is shown a way to it, and it proves through the app, with its own "Make manager", the leaving of a manager beside another manager, which spec 122 built.

The second sentence lists only what the household collection holds. "Show the household collection" is a switch form (`CollectionSwitch`), so it posts the kind, and it lands on the collection. The join is refused before the code is read, so the code is not used (spec 123 decision 11):

```html
<main class="c-main c-page c-household">
  <section class="c-confirm">
    <h1 class="c-pagehead__title">The household collection isn't empty</h1>
    <p>It still holds 312 copies, 2 decks, 1 place and 1 wish. Move or remove them before you join another household.</p>
    <div class="c-form__actions">
      <form class="button_to" method="post" action="#"><input type="hidden" name="kind" value="shared"><button class="c-btn c-btn--primary" type="submit">Show the household collection</button></form>
      <a class="c-btn c-btn--secondary" href="#">Back</a>
    </div>
  </section>
</main>
```

## Result lines

Each is a `StatusMessage`.

| Result | Words |
|---|---|
| Code made, withdrawn | "Created an invitation code." / "Withdrew the invitation code." |
| Renamed, joined, left | "Renamed the household to Ada's place." / "You joined Ada's household." / "You left Ada's household." and, if you were in the household collection, "You're now in your collection." |
| Removed, roles | "Removed Sam from the household." / "Sam is now a manager." / "You're no longer a manager." |
| A removed member's next page, wherever they were (an alert) | "You're no longer in Ada's household." and, if they were in the household collection, "You're now in your collection." |

"You're now in your collection." follows only for a session that was working in the household collection (spec 123 decision 15): the leaver's own line carries it, and a removed member's session says it beside the alert, or alone on their other sessions, once a session. **The removed member's alert** (spec 122 decision 7) is said once, on the first page with a status line that the person is shown after the removal. A prefetched page neither shows it nor uses it up, and turns link prefetch off, so it can be the second page they open. It stands above the sentence and the page's own message and doesn't come back on Back (`StatusMessage`). Leaving sets no alert.

## Titles and header

The household page is titled "Household · Wyrm's Hoard" for a household of one and "Ada's household · Wyrm's Hoard" otherwise; Rename and each confirmation or refusal take their heading ("Leave household · Wyrm's Hoard" for a long one). None takes the " · Household" suffix, since none is in a collection. The header is the live header with no section current; Rename and the confirmations are detail pages whose back arrow goes to the household page.

## Contracts

- A household action names a member by a user id looked up in the signed-in user's household, so another household's id is a 404. No request names a household or a membership (`.claude/rules/multi-tenancy.md`), and the removal's two requests are the only ones that name a user (spec 122).
- Households and memberships are read through the user or the account, never through a collection's own records.
- The sample URLs are not contracts.

The previews are `previews/HouseholdPage.html` and `HouseholdPagePhone.html` (the same markup; open the phone file in a 390px frame): the page for a manager, then as captioned parts the menus, the other three states, Rename, the code errors, the five confirmations and the two refusals.
