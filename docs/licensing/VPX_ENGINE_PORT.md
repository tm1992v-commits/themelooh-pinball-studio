# How the VPX physics engine was ported to Godot

*Transparency note, written 2026-11-29. It describes what was actually done, step by step. Where something is a
guess or was not checked, it says so.*

## Who did what
- **Project owner and maintainer (TheMelooh):** asked for the work ("the Godot engine must be the same engine as Visual Pinball X",
  decision D-031, 2026-11-28), set the rules (GPL code only, same behaviour for every table, no fitted numbers), tests
  the result in play.
- **Claude (an AI assistant made by Anthropic), running in Claude Code** on the owner's computer, under the owner's
  direction: read the VPX source, wrote the GDScript translation, wrote the test bench, ran the comparisons and
  wrote this document.
- Nobody from the Visual Pinball X team took part in or reviewed this work. Mentioning VPX here does not mean they
  endorse it.

## What was taken from VPX, and under which licence
Source: Visual Pinball X 10.9.0, `github.com/vpinball/vpinball`, commit `5779a6f2` (2026-11-23).

VPX is **not** entirely GPL. Its `LICENSE` says a file is GPLv3+ only when its first line is `// license:GPLv3+`;
files without that line stay under an older MAME-like licence that forbids commercial use. So we did this:
1. **Only files whose first line is `// license:GPLv3+` were translated.** We checked every file listed below.
2. Each translated file is a **faithful translation** from C++ to GDScript: same formulas, same constants, same order
   of operations. It is **a derivative work of VPX** under GPL-3.0-or-later, not an independent rewrite, and it is
   credited as such (notice at the top of each file, `CREDITS.md`, `SOURCE_PROVENANCE.md`, the credits page of
   every exported game).
3. Files without the GPL line were **not translated and are not used as a source**. One case to declare: while
   porting the plunger, we first read four default values in `src/input/PlungerHandler.h` (a file without the GPL
   line). On 2026-11-29 every one of them was **re-derived from GPL files or from our own design**, so nothing in our
   plunger depends on that header any more (checked on our VPX base and on VPX master `aa9cd017b`):
   - *position with no analogue plunger = 0* (so the plunger reads its rest position): `StepOneMillisecond()` in
     `src/input/PlungerHandler.cpp` (GPL) resets the position to 0 every millisecond when no sensor is active, and
     `GetPosition(restPos)` returns `lerp(restPos, 1, 0) = restPos`.
   - *hit velocity with no analogue plunger = 0*: same file, `StepOneMillisecond()` resets the raw velocity to 0 and
     `GetHitVelocity()` returns `0.f` when no sensor is active (used by `src/physics/hitplunger.cpp`, GPL, only when a
     sensor exists).
   - *no external plunger override*: our engine has no such input (design choice; `SetExternalPlunger()` in the GPL
     `.cpp` is the only place it is switched on).
   - *"pull back and retract" off*: in VPX this is a player option read from the settings; its default lives in a
     file without the GPL line (`src/core/Settings_properties.inl`), which we do **not** use. Ours is off by our own
     product decision (keyboard and touch launch behave like a plain spring plunger).

