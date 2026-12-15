# Session log

One section per session, newest at the bottom. Never rewrite past entries: add corrections as new lines.
Sessions before 2026-11-26 are summarised by version in `CHANGELOG.md` (0.1 → 0.33, 2026-11-23 → 2026-11-26).

---

## Session 2026-11-26 A – permanent memory and work plan
- **Time:** 2026-11-26, Europe/Rome.
- **Goal:** read the owner's two briefs (VPX integration upgrade; permanent memory between sessions), compare
  them with what exists, create the memory structure and the plan of the missing work.
- **Start state:** development `master` at `35792e6` (v0.33), clean working tree; public `main` at `5f0d0b5`.
- **Done:**
  - Created `docs/START_HERE.md` and the folders `project/`, `licensing/`, `research/`, `testing/` with every
    document of the brief, filled only with verified facts; open items are tasks in `TASK_BOARD.md`.
  - Recorded 26 decisions (`PROJECT_DECISIONS.md`), 13 milestones, ~45 tasks.
  - Recounted VPX licence headers by folder on the local snapshot (version 10.9.0): see `licensing/LICENSE_AUDIT.md`.
    The count differs from an earlier count of the same day (that one counted `.cpp` files only); the new count
    includes `.cpp` and `.h`.
  - Found and corrected a wrong sentence in `CREDITS.md` ("no line of VPX is included"): the table converter
    follows the VPX file format and field meanings (GPLv3+), recorded in `SOURCE_PROVENANCE.md`.
  - AI instructions now point to `START_HERE.md`.
- **Files created:** `docs/START_HERE.md`, `docs/project/*` (11), `docs/licensing/*` (3), `docs/research/*` (4),
  `docs/testing/*` (5). **Modified:** `AI_INSTRUCTIONS.md`, `CREDITS.md`, `docs/DEVELOPMENT.md`.
- **Tests run:** editor 338/338, motore 41/41, mattoncini 120/120 (no runtime code changed). Not run: collaudo,
  rilascio.
- **Problems:** VPX snapshot commit unknown; tests leak objects at exit (DBT-001).
- **Git:** the documents are **not in git yet**: the public documents folder has no history of its own and enters
  git only when the public copy is rebuilt and committed (MEM-003, needs OK). Code unchanged.
- **Next:** Block L (VPX-001, VPX-002, LIC-003) after the owner's go-ahead.

## Session 2026-11-26 B – Block L (licence foundation) and Block T (measuring tools)
- **Time:** 2026-11-26, Europe/Rome. Owner's go-ahead: "procedi a far funzionare l'editor come si deve".
- **Start state:** development `master` `35792e6` (v0.33); tag `prima-blocco-L-T` set there; work on branch `blocco-L-T`.
- **Done:**
  - VPX-001: local VPX copy identified as commit `5779a6f` (all 3007 `src/` files match the public git blobs).
  - VPX-002: `tools/classifica_licenze_vpx.py` + `docs/research/vpx_files_licences.csv` (1563 files A/B/C/E).
  - LIC-003: licence guard `tests/test_licenze.gd` (+ CI step); `SOURCE_PROVENANCE.md` now lists the 14 files that
    name VPX/VPE/MPF and what each refers to (ideas, numbers, UI text – no code taken).
  - PHY-001: `tests/test_fisica.gd` with the 11 cases of the brief (+ CI step), CSV trace per run.
  - PERF-001: `motore/misura_velocita.gd` extended (min FPS, true 1 % low, p95/p99, stutter, render CPU/GPU,
    collision pairs, video memory, pieces, lights, safety, JSON). It already existed since 0.23 (the state file of
    session A wrongly said NOT_STARTED – corrected).
  - PERF-002: 5 benchmark tables (`tavoli/benchmark/`, `tools/crea_benchmark.sh`), runner `tools/benchmark.sh`.
    First drafts of T2, T3, T5 trapped balls (horizontal conveyor, V of crossing ramps, rows of targets 24 mm apart):
    layouts fixed (ramps high to the exit, conveyor diagonal, targets on an arc > 36 mm apart) → 0/300 stuck each.
  - PC benchmark recorded in `docs/testing/BENCHMARKS.md`: physics ~1 ms/frame everywhere; T5 multiball worst 1 %
    at 51 FPS (redraw of targets/flippers, TD-9).
