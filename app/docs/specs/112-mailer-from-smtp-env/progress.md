# SDD progress — spec: docs/specs/112-mailer-from-smtp-env/
Phase: specify — started — 2026-12-24
Ruling: routing bounded, so Gate A also covers Gate B; config/deploy.yml unchanged, its lines owed to the maintainer — the coordinator, 2026-12-24 — a plan document would have to be written after all
Ruling: build tasks 1 and 2 with the variable names held in one place while the maintainer rules on the prefix, and push nothing until then — the coordinator — a small rename if the ruling is for bare names
Phase: specify — complete — 2026-12-24
Phase: execute — started — 2026-12-24
Task T1: complete — commits e7ac73ac..ff8fa4a2 — tests: parser and boot specs 38 examples, 0 failures (one example added in 90214b0f)
Task T2: complete — commits ff8fa4a2..116ee176 — tests: parser and boot specs 38 examples, 0 failures
Finding: the implementer ran one bin/rails runner check with the production environment and SECRET_KEY_BASE_DUMMY on the default storage paths before the coordinator's correction reached it; it printed ok and was not repeated — noted
Ruling: the variables are WYRMS_HOARD_SMTP_* and WYRMS_HOARD_MAILER_FROM_ADDRESS — the maintainer, 2026-12-24 — the hosted-service design and the operator's configuration, which used the bare names, must follow
Task T3: complete — commits c71c61af..dc188bdd — tests: image_publishing_spec 55 examples, 0 failures; bin/ci fast 5243 examples, 0 failures
Task T4: complete — commits dc188bdd..af108b1b — tests: bin/ci fast 5243 examples, 0 failures; bin/yard doc passes
Phase: execute — complete — 2026-12-24
Phase: review — started — 2026-12-24
Phase: review — complete — 2026-12-24 — evidence PASS
Handoff: review — done: tasks 1 to 4, implementation review and fix pass, main merged, session wrap — next: push, draft pull request, green CI, mark ready — open: the owed items in verification.md, and the pull request number in the distillation log
Handoff: review — done: distilled into release and deploy and frozen — next: one push when the coordinator grants the slot, draft pull request, green CI, mark ready — open: the owed items in verification.md, and the pull request number in the distillation log after the merge
