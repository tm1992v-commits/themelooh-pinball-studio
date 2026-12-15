# SPDX-License-Identifier: GPL-3.0-or-later
## Prova (sviluppo, R8C, 05/12/2026): stampa il risultato del riconoscitore dei suoni su un pack di VPX.
## Uso: godot --headless --path . -s res://tools/prova_suoni_vpx.gd -- --pack=DIR
extends SceneTree

func _init() -> void:
	var pack := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pack="):
			pack = a.substr(7)
	var pezzi := [
		{"id": "bumper_1", "vpx": "bumper1", "lista": "bumper"},
		{"id": "bersaglio_1", "vpx": "target1", "lista": "bersagli"},
		{"id": "sensore_1", "vpx": "sw1", "lista": "sensori"},
		{"id": "elastico_1", "vpx": "rub", "lista": "elastici"},
		{"id": "buca_1", "vpx": "k1", "lista": "buche"}]
	var r := SuoniScriptVPX.analizza(pack, pezzi, 1.0)
	print("SUONI: ", var_to_str(r.get("suoni", {})))
	print("NON_AGGANCIAIBILI: ", var_to_str(r.get("non_agganciabili", [])))
	print("CHIAMATE: ", r.get("chiamate", 0))
	quit(0)
