# Changelog

All notable changes to the official Pinball Editor 2D. Versions follow `MAJOR.MINOR.PATCH`.

## Unreleased (0.37-dev)

- **Table rules in the browser** (2027-01-02): a table with its own rules script now uses it in the browser too, instead of silently falling back to the basic
  rules. `docs/project/REWRITE_LOG.md`, part 11.
- **Image size when exporting** (2027-01-01): EXPORT menu, full, three quarters, two thirds or half, with the height in pixels. On a mini PC with a
  600x1024 screen, half size gave 6-21% more FPS on one table. The originals never change. `docs/project/REWRITE_LOG.md`, part 9.
- **Separate drawing thread turned off** (2027-01-02): a game closed while opening its menu. It was added on 2027-01-01 and is experimental in Godot.
- **Game menu** (2027-01-02): 60, 55 or 50 FPS chosen by the player, long pages scroll with a finger, the flipper buttons or the arrow keys.
- **Export** (2027-01-02): a warning with Cancel before replacing a game already exported; the Linux export also writes `cabinato.json` with the menu colours. `docs/project/REWRITE_LOG.md`, part 10.
- **Faster multiball** (2027-01-01): on a mini PC one table with 7 balls went from 26.5 to 19.1 ms per frame, three others are 13-20% faster. A steady
  60 FPS in multiball is not reached yet. The VPX engine is unchanged; every change has a switch: `docs/project/REWRITE_LOG.md`, part 8.
- **Credits and licences** (2027-01-01): each table keeps its own, in both editors and inside every exported game.
- **Faster tables on small PCs** (2026-12-29): during a game our five tables went from 21-58 to 39-86 average FPS on a mini PC. The physics
  code is unchanged and test games are the same line by line. Details and switches: `docs/project/REWRITE_LOG.md`, part 7.
- **High scores** (2026-12-29): each table keeps its own list of 11 places, without internet.
- **Browser export** (2026-12-29): same code as Linux, only for trying tables. The heaviest table runs at 45 FPS on our laptop.
- **PRO mode tested by building a whole table** (2026-12-29, Linux only): table scripts in GDScript, coin and START, Check with automatic
  fix (F7), Collision view, Licences tab, game menu, decals, OBJ and GLB import, Godot project export. Subways, placed balls, visible kicker
  holes and lights that start on now work. The VPX C++ engine is unchanged. Existing tables, if prepared again, may look slightly different.
  Details, faults and what is not tested yet: `docs/project/REWRITE_LOG.md`, part 6.
- **Technical map** (2026-12-29): `MAPPA/INDEX_EN.md` tells which file to open for a problem or a change.
- **PRO mode: a Visual Pinball table editor inside TPS** (2026-12-28, first version, Linux only). The new "Modalità" button switches between
  the simple editor, which keeps all its tools, and PRO. PRO opens or creates a Visual Pinball table folder (`table.json`), shows it from
  above and edits 20 kinds of parts, materials, images, sounds, collections and the VBScript. It then photographs the parts from above and
  builds a 2D table that TPS plays and exports with the VPX physics. Not in the pictures yet: decals, text boxes, score reels, animated
  opacity of additive parts, colour grading. No VPX icon or window is used; sources: `docs/licensing/SOURCE_PROVENANCE.md`.
- **Editor at rest uses much less power** (2026-12-28): on our PC, idle CPU went from 36% to 8% of one core.
- **Safer Linux export** (2026-12-28): Godot 4.7.2 can crash while importing many files at once, so the export now imports one file at a
  time and tries again after a crash. Images that a 2D game never opens are left out and listed in `LEGGIMI_ESPORTAZIONE.md`.
- **Mesh targets** (2026-12-28): their edges now follow VPX `hittarget.cpp`. This also changes tables made in the simple editor.
- **Table mechanisms rewritten** (2026-12-27): the VPX script library `core.vbs` is gone. Timer, magnets, spinning disc, captive ball,
  impulse plunger and lamp mapping are now our own code (`scripts/core.vbs`, `scripts/tps_*.vbs`). Log: `docs/project/REWRITE_LOG.md`.
  Check: `tests/prova_meccanismi.sh`.
