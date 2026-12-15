# VPX integration plan

Blocks of VPX work, in order. Each block: owner's go-ahead (D-019), own branch (D-024), all suites green before
and after, provenance row, owner play test when it changes the feel.

| Block | What | Depends on | Status |
|---|---|---|---|
| B1 | VPX table converter (pack / `.vpz`): walls, rubbers, posts, flippers, bumpers, holes, targets, gates, spinners, triggers, lights, ramps, plunger; no 3D objects, images, sounds | – | **done** 0.33 |
| L | Licence foundation: snapshot commit, per-file licence list, provenance guard | – | **done** 2026-11-26 |
| B2 | Our ready-made tables in place of the excluded VPX ones: blank → «Solo zona bassa», stripped → «Classico» (both existed), example → **Dimostrativo**, light sequences → **Luci** (new) | – | **done** 2026-11-26 (0/600 and 0/300 stuck) |
| B3 | VPX flipper model behind a switch "VPX flippers"; default stays ours until the owner prefers the new one | L, PHY-001, PERF-001 | planned (PHY-002) |
| B4 | VPX collision response (rebound falloff on every piece, slingshot parabola, step rate) | B3 | planned (PHY-003, PHY-004) |
| B5 | Missing VPX pieces: ball trough, light sequences, flashers, timers | L | planned (ELM-003) |
| B6 | VPX credits in the public repository | any translation | with REL-001 |

## Rules for a translation
1. Only files marked `// license:GPLv3+` (category A).
2. Header of our file: origin repository, version/commit, original path, original copyright line, "translated to
   GDScript and modified by … on date".
3. Same commit: `SOURCE_PROVENANCE.md` row + `CREDITS.md` line.
4. No runtime dependency on VPX; the code becomes ours to maintain.

## 2D compatibility problems
- VPX physics is 3D (Z, ramps as meshes): we keep X/Y + logical height, ramps stay 1-D paths.
- VPX flipper and ball code assume its units and time step: convert units (0.53975 mm), check our 240 steps/s.
- Rendering is GPU 3D: we use baked images and light 2D effects (Pi 4 / phone limits).
