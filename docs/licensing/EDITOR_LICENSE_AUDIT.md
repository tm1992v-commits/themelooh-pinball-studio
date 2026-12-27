# Licence audit of the table editor
*2026-12-27. Technical record, not legal advice. [Italiano](EDITOR_LICENSE_AUDIT.it.md). One row per file: [EDITOR_LICENSE_AUDIT.csv](EDITOR_LICENSE_AUDIT.csv). See also the [VPX audit](LICENSE_AUDIT.md) and the [TPS audit](TPS_LICENSE_AUDIT.md).*

We want TPS to have every tool needed to build a complete table, made only of code and resources that can be distributed freely, also commercially. This audit says what can be kept, what must be rewritten and what must be replaced. No code was changed while doing it.

## Result
| | A keep | B keep with conditions | C rewrite | D replace | E to verify | Total |
|---|---|---|---|---|---|---|
| VPX editor code we would import | 273 | 20 | 14 | 61 | 56 | 424 |
| TPS files in this repository | 238 | 8 | 8 | 241 | 10 | 505 |

The code that defines all 21 kinds of table element is free (GPLv3+), and so are its physics, its geometry and the 3D models in code form. The problems are around it: collections, script engine, icons, textures and the property panels.

## Classes
- **A**: GPLv3+, the same licence as TPS, or CC0. Keep notices and ship the source.
- **B**: usable; a notice, a licence text or an origin note must be added.
- **C**: no right to use it (old VPX licence, which forbids commercial use), and we need the function: rewrite.
- **D**: replace with a free alternative, or remove.
- **E**: origin or licence not certain. **Not used until it is clear.**

**Commercial use:** GPLv3 allows selling, but whoever receives the program must also receive its source under the same licence.

## VPX editor, part by part
### Table elements
| Component | A | B | C | D | E | Files |
|---|---|---|---|---|---|---|
| 3D primitive | 2 | – | – | – | 2 | 4 |
| Ball | 3 | – | – | 2 | 2 | 7 |
| Bumper | 6 | – | – | 3 | 2 | 11 |
| Decal | 2 | – | – | – | 2 | 4 |
| EM reel | 2 | – | – | – | 2 | 4 |
| Flasher | 2 | – | – | – | 2 | 4 |
| Flipper | 3 | – | – | – | 2 | 5 |
| Gate | 7 | – | – | 5 | 2 | 14 |
| Kicker | 9 | – | – | 7 | 2 | 18 |
| Light | 4 | – | – | – | 2 | 6 |
| Light sequencer | 2 | – | – | – | 2 | 4 |
| Part group | 2 | – | – | – | 2 | 4 |
| Plunger | 2 | – | – | – | 2 | 4 |
| Ramp | 2 | – | – | – | 2 | 4 |
| Rubber | 2 | – | – | – | 2 | 4 |
| Spinner | 4 | – | – | – | 2 | 6 |
| Target | 11 | – | – | 9 | 2 | 22 |
| Text box | 2 | – | – | – | 2 | 4 |
| Timer | 2 | – | – | – | 2 | 4 |
| Trigger | 7 | – | – | 3 | 2 | 12 |
| Wall / slingshot | 2 | – | – | – | 2 | 4 |

### Editor tools
| Component | A | B | C | D | E | Files |
|---|---|---|---|---|---|---|
| Collections | – | – | 2 | – | – | 2 |
| Edit operations (curves, arcs, bevels, origin) | 22 | – | – | – | – | 22 |
| Editor icons | – | 2 | – | – | – | 2 |
| Editor windows and views | 43 | – | – | – | 2 | 45 |
| Image/sound data | 2 | – | – | – | – | 2 |
| Material manager | 1 | – | – | – | – | 1 |
| Part library | 2 | – | – | – | – | 2 |
| Property panels (shared) | 2 | – | – | – | 6 | 8 |
| Script editor | 6 | – | – | – | – | 6 |
| Sound manager | 2 | – | – | – | – | 2 |
| Table | 2 | – | – | – | – | 2 |

