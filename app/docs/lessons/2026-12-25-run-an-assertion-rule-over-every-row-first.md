---
date: 2026-12-25
spec: "127"
tags: [planning, testing]
---

# Lesson: run a proposed assertion rule over every row of the words table first

## Context

Spec 127's plan: one table example per write route, each asserting that the result line names the household collection.

## What happened

The first rule, "the line includes household", passed "and the household now wants 3.", which names no collection. The
rule tightened after the plan review, "household collection or household wishlist", rejected a line the spec requires:
"Saved the household wish for X." (spec 123 decision 14). The second review round caught it.

## What to do next time

Before an assertion rule goes into a plan, apply it by hand to every row of the table it judges, the rows it should pass
and one it should fail. Better, pin each line exactly.

## Signals to watch for

A substring or pattern rule standing in for a table of exact sentences.
