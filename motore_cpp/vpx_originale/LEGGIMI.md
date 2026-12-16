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

## Ramp hit shapes built by the original VUPIICS code (F2b, 16/12/2026)

The editor now builds the hit shapes of a ramp BY ITSELF with the same VUPIICS code that builds them during a bake.
Files copied/extracted (all GPLv3+, line 1 `// license:GPLv3+`; `diff` against VUPIICS is empty):

| File | Content |
|---|---|
| `vpx/parts/ramp_fisica.cpp` | EXTRACT of VUPIICS `src/parts/ramp.cpp`, copied unchanged: lines 165-172 `AssignHeightToControlPoint`, 174-347 `GetRampVertex`, 349-388 `GetSurfaceHeight`, 393-763 the Physics region (`PhysicSetup`, `PhysicRelease`, `CheckJoint`, `AddJoint`, `AddJoint2D`, `AddWallLineSeg`, `AddWallQuad`, `SetupHitObject`), 944-953 `IsHabitrail`. Verified byte for byte against the original |
| `collegamenti/parts/ramp.h` | our stand-in of the ramp part (`RampData`: the BaseProperty fields + heights, widths, wire kind, wall heights; `RampType` with the table format numbers) AND `Ramp::GetCentralCurve`, copied unchanged from VUPIICS `src/parts/ramp.h` (the private template the physics calls for the outline) |

Small additions to our own stand-ins: `Material::m_bOpacityActive` (parts/Material.h), `PinTable::GetDetailLevel()`
(parts/pintable.h, 10 = VPX default «Detail Level»), `ShowError` (core/stdafx.h: dropped, our engine has no dialog).

Bridge: `ponte/mondo_vpx.cpp` → `forme_rampa(const DatiRampa&)`: fills a temporary `Ramp` (drag points, fields,
materials), creates a `PhysicsEngine` for the table only because `Ramp::PhysicSetup` asks it for the physics profile
(10.8: rectangle line segments per wall; 10.9: exact sloped quads), calls the ORIGINAL `Ramp::PhysicSetup(nullptr,
false)` and reads the shapes back through the same helper `leggi_forme` that `forme_muro` uses now (the read-back of
VUPIICS `renderer/Export2D.cpp` «urti_tutti» fields). Godot face: `MotoreVPX::forme_rampa(dati: Dictionary) -> Array`
(static, `src/motore_vpx.cpp`), no engine or game needed.
`editor/tools/confronta_forme_vupiics.gd` now compares the `ramp` parts too (same output as the walls, plus its own
final line); the physics profile comes from `editor2d.json` → `fisica.profilo_fisico`.

Result on a reference bake of a third-party table (kept off this repository) (87 ramps, 16 574 shapes): all ramps with the same number of shapes, the same
types/roles/values and the same heights (z identical); 54 within 1e-3 VPU, 33 differ only in outline x/y by
0.001-0.054 VPU (max 0.0535), and one ramp has one joint fewer because the coplanarity threshold 1e-8 of
`Ramp::CheckJoint` is crossed by the same noise (cross² = 2.7e-9 here).
Cause (measured, not guessed): `Ramp::GetRampVertex` computes the outline offset with the intersection of the two
adjacent edge lines shifted by their unit normals, written with the absolute vertex coordinates; that formula loses
digits, so a 1-ulp change in one control point moves the outline by up to 0.065 VPU (measured with a float32
emulation). An independent float32 implementation of the VUPIICS algorithm written in Python reproduces our C++
output bit for bit on 86 of the 87 ramps (the 87th differs by 0.0008 in one vertex), so our C++ is exactly what the
VUPIICS formula gives in IEEE-754 single precision; the bake's numbers come from the same formula evaluated with the
rounding of the VUPIICS binary (Windows compiler), and the miter formula amplifies that rounding to 0.01-0.05 VPU.
Walls unchanged: 106 uguali, 0 diversi (max 0.000244); `test_motore` 203 OK, 0 FALLITI.
Not verified: the 10.9 profile path (`AddWallQuad`), because every reference bake on disk is 10.8.

## Rubber hit shapes built by the original VUPIICS code (F2c, 16/12/2026)

The editor now builds the hit shapes of a rubber (VPX piece «Rubber») BY ITSELF with the same VUPIICS code that
builds them during a bake. A rubber does not have an outline curve of its own for the physics: `Rubber::PhysicSetup`
calls `Rubber::GenerateMesh(6, true)`, which builds a ring mesh from `Rubber::GetSplineVertex` (the outline at the
static hit-shape accuracy, `HIT_SHAPE_DETAIL_LEVEL` = 7) and flattens its section for a hit shape, then
`Rubber::UpdateRubber` places the mesh at the rubber's hit height with its three rotations, and the colliders are the
ring triangles (`HitTriangle`), their unique edges (`HitLine3D` via `AddHitEdge`) and every mesh vertex (`HitPoint`).
Files copied/extracted (all GPLv3+, line 1 `// license:GPLv3+`; `diff` against VUPIICS is empty):

