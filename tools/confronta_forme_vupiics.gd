# SPDX-License-Identifier: GPL-3.0-or-later
## CONFRONTO DELLE FORME D'URTO DEI MURI (Surface), DELLE RAMPE E DELLE GOMME CHIESTE AL MOTORE CON LA COTTURA DI VUPIICS.
## Per ogni pezzo di tipo «surface» in <cottura>/tavolo/parts/ chiama MotoreVPX.forme_muro (che usa il codice
## ORIGINALE di VUPIICS: Surface::PhysicSetup + DragPointCurve::GetRgVertex) e confronta le forme ottenute con le
## voci di <cottura>/editor2d.json → urti_tutti che hanno quel «parte».
## Poi fa lo stesso per ogni pezzo di tipo «ramp» con MotoreVPX.forme_rampa (codice ORIGINALE di VUPIICS:
## Ramp::PhysicSetup + Ramp::GetRampVertex, con il profilo fisico del tavolo scritto in editor2d.json → fisica).
## Infine per ogni pezzo di tipo «rubber» con MotoreVPX.forme_gomma (codice ORIGINALE di VUPIICS:
## Rubber::PhysicSetup + Rubber::GenerateMesh + Rubber::UpdateRubber, con lo stesso profilo fisico).
## Nessun nome di tavolo o di pezzo qui dentro: vale per qualunque cartella di cottura.
## Uso: godot --headless --path . res://tools/confronta_forme_vupiics.tscn -- --cottura=CARTELLA
## Legge soltanto: non scrive niente.
extends Node

const EPS_COORD := 1e-3   # VPU: scarto massimo ammesso sulle coordinate
const EPS_CAMPI := 1e-4   # tolleranza sui numeri non di posizione (materiale, soglia, dispersione)
const COORD_KEYS := ["p", "box", "normale"]
const CAMPI_NUMERICI := ["elasticita", "caduta_elasticita", "attrito", "dispersione_gradi", "soglia"]
const CAMPI_TESTO := ["parte", "tipo", "ruolo"]
const CAMPI_BOOL := ["attivo", "eventi"]

var materiali: Dictionary = {}
var gruppi: Dictionary = {}


