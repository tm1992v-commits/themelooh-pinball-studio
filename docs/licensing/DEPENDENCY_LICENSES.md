# Dependency licences

The third-party register of the project is `../../CREDITS.md` (author, files, source, licence, changes) with the
official texts in `../../LICENSES/`. This page adds the dependency view.

## Our dependencies
| Dependency | Used for | Licence | Distributed | Status |
|---|---|---|---|---|
| Godot Engine 4.7.2 | runtime and editor | MIT + component licences | inside every build | verified |
| Noto Sans/Serif Display | fonts | OFL-1.1 | as separate files | verified |
| Freesound sounds (5 + 2 files) | effects | CC0-1.0 | yes | verified |
| Freesound recordings (mechanical sounds) | `audio/meccanici/` | CC0-1.0, one CC BY 4.0 | yes | authors and pages in `CREDITS.md` |
| libwinevbs (Wine, ReactOS headers) | runs the table scripts | LGPL-2.1-or-later, GPL-2.0 | separate library, with source | verified (`motore_cpp/terze_parti/libwinevbs/NOTICE_TPS.md`) |
| Progressive Mesh, Stan Melax (as shipped in VPX) | collision mesh reduction (`motore_cpp/vpx_originale/terze_parti/`) | permission written in the file | source, compiled into the engine | verified |
| AndroidX | Android builds only | Apache-2.0 | inside APKs | verified |
| sse2neon (as shipped in VPX) | ARM builds of the native part (`motore_cpp/vpx_originale/terze_parti/`) | MIT | source file in the repository, compiled into ARM libraries | verified (notice inside the file) |

No other library, plugin or submodule. Adding one needs discussion and a row here and in `CREDITS.md`.

## VPX third-party libraries (`third-party/include`, 48 entries) – category E
Not used and **not to be imported**: we work in GDScript on Godot. Listed so nobody imports them by mistake.
Each keeps its own licence (VPX `docs/license.txt`). Examples: glad, imgui, implot, imguizmo, miniaudio,
miniz, nlohmann json, plog, stb_image, qoi, mongoose, sse2neon, PresentMon, nvapi. Full per-library check: VPX-007,
only if one is ever proposed.
