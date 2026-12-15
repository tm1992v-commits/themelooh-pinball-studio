# Test matrix

## A. Suites
| Suite | What it covers | Command (from the project root) |
|---|---|---|
| Licence guard | every source naming an external project is in `SOURCE_PROVENANCE.md` | `godot --headless --path . res://tests/test_licenze.tscn` |
| Physics (brief) | the 11 cases of `PHYSICS_TESTS.md` §A, benchmark tables, monitor statistics | `godot --headless --fixed-fps 60 --path . res://tests/test_fisica.tscn` |
| Editor | commands, undo/redo, save/reopen, shapes, levels, crossings, importer, export checks | `godot --headless --path . res://tests/test_editor.tscn` |
| Engine | physics: rebounds, targets, gates, tunnelling, ramps | `godot --headless --fixed-fps 60 --path . res://tests/test_motore.tscn` |
| Mission blocks | interpreter, templates, timers inside missions | `godot --headless --fixed-fps 60 --path . res://tests/test_mattoncini.tscn` |
| Acceptance | every piece in real play, with drawing | `godot --path . res://tests/test_collaudo.tscn` (window or virtual screen) |
| Release | export packages | `godot --headless --path . res://tests/test_rilascio.tscn` |
| Bake package | manifest, SHA-256 integrity, result «riuscita / con avvisi / parziale / non riuscita» (`../BAKE_PACKAGE_FORMAT.md`) | `godot --headless --path . res://tests/test_pacchetto.tscn` |
| Plugin install | the plugin in a brand-new empty project: import, enable, autoloads, game starts, disable, re-enable | `tools/prova_plugin.sh /path/to/godot` |
| Slingshots | every slingshot hit of a game on a VPX-engine table starts the drawn animation and the light flash (exit 1 if not) | `godot --path . res://tools/prova_fionde.tscn -- --tavolo_file=TABLE [--secondi=60]` (window) |
| Draw order | a still ball under raised parts (disc, ramps, covers) must be hidden, on free playfield visible (screenshots; exit 1 if not) | `godot --path . res://tools/prova_ordine_disegno.tscn -- --tavolo_file=TABLE [--punti=name:x:y:coperta\|vede,...] [--risoluzione=720]` (window; default points are for the pilot table) |
| Launch by touch | normal game, touches only: START, ball on the plunger, hold and release in the plunger corner, ball leaves the lane (exit 1 if not) | `godot --path . res://tools/prova_lancio_touch.tscn -- --tavolo_file=TABLE [--tocco=0.8:0.9] [--tieni=0.8]` (window) |
| Plunger image | spring image and plunger position while holding / releasing | `godot --path . res://tools/prova_molla.tscn -- --tavolo_file=TABLE --partita [--foto_dir=DIR]` (window) |
| Spinners / gates | a ball through each spinner/gate: engine events, blade angle / opening, screenshots (exit 1 if one does not move) | `godot --path . res://tools/prova_spinner.tscn -- --tavolo_file=TABLE [--famiglia=cancelli] [--partita=120]` (window) |
| Ball on ramps | a real shot up the top-left ramp, a photo every 50 ms, ball visible except under higher parts | `godot --path . res://tools/prova_rampa.tscn -- --tavolo_file=TABLE --foto_dir=DIR` (window) |
| Rollovers | a ball over a wire rollover: it goes down and up on screen (test images) | `godot --path . res://tools/prova_rollover.tscn -- --tavolo_file=TABLE --sensore=sw4 --foto_dir=DIR` (window) |
| Draw order grid | grid scan of the whole table (ball on the playfield and ON TOP of every tall part) against the baked heights | `tools/scansione_ordine.tscn` + `python3 tools/mappa_ordine.py` (see the tool headers) |
| VPX bench | VPX engine against shots recorded in VPX (GDScript and native part) | `godot --headless --path . res://tools/banco_vpx.tscn -- --cottura=BAKE --misura=SHOTS.json` (needs a bake you may use) |

Results: `../project/REGRESSION_STATUS.md`.

## B. Kinds of test required by the brief
| Kind | Where | Status |
|---|---|---|
| Functional (create, edit, save, close, reopen, export, debug, ball interaction, collisions, events, drawing) | editor + acceptance | covered; mapping per element: §C |
| Integration (many objects together) | acceptance, stuck-ball hunt on full tables | covered on ready-made tables |
| Regression | all suites before and after every change | rule |
| Performance | `PERFORMANCE_TESTS.md`, `tools/benchmark.sh` | PC measured; phone and Pi missing |
| Licence | `tests/test_licenze.tscn` | active, in CI |

