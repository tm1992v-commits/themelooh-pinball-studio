# Next session – handover

*Updated at the end of every session. Operational handover only; decisions are in `PROJECT_DECISIONS.md`, the
feature inventory in `PROJECT_STATE.md`, history in `SESSION_LOG.md`.*

## 1. Current situation (2026-11-29, version 0.36.0)
Pinball Editor 2D is now a **Godot editor plugin** (`addons/pinball_editor_2d/`). The VPX physics rewritten in
GDScript (`motore_vpx/`) covers ball, static hit objects, flippers, plunger, spinners, gates, kickers, hit and drop
targets, triggers, bumpers and slingshots; a native C++ part (`motore_cpp/`, GDExtension `StaticiVPX`) runs the
static hit tests faster with the same results. The game can run on the VPX engine (`motore/tavolo_vpx.gd`, switch
"VPX physics" in the table panel).

## 2. Last completed
- 2026-11-29 (evening): **the whole VPX engine runs in C++** (GDExtension class `MotoreVPX`,
  `motore_cpp/vpx_originale/ponte/mondo_vpx.cpp`): original VPX ball, flippers, plunger, spinners, gates, kicker hit
  circle, triggers, bumpers, slingshots, kd-tree search, and our container following `PhysicsSimulateCycle`.
  `FisicaVPX` uses it only when every part of the table is supported (else all GDScript; `MOTORE_VPX_MONDO=0` off).
  Same results as GDScript (tests and VPX bench); pilot table on a PC 0.012 ms per game ms, peak 1.3 ms per frame
  (`tools/velocita_vpx.tscn`). Libraries: Linux, Windows, Android arm64. Not measured on a phone or Raspberry yet.
- 2026-11-29 (night): the native part now **compiles the original VPX hit objects** (`motore_cpp/vpx_originale/`,
  GPL files unchanged + our replacement headers), default for static shapes and wire lines. Same precision as the
  translation: the bench "separation" time is identical in every shot, so the separation from VPX comes from the parts
  still in GDScript. Next: the 1 ms loop in C++ (our wrapper around the VPX PhysicsEngine logic) so that ball,
  contacts, flippers, plunger, spinners and gates also use the original VPX code.
- 2026-11-29 (late, unattended session, local commits only): plunger defaults re-derived from GPL files only
  (`VPX_ENGINE_PORT.md`); licence component register A/B/C/D (`LICENSE_AUDIT.md` §7); **versioned bake package**
  (`editor/pacchetto_cottura.gd`, `docs/BAKE_PACKAGE_FORMAT.md`, `tests/test_pacchetto.tscn`, in CI). Plunger bench:
  run it with the table script pack (`--pack=`), otherwise the speed limiter of the script is missing.
- Next for the package: the export writes `pacchetto.json` itself; report saved next to the table; list of
  unsupported parts; then the guided "Import VPX table" procedure.
- Kickers and hit/drop targets rewritten from VPX (`buca_vpx.gd`, `bersagli_vpx.gd`), checked against VPX shots.
- Game on the VPX engine, with kicker kicks read from the table script text.
- Native part: Linux x86_64, Windows x86_64 and Android arm64 libraries; bench equal to GDScript on 48/50 shots.
- Plugin: main-screen tab, Tools menu, autoloads, `@tool` scripts, install test `tools/prova_plugin.sh`.

## 3. Next actions, in order
**(2026-12-01 night, end)** Step 2 done for the pilot table: rebaked with the new export, the census reports 0 missing parts; the game does not use the new layers yet (step 3). Method approved by the owner: first a CATALOGUE of elements (every VPX part type and script behaviour → native editor element, status, priority; step 2b), a feature is done only when it exists in manual design + VPX import + an automatic test, «close enough» is measured, one goal per session. Next session goal: the catalogue.

(earlier) Step 2 in progress: the VPX export (`Export2D.cpp`,
`FindScriptParts`) now also finds parts blinked by `FlashForMs`, parts moved by the script (Rot*/Trans*/ObjRot*) and
image names written by the script; bakes them as their own layers (`script`, `script_img`, `script_rot` with 12
frames) and lists them in `editor2d.json` «pezzi_script» (moved values, images, pivot). Then: rebake the pilot table
and the table with mission parts, import them (step 3), census must show 0 missing; then reference photos and the
automatic comparison (step 4).
**(2026-12-01, first)** Lights: rebuild the native library with `LuciVPX` for Windows and Android; large ambient
lights; light effects request; then the export defect (study `docs/roadmap/SCRIPTS_AND_BLOCKS_STUDY.md` §1.4 and §10:
write physics data and recognised rules inside the exported table); then the script coverage report, our own script
parser, recognisers and ready-made blocks. Full licence audit of this project before the next publication. Never
execute table scripts. Ask the owner before any game export.
0. **Engine in C++ – leftovers**: the bench resets nothing between shots (a shot can start with the state left by the
   previous one: reset parts and random state per shot); the VPX measuring mode could write the random state at the
   start of every shot so that the bench follows VPX also after random scatter; speed on the phone (needs the owner's
   OK for any APK); Raspberry library to build on the Pi.
*(Strategy confirmed on 2026-11-29, D-032: native Godot engine; lights, script devices and analog sensors are designed natively, measured against VPX as a black box.)*
1. **Lights**: rebuild the light engine in Godot from the VPX light parameters (state, blink pattern, fading,
   intensity, colour), compared side by side with VPX; light groups instead of one image per light.
2. **Table-script devices** (magnets, turntables, saucers, ball stacks): our own code, measured against VPX. The VPX
   script library `core.vbs` is not GPL: never open or copy it (clean-room rule, `docs/licensing/`).
3. **Speed on real devices**: phone (60 FPS target) and Raspberry Pi 4 1 GB; build the native library on a Pi.
4. **One-click VPX import** into the plugin (VPX writes the bake, the plugin imports it).
5. **Ultra-realistic 2D pieces** (see `PROJECT_ROADMAP.md`): pre-rendered ramps, wire ramps, bumpers, targets.

## 4. How to verify before and after a change
All suites in `docs/testing/TEST_MATRIX.md`, plus `tools/prova_plugin.sh` (plugin in a new project). For physics:
the VPX bench (`tools/banco_vpx.tscn`) needs a bake and shots recorded in VPX of a table you are allowed to use;
compare GDScript and native (`MOTORE_VPX_SOLO_GDSCRIPT=1`).

## 5. Rules that must not be broken
- Every new engine part updates `docs/licensing/VPX_ENGINE_PORT.md` (VPX files used, real bench numbers).
- Only VPX files with `// license:GPLv3+` are translated. No third-party tables or assets in the repository.
- Physics is never tuned by guess: measure against VPX.
