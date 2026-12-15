# Study: table scripts, translator, libwinevbs, visual blocks, behaviour library

*Prepared 2026-11-30. Repository state studied: `main`, commit `c580b6a` (0.36.1). Study only: **no code, engine
or dependency was changed**. Not legal advice.*


## 0. Labels
| Label | Meaning |
|---|---|
| **PRESENT** | seen in this repository's code (read, not run in this session) |
| **VERIFIED** | checked in a primary source (file or official page) on 2026-11-30 |
| **TO VERIFY** | hypothesis, estimate, or known only second-hand |
| **PROPOSAL** | a possible solution; not decided |

No test suite was run in this session (no Godot in the study environment).

## 1. What exists today

### 1.1 Script reading (PRESENT)
Table scripts are read as plain text with regular expressions. Nothing is executed.

| File (under `addons/themelooh_pinball_studio/`) | Called from | Recognises | Becomes |
|---|---|---|---|
| `motore_vpx/script_vpx.gd` | `motore/tavolo_vpx.gd` (**at game run time**) | ball speed limiter (`ABS(MAX / ball.VelX)`) called by a `_Timer`; `X.Collidable` / `X.Open` set outside any block in `_Hit` / `_UnHit`; `Name.Kick angle, force` | speed limit, part rules, kick values |
| `editor/meccaniche_script_vpx.gd` | `editor/importa_cottura.gd` | wall removed by a trigger and restored elsewhere; rotation in a `_Timer`; `New cvpmMagnet`, `InitMagnet`, `MagnetOn` | doors, spinning decorations, magnet fields (`campi`) |
| `editor/luci_script_vpx.gd` | `editor/importa_cottura.gd` | `X.State =`, `For Each … In collection`, routine names (ballsave, extraball, multiball, jackpot, battle, mission, mode), `_Hit` routines | light rules (`luce_modo`) |

Good pattern already in place: unrecognised magnet activations are reported (`magneti_da_fare`), and
`editor/copertura_vpx.gd` reports unused table data (D-029).

### 1.2 Limits of the readers (from code reading, TO VERIFY with tests)
- Line based: no handling of the line continuation `_`; `:` handled only in some places.
- Comments are cut at the first apostrophe, also inside a string.
- `calci` keeps the strongest kick per name and ignores conditions.
- Light situations are chosen by substring of the routine name (`mode` can match unrelated names).
- No overall report of "what this script does and what we did not understand".

### 1.3 Missions, lights, library (PRESENT)
- `motore/mattoncini.gd`: data-driven interpreter. 26 event types; modes `conta`, `tutti`, `sequenza`, `combo`,
  `hurry_up`, `stato`; priority modes with pause/resume, energy, variants, ball lock, multiball, collection, zones.
- Actions: ball save (also "every ball"), multiball, score multiplier, raise a drop-target group, open/close door,
  move diverter blade, light show, message, lock, release. Rewards: points, bonus multiplier, extra ball, capture,
  mystery, next zone.
- `editor/modelli_missioni.gd`: 27 mission templates, built from the parts really present on the table.
- Editor: mission tab (forms), dependency diagram `schema_missioni.gd` (**drawing only**), game simulator tab.
- `motore/regia_dati.gd`: light rules per insert, effect and sound per event, timed light shows.
- `motore/segreti.gd` (secrets), `motore/conquista.gd` (territory rules).
- Element library "I miei elementi" (`progetto_editor.gd`, `_libreria_cmd`): saves **one piece** with its images in
  `libreria_elementi/` next to the project (git-ignored).

### 1.4 CHECK FIRST: exported tables with the VPX engine (TO VERIFY)
Read in the code, **not reproduced**:
- the importer stores folder paths of the development computer in the table (`vpx_pack`,
  `progetto_editor.gd`; `vpx_cottura`, `importa_cottura.gd`);
- `TavoloVPX.file_fisica()` needs `editor2d.json` at that path, and `ScriptVPX.analizza()` reads `script.vbs` from
  `vpx_pack` at run time;
- `editor/esportazione.gd` and `editor/rilascio.gd` show no code that copies those files into the game.

Expected effect if confirmed: on another device an exported table silently falls back to the editor engine and
loses the script rules; on the development computer everything looks correct. Test: export, rename the pack and
bake folders (or run on another machine), check which engine runs. Possible fix (PROPOSAL): at import, write the
needed physics data and recognised rules **into the table** as data; never ship the third-party script.

## 2. Idea 1 – analysing the ready-made VPX scripts and recognising their functions

### 2.1 Licence situation (VERIFIED in the repository's own audit)
- All 74 files of `src/scripts/*.vbs` (VPX 10.9.0, commit `5779a6f2`) carry **no GPL line**: class C, old licence,
  no commercial use. Sample table scripts too. See `../research/vpx_files_licences.csv`.
