# Rewrite log: replacing code we cannot license freely

*Italian version: [REWRITE_LOG.it.md](REWRITE_LOG.it.md). Last update: 29 December 2026. This is an engineering record, not legal advice.*

## Why this exists
TPS derives from Visual Pinball X (VPX). Its physics comes from there, under the GPL. Together with that code came some files by other authors
that have no clear licence, or a licence that is not free. **Some of those files are still in this repository.** We are removing them one by one.
The authors of the original files keep all credit for their work.

## Rules
1. A part is removed completely, not just switched off. If TPS needs it, we write a new one from scratch.
2. **Clean room.** One side describes what the old part does, by running it and measuring it; this side can also read the old code. The other side writes the new code and is not given the old one.
3. Table scripts must keep working unchanged, so the names they call stay the same. Everything else is ours.
4. A part is finished only after: the same results as the old one on known and hidden tests, a comparison of the two sources, an independent
   review, and a side-by-side check on a real table.
5. Everything is written down here, including mistakes and discarded versions.

## How the clean room works
- **Isolated environment.** The model that writes the code (DeepSeek) runs in a sandbox where the old files do not exist: not in the project, not in backups, not in earlier work logs. It is told not to search for them online or
  recall them from memory; this is an instruction, the sandbox does not block the network.
- **Description only.** It receives usage rules and measured timings, never the old source. For version 4 of the timer it also received the organisation to use, chosen by us to be different from the old one, and the timing rule declared below.
- **Hidden tests.** The writer sees some of the tests. The others are kept aside and run only after delivery.
- **Checks on every delivery.** Same behaviour first; then a comparison of the two sources, also with all names ignored, to detect a disguised copy.
- **Independent review** by a separate checker, asked to look for similarities and for different behaviour.
- **Records.** Instructions, full work logs with checksums, discarded versions and test results are kept.

## Who does what
The project owner decides and tests. The code is written with AI tools: one model (Claude) describes the behaviour and checks the result, another
one (DeepSeek) writes the new code in an isolated environment where the old files do not exist.

## Progress
| Date | Files to remove | What changed |
|---|---|---|
| 2026-12-27 | 457 | starting point of this public repository, after a file-by-file audit |
| 2026-12-27 | 371 | `core.vbs` replaced by our own code; machine scripts and PinMAME removed |
| 2026-12-28 | 0 | `controller.vbs`, score display and nudge replaced by our own code; FlexDMD, B2S, PUP, WMP and all other plugins removed |

The number comes from an automatic check. It includes files we do not want to rely on and whole plugins that will go, not only files with licence problems. It must reach 0.

## Part 1.1: common timer (in use)
| Version | Result | Reason |
|---|---|---|
| 1 | discarded | passed the known test, failed 3 hidden ones: our description was incomplete |
| 2 | discarded | same behaviour in 10 tests out of 10 and judged "different, not a translation" by the reviewer, but two of our instructions revealed how the old code worked, not only what it did |
| 3 | discarded | 7 tests out of 17; its organisation was also too close to the old one |
| 4 | **passed the bench** | 18 tests out of 18 with the same results; organisation chosen by us to differ from the old one (event objects in a linked list) |

Source comparison of version 4 with all names ignored: 0.12 on a scale where 1 is identical; an unrelated script of ours scores 0.06. The only lines in common are basic words of the language, and the only names in common are
the ones table scripts must call and basic words of the language.

**Declared similarity:** the timing rule for repeated pulses on the same switch gives the same delays as the old timer, and we stated that rule explicitly to the writer. The independent review of version 4 judged it
"different", with this one rule taken from the old one. It also found four differences in limit cases: a request made while a switch is being turned off, or with the queue full, can exceed the limits of 5 and 50;
"31" as text and 31 as a number are now the same switch; a delay that is not a number gives its error later. We found none of these cases in the table scripts we searched.

## Parts 1.2 to 1.6: the rest of `core.vbs` (in use since 27 December 2026)
| Part | Bench against the old file | Form similarity (1 = identical) |
|---|---|---|
| Magnets | 5 benches; 2 rows out of 405 differ by 0.03 units | 0.08 |
| Spinning disc | 4 benches, 2,800 rows, no difference | 0.13 |
| Magnets and disc together | 4 benches, 2,656 rows, no difference | – |
| Captive ball | 7 benches, 878 rows, no difference | 0.19 |
| Impulse plunger | 5 benches, 498 rows, 1 different (rounding, with a charge time none of our tables uses) | 0.10 |
| Lamp mapping | 2 benches, 19 rows, no difference | 0.16 |