| File | Content |
|---|---|
| `vpx/parts/rubber_fisica.cpp` | EXTRACT of VUPIICS `src/parts/rubber.cpp`, copied unchanged: lines 187-321 `Rubber::GetSplineVertex` (with its porting note and comment block), 337-356 `Rubber::GetCentralCurve`, 405-505 the Physics region (`PhysicSetup`, `PhysicRelease`, `AddHitEdge`, `SetupHitObject`), 1037-1189 `Rubber::GenerateMesh`, 1191-1227 `Rubber::UpdateRubber` (called by `PhysicSetup`). Verified byte for byte against the original |

Our own stand-ins (GPL-3.0-or-later), written only from how the GPL file uses them: `collegamenti/parts/rubber.h`
(the rubber part: `RubberData` with the BaseProperty physics fields, height, hit height, thickness, rotations and the
static rendering flag, the original `DragPointCurve m_curve`, the mesh vectors and the reference space),
`collegamenti/renderer/MeshBuffer.h` (the vertex buffer that `Rubber::UpdateRubber` locks only when `updateVB` is
true; the hit shape path always passes false, so these functions are never called) and `collegamenti/unordered_dense.h`
(our replacement of the third-party `ankerl::unordered_dense::set` used by `Rubber::AddHitEdge` to skip edges
already added: backed by `std::set`, same `insert(p).second` meaning; the iteration order is never read).

Bridge: `ponte/mondo_vpx.cpp` → `forme_gomma(const DatiGomma&)`: fills a temporary `Rubber` (drag points, fields,
materials), creates a `PhysicsEngine` for the table only because `Rubber::PhysicSetup` builds its `HitTriangle`s for
the physics profile of the table (10.8 and 10.9 differ in the degenerate threshold and normals of triangles), calls
the ORIGINAL `Rubber::PhysicSetup(nullptr-equivalent engine, false)` and reads the shapes back through the same
helper `leggi_forme` that `forme_muro` and `forme_rampa` use (the read-back of VUPIICS `renderer/Export2D.cpp`
«urti_tutti» fields). Godot face: `MotoreVPX::forme_gomma(dati: Dictionary) -> Array` (static, `src/motore_vpx.cpp`),
no game needed. The default values of a new rubber are the VPX ones (`Settings::GetDefaultPropsRubber_*`).
`editor/tools/confronta_forme_vupiics.gd` now compares the `rubber` parts too (same output as walls and ramps, plus
its own final line `==== FORME GOMME: N pezzi uguali, M diversi ====`); the physics profile comes from
`editor2d.json` → `fisica.profilo_fisico` as for the ramps.

Result on a reference bake of a third-party table (kept off this repository) (35 rubbers, 16 740 shapes): all rubbers
with the same number of shapes, the same types/roles/values and the same triangles/edges/vertices; `35 pezzi uguali,
0 diversi`, maximum coordinate difference 0.000244 VPU (float32 rounding, 1 ulp at coordinates around 2048 VPU), all
fields identical. Walls unchanged (106/0) and ramps unchanged (54/33); `test_motore` 203 OK, 0 FALLITI.
Not verified: the 10.9 profile path for the rubbers (every bake on disk is 10.8), and rubbers with non-zero rotations
(no reference piece has them, so the rotation path of `UpdateRubber` is compiled but not compared with a bake).

## Primitive hit shapes built by the original VUPIICS code (F2d, 16/12/2026)

The editor now builds the hit shapes of a primitive (VPX piece «Primitive», mesh or «sides») BY ITSELF with the same
VUPIICS code that builds them during a bake. `Primitive::PhysicSetup` returns at once for a toy primitive or one
outside the playfield reference space; otherwise it computes the transform matrix with `RecalculateMatrices`
(scale * rotation * translation, with the part rotation, the part translation and the object rotation), transforms
the mesh vertices with `TransformVertices`, and either reduces the mesh (when the collision reduction factor asks for
fewer vertices than the mesh has) or walks its triangles: for every triangle a `HitTriangle` (skipped when
degenerate), for every unique edge a `HitLine3D` (`AddHitEdge`) and, for every vertex, a `HitPoint`; materials, events,
threshold and enabled flag are set by `SetupHitObject` (own values, table physics material or, for the part named
«playfield_mesh», the table playfield material). A primitive without a mesh builds its vertices and indices with
`CalculateBuiltinOriginal` from its `sides` value (as `Primitive::Load` does).
Files copied/extracted (all GPLv3+, line 1 `// license:GPLv3+`; `diff` against VUPIICS is empty):

