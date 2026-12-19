# SDD progress — spec: docs/specs/099-site-settings/
Phase: specify — started — 2026-12-18
Ruling: bounded mini-spec with the task list inside spec.md, no plan.md — the coordinator confirmed the route and that the layout edit rides in this PR and the site gets no hook — a plan.md if the maintainer wants one
Phase: specify — complete — 2026-12-18
Phase: execute — started — 2026-12-18
Ruling: T1 to T5 are implemented in this session, not by implementer subagents — each is a few lines and the task needs this session's context of the reviews; the Opus reviews stay read-only subagents — a subagent per task if the coordinator wants one
Task T1-T2: complete — commits 955c0382..d408ff27 — tests: spec/project_config_spec.rb 25 examples, 0 failures (the 5 new ones red before the file); AC-1.6 command exit 0 for settings.local.json and 1 for settings.json
Task T3: complete — commits d408ff27..d408ff27 — tests: no commit of its own, the probe ran in the scratchpad; nested claude 2.1.353 in a scratch tree with canaries: AC-2.1 three canary Reads refused by deny rules, README control only awaits approval, no CANARY in any output, no-settings control awaits approval for all four; AC-2.2 note edit and git commit go through, workflow edit and --no-verify commit are held, the same two go through without the settings file