- Rule of this project: `core.vbs` is **never opened or copied** (clean room). During this study **no `.vbs` file
  was opened**.
- Consequence: recognition must be based on (a) how a *table's own script* calls the library, as text; (b) public
  usage documentation, if its terms allow it; (c) measurements in VPX as a black box. A table script has its own
  author: read it for interoperability on tables the user may use; never redistribute or translate it into the game.

### 2.2 Recognition catalogue (PROPOSAL)
| Script construct | Today | Editor equivalent available | Missing |
|---|---|---|---|
| `X_Hit` sets `Collidable` / `IsDropped` | partial | doors, part rules | conditions, delays |
| `Name.Kick a, f` | partial | kicker kick | conditional and random kicks |
| `cvpmMagnet` | partial | magnet field | solenoid/ROM activation, script-timed cases |
| light `.State`, `For Each` | partial | light rules, groups | counters, sequences |
| rotation in `_Timer` | PRESENT | spinning decoration | other animations |
| `TimerEnabled` / `TimerInterval` / `X_Timer` | only the cases above | none general | **general timers** |
| score additions in `_Hit` | not read | points per piece, mission rewards | recogniser |
| drop-target bank reset | not read | action `rialza` | recogniser |
| ball creation / trough / multiball | not read | multiball, lock | recogniser, ball trough part |
| light sequencer calls | not read | light shows | recogniser |
| sounds | not imported (rights) | sound per event from our catalogue | event mapping only |
| other library classes (trough, saucer, ball stack, drop-target bank, turntable, mechanism) | not read | partly | **names and public behaviour TO VERIFY** |
| ROM / PinMAME callbacks | out of reach | – | ROM tables need third-party emulator and ROMs: exclude |

### 2.3 First useful step (PROPOSAL)
A **script coverage report** (same spirit as `copertura_vpx.gd`): for one table, list routines, events, library
classes created, members written; mark each *recognised / partly / unknown*; count them. Run it on the tables the
owner may use, keep the results local, and let the counts decide which recogniser to write first.

## 3. Idea 2 – a translator from VBScript functions to GDScript equivalents

Recommended meaning of "translator": **VBScript → table data** (blocks, rules, parts) that existing GDScript code
already runs. Not VBScript → GDScript source: generated code would run third-party logic, conflicts with D-013 and
inherits the licence of the source script.

| Level | What | Pros | Cons |
|---|---|---|---|
| L1 | extend the current regex recognisers | small, no dependency | fragile with real scripts |
| L2 (**proposed target**) | our own tokenizer + parser in GDScript producing a syntax tree; recognisers work on the tree and emit data; coverage report | robust, testable, keeps D-007 and D-013 | real work; VBScript grammar has corner cases |
| L3 | execute the original script (section 4) | highest compatibility | native library, object model, safety, licences |

Steps for L2: (1) corpus of **our own** test scripts covering each construct; (2) tokenizer (comments, strings, `_`,
`:`); (3) parser for `Sub/Function`, `If`, `Select`, `For`, `With`, assignments, calls; (4) port the three existing
readers onto the tree with their tests unchanged; (5) coverage report; (6) new recognisers one by one, each measured
against VPX.

References for L2 (VERIFIED licence files):
| Project | What | Licence | Note |
|---|---|---|---|
| https://github.com/francisdb/vbscript.rs (`bae269f`, 2026-09-20) | Rust lexer/parser, tested against `cscript` and many scripts | MIT | Rust: using it would add a dependency; useful as behaviour reference |
| https://github.com/vpdb/vpx-js (`e8a6d6f`, 2020-11-12) | VBScript → JavaScript transpiler for VPX tables | `LICENSE` GPL v2; 83 of 86 files in `lib/scripting` say "or later"; `package.json` says `GPL-2.0` | check **file by file** before reusing; the 3 files without "or later" and the grammar need their own check; do not use its physics or script library parts |
| Wine `parser.y` (inside libwinevbs) | reference grammar | LGPL-2.1-or-later | reference |

Anything translated needs a row in `../licensing/SOURCE_PROVENANCE.md` and a credit (guard LIC-003).

## 4. Idea 3 – libwinevbs

Source: https://github.com/vpinball/libwinevbs – read at `47d6341` (2026-11-27). VPCommunity pins
`db90ea99` (0.10.4).

### 4.1 Facts (VERIFIED by reading the repository; **not built, not run**)
- VBScript engine extracted from Wine, packaged as a C library, with OLE Automation, RegExp, `Scripting.Dictionary`,
  `Scripting.FileSystemObject` and `WScript.Shell`.
