# 0038: One write may cross between a member's own collection and the household's, through one object

## Status

Proposed (2026-12-25, with spec 139).

**Date:** 2026-12-25
**Feature:** 139-move-copies-between-collections

## Context

[ADR 0017](0017-row-level-tenancy-one-user-per-account.md) and [ADR 0036](0036-a-session-works-in-one-collection.md) give a request one collection: everything is read and written through `Current.account`, and another account's record is a 404. Moving cards between a member's own collection and the household's ([#385](https://github.com/plainprogrammer/wyrmshoard/issues/385) to [#388](https://github.com/plainprogrammer/wyrmshoard/issues/388)) needs a write of two. A mistake there shows a private card to the family, or takes one from its owner. Four features need the same answer to who may cross, in what order the rows are read and what is carried.

## Options considered

**Where the rule lives**

- **A. One object opens every crossing (chosen).** It takes the user, the source account and the destination's kind, reads the membership and both accounts inside its own write, and hands them to the caller's block. One place to review, and one place a new feature can't forget the check.
- **B. Each feature's model checks for itself.** Four copies of the membership rule, one of which will differ.
- **C. A `Current.other_account` resolved per request.** The check would be made at the request's start, outside the write, so a removal between the two would let a removed member finish a move.

**What happens to a lot's row**

- **A. The destination gains copies in its own row; the source's shrinks or goes (chosen).** What points at the source lot (number-entry lines, scanner entries, a Got it's record, bulk marks) is emptied or removed by the database, as for any removal, and no old address reaches the moved copies.
- **B. Change the row's `account_id` when the whole lot moves.** One write fewer, but every pointer in the source would then name a row of the destination, and each reader would have to check the account for itself.

**The lock**

SQLite has one write lock per database file ([ADR 0016](0016-sqlite-in-every-environment.md)), and Rails 8.1 begins a transaction IMMEDIATE, so a crossing holds it from its first read: nothing can change a membership, an account or a lot between what it judged and what it wrote, and two crossings can't deadlock. No row lock is taken.

## Decision

1. **A crossing is only between the signed-in user's own account and the shared account of the household they are a member of.** Both are found from the user. No request names an account, a household or a user.
2. **Every write of two accounts goes through `Household::Crossing`,** which begins the write, reads past the query cache the membership and both accounts, refuses anything else with nothing written, and runs the caller's block inside the same transaction.
3. **The order of reads** inside a crossing is: the membership and the two accounts; the source's rows; the destination's rows. Code that ever runs this on a database with row locks takes them in this order, the two accounts by ascending id.
4. **What crosses is the thing moved, and nothing that describes the source:** for copies, the printing, finish, condition, price paid as written and the count. A place never crosses; the destination's is chosen from its own. Working state, Undo records and selections never cross.
5. **After a crossing no record of the source refers to a row of the destination.** A lot's id never crosses: the destination writes its own row. A feature that moves a row in place removes every such pointer itself, inside the crossing.

## Consequences

- **Good:** the isolation rule keeps one exception, in one file, with a request spec per feature proving that no other account can be named.
- **Good:** a member removed mid-request can't finish a move.
- **Cost:** a whole-lot move removes a row and adds one, so the source's lists show the copies as changed, not as moved.
- **Cost:** a crossing holds the database's one write lock for its whole length; a feature that moves many rows keeps its work inside the busy timeout.
- **Follow-up:** `.claude/rules/multi-tenancy.md` names the crossing as the one write of two accounts.
