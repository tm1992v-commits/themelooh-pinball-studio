# Roadmap

Milestones in order. A milestone is closed only when its criteria in `MILESTONES.md` are verified. Tasks are in
`TASK_BOARD.md`. Independent tasks may run in parallel only if they don't touch the same files.

Much of the editor was built before this roadmap (versions 0.1-0.33). The milestones below include that work:
what already exists is **audited** against the criteria, not rebuilt.

| # | Milestone | Status | Next tasks |
|---|---|---|---|
| M0 | Protection and preparation: git, backups, project memory, initial tests | IN_PROGRESS | MEM-003, GIT-001 |
| M1 | VPX analysis: source snapshot, architecture, physics, parts, rendering, editor | IN_PROGRESS | VPX-001 … VPX-007 |
| M2 | Licence compliance: GPLv3+ vs old licence, third-party libs, assets, provenance register, automatic guard | IN_PROGRESS | LIC-001 … LIC-004 |
| M3 | 2D engine architecture: data structures, coordinates, heights, levels, connections | IMPLEMENTED | ARC-001 (document the element path) |
| M4 | Physics engine: ball, collisions, materials, flippers, bumpers, slingshots, stability | IN_PROGRESS | PHY-001 … PHY-006 |
| M5 | Multilevel paths: ramps, wire ramps, crossings, gaps, tunnels, transitions | TESTED (owner play test pending) | RMP-001 … RMP-003 |
| M6 | Element library: all pieces with the 7 conditions (editor, save, export, engine, physics, properties, debug) | IN_PROGRESS | ELM-001 … ELM-003 |
| M7 | Graphics engine: materials, textures, lights, flashers, glow, glass, shadows | IN_PROGRESS | GFX-001 … GFX-004 |
| M8 | Editor upgrade: tools, panels by category, library, layers, resources | IN_PROGRESS | EDT-001, EDT-002 |
| M9 | Events and logic: event → condition → action, timers, sequences | TESTED | ELM-003 (timer, light sequences) |
| M10 | Debug and export: conversion, validation, same runtime | IN_PROGRESS | EXP-001, EXP-002 |
| M11 | Hardware optimisation: profiles, phone benchmark, Pi 4 benchmark | NOT_STARTED | PERF-001 … PERF-004 |
| M12 | Stabilisation and release: full tests, licence check, docs, distribution | NOT_STARTED | REL-001 … REL-003 |

## Recommended order of the next blocks
Priorities of the project: 1 licences, 2 stability, 3 physics, 4 ramps/heights/crossings, 5 real elements,
6 graphics, 7 Pi 4 performance, 8 ease of use.

1. **Block L – licence foundation** (small): VPX-001, VPX-002, LIC-001, LIC-003. Without it, no further VPX code.
2. **Block T – measuring tools**: PHY-001 (physics test list), PERF-001 (performance monitor), PERF-002
   (benchmark tables). Needed *before* touching the physics (D-009).
3. **Block B2 – our 4 ready-made tables** (replace the excluded VPX tables).
4. **Block P – VPX physics**: PHY-002 flipper model behind a switch, PHY-003 collision response, PHY-005 materials.
   Each change compared with the measurements of Block T and the owner's play test.
5. **Block G – graphics**: GFX-001 profiles, GFX-003 materials, GFX-002 glass, GFX-004 flashers/glow.
6. **Block E – editor and export audit**: EDT-001, EDT-002, EXP-001, EXP-002, ELM-001, ELM-003.
7. **Block H – phone benchmark** in real play (PERF-003); Pi 4 when the hardware exists (PERF-004).
8. **Block R – release**: REL-001 public source, REL-002 builds, REL-003 backup.

Each block starts only with the owner's go-ahead (D-019).

## Ultra-realistic 2D (long-term goal, added 2026-11-29)
Make a 2D pinball that looks real and still runs at 60 FPS on phones and a Raspberry Pi.
1. **Library of pre-rendered pieces**: realistic 3D renders (light, shadows, metal, plastic, rubber) of ramps, wire
   ramps, bumpers, targets, drop targets, spinners, gates, flippers, posts, plastics. Only our own renders or assets
   with a licence that allows it.
2. **Generated 2D pieces**: the user draws a ramp or wire ramp by points; the editor assembles its image from the
   rendered parts (straight sections, curves, joints, entry/exit flaps, shadows) so that image and collision match.
3. **Every element**: bumpers with caps and lights, targets that move when hit, spinners that turn, flippers with their
   rubber, all from the same library and all editable.
4. **Light**: inserts and flashers that light like the real ones, reflections on the ball, a glass layer.
5. **Performance budget**: atlas pages ≤ 2048 px, memory budget per device profile, measured on real devices.
Contributors with 3D rendering, shader, image-processing or pinball-design skills are especially welcome.
