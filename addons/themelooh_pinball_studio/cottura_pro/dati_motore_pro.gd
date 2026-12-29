# SPDX-License-Identifier: GPL-3.0-or-later
## MP8: dai pezzi di un tavolo VPX in formato pack (table.json, parts/, materials/, meshes/) ai dati del motore
## (`editor2d.json`: urti_tutti, fisica, tavolo, elementi, materiali), senza VUPIICS.
## Nessuna formula nuova: si chiamano le funzioni già esistenti di TraduciEditor e MotoreVPX (codice originale VUPIICS).
class_name DatiMotorePro
extends RefCounted

const P = preload("res://addons/themelooh_pinball_studio/motore_vpx/predefiniti_vpx.gd")

static var _tabella: Dictionary = {}

const TIPI_CON_PUNTI := ["ramp", "surface", "rubber", "trigger", "light", "flasher"]


static func _testo(v) -> String:
	if v == null:
		return ""
	return str(v)


static func _json(percorso: String):
	if not FileAccess.file_exists(percorso):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(percorso))


static var _pred: Dictionary = {}


## $type -> campi di un pezzo nuovo di VPX (dati/predefiniti_vpx.json).
static func _predefiniti() -> Dictionary:
	if _pred.is_empty():
		var j = _json("res://addons/themelooh_pinball_studio/dati/predefiniti_vpx.json")
		if j is Dictionary:
			_pred = (j as Dictionary).get("tipi", {})
	return _pred


## Lettura del pack: {tavola, parti (ordine di table.json "parts"), materiali, cartella, errore}.
static func leggi_pack(cartella: String) -> Dictionary:
	var pack := {"tavola": {}, "parti": [], "materiali": [], "cartella": cartella, "errore": ""}
	var tv = _json(cartella.path_join("table.json"))
	if not tv is Dictionary:
		pack["errore"] = "table.json mancante o non valido in " + cartella
		return pack
	pack["tavola"] = tv
	var elenco = (tv as Dictionary).get("parts", [])
	if elenco is Array:
		for voce in elenco:
			if not voce is String:
				continue
			var s := str(voce)
			var percorso := ""
			for c in [s, s + ".json", "parts/" + s, "parts/" + s + ".json"]:
				if FileAccess.file_exists(cartella.path_join(c)):
					percorso = cartella.path_join(c)
					break
			if percorso == "":
				continue
			var j = _json(percorso)
			if not j is Dictionary:
				continue
			var parte: Dictionary = (j as Dictionary).duplicate()
			if not parte.has("name"):
				parte["name"] = s.get_file().get_basename()
			# un campo che manca vale quanto in un pezzo nuovo di VPX
			parte.merge(_predefiniti().get(str(parte.get("$type", "")), {}))
			(pack["parti"] as Array).append(parte)
	var dir_mat := cartella.path_join("materials")
	var dir := DirAccess.open(dir_mat)
	if dir != null:
		var files := dir.get_files()
		files.sort()
		for f in files:
			if f.get_extension().to_lower() != "json":
				continue
			var j = _json(dir_mat.path_join(f))
			if not j is Dictionary:
				continue
			var m: Dictionary = (j as Dictionary).duplicate()
			m["nome"] = f.get_basename()
			(pack["materiali"] as Array).append(m)
	return pack


## Il Dictionary `t` che le funzioni di TraduciEditor vogliono.
static func tavolo_finto(pack: Dictionary) -> Dictionary:
	return {"tavola_fisica_vpx": pack.get("tavola", {}), "materiali_vpx": pack.get("materiali", [])}


