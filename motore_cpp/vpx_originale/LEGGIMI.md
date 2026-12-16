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

## Wall (Surface) hit shapes built by the original VUPIICS code (F2a, 16/12/2026)

The editor can now build the hit shapes of a wall (VPX piece «Surface») BY ITSELF, with the same VUPIICS code that
builds them during a bake. Before, the shapes only came ready-made from the VUPIICS bake (`editor2d.json` →
`urti_tutti`); a wall drawn in TPS had no physics shapes for the C++ engine.

Files copied/extracted from VUPIICS (all GPLv3+, line 1 `// license:GPLv3+`; `diff` against VUPIICS is empty):
| File | Content |
|---|---|
| `vpx/parts/surface_fisica.cpp` | EXTRACT of VUPIICS `src/parts/surface.cpp` lines 164-334: `Surface::PhysicSetup`, `PhysicRelease`, `SetupHitObject`, `AddLine`, copied unchanged (only header comment and includes added, as `parts/kicker_fisica.cpp`) |
| `vpx/math/dragpoint.h` | VUPIICS `src/math/dragpoint.h` identical (whole `DragPoint` and `DragPointCurve`, with `GetRgVertex` and the Catmull curve) |
| `vpx/math/dragpoint.cpp` | EXTRACT of VUPIICS `src/math/dragpoint.cpp`: only `DragPointCurve::~DragPointCurve` (line 7); everything else the curve needs is inline in `dragpoint.h` |
| `vpx/physics/collideex.h` | updated to the VUPIICS copy (identical to VUPIICS `src/physics/collideex.h`): the fork adds the Export2D getters (`Hit3DPoly::GetVertices/GetVertexCount/GetNormal`, `HitLine3D::GetV1/GetV2`) needed to read the generated shapes back in the `urti_tutti` fields; no physics change |

Our own stand-ins (GPL-3.0-or-later): `collegamenti/parts/surface.h` (the Surface part: the fields the physics reads,
inherits `IHitable`, has the original `DragPointCurve m_curve` and a reference space), `collegamenti/core/SceneLayout.h`
(reference space enum and space-to-playfield transform, identity for the playfield), `collegamenti/parts/PartGroup.h`
(`PartGroupData::SpaceReference`), `collegamenti/parts/Material.h` (the physics material fields + dummy material),
`collegamenti/parts/pintable.h` (adds `GetMaterial` and `GetSceneLayout`), `collegamenti/core/collegamenti_vpx.h`
(`IEditable::m_ptable`/`GetPTable`, forward declarations named by `dragpoint.h`).
`vpx/math/MeshUtils.h` (VPX file, untouched) differs from VUPIICS only at line 283 inside `AdvancePoint`
(triangulation): `GetRgVertex`, `RecurseSmoothLine`, `CatmullCurve` and `NormalizeWindingOrder` are identical.

Bridge: `ponte/mondo_vpx.cpp` → `forme_muro(const DatiMuro&)`: fills a temporary `Surface` (points as `DragPoint`s,
fields, material table), calls the ORIGINAL `Surface::PhysicSetup(nullptr, false)` and reads the created hit objects
back in the same fields VUPIICS `renderer/Export2D.cpp` writes in `urti_tutti` (tipo, ruolo, attivo, box,
elasticita, caduta_elasticita, attrito, dispersione_gradi, soglia, eventi, p, normale). Godot face:
`MotoreVPX::forme_muro(dati: Dictionary) -> Array` (static, in `src/motore_vpx.cpp`), no engine or game needed.
Wall points with a non-playfield reference space produce no gameplay colliders (as `Surface::PhysicSetup` checks).
Tool: `editor/tools/confronta_forme_vupiics.gd` compares every `surface` part of a bake with its `urti_tutti` entries.
Result on the reference bake (106 walls, 12 748 shapes): `106 pezzi uguali, 0 diversi`, maximum coordinate difference
0.000244 VPU (float32 rounding, 1 ulp at coordinates around 2048 VPU), all fields identical; `test_motore` unchanged
(203 OK, 0 FALLITI).