A magnet version was discarded because our description was wrong: in the old library all parts share one beat. A later review found the disc
turning at half speed together with a plunger; it was corrected and now has its own bench.

**Real tables.** Our five tables start and run with the new files only, without script errors. The owner played two of them (one with the disc, one with
magnets) and found them the same. The other three were compared by computer: 40 shots at a captive ball (38 identical, 2 differ by 0.1 on about 80),
196 shots at two magnets, and the same 20 lamps connected. **Nobody has played these three by hand yet.**

**Declared similarities** (numbers and rules that decide how a table feels, kept on purpose):
- magnets: our table of points samples the old curve; same 1.5% loss per beat, same thresholds (1, 14 and 20);
- disc: same drag rule (speed × distance / 8000) and same default values;
- plunger: same automatic shot rule and same half-beat random offset; nine lines that store sound names have the same shape;
- captive ball: written with angles, but the result is mathematically the same.

**Known differences:** values written before the `Init…` call of a magnet, disc or plunger are lost; VPX collections are not accepted as sensors
(arrays are); `Solenoid` and `Range` are missing. None of our tables needs them. An independent reviewer read old and new code side by side: no copies found.

The bench runs with `tests/prova_meccanismi.sh`.

## Parts 1.8 and 1.9: cleaning our own files (27 December 2026)
- **1.8:** we compared the names used inside the old `core.vbs` with our GDScript, C++ and tests. Comments and test titles in 11 files still
  named its internal variables or explained how it was built: removed. No calculation changed. The public names that table scripts call remain.
  The comparison finds names, not ideas.
- **1.9:** the editor has its own older physics for magnets, wells and discs. It is our code and stays as a separate engine that can be chosen,
  but it no longer runs on top of the VPX engine. Test: with no script, a ball on a disc moved 17 mm in half a second before, 0.0 mm now.
  Our five tables start without script errors and none of their fields was left still. **Not played by hand yet.**

## Part 2: start-up, backglass link and mechanical sounds (27 December 2026)
`scripts/controller.vbs` was written by others and is gone. Ours has only what our tables call: `LoadEM`, `DOF`, `SoundFX`, `SoundFXDOF`,
`B2SOn`, `B2SOff`, `Controller`, `DOFeffects` and the `DOF…` constants. ROM, PROC and Windows registry functions are not there.
- **How:** we measured the old file from outside (4 benches, 288 rows: every category, every choice 0-1-2, backglass on, off and impossible to
  create). The writer model never saw it. First version: 3 benches out of 4. When the backglass could not be created it said it was on, which would
  have stopped the table start; corrected. Second version: **4 out of 4, no difference**.
- **Form similarity:** 0.19 (1 = identical). What is in common: the constants with their fixed numbers and order, the public names, and the three lines
  that open the backglass, because every table and the backglass expect them.
- **Same sounds:** new bench `tests/banco_suoni.tscn`, 20 seconds of automatic play plus every Sub with mechanical sounds. Five tables, 3,359 sounds: same names,
  volumes, positions and pitch with the old and the new file. One table sometimes gives 16 different rows, also when the old file is compared with itself.
- **Limits:** three tables play no flipper sound from the script in this bench; that case is covered only by the measured table. For one table
  the bench replaces, in memory, a function that seeds chance with the real clock. **Not listened to by a person yet, no independent review yet.**

## Part 3: score display (28 December 2026)
Our own scene, characters, commands and dot shader replace the FlexDMD plugin. The names called by scripts are kept.
**Known differences:** our own characters; the small height is always 7 dots; the ends of the segment bars; a 1-dot frame on 1×32 displays;
`Alignment` and `AutoPack` are missing; no B2S backglass lights; a limit on reusing `NewImage("")`; the background is more even.
**Declared similar:** 43 of our 94 characters of 3×5 dots have the same shape as the old small font. An independent reviewer compared old and new code: no copied line found.

## Part 4: values, names and nudge (28 December 2026)
- Default values now come from the file VPX itself writes when it converts empty parts: 211 names out of 211, 209 identical values, 2 differ after the seventh digit.
- Script names, numbers and types: written by rules instead of a copied list. **Declared:** our first version read them from a VPX file without a clear licence.
- Nudge: rewritten; the ball reaches the same points to the last digit. **Declared:** the six functions the engine calls keep names and order.