## Quota (VPU) della superficie col nome dato nel punto (x, y): surface -> height_top; ramp -> altezza
## sulla curva, come Ramp::GetSurfaceHeight.
static func quota_superficie(pack: Dictionary, nome: String, x: float, y: float) -> float:
	if nome == "":
		return 0.0
	var n := nome.to_lower()
	var pezzo: Dictionary = {}
	for p in pack.get("parti", []):
		if not p is Dictionary:
			continue
		var tp := str(p.get("$type", ""))
		if tp != "surface" and tp != "ramp":
			continue
		if str(p.get("name", "")).to_lower() == n:
			pezzo = p
			break
	if pezzo.is_empty():
		return 0.0
	if str(pezzo.get("$type", "")) == "surface":
		return float(pezzo.get("height_top", 0.0))
	# la rampa: la funzione originale Ramp::GetSurfaceHeight (libreria dell'ambiente PRO), sulla curva vera
	if not ClassDB.class_exists("GeometriaVPX"):
		return float(pezzo.get("height_bottom", 0.0))
	var geo = ClassDB.instantiate("GeometriaVPX")
	geo.tavolo({"superfici": [pezzo]})
	return float(geo.altezza_superficie(str(pezzo.get("name", "")), x, y))


## Copia di _spazio_playfield di tools/confronta_forme_vupiics.gd, coi gruppi letti dal pack.
static func _spazio_playfield(pack: Dictionary, nome_gruppo: String) -> bool:
	var gruppi := {}
	for p in pack.get("parti", []):
		if p is Dictionary and str(p.get("$type", "")) == "partgroup":
			gruppi[str(p.get("name", ""))] = p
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


## Copia di _dati_primitive di tools/confronta_forme_vupiics.gd senza i dati della cottura: vertici della mesh da
## MeshPro.leggi (PackedFloat32Array x, y, z di seguito), materiali e piano di gioco dalle funzioni esistenti.
static func _dati_primitive(pack: Dictionary, nome: String, parte: Dictionary, profilo: String,
		materiali: Dictionary, piano: Dictionary) -> Dictionary:
	var pos: Dictionary = parte.get("position", {}) if parte.get("position", {}) is Dictionary else {}
	var dim: Dictionary = parte.get("size", {}) if parte.get("size", {}) is Dictionary else {}
	var use_mesh := bool(parte.get("use_mesh", false))
	var vertici := PackedFloat32Array()
	var indici := PackedInt32Array()
	if use_mesh:
		var m := MeshPro.leggi(str(pack.get("cartella", "")), parte)
		if m.has("vertici"):
			var vv: PackedVector3Array = m["vertici"]
			vertici.resize(vv.size() * 3)
			for i in vv.size():
				vertici[i * 3] = vv[i].x
				vertici[i * 3 + 1] = vv[i].y
				vertici[i * 3 + 2] = vv[i].z
		if m.has("indici"):
			indici = m["indici"]
	return {
		"nome": nome,
		"materiali": materiali,
		"physics_material": _testo(parte.get("physics_material", "")),
		"overwrite_physics": bool(parte.get("overwrite_physics", false)),
		"elasticita": float(parte.get("elasticity", 0.3)),
		"caduta_elasticita": float(parte.get("elasticity_falloff", 0.5)),
		"attrito": float(parte.get("friction", 0.3)),
		"dispersione_gradi": float(parte.get("scatter", 0.0)),
		"threshold": float(parte.get("threshold", 2.0)),
		"collidable": bool(parte.get("collidable", true)),
		"hit_event": bool(parte.get("hitEvent", false)),
		"toy": bool(parte.get("toy", false)),
		"draw_textures_inside": bool(parte.get("draw_textures_inside", false)),
		"playfield": _spazio_playfield(pack, _testo(parte.get("part_group", ""))),
		"profilo_109": profilo == "10.9",
		"sides": int(parte.get("sides", 4)),
		"use_mesh": use_mesh,
		"collision_reduction_factor": float(parte.get("collision_reduction_factor", 0.0)),
		"pos_x": float(pos.get("x", 0.0)),
		"pos_y": float(pos.get("y", 0.0)),
		"pos_z": float(pos.get("z", 0.0)),
		"size_x": float(dim.get("x", 100.0)),
		"size_y": float(dim.get("y", 100.0)),
		"size_z": float(dim.get("z", 100.0)),
		"rot1_x": float(parte.get("prim_rot1_x", 0.0)),
		"rot1_y": float(parte.get("prim_rot1_y", 0.0)),
		"rot1_z": float(parte.get("prim_rot1_z", 0.0)),
		"trans_x": float(parte.get("prim_trans_x", 0.0)),
		"trans_y": float(parte.get("prim_trans_y", 0.0)),
		"trans_z": float(parte.get("prim_trans_z", 0.0)),
		"rot2_x": float(parte.get("prim_rot2_x", 0.0)),
		"rot2_y": float(parte.get("prim_rot2_y", 0.0)),
		"rot2_z": float(parte.get("prim_rot2_z", 0.0)),
		"vertici": vertici,
		"indici": indici,
		"piano": {
			"attrito": float(piano.get("attrito", 0.025)),
			"elasticita": float(piano.get("elasticita", 0.2)),
			"caduta_elasticita": float(piano.get("caduta_elasticita", 0.0)),
			"dispersione_gradi": float(piano.get("dispersione_gradi", 0.0)),
		},
	}


