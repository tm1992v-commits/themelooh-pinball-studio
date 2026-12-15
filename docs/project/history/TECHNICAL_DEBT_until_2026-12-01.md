# Technical debt

| ID | Debt | Risk | Planned fix |
|---|---|---|---|
| TD-1 | `motore/tavolo_fisico.gd` (1658 lines) holds almost every piece | hard to change one piece safely | PHY-006, after the VPX physics blocks |
| TD-2 | `editor/editor.gd` (3939 lines) and `editor/progetto_editor.gd` (3106 lines) | slow to read for newcomers | split by panel / command group when touched |
| TD-3 | Flipper exit speed varies up to 29 % for the same shot (D3) | imprecise aiming | PHY-002 |
| TD-4 | Physics rate 240/s never compared with higher rates | unknown accuracy margin | PHY-004 |
| TD-5 | Tests leak 20 objects and 2 resources at exit (mission tests) | hides real leaks | DBT-001 |
| TD-6 | Comments and names in Italian | barrier for contributors | glossary in `ARCHITECTURE.md`; translate comments when touched |
| TD-7 | No Windows export preset | Windows users need Wine or a manual build | EXP-002 |
| TD-8 | No SPDX headers in source files | automatic licence scanners can't classify files | LIC-002 |
| TD-9 | Targets, spinners and flippers redrawn every frame (bake skipped for moving parts) | T5 stress: worst 1 % frames at 51 FPS on the PC; phone will be worse | GFX-001 profiles + bake of the moving parts' poses |
| TD-10 | `logica ms` of the monitor (Godot TIME_PROCESS) is larger than the frame time on the PC: meaning to be checked before using it | misleading number | PERF-001 follow-up |