### Engine and shared code
| Component | A | B | C | D | E | Files |
|---|---|---|---|---|---|---|
| Core services | 42 | – | – | – | – | 42 |
| Geometry and maths | 16 | – | – | – | – | 16 |
| Physics and collisions | 22 | – | – | – | – | 22 |
| Properties and default values | 4 | 1 | – | – | – | 5 |
| Script engine and API | 4 | – | 9 | – | – | 13 |
| Utilities | 25 | – | 1 | – | 2 | 28 |

### Script mechanisms
| Component | A | B | C | D | E | Files |
|---|---|---|---|---|---|---|
| Cabinet services | – | – | 1 | – | – | 1 |
| Magnets, turntable, timer, captive ball | – | – | 1 | – | – | 1 |

### Graphic resources
| Component | A | B | C | D | E | Files |
|---|---|---|---|---|---|---|
| Default textures | – | – | – | 11 | – | 11 |
| Part icons | – | – | – | 21 | – | 21 |

### Libraries
| Component | A | B | C | D | E | Files |
|---|---|---|---|---|---|---|
| Dear ImGui | – | 1 | – | – | – | 1 |
| Droid Sans | – | 1 | – | – | – | 1 |
| Forsyth (M. Storsjo) | – | 1 | – | – | – | 1 |
| FreeImage | – | 1 | – | – | – | 1 |
| ImGuiColorTextEdit (J. A. Goossens) | – | 1 | – | – | – | 1 |
| ImGuizmo | – | 1 | – | – | – | 1 |
| ImPlot | – | 1 | – | – | – | 1 |
| JetBrains Mono | – | 1 | – | – | – | 1 |
| POLE | – | 1 | – | – | – | 1 |
| Progressive mesh | – | – | – | – | 1 | 1 |
| Script editor | – | – | – | – | 3 | 3 |
| ThreadPool | – | 1 | – | – | – | 1 |
| imgui_markdown | – | 1 | – | – | – | 1 |
| miniz | – | 1 | – | – | – | 1 |
| nlohmann json | – | 1 | – | – | – | 1 |
| tinygltf | – | 1 | – | – | – | 1 |
| tinyxml2 | – | 1 | – | – | – | 1 |
| unordered_dense | – | 1 | – | – | – | 1 |
| xxHash | – | 1 | – | – | – | 1 |

