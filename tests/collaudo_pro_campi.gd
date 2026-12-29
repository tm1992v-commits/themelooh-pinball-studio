# SPDX-License-Identifier: GPL-3.0-or-later
## Collaudo CP3: ogni campo delle proprieta' scritto dal pannello vero, annullato, ripetuto,
## rimostrato, salvato e riaperto. Una riga RIGA|B| per operazione.
extends Node

const Amb := preload("res://addons/themelooh_pinball_studio/editor_pro/ambiente_pro.gd")
const CAMPI := "res://addons/themelooh_pinball_studio/dati/campi_vpx.json"
const ESCLUSI := ["name", "dragpoints", "$type"]
const TOL := 0.0001

var amb = null
var superati := 0
var falliti := 0
var note := 0


func _ready() -> void:
	amb = Amb.new()
	add_child(amb)
	amb.size = Vector2(1280, 720)
	await _attendi(3)
	await _corpo()
	print("==== COLLAUDO CAMPI: %d SUPERATI, %d FALLITI, %d NOTE ====" % [superati, falliti, note])
	get_tree().quit(0)


# ------------------------------------------------------------------ utilita'
func _attendi(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame


func _riga(tipo: String, campo: String, op: String, esito: String, atteso: String, ottenuto: String) -> void:
	match esito:
		"SUPERATO":
			superati += 1
		"FALLITO":
			falliti += 1
		"NOTA":
			note += 1
	print("RIGA|B|", tipo, "|", campo, ".", op, "|", esito, "|", atteso, "|", ottenuto.substr(0, 120))


func _stato(nome: String) -> Dictionary:
	if nome == "":
		if amb.documento.tavola is Dictionary:
			return (amb.documento.tavola as Dictionary).duplicate(true)
		return {}
	if (amb.documento.pezzi as Dictionary).has(nome):
		return (amb.documento.pezzi[nome] as Dictionary).duplicate(true)
	return {}


func _valore(nome: String, campo: String):
	if nome == "":
		return (amb.documento.tavola as Dictionary).get(campo, null)
	var pz: Dictionary = (amb.documento.pezzi as Dictionary).get(nome, {})
	return pz.get(campo, null)


func _svuota(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if d.current_is_dir():
			_svuota(path.path_join(f))
		else:
			d.remove(f)
		f = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


func _bgr(c: Color) -> int:
	return (int(roundf(c.b * 255.0)) << 16) | (int(roundf(c.g * 255.0)) << 8) | int(roundf(c.r * 255.0))


func _menu_di(c) -> OptionButton:
	if c is OptionButton:
		return c as OptionButton
	if c is Node:
		for n in (c as Node).find_children("*", "OptionButton", true, false):
			return n as OptionButton
	return null


func _spins_di(c) -> Array:
	var out: Array = []
	if c is SpinBox:
		out.append({"comp": "", "spin": c})
		return out
	if c is Node:
		for n in (c as Node).find_children("*", "SpinBox", true, false):
			var sb := n as SpinBox
			var comp := ""
			var par := sb.get_parent()
			if par != null:
				for l in par.find_children("*", "Label", true, false):
					var tt := (l as Label).tooltip_text
					var dot := tt.rfind(".")
					if dot >= 0:
						comp = tt.substr(dot + 1)
			out.append({"comp": comp, "spin": sb})
	return out


# ------------------------------------------------------------------ confronti
func _diff(a, b, tol: float) -> String:
	if a == null and b == null:
		return ""
	if a == null or b == null:
		return "%s != %s" % [str(a), str(b)]
	if a is Dictionary and b is Dictionary:
		for k in a:
			if not b.has(k):
				return "%s mancante in B" % str(k)
			var d := _diff(a[k], b[k], tol)
			if d != "":
				return "%s.%s" % [str(k), d]
		for k in b:
			if not a.has(k):
				return "%s in piu' in B" % str(k)
		return ""
	if a is Array and b is Array:
		if a.size() != b.size():
			return "lunghezza %d != %d" % [a.size(), b.size()]
		for i in a.size():
			var d2 := _diff(a[i], b[i], tol)
			if d2 != "":
				return "[%d].%s" % [i, d2]
		return ""
	if a is bool or b is bool:
		return "" if a == b else "%s != %s" % [str(a), str(b)]
	if (a is int or a is float) and (b is int or b is float):
		if absf(float(a) - float(b)) <= tol:
			return ""
		return "%s != %s" % [str(a), str(b)]
	if a is Vector2 and b is Vector2:
		if (a as Vector2).distance_to(b as Vector2) <= tol:
			return ""
		return "%s != %s" % [str(a), str(b)]
	if a == b:
		return ""
	return "%s != %s" % [str(a), str(b)]


func _diff_colore(a: int, b: int) -> String:
	for i in 3:
		var ca := (a >> (8 * i)) & 255
		var cb := (b >> (8 * i)) & 255
		if absi(ca - cb) > 1:
			return "%d != %d (canale %d: %d vs %d)" % [a, b, i, ca, cb]
	return ""


func _diff_pezzo(a, b, tol: float, colore := "") -> String:
	if colore == "":
		return _diff(a, b, tol)
	if not (a is Dictionary) or not (b is Dictionary):
		return "non e' un dizionario"
	for k in a:
		if not b.has(k):
			return "%s mancante in B" % str(k)
		if str(k) == colore:
			continue
		var d := _diff(a[k], b[k], tol)
		if d != "":
			return "%s.%s" % [str(k), d]
	for k in b:
		if not a.has(k):
			return "%s in piu' in B" % str(k)
	var va = a.get(colore, null)
	var vb = b.get(colore, null)
	if not ((va is int or va is float) and (vb is int or vb is float)):
		return "colore %s != %s" % [str(va), str(vb)]
	var dc := _diff_colore(int(va), int(vb))
	return "" if dc == "" else "colore " + dc


# ------------------------------------------------------------------ corpo
func _corpo() -> void:
	var f := FileAccess.open(CAMPI, FileAccess.READ)
	if f == null:
		_riga("tutti", "campi", "APRI", "FALLITO", CAMPI, "file non leggibile")
		return
	var j = JSON.parse_string(f.get_as_text())
	if not (j is Dictionary) or not (j as Dictionary).has("tipi"):
		_riga("tutti", "campi", "APRI", "FALLITO", CAMPI, "JSON senza tipi")
		return
	var tipi: Dictionary = j["tipi"]
	for tipo in tipi.keys():
		var tt := str(tipo)
		if tt == "collection":
			continue
		var campi: Array = []
		for c in (tipi[tt] as Dictionary).keys():
			if not ESCLUSI.has(str(c)):
				campi.append(str(c))
		await _prova_tipo(tt, campi)


func _prova_tipo(tipo: String, campi: Array) -> void:
	amb.documento.nuovo(Amb.MODELLO)
	amb._dopo_carica("")
	await _attendi(2)
	var nome := ""
	var altro := ""
	if tipo == "table":
		amb.documento.seleziona([])
		altro = amb.documento.aggiungi("flipper", Vector2(300, 900))
		amb.documento.seleziona([])
	else:
		nome = amb.documento.aggiungi(tipo, Vector2(300, 900))
		if nome == "":
			_riga(tipo, "tipo", "AGGIUNGI", "NOTA", "pezzo creato", "aggiungi ha risposto vuoto")
			return
		amb.documento.seleziona([nome])
		await _attendi(1)
		altro = amb.documento.aggiungi(tipo, Vector2(200, 800))
		if altro == nome:
			altro = ""
		amb.documento.seleziona([nome])
	await _attendi(2)
	for c in campi:
		await _prova_campo(tipo, nome, str(c), altro)
	await _salva_riapri(tipo, nome, campi)
	if tipo == "dispreel":
		await _prova_reel_count(tipo, nome)


func _prova_campo(tipo: String, nome: String, campo: String, altro: String) -> void:
	var ctrl = amb.proprieta.controllo(campo)
	if ctrl == null:
		_riga(tipo, campo, "SCRIVI", "NOTA", "controllo del campo", "senza controllo")
		return
	if not (ctrl is Control):
		_riga(tipo, campo, "SCRIVI", "NOTA", "controllo del campo", "non e' un Control")
		return
	var prima := _stato(nome)
	var v0 = _valore(nome, campo)
	var spec := ""
	var atteso_val = null
	var atteso_txt := ""
	var comp_scelto := ""
	var idx_scelto := -1
	var testo_voce := ""
	var atteso_pezzo: Dictionary = prima.duplicate(true)

	if ctrl is CheckBox:
		var cb := ctrl as CheckBox
		spec = "bool"
		atteso_val = not cb.button_pressed
		atteso_pezzo[campo] = atteso_val
		atteso_txt = "%s -> %s" % [str(v0), str(atteso_val)]
		cb.button_pressed = bool(atteso_val)
	elif ctrl is ColorPickerButton:
		var cp := ctrl as ColorPickerButton
		spec = "colore"
		var col := Color(0.2, 0.6, 0.8)
		atteso_val = _bgr(col)
		atteso_pezzo[campo] = atteso_val
		atteso_txt = "%s -> %d" % [str(v0), int(atteso_val)]
		cp.color = col
		cp.color_changed.emit(col)
		cp.popup_closed.emit()
	elif ctrl is LineEdit:
		var le := ctrl as LineEdit
		spec = "testo"
		atteso_val = "PROVA1"
		atteso_pezzo[campo] = atteso_val
		atteso_txt = "%s -> PROVA1" % str(v0)
		le.text = "PROVA1"
		le.text_submitted.emit("PROVA1")
	elif ctrl is SpinBox:
		var sb := ctrl as SpinBox
		spec = "numero"
		var intero: bool = sb.rounded
		var base := float(v0) if (v0 is int or v0 is float) else sb.value
		var delta := 7.0 if intero else 1.25
		var nuovo := base + delta
		if nuovo > sb.max_value:
			nuovo = base - delta
		sb.value = nuovo
		var eff := sb.value
		atteso_val = int(roundf(eff)) if intero else eff
		atteso_pezzo[campo] = atteso_val
		atteso_txt = "%s -> %s" % [str(v0), str(atteso_val)]
	elif _menu_di(ctrl) != null:
		var menu := _menu_di(ctrl)
		spec = "scelta"
		if menu.item_count <= 1:
			_riga(tipo, campo, "SCRIVI", "NOTA", "almeno due voci", "voci=%d" % menu.item_count)
			return
		idx_scelto = ((menu.selected + 1) % menu.item_count) if menu.selected >= 0 else 0
		testo_voce = menu.get_item_text(idx_scelto)
		atteso_txt = "voce %d '%s'" % [idx_scelto, testo_voce]
		menu.select(idx_scelto)
		menu.item_selected.emit(idx_scelto)
	elif _spins_di(ctrl).size() > 0:
		spec = "punto"
		var sp := _spins_di(ctrl)
		var sb2: SpinBox = sp[0]["spin"]
		comp_scelto = str(sp[0]["comp"])
		var sotto = null
		if v0 is Dictionary:
			sotto = (v0 as Dictionary).get(comp_scelto, null)
		var intero2: bool = sb2.rounded
		var base2 := float(sotto) if (sotto is int or sotto is float) else sb2.value
		var delta2 := 7.0 if intero2 else 1.25
		var nuovo2 := base2 + delta2
		if nuovo2 > sb2.max_value:
			nuovo2 = base2 - delta2
		sb2.value = nuovo2
		var eff2 := sb2.value
		atteso_val = int(roundf(eff2)) if intero2 else eff2
		var d_base: Dictionary = {}
		if prima.get(campo) is Dictionary:
			d_base = (prima[campo] as Dictionary).duplicate(true)
		d_base[comp_scelto] = atteso_val
		atteso_pezzo[campo] = d_base
		atteso_txt = "%s.%s %s -> %s" % [campo, comp_scelto, str(sotto), str(atteso_val)]
	else:
		_riga(tipo, campo, "SCRIVI", "NOTA", "controllo gestibile", "tipo nodo %s" % ctrl.get_class())
		return

	if tipo == "dispreel" and campo in ["reel_count", "width", "height", "reel_spacing"]:
		var v1 = atteso_pezzo.get("v1")
		if v1 is Dictionary:
			var n := float(atteso_pezzo.get("reel_count", 0.0))
			var w := float(atteso_pezzo.get("width", 0.0))
			var h := float(atteso_pezzo.get("height", 0.0))
			var s := float(atteso_pezzo.get("reel_spacing", 0.0))
			atteso_pezzo["v2"] = {"x": float(v1.get("x", 0.0)) + n * w + n * s + s,
				"y": float(v1.get("y", 0.0)) + h + 2.0 * s}
	await _attendi(1)
	var dopo := _stato(nome)
	var dopo_val = _valore(nome, campo)

	if spec == "scelta":
		var att: Dictionary = prima.duplicate(true)
		att[campo] = dopo_val
		var d_altri := _diff(att, dopo, TOL)
		var cambiato := _diff(v0, dopo_val, 0.0) != ""
		var coerente := true
		if dopo_val is String:
			coerente = (dopo_val == testo_voce)
		var esito_s := "SUPERATO" if (d_altri == "" and cambiato and coerente) else "FALLITO"
		var det_s := "voce %d '%s' -> %s" % [idx_scelto, testo_voce, str(dopo_val)]
		if d_altri != "":
			det_s = "altri campi: " + d_altri
		elif not cambiato:
			det_s = "valore non cambiato: %s" % str(dopo_val)
		elif not coerente:
			det_s = "valore %s invece di %s" % [str(dopo_val), testo_voce]
		_riga(tipo, campo, "SCRIVI", esito_s, atteso_txt, det_s)
	else:
		var d_scr := _diff_pezzo(atteso_pezzo, dopo, TOL, campo if spec == "colore" else "")
		_riga(tipo, campo, "SCRIVI", "SUPERATO" if d_scr == "" else "FALLITO", atteso_txt,
			("campo=%s" % str(dopo_val)) if d_scr == "" else d_scr)

	# ANNULLA
	var r_ann: bool = amb.documento.annulla()
	await _attendi(1)
	var tornato := _stato(nome)
	var d_ann := _diff(prima, tornato, TOL)
	_riga(tipo, campo, "ANNULLA", "SUPERATO" if (r_ann and d_ann == "") else "FALLITO",
		"pezzo uguale a prima",
		"annulla=%s %s" % [str(r_ann), ("uguale" if d_ann == "" else d_ann)])

	# RIPETI
	var r_rip: bool = amb.documento.ripeti()
	await _attendi(1)
	var ripetuto := _stato(nome)
	var d_rip := _diff(dopo, ripetuto, TOL)
	_riga(tipo, campo, "RIPETI", "SUPERATO" if (r_rip and d_rip == "") else "FALLITO",
		"pezzo uguale a dopo",
		"ripeti=%s %s" % [str(r_rip), ("uguale" if d_rip == "" else d_rip)])

	# MOSTRA: scelto un altro pezzo e poi di nuovo questo
	if altro != "":
		amb.documento.seleziona([altro])
	else:
		amb.documento.seleziona([])
	await _attendi(2)
	amb.documento.seleziona([] if nome == "" else [nome])
	await _attendi(2)
	var mostra_val = dopo_val
	if spec == "punto" and dopo_val is Dictionary:
		mostra_val = (dopo_val as Dictionary).get(comp_scelto, null)
	var det_m := _mostra_ok(campo, spec, mostra_val, comp_scelto, idx_scelto)
	_riga(tipo, campo, "MOSTRA", "SUPERATO" if det_m == "" else "FALLITO",
		"controllo mostra %s" % str(mostra_val), "ok" if det_m == "" else det_m)


func _mostra_ok(campo: String, spec: String, dopo_val, comp_scelto: String, idx_scelto: int) -> String:
	var c = amb.proprieta.controllo(campo)
	if c == null:
		return "controllo null"
	match spec:
		"bool":
			if not (c is CheckBox):
				return "controllo non CheckBox"
			var cb := c as CheckBox
			if cb.button_pressed == bool(dopo_val):
				return ""
			return "mostra=%s atteso=%s" % [str(cb.button_pressed), str(bool(dopo_val))]
		"numero":
			if not (c is SpinBox):
				return "controllo non SpinBox"
			var sb := c as SpinBox
			if absf(sb.value - float(dopo_val)) <= TOL:
				return ""
			return "mostra=%s atteso=%s" % [str(sb.value), str(dopo_val)]
		"punto":
			for sp in _spins_di(c):
				if str(sp["comp"]) == comp_scelto:
					var sb2: SpinBox = sp["spin"]
					if absf(sb2.value - float(dopo_val)) <= TOL:
						return ""
					return "mostra=%s atteso=%s" % [str(sb2.value), str(dopo_val)]
			return "spin '%s' non trovato" % comp_scelto
		"testo":
			if not (c is LineEdit):
				return "controllo non LineEdit"
			var le := c as LineEdit
			if le.text == str(dopo_val):
				return ""
			return "mostra='%s' atteso='%s'" % [le.text, str(dopo_val)]
		"colore":
			if not (c is ColorPickerButton):
				return "controllo non ColorPickerButton"
			var cp := c as ColorPickerButton
			var dc := _diff_colore(_bgr(cp.color), int(dopo_val))
			return "" if dc == "" else "mostra=%d atteso=%s" % [_bgr(cp.color), str(dopo_val)]
		"scelta":
			var menu := _menu_di(c)
			if menu == null:
				return "OptionButton non trovato"
			if menu.selected == idx_scelto:
				return ""
			return "mostra voce %d atteso %d" % [menu.selected, idx_scelto]
	return "spec '%s' ignota" % spec


func _prova_reel_count(tipo: String, nome: String) -> void:
	var ctrl = amb.proprieta.controllo("reel_count")
	if not (ctrl is SpinBox):
		_riga(tipo, "reel_count", "SCRIVI", "FALLITO", "controllo SpinBox",
			"trovato %s" % (ctrl.get_class() if ctrl is Node else "null"))
		return
	var sb := ctrl as SpinBox
	for caso in [["6,25", 6.25, 6.0], ["0", 0.0, 1.0]]:
		sb.value = float(caso[1])
		await _attendi(1)
		var v = _valore(nome, "reel_count")
		var ok: bool = (v is int or v is float) and absf(float(v) - float(caso[2])) <= TOL
		_riga(tipo, "reel_count", "SCRIVI", "SUPERATO" if ok else "FALLITO",
			"%s -> %s" % [str(caso[0]), str(caso[2])],
			"spin=%.3f campo=%s" % [sb.value, str(v)])


func _salva_riapri(tipo: String, nome: String, campi: Array) -> void:
	var finale := _stato(nome)
	var cartella: String = ProjectSettings.globalize_path("user://collaudo_campi/" + tipo)
	_svuota(cartella)
	var r_sal: String = amb.documento.salva(cartella)
	await _attendi(1)
	_riga(tipo, "tipo", "SALVA", "SUPERATO" if r_sal == "" else "FALLITO",
		"salva in user://collaudo_campi/" + tipo, "risposta='%s'" % r_sal)
	if r_sal != "":
		return
	var doc2 = DocumentoPro.new()
	var r_ap: String = doc2.apri(cartella)
	await _attendi(1)
	if r_ap != "":
		_riga(tipo, "tipo", "RIAPRI", "FALLITO", "apri senza errori", "apri='%s'" % r_ap)
	else:
		var pz2 = null
		if tipo == "table":
			pz2 = doc2.tavola
		elif (doc2.pezzi as Dictionary).has(nome):
			pz2 = doc2.pezzi[nome]
		if not (pz2 is Dictionary):
			_riga(tipo, "tipo", "RIAPRI", "FALLITO", "tavola/pezzo riaperto", "pezzo %s mancante" % nome)
		else:
			for c in campi:
				var cc := str(c)
				var ha_a := finale.has(cc)
				var ha_b := (pz2 as Dictionary).has(cc)
				var det := ""
				if ha_a != ha_b:
					det = "salvato=%s riaperto=%s" % [str(ha_a), str(ha_b)]
				elif ha_a:
					det = _diff(finale[cc], (pz2 as Dictionary)[cc], TOL)
				_riga(tipo, cc, "RIAPRI", "SUPERATO" if det == "" else "FALLITO",
					"uguale (toll. 0,0001)", "uguale" if det == "" else det)
	if not (doc2 is RefCounted):
		doc2.free()