- **Tests:** licenze 5/5, editor 338/338, motore 41/41, mattoncini 120/120, fisica 27/27, rilascio 25/25, collaudo: see
  `REGRESSION_STATUS.md`.
- **Problems found:** A2 first criterion was wrong (with restitution 0.35 the correct out angle is ~70°, measured
  67.8°): test fixed, physics fine. D3 flipper spread confirmed 26 %.
- **Block B2 (same session):** VPX sample tables are excluded, so our New window covers them: blank → «Solo zona
  bassa», stripped → «Classico» (both already there), example → new **«Dimostrativo»** (`tavoli/modelli/demo.tavolo`),
  light sequences → new **«Luci»** (`luci.tavolo`); sources in `tavoli/modelli/sorgenti/`. Stuck-ball hunt: 0/600 and
  0/300. One trap found and removed on the way (conveyor end ~30 mm from a low, solid wire ramp; raising the wire
  ramp made it worse, moving the conveyor fixed it – also applied to benchmark T3). Manual updated. New editor tests
  for the two tables.
- **B2 tests:** a dangerous 24 mm gap (right bumper ↔ wire ramp) found by the editor check in «Dimostrativo» and T3:
  bumper moved 14 mm (gap 38 mm); hunt 0/600 on both. All suites: licenze 5, editor 345, motore 41, mattoncini 120,
  fisica 27, rilascio 25, collaudo 248.

---

## Session 2026-11-27 – baked VPX graphics in the editor (0.34-dev)
- **Time:** 2026-11-27 evening/night, Europe/Rome.
- **Goal (owner):** pilot conversion of a VPX table: bake its graphics top-down in VPX, import shapes + graphics into
  the editor, rebuild the mechanics in Godot; every improvement must work for all tables, not one.
- **Study table:** a third-party VPX table used **locally only** (never committed, never distributed).
- **Done (code, GPL):**
  - `editor/importa_cottura.gd` + command `importa_cottura` + menu "Import → Baked graphics from VPX": background
    cropped to the table (mm), "above the ball" layer as a locked decoration, frame images for flippers, spinners,
    gates, targets, bumpers, inserts and plunger, ball image, visible VPX flashers as decorations. Refuses
    perspective bakes. Fixed parts become `solo_fisica` (physics only; outline in the editor).
  - `grafica/cotto.gd`: frame format `e["cotto"]` and drawing; wired into `PittorePezzi.disegna`, `vista_2d.gd`
    (flippers, spinners, gates, targets, plunger, additive inserts, ball image) and the editor view.
  - Converter (`editor/importa_vpx.gd`): stores the VPX name (`vpx`) and exact size (`vpx_tavolo`); skips hidden and
    disabled flippers (script motors); ramps narrower than the ball become thin guide walls; walls/ramps entirely
    above the ball are skipped.
  - Engine (`motore/tavolo_fisico.gd`): solid walls that Godot cannot decompose into convex parts are split into
    triangles (before: no collision at all, the ball went through).
- **Bake:** VPX private build, profile `editor_dallalto.ini` (orthographic-like top view: FOV 1, inclination 0).
- **Tests:** editor 354/354 (+9), licences 5/5, engine 41/41; others re-running at the time of writing.
- **Git:** development branch `blocco-cottura-vpx` (see `git log`).
- **Next:** owner play test; 300-ball hunt on the study table; rebuild its rules with the rule blocks; moving ramp
  piece (script-driven ramp lift).


---

## Session 2026-11-28 – pilot table "Ombra": backglass, ball, lights from the script, new mission templates (0.34-dev)
- **Time:** 2026-11-28, Europe/Rome. **Code name:** the local study table is called **"Ombra"** in the editor and in
  the code (owner: never the third-party table name inside the editor).
