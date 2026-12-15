# VPX component map

Licence column: A = GPLv3+ verified on the first line (2026-11-26, VPX commit `5779a6f`; per-file list `vpx_files_licences.csv`). "Function" is filled only after reading the
code (task in the last column). Transferability: **direct** (algorithm usable as is in 2D), **adaptable** (needs
2D/height changes), **no** (3D only or licence).

| Component | Source | Licence | Function | Transfer | Our target | Test | Task |
|---|---|---|---|---|---|---|---|
| Physics engine loop | `src/physics/PhysicsEngine.*` | A | to read | adaptable | `motore/tavolo_fisico.gd` | PHY-001 suite | VPX-003 |
| Collision primitives | `src/physics/collide.*`, `collideex.*`, `hitable.h` | A | to read | adaptable (drop Z) | `motore/` | PHY-001 | VPX-003 |
| Ball | `src/physics/hitball.*`, `src/parts/ball.*` | A | to read | adaptable | `motore/pallina.gd` | PHY-001 | VPX-003 |
| Flipper | `src/physics/hitflipper.*`, `src/parts/flipper.*` | A | to read | adaptable | flipper module | repeatability test | PHY-002 |
| Plunger | `src/physics/hitplunger.*`, `src/parts/plunger.*` | A | to read | adaptable | plunger | – | VPX-004 |
| Timer | `src/physics/hittimer.*`, `src/parts/timer.*` | A | to read | direct | blocks | mattoncini | ELM-003 |
| Quadtree / kd-tree | `src/physics/quadtree.*`, `kdtree.*` | A | to read | direct | broad phase (if needed) | perf | VPX-003 |
| Physical constants | `src/physics/physconst.h` | A | units, gravity, ball | direct | `motore/` | – | used by importer |
| Bumper, gate, spinner, kicker, trigger, hit/drop target, rubber, surface, ramp | `src/parts/*` | A | to read | adaptable | pieces | collaudo | VPX-004 |
| Light, light sequence, flasher | `src/parts/light.*`, `lightseq.*`, `flasher.*` | A | to read | adaptable (2D baked) | `grafica/` | – | VPX-005, ELM-003 |
| Material | `src/parts/Material.*` | A | to read | adaptable | materials | – | PHY-005 |
| Renderer, shaders | `src/renderer/*`, `src/shaders/*` | A (renderer 53/55; shaders 66 A, 3 B, 11 C) | 3D GPU pipeline | ideas only for 2D | – | – | VPX-005 |
| In-game editor | `src/ui/live/editor/*` | A for 57/106 | to read | ideas / adaptable | `editor/` | – | VPX-006 |
| Collection | `src/parts/Collection.*` | **C** | – | **no** | – | – | excluded |
| Property panels | `src/ui/live/editor/parts/*` | **C** | – | **no** | – | – | excluded |
| VBScript host | `src/core/Scriptable.*`, `ScriptInterpreter.*` | **C** | – | **no** (D-013) | – | – | excluded |
| Sample tables | `src/assets/*` | **C** (no licence) | – | **no** | B2 replaces them | – | excluded |
