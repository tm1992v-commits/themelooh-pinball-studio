# SPDX-License-Identifier: GPL-3.0-or-later
## ESPORTATORE TPS -> PACK VPX (E14, 20/12/2026).
##
## Un tavolo DISEGNATO nell'editor diventa una cartella pack come VUPIICS/src/assets/blankTable.vpz: manifest.json,
## table.json, parts/*.json, materials/*.json, images/, script.vbs. VUPIICS la carica con "-Play <cartella>"
## (JSONSerializer + PinTable::LoadGameFromJSONPack) e la gioca con lo stesso motore dei tavoli importati.
##
## I pezzi sono ESATTAMENTE i dizionari che TraduciEditor dà già al nostro motore (stessi numeri, stessi nomi dei
## campi di VUPIICS): qui si scrivono su disco senza ricalcolare niente. Il tavolo (left/top/right/bottom, fisica,
## vetro) viene da TraduciEditor.tavola_fisica_vpx + vetro_tavolo; i materiali da TraduciEditor.materiali_vpx; lo
## script da ScriptCampi.testo (i campi nativi e la pallina prigioniera di E11a-E11b).
## Nomi dei file: la stessa sanificazione di VUPIICS (JSONSerializer::SanitizeFileName, JSONSerializer.cpp 883-897).
## Nessun nome di tavolo o di pezzo qui dentro: vale per qualunque tavolo disegnato in TPS.
class_name EsportaVPX
extends RefCounted

const VPU_PER_MM := 50.0 / 26.9875
const ScriptCampi := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_campi.gd")

## Nome del file di un pezzo come lo vuole VUPIICS (JSONSerializer::SanitizeFileName): i caratteri non validi per un
## nome di file diventano «_», via i punti/spazi finali, mai vuoto.
static func sanifica_file(nome: String) -> String:
	var out := ""
	for i in nome.length():
		var c := nome.unicode_at(i)
		if c < 0x20 or c in [47, 92, 58, 42, 63, 34, 60, 62, 124]:      # / \ : * ? " < > |
			out += "_"
		else:
			out += nome[i]
	while out != "" and (out.ends_with(".") or out.ends_with(" ")):
		out = out.substr(0, out.length() - 1)
	if out == "" or out == "." or out == "..":
		out = "_"
	return out


## Testo JSON con i numeri a PRECISIONE PIENA (regola 16/12: i dati non si arrotondano). JSON.stringify di Godot
## scrive i decimali con 15 cifre significative (es. 2408,5224641037516 -> 2408,52246410375): per i pezzi di VUPIICS
## basta quella perdita per far divergere una pallina che rotola su una rampa. Qui i float vanno con var_to_str
## (rappresentazione più corta che torna identica leggendola) e il testo si compone a mano.
static func testo_json(v, livello := 0) -> String:
	var sp := "  ".repeat(livello)
	var sp1 := "  ".repeat(livello + 1)
	if v == null:
		return "null"
	if v is bool:
		return "true" if v else "false"
	if v is int:
		return str(v)
	if v is float:
		# String.num_scientific = rappresentazione più corta che torna ESATTA rileggendola (var_to_str no: stampa 8 cifre)
		var t := String.num_scientific(v)
		if t == "inf" or t == "-inf" or t == "nan" or t == "1.#INF" or t == "-1.#INF":
			return "0.0"
		if not t.contains(".") and not t.contains("e") and not t.contains("E"):
			t += ".0"
		return t
	if v is String or v is StringName:
		return JSON.stringify(str(v))
	if v is Array or v is PackedFloat32Array or v is PackedFloat64Array or v is PackedInt32Array or v is PackedByteArray:
		var el: Array = []
		for x in v:
			el.append(testo_json(x, livello + 1))
		if el.is_empty():
			return "[]"
		return "[\n" + sp1 + (",\n" + sp1).join(el) + "\n" + sp + "]"
	if v is Dictionary:
		var d: Dictionary = v
		if d.is_empty():
			return "{}"
		var righe: Array = []
		for k in d:
			righe.append(JSON.stringify(str(k)) + ": " + testo_json(d[k], livello + 1))
		return "{\n" + sp1 + (",\n" + sp1).join(righe) + "\n" + sp + "}"
	return JSON.stringify(str(v))


## Tutti i pezzi del tavolo tradotti da TraduciEditor (dizionari col formato JSON dei pezzi di VUPIICS), in un unico
## elenco ordinato e senza doppioni (lo stesso ordine del motore: TraduciEditor.parti_ordinate).
static func parti(tavolo: Dictionary) -> Array:
	return TraduciEditor.parti_ordinate(tavolo)