| Our file (`addons/themelooh_pinball_studio/motore_vpx/`) | Translated from (all `// license:GPLv3+`) | What it does |
|---|---|---|
| `urti_vpx.gd` | `src/physics/collide.cpp`, `collide.h`, `collideex.cpp`, `physconst.h` | static hit objects: line segments, circles, vertical lines, 3D lines (ramp wires), points, triangles, polygons, planes, triggers, bumpers, slingshots |
| `palla_vpx.gd` | `src/physics/hitball.cpp`, `hitball.h` | the ball: wall collision, friction, spin, ball-to-ball |
| `paletta_vpx.gd` | `src/physics/hitflipper.cpp`, `hitflipper.h` | flippers: coil, end-of-stroke bounce, face/tip/base hits, contact |
| `pezzi_vpx.gd` | `src/physics/collideex.cpp`/`.h` (HitSpinner, HitGate, SwingLamina), `src/physics/hitplunger.cpp`/`.h`, `PhysicSetup` in `src/parts/gate.cpp`, `spinner.cpp`, `plunger.cpp` | spinners, gates (one-way wall, open/close from the script), plunger |
| `buca_vpx.gd` | `src/parts/kicker.cpp` (PhysicSetup, KickerHitCircle, KickXYZ, CreateSizedBallWithMass, DestroyBall) | kickers: capture, bevel slide (non-legacy), fall through, kick out, ball created in a kicker |
| `mesh_buca_vpx.gd` | `src/meshes/kickerHitMesh.h` | data only: positions and normals of the 216 vertices of the kicker hit mesh |
| `bersagli_vpx.gd` | `src/parts/hittarget.cpp` (UpdateAnimation, put_IsDropped, SetupHitObject), `DoHitTest` in `src/physics/collide.cpp`, target branch of `Collide` in `collideex.cpp` | hit targets and drop targets: drop, raise delay, dropped targets skipped by the hit test. VPX animates per frame; we step it every 1 ms (same speed): the drop ends within one frame of VPX |
| `fisica_vpx.gd` | `src/physics/PhysicsEngine.cpp` | fixed 1 ms step, earliest-hit loop, contacts, ball spin hack |

**Where the GPL status comes from, and its one limit.** All 17 source files used (the ones above, their headers, and
`src/meshes/gateWireMesh.h` for the gate sizes) carry `// license:GPLv3+` on line 1 at commit `5779a6f2`; we checked
each one. Their Git history shows that most of this code dates back to the Visual Pinball 8/9 import of 2010-02-24,
which was under the older MAME-like licence. The VPX team later relicensed it: their `LICENSE` says the files were
made GPLv3+ "by contacting the original authors, or otherwise code re-writes". We rely on that public statement, as
anyone using VPX code does; we cannot verify the individual permissions ourselves. If any of these files were ever
found to have been relicensed without permission, we would remove our translation of it.

**Changes from the original** (deliberate, listed so nobody has to guess):
- Language and names: GDScript, with Italian names for some variables and comments.
- Spatial search: a uniform grid instead of VPX's quadtree. It returns the objects near the ball, so hit results are
  the same; only the test order differs. Where VPX picks a random order, our order is also random, with a different
  random generator.
- A safety stop after 1000 iterations of the collision loop in one step (VPX limits time per frame instead).
- Input: the data comes from our bake file (`editor2d.json`), not from a `.vpx` file.

**Our own code** (not taken from VPX):
- `carica_vpx.gd`: builds the engine from our bake format.
- `script_vpx.gd`: recognises a few physics rules written in a table's script and redoes them in our code, for every
  table: the ball speed limiter, parts made solid or not by `Sub X_Hit / X_UnHit` (`Collidable`, gate `Open`).
  Table scripts are not GPL, so we look at what they do; we do not copy them.
- Magnets: the VPX script library that implements them (`core.vbs`) has no licence, so our magnet is our own law,
  tuned by measuring the original table.

## The game on the VPX engine (2026-11-29)
`motore/tavolo_vpx.gd` (our code) runs the game (rules, lights, scores, drawing, controls) on the rewritten engine for
tables imported from a VPX bake: the balls are moved by the VPX engine, flippers and plunger are the VPX ones, engine
events become game events with the editor part names, kickers kick with the numbers written in the table script
(`Name.Kick angle, force`, read as text). Switch: "VPX physics" in the table panel (`motore_fisico = "vpx"`). Default
stays the editor engine. 5-minute automatic game on the study table: 0 safety interventions. Speed on a PC (window,
automatic game, 20 s): editor engine 261 FPS average, worst 1% 132 FPS; VPX engine in GDScript 92 FPS average,
worst 1% 7 FPS (172 frames over 20 ms). Cause found: two hit targets of the study table are detailed 3D meshes
(440-800 hit shapes each, all tested by VPX too); near them one physics ms costs ~10 ms in GDScript. Removing or
simplifying those shapes would change the physics, so it is not done. Not tried on a phone yet.