## What needs work
| What | Files | Class | Why | What to do |
|---|---|---|---|---|
| Collections (groups of parts) | `src/parts/Collection.*` | C | split in February 2026 from `ui/codeview`, which has no GPL line: 90-98% of the lines come from there | rewrite: a name and a list of parts |
| Script engine | `src/core/Scriptable.*`, `ScriptInterpreter.*` | C | same origin, 45-100% of the lines | rewrite; TPS already has its own script code, to be checked (class E below) |
| Script interface list | `src/core/vpinball.idl`, `src/core/generated/*` | C | no GPL line; the generated files come from it | write our own list from the GPL code of the elements |
| Small helpers | `src/utils/eventproxy.h` | C | old file without GPL line | rewrite (113 lines) |
| Small helpers | `src/utils/hash.h` | A | VPX added the GPLv3+ line on 2026-11-30 ([commit](https://github.com/vpinball/vpinball/commit/0c707860adc7f2cd4efed0244fa0711ad443addb)); it was in class C before | keep, using the version with the line |
| Magnets, turntable, timer, captive ball | `src/scripts/core.vbs`, `controller.vbs` | C | no GPL line | rewrite in progress: see the [rewrite log](../project/REWRITE_LOG.md) |
| Property panels | `src/ui/live/editor/parts/*`, `PropertyPane.*`, `EditorTheme.h`, `ImGuiHelpers.h` | E | see the next section | ask the VPX team for the missing line, or rewrite |
| Script colouring | `textedit/VbsLex.h`, `TextEditorVbs.h`, `TextEditorLanguages.h` | E | added by VPX inside an MIT library, not marked | ask, or rewrite |
| Reduction of 3D models | `progmesh*` | E | only one of its files carries a permission sentence | meshoptimizer (MIT) can replace it |
| Old GIF/BMP decoder | `src/utils/lzwreader.*` | E | 1987 permission notice, later VPX changes not marked | use a standard image reader |
| Part icons | `src/assets/editor/*.png` | D | drawn in November 2026, no written licence | TPS draws its own icons by code; or Lucide (ISC) |
| Default textures | `Bumper*.webp`, `Kicker*.webp`, `BallEnv.exr`, `EnvMap.webp` | D | no written licence | make our own |
| 3D models as `.obj` | `src/meshes/*.obj` | D | no written licence | not needed: the `.h` models in the same folder are GPLv3+ |

## The open case: the property panels
These files have no licence line. What we know:
- They were created between 16 December 2025 and November 2026 by Vincent Bousquet, of the VPX team.
- We compared each one, when it was created, with the older VPX interface code. Almost all of the text is new: 0-15% of the lines match GPLv3+ files, 28% for the shared base and 74% for the light panel. The shared base also takes lines from the first panels. Matches with the older file without GPL line are at most one generic line per file.
- The VPX licence note says that all new contributions "were and will automatically be considered as GPLv3+". The same note also says that files without a licence line stay, for now, under the old licence.

The two sentences do not agree, so we do not call these files free. A line added by the VPX team would settle it.

## A correction to our earlier rule
`src/core/Settings_properties.inl` (default values of every element) was on our excluded list because its line is missing. All its 1394 lines, when it was created, came from `src/core/Settings.h`, which is GPLv3+. It is now class B: usable, with a note on its origin.

## TPS today
| Component | A | B | C | D | E | Files |
|---|---|---|---|---|---|---|
| Fonts | – | 2 | – | – | – | 2 |
| Native code | 62 | 1 | 1 | – | – | 64 |
| Part library pictures | – | – | – | 169 | – | 169 |
| Script mechanisms | – | – | 2 | – | – | 2 |
| Scripts for real machines | – | – | – | 72 | – | 72 |
| Sounds | 8 | – | – | – | – | 8 |
| TPS bridge to VPX physics | 12 | – | 5 | – | 4 | 21 |
| TPS editor | 34 | 1 | – | – | 4 | 39 |
| TPS game engine | 28 | – | – | – | 2 | 30 |
| TPS graphics | 35 | 3 | – | – | – | 38 |
| TPS icons | 6 | – | – | – | – | 6 |
| TPS interface | 4 | 1 | – | – | – | 5 |
| TPS tables | 4 | – | – | – | – | 4 |
| VPX physics compiled in TPS | 45 | – | – | – | – | 45 |

Parts for real machines, display and backglass plugins are not needed to build tables: they are in the [TPS audit](TPS_LICENSE_AUDIT.md).

## By kind of code
| Kind | Situation |
|---|---|
| Editor source | mostly A; property panels E; collections C |
| Behaviour of the objects | A |
| Geometry, collisions, physics | A |
| Import and export | table file code A, POLE library B. The VPX document that describes the format has no licence: we use only its facts |
| External libraries | B, except the ones in the table above |
| Graphic resources | D, except Lucide icons and fonts (B) |

## How we checked
1. Licence and copyright notice read inside each file, not in the repository licence only.
2. First and last change, and author, from the history of the official VPX repository.
3. For files without a licence line: comparison, line by line, with the files they were made from.
4. 3D models: vertices of each `.obj` compared with the GPL `.h` version.

## Not verified
- We trust the licence line written by the VPX team in its files; we did not contact the individual authors.
- The first commit found is at the current path: files moved in the past can be older.
- Library licences come from their files and from the VPX list; libraries used by those libraries were not checked.
- We did not compile the editor without the C, D and E files.
- Copyright notices are listed by a program that reads the beginning of the files; a notice in the middle can be missed.
