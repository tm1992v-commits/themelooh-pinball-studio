# Project state and feature inventory

*Snapshot of the real state: what IS, not what we want. Updated at the end of every session.*

## Identification
| Item | Value |
|---|---|
| Project | Pinball Editor 2D – Godot editor plugin |
| Version | 0.36.1 (plugin, released) · 0.37-dev in progress |
| Godot | 4.7.2 (works from 4.5: the native library targets the 4.5 extension API) |
| Licence | GPL-3.0-or-later (code), see `LICENSE` and `docs/LICENSING.md` |
| Last update of this file | 2026-12-29 (PRO mode: see `REWRITE_LOG.md`, part 6) |

## CI
`.github/workflows/test.yml` runs all 12 test suites for pushes to every branch, as well as pull request events. The
window-based acceptance suite uses a fixed 60 FPS for deterministic frame-timed animation checks.

## Status legend
NOT_STARTED · PLANNED · IN_PROGRESS · IMPLEMENTED (works, not fully verified) · TESTED (automatic tests run and
passed) · PARTIAL · BLOCKED · DEFERRED. TESTED does not mean that a human has play-tested it.

## How this inventory was made (2026-11-29, updated 2026-12-01)
Every feature below was checked against the code and against the automatic test suites, which were run for real
(`docs/testing/TEST_MATRIX.md`). A feature counts as TESTED only if a test exercises its behaviour, not just because
a button or a script exists. Physics features of the VPX engine are also compared with shots recorded in Visual
Pinball X on a private study table (numbers in `docs/licensing/VPX_ENGINE_PORT.md`; the study table itself is not
published: it is third-party content).

## Godot plugin
| Feature | Status | Files | Tests | Limits / next |
|---|---|---|---|---|
| Install as an addon, enable/disable in Project Settings → Plugins | TESTED | `addons/themelooh_pinball_studio/plugin.cfg`, `plugin.gd` | `tools/prova_plugin.sh` (enable, disable, re-enable in a clean project) | – |
| "Pinball" main screen inside the Godot editor (full table editor) | IMPLEMENTED | `plugin.gd`, `editor/editor.tscn` | plugin test (screen created and freed) | the editor UI was written as a stand-alone window: some dialogs are large |
| Autoloads (Parametri, Audio, Comandi) added/removed by the plugin | TESTED | `plugin.gd` | plugin test | – |
| Project → Tools menu: play the open table, check it, guide | IMPLEMENTED | `plugin.gd` | – | – |
| Editor-only code separated from runtime code | IMPLEMENTED | `editor/` (tools) vs `motore/`, `motore_vpx/`, `grafica/`, `audio/`, `scenes/` (runtime) | exported games run with the plugin off | a few runtime helpers still live in `editor/` (TD) |
| Stand-alone mode (the old program) | TESTED | `scenes/`, `editor/editor.tscn`, `avvia_editor.sh` | all suites | kept for people without the Godot editor |

## Table editor
| Feature | Status | Tests | Limits / next |
|---|---|---|---|
| Commands, undo/redo, save/open (`.pinproj` folder, `.tavolo` text file) | TESTED | editor | – |
| Selection, multi-select, handles, mirror, align, groups, lock/hide, ruler | TESTED | editor | – |
| Point shapes with curves (walls, rubbers, slingshots) | TESTED | editor, motore | – |
| All pieces: flippers, bumpers, slingshots, targets, drop targets, spinners, gates, kickers, scoops, diverters, doors, captive ball, magnets, plunger, moving bar | TESTED | collaudo | – |
| Ramps, wire ramps, conveyor ramps, linked ramps, raised playfields, gaps | TESTED | collaudo, editor | – |
| Crossings over/under/joined | TESTED | editor (14 crossing tests) | – |
| Missions with blocks (event → condition → action), mission templates | TESTED | mattoncini | – |
| Light and sound direction, light shows | TESTED | collaudo | no flasher/bloom piece |
| 3D-look drawing and bake, own images, image library | TESTED | collaudo, editor | – |
| CHECK: gaps, stuck-ball hunt (300 balls), shot tracer, heat map | TESTED | editor | – |
| Guide, help on hover, simple/pro mode, AI command line (`comandi_ai`) | TESTED | editor | – |
| Physics engine switch per table ("VPX physics") | TESTED | editor | only for tables imported from a VPX bake |