static func _piano(t: Dictionary) -> Dictionary:
	if not ClassDB.class_exists("MotoreVPX"):
		return {}
	return MotoreVPX.fisica_tavolo(TraduciEditor.dati_fisica_tavolo(t)).get("piano", {})


## Forme d'urto (formato urti_tutti) di un pezzo del pack.
static func forme_pezzo(pack: Dictionary, t: Dictionary, p: Dictionary) -> Array:
	var tipo := str(p.get("$type", ""))
	var prof := TraduciEditor.profilo_109(t)
	var mat := TraduciEditor.materiali_motore(t)
	if tipo == "surface":
		return MotoreVPX.forme_muro(TraduciEditor._dati_muro(p, prof, mat))
	if tipo == "rubber":
		return MotoreVPX.forme_gomma(TraduciEditor._dati_gomma(p, prof, mat))
	if tipo == "ramp":
		return MotoreVPX.forme_rampa(TraduciEditor._dati_rampa(p, prof, mat))
	if tipo == "primitive":
		return MotoreVPX.forme_primitiva(_dati_primitive(pack, str(p.get("name", "")), p,
			"10.9" if prof else "10.8", mat, _piano(t)))
	if tipo == "hittarget":
		return TraduciEditor._urti_bersaglio(t, p)
	if not tipo in ["bumper", "flipper", "plunger", "kicker", "spinner", "gate", "trigger"]:
		return []
	var copia: Dictionary = p.duplicate()
	if tipo == "gate" and not copia.has("scatter"):
		copia["scatter"] = 0.0
	if tipo == "kicker":
		copia["scatter"] = 0.0
	if tipo == "spinner":
		copia["elasticity"] = 0.3
	if tipo == "trigger" and int(p.get("shape", P.SENSORE_TIPO)) != 2 \
			and int(p.get("shape", P.SENSORE_TIPO)) != 4 and ClassDB.class_exists("GeometriaVPX"):
		var geo = ClassDB.instantiate("GeometriaVPX")
		var cont: Dictionary = geo.call("contorno", p, 4.0)
		if _testo(cont.get("errore", "")) == "" and cont.get("contorno", null) is PackedVector2Array:
			var punti_cont: Array = []
			for v in cont["contorno"]:
				punti_cont.append({"center": {"x": v.x, "y": v.y}})
			copia["dragpoints"] = punti_cont
	if tipo == "kicker":
		var r := float(p.get("radius", 0.0))
		var ru := r
		if bool(p.get("legacy_mode", true)):
			ru = r * (0.75 if bool(p.get("fall_through", false)) else 0.6)
		copia["radius_urto"] = ru
	var c: Dictionary = p.get("center", {}) if p.get("center", {}) is Dictionary else {}
	var x := float(c.get("x", 0.0))
	var y := float(c.get("y", 0.0))
	var q := quota_superficie(pack, _testo(p.get("surface", "")), x, y)
	t["livelli"] = {1: {"altezza": q / TraduciEditor.VPU_PER_MM}}
	copia["livello"] = 1
	if tipo == "bumper":
		return [TraduciEditor._urto_bumper(t, copia)]
	if tipo == "flipper":
		return [TraduciEditor._urto_paletta(t, copia)]
	if tipo == "plunger":
		return [TraduciEditor._urto_molla(t, copia)]
	if tipo == "kicker":
		return [TraduciEditor._urti_kicker(t, copia)]
	if tipo == "spinner":
		return TraduciEditor._urti_spinner(t, copia)
	if tipo == "gate":
		# la lamina (prima forma) ha i valori fissi dell'urto: quelli del pezzo li legge il movimento dalle proprietà
		var fg := TraduciEditor._urti_gate(t, copia)
		fg[0]["elasticita"] = 0.3
		fg[0]["attrito"] = 0.3
		fg[0]["dispersione_gradi"] = 0.0
		return fg
	return TraduciEditor._urti_sensore(t, copia)


