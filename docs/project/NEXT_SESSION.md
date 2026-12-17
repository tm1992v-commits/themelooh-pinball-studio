# Next session – handover

*Overwritten at the end of every work block (max ~60 lines). Only the current position and the next actions.
State: `PROJECT_STATE.md` · decisions: `PROJECT_DECISIONS.md` · tasks: `TASK_BOARD.md` · how agents work:
`AGENT_WORKFLOW.md`. Past sessions are in `history/` (not read unless the maintainer asks).*

## Owner's rules for this phase (2026-12-16)
- **Same physics and same table scripts as VUPIICS** (the VPX fork that bakes tables for TheMelooh Pinball Studio).
- **No patches, nothing guessed:** every value VPX knows must come from the VUPIICS bake (`editor2d.json`,
  `play2d.json`, the bake files). If a value is missing, VUPIICS must export it; the studio never invents it.
- Linux desktop first. Android and Windows are postponed.
- Checks run on the developer's PC (unit tests + the VPX bench); every change is a commit, so any step can be undone.

## Where we are (2026-12-18)
Done and verified on the PC (tests + bench; the bench average stays at 0.5 mm against VUPIICS on the pilot table):
- **Table scripts run natively** through the Wine VBScript engine (libwinevbs, LGPL, loaded at run time from
  `motore_vpx/bin/`, NOT in this repository until its licence notes are clear). Bridge: `motore_cpp/vpx_originale/
  ponte/script_vbs.c`, Godot side `motore_vpx/script_tavolo_vpx.gd` (`ScriptTavoloVPX`).
- Start like VUPIICS: parts in table order, `<Table>_Init`, then `<Part>_Init`/`_Animate`; continues after errors.
- Plugin objects (PinUP, FlexDMD, B2S, WMP) replaced like VUPIICS does, with silent stand-ins (no displays yet).
- Physics events → script Subs (Hit, Unhit, Slingshot, Spin, Dropped, Raised, LimitEOS/BOS, Collide, collections),
  timers exactly like VPX `HitTimer` (fired every physics millisecond), the ball visible to the script
  (`ActiveBall`, `GetBalls`, ball properties).
- Part and table property values for the script read from the bake (`editor2d.json` → `elementi[].proprieta`,
  `tavolo.proprieta`), not guessed. Pilot table: script starts and plays the bench shots with 0 script errors.
- Bake data now read: plunger, ball mass, bumper scatter, slingshot points, units, gravity, materials, old collision
  list, format number. Still unread: see "Next actions".

## S3 – more tables against VUPIICS (2026-12-17)
- Collision tree built in the same order as VPX (bake field `ordine_urti`), checked shape by shape with
  `tools/confronta_albero_vupiics.gd`: identical on all 5 study tables.
- Slingshots use their own trigger threshold (`soglia_fionda`); the bench starts the plunger from the VPX state and
  checks balls removed by the script.
- Script runtime: version 10.9.0 like VUPIICS; plugin `CreateObject` also rewritten in `.vbs` files read with
  `GetTextFile` (controller.vbs creates B2S.Server like VUPIICS); same plugin member + same arguments = same object.
- Bench: three tables at 0.0 mm, two at 0.5-0.6 mm. Open: one shot with extra trigger sub-steps, one ball not removed
  by our script, two flipper shots on one table (6 and 25 VPU). Known test failure not from this work: the editor
  manual file is missing (`guida` test).

## Next actions (in order)
1. **S2c2b1 done (2026-12-17):** the real table script commands kickers, targets, walls and flippers; balls removed by
   the script are freed after the physics step (VPX `m_vballDelete`); the bench clock matches the VPX recorder. Pilot
   table bench WITH the real script: 0.5 mm average on 23 shots, same as without. Small open point: the GDScript
   fallback of the physics still uses the old `+1` timer offset; align it with the C++ bridge after a test.
2. **S2c2b2 done (2026-12-17):** magnets run through the real script and the VPX common scripts (timer `Enabled`/`Interval`
   aliases fixed, magnet references re-recorded with the right ball). Pilot table WITH the real script: main shots 0.5 mm,
   magnets 0.0, targets 0.0, spinners/gates 0.0, plunger 0.0. Next: run the real script in the actual game (not only the
   bench), switch off the studio's own magnet/turntable physics there, record and compare a turntable shot.
   **2026-12-18:** the real script now runs in the game (keys go to `<Table>_KeyDown/KeyUp` with the VPX key codes, the
   script moves the flippers, coin key 5 like VPX, balls are the script's own, old rules and studio magnets off);
   headless game test passes. Open: score/display still from the studio rules, window play not yet checked.
   **2026-12-18 (night): five more tables tested** (new Linux bakes: whole table at the bottom of the screen, free strip
   at the top for the future backglass and score; each bake checked against VPX photos with the same framing:
   geometry identical, only light differences, to be fixed in the bake). Real script starts with 0 errors on all five.
   Fixes: a `Dim a : a = GetBalls` line was taken as a declaration, so the GetBalls helper was not added (bench of that
   table 31 mm → 1.5 mm, test added); the VUPIICS recorder skipped ~20 ms every ~100 ms on heavy tables (physics loop
   limit), fixed in VUPIICS measurement mode (commit e5c182c), new recordings have 0 gaps. Bench averages now 0.1–4.2 mm.
   Open: a few shots still drift (a magnet whose shared fast timer fires 10 ms earlier, a ball that gets a small upward
   kick near a ramp entry, some long ramp/plunger shots): find each cause with the bench trace, no patches; collision
   shapes are identical to VUPIICS on all tables (`tools/confronta_forme_vupiics`).
3. Timers with interval -1 (every frame) and -2 (game sync).
4. Remaining bake data (graphics and info): `play2d.json` hidden parts, screen, veiled parts, plastic layers,
   `velo.bin`, `tavolo_senza_veli.png`, `peso.json` (the editor recomputes it today), `pacchetto.json` → `tavolo`.
5. Make the random "drained ball" test (`tests/test_traduci.gd`, F4d) deterministic.
6. Later: libwinevbs for Windows/Android and its licence notes; real plugin displays.

## Open licence points
- `vpinball.idl` (VPX script constants) has no GPL header upstream: the constants table stays private for now.
- `core.vbs` (VPX common scripts) is never copied into this repository; how it may be used at run time is still to
  be decided by the maintainer.
