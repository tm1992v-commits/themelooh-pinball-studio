# vpx_originale – ORIGINAL VPX physics code, compiled inside our GDExtension

Started 2026-11-29 (technical proof requested by the project owner: reuse the GPL C++ code of Visual Pinball X
directly instead of re-translating it). Component table and licences: `docs/licensing/VPX_ENGINE_PORT.md`.

## Folders
| Folder | Content | Licence | Rule |
|---|---|---|---|
| `vpx/` | files copied from Visual Pinball X (https://github.com/vpinball/vpinball), **unchanged** | GPL-3.0-or-later, every file starts with `// license:GPLv3+` | never edit them: update by copying the new VPX version and re-running the bench |
| `vpx/core/def_fisica.h` | EXTRACT of VPX `src/core/def.h` (GPLv3+): only the math helpers, copied unchanged; the few added lines are marked «PE2D» | GPL-3.0-or-later | – |
| `vpx/parts/kicker_fisica.cpp` | EXTRACT of VPX `src/parts/kicker.cpp` (GPLv3+, master aa9cd017b): only `KickerHitCircle::HitTest`, `DoChangeBallVelocity`, `DoCollide`, unchanged; added: header comment and includes | GPL-3.0-or-later | the rest of kicker.cpp (editor, rendering, COM) is not used |
| `collegamenti/` | OUR OWN replacement headers (`core/stdafx.h`, `core/player.h`, `parts/pintable.h`, `parts/*.h`, `physics/hitable.h`, `physics/cabinet/PlumbHandler.h`, `physics/cabinet/NudgeHandler.h`, `input/PlungerHandler.h`, `core/VPApp.h`, `core/VPXPluginAPIImpl.h`, `plugins/*.h`, `renderer/*.h`, `ui/live/LiveUI.h`, `imgui/imgui.h`, `utils/*.h`, `ThreadPool.h`…) | GPL-3.0-or-later (ours) | written ONLY from how the GPL files use them; the VPX files without the GPL line (`parts/Collection.h`, `physics/cabinet/NudgeHandler.h`, `input/PlungerHandler.h`, …) are never opened or copied |
| `ponte/` | our bridge between StaticiVPX (Godot types) and the VPX hit objects (VPX types) | GPL-3.0-or-later (ours) | – |
| `terze_parti/sse2neon.h` | SSE → ARM NEON translation used by VPX on ARM (Android, Raspberry) | MIT (notice inside the file) | unchanged |

## Files of `vpx/` (VPX commit fd4f548 of our fork; checked against VPX master `aa9cd017b` on 2026-11-29)
`physics/collide.cpp`, `collide.h`, `collideex.cpp`, `physconst.h`, `hitball.cpp`, `hitball.h`, `math/bbox.h`,
`vector.h`, `math.h`, `matrix.h`, `math.cpp`: identical to master. `physics/collideex.h` and `math/MeshUtils.h`: taken
directly from master `aa9cd017b` (our fork only adds export getters to collideex.h; no physics difference).

## The ORIGINAL VUPIICS physics cycle (F1, 16/12/2026)

`physics/PhysicsEngine.cpp`, `PhysicsEngine.h`, `quadtree.cpp`, `quadtree.h`, `AsyncDynamicQuadTree.cpp`,
`AsyncDynamicQuadTree.h`: copies IDENTICAL to VUPIICS `src/physics/` (GPLv3+, `diff` empty). The old stand-in
`collegamenti/physics/PhysicsEngine.h` and our own hit cycle in `ponte/mondo_vpx.cpp` are gone: the cycle is
`PhysicsEngine::UpdatePhysics`, which runs `PhysicsSimulateCycle`, with the VUPIICS quadtree (static colliders,
flippers, plungers, spinners, gates) and kd-tree (balls).
`ponte/mondo_vpx.cpp` builds the table the engine simulates and steps it: `prepara()` creates the `PhysicsEngine`
(its constructor collects the colliders of the parts through `IHitable`, adds the cabinet bounds and registers the
movers), `avanza_ms(n)` calls `UpdatePhysics` once per millisecond (fixed steps; the minimal player of
`collegamenti/core/player.h` runs in `CaptureAttract` mode, the VUPIICS mode that takes the time from outside).
The table stand-in (`collegamenti/parts/pintable.h`) gives the engine the playfield plane z = 0 with the material
of the bridge (`piano()`), the glass plane derived from the plane of `vetro()`, and the cabinet bounds far outside
the playfield (our tables bring their own four walls as colliders, as the importer writes them).
Script timers: `Player::FireTimers(0)` is called by the GPL cycle at every physics millisecond (`ACCURATETIMERS`,
as in VUPIICS); the hook `Player::m_su_timer` is where the bridge plugs in its per-step table timers (today: the
speed limiter of the table script). The script timers themselves arrive with the scripts (next task).
`g_pplayer`/`g_app` are the two globals the GPL files use (`collegamenti/core/player.h`, `core/VPApp.h`). The ball
doing the collision is published by the cycle in `Player::m_pactiveball` (our `Ball` object with the bridge id).
`giri()` of `MotoreVPX` now counts the 1 ms physics steps (the inner sub-steps of PhysicsSimulateCycle are not
visible from outside).
Build: the three new GPL files are compiled with the other VPX files (`SConstruct`), C++20 with `-fexceptions`
(the quadtree thread pool handles exceptions, as in VUPIICS).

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