func _ready() -> void:
	await get_tree().process_frame
	var cartella := Parametri.arg("cottura")
	if cartella == "":
		print("CONFRONTO FORME MURI: manca l'argomento --cottura=CARTELLA")
		get_tree().quit(2)
		return
	if not ClassDB.class_exists("MotoreVPX"):
		print("CONFRONTO FORME MURI: la classe nativa MotoreVPX non e' caricata")
		get_tree().quit(3)
		return
	var ed = _json(cartella.path_join("editor2d.json"))
	if not ed is Dictionary or not ed.has("urti_tutti"):
		print("CONFRONTO FORME MURI: editor2d.json non leggibile o senza urti_tutti: %s" % cartella)
		get_tree().quit(2)
		return
	# voci di urti_tutti raggruppate per pezzo
	var attesi_per_parte := {}
	for u in ed["urti_tutti"]:
		if not u is Dictionary:
			continue
		var p := _testo(u.get("parte", ""))
		if not attesi_per_parte.has(p):
			attesi_per_parte[p] = []
		attesi_per_parte[p].append(u)
	# materiali del tavolo (nome = nome del file)
	_carica_cartella_json(cartella.path_join("tavolo/materials"), "material", func(nome: String, j: Dictionary) -> void:
		materiali[nome] = {
			"elasticita": float(j.get("elasticity", 0.0)),
			"caduta_elasticita": float(j.get("elasticity_falloff", 0.0)),
			"attrito": float(j.get("friction", 0.0)),
			"dispersione_gradi": float(j.get("scatter_angle", 0.0)),
		})
	# pezzi e gruppi (partgroup) del tavolo
	var pezzi := {}
	_carica_cartella_json(cartella.path_join("tavolo/parts"), "", func(nome: String, j: Dictionary) -> void:
		if str(j.get("$type", "")) == "partgroup":
			gruppi[nome] = j
		else:
			pezzi[nome] = j)
	var nomi_muri: Array = []
	for nome in pezzi:
		if str((pezzi[nome] as Dictionary).get("$type", "")) == "surface":
			nomi_muri.append(nome)
	nomi_muri.sort()
	var uguali := 0
	var diversi := 0
	for nome in nomi_muri:
		var parte: Dictionary = pezzi[nome]
		var dati := _dati_muro(nome, parte)
		var generate: Array = MotoreVPX.forme_muro(dati)
		var attese: Array = attesi_per_parte.get(nome, [])
		var esito := _confronta_pezzo(attese, generate)
		if esito["campi"].is_empty() and esito["scarto"] <= EPS_COORD and esito["attese"] == esito["generate"]:
			uguali += 1
		else:
			diversi += 1
		print("%s: attese %d, generate %d, scarto massimo %.6f, campi diversi: %s" % [
			nome, esito["attese"], esito["generate"], esito["scarto"],
			"nessuno" if esito["campi"].is_empty() else ", ".join(esito["campi"])])
		for d in esito["dettagli"]:
			print("    ", d)
	print("==== FORME MURI: %d pezzi uguali, %d diversi ====" % [uguali, diversi])
	# --- rampe (VPX «Ramp»): stesse forme d'urto, chieste a MotoreVPX.forme_rampa (codice ORIGINALE di VUPIICS:
	# Ramp::PhysicSetup + Ramp::GetRampVertex) e confrontate con le voci di urti_tutti di quel pezzo ---
	var fisica: Dictionary = ed.get("fisica", {}) if ed.get("fisica", {}) is Dictionary else {}
	var profilo := _testo(fisica.get("profilo_fisico", "10.8"))
	var nomi_rampe: Array = []
	for nome in pezzi:
		if str((pezzi[nome] as Dictionary).get("$type", "")) == "ramp":
			nomi_rampe.append(nome)
	nomi_rampe.sort()
	var uguali_r := 0
	var diversi_r := 0
	for nome in nomi_rampe:
		var parte: Dictionary = pezzi[nome]
		var dati := _dati_rampa(nome, parte, profilo)
		var generate: Array = MotoreVPX.forme_rampa(dati)
		var attese: Array = attesi_per_parte.get(nome, [])
		var esito := _confronta_pezzo(attese, generate)
		if esito["campi"].is_empty() and esito["scarto"] <= EPS_COORD and esito["attese"] == esito["generate"]:
			uguali_r += 1
		else:
			diversi_r += 1
		print("%s: attese %d, generate %d, scarto massimo %.6f, campi diversi: %s" % [
			nome, esito["attese"], esito["generate"], esito["scarto"],
			"nessuno" if esito["campi"].is_empty() else ", ".join(esito["campi"])])
		for d in esito["dettagli"]:
			print("    ", d)
	print("==== FORME RAMPE: %d pezzi uguali, %d diversi ====" % [uguali_r, diversi_r])
	# --- gomme (VPX «Rubber»): stesse forme d'urto, chieste a MotoreVPX.forme_gomma (codice ORIGINALE di VUPIICS:
	# Rubber::PhysicSetup + Rubber::GenerateMesh + Rubber::UpdateRubber) e confrontate con le voci di urti_tutti ---
	var nomi_gomme: Array = []
	for nome in pezzi:
		if str((pezzi[nome] as Dictionary).get("$type", "")) == "rubber":
			nomi_gomme.append(nome)
	nomi_gomme.sort()
	var uguali_g := 0
	var diversi_g := 0
	for nome in nomi_gomme:
		var parte: Dictionary = pezzi[nome]
		var dati := _dati_gomma(nome, parte, profilo)
		var generate: Array = MotoreVPX.forme_gomma(dati)
		var attese: Array = attesi_per_parte.get(nome, [])
		var esito := _confronta_pezzo(attese, generate)
		if esito["campi"].is_empty() and esito["scarto"] <= EPS_COORD and esito["attese"] == esito["generate"]:
			uguali_g += 1
		else:
			diversi_g += 1
		print("%s: attese %d, generate %d, scarto massimo %.6f, campi diversi: %s" % [
			nome, esito["attese"], esito["generate"], esito["scarto"],
			"nessuno" if esito["campi"].is_empty() else ", ".join(esito["campi"])])
		for d in esito["dettagli"]:
			print("    ", d)
	print("==== FORME GOMME: %d pezzi uguali, %d diversi ====" % [uguali_g, diversi_g])
	get_tree().quit(0 if diversi == 0 and diversi_r == 0 and diversi_g == 0 else 1)


func _testo(v) -> String:
	if v == null:
		return ""
	return str(v)


