# SDD progress — spec: docs/specs/117-got-it-wish-to-copies/
Phase: specify — started — 2026-12-24
Phase: specify — complete — 2026-12-24
Ruling: Gate A approved by the coordinator with Q1 (a) and Q2 recommended — an apply keeps lot ids, and the same row is what the collector sees — one line in WorkingState or one method changes if the maintainer vetoes
Phase: specify — complete — 2026-12-24
Phase: plan — started — 2026-12-24
Ruling: Execution mode Parallel as the run requires implementer subagents on sonnet; batches run one at a time in this worktree because they share one test database — waves T0-T2, T3+T5, T4, T6-T7, T8-T9 — a slower run if a batch must be redone
Phase: plan — complete — 2026-12-24
Ruling: The baseline is bin/ci fast, not the full suite — a full run needs a coordinator slot, and the branch holds only documents over main — a baseline failure in spec/system would surface at the gate instead
Phase: execute — started — 2026-12-24
Wave 0: check — files disjoint: yes; deps earlier-wave: yes
Task T0: complete — commits 9f8e087d..9f8e087d — tests: bin/ci fast 5472 examples, 0 failures, 2 pending; bin/ci checks passed at 3e4b40e6
Task T1: complete — commits 2dbb1127..2dbb1127 — tests: bin/ci fast 5472 examples, 0 failures; bin/ci checks passed at 3e4b40e6
Task T2: complete — commits ff8523c5..3e4b40e6 — tests: bin/ci fast 5472 examples, 0 failures; bin/ci checks passed at 3e4b40e6
Ruling: T9 also rewords the backup restore's closing message (lib/wyrms_hoard/backup/restore.rb) and its spec to name the Got it Undo — spec 030 says the message names what a restore drops, and the plan missed it — one sentence to revert
Ruling: The remaining batches are T3+T5+T4, then T6+T7, then T8+T9 — the run asks for 2 to 4 consecutive tasks to an implementer, so T4 joins the batch it depends on — a larger batch to redo if it fails
Wave 1: complete — T1 and T2 committed, bin/ci fast 0 failures
Task T3: complete — commits de82a218..de82a218 — tests: bin/ci fast 5518 examples, 0 failures, 1 pending; bin/ci checks passed
Task T5: complete — commits 7550aac1..7886d1df — tests: bin/ci fast 5518 examples, 0 failures, 1 pending; bin/ci checks passed
Task T4: complete — commits 1930afcd..1930afcd — tests: bin/ci fast 5518 examples, 0 failures, 1 pending; bin/ci checks passed
Task T6: complete — commits b91bf171..b91bf171 — tests: bin/ci fast 0 failures, 1 pending; bin/ci checks passed; 4 wish list system files passed
Task T7: complete — commits 3d1c246a..3d1c246a — tests: bin/ci fast 0 failures, 1 pending; bin/ci checks passed
Ruling: A send with no quantity field is refused with the quantity sentence, not read as the whole wish — AC-1.5 refuses anything that is not a number from 1 to N, and a hand-made send should not add more than it asked — one default to put back
Ruling: The read-only Printing value gets a mono rule for is-data under c-wishes in additions.css — GotIt.md writes is-data there and no rule reaches it — one CSS rule to remove
Task T8: complete — commits 867207dd..0b99a284 — tests: bin/ci fast 0 failures; got_it, wishlist, design_system_wish_list and both touch audit files passed
Task T9: complete — commits cc8887b1..589dfcab — tests: bin/ci fast 0 failures; bin/ci checks passed
Finding: docs/design-system/previews/GotIt.html and GotItPhone.html don't show the shown[] hidden fields or the real routes — noted
Ruling: Verification runs bin/ci fast, bin/ci checks and the system files that reach the changed views; the whole system suite runs once, in the pre-push hook under a coordinator slot — a second full run would spend a shared slot on the same code — a system failure would show at the push instead of now
Wave 6: complete — T8 and T9 committed; 151 system examples over 20 files, 0 failures; bin/ci fast 5577 examples, 0 failures, 1 pending; bin/ci checks passed at 589dfcab
Phase: execute — complete — 2026-12-24
Phase: review — started — 2026-12-24
Ruling: The review's six Minor findings are fixed in the one fix pass, not deferred — spec 110 fixed its Minors and one of these is a 500 from a hand-made address — a few lines to revert
Fix: M1-M3 — nested set and page read as text, a refused finish shown without a field, a redraw sends the wish as judged — 3 new examples red then green; bin/ci fast 5580 examples, 0 failures; bin/ci checks passed
Fix: M4-M6 — area doc pointer, previews noted as placeholders, trailing space — read
Ruling: The review is recorded in verification.md under Implementation review, not in evidence.md, and its rulings go to the coordinator for sign-off — project convention, and the coordinator is the approver in this run — the record would be moved
Phase: review — complete — 2026-12-24 — evidence PASS