- Build targets listed in its README: Linux x64 and aarch64, macOS, iOS, Android arm64, Windows MinGW.
- API: `libwinevbs_init` (callbacks `log`, `create_object`), `libwinevbs_shutdown`; the rest is COM:
  `IActiveScript`, `IActiveScriptParse`, host objects through `IDispatch` and `AddNamedItem`.
- VPX uses it as its script engine on non-Windows builds (VPCommunity `docs/vpx/VPX_ARCHITECTURE.md`).
- Licence: no top-level licence file; Wine sources carry LGPL-2.1-or-later headers (compatible with GPL-3.0-or-later);
  several headers and generated files have no header. Headers in `atl/` and `atlmfc/` declare portions derived from
  ReactOS ATL, Microsoft ATL (`atlsafe.h`) or MFC reference material: **origin to clarify; do not use them**.
- **Safety:** `FileSystemObject`, `Dictionary` and `WScript.Shell` are created inside the library, **without asking
  the host callback**. On the POSIX layer (`src/wine.c`) file open/create is implemented (a script can read and
  write files the process can access); delete, process start and `ShellExecute` are stubs there. Windows behaviour:
  TO VERIFY. Wine's code also has a security-manager hook that may let a host block these
  objects: TO VERIFY. A table script is untrusted code.

### 4.2 Can it help?
| Use | Verdict (PROPOSAL) | What it would need |
|---|---|---|
| **Read** scripts (get a syntax tree) | poor fit: no public parser API seen (TO VERIFY) | internal Wine structures; L2 is simpler |
| **Observe** behaviour: run a script in a separate developer tool with fake objects and log calls | possible, worth a small spike later | native harness, fake object model, sandbox; many tables load `core.vbs` from the user's own VPX copy (never shipped) |
| **Run** original scripts inside the game | **not recommended** | GDExtension, our `IDispatch` bridge for every part, property and event, timers, collections, per-platform builds, sandbox, legal review |

### 4.3 Obstacles
- The VPX script bridge and API description (`Scriptable.*`, `ScriptInterpreter.*`, `vpinball.idl`, generated
  proxies) are **not GPL**: a bridge must be written independently from member names in GPL headers and observed
  behaviour (see VPCommunity `docs/vpx/VPX_NON_GPL_COMPONENTS.md`).
- Script library not usable (section 2.1).
- Legal: the FSF FAQ distinguishes a script that is only data for an interpreter from a script that uses bindings to
  GPL facilities (then it should be GPL-compatible). Source seen second-hand only (the official page
  https://www.gnu.org/licenses/gpl-faq.html#IfInterpreterIsGPL was not reachable): **re-read it and get legal advice**
  before running third-party scripts against our GPL engine.
- Decisions: D-007 (GDScript only, no external libraries; note the C++ part added in 0.36) and D-013 (blocks, no
  external code execution). Changing them is the owner's choice.

## 5. Idea 4 – visual block system without programming

Base already working (section 1.3). Keep **one data model** in the table file; the visual editor is another view of
it, and old tables must keep loading.

| Mechanic asked | Today | Gap (PROPOSAL) |
|---|---|---|
| Missions | PRESENT | free graph view and editing |
| Scores | PRESENT (points, multipliers) | variables and counters usable in conditions |
| Multiball | PRESENT | more start/end triggers and jackpot rules |
| Lights | PRESENT (rules, shows) | drive lights from any block |
| Sequences | PARTIAL (hit order, light shows) | **timed action sequences** (A, wait 2 s, B) |
| Effects | PARTIAL (effect/sound per event) | flasher/bloom piece (GFX-004, ELM-003) |
| Timers | PARTIAL (mission, phase, ball-save times) | **general named timers**: start, stop, repeat, expired |
| Conditions | PARTIAL (unlock rules) | if/and/or on state and variables |
| Other devices | doors, blades, drop targets | actions for magnets, kickers (hold, kick), gates, moving bar |
| Triggers | table hits and conquest events | ball start, ball lost, multiball end, tilt, timer, variable change |

Order proposed: (1) timers, variables, new triggers and actions in the interpreter, with tests; (2) forms in the
editor; (3) graph view with Godot's built-in `GraphEdit` / `GraphNode` (no new dependency; check its current status
in Godot 4.7); (4) simulator shows the active node. Every new editor action also exists as a command (D-014).

Design references (VERIFIED licence files; ideas first):
- Mission Pinball Framework, https://github.com/missionpinball/mpf, MIT. Its device list is a useful checklist:
  timers, logic blocks, state machine, shots and shot groups, sequence and combo shots, ball save, ball hold,
  multiball and lock, extra ball, achievements, shows.
- Visual Pinball Engine visual scripting docs, https://github.com/freezy/VisualPinball.Engine,
  GPL-3.0-or-later in sampled file headers. Node families: coils, switches, lamps, variables (incl. per player),
  events, displays.