func _json(percorso: String):
	if not FileAccess.file_exists(percorso):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(percorso))


func _carica_cartella_json(cartella: String, tipo_atteso: String, ricevi: Callable) -> void:
	var d := DirAccess.open(cartella)
	if d == null:
		return
	var files := d.get_files()
	files.sort()
	for f in files:
		if f.get_extension().to_lower() != "json":
			continue
		var j = _json(cartella.path_join(f))
		if not j is Dictionary:
			continue
		if tipo_atteso != "" and str(j.get("$type", "")) != tipo_atteso:
			continue
		ricevi.call(f.get_basename(), j)


## spazio di riferimento del pezzo: vero se è il piano di gioco (i muri in altri spazi non generano urti in gioco)
func _spazio_playfield(nome_gruppo: String) -> bool:
	var visto := {}
	var g := nome_gruppo
	while g != "" and not visto.has(g):
		visto[g] = true
		if not gruppi.has(g):
			break
		var gp: Dictionary = gruppi[g]
		var sr := int(gp.get("space_reference", 0))
		if sr == 1:
			return true
		if sr == 2:
			return false
		g = _testo(gp.get("part_group", null))
	return true


func _dati_muro(nome: String, parte: Dictionary) -> Dictionary:
	var punti: Array = []
	for p in parte.get("dragpoints", []):
		if not p is Dictionary:
			continue
		var c = p.get("center", {})
		var cx: float = float(c.get("x", 0.0)) if c is Dictionary else 0.0
		var cy: float = float(c.get("y", 0.0)) if c is Dictionary else 0.0
		punti.append({
			"x": cx,
			"y": cy,
			"z": float(p.get("position_z", 0.0)),
			"liscio": bool(p.get("smooth", false)),
			"fionda": bool(p.get("slingshot", false)),
		})
	return {
		"nome": nome,
		"dragpoints": punti,
		"materiali": materiali,
		"physics_material": _testo(parte.get("physics_material", "")),
		"overwrite_physics": bool(parte.get("overwrite_physics", false)),
		"elasticita": float(parte.get("elasticity", 0.3)),
		"caduta_elasticita": float(parte.get("elasticity_falloff", 0.0)),
		"attrito": float(parte.get("friction", 0.1)),
		"dispersione_gradi": float(parte.get("scatter", 0.0)),
		"threshold": float(parte.get("threshold", 2.0)),
		"slingshot_force": float(parte.get("slingshot_force", 80.0)),
		"slingshot_threshold": float(parte.get("slingshot_threshold", 0.0)),
		"height_bottom": float(parte.get("height_bottom", 0.0)),
		"height_top": float(parte.get("height_top", 50.0)),
		"is_bottom_solid": bool(parte.get("is_bottom_solid", false)),
		"collidable": bool(parte.get("collidable", true)),
		"hit_event": bool(parte.get("hitEvent", false)),
		"droppable": bool(parte.get("droppable", false)),
		"playfield": _spazio_playfield(_testo(parte.get("part_group", ""))),
	}


func _dati_rampa(nome: String, parte: Dictionary, profilo: String) -> Dictionary:
	var punti: Array = []
	for p in parte.get("dragpoints", []):
		if not p is Dictionary:
			continue
		var c = p.get("center", {})
		var cx: float = float(c.get("x", 0.0)) if c is Dictionary else 0.0
		var cy: float = float(c.get("y", 0.0)) if c is Dictionary else 0.0
		punti.append({
			"x": cx,
			"y": cy,
			"z": float(p.get("position_z", 0.0)),
			"liscio": bool(p.get("smooth", false)),
		})
	return {
		"nome": nome,
		"dragpoints": punti,
		"materiali": materiali,
		"material": _testo(parte.get("material", "")),
		"physics_material": _testo(parte.get("physics_material", "")),
		"overwrite_physics": bool(parte.get("overwrite_physics", false)),
		"elasticita": float(parte.get("elasticity", 0.3)),
		"attrito": float(parte.get("friction", 0.3)),
		"dispersione_gradi": float(parte.get("scatter", 0.0)),
		"threshold": float(parte.get("threshold", 2.0)),
		"height_bottom": float(parte.get("height_bottom", 0.0)),
		"height_top": float(parte.get("height_top", 50.0)),
		"width_bottom": float(parte.get("width_bottom", 75.0)),
		"width_top": float(parte.get("width_top", 60.0)),
		"type": int(parte.get("type", 0)),
		"left_wall_height": float(parte.get("left_wall_height", 62.0)),
		"right_wall_height": float(parte.get("right_wall_height", 62.0)),
		"wire_diameter": float(parte.get("radius", 6.0)), # VPX: il diametro del filo si chiama «radius» nei dati
		"wire_distance_x": float(parte.get("wire_distance_x", 38.0)),
		"wire_distance_y": float(parte.get("wire_distance_y", 88.0)),
		"collidable": bool(parte.get("collidable", true)),
		"hit_event": bool(parte.get("hitEvent", false)),
		"playfield": _spazio_playfield(_testo(parte.get("part_group", ""))),
		"profilo_109": profilo == "10.9",
	}


