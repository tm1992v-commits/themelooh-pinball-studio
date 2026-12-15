# VPX research

Visual Pinball X 10.9.0 (https://github.com/vpinball/vpinball), commit `5779a6f` (2026-11-23), local read-only snapshot. Licence rules:
`../licensing/LICENSE_AUDIT.md`. Map of components: `VPX_COMPONENT_MAP.md`. Plan: `VPX_INTEGRATION_PLAN.md`.

## Method
1. Read the real source, not only the docs; follow each part from the editor to the physics.
2. Check the first line of every file before reading it for reuse (`// license:GPLv3+` → may be translated).
3. Translate algorithms into GDScript in our own structure; never make our editor depend on VPX code at runtime.
4. Record every translation in `SOURCE_PROVENANCE.md` in the same commit.

## Source layout (verified 2026-11-26)
`src/physics` (ball, flipper, plunger, timers, collision, quad/kd trees, `PhysicsEngine`), `src/parts` (one class
per table piece), `src/math`, `src/renderer` (3D render devices, textures, shaders), `src/shaders`,
`src/audio`, `src/input`, `src/core` (table, player loop, VBScript host), `src/ui/live/editor` (in-game editor),
`third-party/` (external libraries), `src/assets` (sample tables – excluded).

## What we learned already (2026-11-24 study)
- Every shape in VPX is a list of points, each smooth or sharp, with optional "slingshot" segments. Our editor
  adopted this model (v0.3).
- Rubber rebound falls off with speed; we measured and adopted a similar falloff (v0.9.4).
- VPX units: 1 VPX unit = 0.53975 mm (`physconst.h`); ball radius 25 units ≈ 27 mm diameter, same as ours.
- VPX tables are 3D: in 2D we keep shapes, positions, heights of ramps, physical parameters; we drop meshes,
  primitives and 3D render.

## Areas still to analyse (tasks)
| Area | VPX location | Task |
|---|---|---|
| Physics loop, time step, collision ordering | `PhysicsEngine.*`, `collide*.*`, `hitable.h` | VPX-003 |
| Flipper model (mass, torque, return, end of stroke, elasticity) | `hitflipper.*`, `parts/flipper.*` | VPX-003, PHY-002 |
| Plunger, kicker, gate, spinner, trigger, target, drop target, bumper, rubber, ramp, light, light sequence, flasher, timer | `parts/*`, `hitplunger.*`, `hittimer.*` | VPX-004 |
| Spatial structures (quadtree, kd-tree) | `quadtree.*`, `kdtree.*`, `AsyncDynamicQuadTree.*` | VPX-003 |
| Lights, flashers, bloom, glass/reflection techniques | `renderer/*`, `shaders/*`, `parts/light.*`, `parts/flasher.*` | VPX-005 (ideas for 2D baked effects) |
| Editor tools | `ui/live/editor/*` (GPL files only) | VPX-006 |
| Events and scripting | `core/Scriptable.*`, `ScriptInterpreter.*` | not marked GPL → ideas only; we keep blocks (D-013) |