- **Only our own or freely licensed code left** (2026-12-28): FlexDMD, B2S, PUP, WMP and every other VPX plugin removed. Our own score
  display, `controller.vbs`, default values and nudge take their place. Differences: `docs/project/REWRITE_LOG.md`.
- **Smaller exported games** (2026-12-28): a Linux game is built in an empty folder from the list of files it needs; the editor no longer
  ends up inside. The export stops if a file is missing or unexpected.
- **Built-in part images removed** (2026-12-28): parts use the simple Godot drawing.
- **Linux only for the native library** (2026-12-28): the old Windows, ARM and Android libraries were removed, because they were built before
  the rewrite and still contained the removed code. They stay only in the git history.
- **Start-up script rewritten** (2026-12-27): `scripts/controller.vbs` is now our own code, only what new tables need (`LoadEM`, `DOF`,
  `SoundFX`, `SoundFXDOF`). No ROM, PROC or registry functions. Same sounds on our five tables (`tests/banco_suoni.tscn`).
- **Two physics engines, never mixed** (2026-12-27): each table uses either the VPX engine or the editor's own engine, chosen in the
  editor. With the VPX engine, magnets, wells and spinning discs are moved only by the table script; without a script they stay still and
  a warning says so. Before, the editor's field physics could push the ball inside the VPX engine. On systems without the script engine
  (Windows, ARM, browser) these fields do not work with the VPX engine.
- **ROM tables are no longer supported** (2026-12-27): PinMAME and the machine scripts were removed. TPS is for new tables.
- **VBScript engine included** (2026-12-27): `libwinevbs`, with source and licences, so table scripts run from a clean download.
- **Mechanical sounds** (2026-12-27): 71 clips from free recordings, switched on per table with `"suoni_meccanici": "tps"`. An exported
  game now carries only the sounds its table script names.
- **CI tests** (2026-12-27): run all test suites on pushes to every branch, in addition to pull request events; run the
  window-based acceptance suite at a fixed 60 FPS so frame-timed animation checks are deterministic.
- **Loading bar** (2026-12-26): while a table opens, a bar under the loading message follows the real loading steps, using the times
  measured the last time that table was opened. Linux desktop, in Godot and in exported games; no change to opening time.
- Script converter P2 (2026-12-06): sounds played from inside script rule subroutines are hooked to our rules (lock
  count voices, lock lit, multiball, jackpot, super jackpot, bank completed), with If/Select branches matched to what
  the game decided and DMD voice arguments; a voice inside a condition the game cannot evaluate stays silent and is
  listed with the reason. One sound per file per event; a new voice cuts the previous one. Per-Sub coverage report
  saved at import (`tools/copertura_script`).
- Rules: skill shot only in the launch window (and nothing else from that hit, like `Exit Sub`); super jackpot lit by
  the script condition (sum of the jackpot lights = 0); the jackpot light is really switched off when collected.
- **2026-12-05/06** – score display: one layout rule for all 8 styles (no overlapping text, digits never under the
  round buttons). Slingshots of imported tables: the rubber reacts with the VPX engine and script poses stay on
  screen for at least 3 drawn frames (checked on a real phone with photos taken by the game, `--prova_fionde`).
  Exported games carry the table as a binary file (raw bytes for images, fonts and engine data: 230 → 23 ms load).
  VPX engine library built for Linux ARM64 (Raspberry Pi 4/5 class, needs glibc 2.38+). Guided game
  (`tools/partita_guidata`, in-game `--partita_guidata`): rules-driven autoplay that found and fixed repeatable
  missions never rotating, missing kicker heights and wrong script return kicks. First piece of the modular script
  converter: one VBScript reader (tokenizer + tree) with a summary of unknown constructs and sound calls. Honest
  sensor text for ramps that were not imported, real ball height with the editor engine, readable Missions tab.
  Larger open tasks for contributors: `docs/project/OPEN_TASKS_FOR_CONTRIBUTORS.md`.
