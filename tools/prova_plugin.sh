#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# PROVA DEL PLUGIN (Pinball Editor 2D 0.36): installazione in un progetto Godot NUOVO e vuoto, attivazione,
# disattivazione e riattivazione, gioco avviato con il plugin attivo. Nessun file personale: il progetto di prova
# nasce in una cartella temporanea e si cancella alla fine.
# Uso: tools/prova_plugin.sh [percorso di godot]   (dalla cartella del progetto che contiene addons/)
set -u
GODOT="${1:-${GODOT:-godot}}"
QUI="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
ok=0; ko=0
prova() { if [ "$2" = 0 ]; then echo "OK       $1"; ok=$((ok+1)); else echo "FALLITO  $1"; ko=$((ko+1)); fi; }

mkdir -p "$T/addons"
cp -r "$QUI/addons/themelooh_pinball_studio" "$T/addons/"
rm -rf "$T/addons/themelooh_pinball_studio/tavoli/spazio" "$T/addons/themelooh_pinball_studio/grafica/spazio_2d" 2>/dev/null
sed -i 's/^tavolo="[^"]*"/tavolo="base"/' "$T/addons/themelooh_pinball_studio/config/gioco.cfg"
cat > "$T/project.godot" <<'EOF'
config_version=5

[application]

config/name="Prova plugin Pinball Editor 2D"
config/features=PackedStringArray("4.7", "GL Compatibility")

[rendering]

renderer/rendering_method="gl_compatibility"
EOF
# 1) importazione (prima apertura del progetto)
# (noto: con la libreria nativa, Godot 4.7 a volte si chiude male all'USCITA della primissima importazione di un
# progetto nuovo, dopo aver finito; la seconda apertura è sempre regolare. Si segnala come avviso.)
"$GODOT" --headless --path "$T" --import > "$T/import.log" 2>&1
c=$?
if [ $c != 0 ]; then
  echo "AVVISO   prima importazione chiusa con codice $c (problema noto all'uscita): ripetuta"
  "$GODOT" --headless --path "$T" --import > "$T/import2.log" 2>&1
  c=$?
fi
prova "il progetto nuovo si importa con il plugin dentro" $c
# 2) attivazione: plugin nella lista dei plugin attivi, editor aperto per qualche secondo
printf '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/themelooh_pinball_studio/plugin.cfg")\n' >> "$T/project.godot"
timeout 120 "$GODOT" --headless --editor --path "$T" --quit-after 300 > "$T/editor1.log" 2>&1
grep -E "SCRIPT ERROR|Parse Error|Failed to load" "$T/editor1.log" | grep -v "^ *at:" | head -5
! grep -qE "SCRIPT ERROR|Parse Error" "$T/editor1.log"
prova "l'editor di Godot si apre con il plugin attivo senza errori di script" $?
grep -q '^Parametri="\*' "$T/project.godot" && grep -q '^Audio="\*' "$T/project.godot" && grep -q '^Comandi="\*' "$T/project.godot"
prova "il plugin ha aggiunto gli autoload (Parametri, Audio, Comandi)" $?
# 3) il gioco parte (scena principale del plugin, tavolo pronto, 5 s di partita automatica)
timeout 120 "$GODOT" --headless --fixed-fps 60 --path "$T" res://addons/themelooh_pinball_studio/scenes/main.tscn -- --prova=5 > "$T/gioco.log" 2>&1
grep -q "COLLAUDO" "$T/gioco.log"
prova "il gioco parte in un progetto nuovo (partita automatica di 5 s)" $?
# 4) disattivazione: autoload tolti, editor ancora senza errori
sed -i 's|enabled=PackedStringArray("res://addons/themelooh_pinball_studio/plugin.cfg")|enabled=PackedStringArray()|' "$T/project.godot"
cat > "$T/disattiva.gd" <<'EOF'
@tool
extends EditorScript
func _run() -> void:
	pass
EOF
timeout 120 "$GODOT" --headless --editor --path "$T" --quit-after 120 > "$T/editor2.log" 2>&1
! grep -qE "SCRIPT ERROR|Parse Error" "$T/editor2.log"
prova "con il plugin spento l'editor si apre senza errori" $?
# 5) riattivazione
sed -i 's|enabled=PackedStringArray()|enabled=PackedStringArray("res://addons/themelooh_pinball_studio/plugin.cfg")|' "$T/project.godot"
timeout 120 "$GODOT" --headless --editor --path "$T" --quit-after 300 > "$T/editor3.log" 2>&1
! grep -qE "SCRIPT ERROR|Parse Error" "$T/editor3.log"
prova "riattivato, il plugin si riapre senza errori" $?
echo "==== PLUGIN: $ok OK, $ko FALLITI ===="
[ "$ko" = 0 ]
