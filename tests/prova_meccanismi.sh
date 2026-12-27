#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# prova_meccanismi.sh [GODOT] : timer, magneti, piatto, pallina prigioniera, lancio a impulso, luci e avvio (controller.vbs) di scripts/ contro i
# risultati attesi in tests/dati/. I tempi del timer devono essere identici, le misure uguali entro 0,02 o il 2%.
cd "$(dirname "$0")/.." || exit 2; G="${1:-godot}"; T=$(mktemp -d); KO=0; OK=0
for v in tests/dati/banco_*.vbs; do n=$(basename "$v" .vbs); X=(); [[ $n = *_senza ]] && X=(--senza_plugin)   # _senza: il fondale non si puo' creare
  timeout 60 "$G" --headless --path . res://tests/banco_timer.tscn -- --cartella="$PWD/scripts" --script="$PWD/$v" --uscita="$T/$n.txt" "${X[@]}" > "$T/$n.log" 2>&1 &
  while [ "$(jobs -rp | wc -l)" -ge 4 ]; do wait -n; done
done; wait
for v in tests/dati/banco_*.vbs; do n=$(basename "$v" .vbs)
  if [ -s "$T/$n.txt" ] && python3 tests/confronta_numeri.py <(grep -v '^PulseTimer_Timer' "tests/dati/${n}_atteso.txt") <(grep -v '^PulseTimer_Timer' "$T/$n.txt") > "$T/$n.esito"; then OK=$((OK+1)); echo "OK       $n"
  else KO=$((KO+1)); echo "FALLITO  $n"; head -12 "$T/$n.esito" 2>/dev/null; fi
done; rm -r "$T"; echo "==== MECCANISMI: $OK OK, $KO FALLITI ===="; [ "$KO" = 0 ]
