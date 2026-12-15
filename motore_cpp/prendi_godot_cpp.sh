#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Downloads godot-cpp (MIT, Godot Engine contributors) at the version used by Pinball Editor 2D, next to this script.
# Since 2026-11-29: godot-cpp 10.0.0 (built for the Godot 4.5 API, see SConstruct): it fixes a rare crash at exit on
# Godot 4.7 seen with godot-cpp 4.5.
set -e
cd "$(dirname "$0")"
[ -d godot-cpp-10 ] || git clone --depth 1 --branch 10.0.0-stable https://github.com/godotengine/godot-cpp.git godot-cpp-10
echo "godot-cpp ready: $(git -C godot-cpp-10 log --oneline | head -1)"
