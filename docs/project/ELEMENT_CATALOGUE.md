# Element catalogue (CAT-001, D-035)

*Guide document of the "complete editor" (D-033). For every VPX part type and every behaviour a table script can
give: the matching **native** element of the editor, whether it exists in manual design, whether it is imported from
VPX, whether an automatic test covers it, what is missing, and the priority. It decides the order of the tasks
IMP-*, CMP-*, SCR-* in `TASK_BOARD.md`. Updated when a row changes status. Written 2026-12-01.*

## How the numbers were obtained (data, not estimates)
- Five private study tables read in VPX's open "pack" format (read only, never executed): the pilot table
  **Ombra** (P) and four other tables (A, B, C, D). They are third-party content and are not published; only the
  counts are reported here.
- **Parts**: count of `parts/*.json` by `$type`. **Script changes**: count of `Name.Property =` lines in the table
  script whose `Name` is a part of that type. **Behaviours**: keyword counts in the script text (indicative: a
  keyword count is not a feature count). **Census**: `tools/censimento.gd` run on each pack *before* import, so
  "MANCA" here means "the script changes how this part looks" (what an import must handle), not a bug.
- Status words: **YES** works and has an automatic test · **PARTIAL** works only for some cases · **NO** not
  available · **N/A** not needed. "Design" = manual design in the editor, "Import" = VPX import, "Test" = automatic.

## Census before import (parts the script changes visually)
| Table | Parts | In the baked playfield | Physics/rules only | Excluded on purpose | Changed by the script |
|---|---|---|---|---|---|
| P (Ombra) | 781 | 384 | 171 | 21 | 205 (lights 174, flashers 10, primitives 10, rubbers 6, targets 4, walls 1) |
| A | 743 | 358 | 204 | 21 | 160 (lights 142, primitives 9, rubbers 6, walls 3) |
| B | 998 | 259 | 401 | 22 | 316 (lights 127, flashers 60, primitives 58, walls 27, rubbers 16, targets 14, ramps 9, gates 5) |
| C | 653 | 326 | 136 | 21 | 170 (lights 143, primitives 17, rubbers 6, flashers 2, walls 2) |
| D | 1171 | 890 | 194 | 0 | 87 (lights 46, primitives 22, rubbers 6, targets 6, flashers 4, ramps 2, spinners 1) |

After the new bake (2026-12-01) the pilot table reports **0 missing**: every part is in the baked graphics. The game
does not use the new script layers yet (IMP-001).

## 1. Part types
Parts = P / A / B / C / D. Ordered by priority, then by frequency.