- **Script hole returns** (2026-12-03): a kicker whose table script destroys the ball and, through timers, creates
  and kicks it from another kicker now does the same natively: the VPX engine creates the ball inside the target
  kicker and kicks it as VPX `Kicker::CreateSizedBallWithMass` / `KickXYZ` do (GPLv3+), the ball is not counted as
  lost; the editor engine moves it between the two kickers. Fixes the ball rolling back down a ramp on the pilot table.
- **Ball seen through see-through parts** (2026-12-03): bakes with a transparency map (`trasparenza.bin`,
  `distanza_opaca.bin`) hide the VPX ball and its shadow under opaque parts and show it at (1 - opacity) under plastics;
  bakes without the map behave as before. A part above the ball top hides the ball completely (no faint ball left under it).
- **Script-driven parts in both engines** (G6, 2026-12-02/03): parts switched on/off by the script during play,
  two-sensor doors, timed returns on game time, ramp start heights that stay repeatable on regeneration.
- **Imported tables play better**: slingshots, spinners, gates and rollovers react with the VPX engine (animation,
  light, sound, points); slingshot rubbers animate with the editor engine too; imported triggers count both ways (the
  plunger-lane exit opens); missions keep the events of the start-of-ball pause; raised flashers are drawn above the
  ball; the next ball is born only when the plunger lane is free (LANE-001).
- **Phones and small boards**: lighter light direction (PERF-007), 720-wide drawing sheet on ARM (PERF-006), start-up
  memory peak 390 -> 224 MB (MEM-002), table weight check with traffic lights (PERF-007b), touch launcher in the lower
  right corner only (TCH-001).
- **One-command test run** `tools/prova_tutto.sh` (8 suites + ball tools, verdict lines only, `--seme=N`).
- **Licence audit LIC-005**: SPDX header in every source file of ours, file-by-file register
  (`docs/licensing/FILE_REGISTER.csv`, `LICENSE_AUDIT.md` §8).
- **VPX import of script parts** (`editor/azioni_script_vpx.gd`): parts that the table script flashes, shows in steps
  (slingshot poses), rotates, shakes or attaches to a flipper become native playfield images with these actions; the
  script is only read as text. New image options: appear for a moment (with a delay), rotation speed, frames, follow a
  flipper, several trigger parts. The census has a new category "fermo" (image without its action, with the reason).
- **Images on the playfield that show/hide and move** (element catalogue B2, B3): "when it shows in game" uses the
  same rules as playfield lights (hidden / visible / blinking); two new toy reactions, *rotate by an angle* (around a
  pivot) and *move by an offset*, that stay or come back after a time. Tests in the mission-block and acceptance suites.
- **Element catalogue** (`docs/project/ELEMENT_CATALOGUE.md`): every VPX part type and script behaviour with its
  native element, design / import / test status and priority.
- Native library built with **godot-cpp 10.0.0** (MIT, Godot 4.5 API): the rare crash at exit after the first
  import on Godot 4.7 did not happen in 4 of 4 install tests (before about 1 in 4).
- **Whole VPX engine in C++** (`MotoreVPX`): ball, flippers, plunger, spinners, gates, kickers, targets, triggers,
  bumpers, slingshots and the 1 ms cycle run in C++ with the original VPX classes (kd-tree search included); used
  only when every part of the table is supported, GDScript fallback otherwise (`MOTORE_VPX_MONDO=0`). Same results as
  the GDScript engine; pilot table on a PC: 0.012 ms of computing per game ms, peak 1.3 ms per frame (before 0.18 /
  6.9 ms). New speed tool `tools/velocita_vpx.tscn`; the bench prints which engine runs.
- **Versioned bake package**: manifest `pacchetto.json` (schema, version, SHA-256 of every file) and a check before
  every bake import with a readable result «riuscita / con avvisi / parziale / non riuscita»
  (`editor/pacchetto_cottura.gd`, spec `docs/BAKE_PACKAGE_FORMAT.md`, test `tests/test_pacchetto.tscn`, in CI).