## Part 5: what an exported game contains (28 December 2026)
Before, a game carried the whole editor folder. Now it is built in an empty folder from a computed list, and the export stops if a file is missing or unexpected.
| Table | Before | Now |
|---|---|---|
| Table 1 | 425 MB | 360 MB |
| Table 2 | 338 MB | 183 MB |
| Table 3 | 313 MB | 234 MB |
| Table 4 | 298 MB | 192 MB |
| Table 5 | 275 MB | 188 MB |

The five games start with no script errors and look the same as before in the photos taken by the game. **Not played by hand yet.**

## Part 6: testing PRO mode (28-29 December 2026)
With PRO we built a whole table, "La Fabbrica dei Temporali" (130 parts, GDScript), and three bench tables with the part variants. The goal was to find editor faults, not to publish the tables. **The VPX C++ physics engine was not touched**: only GDScript files around it changed.

**New**
- **Table scripts in GDScript** next to VBScript. `vpx.magnete`, `vpx.piatto`, `vpx.impulso` and `vpx.prigioniera` (magnet, spinning disc, impulse plunger, captive ball) call the mechanisms rewritten in part 1: no new physics (`motore_vpx/classi_vpx_gd.gd`, switch `classi_vpx_gd` in `gioco.cfg`). Same ball, 500 steps: difference 0.0 between the two languages.
- **Coin and START** in both simple and PRO mode.
- **PRO editor:** Check with automatic fix (F7), Collision view, Licences tab, game menu, decals, OBJ and GLB import, delivery of the Godot project. The exported game contains credits, a list of assets and the licence texts.
- **Technical map** for people working on the code: `MAPPA/INDEX_EN.md`, checked by `tools/mappa.py`.

**Fixed faults that affect the game**
| What happened | What it does now | Where |
|---|---|---|
| Endless floor always on: no subways | off when the table has its own collidable `playfield_mesh` and the model file is really there | `ha_piano_proprio`, `dati_motore_pro.gd` |
| A ball below the playfield was removed | lower limit when the table has its own floor | `quota_persa`, `tavolo_vpx.gd` |
| A ball placed in the editor was missing in the game | created at the start, as in `ball.cpp` | `posa_palline`, `script_tavolo_vpx.gd` |
| The bottom of kicker holes was hidden | photographed above the playfield | `buca_sopra`, `cuoci_pro.gd` |
| A light switched on in the editor started off | starts with the editor state, then the script rules; old behaviour: `--luci_nascono_spente` | `regia_luci_2d.gd` |
| Wrong lists for triggers and targets; difficulty above 1 | right lists and limits | `proprieta_pro.gd` |
| Constants and five methods missing in GDScript | added | `motore_script_gd.gd`, `pezzo_gd.gd` |

**Disclosed:** the first floor fix looked only at the part name. With a table folder without the model file every ball fell. An independent review led us to it the same night; two existing tables now hold 20 balls out of 20. **Lesson:** a fix that changes the physics must be tried on old tables at once.

**Tests:** 488 checks on mechanisms, bridge and scripts, 0 failed. Exported game: 559 average FPS on our PC, 154 on a mini PC (i3-6100U), 0 errors, automatic play of about 10 seconds.
**Not tested:** listening to the sounds, whole games played by a person, a real gamepad, reopening the table in VUPIICS. Existing tables, if prepared again, may change in their initial lights and in the bottom of the holes.
**In this repository "New" starts from a small table of ours:** the VPX example table used in our PC tests is not here.

## Part 7: speed on a mini PC, high scores, browser (29 December 2026)
**Why:** our five tables ran slowly on a mini PC (i3-6100U, HD 520, 600x1024 screen). We looked for general fixes, not one fix per table.
**Not touched:** the VPX physics code. What changed is our bridge between the table script and the engine (`motore_cpp/src/`) and our drawing code.

| Change | How to switch it off |
|---|---|
| Questions the script repeats every millisecond (time, lights, dropped targets, collections, score display) are answered in C++ | `script_consenti_veloci(false)` |
| Neighbouring quads with the same picture are drawn together | `usa_lotti(false)` |
| Glows are drawn only where they are lit (in one table 92% of the added area was black) | `--senza_accesi` |

**Average FPS during a game, before and after** (coin, START, automatic player; about 30 seconds per table, one run each):