- **Done (code, GPL):**
  - `editor/importa_tabellone.gd`: scoreboard background from an image or a VPX backglass (`.directb2s`, public XML
    with a base64 image); auto-found with the baked graphics only when the file name matches the table; otherwise the
    default scoreboard. Appearance panel: import, visible band (top/middle/bottom), remove. HUD draws it under a veil.
  - Ball: the table's own ball image (also when the script sets it) cut round; else the baked ball; else the generic one.
  - `editor/luci_script_vpx.gd`: reads the table script as text to give each light our own rule (always on, blink,
    hit piece, multiball/jackpot, mode running, ball save, extra ball); GI lights always on are added once to the
    baked background. Before, every light stayed dark during play.
  - **Bug fixed:** solid walls ("pieno") with a slingshot side did not kick (early return before the slingshot
    segments) – all VPX slingshots were affected. New engine test.
  - Mission engine: variants (a different challenge each time), mystery award, virtual lock + release = multiball,
    quick ball save (every lost ball returns for N s), real lock (prison) gives a new ball and locked balls no longer
    count as "in play".
  - Templates: Word, Battles, Lock & multiball, Mystery award, Quick ball save (never the drain or holes outside the
    table). Light rules: bonus ×N, score ×N, letter, lock.
  - Dev flags: `--tutte_luci`, `--stampa_messaggi`, `--esci_dopo=S`.
- **Pilot (local only):** 6 missions, 103/104 lights with a rule; slingshots checked from 16 directions (none enters).
- **Bake → editor compatibility (owner rule: the editor stays independent but fully compatible with VPX; the export
  tells the editor how to handle each situation, without changing the phone/Raspberry export):** the private VPX build
  now writes a separate `editor2d.json` (real ball radius in play, all static collision shapes with their height range).
  The 2D player never reads it; `play2d.json` and every image are byte-identical to before. The editor uses it: VPX ball
  size minus 0.1 mm (VPX resolves tiny overlaps, so "just wide enough" gaps of 49.9 units for a 50-unit ball are
  passable), list of tight gaps. VPX ramps: solid walls follow the real ramp width from entry to end (before: fixed).
  Dev flag `--scatola_nera` (last 10 s of each ball in safety interventions). Pilot: interventions 32 → 4 per 20 min.
- `editor/meccaniche_script_vpx.gd`: walls removed/restored by trigger routines in the table script become doors that
  open on that trigger; images rotated in timers become always-spinning decorations (before: fixed by hand on the pilot).
  Note: a new `class_name` needs `godot --headless --import` once, otherwise the test scene fails to parse and hangs.
- Owner play test of the pilot: "perfect". Fixed: lights blinking all the time (script "mode" lights now only during
  Battles via `@battaglie`; VPX blinking lights follow their own pattern and interval). Open: ball physics feels
  different from VPX → next session (physics parameters from the bake).

## 2026-11-28 (scheduled session) – physics like VPX, by measurement
- **Bake format 2:** `editor2d.json` now also has a `fisica` block: slope and gravity in play, playfield
  friction/elasticity, each flipper (strength, return, mass, elasticity, friction, coil ramp-up, angles), bumpers,
  slingshots, plunger, ball mass, friction of every collision shape. `play2d.json` and all images byte-identical (cmp).
- **Measurement mode in the private VPX build** (`VPX_MISURA2D`, `misura_2d.py`, maintainer tool): VPX plays test shots in the
  real table by itself (flippers pressed/released, free rolling ball, shots at bumpers and slingshots, flipper shot,
  balls into ramp entrances at two speeds, kickers kicked with the numbers of the table script) and writes only numbers
  (`misura2d.json`). Occasionally VPX stops at start (thread timing when the ball is created): the script retries.
- **Editor:** `editor/fisica_vpx.gd` turns the numbers into values of our engine on import: gravity, real flipper
  angles, measured flipper motion curve (rise/return), bumper and slingshot exit speeds, real bumper hit radius,
  measured kicker exits, walls that the VPX ball cannot touch (lower than the ball centre, or fully above it) without
  collision. `tools/misura_affiancata.gd` replays the same shots in our engine and compares; `--regola --salva` finds the
  flipper "load" and the gravity correction, `--regola_rampe --salva` finds each ramp's friction (constant + growing
  with speed).