## i valori del pezzo «rubber» come li legge la fisica di VUPX (VUPIICS parts/rubber.h: RubberData); i predefiniti
## sono quelli della gomma nuova di VPX (Settings::GetDefaultPropsRubber_*)
func _dati_gomma(nome: String, parte: Dictionary, profilo: String) -> Dictionary:
	var punti: Array = []
	for p in parte.get("dragpoints", []):
		if not p is Dictionary:
			continue
		var c = p.get("center", {})
		var cx: float = float(c.get("x", 0.0)) if c is Dictionary else 0.0
		var cy: float = float(c.get("y", 0.0)) if c is Dictionary else 0.0
		punti.append({
			"x": cx,
			"y": cy,
			"z": float(p.get("position_z", 0.0)),
			"liscio": bool(p.get("smooth", false)),
		})
	return {
		"nome": nome,
		"dragpoints": punti,
		"materiali": materiali,
		"material": _testo(parte.get("material", "")),
		"physics_material": _testo(parte.get("physics_material", "")),
		"overwrite_physics": bool(parte.get("overwrite_physics", false)),
		"elasticita": float(parte.get("elasticity", 0.8)),
		"caduta_elasticita": float(parte.get("elasticity_falloff", 0.3)),
		"attrito": float(parte.get("friction", 0.6)),
		"dispersione_gradi": float(parte.get("scatter", 5.0)),
		"height": float(parte.get("height_top", 25.0)), # VPX: l'altezza del pezzo (display), in tabella «height_top»
		"hit_height": float(parte.get("hit_height", 25.0)), # VPX: l'altezza a cui nascono le forme d'urto
		"thickness": int(parte.get("thickness", 8)),
		"rot_x": float(parte.get("rot_x", 0.0)),
		"rot_y": float(parte.get("rot_y", 0.0)),
		"rot_z": float(parte.get("rot_z", 0.0)),
		"static_rendering": bool(parte.get("static_rendering", true)),
		"collidable": bool(parte.get("collidable", true)),
		"hit_event": bool(parte.get("hitEvent", false)),
		"playfield": _spazio_playfield(_testo(parte.get("part_group", ""))),
		"profilo_109": profilo == "10.9",
	}


## confronto tollerante di due numeri/strutture numeriche: 0 se coincidono a meno di EPS_COORD
func _cmp_num(a, b) -> int:
	if a is Array and b is Array:
		var n: int = mini(a.size(), b.size())
		for i in n:
			var c := _cmp_num(a[i], b[i])
			if c != 0:
				return c
		if a.size() < b.size():
			return -1
		if a.size() > b.size():
			return 1
		return 0
	if (a == null) != (b == null):
		return -1 if a == null else 1
	if a == null:
		return 0
	if a is Array or b is Array:
		return -1 if not a is Array else 1
	var x := float(a)
	var y := float(b)
	if x < y - EPS_COORD:
		return -1
	if x > y + EPS_COORD:
		return 1
	return 0


## ordine delle forme: tipo, ruolo, poi geometria tollerante (cosi' due letture a 1e-4 restano appaiate)
func _cmp_forma(x: Dictionary, y: Dictionary) -> int:
	for k in ["tipo", "ruolo"]:
		var sx := _testo(x.get(k, ""))
		var sy := _testo(y.get(k, ""))
		if sx < sy:
			return -1
		if sx > sy:
			return 1
	for k in COORD_KEYS:
		var h := _cmp_num(x.get(k, null), y.get(k, null))
		if h != 0:
			return h
	return 0


