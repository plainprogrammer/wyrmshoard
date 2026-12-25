# SDD progress — spec: docs/specs/123-household-shared-collection/
Phase: specify — started — 2026-12-24
Phase: specify — complete — 2026-12-24
Phase: plan — started — 2026-12-24
Ruling: Execution mode Native — every wave's tasks share controllers, views and one test database, so sonnet implementers take consecutive tasks in turn — slower than parallel if a wave turns out disjoint
Ruling: Plan review — two read-only Fable rounds, round 1 1 blocking 6 major 14 minor, round 2 0 blocking 2 major 4 minor, all applied; round 2 fixes not re-reviewed — a task whose gate fails when its turn comes
Phase: plan — complete — 2026-12-24
Ruling: Gate B — approved by the coordinator under the maintainer's delegation (2026-12-24); T4, T6 and T11 run last among what their dependencies allow; no push before the rulings on Q2 to Q6; tell the coordinator if changed lines outside docs and specs pass 3,000 — a different ruling changes those three tasks
Ruling: Task order T0, T1, T2, T3, T5, T7, T8, T9, T10, T4, T6, T11, T12, T14, T13 — Gate B's condition; none of T5 to T10 consumes what T4, T6 or T11 produce — a task found to need one of them moves it earlier
Ruling: Implementer subagents on sonnet take consecutive tasks in turn, in this worktree — the coordinator's brief asks for them, and overrides the Native mode's own-session rule — one extra handoff per batch
Phase: execute — started — 2026-12-24
Ruling: One push only (coordinator, msg_fde63868f2d3) — before it, verification.md says the full bin/ci runs in the pre-push hook and the image and upgrade checks in CI, figures recorded in the PR body; no records-only second push — a stale figure in verification.md
Task T0: complete — commits c4521790..b8a1c6c3 — tests: within T1
Task T1: complete — commits c4521790..b8a1c6c3 — tests: models, upgrade and migration specs 327 examples, 0 failures
Task T2: complete — commits b8a1c6c3..f267de06 — tests: bin/ci fast on 3455a691 5963 examples, 0 failures, 1 pending (macOS); comment-only fix after, 23 examples, 0 failures
Ruling: The backfill migration resets the session choice of the members of each household it makes a collection for — spec decision 2 says every write that makes one does, and the plan named only the model — none
Ruling: The household page lead sentence sits on the page of a household whose households do not show, not on the two member page as the T3 test bullet reads — spec 113 decision 6 places it there and spec 123 decision 10 takes that page — a wrong line on one page
Task T3: complete — commits f267de06..2d7e5800 — tests: bin/ci fast 3000 examples on one worker line, 0 failures
Task T5: complete — commits 2d7e5800..f2a7a9d9 — tests: 567 request and model examples and 22 bulk system examples, 0 failures
Task T7: complete — commits f2a7a9d9..433b007c — tests: bin/ci fast 6037 examples, 0 failures, 1 pending
Task T8: complete — commits 433b007c..94c2f1ee — tests: bin/ci fast 6050 examples, 0 failures; system specs by file 157, 0 failures
Finding: GET scanner printings is unchecked, and card readings are refused for anyone whose households show, until T9 (decision 7) — noted
Ruling: Spec 122 merged (PR 565, 8d11d9ff), so O1 to O6 are built here; merge origin/main after T10 and before T4, take spec 122 controllers as unchecked then (T14 first part), build the rest of T14 after T12 — the coordinator's msg_b8ba80c836b8 and the plan's T14 — a longer conflict resolution
Task T9: complete — commits 94c2f1ee..dc5c5a9a — tests: bin/ci fast 6060 examples, 0 failures, 1 pending
Task T10: complete — commits dc5c5a9a..3702f71c — tests: bin/ci fast 6087 examples, 0 failures; system specs by file 225, 0 failures
Ruling: Merged origin/main (spec 122) before T4 — the leave page counted Current.account, now the working collection, so it counts the reader own account; spec 122 three removal and leave controllers act on no collection; spec 122 AC-3.8 narrowed to households and invitations tables (spec 123 supersedes it in part) — a household query on a page
Finding: db:prepare after a merge re-dumps db/schema.rb with Solid Queue tables; stripped before the merge commit — noted
Task T4: complete — commits 69c84f55..72d6444c — tests: user, admin and household specs 247 examples, 0 failures
Task T6: complete — commits 72d6444c..5cccc379 — tests: bin/ci fast 6255 examples, 0 failures, 1 pending; six system spec files 55, 0 failures
Ruling: AC-3.6 previewed apply is not a 404 (spec PATCH 1.0.1) — the apply takes no id and reads only the sender own preview, as the Error Scenarios row says — a lookup across members added later only to pick a status
Finding: CollectionImport::Apply reads the upload twice with the same SQL, so the query cache can answer the read inside the transaction; one member two tabs only, predates this branch — noted
Task T11: complete — commits d9522277..23efb3fa — tests: 558 request, model and format examples, 0 failures; import and export system specs 7, 0 failures
Task T12: complete — commits 23efb3fa..bf862b2c — tests: bin/ci fast 6291 examples, 0 failures, 1 pending; 21 privacy examples, each seen failing under a temporary mutation
Finding: a household file previewed in one own collection says two sentences that both begin This file holds a household collection, and another person export says This file holds your collection; both are decision 13 words, to raise with the coordinator — deferred
Task T14: complete — commits d787eb34..84360d92 — tests: bin/ci fast 6311 examples, 0 failures, 1 pending; household system specs 54, 0 failures
Task T13: complete — commits 84360d92..df20d490 — tests: bin/ci checks exit 0; document-reading and household specs 347, 0 failures
Finding: a write already being answered when a removal commits can finish into the household collection and leave a working-state row there; written as a limit in tenancy-and-accounts.md, read from code and not reproduced — noted
Ruling: docs/releasing.md holds releases until spec 127 merges — spec 123 Delivery forbids a release between the two pull requests and spec 122 lifted the hold it relied on — a release held that the maintainer did not ask to hold
Phase: execute — complete — 2026-12-24
Phase: review — started — 2026-12-24
Ruling: The review is recorded in verification.md with no evidence.md, coverage figure or chat sign-off — the coordinator brief and the project convention say so, the project declares no coverage command and a worker cannot ask in chat — an untested branch is found by the reviewer reading alone
Finding: review M-3, a kind=shared form of an old household writes into a new one after joining and switching; the spec error scenario states it, for the maintainer — deferred
Finding: review M-4, decision 13 preview sentences repeat and call another person file yours; spec words, with the coordinator — deferred
Ruling: The review Minor findings M-1, M-2, M-5, M-6 are fixed in the one pass — they touch privacy, a rejoin and a rollback and are a few lines each — a change no second reviewer reads
Ruling: M-2 is closed by discarding at the join, not by a membership check inside each write — a check would cover three of many writes and refuse cards a member added — a leftover row sits unreachable until a rejoin
Phase: review — complete — 2026-12-24
Handoff: review — done: pull request A built, reviewed, fixed, reworded and distilled, all local — next: the maintainer rulings Q2 to Q6, then merge origin/main, one push, draft PR, CI, ready; spec 127 after it merges — open: Q2 to Q6, spec 122 O3; the old household tab limit for the maintainer
Ruling: Q2 to Q6 ruled by the maintainer on 2026-12-25, all as recommended and as built (coordinator msg_019370bd0a45) — no code changed, the pending marks replaced in spec 123, ADR 0036, the area docs and comments — none
Ruling: after merging spec 126, PasswordResetsController is declared acts_on_no_collection — password reset reads and writes no collection, and the drawn-for check refused a signed-in member who had switched since the page was drawn — a page that does write a collection declared so would go unchecked, which the guard list shows
