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

- The setting row says in one sentence what the current state means ("Sign-up is open: anyone who can reach this instance can create an account.") and offers the one button that changes it.
- Below 640px the page head's actions are hidden by the export, so `c-admin__add` shows the same action under the head; it is hidden on wide screens, so the action appears once per width.
- Email, role and household are `is-opt` columns, and members is one in the Households table; on phones they drop and reappear in the `c-table__sub` line under the name. The users table (`c-admin__users`) keeps that layout up to 899px of container, where its five columns would break a word in the middle.
- A cell of these tables wraps, so a 100-character name with no space doesn't widen the page; a count, the role and the "…" cell don't.
- Copies are exact, right-aligned mono numbers.
- The row menu offers "Edit" and, except on your own row, "Delete…", which leads to a `ConfirmPage`.
- **Households (spec 113, spec 131).** "Member" is the households' word for a role (README, Households), so a user without the admin flag reads "User" here, never "Member". A user alone in their household is marked "· only member". The Households table shows a household collection's copy count and nothing else of it: no place, deck, wish or card, and no link into it.
- A delete confirmation for a household's only member adds "<name> is the only member of <household>, so the household is deleted too." before "It can't be undone." (`ConfirmPage`).