## The native (C++) part: same physics, faster (2026-11-29)
`motore_cpp/src/statici_vpx.cpp` (GDExtension class `StaticiVPX`, GPLv3+) contains the hit tests of the static shapes
(line segments, circles, vertical lines, 3D lines of the wire ramps, points, triangles, solid polygons), translated
line by line from the same VPX files as `urti_vpx.gd` and kept equal to it: scalars are doubles and Godot vectors are
32-bit floats, as in GDScript. Everything else (ball, flippers, spinners, gates, plunger, kickers, targets, triggers,
rules) stays in GDScript. If the library for a platform is missing, or `MOTORE_VPX_SOLO_GDSCRIPT=1` is set, the engine
runs fully in GDScript: same physics, slower.
Bench, C++ against GDScript on the same 50 VPX shots: identical numbers on 48 shots; on 2 plunger shots 0.1-0.3 mm,
because the native shapes are tested before the GDScript ones and VPX resolves same-time hits by test order. Computing
time per game millisecond on the hardest shots: 2.41 -> 0.28 ms (ramps), 1.26 -> 0.20 ms (kickers). Game on a PC,
20 s automatic play in a window: 87 -> 175 FPS average, worst 1% 8 -> 41-46 FPS; no physics frame over 20 ms.
Built today for Linux x86_64 (others: see `motore_cpp/SConstruct`).

## Original VPX code compiled directly (2026-11-29)
Since 2026-11-29 the native part does not only contain a translation: it **compiles the original VPX C++ files**
(GPLv3+, copied unchanged) and calls their own hit tests. Folder `motore_cpp/vpx_originale/`:
- `vpx/`: `src/physics/collide.cpp`, `collide.h`, `collideex.cpp`, `collideex.h`, `hitball.cpp`, `hitball.h`,
  `physconst.h`, `src/math/math.cpp`, `math.h`, `vector.h`, `matrix.h`, `bbox.h`, `MeshUtils.h` - every file starts
  with `// license:GPLv3+` and is identical to VPX master `aa9cd017b` (checked by git blob hash on 2026-11-29);
  `vpx/core/def_fisica.h` is an extract of the GPL `src/core/def.h` (math helpers only, unchanged lines).
- `collegamenti/`: **our own** small headers in place of VPX's `stdafx.h` (which pulls the whole program: Windows,
  COM, player, renderer) and of the part classes. They declare only what the GPL files use. The VPX files without the
  GPL line (`parts/Collection.h`, `physics/cabinet/NudgeHandler.h`, `input/PlungerHandler.h`, the generated COM
  header…) are never opened or copied; the gate kinds use the numbers VPX writes in table data.
- `ponte/`: our bridge. The VPX hit objects (LineSeg, HitCircle, HitLineZ, HitPoint, HitLine3D, HitTriangle, Hit3DPoly) are
  built once when the table is prepared and tested with their own `HitTest`.
- `terze_parti/sse2neon.h` (MIT): used by VPX on ARM, compiled the same way here (Android, Raspberry).

It is the default; `MOTORE_VPX_ORIGINALE=0` selects our previous translation. Bench on the pilot table, same shots
recorded in VPX: **the original code and our translation give the same result**. The new bench column "separation"
(first millisecond in which our ball is more than 1 / 5 VPU away from the VPX ball) is identical in every shot for the
translation, the original code with or without the original wire lines, and the GDScript fallback (e.g. ramp 14 at
35 / 60 ms, long ramp 27 at 155 / 450 ms). The averages over long shots differ (3.1-4.5 mm on 23 shots) only by chance
after the separation, which is chaotic: they are **not** a precision gain. So the separation comes from the parts still
in GDScript (ball motion, contacts, flippers), the next ones to move to the original code. Computing time unchanged
(0.25 ms per game ms).
All test suites pass. Libraries built for Linux x86_64, Windows x86_64 (MinGW) and Android arm64; Raspberry Pi
(Linux arm64) still to build on the device. The GDScript fallback is still the translation.

