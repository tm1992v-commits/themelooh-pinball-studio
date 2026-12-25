# SPDX-License-Identifier: GPL-3.0-or-later
## TROVA IL PACK DI UN TAVOLO DAL CONTENUTO DELLA COTTURA (16/12/2026, R1).
## Un pack è una cartella con «script.vbs» e «parts/» (un file JSON per pezzo, nome = nome del pezzo).
## Data una cottura (cartella con editor2d.json), cerca fra le sottocartelle della cartella che la contiene e la cottura
## stessa i candidati, e vince quello che copre più nomi di «elementi[].nome» (escluso tipo "palla") con parts/<nome>.json.
## Solo se copre almeno il 95 % dei nomi contati; a parità o sotto soglia nessun pack (regola generale, nessun nome).
class_name TrovaPack

## W1 (25/12/2026): editor2d.json letto una volta sola, con cache leggera (qui non serve «urti_tutti»).
const LetturaCottura = preload("res://addons/themelooh_pinball_studio/motore_vpx/lettura_cottura.gd")


## Restituisce {"percorso": String, "coperti": int, "totale": int, "motivo": String}.
## «percorso» vuoto = nessun pack; «motivo» spiega perché (vuoto se trovato).
static func cerca(cottura: String) -> Dictionary:
	var out := {"percorso": "", "coperti": 0, "totale": 0, "motivo": ""}
	var cot := cottura.simplify_path()
	var f := cot.path_join("editor2d.json")
	if not FileAccess.file_exists(f):
		out["motivo"] = "manca editor2d.json"
		return out
	var dati = LetturaCottura.leggera(f)
	if not (dati is Dictionary):
		out["motivo"] = "editor2d.json non valido"
		return out
	var nomi: Array = []
	for e in (dati as Dictionary).get("elementi", []):
		if e is Dictionary and str(e.get("tipo", "")) != "palla":
			nomi.append(str(e.get("nome", "")))
	out["totale"] = nomi.size()
	if nomi.is_empty():
		out["motivo"] = "nessun pezzo nella cottura"
		return out
	var candidati: Array = []
	var base := cot.get_base_dir()
	var d := DirAccess.open(base)
	if d != null:
		for sub in d.get_directories():
			if not sub.begins_with("."):
				var p := base.path_join(sub)
				if _e_pack(p) and not p in candidati:
					candidati.append(p)
	if _e_pack(cot) and not cot in candidati:
		candidati.append(cot)
	if candidati.is_empty():
		out["motivo"] = "nessun pack candidato (script.vbs + parts/)"
		return out
	var migliore := -1
	var pari: Array = []
	for p in candidati:
		var n := 0
		for nome in nomi:
			if FileAccess.file_exists(p.path_join("parts").path_join(nome + ".json")):
				n += 1
		if n > migliore:
			migliore = n
			pari = [p]
		elif n == migliore:
			pari.append(p)
	out["coperti"] = migliore
	if pari.size() > 1:
		out["motivo"] = "parità fra %d pack a %d/%d pezzi" % [pari.size(), migliore, nomi.size()]
		return out
	if migliore * 100 < nomi.size() * 95:
		out["motivo"] = "sotto il 95%%: il migliore copre %d/%d pezzi" % [migliore, nomi.size()]
		return out
	out["percorso"] = pari[0]
	return out


## Vero se la cartella è un pack: ha script.vbs e la cartella parts/.
static func _e_pack(dir: String) -> bool:
	if not FileAccess.file_exists(dir.path_join("script.vbs")):
		return false
	return DirAccess.open(dir.path_join("parts")) != null