## Le voci di fisica.fionde (come TraduciEditor._fisica_fionde ma forza e soglia dai pezzi del pack).
static func _fisica_fionde(pack: Dictionary, urti: Array) -> Array:
	var per_nome := {}
	for p in pack.get("parti", []):
		if p is Dictionary:
			per_nome[str(p.get("name", ""))] = [float(p.get("slingshot_force", P.MURO_SLINGSHOT_FORCE)),
				float(p.get("slingshot_threshold", P.MURO_SLINGSHOT_THRESHOLD))]
	var out: Array = []
	for u in urti:
		if not u is Dictionary or str(u.get("tipo", "")) != "fionda":
			continue
		var nome := str(u.get("parte", ""))
		var v = per_nome.get(nome, [P.MURO_SLINGSHOT_FORCE, P.MURO_SLINGSHOT_THRESHOLD])
		out.append({"parte": nome, "p": u.get("p", []), "forza": float(v[0]),
			"soglia": float(u.get("soglia", P.MURO_THRESHOLD)), "soglia_fionda": float(v[1])})
	return out


## Tabella delle proprietà dei pezzi (dati/proprieta_vpx.json, chiave "tipi"): $type -> {nome, proprieta}.
static func _tab_proprieta() -> Dictionary:
	if _tabella.is_empty():
		var j = _json("res://addons/themelooh_pinball_studio/dati/proprieta_vpx.json")
		if j is Dictionary and (j as Dictionary).get("tipi", null) is Dictionary:
			_tabella = (j as Dictionary)["tipi"]
	return _tabella


## Valore di un campo del pezzo: "campo" oppure "dentro.campo"; null se assente.
static func _valore_campo(p: Dictionary, percorso: String):
	var cur = p
	for k in percorso.split("."):
		if not cur is Dictionary or not (cur as Dictionary).has(k):
			return null
		cur = (cur as Dictionary)[k]
	return cur


static func _numero(v) -> float:
	if v is bool:
		return 1.0 if v else 0.0
	return float(v)


