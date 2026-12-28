---
name: stubbed-class-query-calls-through
description: A spec that stubs a model's class query method (User.where) calls through before the example's own reads, or it fails only in some test orders
metadata:
  type: reference
---

A spec that stubs a model's class query method, such as `User.where`, calls through first (`allow(User).to receive(:where).and_call_original`) and narrows the stub after the example's own reads.

**Why:** Rails builds the statement of a `find_by` by calling `where` the first time it is cached in a process. Whether an example's `find_by` reaches the stub then depends on what ran before it, so the example fails only in some orders (spec 175, 2026-12-27).

**How to apply:** when stubbing `where` (or another relation method) to make a query raise or to change what it returns, add the `and_call_original` default, then the specific `with`. A failure that only some seeds show is the sign.