- **Engine:** table physics (`desc["fisica"]`) applies to the whole engine (`Parametri.fisica_tavolo`); flipper follows a
  measured curve and slows while pushing the ball (`paletta_carico`); per-flipper angles; per-ramp friction; bumper
  trigger margin (old behaviour kicked ~16 mm before contact). **Default physics changed (owner OK, D-027):** gravity
  795, measured flipper curve with load 0.335, slingshot 960, bumper at contact.
- **Result on the pilot (VPX | ours):** flipper rise 14 | 12 ms, return 55 | 54 ms; rolling 768 | 768 mm/s²; flipper
  shot in flight 2140 | 2090 mm/s, direction −97° | −102°; slingshots 961 | 900–990; bumpers 737–789 | 748–796;
  ramp (low friction) 1272/2056 | 1264/2093; ramp (high friction) 1227/1665 | 1230/1977. Before: flipper shot 1455
  (half), flipper rise 37 ms, gravity 918, a bumper kicking from a distance, a 1-unit wall blocking a ramp entry.
- Tests: editor 370, motore 49, fisica 27, mattoncini 144, licenze 5, rilascio 25.
- Open: high-friction ramp at high speed loses more in VPX; one short ramp reached in ours at 2600 mm/s but not in VPX;
  unmeasured ramps keep the common friction; plunger not measured yet; the known stuck spot under the high ramp.

## 2026-11-28 (midday) – total export from VPX, step 0
- Owner: "export everything, really everything, the same for every table; then we rebuild it in Godot" (material
  friction, slopes, rails, holes...). Owner brief saved privately as `PROMPT_EXPORT_TOTALE.md`.
- Bake format 3: all script-readable properties of every part (generic, list generated from the COM proxy), control
  points, materials with physics, table properties, every collision shape including wire-ramp wires (22,365 on the
  pilot, none before). VPX fork commit 2e32fff (local). 2D export byte-identical.
- Fixed: crash in the property reader (empty object results must not be cleared).
- Long automatic game with the measured physics (20 min): 5 safety interventions (2 under the high ramp, 2 at the top
  near 360,100, 1 ping-pong under the high ramp). Before: 3.
- Open question for the owner: brief part E (copy VPX formulas) vs D-027 (measure, don't copy).
- Next: coverage matrix, then stop and show the gaps (see NEXT_SESSION §7).

## 2026-11-28 (afternoon) – coverage matrix and import coverage report (0.35-dev)
- Owner gave three briefs (same as `PROMPT_EXPORT_TOTALE.md` + a variant: embedded resources, audio, physics trace) and
  the licence rule (D-028). Owner during the session: change the editor wherever it cannot read a data; everything must
  work for all tables, export and import; no temporary fixes (D-029).
- a maintainer tool (`copertura_export.py`, not published: it reads a local VPX checkout) (private tool) writes `docs/EXPORT_COVERAGE.md` from the VPX source: every
  saved field (SaveData) and script property of the 23 part types, pack field name (JSONSerializer), bake, what Godot
  reads, effect. Found: VPX's own pack export (`-Convert`) is already lossless (fields, images, meshes, sounds,
  materials, collections, script): the gap is on the Godot side.
- a maintainer tool (`predefiniti_vpx.py`) → `addons/pinball_editor_2d/dati/predefiniti_vpx.json`: default of every field of every type,
  taken from VPX itself (empty parts converted twice). `dati/campi_vpx.json`: category of every pack field.
- Editor: `editor/copertura_vpx.gd` + `tools/rapporto_copertura.tscn` (any pack): unknown types/fields, non-default values
  not used, values read without effect (no-op), pieces not converted. Converter reads materials and stores per-part
  physics (`fisica_vpx`, VPX rule own values / physics material) on walls, rubbers, ramps, targets: **not yet used by
  the engine** (shown as no-op). Test guard: the declared used fields must equal the fields the converter reads.