| File | Content |
|---|---|
| `vpx/parts/primitive_fisica.cpp` | EXTRACT of VUPIICS `src/parts/primitive.cpp`, copied unchanged: lines 170-391 the Physics region (`PhysicUpdate`, `PhysicSetup`, `PhysicRelease`, `AddHitEdge`, `SetupHitObject`, `RecalculateMatrices`), 400-417 `TransformVertices`, 524-714 `CalculateBuiltinOriginal`. Verified byte for byte against the original |
| `vpx/math/Mesh.h` | VUPIICS `src/math/Mesh.h`, copied WHOLE unchanged (the mesh container the primitive physics reads: `m_vertices` of `Vertex3D_NoTex2`, `m_indices`, `NumVertices`, `NumIndices`). `Mesh.cpp` is not needed: the physics only reads the two vectors, filled by the bridge |

Our own stand-ins (GPL-3.0-or-later), written only from how the GPL file uses them: `collegamenti/parts/primitive.h`
(the primitive part: `PrimitiveData` with the fields the physics reads — sides, position, size, the nine rotation and
translation values, physics material and values, threshold, collision reduction factor, toy, draw textures inside,
collidable, hit event, use mesh — the original `Mesh`, the transformed `m_vertices`, the reference space and
`IsPlayfield`, the same test as VUPIICS on the name «playfield_mesh» ignoring case) and `collegamenti/progmesh.h`, our
OWN substitute for the third-party progressive mesh reduction (ProgMesh, in VUPIICS `third-party/include/`, not a GPL
file so it is not copied here): it implements the classic edge collapse reduction (cost = edge length * curvature of
the faces around the edge) with the same interface `ProgressiveMesh`, `PermuteVertices`, `ReMapIndices`, deterministic
(lowest original vertex index wins a tie).

Mesh vertices: the pack stores a mesh primitive as a GLB file under `meshes/`. The tool reads it with Godot
`GLTFDocument` and passes the vertices and indices in the dictionary. The `Mesh` that Godot's importer GENERATES does
not give the exact values: it returns the indices in the opposite winding and, when the file has normals or texture
coordinates, it stores the vertices in its compressed vertex format, quantizing the positions (measured on a
reference mesh: 657 vertices, every position changed by up to 1e-5 relative). Cause found and avoided: the tool takes
the raw bytes of the GLB from the parsed state (`GLTFState`: JSON, buffers, accessors, buffer views) and applies the
same rule as VUPIICS `Mesh::LoadGLB`: first triangle primitive, positions converted from meters to VPX units with
`50 / (0.0254 * 1.0625)` in double precision then cast to float32, axes `(x, y, z) -> (x, z, y)`, triangle winding
reversed. Measured on the reference mesh: the bytes of the 657 vertices and 2094 indices are IDENTICAL to an
independent implementation of the VUPIICS rule on the GLB bytes.

Bridge: `ponte/mondo_vpx.cpp` → `forme_primitiva(const DatiPrimitiva&)`: fills a temporary `Primitive` (mesh vectors,
fields, materials, the table playfield material), calls the ORIGINAL `Primitive::CalculateBuiltinOriginal()` (as
`Primitive::Load` does) and `Primitive::PhysicSetup(nullptr-equivalent engine, false)`, then reads the shapes back
through the same helper `leggi_forme` that `forme_muro`, `forme_rampa` and `forme_gomma` use (the read-back of VUPIICS
`renderer/Export2D.cpp` «urti_tutti» fields). A mesh whose indices point past its vertices is dropped without shapes,
as VUPIICS `Primitive::DropInvalidMesh`. Godot face: `MotoreVPX::forme_primitiva(dati: Dictionary) -> Array` (static,
`src/motore_vpx.cpp`), no game needed. The default values of a new primitive are the VPX ones
(`Settings::GetDefaultPropsPrimitive_*`).
`editor/tools/confronta_forme_vupiics.gd` now compares the `primitive` parts too (same output as walls, ramps and
rubbers, plus its own final line `==== FORME PRIMITIVE: N pezzi uguali, M diversi ====`); the physics profile comes
from `editor2d.json` → `fisica.profilo_fisico` and the playfield material from `editor2d.json` → `fisica.piano`.

Result on a reference bake of a third-party table (kept off this repository) (133 primitives): 132 of them are toy
pieces and contribute no shape on either side; the one collidable mesh piece has 2701 shapes (698 triangles, 1346
edges, 657 vertices) on both sides, same types/roles/values and same geometry, maximum coordinate difference 0.000061
VPU (float32 rounding), all fields identical: `133 pezzi uguali, 0 diversi`. Walls unchanged (106/0), ramps unchanged
(54/33) and rubbers unchanged (35/0); `test_motore` 203 OK, 0 FALLITI.
Not verified with a reference bake (no piece of the reference bake uses them; checked only by construction and by
hand on simple inputs): the `sides` path (`CalculateBuiltinOriginal`), the collision reduction path (factor > 0),
the playfield mesh branch, primitives outside the playfield reference space and the 10.9 physics profile. The
reduction path is our own substitute: for a mesh with a reduction factor > 0 the reduced mesh is a valid reduction of
the same shape but its vertex order and collapse choices are not VUPIICS's third-party algorithm.

