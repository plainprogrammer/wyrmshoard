# SDD progress — spec: docs/specs/099-site-settings/
Phase: specify — started — 2026-12-18
Ruling: bounded mini-spec with the task list inside spec.md, no plan.md — the coordinator confirmed the route and that the layout edit rides in this PR and the site gets no hook — a plan.md if the maintainer wants one
Phase: specify — complete — 2026-12-18
Phase: execute — started — 2026-12-18
Ruling: T1 to T5 are implemented in this session, not by implementer subagents — each is a few lines and the task needs this session's context of the reviews; the Opus reviews stay read-only subagents — a subagent per task if the coordinator wants one
Task T1-T2: complete — commits 955c0382..d408ff27 — tests: spec/project_config_spec.rb 25 examples, 0 failures (the 5 new ones red before the file); AC-1.6 command exit 0 for settings.local.json and 1 for settings.json
Task T3: complete — commits d408ff27..d408ff27 — tests: no commit of its own, the probe ran in the scratchpad; nested claude 2.1.353 in a scratch tree with canaries: AC-2.1 three canary Reads refused by deny rules, README control only awaits approval, no CANARY in any output, no-settings control awaits approval for all four; AC-2.2 note edit and git commit go through, workflow edit and --no-verify commit are held, the same two go through without the settings file
Task T4: complete — commits a424426f..a424426f — tests: push_scope_spec, image_publishing_spec, project_config_spec and advisory_response_spec 127 examples, 0 failures (the new PushScope example red first); app.yml and site.yml diffs approved by the coordinator
Task T5: complete — commits 78ab27be..78ab27be — tests: read against AC-4.1 to AC-4.4; bin/ci checks passes (YARD, comment ratchet, old-name check); the documented build command ran and site/_site has no .claude
Phase: review — started — 2026-12-19
Ruling: spec PATCH v1.0.1: decision 5 and AC-4.2(c) say the full pre-push bin/ci runs only for a push from a session started in app/ — the review found the hook is a hook of the app's settings and a site session has none — the documents and the spec now agree, no code changed
Fix: I1 — the Named constants path-filter row names site/.claude/settings.json and the new app.yml line ranges — read, bin/ci checks passes
Fix: I2 — site/AGENTS.md, release-and-deploy.md and the layout Hooks bullet say a site session has no pre-push gate and where to run the guard spec — read, bin/ci checks passes
Fix: I3 — site/README.md says where mise lives — read
Finding: M1 app.yml line references in release-and-deploy.md are off by one or two after the two inserted lines — deferred
Finding: M2 the APP_TRIGGERS comment says every file outside app/ — deferred
Finding: M3 the push_scope_spec example title promises more than it checks — deferred
Finding: M6 the site's settings are described in full in two places — deferred
Finding: M7 spec 100 AC-2.2 may be superseded in part, the maintainer's call — deferred
Finding: M8 and M9 cosmetic comment wraps — deferred
Fix: M4 — a bare app path in the layout document, one line, changed in the same edit as I2 — read
Fix: M5 — a cd site line in site/AGENTS.md, one line, changed in the same edit as I2 — read
Phase: execute — complete — 2026-12-19
Ruling: Phase: execute is marked complete before the full bin/ci has run — every task and the targeted specs and bin/ci checks pass, and the full bin/ci needs a slot and runs in the pre-push hook — the push is blocked if it fails, and verification.md records its result
Ruling: spec PATCH v1.0.2: the Supersedes line and the index also name spec 100 AC-2.2 in part — the coordinator ruled that 100's "no path of the filter is under site/" no longer holds for site/.claude/settings.json — row 100's superseded-by cell is the only other edit
Fix: M1 — 48 app.yml line references in release-and-deploy.md moved by the two inserted lines — spot-checked three against the workflow (36-37, 65, 166)
Fix: M2 — the APP_TRIGGERS comment names root files and the one file of another side — rubocop clean
Fix: M7 — row 100 of the specs index records AC-2.2 in part: 099, and 099's row and spec name it — read
Phase: review — complete — 2026-12-19 — evidence PASS
Ruling: evidence.md stays PASS after the distillation commits — they changed the area doc's log row, the index row and this folder only, no code and nothing under site/ or .github/ — a re-review if the coordinator wants one