- Licence audit: component register A/B/C/D (`docs/licensing/LICENSE_AUDIT.md` §7).
- **Original VPX C++ code in the native part**: `motore_cpp/vpx_originale/` compiles the GPL VPX hit objects
  (`collide.cpp`, `collideex.cpp`, `hitball.cpp`, `math.cpp`, unchanged) with our own replacement headers; default for
  the static shapes and wire lines (`MOTORE_VPX_ORIGINALE=0` = previous translation). Bench: same results as the
  translation (same separation time from VPX in every shot). New bench output: separation time. Libraries rebuilt for
  Linux, Windows, Android arm64.
- Plunger: the defaults used without an analogue plunger are now derived only from GPL VPX files
  (`docs/licensing/VPX_ENGINE_PORT.md`); behaviour unchanged (plunger bench 0.1-0.2 mm).

## 0.36.1 – 2026-11-29
- Ready-to-use editor packages (Windows, Linux) start the plugin's editor scene (`res://addons/pinball_editor_2d/editor/editor.tscn`).
- Release workflow: attaches the packages also when the release page already exists.
- CI: workflow file fixed (a step name with a colon).

## 0.36.0 – 2026-11-29 – Godot plugin
- **Godot editor plugin**: the project is now an addon, `addons/pinball_editor_2d/`. Enable it in Project Settings →
  Plugins: a "Pinball" main-screen tab with the whole table editor, Project → Tools menu items, autoloads added and
  removed by the plugin, `@tool` editor scripts, editor code separated from game (runtime) code. The repository is
  also a demo project. Install test in a brand-new project: `tools/prova_plugin.sh`.
- **VPX engine, native part**: C++ GDExtension (`motore_cpp/`, class `StaticiVPX`) for the hit tests of the static
  shapes, with automatic fallback to GDScript. Same results on the bench, up to 8-9 times faster on the hardest
  shots; libraries for Linux x86_64, Windows x86_64 and Android arm64.
- **VPX engine**: kickers (`kicker.cpp`) and hit/drop targets (`hittarget.cpp`) rewritten; the bake writes which
  hit shapes fire events.
- **Game on the VPX engine** (`motore/tavolo_vpx.gd`) with the "VPX physics" switch in the table panel.
- New tests: VPX kicker and target tests, engine switch tests, plugin install test.
- Docs: new README, feature inventory (`docs/project/PROJECT_STATE.md`), `llms.txt`, `CITATION.cff`.
- Public identity: Themelooh (themeloohgames@gmail.com).

## 0.31 – 0.35 (development, published together with 0.36)
- **VPX physics engine in Godot (0.36-dev)**: `motore_vpx/` is a faithful GDScript translation of the GPL
  files of VPX physics (ball, hit objects, flippers, spinners, gates, plunger, 1 ms step), checked against shots
  played by VPX itself. How it was done, by whom, and with which licence checks: `docs/licensing/VPX_ENGINE_PORT.md`.
- **Project memory** for people and AI agents: `docs/START_HERE.md`, state, decisions, roadmap, task board, session
  log and handover in `docs/project/`; licence audit and provenance in `docs/licensing/`; VPX research in
  `docs/research/`; test matrix, physics and performance tests, benchmarks in `docs/testing/`.
- **Licence guard** (`tests/test_licenze.tscn`): fails if a source file names an external pinball project or has a
  foreign licence header without a row in `docs/licensing/SOURCE_PROVENANCE.md`. Runs in CI.
- **VPX licence list**: `tools/classifica_licenze_vpx.py` classifies every file of a VPX checkout (GPLv3+, own
  licence, old licence, third party); result for VPX 10.9.0 commit `5779a6f` in `docs/research/vpx_files_licences.csv`.
- **Physics tests of the brief** (`tests/test_fisica.tscn`): free fall, wall rebound (straight and 45°), corridor,
  bumper, flipper, ramp, ramp over a bumper, X crossing, corner with many collisions, thin wall up to 6000 mm/s,
  repeatability; each run writes a CSV trace. Runs in CI.
- **Performance monitor** extended: min FPS, true 1 % low, frame time p95/p99, stutter, render CPU/GPU time, max
  physics time, collision pairs, video memory, pieces, lights, safety interventions, JSON report.
