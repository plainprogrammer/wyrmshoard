# 0037: A password is reset by a signed link that nothing stores, built from a configured address

## Status

Accepted (2026-12-24; the coordinator under the maintainer's delegation, at spec 126's Gate A). The setting's name,
the token in the fragment, its lifetime and the limits were ruled by the maintainer, 2026-12-25 (spec 126, P1 to P4).

**Date:** 2026-12-24
**Feature:** 126-reset-password-by-email

## Context

The app's first email lets a person who forgot their password set a new one ([#395](https://github.com/plainprogrammer/wyrmshoard/issues/395),
spec 126). The link in it is a way into an account without a password, and three things shape it:

- The link must name a host, and nothing tells the app its own address. `default_url_options` is `example.com`
  (spec 112 left it to this issue) and `config.hosts` is not set, so a request's `Host` header can be anything.
- The token must expire, work once and stop working when the password changes. Rails gives `User` such a token by
  default (15 minutes, bound to the password salt). What `generates_token_for` binds a token to is readable inside
  it.
- The image's web server, Thruster, writes each request's path and query string to the container's log (checked on
  0.1.29: `"query":"token=…"`), and the proxies in front (kamal-proxy, an operator's nginx or Caddy) usually log the
  same. Rails' parameter filtering reaches only Rails' own log.

## Decision

1. **The token is signed and stateless** (Rails' `generates_token_for`, replacing the default): signed with
   `SECRET_KEY_BASE`, expiring, and bound to a digest of the user's password salt and email address, so it dies with
   either and shows neither. No table.
2. **Links are built from an operator's setting, `WYRMS_HOARD_URL`,** never from a request.
3. **The token travels in the URL fragment,** which no browser sends to a server. The page moves it into the form; a
   person without scripting pastes the link.

Rejected:

- **A table of reset tokens:** it could cancel earlier links and count uses, at the price of tenant data to migrate,
  sweep, back up and cover in the export. The signed token already ends with the password, which is the use that
  matters.
- **The request's `Host` header** (the usual Rails default): an attacker asks for a victim's link with their own host
  in it, and the victim's click hands over the token.
- **An existing setting** (`WYRMS_HOARD_SMTP_DOMAIN`, the sender's domain, Kamal's `proxy.host`): the first two name
  the mail side, which is often another host, and the app never sees the third.
- **The token in the path or query,** filtered in Rails' log: simpler, and the page could say on open that a link had
  expired, but every log in front of Rails would hold a working link for its lifetime.

## Consequences

- Nothing new to back up, export or sweep. Rotating `SECRET_KEY_BASE` ends outstanding links.
- An earlier link keeps working until it expires or the password changes.
- An operator who wants the feature sets one more variable; without it the feature stays off.
- The fragment needs a small script for the smooth path, and a paste field for the rest. An expired link is found out
  on submit, not on open.
- A later email that carries a link (an invitation, a sign-up) has the address setting to build it from, and the same
  rule for any secret in it.