| # | VPX type | Parts | Native element | Design | Import | Test | Missing | Prio |
|---|---|---|---|---|---|---|---|---|
| T1 | light | 189/154/128/147/633 | insert light (`inserti`), GI lights, light rules (`RegiaDati.MODI_LUCE`), light masks (`maschere_luci.gd`) | YES | PARTIAL: small lights become inserts, large lights and GI drawn by Godot; state from the script only when recognised (`LuciScriptVPX`) | YES | lights whose state comes from counters/multipliers/sequences (→ B1, B5); `LuciVPX` for Windows/Android (NAT-001) | 1 |
| T2 | primitive | 133/112/297/126/284 | decoration (`decorazioni`), rotating decoration | PARTIAL: image, always-rotating only | PARTIAL: static ones painted in the bake; script-driven ones baked as own layers, **not used in game** | NO | toys that move/rotate/show on events (→ B2, B3) | 1 |
| T3 | flasher | 75/74/123/66/21 | large light drawn above everything (imported flashers); no design piece | NO | PARTIAL: luminous flashers shown by the script; image flashers (`imagea/imageb`) not used | PARTIAL | native **flasher** piece (light + image + bloom, GFX-004); image flashers (→ B2, B7) | 1 |
| T4 | surface (wall) | 106/144/231/111/55 | wall (`muri`), door (`porte`), raised playfield (`piani`) | YES | PARTIAL: walls yes; walls dropped by the script → doors; **walls on top of another wall (raised playfields) skipped** | YES | import of raised playfields; walls shown/hidden by the script (B: 27) | 1 |
| T5 | rubber | 35/62/24/24/44 | rubber wall, post (`elastici`), slingshot (`fionde`) | YES | YES for the colliding ones; non-colliding "pose" rubbers skipped | YES | slingshot arm poses that the script switches (6 per table, all tables) → animated slingshot (B2) | 1 |
| T6 | ramp | 87/76/64/59/20 | ramp, wire ramp, linked ramp (`rampe`) | YES | YES (width, height, wire, linked hanging ramps); narrow ramps → thin guides; decorative ones painted | YES | ramps shown/hidden by the script (B, D) | 2 |
| T7 | hittarget | 14/14/14/12/9 | target, drop target, target bank (`bersagli`, event `fila`) | YES | YES (drop type, group) | YES | raise/drop driven by the rules (B4); invisible targets skipped | 2 |
| T8 | kicker | 16/9/6/10/14 | hole / scoop / drain (`buche`: hold, drain), ball lock (event `prigione`) | YES | PARTIAL: hold time fixed at 1 s; trough/release kickers skipped (the game feeds the ball) | YES | exit angle/strength from the script `Kick` values; locks (B11, B12) | 2 |
| T9 | trigger | 37/22/24/23/36 | sensor (`sensori`) | YES | YES (disabled hidden ones skipped) | YES | – | 3 |
| T10 | gate | 3/6/5/4/8 | gate (`cancelli`), diverter (`deviatori`) | YES | YES; gates opened by the script not linked | YES | script-opened gates/diverters (B13) | 3 |
| T11 | flipper | 4/7/2/5/3 | flipper (`palette`) | YES | YES; hidden disabled flippers (script mechanisms) skipped | YES | mechanism flippers (e.g. a lifting ramp) (B14) | 3 |
| T12 | bumper | 3/2/4/2/3 | bumper | YES | YES | YES | – | 3 |
| T13 | spinner | 3/2/1/4/1 | spinner | YES | YES | YES | image changed by the script (D) (B7) | 3 |
| T14 | plunger | 1/1/0/1/1 | plunger (`lancio`) | YES | YES | YES | – | 3 |
| T15 | decal | 7/0/0/6/0 | image painted in the playfield | YES (own images) | YES (baked) | YES | – | 4 |
| T16 | textbox | 1/0/0/1/0 | in-game display texts (`interfaccia`) | YES | NO (not converted) | – | script texts (B16) | 4 |
| T17 | timer | 42/30/57/31/27 | not a piece: timing of mission blocks (`hurry_up`, durations) | N/A | N/A (script) | – | covered by script recognition (SCR) | – |
| T18 | lightseq | 9/17/6/9/0 | light show (`spettacoli` in `RegiaDati`) | YES | NO | – | → B5 | – |
| T19 | partgroup / collection | 16/11/12/12/12 | editor groups; target bank group | YES | PARTIAL (target groups, census, light collections) | YES | – | 4 |

Not present in these five tables but in the VPX format: `dispreel` (score reels), `ball` (a ball placed in the
editor), `rubber`-only kickers, `light` with `bulb` meshes. Rows will be added when a study table uses them.

## 2. Behaviours given by the table script
Counts = P / A / B / C / D (lines or keywords in the script). Scripts are **never executed** (D-033): a behaviour is
recognised from the text and mapped to our own function or ready-made block.

