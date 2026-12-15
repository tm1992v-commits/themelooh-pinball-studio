# Architecture

*How to run and test: `../DEVELOPMENT.md`. This page explains how the parts fit together.*

## Plugin structure (0.36)
All paths below are inside `addons/themelooh_pinball_studio/`.
- `plugin.cfg`, `plugin.gd`: the EditorPlugin. Main-screen tab "Pinball" (instance of `editor/editor.tscn`),
  Project → Tools items, autoloads `Parametri`, `Audio`, `Comandi` added on enable and removed on disable.
- **Editor only**: `editor/` (table editor, importers, exporters, checks). Scripts are `@tool` so they run inside the
  Godot editor; in the stand-alone program the same scene is the main window.
- **Runtime** (needed by exported games): `motore/`, `motore_vpx/` (+ `bin/` native libraries and
  `pinball_vpx.gdextension`), `grafica/`, `audio/`, `interfaccia/`, `config/`, `dati/`, `scenes/main.tscn`, `tavoli/`.
  `motore/main.gd` (game entry, used by `scenes/main.tscn`) and `editor/comandi_ai.gd` are not `@tool` on purpose: they start a game or a command-line job.
- Inside the Godot editor the plugin never touches the editor window, the audio buses or keyboard shortcuts while
  the Pinball tab is hidden.
- `motore_cpp/` (repository root): C++ source of the native part; `tests/`, `tools/`: not part of the addon.

## Layers
| Layer (brief) | Where today | Notes |
|---|---|---|
| 1 Editor | `editor/editor.gd` (interface), `editor/vista_tavolo.gd` (view), `editor/schede.gd` (property panels) | changes data **only** through commands |
| 2 Object library | `editor/progetto_editor.gd` (piece definitions and commands), `editor/guida_pezzi.gd` | element-from-image library in the project folder |
| 3 Physics engine | editor engine: `motore/tavolo_fisico.gd`, `motore/pallina.gd`, `motore/binario.gd`; VPX engine: `motore_vpx/*.gd` + native `motore_cpp/`, game glue `motore/tavolo_vpx.gd` | one file holds most pieces of the editor engine (debt PHY-006) |
| 4 Graphics engine | `grafica/vista_2d.gd`, `grafica/pittore_pezzi.gd`, `grafica/regia_luci_2d.gd` | pieces baked into images |
| 5 Events | `motore/mattoncini.gd` (blocks), `motore/regole_base.gd`, `motore/regia_dati.gd` | event → condition → action |
| 6 Audio | `motore/audio.gd` | sounds per event, music per table/mission |
| 7 Export | `editor/esportazione.gd`, `editor/rilascio.gd` | Godot export templates |
| 8 Debug and profiling | `tools/` (tracer, stuck-ball hunt, probes), CHECK in the editor | performance monitor missing (PERF-001) |
| 9 Resources | project folder (`immagini/`, sounds), licence register `editor/licenze_progetto.gd` | |

## Coordinates and heights
Millimetres, origin top-left of the playfield, Y downwards. Every piece has `livello` (level, 0 = playfield).
Raised playfields are polygons with their own height and edges (`editor/piani.gd`); ramps and wire ramps are
**1-dimensional paths** with a height per point (`motore/binario.gd`): a ball on a ramp follows the path, so two
ramps never touch each other physically. Crossings (`editor/incroci.gd`) record for each crossing which path is
above, below or joined. Drawing order ≠ collision: collision depends on level and path, never on draw order.

## Path of an element (example: a bumper)
1. **Created** – the toolbar or an AI command calls `ProgettoEditor.esegui({"cmd": "aggiungi", …})`
   (`editor/progetto_editor.gd:35`, `_aggiungi` at `:903`). Every change goes on the undo stack.
2. **Properties** – the panel (`editor/schede.gd`) sends `imposta` commands; values live in the project dictionary.
3. **Saved** – `ProgettoEditor.salva(dir)` (`:749`) writes the project folder; the table part is written by
   `FileTavolo.salva(desc, path)` (`motore/file_tavolo.gd:11`) as a `var_to_str` text dictionary (`.tavolo`).
4. **Converted** – PLAY/DEBUG writes a test table (`salva_prova`, `:765`); export (`Esportazione.esporta`,
   `editor/esportazione.gd:99`) copies the runtime, the `.tavolo` and the resources into a Godot project and builds it.
5. **Loaded** – `motore/main.gd` reads `--tavolo_file` (or `res://gioco/tavolo.tavolo`) with `FileTavolo.leggi`.
6. **Physical properties** – `TavoloFisico._init(descrizione)` (`motore/tavolo_fisico.gd:81`) and `_ready` build
   bodies per type (`_crea_bumper` `:398`, `_crea_muro` `:207`, `_crea_fionda` `:424`, …).
7. **Collisions** – Godot 2D physics at 240 steps/s; the ball (`motore/pallina.gd`, `RigidBody2D`, CCD cast shape)
   corrects rebounds in `_integrate_forces`; pieces apply impulses in `TavoloFisico._physics_process`.
8. **Drawn** – `Vista2D.prepara` (`grafica/vista_2d.gd:85`) bakes static pieces into images (`_prerendi`, `_cuoci`);
   moving parts are drawn by `PittorePezzi`.
9. **Interaction** – the engine emits events (hit, lane, hole…) read by blocks, light direction and audio.

The same steps 5-9 run in the editor's PLAY and in the exported game (D-006).

## Data formats
- Project folder: project dictionary + `.tavolo` + images/sounds. Old table files stay readable (tests open the
  ready-made tables of every version).
- VPX import: `editor/importa_vpx.gd` reads VPX "pack" tables (`.vpz`/folder) and converts shapes only.

## Glossary (Italian names in the code)
tavolo = table · pezzo = piece · pallina = ball · paletta = flipper · fionda = slingshot · bersaglio = target ·
buca = hole/kicker · rampa = ramp · binario = path/wire ramp · piano (rialzato) = (raised) playfield ·
livello = level · varco = gap · incrocio = crossing · cancello = gate · nastro = conveyor ramp ·
mattoncini = mission blocks · regia = light/sound direction · motore = engine · collaudo = acceptance test ·
prova = test · esporta = export · cuoci/prerendi = bake.