## Physics engines
| Engine | Status | Tests | Notes |
|---|---|---|---|
| Editor engine (Godot `RigidBody2D`, own rules) | TESTED | motore, fisica, collaudo | default for tables made in the editor |
| VPX engine in GDScript (`motore_vpx/`): ball, static hit objects, flippers, plunger, spinners, gates, kickers, hit/drop targets, triggers, bumpers, slingshots, 1 ms step | TESTED | motore (VPX tests on a table built in the test), bench `tools/banco_vpx.tscn` | faithful translation of the GPL VPX files; see VPX_ENGINE_PORT.md |
| VPX engine native part (C++ GDExtension: `StaticiVPX`, whole engine `MotoreVPX` with the original GPL files of VPX) | TESTED | bench: same results as GDScript; pilot table 0.012 ms per game ms on a PC | used only when every part of the table is supported; Linux, Windows, Android arm64 libraries; Raspberry Pi: GDScript fallback until built on the device |
| Game on the VPX engine (`motore/tavolo_vpx.gd`) | TESTED | editor (switch), 5-minute automatic game | magnets, turntables and other table-script toys are not reproduced yet. Since 2026-12-02: the next ball is born only when the plunger lane is free (LANE-001); engine data read in blocks and no Godot wall bodies (MEM-002) |

## Import and export
| Feature | Status | Tests | Limits / next |
|---|---|---|---|
| VPX table converter (open "pack" format) | TESTED | editor | only tables you have the right to use |
| Baked graphics import from our VPX 2D export (flat top view, moving-part sprites) | TESTED | editor | new layers of script-driven parts are baked but not used in game yet (IMP-001) |
| Lights of imported tables drawn by Godot: light masks atlas ≤ 2048 px, VPX light logic `LuciVPX` (GPL `light.cpp`/`bulb.cpp`), general illumination as real lights, large lights and flashes | TESTED | editor, `tools/prova_luci_vpx.gd` | `LuciVPX` library built for Linux only so far (NAT-001) |
| Import census (`editor/censimento_vpx.gd`, `tools/censimento.gd`): every part of the original table reported, MISSING with the reason | TESTED | editor | pilot table: 0 missing after the new bake |
| Export PC / Linux ARM64 / Android / Windows | TESTED | rilascio 44, pacchetto 33 | exported games carry the table as a binary file (V2: images, fonts and engine data as raw bytes; 9.4 MB, read in 23 ms on the pilot table); the project keeps the readable text file |
| VPX engine library for Linux ARM64 (Raspberry Pi 4/5 class) | BUILT, NOT RUN | – | cross-built 2026-12-05 from the same source; needs glibc 2.38+ (Raspberry Pi OS based on Debian 13 or newer); never run on real hardware yet |
| One-click VPX import (VPX → plugin) | PLANNED | – | needs a small VPX-side command; see ROADMAP |

## What is missing (honest list)
- Full use of the new bake layers in game and native show/hide and move-on-event actions (IMP-001); the full list of gaps is in `ELEMENT_CATALOGUE.md`.
- Magnets, turntables and other table-script devices of VPX tables (the VPX script library is not GPL: they must be
  written by us and measured, never copied).
- Speed on a Raspberry Pi 4 class board with the VPX engine: not measured yet (no hardware). Phone: 59.7 FPS on 2026-12-02.
- Realistic pre-rendered pieces (see `docs/project/ROADMAP.md`, "Ultra-realistic 2D").

## Last test run (real)
See `REGRESSION_STATUS.md`.