- Run on all 7 study tables: 0 unknown types, 0 unknown fields. Biggest gap in all tables: per-part collision physics
  (elasticity, friction, scatter, threshold, physics material); then trigger shape/size, kicker accuracy/height,
  drop speed, ramp visible walls; pieces not converted: primitives, lights, flashers, raised walls/ramps, timers.
- Tests: editor 381, motore 49, fisica 27, mattoncini 144, licenze 5, rilascio 25. Commit 5e3c5ce (branch blocco-cottura-vpx).

## 2026-11-28 (afternoon, 2) – ramps, magnets, VPX licence notices, phone test
- Ramps: ball stuck/slow on ramps came from invented per-ramp braking (fitted up to 2000 mm/s²). Replaced by ramp friction
  rewritten from VPX GPL `hitball.cpp` (rolling, mu·N cap, wall friction in curves); ramp gravity from the table (2a0eec2).
- VPX copyright notices in rewritten files, editor/game credits, in-game CREDITS page (8a5b959).
- Magnets of VPX tables (script `cvpmMagnet`, core.vbs is NOT GPL): recognised from the script for every table, our own
  «attira» field in the engine, calibrated on a VPX test table (2f551f6, e6d6829). Bake skips parts above the glass (VR room).
- Phone: rebuilt VPX Android app, rebaked both pilot tables; second table shows no moving parts (atlas too large). See D-030.

## 2026-11-28 (evening) – one-sprite moving parts, atlas pages, memory budget, device profiles (D-030); D-031
- Found: a decoration moved by the table script on a timer was "linked" to every flipper, spinner and gate, so each of
  their 24 frames held it (frames up to 538 x 714 px). Generic rule: linked only if it changes with the part state and
  stays the same when the same state comes again.
- Flippers: one image at rest, turned around the projected pivot; spinners and gates: one flat image squeezed across the
  projected axis (minimum = how thin the hanging part looks from above). VPX Play2D and Godot import/draw. Screenshots
  checked on PC (VPX 2D and Godot). Atlas in pages <= 2048 x 2048; `memoria.json` + `VPX_EXPORT2D_MEMORIA_MB` stop.
- Profiles `editor_dallalto_phone.ini` (972 x 2160) and `editor_dallalto_rpi7.ini` (470 x 1024); `DISPOSITIVO=` in
  `esporta_2d.sh`. Second pilot table: phone 213 MB (lights 166), Pi 7" 49 MB.
- Tests: editor 383 OK. Commits: sorgente 18a4c85, 8219dd1; editor_app 5043a16.
- Owner: Godot engine must be the VPX engine (D-031); light groups question noted for the light step.

## 2026-11-28 (night) – VPX physics engine rewritten in GDScript (D-031), first parts
- `addons/pinball_editor_2d/motore_vpx/`: hit objects, ball, flipper, engine loop, loader from editor2d.json; bake now exports hit
  object roles, sensor shapes, physics profile, glass, implicit playfield (VPX fork 3cb7d51).
- Bench vs 27 VPX shots: rolling and two ramps identical, flipper motion identical, flipper shots 0.0/0.5/6 mm after the
  table-script speed limiter (recognised from the script, our code) was added; average 5.5 mm; residuals = VPX random
  scatter on bumpers/slingshots/rubbers. Speed 0.04-0.85 ms per simulated ms on PC.
- Commits editor_app 8e7b06a, e4a7f10. Next: spinners, gates, plunger, kickers, then game integration.

## 2026-11-29 – VPX engine: spinners and gates (D-031)
- `addons/pinball_editor_2d/motore_vpx/pezzi_vpx.gd`: HitSpinner, HitGate, SwingLamina (collideex.cpp), one-way wall linked, script
  open/close (`apri`). VPX measurement mode now records spinner/gate angle (fork 688814a); new shots in
  `misura2d_pezzi.json` (10 shots, both sides, two speeds).
- Bench: spinner angle identical to VPX (0.0-0.1 deg, same turns), ball 0.0-0.1 mm until it reaches bumpers/rubbers
  (VPX random scatter); gate: ball 0.1 mm, angle identical until a same-time tie with its one-way wall (VPX picks the
  test order at random, so do we). Old bench unchanged (5.5 mm).
