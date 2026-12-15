# Native part of the VPX physics (GDExtension)

`src/statici_vpx.cpp` is the C++ version of the hit tests of the static shapes of the VPX physics (line segments,
circles, vertical lines, wire-ramp 3D lines, points, triangles, solid polygons). It is the same code as
`editor/addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd`, translated from the GPL files of Visual Pinball X, only faster.
Since 2026-11-29 the library also contains **`MotoreVPX`**: the whole engine (ball, flippers, plunger, spinners,
gates, kickers, targets, triggers, bumpers, slingshots, the 1 ms cycle) with the ORIGINAL VPX classes compiled
unchanged (`vpx_originale/`, see its `LEGGIMI.md`). `FisicaVPX` uses it when every part of the table is supported;
otherwise the engine stays in GDScript (with `StaticiVPX` for the hit tests). If the library for a platform is
missing, the plugin uses the GDScript version by itself (same physics, slower). Licence: GPL-3.0-or-later.

## Build
Requirements: Python 3, SCons, a C++17 compiler; godot-cpp 10.0.0 (MIT) is downloaded by `./prendi_godot_cpp.sh` into
`godot-cpp-10/` and built for the Godot 4.5 API (the plugin works on Godot 4.5 and newer).
```
./prendi_godot_cpp.sh
scons platform=linux target=template_release                        # Linux x86_64
scons platform=windows use_mingw=yes target=template_release        # Windows x86_64 (MinGW, also from Linux)
ANDROID_HOME=~/Android/Sdk scons platform=android arch=arm64 target=template_release ndk_version=<installed NDK>
scons platform=linux arch=arm64 target=template_release             # Raspberry Pi 4/5 64-bit (on the Pi)
```
The library is written to `../editor/addons/themelooh_pinball_studio/motore_vpx/bin/` (set `PINBALL_VPX_BIN` to change it) and
is declared in `motore_vpx/pinball_vpx.gdextension`. The same release build is used for debug and release.

## Check that it gives the same results
Run the bench twice, with and without the native part, on the same recorded shots, and compare:
`godot --headless --path .. res://tools/banco_vpx.tscn -- --cottura=BAKE --misura=SHOTS.json` and the same with
`MOTORE_VPX_SOLO_GDSCRIPT=1`. Any change here must keep the two versions equal.

## Original VPX code (2026-11-29)
`vpx_originale/` holds original VPX physics files (GPLv3+, unchanged) compiled into the library with our own
replacement headers; see `vpx_originale/LEGGIMI.md`. They are the default for the static shapes;
`MOTORE_VPX_ORIGINALE=0` uses the translation in `src/statici_vpx.cpp`.