- Godot Block Coding, https://github.com/endlessm/godot-block-coding, MIT, declared experimental and educational:
  reference only (it targets general coding, not table rules).

## 6. Idea 5 – library of ready behaviours, usable while editing

Today: mission templates (rules only) and single-piece elements (no rules, no licence data).

**PROPOSAL – "behaviour package"** (a text file like `.tavolo`):
- name, description IT/EN, author, licence, source;
- required roles (e.g. "1 kicker", "3 drop targets in a group"), optional new pieces;
- missions/blocks, timers, light rules, light shows, sound and effect mappings, own images;
- version of the format.

Insert flow: choose package → editor matches roles to existing pieces (or adds them) → one command, one undo →
CHECK. First packages: drop-target bank with reset, ball lock and multiball, skill shot, kickback rearm, timed
hurry-up, magnet hold and release, one-way door.

Found while studying (TO VERIFY with a test): the current element file stores only `chiave`, `pezzo`, `immagini`,
`data`; the licence entry of an image is not carried to the new table, so it would appear as unknown and stop the
official release. Carry the licence record with the element.

## 7. Proposed order of work (each block needs the owner's go-ahead)

| Step | Block | Why first | Depends on |
|---|---|---|---|
| 0 | Reproduce 1.4; check the element licence point; fix outdated documents (below) | correctness and licences | – |
| 1 | Script coverage report | measures what matters | – |
| 2 | Parser L2 and port of the three readers | solid base | 1 |
| 3 | Timers, variables, triggers, actions in blocks | needed by translator and packages | – |
| 4 | Behaviour packages | visible result for table makers | 3 |
| 5 | Graph editor view | usability | 3 |
| 6 | New recognisers, measured against VPX | compatibility | 2, 3 |
| 7 | Assets pipeline (see the assets study) | graphics | licence checks |
| 8 | Optional libwinevbs spike, developer tool only | only if 1-6 are not enough | D-007/D-013 decision, legal check |

The existing next actions (lights, script devices, device speed, one-click import) stay as written: the owner
chooses the priority.

### Outdated or inconsistent documents seen (VERIFIED by reading)
- `../LICENSING.md` §2.3 says VPX was only studied and no line comes from third-party projects; `../licensing/LICENSE_AUDIT.md`
  §5 says no VPX file has been translated. Both predate the engine port recorded in `CREDITS.md` and
  `SOURCE_PROVENANCE.md`.
- `../project/REGRESSION_STATUS.md` shows 0.34-dev results; commit `d541497` (0.36.0) reports newer counts.
- D-007 says "GDScript only, no external libraries"; 0.36 ships a C++ GDExtension built with godot-cpp.
- `../project/TASK_BOARD.md`: the rows EDT-001 and DOC-001 are merged into each other.
- Handover documents are dated 2026-11-29; the newest public commit is dated 2026-11-28.

## 8. Open questions for the owner
1. Keep D-013 (blocks only, no execution of table scripts)? *Proposed: yes.*
2. Translator = produces editor data, not GDScript code? *Proposed: yes.*
3. Allow a native developer tool with libwinevbs later, outside the game? *Proposed: decide after step 6.*
4. Which comes first: these blocks, or the existing next actions (lights, devices, speed, import)?
5. Which tables may be used as the test corpus (own tables or with permission)?
6. Accept CC BY-SA 4.0 art in ready-made content? See the assets study.

## 9. How to resume
Read `../START_HERE.md`, `../project/NEXT_SESSION.md`, this document and
[ASSETS_AND_LICENCES_STUDY.md](ASSETS_AND_LICENCES_STUDY.md); check git; report differences; ask the owner the
questions of section 8. **Do not implement, change the engine or install dependencies without the go-ahead.**

Not covered by this study: a shared ChatGPT conversation titled "Analisi libreria pinball" could not be read (only
its title was visible). If the owner pastes its text, add it here.

## 10. Check of 2026-12-01 (code reading in the development tree)
- **1.4 confirmed by reading the code** (not yet reproduced by running an export): `TavoloVPX.file_fisica()` looks
  for `editor2d.json` only at `vpx_fisica` (never written by any code), at `vpx_cottura` (absolute bake folder of the
  development computer) or at the `--vpx_cottura` argument; `ScriptVPX.analizza()` reads `script.vbs` from the
  absolute `vpx_pack` folder; `editor/esportazione.gd` and `editor/rilascio.gd` copy neither. On another device the
  game falls back to the editor engine without the script rules. Fix planned before the one-click import (step G):
  write the physics data (`editor2d.json` content, with the GPL engine data only) and the recognised rules into the
  exported table; never ship the table's third-party script.
- **Element library licence confirmed**: the saved element keeps `chiave`, `pezzo`, `immagini`, `data`, no licence
  record.
