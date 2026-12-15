#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds the 5 BENCHMARK TABLES (tavoli/benchmark/*.tavolo, docs/testing/PERFORMANCE_TESTS.md) from the command
# lists in tavoli/benchmark/sorgenti/*.json, with the same commands as the editor buttons. Use: tools/crea_benchmark.sh
set -e
cd "$(dirname "$0")/.."
GD="${GODOT:-godot}"
[ -x "$GD" ] || GD="$(command -v godot)"   # oppure GODOT=/percorso/di/godot
TMP=$(mktemp -d)
for f in tavoli/benchmark/sorgenti/*.json; do
  n=$(basename "$f" .json)
  "$GD" --headless --path . res://addons/themelooh_pinball_studio/editor/comandi_ai.tscn -- "--progetto=$TMP/$n.pinproj" "--comandi=$(pwd)/$f" | grep RAPPORTO_AI
  cp "$TMP/$n.pinproj/tavolo.tavolo" "tavoli/benchmark/$n.tavolo"
done
rm -rf "$TMP"