## Table physics settings computed by the original VUPIICS code (F3, 16/12/2026)

Two things VUPIICS does with the table settings are now done by the same code here: the gravity of the playfield and
the material of the playfield plane.

**Gravity.** VUPIICS does not compute gravity from a vector: when it starts playing a table it takes the slope
`slope = lerp(minSlope, maxSlope, difficulty)` (the table tilt range, or the override set when `m_overridePhysics` is
set) and the gravity strength of the table (or the override one) and calls
`PhysicsEngine::SetGravity(slope, strength)` (`core/player.cpp:654-657`); the engine then computes
`(0, sin(slope) * strength, -cos(slope) * strength)` in single precision.
Our bridge used to do the opposite: it received the gravity VECTOR of the bake and rebuilt the strength with `sqrtf`
and the slope with `atan2f` before calling `SetGravity`. That round trip is not exact: measured on two reference bakes
the gravity was 1 ulp away from VUPIICS's, `(0, 0.18630826, -1.7726047)` instead of `(0, 0.18630825, -1.7726046)`.
Now `imposta_tavolo()` takes `pendenza_gradi` and `gravita_forza` from the bake (`editor2d.json` -> `fisica`) and hands
them to `SetGravity` as they are, so the engine computes the very same three floats as VUPIICS. The old rebuild is
kept ONLY for tables whose data were written before F3 and carry neither field (it is marked as such in the code).
`MotoreVPX::gravita_mondo()` reads the gravity of the built engine back (`PhysicsEngine::GetGravity`) for the checks.

**Table physics of a table drawn in TPS.** `MotoreVPX.fisica_tavolo(dati: Dictionary) -> Dictionary`
(`ponte/mondo_vpx.cpp`: `fisica_tavolo`) is a pure function (no engine, no game): it fills a temporary `PinTable` with
the table fields under the names of the VUPIICS table JSON (`angle_tilt_min`, `angle_tilt_max`, `difficulty`, `gravity`,
`friction`, `elasticity`, `elasticity_falloff`, `scatter`, `override_physics`, plus the override set
`override_min_slope`, `override_max_slope`, `override_gravity_constant`, `override_contact_friction`,
`override_elasticity`, `override_elasticity_falloff`, `override_scatter_angle`; the VUPIICS table format has no override
fields, VUPIICS reads that set from the player settings), runs the two lines of `core/player.cpp:654-657` on it,
calls the ORIGINAL `PhysicsEngine::SetGravity` and reads the gravity vector back with `PhysicsEngine::GetGravity`.
The playfield material is what `PhysicsEngine::AddCabinetBoundingHitShapes` puts on the playfield plane
(`PhysicsEngine.cpp:314-317`) and what `Export2D.cpp:6077-6078` writes in the bake. The result has the same fields and
names as the `fisica` section of a bake: `pendenza_gradi`, `gravita_forza`, `gravita` (three numbers) and `piano`
(`attrito`, `elasticita`, `caduta_elasticita`, `dispersione_gradi`).
The new fields of the table stand-in (`collegamenti/parts/pintable.h`: `m_angletiltMin`, `m_angletiltMax`, `m_Gravity`,
`m_fOverrideMinSlope`, `m_fOverrideMaxSlope`, `m_fOverrideGravityConstant`, and `m_overridePhysics` now `int` as in
VUPIICS) are read by the bridge only.
Tool: `editor/tools/confronta_fisica_vupiics.gd` compares, for every `--cottura=` given, `fisica_tavolo(table.json)`
with `editor2d.json` -> `fisica` bit for bit (the 32 bits of every float32), and prints the three floats of the gravity
of the world built from that bake in hexadecimal, next to the old rebuild. Result on the two reference bakes: every
number identical bit for bit, the world's gravity `(0, 0x3e3ec797, 0xbfe2e4b5)` = `(0, 0.18630825, -1.7726046)` as in
the bake; the old rebuild gave `(0, 0x3e3ec798, 0xbfe2e4b6)`. `test_motore` unchanged (203 OK, 0 failed: its tables
carry only the gravity vector, so they still take the old rebuild), wall/ramp/rubber/primitive shapes unchanged
(106/0, 54/33, 35/0, 133/0).
Not verified: the override-physics path of `fisica_tavolo` (no reference bake on disk has `override_physics` set, so
it is checked only by construction) and the `override_*` field names (ours: VUPIICS has no such fields in the table
format).
