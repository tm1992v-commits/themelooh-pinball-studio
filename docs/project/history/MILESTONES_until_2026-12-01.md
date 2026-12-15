# Milestones – acceptance criteria

A milestone is closed only when **every** criterion is verified (tests run, files checked). A module is complete
only when it is: 1 implemented, 2 configurable in the editor, 3 saved, 4 exported, 5 working in the runtime,
6 tested, 7 documented, 8 with verified dependencies, 9 with its licence recorded.

| # | Criteria | Verified |
|---|---|---|
| M0 | git history for code and docs; backup of the whole project checked; `docs/` memory complete; tests listed in `testing/TEST_MATRIX.md` and green | memory: 2026-11-26; tests: 2026-11-26 (3 suites); backup: open |
| M1 | VPX snapshot identified (version + commit); component map with source paths for physics, parts, renderer, editor, simulation | version 10.9.0 known; commit and map open |
| M2 | every VPX file classified (A GPLv3+ / B own licence / C old MAME / D unknown / E third party) in a generated list; every imported piece in `SOURCE_PROVENANCE.md`; automatic guard in the tests | partial |
| M3 | `ARCHITECTURE.md` describes data structures, levels, connections and the path of an element from editor to screen | partial (ARC-001) |
| M4 | all physics tests of `testing/PHYSICS_TESTS.md` exist and pass; flipper exit repeatable; behaviour identical at low FPS | partial |
| M5 | the 7 mandatory test tables of `testing/PHYSICS_TESTS.md` §B complete their path; owner play test done | automatic: yes; owner: open |
| M6 | each element in `testing/TEST_MATRIX.md` §C meets the 9 module conditions | open |
| M7 | materials, glass and profiles exist and change real costs (measured) | open |
| M8 | each tool of the editor list in `TASK_BOARD` EDT-001 present or consciously excluded | open |
| M9 | blocks cover events, conditions, actions, timers, sequences; no engine change needed for a new block | yes except timers/light sequences |
| M10 | CHECK reports every problem of the export list; PLAY and exported game give the same trajectories | partial |
| M11 | `testing/BENCHMARKS.md` filled with real measurements of the 5 benchmark tables on the phone; Pi 4 when available | open |
| M12 | all suites green, licence guard green, docs updated, packages built and tried | open |
