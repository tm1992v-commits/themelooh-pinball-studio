# Technical debt

Known weak points. No line counts here (they go stale): check the files themselves.

| ID | Debt | Risk | Planned fix |
|---|---|---|---|
| TD-1 | `motore/tavolo_fisico.gd` (editor engine) holds almost every piece in one large file | hard to change one piece safely | split into piece modules when touched |
| TD-2 | `editor/editor.gd` and `editor/progetto_editor.gd` are very large | slow to read for newcomers | split by panel / command group when touched |
| TD-3 | Editor engine: flipper exit speed varies up to 29 % for the same shot | imprecise aiming on tables drawn in the editor | VPX engine for editor tables (future) or flipper sub-steps |
| TD-4 | Editor engine rate 240/s never compared with higher rates | unknown accuracy margin | PHY-004 |
| TD-5 | Mission tests leak 20 objects and 2 resources at exit | hides real leaks | DBT-001 |
| TD-6 | Code names and comments in Italian | barrier for contributors | glossary in `ARCHITECTURE.md`; translate comments when touched |
| TD-8 | No SPDX headers in source files | automatic licence scanners can't classify files | LIC-002 |
| TD-9 | Editor tables: targets, spinners and flippers redrawn every frame | worst 1 % frames lower on weak devices | graphic profiles + baked poses |
| TD-10 | `logica ms` of the performance monitor larger than the frame time on the PC | misleading number | check before using it |
| TD-11 | No automated tests for the VPX 2D export on the VPCommunity side | regressions in the bake found late | tests in VPCommunity (its ROADMAP) |
