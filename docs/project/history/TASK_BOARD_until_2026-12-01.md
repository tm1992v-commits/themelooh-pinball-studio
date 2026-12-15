# Task board

One row per task, small enough to finish, test and document in one session. Status as in `PROJECT_STATE.md`.
Prio: 1 = highest. "Needs OK" = the owner's go-ahead is required before starting (D-019, D-020).

| ID | Title | M | Prio | Depends on | Files | Status | Done when | Result |
|---|---|---|---|---|---|---|---|---|
| MEM-001 | Create the permanent memory in `docs/` | M0 | 1 | – | `docs/**` | IMPLEMENTED | all files of `START_HERE` exist, filled with verified facts | 2026-11-26 |
| MEM-002 | Wire the session protocol into AI instructions | M0 | 1 | MEM-001 | `AI_INSTRUCTIONS.md`, `CLAUDE.md`, `AGENTS.md` | IMPLEMENTED | instructions send agents to `START_HERE` | 2026-11-26 |
| MEM-003 | Publish the memory on GitHub (needs OK) | M0 | 2 | MEM-001 | public repo | PLANNED | pushed, public tests green | |
| GIT-001 | Branch + tag before each block (D-024) | M0 | 1 | owner OK on D-024 | – | IN_PROGRESS | block done on its branch, merged with green tests | branch `blocco-L-T`, tag `prima-blocco-L-T` (2026-11-26) |
| ARC-001 | Document the full path of an element (editor → save → export → engine → physics → drawing) | M3 | 2 | – | `project/ARCHITECTURE.md` | IN_PROGRESS | path written with file and function names, checked in code | first version 2026-11-26 |
| VPX-001 | Identify the exact VPX snapshot (commit) or take a pinned one (download needs OK) | M1 | 1 | – | `research/VPX_RESEARCH.md` | TESTED | commit hash recorded | commit `5779a6f`, 3007/3007 files identical (2026-11-26) |
| VPX-002 | Generated per-file licence list of the snapshot (private tool, CSV in research) | M1/M2 | 1 | VPX-001 | `research/vpx_files_licences.csv` | TESTED | every `.cpp/.h/.fx/.glsl` classified A-E | 1563 files: A 906, B 11, C 389, E 257 (2026-11-26) |
| VPX-003 | Component map: physics (`src/physics`) | M1 | 2 | VPX-002 | `research/VPX_COMPONENT_MAP.md` | RESEARCH | classes, data, algorithms, our target module | |
| VPX-004 | Component map: parts (`src/parts`) | M1 | 2 | VPX-002 | same | RESEARCH | one row per part | |
| VPX-005 | Component map: renderer, lights, shaders (ideas for 2D) | M1 | 3 | VPX-002 | same | RESEARCH | licence of shader files checked | |
| VPX-006 | Component map: editor tools (GPL files of `src/ui/live/editor`) | M1 | 3 | VPX-002 | same | RESEARCH | tool list compared with ours | |
| VPX-007 | Third-party libraries of VPX: inventory only (none to import) | M2 | 3 | – | `licensing/DEPENDENCY_LICENSES.md` | PLANNED | each library with its licence | list of folders done |
| LIC-001 | Correct `CREDITS.md`: the VPX converter is based on VPX GPLv3+ format docs and field meanings | M2 | 1 | – | `CREDITS.md` | TESTED | text matches `SOURCE_PROVENANCE` | 2026-11-26 |
| LIC-002 | SPDX headers in our source files (REUSE) | M2 | 3 | needs OK | `**/*.gd` (first line only) | PLANNED | `reuse lint` green locally | |
| LIC-003 | Provenance guard: test fails if a source mentions an external project without a `SOURCE_PROVENANCE` row | M2 | 1 | – | `tests/` | TESTED | test in the suites, green | `tests/test_licenze.gd`, in CI, 5/5 (2026-11-26) |
| LIC-004 | Local scan (REUSE / ScanCode, offline) | M2 | 3 | LIC-002 | – | PLANNED | report saved, no unknown licence | |
| PHY-001 | Physics test list of `testing/PHYSICS_TESTS.md` §A: map to existing tests, add missing ones, log position/speed/collisions | M4 | 1 | – | `tests/test_motore.gd` | TESTED | 10 cases exist and pass | `tests/test_fisica.gd`, 27/27 (2026-11-26) |
| PHY-002 | VPX flipper model (from GPLv3+ `hitflipper`) behind a switch, fixes D3 | M4 | 2 | PHY-001, VPX-003, OK | `motore/` | PLANNED | repeatability measured better, owner prefers it | |
| PHY-003 | VPX collision response (from GPLv3+ `collide`) | M4 | 2 | PHY-002 | `motore/` | PLANNED | same as above | |
| PHY-004 | Measure 240 vs 480/1000 steps/s (accuracy vs time per frame) | M4 | 2 | PHY-001, PERF-001 | – | PLANNED | decision D-025 closed | |
| PHY-005 | Physical materials as data (rubber, metal, plastic, wood…) | M4/M7 | 3 | PHY-003 | `motore/`, `editor/` | PLANNED | material changes elasticity/friction, tested | |
| PHY-006 | Split `tavolo_fisico.gd` (1658 lines) into piece modules | M4 | 4 | PHY-003 | `motore/` | DEFERRED | no behaviour change, all tests green | |
| RMP-001 | Map the 7 mandatory test tables (`PHYSICS_TESTS` §B) to existing crossing tests; add missing | M5 | 2 | – | `tests/` | PLANNED | 7 tables exist, ball completes each path | |
| RMP-002 | Show the connection graph (entry/exit, levels) in CHECK | M5 | 3 | – | `editor/incroci.gd` | PLANNED | broken links reported | |
| RMP-003 | Owner play test of crossings and moving bar | M5 | 2 | – | – | PLANNED (owner) | owner's verdict recorded | |
| ELM-001 | Element matrix: each piece × 9 module conditions | M6 | 2 | – | `testing/TEST_MATRIX.md` §C | PLANNED | gaps listed as tasks | |
| ELM-002 | B2: our ready-made tables in place of the VPX ones (blank, stripped, example, light sequences) | M6 | 2 | OK | `tavoli/modelli/` | TESTED | in the New window, played, 0 stuck balls | «Solo zona bassa» and «Classico» existed; new «Dimostrativo» (`demo`) and «Luci» (`luci`), 0/600 and 0/300 stuck (2026-11-26) |
| ELM-003 | B5: ball trough, light sequences, flashers, timers | M6/M9 | 3 | OK | `motore/`, `editor/` | PLANNED | 9 conditions met | |
| GFX-001 | Graphic profiles Performance / Balanced / Quality | M7/M11 | 2 | PERF-001 | `grafica/` | PLANNED | measured cost difference | |
| GFX-002 | Glass layer: baked reflections, highlights, scratches, decals, adjustable | M7 | 3 | GFX-001 | `grafica/` | PLANNED | ball always readable, cost measured | |
| GFX-003 | Visual materials linked to physical ones | M7 | 3 | PHY-005 | `grafica/` | PLANNED | | |
| GFX-004 | Flashers, glow, simulated bloom with additive baked sprites | M7 | 3 | GFX-001 | `grafica/` | PLANNED | | |
| EDT-001 | Write `docs/EDITOR_FEATURES.md`: every editor tool, checked against the brief list (copy, paste, distribute, snap, guides, coordinates…) | M8 | 3 | – | `docs/` |
| DOC-001 | Write `docs/PHYSICS.md` and `docs/RENDERING.md` from the code (how physics and drawing really work) | M3 | 3 | ARC-001 | `docs/` | PLANNED | checked against the code | | PLANNED | missing tools become tasks | |
| EDT-002 | Properties grouped by category (General, Transform, Physics, Collision, Material, Light, Animation, Audio, Events, Advanced) | M8 | 3 | EDT-001 | `editor/schede.gd` | PLANNED | | |
| EXP-001 | CHECK covers the full export list (missing properties, broken links, bad geometry, missing textures, unlinked events…) | M10 | 2 | – | `editor/esportazione.gd` | PLANNED | one test per check | |
| EXP-002 | Windows export preset | M10 | 3 | – | `export_presets.cfg` | PLANNED | build starts on Windows (Wine/PortProton) | |
| PERF-001 | Performance monitor: avg/min FPS, 1 % low, frame time avg/p95/p99, stutter, physics time, collisions, render/CPU time, RAM, lights, objects | M11 | 1 | – | `motore/` | TESTED | report file from a real game | monitor extended + JSON; PC run (2026-11-26) |
| PERF-002 | Benchmark tables 1-5 (simple, medium, complex, graphics, stress) | M11 | 2 | – | `tavoli/benchmark/` | TESTED | five tables play automatically | 5 tables, 0/300 stuck each, PC numbers in BENCHMARKS (2026-11-26) |
| PERF-003 | Benchmark on the reference phone, real play, test build without ads (needs OK) | M11 | 2 | PERF-001/002 | `testing/BENCHMARKS.md` | PLANNED | numbers recorded | |
| PERF-004 | Benchmark on Raspberry Pi 4 | M11 | 3 | hardware | – | BLOCKED | | hardware not available |
| REL-001 | Update the public source (needs OK) | M12 | 2 | – | public repo | PLANNED | | |
| REL-002 | New Windows and Linux builds on Releases, remove old releases 0.26.1/0.26.2 (OK given) | M12 | 3 | REL-001 | – | PLANNED | builds tried | |
| REL-003 | Full backup to external disk + check, list of old backups (OK before deleting) | M12 | 2 | – | – | PLANNED | | |
| DBT-001 | Tests leave 20 leaked objects / 2 resources at exit (mattoncini) | – | 4 | – | `tests/` | PLANNED | clean exit | seen 2026-11-26 |

