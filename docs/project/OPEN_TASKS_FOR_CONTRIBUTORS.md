# Open tasks for contributors (help wanted)

*Written 2026-12-05. These are the larger pieces of work that the maintainers will NOT tackle right now: the current
focus is on essential features, simple fixes and the stability of the editor. Each task below says what to build,
how it should work, which problems must be solved, and what "done" looks like. Pick one, open an issue saying you
are working on it, and read `CONTRIBUTING.md`, `docs/START_HERE.md` and `docs/project/ARCHITECTURE.md` first.*

Ground rules for every task (they are not negotiable):
- **Licences.** Only our own code, or code under GPLv3-compatible licences. From Visual Pinball X only files that carry
  the `// license:GPLv3+` line may be used (see `docs/licensing/VPX_ENGINE_PORT.md`); `core.vbs` and other VPX files
  without that line are never used, not even as a model. No third-party tables, images, sounds or fonts in the
  repository. Every new file gets an SPDX header and a line in `docs/licensing/SOURCE_PROVENANCE.md`.
- **No guessed physics.** Values come from measurements (VPX bench, real devices), or are written down as ESTIMATE.
- **Light enough for small devices.** Targets: 60 FPS on a mid-range Android phone and on a Raspberry Pi 4 (1 GB).
  No per-frame drawing of complex shapes: graphics are pre-rendered images, recomputed only on change.
- **No regressions.** `tools/prova_tutto.sh` must stay green; add tests for what you build.

Task codes refer to `docs/project/TASK_BOARD.md` and the element catalogue `ELEMENT_CATALOGUE.md`.

---

## 1. Ramp and wire-ramp graphics from pre-rendered parts (GFX-RAMP)
**What.** A simple, intuitive way to create and customise the look of ramps and wire ramps in the editor, without
drawing them by hand and without real-time 3D.

**How it should work.**
- The user draws the ramp path by points (as today for the ramp shape) and picks a style: plastic (colour,
  transparency), metal sheet, wire ramp (2, 3 or 4 wires), with or without side walls.
- The editor assembles the ramp image from a small library of pre-rendered pieces (straight piece, curve, start
  flap, end, wire supports) rendered once in 3D from above with fixed light, then cut into tiles.
- The assembled image is "baked" into a texture when the user saves: no 3D in the game, the image matches the
  collision shape exactly, and height/transparency maps are written next to it (same format used for VPX imports,
  see `docs/BAKE_PACKAGE_FORMAT.md`), so the ball passes correctly above and below.
- Colours and transparency changeable afterwards without re-rendering (tint + alpha on the baked tiles).

**Problems to solve.** Seamless joins between tiles along curves (bending or slicing tiles along the path); correct
lighting direction after rotation; the "ramp going up" perspective in a top-down view; texture size limits (atlas
pages ≤ 2048 px for the Raspberry Pi); a free licence for every rendered piece (our own Blender renders are ideal).

**Goal.** Anyone can make a good-looking ramp in a few clicks; imported VPX metal ramps that today exist only in 3D
(they are not shown in 2D and do not rotate) can be rebuilt the same way.
**Done when.** Ramp styles in the editor, baked image + height/transparency maps, ball above/below correct, test
table with straight, curved and crossing ramps, 60 FPS on the bench.