## The whole engine in C++ (2026-11-29, evening)
Goal: **speed** on phones and Raspberry Pi (the precision was already that of VPX: the separation from the VPX shots
follows VPX's own random scatter, see above). The GDExtension class `MotoreVPX` (`motore_cpp/src/motore_vpx.cpp`)
runs the whole physics in C++, in `motore_cpp/vpx_originale/ponte/mondo_vpx.cpp`:
- **original VPX classes, compiled unchanged**: ball (`HitBall`), flippers (`HitFlipper`), playfield and glass
  (`HitPlane`), every static shape, bumpers (`BumperHitCircle`), slingshots (`LineSegSlingshot`), triggers
  (`TriggerLineSeg`, `TriggerHitCircle`, polygon triggers `Hit3DPoly`), spinners (`HitSpinner`), gates (`HitGate`),
  plunger (`HitPlunger`, `hitplunger.cpp`), kicker hole (`KickerHitCircle`: extract of `kicker.cpp` with only its three
  physics functions, unchanged, and the `kickerHitMesh.h` data), hit search (`HitKD`, `kdtree.cpp`, used for both the
  static and the moving parts; VPX uses a quadtree for the static ones, which needs a file without free licence; the
  kd-tree is a VPX option and finds the same colliders);
- **our container**, following the VPX algorithm step by step: the per-millisecond part of
  `PhysicsEngine::UpdatePhysics` and `PhysicsSimulateCycle` (flipper stop time, static counts, random order of static
  and moving tests, contacts for profiles 10.8 / 10.9, ball spin hack, `rand_mt_01` of VPX); `Gate::put_Open`,
  `Kicker::KickXYZ` / `CreateSizedBallWithMass` / `DestroyBall`, `Player::CreateBall`, the `PhysicSetup` of the parts,
  `HitTarget::UpdateAnimation` / `put_IsDropped` (every physics millisecond, as our GDScript version), the speed limiter
  of the table script (our code); events go back to Godot inside the step, as VPX script events;
- **stand-ins written by us** only from how the GPL files use them: plunger part, plunger sensor handler and launch
  input (`input/PlungerHandler.h`: our engine has no mechanical plunger sensor, so `hitplunger.cpp` runs its own
  "no handler" path: rest position, no hit velocity), kicker part, ball control (none). The VPX files without the GPL
  line are never opened.

`FisicaVPX` uses `MotoreVPX` **only when every part of the table is supported** (never half and half; `perche_gdscript`
names the first missing part); otherwise everything runs in GDScript. `MOTORE_VPX_MONDO=0` switches it off. The
GDScript balls, flippers and parts stay as mirrors: the game reads and writes them, the C++ world follows.
Results, PC, pilot table (60 317 colliders, everything in C++):
- tests: the same small tables in C++ and GDScript give the same path (at most 0.07 VPU apart in 3 s) and the same
  events; plunger launch, gate and spinner give the same result;
- bench against the VPX shots: flippers identical (0.00°), the separation from VPX at the same millisecond as before
  in the shots (VPX random scatter), average 3.4 mm on 23 shots (GDScript 3.9 mm, chaos after the separation);
  spinners, gates, plunger (0.2 mm) and targets of the same quality as the GDScript version;
- speed (`tools/velocita_vpx.tscn`, shots towards targets, bumper and spinner, 16 ms frames): **0.012 ms of
  computing per game ms, peak 1.3 ms per frame**; before (only hit tests in C++) 0.18 ms and 6.9 ms; all GDScript
  0.49 ms and 84 ms.
Not measured yet: phone and Raspberry Pi.

## Script hole returns (2026-12-03)
Some tables move the ball between two kickers with their script: one kicker destroys the ball and, after timers,
another kicker creates a ball and kicks it (on the pilot table: hole K9 -> K10 after 900 ms, kick angle 180, speed 5).
The script is never run: `motore_vpx/script_vpx.gd` reads it as text and records the pair, the total timer time and
the kick numbers (`ritorni`). The VPX engine then creates the ball inside the target kicker volume and kicks it with
the same steps as VPX `Kicker::CreateSizedBallWithMass` and `Kicker::KickXYZ` (`src/parts/kicker.cpp`, marked
`// license:GPLv3+`, rewritten in `motore/tavolo_vpx.gd`); the ball is not counted as lost. The editor engine moves the
ball between the two kickers of the table. Tests: 7 engine tests, `tools/prova_percorso_rampa`.

## Light sequences (2026-12-04)
Some tables animate a group of lights with a *light sequence* (`LightSeq`): the lights switch on and off one after the
other with patterns such as `SeqUpOn`, `SeqLeftOn`, `SeqBlinking`, `SeqRandom`. The table script starts them
(`Seq.Play SeqBlinking, 0, 5, 150`) and they end by themselves. This is table behaviour, not physics, but it was ported
the same way.
- **Translated from** `src/parts/lightseq.cpp` and `lightseq.h`, both with `// license:GPLv3+` on line 1 at commit
  `5779a6f2`/`aa9cd017b`; the two constants come from `src/core/stdafx.h` (GPLv3+): the queue holds 100 requests, one
  grid cell is 20 VPX units. Our file is `addons/themelooh_pinball_studio/grafica/sequenze_luci.gd`
  (`class_name SequenzeLuci`), a GDScript rewrite of: `Play` / `StopPlay`, the request queue, `UpdateAnimation`,
  `SetupTracers` (every On/Off animation VPX has), `ProcessTracer` (blink, random, line, circle, radar),
  `SetAllLightsToState`, `VerifyAndSetGridElement`, `TailLength` (the trailing lights switch off late), `Repeat`,
  `Pause` and the per-part update interval the script can change.
- **Kept as in VPX:** a request joins a queue of 100 and starts when the previous one is over, while `SeqAllOn` /
  `SeqAllOff` run at once; the end of the queue is `StopPlay`, so the lights go back to what the table rules say and
  the table's `<Seq>_PlayDone` routine can start the sequence again; positions are mapped on the same 20-unit grid,
  using the piece's centre and the table size.
- **Deliberately different:** VPX picks the lights of `SeqRandom` with a Mersenne Twister; we use our own generator
  with a fixed seed, so **the single random values cannot be compared with VPX**, only the number of steps
  (`Pause / UpdateInterval`) and the fact that two runs of the same table behave the same. The clock is a fixed step
  in milliseconds instead of one update per rendered frame: the step is the part's `update_interval`, which is what
  VPX itself uses to decide when the animation advances.
- **Nothing else is taken:** the light images, the drawing and the store of the light states are ours; a sequence only
  writes the state of the lights it owns, and the renderer paints them (one lit image per light, as before).
- **Reused, not copied, from our own code:** which sequence a table has, which lights its collection names and which
  script routine starts it are read from the table's open files and from the table script *as text*
  (`editor/sequenze_script_vpx.gd`, no VPX code); moments are classified by a general rule (wait/attract, tilt,
  effect, unknown), never by the name of a single table.
- **Tests:** the engine test suite replays hand-computed step lists (read from `lightseq.cpp`) for the directional,
  blinking, all-on/all-off and random animations, the queue of two requests, `StopPlay` in the middle and a table with
  no sequences; the editor suite covers the imported data and the removal command.

## How we checked that it behaves like VPX
1. **VPX as a black box.** Our local VPX fork (to be published with its source) has a measurement mode
   (`VPX_MISURA2D`, our own GPL code in `src/renderer/Export2D.cpp`): the real table plays scripted test shots and writes **numbers only** (ball position
   and speed every 1-5 ms, flipper/spinner/gate angle, plunger position). Our script `misura_2d.py` (not yet
   published) prepares the shots automatically for any table: flipper lift, rolling ball, ball sent at each bumper and
   slingshot, flipper shots, ramp entries, shots through every spinner and gate on both sides at two speeds, plunger
   pulled for 150/400/1200 ms.
2. **Same shots in our engine.** `tools/banco_vpx.tscn` replays every shot from the same start state and prints the
   distance between the VPX ball and ours, point by point. No number was tuned to make the results match.
3. **Results on the pilot table** (a third-party table used only for local tests, never distributed), 2026-11-28/29:

| Part | Result against VPX |
|---|---|
| Flipper angle over time (4 flippers) | identical (0.00°) |
| Ball rolling, two ramps | 0.0 mm |
| Flipper shots | 0.0 / 0.5 / 6 mm average |
| Other ramps | up to 4.5 mm |
| Bumpers, slingshots | 1-13 mm: VPX adds random scatter on these hits, so two runs of VPX differ too |
| Average over the 15 original shots | 5.5 mm |
| Spinner angle (10 shots) | identical (0.0-0.1°, same number of turns); ball 0.0-0.1 mm until it reaches bumpers |
| Gate | ball 0.1 mm; the angle differs in one shot after a same-time tie between the gate and its one-way wall, where VPX picks the test order at random |
| Kickers (8 shots: ball created in each kicker and kicked with the numbers of the table script) | 0.3 mm average (0.0-1.0 mm per shot) |
| Targets (14 shots at 7 targets, two speeds) | the 3 drop targets that fall in VPX fall here too, 2-10 ms apart (VPX animates per frame); none falls at low speed in either. Ball 0.0-10 mm in 13 shots. One shot crosses the table's turntable, which VPX spins from the table script (`core.vbs`, not GPL, never used): there the ball differs (66 mm) |
| Plunger (3 shots) | tip position identical (0.00-0.06 VPU); full launch to the top of the table 0.1 mm average |

4. The editor test suites stayed green after each step (licence guard, editor, engine, physics, mission blocks,
   release). The licence guard (`tests/test_licenze.tscn`) fails if any source file names an outside project without
   a row in `SOURCE_PROVENANCE.md`.

Known limits: speed was measured on a PC only (0.04-0.85 ms of computation per simulated ms), not yet on a phone;
kickers and drop targets are not ported yet; the engine is not yet used in exported games.

## The licence audit behind this
Before translating, a full licence audit of the VPX repository was made (2026-11-27, redone 2026-11-29):
- All 4,132 files scanned by a script (first line, SPDX tags, licence words, copyright lines, "based on / derived
  from" comments), with a manual check of every flagged case. Result: 906 files with the GPL line, 410 code files
  without it, 889 binary assets without a readable licence, 305 third-party files.
- The Git history (11,594 commits) was used to date the 410 files without the GPL line: 88 are certainly under the
  old licence (written before October 2020, or split or generated from such files). Most of the others were written
  later and are *probably* GPL under the VPX contribution rule, but the VPX team has not confirmed it. **We therefore
  treat every file without the GPL line as not usable** and never translate it.
- The licences of 13 libraries VPX downloads at build time were read in their own source at the pinned commits.
- Limits: this is a technical check, not legal advice. A few items remain open (the original C# FlexDMD, the ReactOS
  part of libwinevbs, some code snippets of unclear origin inside GPL files). None of them is used by our engine.

The detailed audit (file-by-file inventory, provenance of each file, method and commands to redo it) is kept by the
project owner and is available on request.
