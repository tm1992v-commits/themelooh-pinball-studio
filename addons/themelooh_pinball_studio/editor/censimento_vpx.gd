# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## CENSIMENTO DEL TAVOLO VPX (Pinball Editor 2D, 01/12/2026, scaletta «esportazione completa», passo 1).
## «pack» scritta da VPX: un file per pezzo con TUTTE le proprietà, anche dei pezzi invisibili) e, pezzo per pezzo, si
## dice dove è finito nel nostro tavolo:
##   nel_gioco   il pezzo è nel tavolo dell'editor (con il suo nome VPX) o nella grafica cotta
##   fondo       pezzo visibile che lo script non cambia mai: è dipinto nel fondo cotto (va bene così)
##   fisica      pezzo che non si vede (sensore, muro invisibile, timer…): conta solo per la fisica o le regole
##   escluso     lasciato fuori apposta, con il motivo (es. ombre della pallina: le fa il gioco)
##   fermo       (0.37) pezzo che lo script cambia, nel gioco come immagine ma SENZA la sua azione: il motivo dice perché
##               (dall'importazione, AzioniScriptVPX); va rifatto con le regole dell'editor
##   stato       (G6, 03/12) pezzo di cui lo script cambia lo STATO (collisione, abbassato, rotazione, altezza) e che il
##               motore rifà da solo (regola d'evento riconosciuta): è a posto
##   non_agganciato (G6) pezzo il cui stato cambia ma la condizione non si legge dallo script (routine di gioco, timer
##               acceso da una routine, rotazione/meccanismo): NON è a posto, il motivo dice dove sta il cambio. Questi
##               finiscono anche in «mancanti», perché un pezzo che c'è ma non segue lo script non è «a posto»
##   MANCA       pezzo che lo script cambia in gioco (mostra/nasconde, accende, muove, abbatte) ma che non c'è: il motivo
##               dice cosa cambia. Una prova automatica fallisce se ce n'è uno senza spiegazione.
## Si legge solo il TESTO dello script del tavolo (nomi e proprietà toccate), niente si esegue. Codice nostro.
class_name CensimentoVPX

const GRAFICI := ["light", "primitive", "surface", "ramp", "flasher", "rubber", "decal", "hittarget", "kicker",
	"bumper", "flipper", "gate", "spinner", "plunger", "textbox"]
const SOLO_FISICA := ["trigger", "timer", "lightseq", "partgroup", "collection"]
## proprietà che, cambiate dallo script, cambiano come si VEDE il pezzo
## G6 (a-7, 03/12): anche «collidable»: un pezzo di cui lo script accende/spegne la collisione non è «dipinto nel fondo»,
## è un pezzo che in partita deve cambiare (prima non era contato da nessuno, per questo il censimento diceva 0 mancanti)
const PROP_VISTE := ["visible", "state", "isdropped", "collidable", "rotx", "roty", "rotz", "transx", "transy", "transz", "image",
	"imagea", "imageb", "color", "intensity", "opacity", "amount", "material", "x", "y", "z", "height",
	"blenddisablelighting", "objrotx", "objroty", "objrotz", "size_x", "size_y", "size_z", "colorfull"]