## Finished after 2026-12-01
| ID | Title | Finished | Result |
|---|---|---|---|
| CAT-001 | Element catalogue (D-035) | 2026-12-01 | `ELEMENT_CATALOGUE.md`: 19 part types + 20 script behaviours with design/import/test status and priority, from the census of 5 study tables; board reordered (IMP-001, SCR-001 first; new TT-001, IMP-003, FLS-001) |
| IMP-001 | Native show/hide and rotate/move actions + VPX import of script parts | 2026-12-01 | images: show by rule, rotate/move/appear on a hit, frames, follow a flipper; `AzioniScriptVPX`; pilot table 22/25 script parts driven, census 0 missing, 3 "fermo" explained; merged into `blocco-cottura-vpx` |
| PHN-001 | Pilot table on the reference phone, VPX engine | 2026-12-02 | 46 FPS, physics 2–4 ms, scripts 16–25 ms per frame, ≈ 717 MB app memory (BENCHMARKS.md); follow-ups MEM-001, PERF-006, LANE-001 |
| MEM-001, PERF-006 | Memory and speed of imported tables | 2026-12-02 | phone 46 → 58.3 FPS, static memory 288 → 98 MB, PSS ≈ 717 → ≈ 530 MB (BENCHMARKS.md); branch `blocco-memoria-velocita` |
| NAT-001 | LuciVPX in the Windows and Android native libraries | found done 2026-12-02 | `LuciVPX` present in the Linux, Windows and Android libraries |