- Fixed: two `FisicaVPX` classes broke the baked import (old one renamed `MisuraFisicaVPX`). GPL credits of the engine
  added. Tests: licences 5, editor 383, physics 27, engine 50, mission blocks 144, release 25.
- Plunger: `MollaVPX` from hitplunger.cpp; VPX plunger shots (`misura2d_molla.json`, fork 7849606): tip identical,
  full launch to the top of the table 0.1 mm average. Table-script rules recognised for every table (our code):
  `Sub X_Hit/X_UnHit` setting `PART.Collidable` or `GATE.Open` outside any If (e.g. the launch-lane door). Disabled
  parts now stay in the grid so the script can enable them. editor_app b4447b6. Tests green, old shots unchanged.
- Next: kickers (parts/kicker.cpp: capture, kick, fall through), drop targets; then the `TavoloVPX` game class.

## Session 2026-11-29 E – whole VPX engine in C++
- **Goal:** move the whole physics loop to C++ with the original GPL VPX code, for speed (precision was already that
  of VPX).
- **Done:** `MotoreVPX` (Godot class) and `mondo_vpx.cpp` (world): original `HitBall`, `HitFlipper`, `HitPlane`,
  all static shapes, `BumperHitCircle`, `LineSegSlingshot`, triggers (lines, circles, polygons), `HitSpinner`,
  `HitGate` (+ `Gate::put_Open`), `HitPlunger` (`hitplunger.cpp` unchanged, `PullBack`/`Fire`), `KickerHitCircle`
  (extract of `kicker.cpp`, unchanged physics) with `Kick`/`CreateBall`/`DestroyBall`, hit/drop target state,
  kd-tree (`kdtree.cpp` unchanged). New files checked: `// license:GPLv3+`, identical to master `aa9cd017b`.
  `FisicaVPX` switches to it only when every part is supported; GDScript parts stay as mirrors.
- **Checks:** new engine tests (C++ vs GDScript on small tables: path within 0.07 VPU in 3 s, same events; plunger,
  gate, spinner same result); VPX bench on the pilot table: flippers 0.00°, separation at the same ms as before,
  average 3.4 mm (23 shots), plunger 0.2 mm; speed 0.012 ms per ms, peak 1.3 ms per 16 ms frame (before 0.18 / 6.9).
- **Commits:** local only (no push).


## Session 2026-12-01 – lights on the VPX light engine, research saved
- **Goal:** owner's decisions of the day; point D (lights).
- **Owner decisions:** table scripts are never executed (no VBScript, no libwinevbs in the game): the plugin analyses
  a script, recognises what it does and maps it to our own function (GDScript or C++, whichever is faster); ready-made
  blocks for table rules and lights, so that a user builds a 2D pinball without programming. Lights keep the baked
  insert images (1.2 MB for the pilot table inside the game) + `LuciVPX` + Godot glow. Ask the owner before any game
  export. Full licence audit of this project (like the VPX audit) before the next publication.
- **Done:** research of 2026-11-30 saved in `docs/roadmap/` (scripts and blocks; assets and licences) with a check of
  its section 1.4 (exported VPX-engine tables depend on absolute bake folders: confirmed by code reading); light data
  of each VPX light stored inside the table (`luce_vpx`, `ImportaCottura.luci_vpx`); light director drives them with
  `LuciVPX`; glow from VPX Falloff and Color; tool `tools/aggiungi_luci_vpx.gd`; 2 new editor tests; 4 files added to
  `SOURCE_PROVENANCE.md`.
