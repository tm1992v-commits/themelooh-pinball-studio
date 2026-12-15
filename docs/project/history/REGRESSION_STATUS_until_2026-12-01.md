# Regression status

Run **all** suites before and after every significant change. Commands: `../testing/TEST_MATRIX.md` §A.

| Suite | Scene | Needs window | Last result | Date | Version |
|---|---|---|---|---|---|
| Licence guard | `tests/test_licenze.tscn` | no | **5 / 5** | 2026-11-26 | 0.34-dev |
| Physics (brief) | `tests/test_fisica.tscn` (`--fixed-fps 60`) | no | **27 / 27** | 2026-11-26 | 0.34-dev |
| Editor | `tests/test_editor.tscn` | no | **345 / 345** | 2026-11-26 | 0.34-dev |
| Engine | `tests/test_motore.tscn` (`--fixed-fps 60`) | no | **41 / 41** | 2026-11-26 | 0.34-dev |
| Mission blocks | `tests/test_mattoncini.tscn` (`--fixed-fps 60`) | no | **120 / 120** (leak warning, DBT-001) | 2026-11-26 | 0.34-dev |
| Acceptance (every piece in real play) | `tests/test_collaudo.tscn` | yes | **248 / 248** | 2026-11-26 | 0.34-dev |
| Release packages | `tests/test_rilascio.tscn` | no | **25 / 25** | 2026-11-26 | 0.34-dev |

Known flaky: "tracer: the straight shot hits the bumper" failed once and then passed (2026-11-26); watch it.
