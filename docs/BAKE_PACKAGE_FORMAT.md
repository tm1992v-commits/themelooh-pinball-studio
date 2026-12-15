# Bake package format (version 1)

*Specification of the folder written by the 2D export ("bake") and read by the plugin importer. Status 2026-11-29:
checker and manifest **implemented** in the plugin (`addons/themelooh_pinball_studio/editor/pacchetto_cottura.gd`, test
`tests/test_pacchetto.tscn`); since 2026-11-29 the export of the VPX fork writes the manifest itself at the end of the
final step (SHA-256 computed in the export module, checked against `sha256sum`).*

## 1. Goal
A bake must be usable **without VPX installed**, on another PC, and checkable before import: which version made it,
whether a file is missing or changed, and what the import will give. Nothing is guessed: what cannot be checked is
reported as a warning.

## 2. Files of a package (one folder per table, `<table>_2d/`)
| File | Required | Content | If missing |
|---|---|---|---|
| `play2d.json` | yes | `formato_versione` (1), image size `larghezza`/`altezza`, camera `inv_vp` (16 numbers), `pagine_atlante`, moving parts `parti` | import **fails** |
| `fondo.png` | expected | playfield with every fixed part, size = `larghezza` × `altezza` | **partial**: no drawn playfield |
| `sopra.png` | optional | what is drawn above the ball (ramps, plastics) | warning |
| `atlas.png`, `atlas_1.png` … `atlas_{n-1}.png` | expected (`n` = `pagine_atlante`) | frames of moving parts | **partial**: those parts have no image |
| `palla.png` | optional | ball image | warning: the editor ball is used |
| `editor2d.json` | expected | exact hit shapes (`urti`), physics values, ball, materials for the VPX engine port | **partial**: the editor physics is used |
| `distanza.bin` | optional | height of the visible top of every pixel (32-bit floats, `larghezza` × `altezza`): the ball is hidden only where a part is higher than it | the ball is never hidden by parts |
| `trasparenza.bin`, `distanza_opaca.bin` | optional (since 2026-12-03, listed in `play2d.json`) | how much of the ball shows through see-through parts (from the material opacity VPX draws them with) and the height of the opaque top only | see-through parts hide the ball like opaque ones (as before) |
| other files | optional | helpers of the export | – |

Since 2026-11-29 `play2d.json` `parti` can hold parts of type **`script`**: parts the table script shows / hides or
drops / raises (`Visible`, `IsDropped`, also through `For Each` on collections), baked even when invisible at the
start; frame `valore` 0 = hidden (empty), 1 = shown. `editor2d.json` lists them in `pezzi_script` (`nome`, `proprieta`,
start state `visibile`, `abbassato`, `solido`).
Since 2026-12-02 `parti` can also hold parts of type **`trigger`** (visible rollovers: 3 states, animation data,
drawn by state). `editor2d.json` lists visible parts completely hidden by others in `parti_nascoste`; materials carry
`opacity` and `opacity_attiva`.
| `pacchetto.json` | yes from version 1 | manifest (section 3) | warning: old bake, integrity not checkable |

## 3. Manifest `pacchetto.json`
```json
{
  "schema": "pinball-editor-2d/bake",
  "versione_schema": 1,
  "creato": "2026-11-29T23:10:00Z",
  "origine": {"programma": "...", "versione": "...", "profilo": "...", "tavolo": "..."},
  "file": {"fondo.png": {"byte": 123456, "sha256": "..."}, "play2d.json": {"byte": 789, "sha256": "..."}}
}
```
- `file` lists every file of the folder (no subfolders) except the manifest itself.
- `origine` is free information about who baked (never personal data).
- A plugin refuses a `versione_schema` newer than the one it knows, with the message "update the plugin".

## 4. Result of the check (before every import)
| Result | When |
|---|---|
| **riuscita** (success) | every check passed |
| **con avvisi** (with warnings) | import is complete, but something optional is missing or cannot be checked (e.g. no manifest, background size differs) |
| **parziale** (partial) | import works only in part: missing atlas pages, missing `fondo.png` or `editor2d.json`, files changed after the bake |
| **non riuscita** (failed) | no `play2d.json`, unreadable JSON, invalid camera or size, manifest of an unknown or newer schema, `play2d.json` changed or missing in the manifest |

The importer stops on "non riuscita" with the full report; otherwise it imports and adds one line to its message
("Controllo del pacchetto: …"). The full report (one line per check) is in the `rapporto` field of the result.

## 5. Not done yet (next steps)
1. ~~The export writes `pacchetto.json` itself~~ **done 2026-11-29** (VPX fork, `Export2D.cpp` `WriteManifest`: program
   version, memory profile, table file name only, never a path). Older bakes: the plugin can still write it with
   `scrivi_manifesto()`.
2. Report saved next to the imported table (`rapporti/`) and shown in the import wizard.
3. Script, lights and unsupported parts listed in the package (`non_supportati`), as required for the one-click
   "IMPORTA TAVOLO VPX" procedure.
