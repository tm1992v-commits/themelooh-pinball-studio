# Next session – handover

*Overwritten at the end of every session (max ~60 lines). Only the current position and the next action.
State: `PROJECT_STATE.md` · decisions: `PROJECT_DECISIONS.md` · tasks: `TASK_BOARD.md` · how agents work:
`AGENT_WORKFLOW.md`. Past sessions are in `history/` (not read unless the maintainer asks).*

## Where we are (2026-12-03 evening, plugin 0.36.1, work in progress = 0.37-dev, branch `g6-deepseek`)
- DONE: ball rolling back on the pilot table's right ramp. Cause: the table script destroys the ball in a hidden kicker
  and creates/kicks it from another one after two timers (900 ms). New native feature "hole returns" (`ritorni`): recognised
  from the script text (never run), done in the VPX engine like VPX `Kicker::CreateSizedBallWithMass`/`KickXYZ` (GPLv3+),
  ball not counted as lost; editor engine teleports between two kickers of the table. Tool `tools/prova_percorso_rampa`
  (ramp chain, speed scan, measured flipper shot 2970 mm/s). prova_tutto 17/17.
- DONE: transparency. The bake program (VPCommunity Export2D, local only) writes `trasparenza.bin` + `distanza_opaca.bin`
  and material opacity; new bake of the pilot table in a NEW folder; the editor shows the ball (and its shadow) at
  (1 - opacity) under see-through parts (30 % under a 0.70 plastic ramp); tables without the map unchanged.

## NEXT (in this order)
1. Re-import the pilot table from the new bake (keep missions and physics, backup first); prova_tutto; photos.
2. New APK on the phone only with the owner's OK; measure FPS and memory (height map RGB8 ~ +1.6 MB, estimate).
3. Full VPX export decided by the owner: backglass and score display, sounds and music, score and rules. Native tables:
   only sounds with a written commercial licence.
4. Save hole returns in the table at import time; import the two kickers as parts for the editor engine.
5. `ramp014` closing side; G6 step 5 (mechanism flipper). Re-bake the other 4 study tables with the new format.

## 2026-12-03 day (branch `g6-deepseek`, last commit bb32d35, all verified by the director)
- G6 step 4: two-sensor doors in both engines, VPX engine door timer, doors not drawn over baked graphics, hand-made pilot door removed (c4224b1).
- Ball fully hidden under the apron, shadow too (92caa09); editor-drawn chained ramps fixed (regression of step 3, eda37d7); reversed ramps keep their measured start height (e8128c2); slingshot rubbers animate with the editor engine (bb32d35).
- `tools/prova_tutto.sh` (8 suites incl. acceptance with a window + ball tools), `--seme=N`, warning when a bake has no `misura2d.json` (e8ef548). Suites: acceptance 260, editor 421, engine 141, blocks 152, package 11.
- Open: transparency lost in the bake (needs a change in the bake program, owner decision), full VPX export inventory (owner decision), `ramp014` closing side, pilot table not re-imported yet, then new APK.

## G6 in progress (2026-12-02 late night, branch `g6-deepseek`, tag `prima-g6-deepseek-2026-12-03`, commit 79042bf)
New way of working: the technical director plans and verifies in the game, a separate coding model writes the code
(private direction file; task texts and full logs kept privately). New APK tried on the phone by the owner: the
defects listed below are gone.
- Steps 1-2 DONE and verified (all headless suites green: licences 5, physics 27, engine 94, editor 396, blocks 145,
  package 9, release 25; real game on the pilot table: slingshots 8/8, spinners 0 faults, photos): every script
  state change of a part is recognised (`ScriptVPX._stati_pezzi`: hit/timer/routine, timed return `per_ms`), saved
  in `vpx_script.stati_pezzi`; timed rules in `FisicaVPX` counted on physics time (GDScript and C++ world); honest
  census (`collidable` counted; categories `stato`/`non_agganciato`/`dato`); tool `tools/prova_stato_pezzi.tscn`.
  Pilot table: 35 state changes, 3 hooked, 11 data only, 21 not hooked (12 on parts present in the table).
  The pilot table was NOT re-imported (its census numbers in other docs are still the old ones).