- **Two new ready-made tables** in the New window: *Dimostrativo* (crossing ramps, wire ramp, conveyor, spinners,
  lights, 11 ready missions, attract mode) and *Luci* (30 lights, the 4 ready light shows, lights on hits). With
  «Solo zona bassa» and «Classico» they replace the VPX sample tables, which can't be used (no licence).
- **Five benchmark tables** (`tavoli/benchmark/`, built by `tools/crea_benchmark.sh`) and `tools/benchmark.sh`.
- VPX table importer (`.vpz` / pack), drain hole type, moving bar (gate on a hinge), tooltips for every piece,
  Ctrl+click selection, protected background image, renewed Levels tab, mission events for territory modules.

## 0.30.0
- **Crossings between ramps, wire ramps and belts**: every path can pass OVER, pass UNDER or cross at the SAME
  HEIGHT when it meets another one; the editor builds smooth climbs and descents automatically (the heights you drew
  are never changed: the game uses an extra play profile). Every crossing has a marker on the table and its own
  panel: choose who passes over or under, same height, or **connected** (the ball can change path, with a diverter:
  alternate, always, never or controlled by missions). Manual choices always win and survive rule changes and moves;
  "back to automatic" restores them. Conflicts are shown, never decided by the editor.
- Raised playfields: when a ramp crosses the closed edge, the editor proposes the gap.
- CHECK shows problems in three levels (error, warning, information); clicking a line opens the crossing.
- Engine: mid-ramp junctions (the ball can switch to another ramp at a crossing).

## 0.29.0
- **Mouse handles for every piece**: rotate (Ctrl = 15° steps), scale, widen and lengthen gates, targets, spinners,
  sensors, lights, walls and ramps directly on the table (one undo step per drag).
- **Gap in a wall** (✂): remove a stretch of a wall where you click, also on curved stretches, and put a gate, a
  spinner or a target in it, already turned like the wall.
- **Gap in the edge of a raised playfield**: draw the playfield closed, then open a gap and attach a ramp or a
  belt going up or down; the ball really leaves the playfield through the gap in the game.
- Lights: a new light takes shape, size and colour of the last one you changed.
- Colour picker: can be moved (title bar), reopens where you left it and shows the recent colours.
- The table view no longer jumps back when you select another piece; scroll bars on the table view.
- Very large images on the table (larger than the playfield) keep their handles inside the view.
- Window title shows the right version.

## 0.28.0
- The Finish/Cancel bar for walls, ramps and belts stays still in the free space beside the table.
- Images: side handles change only the width or only the height; locked items can be selected again.
- Wire ramps: three steel wires, spaced brackets with bolts, soft shadow.

## 0.26.2
- Release packages fixed: the 0.26.1 packages contained by mistake a copy of the Godot download used by the
  build machine (about 78 MB more, nothing else changed).

## 0.26.1
- All public texts in English (repository documents, and the README, credits, build and AI instructions
  written by the editor into every released pinball).
- English quick-start guide (`docs/USER_GUIDE.md`).

## 0.26.0 – first public version
- Ready-to-use editor packages for **Windows** and **Linux** (official Godot binary + editor + launcher), built
  automatically for every release.
- Games exported and released for **Windows, Linux, Raspberry Pi and Android** (Android only with confirmation).
- Export templates installed from the editor (official download, SHA-512 check).
- Official open source release: code under GPL-3.0-or-later, pinball content under CC BY-SA 4.0.
- **Official release** of pinballs: game + public source repository + licences + credits + licence manifest +
  build instructions + AI instructions, with the game compiled from the exact published commit.
- Licence registry for every resource (author, source URL, licence, modifications, limitations) with compatibility
  check.
- Community files: contributing guide, code of conduct, security policy, issue and pull request templates,
  automatic tests on every pull request.
- Everything from the earlier internal versions (0.1–0.25): editor, physics, missions, lights, sounds, images,
  checks, guided first pinball, themes, phone preview, promo video, Godot project export.