- **Tests:** editor 390, engine 65, blocks 144, package 9, acceptance 248, licences 5: all green.
- **Also done (evening):** VPX engine data (compressed) and recognised script rules stored inside the table, so an exported table keeps the VPX engine without the bake folders (checked with the folders removed); GIOCA "Debug" switch with an on-screen panel. Owner: the VPX engine must also work for tables drawn in the editor (planned next, needs the go-ahead).
- **Open:** native library with `LuciVPX` only for Linux (Windows/Android to rebuild); 85 large ambient lights not
  taken as inserts; phone test (owner's OK needed); light effects request; export defect of section 1.4.
- **Also done (night):** lights of imported tables drawn by Godot: one light mask per light (shape, centre, falloff
  from the table's light data; our own falloff law) packed in one atlas <= 2048 px stored in the table, one shared
  additive shader that lights and tints the playfield (fewer draw calls than baked lights); light colour from VPX;
  large lights (backwall, flashers) and flash calls of the table script; general illumination (GI) as real lights
  (off without a ball, in attract and tilt; effects); luminous flashers shown by the script as large lights.
- **Owner decision (night): nothing of the original table may be missing.** New plan
  (`SCALETTA_ESPORTAZIONE_COMPLETA` in the private workspace, summarised in NEXT_SESSION): 0 GI real lights (done) →
  1 census of the original table at every import (done: `editor/censimento_vpx.gd`, `tools/censimento.gd`; pilot
  table 17 parts missing, a table with mission parts 88 hidden parts) → 2 full layered bake in the VPX export (parts
  shown/hidden, moved, image-swapped by the script, also invisible at start; reference photos) → 3 complete import →
  4 automatic comparison with VPX photos → 5 magnets in the VPX engine → 6 script functions → 7 phone → 8 one-click
  import → 9 guide → 10 licence audit → 11 publication.

## 2026-12-02 (scheduled run 03:21, owner absent) – PERF-007 first half, MEM-002, LANE-001
- PERF-007a: light direction rules computed once per distinct rule; one native call for all VPX lights; floor lights redone only
  when something changed. PC, pilot table: 2.25 → 1.3 ms per update. Checked with `--verifica_luci` (0 differences in 2394 updates).
- MEM-002: VPX engine data stored in blocks (table format 2, old format still read, tool `tools/converti_motore_vpx`); no Godot wall
  bodies when VPX moves the balls. Steady 101 → 90 MB, peak since start 390 → 224 MB.
- LANE-001: cause shown with `tools/caccia_corsia`: the next queued ball was born on the plunger right after the launch, 34 of 176
  births within 2.5 radii of another ball; now it waits for a free lane (0 of 144). Branches `regia-luci-perf007`, `memoria-avvio-mem002`,
  `corsia-lane001`, tags `prima-regia-luci-…`, `prima-memoria-avvio-…`, `prima-corsia-lane001-…`.


## 2026-12-05 evening/night (lead: Opus; code: DeepSeek Flash; one short Pro analysis)
- R13A score display layout rule (no overlapping text in any style, digits never under the round buttons) 5e1dd56.
- R13B honest text for sensors on ramps that were not imported, real ball height with the editor engine, readable
  Missions tab, per-light skip in attract updates (identical lights; no measurable gain on the pilot table) ea44a18.
- R13C (Pro, analysis only): plan in 8 pieces for the modular script converter (VBScript → GDScript calling only our
  table interface, error report, manual fixes kept). Owner's decision. Converter scripts must have a free licence.
- R13D slingshots: rubber reacts to piece-level events with the VPX engine, script poses last ≥ 2 frames; per-side
  slingshot test (19/19 left, 18/18 right) fd09ea0.
- R14A/R14B binary table in exported games (V1 then V2 with raw bytes): 230 → 23 ms read, -31 MB read peak 6b464a8, 20a555a.
- VPX engine library cross-built for Linux ARM64 5455f26. CFG-001 closed by the owner (keep code defaults).
- Owner's priority from now on: VPX table → export → Raspberry Pi 4 class board; editor completeness later.
- **2026-12-06 morning** – Script converter P2 (af7bcad, d375a93): rule sounds from script Subs hooked through the
  single reader (If/Select branches, DMD voices, Sub calling Sub; unreadable conditions stay silent and are listed),
  per-Sub coverage report + `tools/copertura_script`, voice channel with cut. Found from the guided-game log: skill
  shot paid on every target hit (launch window never closed) and super jackpot relit with jackpot lights still on
  (condition not taken from the script) – both fixed. prova_tutto 21/21; phone: guided game 300 s identical to the
  PC, 59.6 FPS.