| Table | Before | After |
|---|---|---|
| Table 1 | 58 | 70 |
| Table 2 | 39 | 57 |
| Table 3 | 36 | 56 |
| Table 4 | 52 | 86 |
| Table 5 | 21 | 39 |

Table 5 is still below 60: the time goes into the rules written in its own script.
**Check:** 45-second games, 2700 steps, before and after: balls, sounds, script memory and timers are the same line by line on all five tables. One script seeds its random numbers with the clock, so for that table the test fixes the seed.
**Disclosed:** our first measurements and comparisons ran with the table waiting for a coin, not during a game. We noticed it the same night and repeated all of them. The figures above are the new ones.

**Also new:** high scores kept offline for each table (11 places), and one code base for Linux and the browser. The browser version is only for trying tables: 45 to 60 FPS on our laptop, slower on the mini PC, not measured on a phone yet.
**Not tested:** whole games played by a person after these changes.

## Part 8: faster multiball, with VUPIICS as the model (1 January 2027)
With many balls the tables slowed down on the mini PC (i3-6100U, 2 cores). The VPX physics engine costs little: the time went into the exchanges between script,
physics and drawing written in GDScript, which VUPIICS does not have. **The VPX C++ engine was not changed.** Every change applies to all 2D tables once exported again, and can be switched off.

| Change | How to switch it off |
|---|---|
| The game milliseconds (script timers and physics) run in C++ | `--senza_giro_cpp` |
| A collision no longer stops that loop: the script reads the live ball | `--senza_urti_cpp` |
| Volume, pan and pitch of sounds already playing are updated in C++ | `--senza_suoni_cpp` |
| GDScript copies only the parts that changed | `--senza_specchi_cpp` |
| The old Godot physics is off when the VPX physics is present | `--con_fisica_godot` turns it on again |
| Drawing groups are handled in C++ | `gruppi_cpp = false` in `play2d_vista.gd` |
| Ball covers are computed on several cores, within the same frame | `--senza_piu_core` |

**Average frame time on the mini PC, same game before and after** (60 FPS needs 16.6 ms; table numbers as in part 7):

| Table | Balls | Before | After |
|---|---|---|---|
| Table 1 | 3 | 17.6 ms | 14.1 ms |
| Table 2 | 5 | 27.9 ms | 24.3 ms |
| Table 3 | 7 | 26.5 ms | 19.1 ms |
| Table 4 | 7 | 20.6 ms | 17.6 ms |

**Corrected the same evening:** for the work on several cores (table 3 only) we had written "from 20.3 to 19.1 ms", but those were different games. On the same game, two runs each: 19.4 ms without, 18.2 and 19.2 ms with. The gain is small, about half a millisecond, close to the measuring error. The 26.5 to 19.1 of table 3 also comes from games that were not identical: read it as an order of magnitude. **A steady 60 FPS in multiball is not reached yet**, and some frames are still slower than the average.
**Check:** games of 2040 to 2400 steps on these four tables, changes on and off: balls, script memory and timers are the same. 4200 balls at random positions, computed
both ways: none different. Drawing groups: 7 scenes of table 3, no different pixel.
**Disclosed:** one of our intermediate measurements compared different games and was not reliable. We now compare the time at the same number of balls.
**Also new:** table credits and licences in both the simple editor and PRO, and inside every exported game; cabinet buttons in the menu.
**Not tested or faulty:** table 5; multiball on table 1; whole games played by a person. On one table some sounds are missing, for example the plunger: cause not found yet.

## Part 9: drawing on the second core, lighter images, regression check (1 January 2027, night)
Code written by DeepSeek Flash on assignments from Claude Opus, which measured and checked it; the second-core part was written by a Claude agent. The VPX engine is untouched.

| Change | How to go back |
|---|---|
| The draw list is prepared on the second core, one frame late | `--senza_secondo_core` |
| The exported Linux game draws on a separate thread (Godot calls this **experimental**) | start with `--render-thread safe` |
| The script writes the balls directly in the C++ world | `--senza_palle_dirette` |
| Timers are read and written in C++ | `--senza_timer_diretti` |
| Light intensity and state come from C++ | `--senza_luci_dirette` |
| EXPORT menu, "Grandezza delle immagini" (image size): 2160, 1620, 1440 or 1080 pixels for a 2160-pixel table | choose "Intera" |