| # | Behaviour | Seen in script | Native function | Design | Import | Missing | Prio |
|---|---|---|---|---|---|---|---|
| B1 | **Light on / off / blink by game state** (`Light.State =`) | 1358 changes, all 5 tables | light rules (`MODI_LUCE`: lit, blink, hit, mission, multiball, ball save, GI…) + blocks | YES | PARTIAL (`LuciScriptVPX`: by routine name or `_Hit` part) | counters, bonus multipliers, progress bars, skill shot lights | 1 |
| B2 | **Show / hide a piece** (`Visible =` on flashers 76, rubbers 80, primitives, ramps) | all 5 tables | image on the playfield: "when it shows in game" with the light rules (`mostra_modo`, 2026-12-01) | YES | YES for flashes, timer steps (slingshot poses) and multiball/ball-save routines (`AzioniScriptVPX`, 2026-12-01); parts shown/hidden by the table's own rules are listed as "fermo" | rules recognised in SCR-001 | 1 |
| B3 | **Toy that rotates or moves** (`RotX/Y/Z`, `TransX/Y/Z`, `ObjRot`, `Z` on primitives) | 39/14/57/39/34 | image toy: always rotating, or on an event *rotate by an angle* / *move by an offset*, stays or comes back (2026-12-01); moving bar | YES | YES: always rotating (speed from the timer; depth rotation with baked frames), shaking when hit, following a flipper (`AzioniScriptVPX`, 2026-12-01) | slingshot arm frames (pilot: 2 parts); moves outside timers | 2 |
| B4 | **Drop / raise targets and walls** (`IsDropped`, `DTRaise`, drop target class) | 14/6/5/4/2 | drop target, bank reset, door that opens on a sensor | YES | PARTIAL: doors from the script yes; bank reset after completion not read | read bank reset rule; test on one import | 2 |
| B5 | **Light sequences** (`LightSeq.Play`, `UpdateInterval`) | 83/92/74/83/0 calls | light shows (`spettacoli`), event effects | YES | NO | recogniser `LightSeq` → our show; VPX's `src/parts/lightseq.cpp` starts with `// license:GPLv3+` (checked 2026-12-01), so its sequence logic may be reused after the D-034 table | 2 |
| B6 | **Short flashes** (`FlashForMs`, blinking flashers) | 79/11/86/43/0 | event effects (`flash`, wave…), blinking light mode | YES | PARTIAL ("lampi" read for lights only) | flashers flashed by the script | 2 |
| B7 | **Change image / frame** (`Image =` on primitives, spinners; `ImageA/B` on flashers) | 0/0/0/0/253 (+ flashers B, C, D) | baked pieces with frames (`grafica/cotto.gd`) | PARTIAL (own images) | NO | "change frame on event" action; bake of the alternative images | 3 |
| B8 | **Change colour / intensity** (`Color`, `IntensityScale`) | B, D only (16) | light colour per rule | PARTIAL | NO | colour per state | 4 |
| B9 | **Magnet** (script magnet class) | 3/5/2/4/0 | field "magnet / attract" (`campi`) | YES | PARTIAL: recognised for the editor engine; **not on the VPX engine** | MAG-001, measured against VPX | 2 |
| B10 | **Turntable** (script turntable class) | 3/0/3/0/0 | **NO** native piece | NO | NO | turntable field (spins the ball), measured; never from `core.vbs` | 3 |
| B11 | **Capture and eject** (`Kicker_Hit` → `.Kick angle, force`) | ~73/57/205/54/69 `_Hit` routines (all parts) | hole / scoop with exit direction and speed | YES | PARTIAL (fixed 1 s, exit from the kicker orientation) | read `Kick` angle/force and hold time from the script | 2 |
| B12 | **Multiball, ball lock, new balls** (`CreateBall`, `DestroyBall`, multiball) | all 5 tables | multiball reward, lock event `prigione`, captive ball | YES | NO (rules not read) | recogniser → lock + multiball blocks | 2 |
| B13 | **Diverter / gate opened by the rules** (`Open`, `TwoWay`, `Collidable`) | 9/0/0/8/0 | diverter, door | YES | PARTIAL (doors only) | diverter driven by mission state | 3 |
| B14 | **Flippers moved by the script** (`RotateToEnd/Start`, mechanism flippers) | 10/18/5/12/6 | upper flippers on the flipper buttons | YES | PARTIAL (normal flippers yes; mechanisms skipped) | mechanism: ramp/post that lifts on event | 3 |
| B15 | **Game rules**: score, bonus ×, extra ball, ball save, skill shot, modes/missions, tilt, high score | all; D almost none | base rules (`regole_base.gd`), mission blocks and templates, high score table | YES | NO (by design: never executed) | SCR-001: coverage report, recognisers → ready-made blocks | 2 |
| B16 | **Display / DMD text** (`.Text`, DMD libraries) | 276/350/309/271/13 | in-game display with our texts | YES | NO | map messages to our display events (texts rewritten, not copied) | 3 |
| B17 | **General illumination on/off** (GI) | 47/41/43/48/16 | GI mode (on with a ball in play, off in attract/tilt) | YES | YES | – | done |
| B18 | **Sounds on events** (`PlaySound`) | 118/104/268/106/185 | audio direction per event | YES | NO (table sounds are third-party) | event → our sound mapping; the table's own sound files never imported | 3 |
| B19 | **Nudge and tilt** | all | swipe = nudge, tilt rules | YES | N/A | – | done |
| B20 | **Random choices** (`Rnd`) | 16/4/103/16/24 | mystery award (`MISTERI`), random in blocks | PARTIAL | NO | read during SCR-001 | 4 |