## Proprietà del pezzo coi nomi delle proprietà di script di VUPIICS, dalle regole di proprieta_vpx.json.
static func proprieta(p: Dictionary) -> Dictionary:
	var pr: Dictionary = {"Name": _testo(p.get("name", ""))}
	var tipi := _tab_proprieta()
	var tipo := _testo(p.get("$type", ""))
	if not tipi.has(tipo):
		return pr
	var regole: Dictionary = (tipi[tipo] as Dictionary).get("proprieta", {})
	for nome in regole:
		var r = regole[nome]
		if r is String:
			var v = _valore_campo(p, str(r))
			if v == null:
				continue
			pr[nome] = v
			continue
		if not r is Dictionary:
			continue
		var reg: Dictionary = r
		if reg.has("valore"):
			pr[nome] = reg["valore"]
		elif reg.has("differenza"):
			var ab: Array = reg["differenza"]
			if ab.size() < 2:
				continue
			var va = _valore_campo(p, str(ab[0]))
			var vb = _valore_campo(p, str(ab[1]))
			if va == null or vb == null:
				continue
			pr[nome] = _numero(va) - _numero(vb)
		elif reg.has("centro"):
			var asse := str(reg["centro"])
			var minimo := 1e30
			var massimo := -1e30
			var trovato := false
			for q in p.get("dragpoints", []):
				if not q is Dictionary:
					continue
				var cc = (q as Dictionary).get("center", null)
				if not cc is Dictionary or not (cc as Dictionary).has(asse):
					continue
				var val := float((cc as Dictionary)[asse])
				minimo = minf(minimo, val)
				massimo = maxf(massimo, val)
				trovato = true
			if trovato:
				pr[nome] = (minimo + massimo) * 0.5
		elif reg.has("campo"):
			var x = _valore_campo(p, str(reg["campo"]))
			if x == null:
				continue
			if reg.has("nomi"):
				var nomi: Array = reg["nomi"]
				var idx := int(_numero(x))
				if idx < 0 or idx >= nomi.size():
					continue
				pr[nome] = nomi[idx]
			elif reg.has("non_zero"):
				pr[nome] = _numero(x) != 0.0
			elif reg.has("uguale"):
				pr[nome] = _numero(x) == _numero(reg["uguale"])
			elif reg.has("fattore"):
				var w := _numero(x) * float(reg["fattore"])
				if bool(reg.get("intero", false)):
					pr[nome] = int(w + 0.5)
				else:
					pr[nome] = w
	return pr


## Elementi del tavolo nel formato di TraduciEditor.dati_motore: proprietà, punti a curva, dati del flipper.
static func elementi(pack: Dictionary) -> Array:
	var tipi := _tab_proprieta()
	var out: Array = []
	for p in pack.get("parti", []):
		if not p is Dictionary:
			continue
		var pezzo: Dictionary = p
		var tp := _testo(pezzo.get("$type", ""))
		var nome := _testo(pezzo.get("name", ""))
		var tipo_nome := "altro"
		if tipi.has(tp):
			tipo_nome = _testo((tipi[tp] as Dictionary).get("nome", "altro"))
		var voce: Dictionary = {"nome": nome, "tipo": tipo_nome, "proprieta": proprieta(pezzo)}
		if tp in TIPI_CON_PUNTI:
			var punti: Array = []
			for q in pezzo.get("dragpoints", []):
				if not q is Dictionary:
					continue
				var cc = (q as Dictionary).get("center", {})
				var cx := 0.0
				var cy := 0.0
				if cc is Dictionary:
					cx = float((cc as Dictionary).get("x", 0.0))
					cy = float((cc as Dictionary).get("y", 0.0))
				var punto: Dictionary = {"p": [cx, cy, float((q as Dictionary).get("position_z", 0.0)), 0.0]}
				if bool((q as Dictionary).get("smooth", false)):
					punto["liscio"] = true
				if bool((q as Dictionary).get("slingshot", false)):
					punto["fionda"] = true
				punti.append(punto)
			voce["punti"] = punti
		if tp == "flipper":
			voce["interno"] = {
				"lunghezza_min_max": [float(pezzo.get("flipper_radius_min", 0.0)),
					float(pezzo.get("flipper_radius_max", 0.0))],
				"fisica_propria": pezzo.get("override_physics", 0),
			}
		out.append(voce)
	return out


