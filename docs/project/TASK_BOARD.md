# Task board (open tasks only)

One row per task, small enough to finish, test and document in one session. Finished tasks are moved to
`history/` (with date and result) at the end of the session. Prio: 1 = highest. "OK" = the owner's go-ahead is
needed before starting (D-019, D-020).

**Assigned / files** is the lock column: before giving a task to an agent, the lead writes the agent and the files
it may change. Two tasks that share a file never run at the same time (`AGENT_WORKFLOW.md`).

## Current plan (order decided with the owner on 2026-12-01)
Order of work (reorganised with the owner on 2026-12-02): **A** runs well on phone and Pi (Android export defects from the owner, weight check PERF-007b, phone measurement; PERF-007a, MEM-002 and LANE-001 done 2026-12-02) → **B** nothing missing from VPX (IMP-005, IMP-004, SCR-001, MAG-001/TT-001/IMP-003/FLS-001) → **C** measured equal to VPX (reference photos, CMP-001, BEN-001, PHY-004) → **D** finishing (FX-001, elements from images) → **E** one-click import, guide, LIC-005, REL-001. Row codes T*/B* refer to `ELEMENT_CATALOGUE.md`.

| ID | Title | Prio | Depends on | Status | Done when | Assigned / files |
|---|---|---|---|---|---|---|
| IMP-004 | Script parts still "fermo": parts changed through collections (`for each`), slingshot arm frames, image swaps (B7); new bakes with script layers for the other study tables | 2 | IMP-001 (done) | PLANNED | study tables: "fermo" only for parts shown by table rules (→ SCR-001) | – |
| SCR-001 | Script coverage report, our own parser, recognisers in catalogue order: light state (B1) → light sequences (B5) → flashes (B6) → kick values (B11) → lock/multiball (B12) → rules (B15). Scripts never executed | 1 | CAT-001 (done) | PLANNED | pilot table: nothing recognisable left out | – |
| CMP-001 | Automatic comparison with VPX reference photos (same states), difference per zone; tune only where it is large | 2 | IMP-001 | PLANNED | differences under the measured threshold or explained | – |
| MAG-001 | Magnets: VPX's magnet code (`core.vbs`, `cvpmMagnet`) is NOT GPL and is never used: observe and measure magnet and ball in VPX (strength, radius, grab, release), then write OUR OWN code in both the editor engine and the VPX engine (B9) | 2 | IMP-001 | PLANNED | magnet bench green | – |
| TT-001 | Turntable field (spins the ball): VPX's `cvpmTurntable` is NOT GPL and never used; measured against VPX, our own code in both engines; native design + import (B10) | 3 | MAG-001 | PLANNED | turntable bench green | – |
| IMP-003 | Raised playfields from VPX (walls placed on another wall, today skipped) (T4) | 3 | IMP-001 | PLANNED | a study table with a raised playfield imports it and the ball can reach it | – |
| FLS-001 | Native **flasher** piece: light + image + glow, flashed by events (T3, B6; old GFX-004) | 3 | IMP-001 | PLANNED | piece in design + import + test | – |
| PERF-007 | **Second half**: weight check in CHECK (traffic light for lights, layers, hit shapes, images, memory) so owner tables are born within the phone/Pi budget. First half DONE 2026-12-02 (light direction 2.25 → 1.3 ms per update on the PC; phone not measured yet) | 1 | PERF-006 (done) | IN_PROGRESS | CHECK shows the weight; phone 60 FPS with 1% worst < 20 ms | – |
| LANE-002 | Owner: in old versions the launched ball hit the top of the lane and came back (not in the original VPX table); not checked on the current build. PC test: 1 ball of ≈ 49 full-power launches fell back onto the plunger | 2 | LANE-001 (done) | PLANNED | record the shot in VPX and compare with the same shot here; find where it bounces | – |
| MEM-003 | Table file: text in the project (readable), BINARY in the games exported through Godot (owner's decision 2026-12-02); removes the 207 MB peak when reading the 16 MB text file | 2 | – | DECIDED, NOT STARTED | peak and start-up time measured lower | – |
| PERF-007b | Table weight check. **Editor side DONE 2026-12-02** (CHECK shows traffic lights for memory, lights, images on the playfield, hit shapes + one-line summary `ControlliEditor.riassunto_peso`; pilot table green). **VPCommunity side open** (same summary in the export, owner's decision): needs the same counts written by Export2D (C++) | 1 | PERF-007a (done) | IN_PROGRESS | the VPCommunity export prints the same summary | – |
| CFG-001 | Game settings file (`config/gioco.cfg`) not packaged: exported games use the defaults written in the code. **Owner's decision 2026-12-05: leave it as it is** – the owner likes the ball and slingshot feel of the current phone build (code defaults); packaging the file would change the physics. Reopen only with a measured reason | 4 | – | DECIDED: NOT DONE | – | – |
| IMP-005 | (**owner said YES 2026-12-02**) **Choose what to import** (owner 2026-12-02): one import window with ticks — table shape, piece families (walls, rubbers, ramps and wire ramps, targets, kickers, flippers, bumpers, spinners, gates, sensors, plunger), VPX physics data (VPX engine), baked graphics (playfield, moving parts, ball), lights, script parts → image actions; e.g. physics and objects without any image. Today: «Tavolo di VPX» (shapes, no images, editor engine only) and «Grafica cotta» are already two separate imports. Split decided with the owner: VPCommunity bakes EVERYTHING, each family as its own labelled layer/images (needs: ramps, wire ramps, plastics and the bare playfield as separate layers; moving parts are already separate); the editor chooses what to take. Owner's use cases (2026-12-02): design his own table in VPCommunity and continue it later in the editor; take only the measurements; take only one family (e.g. bumpers). Needs: re-import of chosen families without losing the editor changes; warning when pieces edited in the editor no longer match the baked VPX physics (until editor pieces can be converted to VPX shapes) | 2 | – | PLANNED (owner's OK to start) | each tick imports only its part; a table imported without graphics plays with the editor look and, if chosen, the VPX engine | – |
| IMP-002 | One-click "Import VPX table" guided procedure | 3 | IMP-001 | PLANNED | works on a table never imported before | – |
| DOC-002 | Guide and manual updated; owner's play test on the pilot table | 3 | IMP-002 | PLANNED | owner's OK | – |
| LIC-005 | Full licence audit of this project, file by file (GDScript, C++, libraries, images, sounds, fonts, tables, tools), like the VPX audit | 1 before release | – | PLANNED | report with method and provenance register | – |
| REL-001 | Update the public source and release (**OK**) | 3 | LIC-005 | PLANNED | pushed, public CI green | – |

## Engine and tools leftovers
| ID | Title | Prio | Status | Done when |
|---|---|---|---|---|
| BEN-001 | VPX bench: reset parts and random state between shots; VPX measuring mode writes the random state at each shot start | 3 | PLANNED | bench repeatable |
| FX-001 | Light effects: reflections, specular point, ball shadow, contained glows, levels off/min/normal, 60 FPS on phone and Pi | 3 | PLANNED | measured on PC, then phone (OK) |
| PHY-004 | Editor engine: measure 240 vs 480/1000 steps/s (D-025) | 3 | PLANNED | D-025 closed |
| PERF-004 | Benchmark on Raspberry Pi 4 | 4 | BLOCKED (no hardware) | numbers recorded |

## Editor and quality (when the plan above leaves room)
| ID | Title | Prio | Status |
|---|---|---|---|
| ARC-001 | Document the full path of an element (editor → save → export → engine → drawing) in `ARCHITECTURE.md` | 3 | IN_PROGRESS |
| EXP-001 | CHECK covers the full export list (missing properties, broken links, bad geometry, missing textures) | 3 | PLANNED |
| EDT-002 | Properties grouped by category in the panel | 4 | PLANNED |
| GFX-001…003 | Graphic profiles, glass layer, visual materials (see `history/` for the original rows; GFX-004 flashers → FLS-001) | 4 | PLANNED |
| RMP-001/002 | Mandatory multilevel test tables; connection graph in CHECK | 4 | PLANNED |
| RMP-003 | Owner play test of crossings and moving bar | 4 | PLANNED (owner) |
| LIC-002/004 | SPDX headers (OK) and offline licence scan | 3 | PLANNED |
| DBT-001 | Mission tests leave 20 objects / 2 resources at exit | 4 | PLANNED |
| GIT-001 | Branch + tag before each block (D-024) | 2 | IN_PROGRESS |

Future, only after the editor is complete (owner, 2026-11-29): VPX engine also for tables drawn in the editor
(converter of editor pieces to VPX pieces). Elements from an image (owner's brief of 2026-11-24): after the catalogue.

| DEF-0212 | Owner defects 02/12: slingshots, light disc, ball above/below (height map), spinners, gates, rollovers (editor side), one threshold, honest census | done (see NEXT_SESSION) | tests: `TEST_MATRIX.md` |
| DEF-0212b | Open from the same session: new APK for the phone, G6 script-changed ramps/walls, 3 script pieces not recognised, photo check of rollovers in a real game | open | owner OK for the APK given in chat |