## I campi del tavolo per table.json (stessi nomi di VUPIICS: JSONSerializer.cpp 564-700): fisica da
## TraduciEditor.tavola_fisica_vpx, vetro alzato come in TraduciEditor.dati_motore (vetro_tavolo), misure in VPU.
static func _table(tavolo: Dictionary, script_testo: String, nomi_parti: Array, nomi_materiali: Array) -> Dictionary:
	var tp: Dictionary = TraduciEditor.tavola_fisica_vpx(tavolo)
	var urti: Array = TraduciEditor.forme(tavolo)
	var vetro: Array = TraduciEditor.vetro_tavolo(tavolo, urti, tp)
	var bordi: Array = TraduciEditor.bordi_tavolo_vpx(tavolo)
	var gi: Dictionary = tavolo.get("gioco_info", {}) if tavolo.get("gioco_info") is Dictionary else {}
	var titolo := str(tavolo.get("titolo", tavolo.get("nome", "Tavolo")))
	var out := {
		"$type": "table",
		"name": "Table1",
		"left": float(bordi[0]),
		"top": float(bordi[1]),
		"right": float(bordi[2]),
		"bottom": float(bordi[3]),
		"override_physics": int(tp["override_physics"]),
		"physic_profile": int(tp["physic_profile"]),
		"override_physics_flipper": bool(tp["override_physics_flipper"]),
		"gravity": float(tp["gravity"]),
		"friction": float(tp["friction"]),
		"elasticity": float(tp["elasticity"]),
		"elasticity_falloff": float(tp["elasticity_falloff"]),
		"scatter": float(tp["scatter"]),
		"default_scatter": float(tp["default_scatter"]),
		"nudge_time": float(tp["nudge_time"]),
		"physics_max_loops": int(tp["physics_max_loops"]),
		"angle_tilt_max": float(tp["angle_tilt_max"]),
		"angle_tilt_min": float(tp["angle_tilt_min"]),
		"glass_top_height": float(vetro[0]),
		"glass_bottom_height": float(vetro[1]),
		"difficulty": float(tp["difficulty"]),
		"table_name": titolo,
		"author": str(gi.get("autore", tavolo.get("autore", ""))),
		"table_version": str(gi.get("versione", tavolo.get("versione", "1.0"))),
		"description": str(gi.get("descrizione", tavolo.get("descrizione", ""))),
	}
	# i campi dell'insieme fisica globale, se scritti nel tavolo (stessi nomi di DatiTavolo in mondo_vpx.h)
	for k in ["override_min_slope", "override_max_slope", "override_gravity_constant", "override_contact_friction",
			"override_elasticity", "override_elasticity_falloff", "override_scatter_angle", "override_contact_scatter_angle"]:
		if tp.has(k):
			out[k] = float(tp[k])
	if script_testo.strip_edges() != "":
		out["vbs_script"] = "script.vbs"
	if not nomi_materiali.is_empty():
		out["materials"] = nomi_materiali
	out["parts"] = nomi_parti
	return out


## Le proprietà del tavolo che lo script legge (Table1.<proprietà>): gli stessi campi di table.json, più i nomi delle
## proprietà di script che VUPIICS dà al tavolo (Export2D.cpp 6040-6060, «tavolo.proprieta»).
static func _proprieta_tavolo(tavolo: Dictionary, tp: Dictionary, vetro: Array) -> Dictionary:
	var out := {
		"Name": "Table1",
		"SlopeMin": float(tp["angle_tilt_min"]),
		"SlopeMax": float(tp["angle_tilt_max"]),
		"Gravity": float(tp["gravity"]),
		"Friction": float(tp["friction"]),
		"Elasticity": float(tp["elasticity"]),
		"ElasticityFalloff": float(tp["elasticity_falloff"]),
		"Scatter": float(tp["scatter"]),
		"DefaultScatter": float(tp["default_scatter"]),
		"Difficulty": float(tp["difficulty"]),
		"OverridePhysics": int(tp["override_physics"]),
		"OverridePhysicsFlippers": bool(tp["override_physics_flipper"]),
		"NudgeTime": float(tp["nudge_time"]),
		"PhysicsLoopTime": int(tp["physics_max_loops"]),
		"GlassHeight": float(vetro[0]),
		"GlassBottomHeight": float(vetro[1]),
	}
	return out


