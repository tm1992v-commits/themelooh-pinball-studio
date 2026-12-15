#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Runs the performance measurement (motore/misura_velocita.gd) on the 5 benchmark tables, in real automatic play,
# with a window (the drawing is part of the measure). Reports: OUT_DIR/<table>.txt and .json.
# Use: tools/benchmark.sh [SECONDS_PER_PHASE=10] [OUT_DIR=user benchmark folder]
set -e
cd "$(dirname "$0")/.."
GD="${GODOT:-godot}"
[ -x "$GD" ] || GD="$(command -v godot)"   # oppure GODOT=/percorso/di/godot
S="${1:-10}"
OUT="${2:-$HOME/.local/share/pinball-editor-2d/benchmark}"
mkdir -p "$OUT"
for f in tavoli/benchmark/*.tavolo; do
  n=$(basename "$f" .tavolo)
  "$GD" --path . res://addons/themelooh_pinball_studio/scenes/main.tscn -- "--tavolo_file=res://$f" --finestra "--velocita=$S" "--rapporto=$OUT/$n.txt" > /dev/null 2>&1 || true
  if [ -f "$OUT/$n.json" ]; then
    python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); print(sys.argv[2].ljust(14), " | ".join("%s: %d fps, 1%% low %d, p99 %.1f ms, physics %.2f ms, safety %d" % (p["fase"], p["fps_medi"], p["fps_1_low"], p["ms_p99"], p["fisica_ms"], p["sicurezze"]) for p in d["fasi"]), "|", d["giudizio"])' "$OUT/$n.json" "$n"
  else
    echo "$n: NO REPORT"
  fi
done
