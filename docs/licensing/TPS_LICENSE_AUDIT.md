# Licence audit of TPS
*2026-12-27. Technical record, not legal advice. [Italiano](TPS_LICENSE_AUDIT.it.md). See also the [VPX audit](LICENSE_AUDIT.md), the [editor audit](EDITOR_LICENSE_AUDIT.md) and the [rewrite log](../project/REWRITE_LOG.md).*

We checked TPS file by file against VPX. The rule: a file taken from VPX without the line `license:GPLv3+`, and without a free licence of its own, is not to be used.

**Our own mistake.** From 18 December some of the parts that our VPX audit had excluded were copied into TPS, and into this public repository. This page lists them. They are still here while we rewrite or remove them one by one.

## To rewrite, replace or remove
| Part | Where | Source files | Why | What we do |
|---|---|---|---|---|
| Common scripts | `scripts/core.vbs`, `controller.vbs` | 2 | copied from VPX, no GPL line | **done on 27/12/2026, both are our code now**: rewrote the parts our tables use: timer, magnets, turntable, captive ball, impulse launcher, lamp mapping, cabinet services |
| Scripts for real machines | `scripts/*` (the others) | 72 | copied from VPX, no GPL line | remove |
| Constants and type lists | `motore_vpx/costanti_vpx.gd`, `tipi_vpx.gd` | 2 | values copied from `vpinball.idl`, no GPL line | rewrite from the GPL code of the elements |
| Magnet and field generator | `motore_vpx/script_campi.gd`, part of `traduci_editor.gd` | 2 | our code, but it calls `core.vbs` and uses a formula taken from it | rewrite that part from measurements |
| Type numbers | `motore_vpx/predefiniti_vpx.gd` | 1 | some values come from a generated VPX file without GPL line | rewrite those values |
| Nudge handler | `motore_cpp/vpx_originale/collegamenti/…/NudgeHandler.h` | 1 | 11 of 21 lines equal to a VPX file without GPL line | rewrite |
| FlexDMD (score display) | `plugins/flexdmd` | 73 | 70 source files without the VPX GPL line | replace with a display drawn by Godot |
| B2S (backglass) | `plugins/b2s` | 31 | 18 source files without GPL line | replace with Godot images and lights |
| PUP, WMP (video, sound) | `plugins/pup`, `plugins/wmp` | 42 | one source file each without GPL line | remove, Godot does the same |
| PinMAME | `plugins/pinmame`, `libpinmame` | 20 | the plugin is GPL, but VPX declares the library "3-Clause BSD and old-MAME"; we had written only BSD | remove: it only serves the ROMs of real machines |
| Part library pictures | `grafica/libreria_pezzi` | 169 | our renders, but made with parts of an example table without written licence | make them again with our own models |

## To keep
| Part | Why |
|---|---|
| Physics engine from VPX (`motore_cpp/vpx_originale/vpx`, 42 files) | every file has the line `license:GPLv3+` |
| Editor, graphics and game engine | ours, GPL-3.0-or-later. Ten files whose comments cite VPX files without GPL line still have to be checked by hand |
| Default values of the elements | from a VPX file that comes entirely from GPLv3+ code: see the [editor audit](EDITOR_LICENSE_AUDIT.md) |
| Sounds, music, fonts, icons | CC0, OFL or ours |
| VBScript engine (`libwinevbs`) | LGPL, loaded as a separate library |

## Consequence
Without PinMAME and the scripts for real machines, original tables that need a ROM will no longer run in TPS. Tables made with TPS will.

## Not verified
- That tables run without `core.vbs`: proven only for the new timer on a test bench, not in play.
- External libraries of the plugins: only their declared licence was read.
- How much of our own code was written while reading files without GPL line: visible only where the comments say so.