## Scrive la cartella pack. Ritorna {ok, cartella, parti, materiali, immagini, script, file, errori}.
static func scrivi_pack(tavolo: Dictionary, cartella: String) -> Dictionary:
	var errori: Array = []
	var dir := cartella.rstrip("/")
	DirAccess.make_dir_recursive_absolute(dir)
	for sub in ["parts", "materials", "images"]:
		DirAccess.make_dir_recursive_absolute(dir.path_join(sub))
	var n_file := 0
	# --- pezzi
	var pezzi: Array = parti(tavolo)
	var nomi_parti: Array = []
	var usati := {}
	for p in pezzi:
		var nome := str((p as Dictionary).get("name", ""))
		var base := sanifica_file(nome)
		var stem := base
		var k := 1
		while usati.has(stem.to_lower()):
			k += 1
			stem = "%s_%d" % [base, k]
		usati[stem.to_lower()] = true
		var testo := testo_json(p)
		var f := FileAccess.open(dir.path_join("parts").path_join(stem + ".json"), FileAccess.WRITE)
		if f == null:
			errori.append("non scrivo il pezzo %s" % nome)
			continue
		f.store_string(testo)
		f.close()
		nomi_parti.append(nome)
		n_file += 1
	# --- materiali
	var materiali: Dictionary = TraduciEditor.materiali_vpx(tavolo)
	var nomi_materiali: Array = []
	for nome in materiali:
		var m: Dictionary = materiali[nome]
		var doc := {
			"$type": "material",
			"elasticity": float(m["elasticity"]),
			"elasticity_falloff": float(m["elasticity_falloff"]),
			"friction": float(m["friction"]),
			"scatter_angle": float(m["scatter_angle"]),
		}
		var stem := sanifica_file(str(nome))
		var f := FileAccess.open(dir.path_join("materials").path_join(stem + ".json"), FileAccess.WRITE)
		if f == null:
			errori.append("non scrivo il materiale %s" % str(nome))
			continue
		f.store_string(testo_json(doc))
		f.close()
		nomi_materiali.append(str(nome))
		n_file += 1
	# --- immagini del tavolo (desc["immagini"]: nome -> PNG in base64 o byte): PNG uguale byte a byte + sidecar
	var n_img := 0
	var lib = tavolo.get("immagini", {})
	if lib is Dictionary:
		var usati_img := {}
		for nome in lib:
			var dati = lib[nome]
			var raw: PackedByteArray = dati if dati is PackedByteArray else Marshalls.base64_to_raw(str(dati))
			var stem := sanifica_file(str(nome))
			var kk := 1
			while usati_img.has(stem.to_lower()):
				kk += 1
				stem = "%s_%d" % [sanifica_file(str(nome)), kk]
			usati_img[stem.to_lower()] = true
			var f := FileAccess.open(dir.path_join("images").path_join(stem + ".png"), FileAccess.WRITE)
			if f == null:
				errori.append("non scrivo l'immagine %s" % str(nome))
				continue
			f.store_buffer(raw)
			f.close()
			var img := Image.new()
			var larg := 0
			var alt := 0
			if img.load_png_from_buffer(raw) == OK:
				larg = img.get_width()
				alt = img.get_height()
			var side := {"$type": "image", "name": str(nome), "import_path": "", "width": larg, "height": alt,
				"alpha_test": 0, "opaque": false}
			var fs := FileAccess.open(dir.path_join("images").path_join(stem + ".json"), FileAccess.WRITE)
			if fs != null:
				fs.store_string(testo_json(side))
				fs.close()
			n_img += 1
			n_file += 1
	# --- script VBScript generato (campi nativi, pallina prigioniera): il testo che usa anche TPS
	var script_testo: String = ScriptCampi.testo(tavolo)
	if script_testo.strip_edges() != "":
		var f := FileAccess.open(dir.path_join("script.vbs"), FileAccess.WRITE)
		if f == null:
			errori.append("non scrivo script.vbs")
		else:
			f.store_string(script_testo)
			f.close()
			n_file += 1
	# --- table.json e manifest.json
	var tp: Dictionary = TraduciEditor.tavola_fisica_vpx(tavolo)
	var urti := TraduciEditor.forme(tavolo)
	var vetro: Array = TraduciEditor.vetro_tavolo(tavolo, urti, tp)
	var table := _table(tavolo, script_testo, nomi_parti, nomi_materiali)
	var ft := FileAccess.open(dir.path_join("table.json"), FileAccess.WRITE)
	if ft == null:
		errori.append("non scrivo table.json")
	else:
		ft.store_string(testo_json(table))
		ft.close()
		n_file += 1
	var gi: Dictionary = tavolo.get("gioco_info", {}) if tavolo.get("gioco_info") is Dictionary else {}
	var manifest := {
		"$type": "manifest",
		"file_format": "vpinball-pack",
		"file_version": 1,
		"name": str(tavolo.get("titolo", tavolo.get("nome", "Tavolo"))),
		"author": str(gi.get("autore", tavolo.get("autore", ""))),
		"version": str(gi.get("versione", tavolo.get("versione", "1.0"))),
		"description": str(gi.get("descrizione", tavolo.get("descrizione", ""))),
		"save_date": Time.get_datetime_string_from_system(true),
	}
	var fm := FileAccess.open(dir.path_join("manifest.json"), FileAccess.WRITE)
	if fm == null:
		errori.append("non scrivo manifest.json")
	else:
		fm.store_string(testo_json(manifest))
		fm.close()
		n_file += 1
	return {"ok": errori.is_empty(), "cartella": dir, "parti": nomi_parti.size(), "materiali": nomi_materiali.size(),
		"immagini": n_img, "script": script_testo.strip_edges() != "", "file": n_file, "errori": errori}