## pack = cartella del tavolo in formato aperto; desc = tavolo dell'editor (dopo l'importazione); cotti = nomi (minuscoli)
## dei pezzi con immagine nella cottura (play2d.json «parti»). Restituisce {"voci": [...], "conta": {categoria: n},
## "mancanti": [nome: motivo]}.
static func analizza(pack: String, desc: Dictionary, cotti := {}) -> Dictionary:
	var out := {"voci": [], "conta": {}, "mancanti": []}
	var dp := pack.path_join("parts")
	if pack == "" or not DirAccess.dir_exists_absolute(dp):
		return out
	var script := ""
	if FileAccess.file_exists(pack.path_join("script.vbs")):
		script = FileAccess.get_file_as_string(pack.path_join("script.vbs")).to_lower()
	# G6 (a-7): i commenti non sono cambi di stato (es. «'Rcroco.collidable = 1» nel tavolo pilota): si tolgono PRIMA di
	# cercare, altrimenti un pezzo commentato risulterebbe «cambiato dallo script» e finirebbe fra i mancanti per sbaglio
	var senza_commenti := PackedStringArray()
	for riga in script.split("\n"):
		senza_commenti.append(riga.split("'")[0])
	script = "\n".join(senza_commenti)
	var toccati := _toccati(script, pack)
	out["elenchi_indicizzati"] = toccati.get("_elenchi", [])        # elenchi che lo script cambia pezzo per pezzo (non verificabili dal testo)
	toccati.erase("_elenchi")
	var nel_tavolo := _nomi_nel_tavolo(desc)
	# R13B: SENSORI IN QUOTA che appoggiano su un pezzo NON importato (tipicamente una rampa 3D): la quota viene da lì,
	# ma quella rampa nel tavolo dell'editor non c'è. Il censimento lo dice, così non sembra un piano rialzato qualsiasi.
	var quota_senza_pezzo := {}
	for sn in (desc.get("sensori", []) if desc.get("sensori") is Array else []):
		if sn is Dictionary and str(sn.get("rampa_mancante", "")) != "":
			quota_senza_pezzo[str(sn.get("vpx", "")).to_lower()] = [str(sn["rampa_mancante"]), float(sn.get("quota", 0.0))]
	var fermi := {}
	for x in desc.get("vpx_azioni_fermi", []):
		var kv := str(x).split(": ", true, 1)
		fermi[kv[0].to_lower()] = kv[1] if kv.size() > 1 else ""
	# G6 (a-7): cambi di STATO dei pezzi (collisione/abbassato/rotazione/altezza) riconosciuti dallo script, con il loro
	# posto nell'elenco: serve a dire, pezzo per pezzo, se il motore lo rifà da solo (regola d'evento) o no.
	# I tavoli importati prima di G6 non hanno «stati_pezzi» dentro di sé: si legge lo script ADESSO (solo testo), così
	# anche un tavolo vecchio dice la verità invece di far finta che quei pezzi siano dipinti nel fondo.
	var sv: Dictionary = desc["vpx_script"] if desc.get("vpx_script") is Dictionary else {}
	if not sv.has("stati_pezzi") and pack != "":
		sv = ScriptVPX.analizza(pack)
	var tutti: Array = []
	var stati := {}                    # nome minuscolo → [posti in «tutti»]
	for e in (sv.get("stati_pezzi", []) if sv.get("stati_pezzi") is Array else []):
		if not e is Dictionary:
			continue
		var k := str(e.get("vpx_id", ""))
		if not stati.has(k):
			stati[k] = []
		stati[k].append(tutti.size())
		tutti.append(e)
	for f in DirAccess.get_files_at(dp):
		if f.get_extension() != "json":
			continue
		var p = JSON.parse_string(FileAccess.get_file_as_string(dp.path_join(f)))
		if not p is Dictionary:
			continue
		var tipo := str(p.get("$type", "?"))
		var nome := f.get_basename()
		var n := nome.to_lower()
		var visibile := bool(p.get("visible", p.get("is_visible", true)))
		var cambi: Array = toccati.get(n, [])
		var cat := ""
		var motivo := ""
		if fermi.has(n):
			cat = "fermo"
			motivo = str(fermi[n])
		elif stati.has(n):
			# G6 (a-7): il pezzo cambia STATO in partita (collisione, abbassato, rotazione, altezza). Se il motore lo rifà da
			# solo è «stato»; se è solo un dato (rotazioni/altezze, passi 5-6) è «dato»; se no è «non_agganciato» e va
			# dichiarato con il motivo (mai dato per funzionante).
			var aperti: Array = []
			var dati: Array = []
			for i in stati[n]:
				if ScriptVPX.e_dato(tutti[int(i)]):
					dati.append(tutti[int(i)])
				elif not ScriptVPX.agganciata(int(i), tutti):
					aperti.append(tutti[int(i)])
			if not aperti.is_empty():
				cat = "non_agganciato"
				motivo = "lo script ne cambia lo stato: " + "; ".join(PackedStringArray(aperti.slice(0, 3).map(
					func(x): return ScriptVPX.motivo_non_agganciata(x))))
				out["mancanti"].append("%s (%s): %s" % [nome, tipo, motivo])
			elif not dati.is_empty() and int(stati[n].size()) == dati.size():
				cat = "dato"
				motivo = "solo il dato (passi 5-6 del progetto G6): " + "; ".join(PackedStringArray(dati.slice(0, 2).map(
					func(x): return ScriptVPX.motivo_non_agganciata(x))))
			else:
				cat = "stato"
				motivo = "lo script ne cambia lo stato e il motore lo rifà da solo (regola d'evento %s)" % ", ".join(
					PackedStringArray(stati[n].map(func(i): return str(tutti[int(i)].get("da", "")))))
		elif nel_tavolo.has(n) or cotti.has(n):
			cat = "nel_gioco"
			# R13B: se il sensore deve la sua altezza a una rampa che NON è arrivata nel tavolo, il censimento lo dice
			if quota_senza_pezzo.has(n):
				var qs: Array = quota_senza_pezzo[n]
				motivo = "sensore in quota: l'altezza (%.0f mm) viene dalla rampa «%s», che non si importa (pezzo non convertito): sul piano non scatta" % [float(qs[1]), str(qs[0])]
		elif tipo in SOLO_FISICA or not tipo in GRAFICI:
			cat = "fisica"
		elif "shadow" in n and tipo == "flasher":
			cat = "escluso"
			motivo = "ombra della pallina: la disegna il gioco"
		elif tipo == "flasher" and visibile and cambi.is_empty():
			# 02/12 (audit G7): i flasher non si dipingono nel fondo: si importano solo se il centro sta dentro il tavolo. Uno visibile che
			# non c'è nel tavolo dell'editor sta FUORI dal tavolo (display del punteggio, scritte del vetro): non si importa, lo dice
			cat = "escluso"
			motivo = "flasher visibile fuori dal tavolo, non importato (display, scritte del vetro): se serve lo disegna il gioco"
		elif cambi.is_empty():
			cat = "fondo" if visibile else "fisica"
			motivo = "" if visibile else "invisibile e mai mostrato dallo script"
		elif cambi == ["visible=0"]:
			cat = "escluso"
			motivo = "lo script lo nasconde soltanto (mai mostrato)"
		else:
			cat = "MANCA"
			motivo = ("invisibile all'avvio; " if not visibile else "") + "lo script cambia: " + ", ".join(cambi)
			out["mancanti"].append("%s (%s): %s" % [nome, tipo, motivo])
		out["voci"].append({"nome": nome, "tipo": tipo, "visibile": visibile, "categoria": cat, "motivo": motivo})
		out["conta"][cat] = int(out["conta"].get(cat, 0)) + 1
	return out

