# Roadmap

Where the project is going, in order. Tasks: `TASK_BOARD.md`. The first roadmap (milestones M0-M12 and blocks
L, T, B2, P…) is in `history/` with its acceptance criteria; what is still open from it is in the task board.

## Goal (D-033)
A **complete 2D pinball editor**, not a converter for some tables:
1. **Native design** – every element and function found in VPX available in the editor, without depending on VPX.
2. **VPX import** – maximum compatibility: graphics, physics, mechanics, lights, missions, script behaviour.
Target devices: mid-range Android phone at 60 FPS (measured bench) and Raspberry Pi 4 1 GB (rules only until the
hardware exists), desktop PCs.

## Stages
| # | Stage | Status | Done when |
|---|---|---|---|
| 1 | VPX physics in the plugin (GDScript translation + original GPL C++) | DONE (0.36) | same results as VPX on the bench |
| 2 | Lights drawn by Godot with VPX light logic, census of every imported part | DONE (0.37-dev) | pilot table: all lights, census report |
| 3 | Complete layered bake from VPX (VPCommunity Export2D) | DONE for the pilot table | census = manifest, 0 missing |
| 4 | **Element catalogue** (CAT-001) | DONE (2026-12-01) | every VPX type and behaviour mapped to a native element |
| 5 | Full import + automatic comparison with VPX | IN_PROGRESS (pilot: script parts driven; comparison not started) | 0 MISSING in game; differences under threshold |
| 6 | Magnets and script behaviours as our own functions and blocks | PLANNED | pilot table: nothing recognisable left out |
| 7 | Phone measurement, one-click import, guide | IN_PROGRESS (phone: 59.7 FPS on the pilot table, 2026-12-02) | 60 FPS measured; import works on a new table |
| 8 | Full licence audit of the project, then release | PLANNED | audit report; owner's OK to publish |

A module counts as complete only when it is implemented, configurable in the editor, saved, exported, working in
the runtime, tested, documented, with verified dependencies and its licence recorded.

## Ultra-realistic 2D (long-term)
Make a 2D pinball that looks real and still runs at 60 FPS on phones and a Raspberry Pi:
1. Library of pre-rendered pieces (ramps, wire ramps, bumpers, targets, spinners, gates, flippers, posts, plastics):
   only our own renders or assets with a licence that allows it.
2. Generated 2D pieces: the user draws a ramp by points, the editor assembles its image from rendered parts so that
   image and collision match.
3. Every element editable and from the same library; inserts and flashers that light like real ones; glass layer.
4. Performance budget: atlas pages ≤ 2048 px, memory budget per device, measured on real devices.
Contributors with 3D rendering, shader, image-processing or pinball-design skills are especially welcome.
