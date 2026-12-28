# AdminUsers

The admin's users list: the sign-up setting, an "Add a user" action, a table of users with each one's household and copies, and a table of the households that have a household collection.

**Markup** — a `c-pagehead` with the count and the primary action, a phone-only copy of that action (`c-admin__add`), the `c-admin__signup` setting row, then a `c-table c-admin__table` inside `.c-collection` (see `CollectionTable` and `TableActions`), then, when a household has a household collection, a `c-section c-admin__households` with a second one.

```html
<div class="c-pagehead">
  <div><h1 class="c-pagehead__title">Users and sign-up</h1><p class="c-pagehead__stats">2 users</p></div>
  <div class="c-pagehead__actions"><a class="c-btn c-btn--primary" href="/admin/users/new">Add a user</a></div>
</div>
<p><a class="c-btn c-btn--secondary c-admin__add" href="/admin/users/new">Add a user</a></p>

<section class="c-admin__signup">
  <p>Sign-up is closed: only you can add users.</p>
  <form class="button_to" method="post" action="/admin/sign_up_setting">…<button class="c-btn c-btn--secondary" type="submit">Open sign-up</button>…</form>
</section>

<div class="c-collection">
  <table class="c-table c-admin__table c-admin__users">
    <thead><tr><th>Name</th><th class="is-opt">Email</th><th class="is-opt">Role</th><th class="is-opt">Household</th><th class="is-num">Copies</th><th><span class="c-sr">Actions</span></th></tr></thead>
    <tbody>
      <tr>
        <td><div>Sam<span class="c-table__sub">sam@example.com · Admin · Sam's household · only member</span></div></td>
        <td class="is-opt is-data">sam@example.com</td>
        <td class="is-opt c-admin__role">Admin</td>
        <td class="is-opt">Sam's household <span class="is-muted">· only member</span></td>
        <td class="is-num">1,204</td>
        <td class="c-table__actions">…"…" menu: Edit, Delete…</td>
      </tr>
    </tbody>
  </table>
</div>

<section class="c-section c-admin__households">
  <div class="c-section__head"><h2 class="c-section__title">Households</h2></div>
  <div class="c-collection">
    <table class="c-table c-admin__table">
      <thead><tr><th>Household</th><th class="is-opt">Members</th><th class="is-num">Household copies</th></tr></thead>
      <tbody>
        <tr>
          <td><div>Ada's household<span class="c-table__sub">Ada and Noor</span></div></td>
          <td class="is-opt">Ada and Noor</td>
          <td class="is-num">240</td>
        </tr>
      </tbody>
    </table>
  </div>
</section>
```

- The setting row says in one sentence what the current state means ("Sign-up is open: anyone who can reach this instance can create an account.") and offers the one button that changes it. In hosted mode, open sign-up on an instance that can't send mail reads "Sign-up is open, but no one can sign up until this instance can send mail." (spec 175), and a user still waiting to confirm their address ends their line, and their Email cell, with "· Unconfirmed".
- Below 640px the page head's actions are hidden by the export, so `c-admin__add` shows the same action under the head; it is hidden on wide screens, so the action appears once per width.
- Email, role and household are `is-opt` columns, and members is one in the Households table; on phones they drop and reappear in the `c-table__sub` line under the name. The users table (`c-admin__users`) keeps that layout up to 899px of container, where its five columns would break a word in the middle.
- A cell of these tables wraps, so a 100-character name with no space doesn't widen the page; a count, the role and the "…" cell don't.
- Copies are exact, right-aligned mono numbers.
- The row menu offers "Edit", in hosted mode "Change plan…" (every row, your own included), and, except on your own row, "Delete…", which leads to a `ConfirmPage`.
- **Plans (spec 162), hosted mode only.** The users table takes the modifier `c-admin__users--plans` and gains a "Plan" column after "Household" (`is-opt`) with the household's plan by name, or "Unknown" for a stored key the running version doesn't know; the line under the name ends "· <name> plan" or "· Unknown plan". With the column the table keeps its narrow layout up to 959px of container. With hosted mode off the page has none of it. "Change plan…" leads to the plan page, below.
- **Households (spec 113, spec 131).** "Member" is the households' word for a role (README, Households), so a user without the admin flag reads "User" here, never "Member". A user alone in their household is marked "· only member". The Households table shows a household collection's copy count and nothing else of it: no place, deck, wish or card, and no link into it.
- A delete confirmation for a household's only member adds "<name> is the only member of <household>, so the household is deleted too." before "It can't be undone." (`ConfirmPage`).

**The plan page (spec 162), hosted mode only** — `main.c-main.c-page.c-household`: a `c-pagehead` with "Change plan" and the household's name and members, then a `c-form` with one choice of plan as radios (`c-choices c-pick`), "Save" and "Cancel".

```html
<div class="c-pagehead">
  <div>
    <h1 class="c-pagehead__title">Change plan</h1>
    <p class="c-pagehead__stats">Ada's household · Ada, Sam and Noor</p>
  </div>
</div>
<form class="c-form" action="/admin/users/2/plan" method="post">
  …<input type="hidden" name="household_stamp" value="…">
  <fieldset class="c-choices c-pick">
    <legend class="c-field__label">Plan</legend>
    <label class="c-check"><input type="radio" name="plan_key" value="free" required checked><span>Free <span class="is-muted">· 1 member, 500 different catalog entries</span></span></label>
    <label class="c-check"><input type="radio" name="plan_key" value="family" required><span>Family <span class="is-muted">· up to 6 members, unlimited catalog entries</span></span></label>
  </fieldset>
  <div class="c-form__actions">
    <input type="submit" value="Save" class="c-btn c-btn--primary">
    <a class="c-btn c-btn--secondary" href="/admin/users">Cancel</a>
  </div>
</form>
```

- One radio per plan of the registry, in its order, with the household's plan chosen. A label says the name and, muted, the member limit and the entry limit; no price and no AI quota. The name and the limits sit in one `span` and wrap as one sentence, and a radio row is at least 44px on a touch screen.
- A stored key the registry lacks leaves no plan chosen, with "The stored plan isn't one this version knows, so this household has no limits." above the choice.
- A save with no plan, or one the registry lacks, shows "Choose a plan." under the radios (`c-field--invalid`, wired by `aria-describedby`). A save for a household the user has since left changes nothing and says "That household changed after the page was opened, so nothing was changed."
- The page shows the household's name, its members' names and the plans, and nothing a collection holds.

