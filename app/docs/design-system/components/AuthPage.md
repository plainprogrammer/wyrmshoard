# AuthPage

The sign-in, sign-up, password reset and address confirmation pages: the brand-only header, a heading and one `Form`, centred in a narrow column.

**Markup** — the page renders the brand-only `AppHeader` (logo, no navigation, no tab bar) and puts `c-auth` on `c-main`; the consumer provides the heading, an optional explanatory paragraph and the form.

```html
<header class="c-appbar" id="appbar">
  <span class="c-appbar__brand">…wordmark and mark, alt="Wyrm's Hoard"…</span>
</header>
<main class="c-main c-auth">
  <h1 class="c-pagehead__title">Sign in</h1>
  <form class="c-form" action="/session" method="post">
    <div class="c-field">
      <label class="c-field__label" for="email_address">Email</label>
      <label class="c-input"><input type="email" autocomplete="username" required id="email_address" name="email_address"></label>
    </div>
    <div class="c-field">
      <label class="c-field__label" for="password">Password</label>
      <label class="c-input"><input type="password" autocomplete="current-password" required id="password" name="password"></label>
    </div>
    <div class="c-form__actions"><input type="submit" class="c-btn c-btn--primary" value="Sign in"></div>
  </form>
</main>
```

**Closed state** — when sign-up is closed, the sign-up page keeps its heading and replaces the form with the reason and a way out:

```html
<main class="c-main c-auth">
  <h1 class="c-pagehead__title">Sign up</h1>
  <p>Sign-up is closed on this instance. Ask the person who runs it for an account.</p>
  <p><a class="c-btn c-btn--secondary" href="/session/new">Sign in</a></p>
</main>
```

- The column is at most 480px wide and centred; its parts are spaced with `space-6`.
- The card sets its own paragraphs (the explanatory text and the closed-state reason) at 15px/22px, and only those: the rule is `.c-auth > p`, direct children of `c-auth`. Hints and errors inside the form stay at `Form`'s caption size (12px/16px); a descendant `.c-auth p` once resized them to 15px (#188, `spec/system/auth_field_text_spec.rb`). Put new auth-card text as a direct child, or give it its own class.
- The header shows only the brand: nothing else is reachable before signing in, except the open catalog's pages when the instance's operator has opened them to visitors (see `VisitorHeader`). The brand stays unlinked even then, so a visitor who opens sign-in from the catalog goes back with the browser (accepted, spec 023). Its logo images carry `alt="Wyrm's Hoard"`, since there is no link text.
- Below 640px the page has no tab bar, so the shell is marked `c-shell--untabbed` and keeps no clearance for one (see `VisitorHeader`).
- The first-run page is titled "Set up Wyrm's Hoard" and says in one sentence that this account becomes the instance's admin; its button says "Create admin account".
- Use the right `autocomplete` values (`username`, `current-password`, `new-password`) so password managers work.
- A failed sign-in says so in the status region without saying which of email or password was wrong.

**Password reset** (spec 126) is two pages of this pattern, offered only where the instance can send mail and knows its address. The sign-in page then has one more direct child of `c-auth`, under the form:

```html
<p><a class="c-btn c-btn--secondary" href="/password_reset/new">Forgot your password?</a></p>
```

The request page has the heading "Reset your password", the paragraph "Enter the email address you sign in with. If an account uses it, a link to set a new password is sent there.", one "Email" field (`autocomplete="username"`) and "Send reset link".

The set-password page has the heading "Set a new password", the paragraph "This signs you out on every device." and a form with the link field, "Password" with "At least 12 characters.", "Confirm password" and "Set new password". After a dead link it shows "Ask for a new link" above the form:

```html
<p><a class="c-btn c-btn--secondary" href="/password_reset/new">Ask for a new link</a></p>
<form class="c-form" action="/password_reset" method="post">
  <div data-controller="reset-link" data-reset-link-target="field" data-action="hashchange@window->reset-link#retake">
    <div class="c-field">
      <label class="c-field__label" for="token">Reset link</label>
      <label class="c-input"><input type="text" autocomplete="off" autocapitalize="none" spellcheck="false" data-reset-link-target="input" id="token" name="token"></label>
      <p class="c-field__hint">Paste the whole link from the email.</p>
    </div>
  </div>
  …
</form>
```

**The link field** is for the token a reset link carries after its `#`, which a browser never sends to a server. The `reset-link` controller moves it into the input, takes it out of the address bar and hides the field; a second link opened in the same tab replaces the token. The field shows whenever it is empty (no script, or no token in the address), so the person can paste the link.

- The server never sends the field `hidden`: without scripting it is the way in.
- `hidden` goes on the wrapper, which has no class of its own, because `.c-field`'s `display` would beat it.
- The page asks Turbo to replace, not morph, on a refresh (`turbo-refresh-method`): a morphed 422 showed the field again, because `reset-link` doesn't connect a second time.
- Both pages ask Turbo to keep no snapshot, and load nothing from another origin.
- "Forgot your password?" and "Ask for a new link" are secondary buttons: a bare link showed in the browser's own blue.

**Confirming an address** (spec 175), hosted mode only, is two more pages of this pattern. While it is on, a failed sign-in adds two direct children of `c-auth` under the form, the same whatever refused it:

```html
<p>If you just signed up, open the link we sent you first.</p>
<p><a class="c-btn c-btn--secondary" href="/email_confirmation">Send the link again</a></p>
```

"Check your email" has the paragraphs "If that address can be used, we've sent a message to it. Open the link in it to finish. It works for 24 hours." and "Nothing arrived? Enter your email to send it again.", one "Email" field (`autocomplete="username"`) and "Send again". Where mail can't be sent it has one paragraph, "This instance can't send mail right now. Try again later.", and no form.

"Confirm your email" has the paragraph "Enter the password you signed up with.", the link field labelled "Confirmation link" (the reset page's `reset-link` wrapper, with the same rules), "Password" (`autocomplete="current-password"`) and "Confirm email". A wrong password keeps the form and offers "Forgot your password?" where reset is offered; a dead link offers "Sign in" and "Send it again" as secondary buttons. Like the set-password page it asks Turbo to keep no snapshot and to replace, not morph, on a refresh.