### Out of scope (decided, not missing)
| What | Why |
|---|---|
| PuP videos, B2S backglass, DOF cabinet feedback | external programs and hardware of VPX cabinets; not part of a 2D game (D-016, D-032) |
| ROM-driven tables (VPinMAME, `.Solenoid`) | no ROM emulation; magnets with ROM switches stay in "magnets to do" |
| Ball shadows (flashers with "shadow") | the game draws its own ball shadow |
| The table's own images, sounds, music, script code | third-party content: never copied into the editor or the games |

## Script parts recognised by the import (2026-12-01, `AzioniScriptVPX`)
Non-light parts that the script changes, read from the script text only. "Driven" = turned into a native image with
an editor action; the rest stays as a still image and is listed with the reason ("fermo" in the census).
| Table | Parts | Driven | Appear on a hit | Follow a flipper | Shake on a hit | Rotate/sway always | Not recognised |
|---|---|---|---|---|---|---|---|
| P (Ombra) | 31 | 24 | 13 | 2 | 6 | 3 | 7 (5 changed in no recognised way, 2 shown by table rules) |
| A | 18 | 15 | 6 | 6 | 2 | 1 | 3 |
| B | 189 | 44 | 24 | 2 | 14 | 4 | 145 (most changed through collections; 9 by table rules) |
| C | 27 | 20 | 6 | 2 | 4 | 8 | 7 |
| D | 41 | 11 | 4 | 3 | 2 | 2 | 30 (mostly image swaps, B7; 6 by table rules) |
Only the pilot table has a bake with the script layers: in game its census reports 365 in game, 3 "fermo"
(two slingshot arms with depth frames, one sign shown by the table rules), 0 missing.

## Order of work that follows from this catalogue
1. **IMP-001** (B2, B3, T2, T3, T5): show/hide and moving pieces as native actions, then use the baked script layers
   in game. Done when the census of the study tables reports 0 missing *in game*.
2. **SCR-001** (B1, B5, B6, B11, B12, B15): coverage report of the script and recognisers, most frequent first:
   light state → light sequences → flashes → kick values → lock/multiball → rules.
3. **CMP-001**: automatic comparison with VPX reference photos.
4. **MAG-001** (B9), then **TT-001** turntable (B10, new task).
5. **IMP-003** (T4): raised playfields from VPX (walls on top of other walls), new task.
6. Smaller rows (B7, B13, B14, B16, B18, T16) go to the board with priority 3–4.