## 2. Choose what to import from VPX (IMP-005)
**What.** One import window with tick boxes: table shape, piece families (walls, rubbers, ramps, wire ramps,
targets, kickers, flippers, bumpers, spinners, gates, sensors, plunger), VPX physics data, baked graphics, lights,
script parts.
**How it should work.** The baking tool (VPCommunity Export2D) bakes everything, each family as its own labelled
layer; the editor takes only the ticked parts. Examples: only the measurements; only the bumpers; physics and
objects without any image (the table then plays with the editor's own look).
**Problems to solve.** Re-importing a family without losing what the user changed in the editor; ramps, wire ramps,
plastics and the bare playfield must become separate layers in the bake; a warning when a piece edited in the editor
no longer matches the baked VPX physics.
**Done when.** Each tick imports only its part; a table imported without graphics plays correctly.

## 3. Measured equality with VPX (phase C: CMP-001, BEN-001, PHY-004)
**What.** Prove with numbers that an imported table looks and plays like in VPX.
**How it should work.** Reference screenshots from VPX in the same game states (attract, ball in play, multiball);
an automatic comparison zone by zone; a repeatable VPX bench (reset every part and the random state between shots)
to compare ball paths; measure the editor engine at 240 vs 480/1000 physics steps per second.
**Problems to solve.** Making VPX deterministic between shots; aligning the top-down 2D view with VPX's camera;
deciding a threshold per zone. Tune only where the measured difference is large.
**Done when.** Differences under the threshold, or explained in writing.

## 4. Script behaviours still declared but not played (SCR-002)
**What.** The importer reads VPX table scripts (never executes them) and turns recognised patterns into our own
building blocks. Some patterns are recognised but not yet playable: random award (mystery), extra ball from a
random award, "follow the lights" games, some target-bank raises, a few lights written only inside timers, DMD
text content, and game modes written in other forms than the pilot table's.
**How it should work.** Each pattern becomes a reusable block (see `docs/roadmap/SCRIPTS_AND_BLOCKS_STUDY.md`),
recognised on several study tables, with per-table adjustments in the editor (task 5 below gives the base system).
**Problems to solve.** Every table author writes scripts differently: recognisers must accept the common forms and
declare honestly what they skip. Tables whose rules live in a ROM (emulated machines) cannot be imported.
**Done when.** On at least three study tables the coverage report shows nothing recognisable left out.

## 5. Raised playfields and flashers (IMP-003, FLS-001)
**Raised playfields.** VPX walls placed on top of other walls (mini-playfields) are skipped today. The ball must be
able to reach them through ramps and play on them with the right height map. Done when a study table with a raised
playfield imports it and the ball can play there.
**Flasher piece.** A native piece: light + image + glow, flashed by events and by imported script effects. Must be
cheap: pre-made glow image, only its opacity changes. Done when it exists in the editor, in import and in tests.

## 6. Elements from an image (D2)
**What.** The user loads a picture of a piece (bumper, target, plastic) and the editor proposes the element:
outline → collision shape, image → its graphic, with a guided correction step.
**Problems to solve.** Outline detection on photos with shadows; turning an outline into a simple, valid collision
shape; scale. Must not use any model or data without a commercial-use licence.
**Done when.** Five kinds of pieces can be created from pictures and play correctly.

## 7. Complete CHECK before export and tests for multilevel tables (EXP-001, RMP-001/002)
**What.** The CHECK panel lists everything that can break a game: missing properties, broken links between ramps,
invalid shapes, missing images, pieces outside the table; plus a graph of ramp connections and mandatory multilevel
test tables. **Done when** every export problem found so far is caught by CHECK before exporting.

## 8. Editor usability (EDT-002, DOC-002, IMP-002)
- Properties panel grouped by category (shape, physics, graphics, lights, rules).
- One-click "Import VPX table" guided procedure that works on a table never imported before.
- An updated user guide with screenshots (English first; translations welcome, see `CONTRIBUTING.md`).

## 9. Performance and memory on small devices (MEM-003, PERF-007b, PERF-004, FX-001)
- **Binary table file in exported games** (text stays in the project): removes a ~200 MB memory peak when a large
  table file is read on start-up.
- **Table weight summary in the VPCommunity export** (same traffic lights the editor CHECK already shows).
- **Raspberry Pi 4 (1 GB) measurement**: frame time, memory, start-up; we do not own the hardware yet, contributions
  of real measurements are very welcome (`docs/testing/BENCHMARKS.md`).
- **Light effects** (reflections, ball shadow, contained glows) with levels off/min/normal, 60 FPS on phone and Pi.

## 10. VPX engine for tables drawn in the editor (long term)
**What.** Today the VPX-accurate engine works on imported tables; tables drawn in the editor use the editor engine.
A converter from editor pieces to VPX physical pieces would let every table use the same engine.
**Problems to solve.** Mapping each editor piece (with its options) to VPX objects without losing behaviour; keeping
the editor engine for devices where it is faster. **Done when** an editor-made table plays the same on both engines
within measured tolerances.

## 11. Ball returning from the top of the launch lane (LANE-002)
On some builds a full-power launch hit the top of the lane and came back (about 1 in 50 on the PC test). Record the
same shot in VPX and here, find where it bounces, fix only with a measured cause.
