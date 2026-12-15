# vpx_originale – ORIGINAL VPX physics code, compiled inside our GDExtension

Started 2026-11-29 (technical proof requested by the project owner: reuse the GPL C++ code of Visual Pinball X
directly instead of re-translating it). Component table and licences: `docs/licensing/VPX_ENGINE_PORT.md`.

## Folders
| Folder | Content | Licence | Rule |
|---|---|---|---|
| `vpx/` | files copied from Visual Pinball X (https://github.com/vpinball/vpinball), **unchanged** | GPL-3.0-or-later, every file starts with `// license:GPLv3+` | never edit them: update by copying the new VPX version and re-running the bench |
| `vpx/core/def_fisica.h` | EXTRACT of VPX `src/core/def.h` (GPLv3+): only the math helpers, copied unchanged; the few added lines are marked «PE2D» | GPL-3.0-or-later | – |
| `vpx/parts/kicker_fisica.cpp` | EXTRACT of VPX `src/parts/kicker.cpp` (GPLv3+, master aa9cd017b): only `KickerHitCircle::HitTest`, `DoChangeBallVelocity`, `DoCollide`, unchanged; added: header comment and includes | GPL-3.0-or-later | the rest of kicker.cpp (editor, rendering, COM) is not used |
| `collegamenti/` | OUR OWN replacement headers (`core/stdafx.h`, `physics/PhysicsEngine.h`, `parts/*.h`, `imgui/imgui.h`, `utils/Logger.h`, `renderer/typedefs3D.h`…) | GPL-3.0-or-later (ours) | written ONLY from how the GPL files use them; the VPX files without the GPL line (`parts/Collection.h`, `physics/cabinet/NudgeHandler.h`, `input/PlungerHandler.h`, …) are never opened or copied |
| `ponte/` | our bridge between StaticiVPX (Godot types) and the VPX hit objects (VPX types) | GPL-3.0-or-later (ours) | – |
| `terze_parti/sse2neon.h` | SSE → ARM NEON translation used by VPX on ARM (Android, Raspberry) | MIT (notice inside the file) | unchanged |

## Files of `vpx/` (VPX commit fd4f548 of our fork; checked against VPX master `aa9cd017b` on 2026-11-29)
`physics/collide.cpp`, `collide.h`, `collideex.cpp`, `physconst.h`, `hitball.cpp`, `hitball.h`, `math/bbox.h`,
`vector.h`, `math.h`, `matrix.h`, `math.cpp`: identical to master. `physics/collideex.h` and `math/MeshUtils.h`: taken
directly from master `aa9cd017b` (our fork only adds export getters to collideex.h; no physics difference).

## Files added on 2026-11-29 evening (whole engine in C++, all identical to master `aa9cd017b`)
`physics/hitflipper.cpp`, `hitflipper.h`, `hitplunger.cpp`, `hitplunger.h`, `kdtree.cpp`, `kdtree.h`,
`meshes/kickerHitMesh.h`; extract `parts/kicker_fisica.cpp`. Our stand-ins added: `collegamenti/parts/flipper.h`,
`plunger.h`, `kicker.h` (with the `KickerHitCircle` class copied unchanged from the GPL `src/parts/kicker.h`),
`collegamenti/input/PlungerHandler.h` (sensor handler and launch input, written only from the use in
`hitplunger.cpp`: our engine has none, `GetPlungerHandler()` returns nullptr). `ponte/mondo_vpx.cpp`: the world
(see `docs/licensing/VPX_ENGINE_PORT.md`, «The whole engine in C++»); `src/motore_vpx.cpp`: its Godot class.
Aligned memory for the kd-tree: `aligned_alloc` (Linux), `_aligned_malloc` (Windows), `memalign` (Android).

## What is compiled today
`collide.cpp` (LineSeg, HitCircle, HitLineZ, HitPoint), `collideex.cpp` (HitTriangle, Hit3DPoly and the part
colliders), `hitball.cpp`, `math.cpp`. Switch: environment variable `MOTORE_VPX_ORIGINALE=1` → `StaticiVPX` builds
the original VPX objects once (`prepara()`) and calls their own HitTest for lines, circles, vertical lines, points,
triangles, polygons and 3D wire lines (the GDScript engine passes the two ends). Triangles that VPX finds degenerate
are not tested (as in VPX). Default (variable not set): unchanged behaviour.
Part stand-ins (`collegamenti/parts/`: gate, spinner, bumper, surface, trigger, hit target) carry only the fields
the GPL files read; the gate kinds use the numbers VPX writes in table data.

## Build
Same as before (`scons platform=linux target=template_release`): `SConstruct` compiles the VPX files with C++20 and
the include order `collegamenti/` → `vpx/` → `ponte/` → `terze_parti/`.