## Vero se il pack ha un piano proprio: un modello chiamato playfield_mesh (come in VUPIICS,
## player.cpp) che sia collidable e non toy. Con un piano solo da vedere il pavimento
## infinito resta, se no la pallina cadrebbe nel vuoto.
static func ha_piano_proprio(parti: Array, cartella := "") -> bool:
	for p in parti:
		if not p is Dictionary:
			continue
		if str(p.get("$type", "")) != "primitive":
			continue
		if str(p.get("name", "")).to_lower() != "playfield_mesh":
			continue
		if bool(p.get("collidable", true)) and not bool(p.get("toy", false)):
			# D41: col modello dichiarato ma senza file (pack alleggerito) non c'è nessun pavimento vero
			if bool(p.get("use_mesh", false)):
				var m := MeshPro.leggi(cartella, p)
				if not m.has("indici") or (m["indici"] as PackedInt32Array).is_empty():
					push_warning("playfield_mesh: modello mancante, uso il pavimento infinito")
					continue
			return true
	return false


## Dati del motore nel formato di TraduciEditor.dati_motore, costruiti dai pezzi del pack.
static func costruisci(pack: Dictionary) -> Dictionary:
	var t := tavolo_finto(pack)
	var tp := TraduciEditor.tavola_fisica_vpx(t)
	var parti: Array = pack.get("parti", [])
	var urti: Array = []
	for p in parti:
		if p is Dictionary:
			urti.append_array(forme_pezzo(pack, t, p))
	var fis: Dictionary = {}
	if ClassDB.class_exists("MotoreVPX"):
		fis = MotoreVPX.fisica_tavolo(TraduciEditor.dati_fisica_tavolo(t))
	fis["difficolta"] = float(tp["difficulty"])
	fis["profilo_fisico"] = "10.9" if int(tp["physic_profile"]) == 1 else "10.8"
	if not fis.has("dispersione_dura_gradi"):
		fis["dispersione_dura_gradi"] = float(tp["default_scatter"])
	fis["piano_implicito"] = not ha_piano_proprio(parti, str(pack.get("cartella", "")))
	var tavola: Dictionary = pack.get("tavola", {})
	fis["vetro"] = [float(tavola.get("glass_top_height", 0.0)), float(tavola.get("glass_bottom_height", 0.0))]
	fis["nudge_time"] = float(tp["nudge_time"])
	fis["physics_max_loops"] = int(tp["physics_max_loops"])
	fis["override_physics_flipper"] = bool(tp["override_physics_flipper"])
	fis["palette"] = []
	fis["bumper"] = []
	fis["molle"] = []
	for p in parti:
		if not p is Dictionary:
			continue
		var tipo := str(p.get("$type", ""))
		if tipo == "flipper":
			(fis["palette"] as Array).append(TraduciEditor._fisica_paletta(p))
		elif tipo == "bumper":
			(fis["bumper"] as Array).append(TraduciEditor._fisica_bumper(p))
		elif tipo == "plunger":
			(fis["molle"] as Array).append(TraduciEditor._fisica_molla(p))
	fis["fionde"] = _fisica_fionde(pack, urti)
	fis["unita"] = {"lunghezza": "VPU", "tempo": "VPT=10ms", "vpu_per_mm": TraduciEditor.VPU_PER_MM}
	fis["gravita_terra"] = TraduciEditor.GRAVITA_TERRA
	var bordi := [float(tavola.get("left", 0.0)), float(tavola.get("top", 0.0)),
		float(tavola.get("right", 0.0)), float(tavola.get("bottom", 0.0))]
	var tavo: Dictionary = tavola.duplicate() if tavola is Dictionary else {}
	tavo["$type"] = "table"
	return {
		"formato_editor": 3,
		"pallina": {"raggio": TraduciEditor.PALLINA_RAGGIO, "massa": TraduciEditor.PALLINA_MASSA},
		"fisica": fis,
		"tavolo": {"bordi": bordi, "proprieta": proprieta(tavo)},
		"ordine_urti": "costruzione",
		"urti_tutti": urti,
		"elementi": elementi(pack),
		"materiali": TraduciEditor.materiali_dati(t),
	}