## Nome del pezzo (minuscolo) -> elenco di cose che lo script gli cambia ("visible", "rotz", "lampo", "raccolta x"…).
## "visible=0" da solo = solo nascosto.
static func _toccati(script: String, pack: String) -> Dictionary:
	var t := {}
	if script == "":
		return t
	var segna := func(n: String, cosa: String) -> void:
		if not t.has(n):
			t[n] = []
		if not cosa in t[n]:
			t[n].append(cosa)
	var re := RegEx.create_from_string("\\b(\\w+)\\.(" + "|".join(PROP_VISTE) + ")\\s*=\\s*([^\\n:']*)")
	for m in re.search_all(script):
		var prop := m.get_string(2)
		var v := m.get_string(3).strip_edges()
		if prop == "visible" and v in ["0", "false"]:
			segna.call(m.get_string(1), "visible=0")
		else:
			segna.call(m.get_string(1), prop)
	# chiamate a metodi che cambiano la vista
	for m in RegEx.create_from_string("\\b(\\w+)\\.(dropped|isdropped|showframe|duration|blink|setvalue)\\b").search_all(script):
		segna.call(m.get_string(1), m.get_string(2))
	for m in RegEx.create_from_string("flashforms\\s+(\\w+)").search_all(script):
		segna.call(m.get_string(1), "lampo (FlashForMs)")
	# 02/12 (audit G7): accessi tramite elenchi indicizzati «nome(i).proprietà = …»: i pezzi dentro non si possono assegnare uno a uno dal solo testo;
	# il nome dell'elenco finisce in «_elenchi» e il censimento lo dichiara (non lo spaccia per a posto)
	var elenchi := {}
	for m in RegEx.create_from_string("\\b(\\w+)\\s*\\([^()\\n]*\\)\\.(" + "|".join(PROP_VISTE) + ")\\s*=").search_all(script):
		elenchi[m.get_string(1)] = m.get_string(2)
	if not elenchi.is_empty():
		t["_elenchi"] = elenchi.keys()
	# raccolte usate dallo script: ogni pezzo della raccolta conta come toccato (for each … in raccolta)
	var dc := pack.path_join("collections")
	if DirAccess.dir_exists_absolute(dc):
		for f in DirAccess.get_files_at(dc):
			var k := f.get_basename().to_lower()
			if f.get_extension() != "json" or not RegEx.create_from_string("\\b" + k + "\\b").search(script):
				continue
			var c = JSON.parse_string(FileAccess.get_file_as_string(dc.path_join(f)))
			if c is Dictionary and c.get("parts") is Array:
				for x in c["parts"]:
					segna.call(str(x).to_lower(), "raccolta " + k)
	# il nome stesso della variabile «visible=0» va tolto se ci sono anche altre cose
	for n in t:
		if (t[n] as Array).size() > 1:
			t[n].erase("visible=0")
	return t

## Tutti i nomi VPX (minuscoli) presenti nel tavolo dell'editor, in qualsiasi elenco di pezzi.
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

## Riassunto in una riga per il messaggio dell'importazione.
static func riga(r: Dictionary) -> String:
	var c: Dictionary = r.get("conta", {})
	# G6 (a-7): i cambi di stato non agganciati si contano a parte: un pezzo che c'è ma la cui transizione non è collegata
	# NON è «a posto», e il numero deve vederlo il progettista (prima il censimento diceva sempre 0 mancanti)
	return "Censimento del tavolo originale: %d nel gioco, %d con lo stato comandato e agganciato, %d con lo stato NON agganciato, %d con lo stato solo come dato (passi 5-6), %d fermi (immagine senza la sua azione), %d dipinti nel fondo, %d solo fisica/regole, %d esclusi apposta, %d MANCANO.%s" % [
		int(c.get("nel_gioco", 0)), int(c.get("stato", 0)), int(c.get("non_agganciato", 0)), int(c.get("dato", 0)),
		int(c.get("fermo", 0)), int(c.get("fondo", 0)), int(c.get("fisica", 0)), int(c.get("escluso", 0)), int(c.get("MANCA", 0)),
		"" if (r.get("elenchi_indicizzati", []) as Array).is_empty() else " ATTENZIONE: lo script cambia pezzi tramite %d elenchi indicizzati (%s): non si possono controllare uno a uno dal testo." % [
			(r["elenchi_indicizzati"] as Array).size(), ", ".join((r["elenchi_indicizzati"] as Array).slice(0, 5))]]