func _confronta_pezzo(attese: Array, generate: Array) -> Dictionary:
	var a: Array = attese.duplicate()
	var g: Array = generate.duplicate()
	a.sort_custom(func(x, y): return _cmp_forma(x, y) < 0)
	g.sort_custom(func(x, y): return _cmp_forma(x, y) < 0)
	var esito := {"attese": a.size(), "generate": g.size(), "scarto": 0.0, "campi": [], "dettagli": []}
	var n: int = mini(a.size(), g.size())
	var campi_visti := {}
	for i in n:
		var differenze: Array = []
		_confronta_forma(a[i], g[i], differenze)
		if differenze.is_empty():
			continue
		for c in differenze:
			campi_visti[c] = true
		if esito["dettagli"].size() < 3:
			esito["dettagli"].append("forma %d: %s | atteso %s | generato %s" % [
				i, "; ".join(differenze), _riassunto(a[i]), _riassunto(g[i])])
	if a.size() != g.size():
		campi_visti["numero forme"] = true
	# scarto massimo su tutte le coppie
	for i in n:
		var sc: Array = [0.0]
		_scarto_coord(a[i], g[i], sc)
		esito["scarto"] = maxf(esito["scarto"], sc[0])
	# campi diversi raccolti per nome
	esito["campi"] = campi_visti.keys()
	esito["campi"].sort()
	return esito


func _riassunto(f: Dictionary) -> String:
	return "%s p=%s box=%s el=%s at=%s ev=%s" % [_testo(f.get("tipo", "")), str(f.get("p", "-")), str(f.get("box", "-")),
		str(f.get("elasticita", "-")), str(f.get("attivo", "-")), str(f.get("eventi", "-"))]


func _scarto_coord(a, b, maxdiff: Array) -> void:
	if a is Array and b is Array:
		if a.size() != b.size():
			return
		for i in a.size():
			_scarto_coord(a[i], b[i], maxdiff)
		return
	if a is Dictionary and b is Dictionary:
		for k in COORD_KEYS:
			if a.has(k) and b.has(k):
				_scarto_coord(a[k], b[k], maxdiff)
		return
	if a is Array or b is Array or a is Dictionary or b is Dictionary:
		return
	if a == null or b == null or a is String or a is bool or b is String or b is bool:
		return
	maxdiff[0] = maxf(maxdiff[0], absf(float(a) - float(b)))


func _confronta_forma(a: Dictionary, b: Dictionary, differenze: Array) -> void:
	var chiavi := {}
	for k in a.keys():
		chiavi[k] = true
	for k in b.keys():
		chiavi[k] = true
	var elenco := chiavi.keys()
	elenco.sort()
	for k in elenco:
		if not a.has(k) or not b.has(k):
			differenze.append("campo %s %s" % [k, "manca nel generato" if a.has(k) else "in piu' nel generato"])
			continue
		var va = a[k]
		var vb = b[k]
		if k in COORD_KEYS:
			var d := _confronta_numeri(va, vb, EPS_COORD, k)
			if d != "":
				differenze.append(d)
		elif k in CAMPI_TESTO:
			if _testo(va) != _testo(vb):
				differenze.append("%s: %s != %s" % [k, str(va), str(vb)])
		elif k in CAMPI_BOOL:
			if bool(va) != bool(vb):
				differenze.append("%s: %s != %s" % [k, str(va), str(vb)])
		elif k in CAMPI_NUMERICI:
			if absf(float(va) - float(vb)) > EPS_CAMPI:
				differenze.append("%s: %.6f != %.6f" % [k, float(va), float(vb)])
		else:
			if str(va) != str(vb):
				differenze.append("%s: %s != %s" % [k, str(va), str(vb)])


func _confronta_numeri(va, vb, eps: float, nome: String) -> String:
	if va is Array and vb is Array:
		if va.size() != vb.size():
			return "%s: lunghezza %d != %d" % [nome, va.size(), vb.size()]
		for i in va.size():
			var d := _confronta_numeri(va[i], vb[i], eps, "%s[%d]" % [nome, i])
			if d != "":
				return d
		return ""
	if va == null or vb == null or va is Array or vb is Array or va is String or vb is String or va is bool or vb is bool:
		return "" if str(va) == str(vb) else "%s: %s != %s" % [nome, str(va), str(vb)]
	if absf(float(va) - float(vb)) > eps:
		return "%s: %.6f != %.6f (%.6f)" % [nome, float(va), float(vb), absf(float(va) - float(vb))]
	return ""
