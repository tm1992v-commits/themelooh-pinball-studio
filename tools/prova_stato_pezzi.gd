# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA DEI CAMBI DI STATO DEI PEZZI (G6, 03/12/2026): legge il TESTO dello script di un tavolo VPX (niente si esegue)
## e stampa OGNI cambio di stato dei pezzi con la Sub che lo fa, come si può agganciare e se il motore lo rifà da solo.
## Forme cercate: «PEZZO.Collidable = 0/1», «PEZZO.IsDropped = 0/1», «PEZZO.RotateToEnd/RotateToStart»,
## «PEZZO.HeightBottom = ALTRO.CurrentAngle». Lo riconosce `ScriptVPX._stati_pezzi` (motore_vpx/script_vpx.gd).
## «AGGANCIATA» = cambio da un colpo (NOME_Hit/_UnHit) con una regola d'evento identica in «regole_pezzi» (il motore la rifà
## dentro il passo fisico). «NON AGGANCIATA» = routine di gioco, timer acceso da una routine, rotazione/meccanismo: la
## condizione non si legge dallo script e va rifatta con le regole dell'editor (il motivo dice dove).
## Uso: godot --headless --path . res://tools/prova_stato_pezzi.tscn -- --pack=DIR [--tavolo_file=FILE.tavolo] [--stretto]
##   --pack        cartella del tavolo in formato aperto di VPX (script.vbs + parts/); se manca si usa «vpx_pack» del tavolo
##   --tavolo_file tavolo dell'editor (.tavolo): serve a dire se il pezzo è nel tavolo o no
##   --stretto     esce con codice 1 se un pezzo CHE È NEL TAVOLO ha un cambio di stato non agganciato (uso in CI)
## Senza --stretto esce sempre 0 (è un rapporto). Non scrive niente: solo letture.
extends Node

func _ready() -> void:
	var pack := Parametri.arg("pack")
	var tavolo_file := Parametri.arg("tavolo_file")
	if tavolo_file != "":
		PercorsiVPX.cartella_tavolo = tavolo_file.get_base_dir()
	var desc := FileTavolo.leggi(tavolo_file) if tavolo_file != "" else {}
	if pack == "" and desc.has("vpx_pack"):
		pack = PercorsiVPX.percorso_vpx(desc, "vpx_pack", tavolo_file.get_base_dir() if tavolo_file != "" else "")
	if pack == "" or not FileAccess.file_exists(pack.path_join("script.vbs")):
		print("PROVA STATO PEZZI: serve --pack=DIR con dentro script.vbs (oppure --tavolo_file di un tavolo importato)")
		get_tree().quit(2)
		return
	var sv := ScriptVPX.analizza(pack)
	var stati: Array = sv.get("stati_pezzi", [])
	var regole: Array = sv.get("regole_pezzi", [])
	var nel_tavolo := _nomi_nel_tavolo(desc)
	print("=== PROVA STATO PEZZI ===")
	print("pack: %s" % pack)
	print("tavolo: %s" % (tavolo_file if tavolo_file != "" else "(nessuno: non so quali pezzi sono nel tavolo)"))
	print("regole d'evento che il motore rifà da solo (%d):" % regole.size())
	for r in regole:
		print("  %s:%s → %s %s = %s%s" % [r.get("quando", ""), r.get("da", ""), r.get("pezzo", ""), r.get("cosa", ""),
			str(r.get("valore", false)), (" per %d ms" % int(r.get("per_ms", 0))) if int(r.get("per_ms", 0)) > 0 else ""])
	print("")
	print("%-3s %-18s %-9s %-10s %-22s %-9s %s" % ["#", "pezzo", "cosa", "valore", "Sub", "come", "stato"])
	var agg := 0
	var dati := 0
	var aperti_nel_tavolo := 0
	for i in stati.size():
		var e: Dictionary = stati[i]
		var ok: bool = ScriptVPX.agganciata(i, stati)
		var dato: bool = ScriptVPX.e_dato(e)
		if ok:
			agg += 1
		if dato:
			dati += 1
		var val := ""
		match str(e.get("cosa", "")):
			"solido", "abbassato":
				val = ("1" if bool(e.get("valore", true)) else "0") + (" (abbassato %d ms)" % int(e.get("per_ms", 0)) if int(e.get("per_ms", 0)) > 0 else "")
			"ruota":
				val = str(e.get("stato", ""))
			"altezza":
				val = "segue " + str(e.get("segue", ""))
		var dove := ""
		if not desc.is_empty():
			dove = " [nel tavolo]" if nel_tavolo.has(str(e.get("vpx_id", ""))) else " [NON nel tavolo]"
		if ok:
			print("%-3d %-18s %-9s %-10s %-22s %-9s AGGANCIATA%s" % [i + 1, e.get("vpx", ""), e.get("cosa", ""), val, e.get("da", ""), e.get("aggancio", ""), dove])
		elif dato:
			print("%-3d %-18s %-9s %-10s %-22s %-9s DATO (non ancora usato in partita): %s%s" % [i + 1, e.get("vpx", ""), e.get("cosa", ""), val, e.get("da", ""), e.get("aggancio", ""), ScriptVPX.motivo_non_agganciata(e), dove])
		else:
			if not desc.is_empty() and nel_tavolo.has(str(e.get("vpx_id", ""))) and not bool(e.get("auto", false)):
				aperti_nel_tavolo += 1
			print("%-3d %-18s %-9s %-10s %-22s %-9s NON agganciata: %s%s" % [i + 1, e.get("vpx", ""), e.get("cosa", ""), val, e.get("da", ""), e.get("aggancio", ""), ScriptVPX.motivo_non_agganciata(e), dove])
	print("")
	print("TOTALE cambi di stato: %d — agganciati al motore %d, solo dati %d, non agganciati %d" % [stati.size(), agg, dati, stati.size() - agg - dati])
	if not desc.is_empty():
		print("Di questi, pezzi CHE SONO NEL TAVOLO e non agganciati: %d" % aperti_nel_tavolo)
	var esito := 0
	if Parametri.argomenti.has("stretto") and aperti_nel_tavolo > 0:
		esito = 1
	print("PROVA STATO PEZZI: %s (codice %d)" % ["RIUSCITA" if esito == 0 else "CI SONO CAMBI NON AGGANCIATI DI PEZZI DEL TAVOLO", esito])
	get_tree().quit(esito)

## Nomi VPX presenti nel tavolo dell'editor (in qualunque elenco di pezzi), minuscoli.
static func _nomi_nel_tavolo(desc: Dictionary) -> Dictionary:
	var s := {}
	for k in desc:
		if desc[k] is Array:
			for e in desc[k]:
				if e is Dictionary:
					for c in ["vpx", "nome"]:
						if str(e.get(c, "")) != "":
							s[str(e[c]).to_lower()] = true
	return s