- Next G6 steps (analysis plan): 3) `imposta_solido` in both engines + import of parts that start off + a
  collision test tool (Rsaveball, wallLoop, Ramp007); 4) two-sensor doors + remove the hand-made `uscita_lancio`
  door of the pilot build (the local pilot-table test script now errors on a clean import: Rampopen is already a
  door) + do not draw doors over baked graphics; 5) mechanism flipper imported and rotated (check VPX
  `flipper.cpp` licence and `RotateToEnd` meaning first); 6) height following an angle: postponed.
- Changes inside game routines (skill shot, bank complete, battles) are NOT hooked on purpose: they need rule
  recognition (SCR-001), never invented rules.

## Done in the owner-defect session of 2026-12-02 (all with photos or measured tests; tag `prima-molle-disco-2026-12-02`, `prima-ordine-griglia-2026-12-02`)
- **Slingshots** (`TavoloVPX._evento_vpx`, family "muri"): the engine "fionda" event now starts animation, light flash, sound, points (never worked with the VPX engine before).
- **Light disc / draw order**: the bake erased the above-ball layer under hidden script pieces (Fspot) → `ImportaCottura._restituisci_sopra` rebuilds it from the heights (`distanza.bin`). Grid scan `tools/scansione_ordine.tscn` + `tools/mappa_ordine.py`: 42-49 red points → 1.
- **Ball above/below with heights**: import saves a height map (`cotto_quota`, `_mappa_quota`); the VPX ball has its own layer above all "sopra" layers with a shader that hides it only where a part is higher than its top (`Vista2D._crea_palline_vpx`). Ball on ramps no longer vanishes (1147 → 29 of 1256 test points hidden). Real shot up the top-left ramp: `tools/prova_rampa.tscn`.
- **Spinners** turn at the engine's real angle and score on the engine "giro" event; **gates** open with the engine's angle; **rollovers** (bake type "trigger", 11 in Ombra) go down/up with the engine enter/exit (`tools/prova_rollover.tscn`, real bake not yet photographed in a full game).
- G2/G3 one threshold (`soglia_sopra` 60) and real height for script pieces of every type; G7 census says flashers outside the table / indexed arrays are not verified.
- New tools (see `TEST_MATRIX.md`): prova_fionde, prova_spinner (--famiglia=cancelli, --partita), prova_rampa, prova_rollover, prova_ordine_disegno, prova_lancio_touch, prova_molla, scansione_ordine, mappa_ordine.py, foto_partita.
- Suites green (editor 396, motore 65, mattoncini 145, fisica 27, collaudo 258, licenze 5, pacchetto 9, rilascio 25).
- Ombra re-imported from the new bake (backups `tavolo.tavolo.prima_*` in its project folder).

## Open / next
1. New APK on the phone: DONE (owner: the defects are fixed).
2. Scan after the last re-import: 1 red + 6 yellow points (5 around (165,445) mm: covered but expected visible) – look at them. Partial hiding of 29 points of stacked ramps.
3. G6 (see the section above; steps 1-2 done): ramps/walls changed by the script (RcrocoUP follows MetalRamp_Flipper, Rampopen, Rsaveball, wallLoop, Rcroco, Ramp007, lockpost): physics and drawing must follow the script.
4. 3 script pieces not recognised as images by the editor (the bake counts 28 on the playfield, the editor 25: Lemk, Remk, mystery are "fermi"): decide which to recognise.
5. Bumper3 is fully hidden (bake "parti_nascoste") – handled without errors, no ring animation by design.
6. Rollovers/bumpers/targets/kickers: photo check in a real game with the new bake (only the engine events and the synthetic images are tested so far).
7. Phase A as in `SCALETTA_02-12.md`: PERF-007b export side, CFG-001, IMP-005, MEM-003, LANE-002; then phase B.

## How to verify
All suites of `docs/testing/TEST_MATRIX.md` plus `tools/prova_plugin.sh`; last results: `REGRESSION_STATUS.md`.

## Rules that must not be broken
- Only VPX files with `// license:GPLv3+` are used; every engine part updates `docs/licensing/VPX_ENGINE_PORT.md`.
- No third-party tables or assets in the repository. Physics is never tuned by guess.
- Push to GitHub, releases and game exports only with the owner's OK.