## Le forme «urti» di Export2D (quelle che legge misura_2d.py: parte, tipo, p, z, elasticita, attrito) ricavate da
## «urti_tutti» del nostro motore: stesse forme, stessi numeri. I triangoli diventano «pavimento» (normale verso l'alto
## su rampa/surface) o «parete» (normale orizzontale su gomma/rampa); gli altri si saltano, come Export2D.cpp 6308-6317.
static func _urti_semplificati(urti_tutti: Array, tavolo: Dictionary) -> Array:
	var tipo_parte := {}
	for p in parti(tavolo):
		tipo_parte[str(p.get("name", ""))] = str(p.get("$type", ""))
	var out: Array = []
	for u in urti_tutti:
		if not u is Dictionary or not bool((u as Dictionary).get("attivo", true)):
			continue
		var t := str((u as Dictionary).get("tipo", ""))
		var box = (u as Dictionary).get("box", [])
		if not box is Array or (box as Array).size() < 6:
			continue
		var d := {"parte": str((u as Dictionary).get("parte", "")), "z": [float(box[2]), float(box[5])],
			"elasticita": float((u as Dictionary).get("elasticita", 0.0)),
			"attrito": float((u as Dictionary).get("attrito", 0.0))}
		if (u as Dictionary).has("caduta_elasticita"):
			d["caduta_elasticita"] = float((u as Dictionary)["caduta_elasticita"])
		if (u as Dictionary).has("dispersione_gradi"):
			d["dispersione_gradi"] = float((u as Dictionary)["dispersione_gradi"])
		match t:
			"linea", "fionda", "cerchio", "punto":
				d["tipo"] = t
				d["p"] = (u as Dictionary).get("p", [])
			"triangolo":
				var nrm = (u as Dictionary).get("normale", [])
				if not nrm is Array or (nrm as Array).size() < 3:
					continue
				var tp := str(tipo_parte.get(d["parte"], ""))
				var nz := float(nrm[2])
				if nz >= 0.5 and tp in ["ramp", "surface"]:
					d["tipo"] = "pavimento"
				elif absf(nz) < 0.5 and tp in ["rubber", "ramp", "primitive"]:
					d["tipo"] = "parete"
				else:
					continue
				d["p"] = (u as Dictionary).get("p", [])
			_:
				continue
		out.append(d)
	return out


## I dati del motore come li legge il banco (editor2d.json, formato 3) costruiti per un tavolo disegnato: è
## TraduciEditor.dati_motore più l'elenco «urti» semplificato (per generare i tiri con misura_2d.py) e le proprietà
## del tavolo (tavolo.proprieta per lo script). Nessun numero nuovo: tutto viene da TraduciEditor.
static func editor2d(tavolo: Dictionary) -> Dictionary:
	var js: Dictionary = TraduciEditor.dati_motore(tavolo)
	var tp: Dictionary = TraduciEditor.tavola_fisica_vpx(tavolo)
	var vetro: Array = (js.get("fisica", {}) as Dictionary).get("vetro", [float(tp["glass_top_height"]), float(tp["glass_bottom_height"])])
	var tav: Dictionary = js.get("tavolo", {}) if js.get("tavolo") is Dictionary else {}
	tav["proprieta"] = _proprieta_tavolo(tavolo, tp, vetro)
	js["tavolo"] = tav
	js["urti"] = _urti_semplificati(js.get("urti_tutti", []), tavolo)
	return js


## Scrive editor2d.json (formato 3) nella cartella indicata: serve al banco e a misura_2d.py per l'identità E14.
static func scrivi_editor2d(tavolo: Dictionary, cartella: String) -> String:
	DirAccess.make_dir_recursive_absolute(cartella)
	var f := FileAccess.open(cartella.path_join("editor2d.json"), FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(testo_json(editor2d(tavolo)))
	f.close()
	return cartella.path_join("editor2d.json")
