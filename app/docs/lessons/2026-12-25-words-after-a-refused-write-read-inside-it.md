---
date: 2026-12-25
spec: "144"
tags: [concurrency, controllers, callbacks]
---

# Lesson: Words written after a refused write read a world that may have moved

## Context

Fixing [#577](https://github.com/plainprogrammer/wyrmshoard/issues/577) (branch 144, no spec): an admin's refused delete raised when the household changed between the model's refusal and the controller's sentence.

## What happened

The first fix added a third sentence for "neither reason holds any more", named after `user.membership.household`. Its tests passed. The final review found it could still raise, or name another household: after the household-collection refusal nothing had loaded `membership`, so the helper read it after the transaction, when another admin could have deleted the user or the user could have joined another household. `keep_a_member_for_the_household_collection` is prepended last, so it runs first and aborts before the manager's refusal, which was the only one that loaded the association.

## What to do next time

When a controller words a model's refusal after the transaction, take everything the sentence names from what the refusal itself read. With several `before_destroy` refusals, which one aborts decides which associations are loaded, so test each refusal with the record changed, and deleted, in the gap.

## Signals to watch for

A controller that asks the model a second time to choose or word an error message; a `raise` on the path where neither reason is found; an association read in a helper after `destroy` or `save` answered false.
