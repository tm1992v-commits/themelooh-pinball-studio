# Regression status

Run **all** suites before and after every significant change. Commands: `../testing/TEST_MATRIX.md` §A (the same
commands as the CI in `.github/workflows/`). Only the last real run is kept here; older runs are in `history/`.

| Suite | Scene | Needs window | Last result | Date | Version |
|---|---|---|---|---|---|
| Licence guard | `tests/test_licenze.tscn` | no | **5 / 5** | 2026-12-02 | 0.37-dev |
| Editor | `tests/test_editor.tscn` | no | **395 / 395** | 2026-12-02 | 0.37-dev |
| Bake package | `tests/test_pacchetto.tscn` | no | **9 / 9** | 2026-12-02 | 0.37-dev |
| Release packages | `tests/test_rilascio.tscn` | no | **25 / 25** | 2026-12-02 | 0.37-dev |
| Mission blocks | `tests/test_mattoncini.tscn` (`--fixed-fps 60`) | no | **145 / 145** (leak warning, DBT-001) | 2026-12-02 | 0.37-dev |
| Engine | `tests/test_motore.tscn` (`--fixed-fps 60`) | no | **65 / 65** | 2026-12-02 | 0.37-dev |
| Physics (brief) | `tests/test_fisica.tscn` (`--fixed-fps 60`) | no | **27 / 27** | 2026-12-02 | 0.37-dev |
| Acceptance (every piece in real play) | `tests/test_collaudo.tscn` | yes | **258 / 258** | 2026-12-02 | 0.37-dev |
| Plugin install | `tools/prova_plugin.sh` | no | **6 / 6** | 2026-12-02 | 0.37-dev |