**Measurement (table 3, mini PC with a 600x1024 screen, same game, 6-7 balls, no FPS limit):** separate thread 60.1 FPS against 55.9 without. Images at 1080 against 2160, three comparisons:
73.0 against 60.2; 67.3 against 60.6; 67.8 against 64.0. The gain is there every time but varies from 6 to 21%. Some frames are still slower than the average (one in twenty above 18-20 ms).
**Corrected:** we had written that the separate thread and smaller images gave little. That was wrong: in those measurements the game was locked at 60 FPS. TheMelooh noticed it.
**Regressions:** TPS of 29 December, before these optimisations, against the current one, on four tables (1500-1800 steps): balls, timers, script memory and sounds are the same. The rolling
sound is left out of the comparison, because C++ updates it now.
**Plunger sound:** in part 8 we listed it as missing. The game does play it, but almost only in the right channel, because that is where the plunger is on the table. The right speaker is still to be checked.
**Not tested:** table 5; the separate thread for a long time on the other tables (on table 3: 36000 frames with no freeze); whole games played by a person.

## Part 10: separate drawing thread off, menu, longer comparison (2 January 2027)
- **The separate drawing thread is off.** One exported game closed while the menu was opening (`FATAL: Index p_index = 0 is out of bounds`, inside that thread). It is almost certainly
  the cause, but we have not reproduced the fault on purpose. The second core is still used to prepare the draw list and the balls. To turn the thread back on: `FILO_DISEGNO_SEPARATO = true` in
  `editor/esportazione.gd`, then export again. With it off, one table was played with 5 balls and its menu opened and closed 40 times: no errors.
- **FPS in the game menu:** 60, 55 or 50, chosen by the player. **Long menu pages** now scroll with a finger (`--senza_scorri_dito` to go back).
- **Menu colours for a cabinet:** the Linux export writes `cabinato.json` next to the game, with the two colours of the table menu. Test: `test_colore_cabinato`.
- **Warning before replacing** a game or a project that was already exported, with Cancel. Test: `test_avviso_sostituzione`. The window itself has not been checked on screen.
- **A ball moved by the script** no longer jumps back when a kicker fires another ball in the same millisecond. Test: `test_pallina_indietro`.
- **Long pages with the buttons:** up and down scroll the text first, then move to the next button. Before, a page longer than the screen could not be read to the end
  without a finger or a mouse. Switch: `scorri_coi_tasti` in `menu_comune.gd`. Test: `test_scorri_tasti`. `test_scorri_dito` failed at random because the page was still sliding from the
  previous step; the test now stops it first.
- **Regressions, old C++ (29 December) against the current one:** 5 tables, 3 games each, 9000 steps per game (150 seconds), sounds included: 15 out of 15 with no differences. This does
  not cover graphics or speed.
- **Tests:** in our private copy (122 tests) 8 fail, the same 8 as the day before; 2 long ones do not finish in 500 seconds in either version. They still have to be fixed.

## Part 11: a table's own rules file in the browser (2 January 2027)
- **Fault:** in a browser export, a table with its own rules script was played with the basic rules, without any message. In our Abyss table a ball that fell into the crevasse was
  removed from the game. The Linux version was not affected.
- **Cause:** in the browser the table data are unpacked in a temporary folder, while the table file names its script under `res://gioco`. TPS did not find it there.
- **Fix:** `FileTavolo.script_del_tavolo()`, used by `motore/main.gd` for the rules and the lights. It tries the written path, then the same file name next to the table, then the basic
  script with a warning. Physics and engine are not touched. To switch it off: `--senza=regole_accanto`.
- **Checked:** `test_regole_accanto` 6 out of 6; in a real browser 15 falls and no ball lost (before, 4 lost out of 4). Android uses the same path but **has not been tried**.
- **If it happens again:** look for `SCRIPT DEL TAVOLO NON TROVATO` in the game log.

## What is still here and not ours
No file of the excluded list (2026-12-28). The names and numbers of the script interface are the same as in VPX, because table scripts use them:
see the section above. The old Windows, ARM and Android libraries still contained the removed code: **removed on 28 December 2026**, not rebuilt, because the
project now targets Linux only.

## Known limits
- An AI model may remember public code from its training. We cannot rule that out; we can only compare the results, and we do.
  In the log of version 1 the model names the old timer and tries to recall its structure, then notes that it must not copy it. That version was discarded.
- Old files remain in the git history of this repository, even after they are removed from the current version.