## C. Element matrix (task ELM-001)
Conditions: 1 editor · 2 properties · 3 saved · 4 exported · 5 runtime · 6 physics · 7 tested · 8 documented in the
manual · 9 licence recorded. Cells are filled only after checking code and tests; "?" = not checked yet.

| Element | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 |
|---|---|---|---|---|---|---|---|---|---|
| Flipper | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Bumper | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Slingshot / rubber segment | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Standup target / bank of targets | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Drop target row | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Spinner | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Rollover / sensor | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Kicker / hole / scoop / drain hole | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Plunger | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| One-way gate | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Diverter (playfield / ramp) | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Magnet, gravity well | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Captive ball | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Door / moving bar | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Wall, post, island | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Ramp, wire ramp, conveyor ramp | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Raised playfield, gap | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Light, light show | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Element from image | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| Ball trough, flasher, timer, light sequence | no | no | no | no | no | no | no | no | – |


### One command for everything: `tools/prova_tutto.sh`
`tools/prova_tutto.sh --tavolo_file=FILE.tavolo [--seme=N] [--solo-suite]` runs the 8 test suites and, on the given
table, the ball test tools; then it prints one line per proof (name, verdict, numbers, time) and exits non-zero when
something failed (0 all good, 1 a proof failed, 2 wrong usage: arguments, Godot not found, table not found).
`GODOT=/path/to/godot` chooses the engine (default: `godot` in PATH, then the project's 4.7.2). Logs go to a temporary
folder, removed when everything passes and kept (path printed) when something fails. `--solo-suite` runs the 8 suites
only (no table needed). Whole run about 10 minutes (03/12/2026, development machine).

| proof | needs a window | engine | notes |
|---|---|---|---|
| `tests/test_collaudo` | yes | editor | counts the pixels changed in a real window |
| `tests/test_editor`, `test_fisica`, `test_licenze`, `test_mattoncini`, `test_motore`, `test_pacchetto`, `test_rilascio` | no (`--headless`) | both | |
| `tools/prova_collisione` (ramp007) | no (`--headless --fixed-fps 60`) | editor and VPX | exits 1 on a wrong case, 2 when the part cannot be commanded with that engine; with the editor engine it prints two `ERROR: Convex decomposing failed!` (curved walls Godot cannot split into convex pieces) and that is not a failure |
| `tools/prova_collisione` (rsaveball, wallloop) | no (`--headless --fixed-fps 60`) | VPX | parts that start switched off |
| `tools/prova_rampa` | yes | VPX | photographs the window; exits 1 when the ball is wrongly hidden |
| `tools/prova_fionde` | yes | VPX | exits 1 when no slingshot is hit |
| `tools/prova_azione_solido` | no (`--headless --fixed-fps 60`) | editor | builds its own table: do **not** pass `--tavolo_file` |
| `tools/prova_lancio_touch` | yes | VPX | under `--headless` the fake touch does not load the plunger (`caricando=false`) and the tool exits 1: that is the missing window, not a defect |
| `tools/caccia_incastri` | no (`--headless --fixed-fps 60`) | editor | always exits 0 (it ends with `get_tree().quit()`), so the script fails it only when `CACCIA_FINE` is missing. `CACCIA_FINE balls out interventions` = balls thrown / balls that left the table (x < -30, x > width+30, y < -30; the drain does not count) / safety-net interventions (engine counter `incastri`, objective 0, not reached on real tables yet). Every `CACCIA_FERMA` is a ball still for more than 2 s outside a hole; every `CACCIA_INTERVENTO` is where a safety net stepped in |

### `--seme=N`: repeatable runs
`tools/caccia_incastri` (default 21112026), `tools/prova_posto_kicker` (default 2311), `tools/prova_rampa` and
`tools/prova_fionde` (default: random, as before) accept `--seme=N`; `prova_tutto.sh` passes a fixed seed by default.
Same seed = same result only where the run is driven by fixed frames: two `caccia_incastri` runs with `--seme=21112026`
give `CACCIA_FINE 300 7 19` (7 balls out of the table, 19 safety interventions) and the same 10 stuck balls, while
`--seme=7` gives `CACCIA_FINE 300 2 27` and 13 stuck balls. `tools/prova_rampa` and `tools/prova_fionde` run in real
time in a window, so their numbers still change from run to run (measured: 17 and 9 slingshot hits with the same seed):
read them as health, not as a fingerprint.
