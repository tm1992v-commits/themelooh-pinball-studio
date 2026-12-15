# START HERE – Pinball Editor 2D

**Read this first.** This page is for any person or AI agent who picks up the project, in any session. It holds
only stable information; the real, changing state is in the documents it points to.

## What we are building
A **2D pinball editor** (top view) with a **real pinball physics engine** and **logical heights**: ramps, wire
ramps, raised playfields, passages over and under each other. The same engine runs the editor's test mode (PLAY /
DEBUG) and the exported games. Target hardware: low-power devices (Raspberry Pi 4 as the minimum reference, a
mid-range Android phone as the measured test bench, desktop PCs).

It is **not** a 3D pinball. Depth is simulated (heights, shadows, baked 3D-looking pieces).

## Technology
- **Godot 4.7.2** for development and tests (the plugin works from Godot 4.5). GDScript plus an optional native
  C++ library (GDExtension built with godot-cpp, MIT) that runs the original GPL physics and light code of VPX
  (D-034). Units: **millimetres**. Physics: VPX engine fixed 1 ms step; editor engine 240 steps/s.
- Names of files and functions are in **Italian** (the project was born in Italian); documentation for
  contributors is in English. A short glossary is in `project/ARCHITECTURE.md`.
- Visual Pinball X (VPX) is the main technical reference. Only files verified as **GPL-3.0-or-later** may be
  translated into our code, always recorded in `licensing/SOURCE_PROVENANCE.md`.

## Folder map
| Path | Content |
|---|---|
| `motore/` | runtime: physics, ball, ramps, rules, missions, audio |
| `grafica/` | drawing and baking of the table, lights |
| `interfaccia/` | in-game display and menus |
| `editor/` | the editor and its command layer (everything the mouse does is a command, also usable by AI) |
| `tavoli/` | template and ready-made tables |
| `tests/` | automatic tests (see `testing/TEST_MATRIX.md`) |
| `tools/` | measuring and checking tools |
| `docs/project/` | **project memory**: state, roadmap, decisions, tasks, sessions |
| `docs/licensing/` | licence audit, provenance of external code, dependency licences |
| `docs/research/` | VPX research, component map, integration plan, excluded components |
| `docs/testing/` | test matrix, physics and performance tests, benchmarks, hardware |

## Reading order at the start of every session
1. `project/NEXT_SESSION.md` – where the last session stopped and the session goal.
2. `project/PROJECT_STATE.md` – real state of every component.
3. `project/PROJECT_DECISIONS.md` – binding decisions (never change them without the owner's approval).
4. `project/TASK_BOARD.md` (and `project/ROADMAP.md` when planning) – open tasks and order of work.
5. `project/AGENT_WORKFLOW.md` – only when the work is split among sub-agents.
6. Technical documents of the task you resume; `licensing/` whenever external code is involved.

**Never read `project/history/`** unless the owner explicitly asks («Leggi lo storico» / "Read the history").

Then **check the real repository** (branch, working tree, last commit, untracked files) and compare it with
`PROJECT_STATE.md`. If documents and code disagree, verify the files, report the difference and only then fix the
documents. Never repeat work already marked as done without checking it.

**Resume command:** when the owner writes *"RIPRENDIAMO IL PROGETTO"* (let's resume the project), follow the
reading order above, check git, pick the open task with the highest priority whose dependencies are met, and
continue without asking to explain the project again.

## Closing every session
Run the relevant tests, then update `PROJECT_STATE.md`, `TASK_BOARD.md` (finished rows → `history/`),
`REGRESSION_STATUS.md`, and rewrite `NEXT_SESSION.md` (max ~60 lines); `ROADMAP.md`, `PROJECT_DECISIONS.md` and
`licensing/` only when they changed. Nothing grows without limit: old content moves to `history/`. Make checkpoints (commit +
NEXT_SESSION) after every task, architectural change, new integration or significant test. Say plainly what
could not be verified.

## Fundamental rules
1. **Licences first.** No code, library, image, sound, font or table without a verified compatible licence.
   Unverified = blocked. Old VPX "MAME-derived" licence files and VPX example tables are excluded.
2. **Don't break what works.** Tests green before and after every change; no rewrite without a concrete reason;
   keep compatibility with existing table files.
3. **Real behaviour only.** No piece that is only graphics pretending to work; no test declared passed if it was
   not run; always distinguish *data*, *estimate*, *hypothesis*, *not available*.
4. **One engine.** The editor's test mode and the exported game use the same physics and rendering.
5. **No paid services**, paid APIs, cloud uploads of the code, proprietary libraries.

## What an agent must NOT do on its own
- Change a decision in `PROJECT_DECISIONS.md` or a feature the owner approved.
- Start a new development block without the owner's go-ahead (see decision D-019).
- Push to GitHub, publish releases, build or install Android packages, delete data, download external material.
- Change the licence of the project or remove copyright notices.
