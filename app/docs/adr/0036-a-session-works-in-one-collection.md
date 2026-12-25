# 0036: The household collection is an account with no user, and a session chooses which of its two it works in

## Status

Accepted (2026-12-24, at spec 123's Gate A, by the coordinator under the maintainer's delegation). Decision 5 follows spec 123 Q6, ruled by the maintainer, 2026-12-25.

**Date:** 2026-12-24
**Feature:** 123-household-shared-collection

## Context

[ADR 0030](0030-a-household-is-a-group-of-accounts.md) made a household a group of accounts and left two things to #384: the rules of the shared account, and whether `Current.account` may be something other than the signed-in user's own. Everything a collector owns is read and written through `Current.account` ([ADR 0017](0017-row-level-tenancy-one-user-per-account.md)), so whatever decides it decides what a request can see and change. The households design proposes that a session works in one collection at a time (decision 14), and spec 113 ruled that the choice is never a parameter naming an account.

A stale page is the danger: a form drawn in the private collection, sent after the session moved to the household's, would show a private card to the family.

## Options considered

**Where the choice lives**

- **A. A yes/no on the session, resolved against the membership on each request (chosen).** A person who is removed or moves household falls back to their own with nothing to clean up, and there is no stored or submitted account id to check. Cost: one query on a request that works in the household collection.
- **B. An account id on the session.** One query fewer, but a stored id goes stale when a membership changes, so every change of membership must clear it, and a missed one gives a former member the household's collection.
- **C. The address (`/household/collection/…`).** Visible and bookmarkable, but it doubles every route and link, and each would have to be checked against the membership. Spec 113 ruled the choice is the session's.
- **D. A cookie of its own.** Not tied to the session's end, and one more thing a client can set.

**Writes from a stale page**

- **A. Each write says which kind it was drawn for, and a mismatch writes nothing (chosen; spec 113 ruling Q4).**
- **B. The write follows the session.** Rejected by that ruling.

## Decision

1. The household collection is an `accounts` row of kind `shared` in the household, with no user; at most one per household. It is a tenant like any other: the same tables, the same `account_id`, the same 404 for everyone who doesn't resolve to it.
2. A session stores only whether it works in it. Each request resolves `Current.account` from that choice and the user's membership now; anything that doesn't resolve is the user's own account. No request names an account.
3. A write names the kind it was drawn for (`personal` or `shared`) and is checked against the resolved account before anything is read or written. While households show for a user, a write that names none is refused; before that, none is `personal`.
4. Code that means the user's own account says `Current.user.account`.
5. Working state (the number-entry list, the scanner sitting, the stored import upload) is a member's own in each account: those tables carry the member beside `account_id`, and are found by both.
6. A write that makes a household collection, and a join, reset the choice on the sessions concerned, so a choice only ever means the collection it was made for.

## Consequences

- **Good:** the isolation rule that the suite proves per resource is unchanged, and a page that reads through `Current.account` works in the household collection unchanged.
- **Cost:** code that assumed an account has a user, or found a record by session or account alone, changes: the export, the import and its apply, bulk mode, number entry and the scanner's sitting.
- **Limit:** a form names a kind, not a household; a tab of an old household's collection, sent after switching into a new one's, writes there.
- **Good:** membership changes need no cleanup to be safe.
- **Cost:** `Current.account` no longer means "mine". A feature that wants the user's own must say so, and a feature that keeps per-session state about an account must check the account, not only the session.
- **Cost:** every write form carries a field, and a new controller that acts on no collection must say so.
- **Follow-up:** the first account-scoped job or broadcast carries the account it was enqueued for, never the session's choice (ADR 0017).
