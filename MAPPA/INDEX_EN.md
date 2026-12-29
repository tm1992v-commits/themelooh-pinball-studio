# TPS technical map (English entry point)
**Do not read it all.** Use it when you have a problem or a change to make: find the row, open **one** card, go to the files. Cards are written in Italian, but file names, functions, tables and links read the same in any language. Italian index: [INDICE](INDICE.md).
*TPS (TheMelooh Pinball Studio) is a Godot 4.7 plugin, Linux only. The physics engine is the original Visual Pinball X C++ code.*

## I have this problem
| Problem | Card |
|---|---|
| The ball goes through, stops, or bounces wrong | [MOTORE_VPX](MOTORE_VPX.md), then the card of that part |
| A part is hit but nothing happens | [SCRIPT_DEI_TAVOLI](SCRIPT_DEI_TAVOLI.md) |
| Magnet, turntable, captive ball or impulse does not work | [MAGNETI_E_PIATTI](MAGNETI_E_PIATTI.md) |
| The game does not start, coin or keys | [PALETTE_E_COMANDI](PALETTE_E_COMANDI.md) |
| PRO editor: something is not visible or not saved | [EDITOR_PRO](EDITOR_PRO.md) |
| "Play" does not prepare the table, wrong images | [COTTURA_PRO](COTTURA_PRO.md) |
| In game a part looks wrong or covers the ball | [GRAFICA_IN_GIOCO](GRAFICA_IN_GIOCO.md) |
| Works in the editor, not in the exported game | [ESPORTAZIONE](ESPORTAZIONE.md) |
| Sound missing or doubled | [AUDIO](AUDIO.md) |
| Slow game | [PRESTAZIONI](PRESTAZIONI.md) |
| May I use this file or code? | [LICENZE](LICENZE.md) |

## Areas
Editor: [EDITOR_SEMPLICE](EDITOR_SEMPLICE.md) (simple mode, millimetres, no script), [EDITOR_PRO](EDITOR_PRO.md) (VPX format).
Engine: [MOTORE_VPX](MOTORE_VPX.md) (approved physics, do not change), [FISICA_SEMPLICE](FISICA_SEMPLICE.md) (old fallback engine), [SCRIPT_DEI_TAVOLI](SCRIPT_DEI_TAVOLI.md) (VBScript and GDScript).
Parts: [PALETTE_E_COMANDI](PALETTE_E_COMANDI.md) flippers and keys, [MURI_FIONDE_GOMME](MURI_FIONDE_GOMME.md) walls, slingshots, rubbers, [RAMPE_E_BINARI](RAMPE_E_BINARI.md) ramps and wires, [BUMPER_BERSAGLI_SPINNER](BUMPER_BERSAGLI_SPINNER.md) bumpers, targets, spinners, gates, triggers, [BUCHE_E_LANCIATORE](BUCHE_E_LANCIATORE.md) kickers and plunger, [MAGNETI_E_PIATTI](MAGNETI_E_PIATTI.md) magnets and turntables.
Look and sound: [COTTURA_PRO](COTTURA_PRO.md) 3D to 2D images, [GRAFICA_IN_GIOCO](GRAFICA_IN_GIOCO.md) in-game drawing, [LUCI](LUCI.md) lights, flashers, sequences, [MENU_E_TABELLONE](MENU_E_TABELLONE.md) menu and score display, [AUDIO](AUDIO.md).
Game: [REGOLE_E_MISSIONI](REGOLE_E_MISSIONI.md) rules, score, missions. In and out: [IMPORTAZIONE](IMPORTAZIONE.md), [ESPORTAZIONE](ESPORTAZIONE.md).
Checks: [PROVE_E_STRUMENTI](PROVE_E_STRUMENTI.md) which test to run, [PRESTAZIONI](PRESTAZIONI.md), [LICENZE](LICENZE.md), [DIPENDENZE](DIPENDENZE.md) who uses what (generated: search it, do not read it).

## How to read a card
| Italian heading | Meaning |
|---|---|
| Dove si interviene | Where to make changes: file, purpose, functions to start from |
| Dipendenze e rischi | Dependencies and risks |
| Decisioni / Regole decise | Decisions already taken: do not undo without asking |
| Guasti già visti: Sintomo, Causa, Rimedio | Known faults: symptom, cause, fix |
| Prove | Tests to run |
| Limiti noti | Known limits |

## Data flow
```
PRO (VPX pack) ──► PRO baking ─┬─ editor2d.json ─► VPX engine ─┐
VUPIICS baking ──► import ─────┤                                ├─► game ─► export
                               └─ play2d.json ───► 2D graphics ─┤
Simple mode (mm) ► traduci_editor ─────────────► VPX engine ─┘
Table script ◄──► VPX engine (events and commands)
```

## Keeping it up to date
1. Whoever changes a part updates **its card** in the same commit.
2. `python3 tools/mappa.py controlla` must report zero errors.
3. A card stays under 80 lines. No local paths, personal data or names of other people's tables.
