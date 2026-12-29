# SPDX-License-Identifier: GPL-3.0-or-later
## Collaudo CP1: i 20 strumenti della PRO con mouse e tasti, una riga RIGA|A| per operazione.
extends Node

const Amb := preload("res://addons/themelooh_pinball_studio/editor_pro/ambiente_pro.gd")
const OP_DOPO_CREA := [
	"COLPISCI", "TRASCINA", "ANNULLA", "RIPETI", "RUOTA", "SCALA",
	"SPECCHIA orizzontale", "SPECCHIA verticale", "DUPLICA", "COPIA+INCOLLA",
	"RINOMINA", "RINOMINA usato", "RINOMINA non validi",
	"BLOCCA", "SBLOCCA", "FRECCE", "CANCELLA", "ANNULLA cancellata", "SALVA", "RIAPRI",
]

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
	print("==== COLLAUDO STRUMENTI: %d SUPERATI, %d FALLITI, %d NOTE ====" % [superati, falliti, note])
	get_tree().quit(0)


# ------------------------------------------------------------------ utilita'
func _attendi(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame


func _riga(tipo: String, op: String, esito: String, atteso: String, ottenuto: String) -> void:
	match esito:
		"SUPERATO":
			superati += 1
		"FALLITO":
			falliti += 1
		"NOTA":
			note += 1
	print("RIGA|A|", tipo, "|", op, "|", esito, "|", atteso, "|", ottenuto.substr(0, 120))


func _corpo() -> void:
	for coppia in Amb.STRUMENTI:
		await _prova_tipo(str(coppia[0]))


func _pezzo(nome: String) -> Dictionary:
	if nome != "" and amb.documento.pezzi.has(nome):
		return amb.documento.pezzi[nome]
	return {}


func _chiavi() -> Dictionary:
	var d := {}
	for k in amb.documento.pezzi.keys():
		d[str(k)] = true
	return d


func _v2(v) -> Vector2:
	if v is Vector2:
		return v
	if v is Dictionary:
		return Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0)))
	return Vector2.ZERO


func _posto(pz: Dictionary) -> Vector2:
	if pz.has("center"):
		return _v2(pz["center"])
	if pz.has("position"):
		return _v2(pz["position"])
	if pz.has("v1"):
		return _v2(pz["v1"])
	if pz.get("dragpoints") is Array and pz["dragpoints"].size() > 0:
		var s := Vector2.ZERO
		for dp in pz["dragpoints"]:
			if dp is Dictionary:
				s += _v2(dp.get("center", {}))
		return s / float(pz["dragpoints"].size())
	return Vector2.ZERO


func _meno(v, base: Vector2):
	if v is Vector2:
		return v - base
	if v is Dictionary:
		var d: Dictionary = v.duplicate(true)
		if d.has("x"):
			d["x"] = float(d["x"]) - base.x
		if d.has("y"):
			d["y"] = float(d["y"]) - base.y
		return d
	return v


func _is_punto(v) -> bool:
	if v is Vector2:
		return true
	return v is Dictionary and v.has("x") and v.has("y")


func _senza_xy(v) -> Dictionary:
	if v is Dictionary:
		var d: Dictionary = v.duplicate(true)
		d.erase("x")
		d.erase("y")
		return d
	return {}


func _senza_center(dp):
	if dp is Dictionary:
		var d: Dictionary = dp.duplicate(true)
		d.erase("center")
		return d
	return dp


func _diff_traslazione(a: Dictionary, b: Dictionary, delta: Vector2, tol: float) -> String:
	# pezzo che si e' solo spostato di delta: i campi-posizione (center, position, v1,
	# dragpoints[].center) devono spostarsi di delta, gli altri punti di delta o restare
	# fermi, tutti gli altri campi essere uguali.
	var ka: Array = a.keys()
	ka.sort()
	var kb: Array = b.keys()
	kb.sort()
	for k in ka:
		if not b.has(k):
			return "%s: manca in B" % str(k)
	for k in kb:
		if not a.has(k):
			return "%s: manca in A" % str(k)
	for k in ka:
		var kk := str(k)
		var va = a[k]
		var vb = b[k]
		if kk == "name" or kk == "nome":
			continue
		if kk == "dragpoints":
			if not (va is Array) or not (vb is Array):
				return "dragpoints: non array"
			if va.size() != vb.size():
				return "dragpoints: lunghezza %d != %d" % [va.size(), vb.size()]
			for i in va.size():
				var r0: String = _primo_diverso(_senza_center(va[i]), _senza_center(vb[i]), tol, false, "dragpoints[%d]" % i)
				if r0 != "":
					return r0
				if va[i] is Dictionary and vb[i] is Dictionary and va[i].has("center"):
					var d0: Vector2 = _v2(vb[i]["center"]) - _v2(va[i]["center"])
					if d0.distance_to(delta) > tol:
						return "dragpoints[%d].center: %s != %s (atteso +%s)" % [i, str(_v2(va[i]["center"])), str(_v2(vb[i]["center"])), str(delta)]
			continue
		if kk == "center" or kk == "position" or kk == "v1":
			if _is_punto(va) and _is_punto(vb):
				var rz: String = _primo_diverso(_senza_xy(va), _senza_xy(vb), tol, false, kk)
				if rz != "":
					return rz
				var dv: Vector2 = _v2(vb) - _v2(va)
				if dv.distance_to(delta) > tol:
					return "%s: %s != %s (atteso +%s)" % [kk, str(_v2(va)), str(_v2(vb)), str(delta)]
				continue
		if _is_punto(va) and _is_punto(vb):
			var dv2: Vector2 = _v2(vb) - _v2(va)
			if dv2.distance_to(delta) <= tol or dv2.length() <= tol:
				continue
			return "%s: punto cambiato di %s invece di 0 o %s" % [kk, str(dv2), str(delta)]
		var r: String = _primo_diverso(va, vb, tol, false, kk)
		if r != "":
			return r
	return ""


func _primo_diverso(a, b, tol: float, mod360: bool, via := "") -> String:
	var ta := typeof(a)
	var tb := typeof(b)
	if a is Vector2 or b is Vector2:
		a = {"x": _v2(a).x, "y": _v2(a).y}
		b = {"x": _v2(b).x, "y": _v2(b).y}
		ta = TYPE_DICTIONARY
		tb = TYPE_DICTIONARY
	var na: bool = ta == TYPE_INT or ta == TYPE_FLOAT
	var nb: bool = tb == TYPE_INT or tb == TYPE_FLOAT
	if na and nb:
		var fa: float = float(a)
		var fb: float = float(b)
		var d: float = absf(fa - fb)
		if mod360 and via.to_lower().contains("angle"):
			d = fmod(d, 360.0)
			if d > 180.0:
				d = 360.0 - d
		if d > tol:
			return "%s: %s != %s" % [via, str(fa), str(fb)]
		return ""
	if ta != tb:
		return "%s: tipo %d != %d (%s / %s)" % [via, ta, tb, str(a), str(b)]
	if ta == TYPE_DICTIONARY:
		var ka: Array = a.keys()
		ka.sort()
		var kb: Array = b.keys()
		kb.sort()
		for k in ka:
			if not b.has(k):
				return "%s.%s: manca in B" % [via, str(k)]
		for k in kb:
			if not a.has(k):
				return "%s.%s: manca in A" % [via, str(k)]
		for k in ka:
			var sotto := (via + "." if via != "" else "") + str(k)
			var r: String = _primo_diverso(a[k], b[k], tol, mod360, sotto)
			if r != "":
				return r
		return ""
	if ta == TYPE_ARRAY:
		if a.size() != b.size():
			return "%s: lunghezza %d != %d" % [via, a.size(), b.size()]
		for i in a.size():
			var r2: String = _primo_diverso(a[i], b[i], tol, mod360, "%s[%d]" % [via, i])
			if r2 != "":
				return r2
		return ""
	if a != b:
		return "%s: %s != %s" % [via, str(a), str(b)]
	return ""


func _primo_testo(json_a: String, json_b: String) -> String:
	var d: String = _primo_diverso(JSON.parse_string(json_a), JSON.parse_string(json_b), 0.0, false)
	if d == "":
		return "testo JSON diverso a parita' di valori"
	return d


# ------------------------------------------------------------------ mouse e tasti
func _evento_mouse(px: Vector2, premuto: bool) -> void:
	var pos: Vector2 = amb.foglio.get_global_transform() * px
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = premuto
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if premuto else 0
	get_viewport().push_input(ev, true)
	await _attendi()


func _moto(px: Vector2, rel_px: Vector2) -> void:
	var t: Transform2D = amb.foglio.get_global_transform()
	var pos: Vector2 = t * px
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = pos - t * (px - rel_px)
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(ev, true)
	await _attendi()


func _clic(px: Vector2) -> void:
	await _evento_mouse(px, true)
	await _evento_mouse(px, false)
	await _attendi()


func _trascina(px_inizio: Vector2, delta_px: Vector2) -> void:
	await _evento_mouse(px_inizio, true)
	for i in [1, 2, 3]:
		await _moto(px_inizio + delta_px * (float(i) / 3.0), delta_px / 3.0)
	await _evento_mouse(px_inizio + delta_px, false)
	await _attendi()


func _tasto(codice: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = codice
	ev.physical_keycode = codice
	ev.pressed = true
	get_viewport().push_input(ev, true)
	await _attendi(2)
	var ev2 := InputEventKey.new()
	ev2.keycode = codice
	ev2.physical_keycode = codice
	ev2.pressed = false
	get_viewport().push_input(ev2, true)
	await _attendi()


func _pixel_vuoto(lontano_da: Vector2) -> Vector2:
	var sz: Vector2 = amb.foglio.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = Vector2(1280, 720)
	var migliore := Vector2(sz.x * 0.1, sz.y * 0.1)
	var dmax := -1.0
	for ix in range(1, 20):
		for iy in range(1, 20):
			var p := Vector2(sz.x * float(ix) / 20.0, sz.y * float(iy) / 20.0)
			if amb.foglio.colpiti(p).is_empty():
				var d: float = p.distance_to(lontano_da)
				if d > dmax:
					dmax = d
					migliore = p
	return migliore


func _pixel_sul_pezzo(nome: String) -> Array:
	var pz: Dictionary = _pezzo(nome)
	var cand: Array = [_posto(pz)]
	if pz.get("dragpoints") is Array and pz["dragpoints"].size() >= 1:
		var dps: Array = pz["dragpoints"]
		if dps.size() >= 2 and dps[0] is Dictionary and dps[1] is Dictionary:
			cand.append((_v2(dps[0].get("center", {})) + _v2(dps[1].get("center", {}))) * 0.5)
		if dps[0] is Dictionary:
			cand.append(_v2(dps[0].get("center", {})))
	for t in cand:
		var px: Vector2 = amb.foglio.a_pixel(t)
		if nome in amb.foglio.colpiti(px):
			return [px, t]
	return [amb.foglio.a_pixel(cand[0]), cand[0]]


# ------------------------------------------------------------------ copie e pulizia
func _verifica_copia(nome: String, chiavi_prima: Dictionary, orig: Dictionary) -> Array:
	if amb.documento.pezzi.size() != chiavi_prima.size() + 1:
		return ["FALLITO", "pezzi %d invece di %d" % [amb.documento.pezzi.size(), chiavi_prima.size() + 1]]
	var nuovi: Array = []
	for k in amb.documento.pezzi.keys():
		if not chiavi_prima.has(str(k)):
			nuovi.append(str(k))
	if nuovi.size() != 1:
		return ["FALLITO", "nuovi=%s" % str(nuovi)]
	var nn: String = nuovi[0]
	var copia: Dictionary = amb.documento.pezzi[nn]
	var tipo_orig: String = str(_pezzo(nome).get("$type", ""))
	var tipo_copia: String = str(copia.get("$type", ""))
	if nn == nome:
		return ["FALLITO", "stesso nome %s" % nn]
	if tipo_copia != tipo_orig:
		return ["FALLITO", "tipo %s != %s" % [tipo_copia, tipo_orig]]
	var delta: Vector2 = _posto(copia) - _posto(orig)
	var diff: String = _diff_traslazione(orig, copia, delta, 0.0001)
	if diff != "":
		return ["FALLITO", "copia diversa: " + diff]
	return ["SUPERATO", "nuovo pezzo %s, tipo %s, altri campi uguali" % [nn, tipo_copia]]


func _pulisci(tenere: String, chiavi_prima: Dictionary) -> void:
	var extra: Array = []
	for k in amb.documento.pezzi.keys():
		if str(k) != tenere and not chiavi_prima.has(str(k)):
			extra.append(k)
	if extra.is_empty():
		return
	amb.documento.seleziona(extra)
	await _attendi()
	amb.voce("Cancella")
	await _attendi(2)
	for k in amb.documento.pezzi.keys():
		if str(k) != tenere and not chiavi_prima.has(str(k)):
			var pz: Dictionary = amb.documento.pezzi[k]
			amb.documento.sposta([k], Vector2(600, 100) - _posto(pz))
	await _attendi()
	amb.documento.seleziona([tenere])
	await _attendi()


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


# ------------------------------------------------------------------ un tipo
func _prova_tipo(tipo: String) -> void:
	# Documento piccolo (modello: 16 pezzi) e non Amb.MODELLO (367 pezzi): le 300 voci a caso durano troppo.
	amb.documento.nuovo("res://addons/themelooh_pinball_studio/editor_pro/modello")
	amb._dopo_carica("")
	await _attendi(2)
	var chiavi_prima := _chiavi()

	# 1. CREA
	amb.foglio.inquadra_tutto()
	await _attendi()
	var b: BaseButton = amb.pulsanti_strumento[tipo]
	b.emit_signal("pressed")
	await _attendi()
	if str(amb.foglio.strumento) != tipo:
		b.button_pressed = true
		await _attendi()
	var px_crea: Vector2 = amb.foglio.a_pixel(Vector2(300, 900))
	await _clic(px_crea)
	await _attendi(2)
	var nuovi: Array = []
	for k in amb.documento.pezzi.keys():
		if not chiavi_prima.has(str(k)):
			nuovi.append(str(k))
	var nome := ""
	var esito_crea := "FALLITO"
	var det_crea := ""
	if nuovi.size() == 1:
		nome = nuovi[0]
		var pz: Dictionary = _pezzo(nome)
		var tipo_pz: String = str(pz.get("$type", ""))
		var pos: Vector2 = _posto(pz)
		var dist: float = pos.distance_to(Vector2(300, 900))
		var scelto: bool = nome in amb.documento.selezione
		det_crea = "tipo=%s dist=%.2f scelto=%s" % [tipo_pz, dist, str(scelto)]
		if tipo_pz == tipo and dist <= 2.0 and scelto:
			esito_crea = "SUPERATO"
	elif nuovi.size() == 0:
		det_crea = "nessun pezzo creato (pezzi=%d)" % amb.documento.pezzi.size()
	else:
		det_crea = "creati %d pezzi: %s" % [nuovi.size(), str(nuovi)]
	_riga(tipo, "CREA", esito_crea, "1 pezzo '%s' entro 2 unita' da (300,900) e scelto" % tipo, det_crea)
	if nome == "":
		for op in OP_DOPO_CREA:
			_riga(tipo, op, "FALLITO", "pezzo creato", "pezzo non creato")
		return
	_riga(tipo, "VISTA", "SUPERATO" if nome in amb.foglio._ordine_nodi else "FALLITO",
		"dopo CREA il nome e' in _ordine_nodi", "in _ordine_nodi=%s" % str(nome in amb.foglio._ordine_nodi))

	# 2. COLPISCI
	var pz2: Dictionary = _pezzo(nome)
	var px_pz2: Vector2 = amb.foglio.a_pixel(_posto(pz2))
	var px_vuoto: Vector2 = _pixel_vuoto(px_pz2)
	await _clic(px_vuoto)
	await _attendi()
	var vuoto_desel: bool = not (nome in amb.documento.selezione)
	var det2 := "vuoto_desel=%s" % str(vuoto_desel)
	var punto_ok := ""
	var tav_ok: Vector2 = _posto(pz2)
	var px_ok: Vector2 = px_pz2
	var candidati: Array = [["centro", _posto(pz2)]]
	var dps: Array = []
	if pz2.get("dragpoints") is Array:
		dps = pz2["dragpoints"]
	if dps.size() >= 2 and dps[0] is Dictionary and dps[1] is Dictionary:
		candidati.append(["meta primi due", (_v2(dps[0].get("center", {})) + _v2(dps[1].get("center", {}))) * 0.5])
	if dps.size() >= 1 and dps[0] is Dictionary:
		candidati.append(["primo dragpoint", _v2(dps[0].get("center", {}))])
	for c in candidati:
		var px: Vector2 = amb.foglio.a_pixel(c[1])
		var cols: Array = amb.foglio.colpiti(px)
		await _clic(px)
		await _attendi()
		var scelto2: bool = nome in amb.documento.selezione
		det2 = "vuoto_desel=%s; %s: colpiti=%s scelto=%s" % [str(vuoto_desel), c[0], str(cols), str(scelto2)]
		if nome in cols and scelto2:
			punto_ok = c[0]
			tav_ok = c[1]
			px_ok = px
			break
	var esito2 := "SUPERATO" if (punto_ok != "" and vuoto_desel) else "FALLITO"
	_riga(tipo, "COLPISCI", esito2, "colpito e scelto (centro/meta primi due/primo dragpoint)", det2)

	# 3. TRASCINA
	var pz3: Dictionary = _pezzo(nome)
	var pos_prima: Vector2 = _posto(pz3)
	var orig3: Dictionary = pz3.duplicate(true)
	var json_prima := JSON.stringify(pz3, "", true)
	var delta_px: Vector2 = amb.foglio.a_pixel(tav_ok + Vector2(60, 40)) - amb.foglio.a_pixel(tav_ok)
	await _trascina(px_ok, delta_px)
	await _attendi()
	var pz3b: Dictionary = _pezzo(nome)
	var spost: Vector2 = _posto(pz3b) - pos_prima
	var json_dopo := JSON.stringify(pz3b, "", true)
	var diff_resto: String = _diff_traslazione(orig3, pz3b, spost, 0.0001)
	var esito_tr := "SUPERATO"
	var det_tr := "spostamento=(%.2f, %.2f)" % [spost.x, spost.y]
	if spost.distance_to(Vector2(60, 40)) > 1.5:
		esito_tr = "FALLITO"
	if diff_resto != "":
		esito_tr = "FALLITO"
		det_tr += " altro campo cambiato: " + diff_resto
	_riga(tipo, "TRASCINA", esito_tr, "spostamento (60,40) toll. 1.5 e resto identico", det_tr)

	# 4. ANNULLA / RIPETI
	var r_ann: bool = amb.documento.annulla()
	await _attendi()
	var json_ann := JSON.stringify(_pezzo(nome), "", true)
	var esito_ann := "SUPERATO"
	var det_ann := "annulla=true pezzo identico"
	if not r_ann:
		esito_ann = "FALLITO"
		det_ann = "annulla()=%s" % str(r_ann)
	elif json_ann != json_prima:
		esito_ann = "FALLITO"
		det_ann = "pezzo diverso: " + _primo_testo(json_prima, json_ann)
	_riga(tipo, "ANNULLA", esito_ann, "torna identico a prima del trascina", det_ann)

	var r_rip: bool = amb.documento.ripeti()
	await _attendi()
	var json_rip := JSON.stringify(_pezzo(nome), "", true)
	var esito_rip := "SUPERATO"
	var det_rip := "ripeti=true pezzo identico a dopo"
	if not r_rip:
		esito_rip = "FALLITO"
		det_rip = "ripeti()=%s" % str(r_rip)
	elif json_rip != json_dopo:
		esito_rip = "FALLITO"
		det_rip = "pezzo diverso: " + _primo_testo(json_dopo, json_rip)
	_riga(tipo, "RIPETI", esito_rip, "torna identico a dopo il trascina", det_rip)

	# 5. RUOTA 30 e -30
	var pz5: Dictionary = _pezzo(nome)
	var prima5: Dictionary = pz5.duplicate(true)
	var centro5: Vector2 = _posto(pz5)
	amb.documento.ruota([nome], 30.0, centro5)
	await _attendi()
	var dopo30: Dictionary = _pezzo(nome).duplicate(true)
	var cambia30: String = _primo_diverso(prima5, dopo30, 0.0001, false)
	amb.documento.ruota([nome], -30.0, centro5)
	await _attendi()
	if cambia30 == "":
		_riga(tipo, "RUOTA", "NOTA", "ruota 30 poi -30 torna uguale", "ruotare di 30 non cambia niente")
	else:
		var diff5: String = _primo_diverso(prima5, _pezzo(nome), 0.01, false)
		_riga(tipo, "RUOTA", "SUPERATO" if diff5 == "" else "FALLITO",
			"ruota 30 poi -30 torna uguale toll. 0.01", "torna uguale" if diff5 == "" else diff5)

	# 6. SCALA 2 e 0.5
	var pz6: Dictionary = _pezzo(nome)
	var prima6: Dictionary = pz6.duplicate(true)
	var centro6: Vector2 = _posto(pz6)
	amb.documento.scala([nome], 2.0, 2.0, centro6)
	await _attendi()
	amb.documento.scala([nome], 0.5, 0.5, centro6)
	await _attendi()
	var diff6: String = _primo_diverso(prima6, _pezzo(nome), 0.01, false)
	_riga(tipo, "SCALA", "SUPERATO" if diff6 == "" else "FALLITO",
		"scala 2 poi 0.5 torna uguale toll. 0.01", "torna uguale" if diff6 == "" else diff6)

	# 7. SPECCHIA
	amb.documento.seleziona([nome])
	await _attendi()
	var prima7: Dictionary = _pezzo(nome).duplicate(true)
	amb.voce("Specchia orizzontale")
	await _attendi()
	amb.voce("Specchia orizzontale")
	await _attendi()
	var diff7h: String = _primo_diverso(prima7, _pezzo(nome), 0.01, true)
	_riga(tipo, "SPECCHIA orizzontale", "SUPERATO" if diff7h == "" else "FALLITO",
		"2 specchia orizzontale tornano uguali toll. 0.01 angoli mod 360", "torna uguale" if diff7h == "" else diff7h)
	var prima7v: Dictionary = _pezzo(nome).duplicate(true)
	amb.voce("Specchia verticale")
	await _attendi()
	amb.voce("Specchia verticale")
	await _attendi()
	var diff7v: String = _primo_diverso(prima7v, _pezzo(nome), 0.01, true)
	_riga(tipo, "SPECCHIA verticale", "SUPERATO" if diff7v == "" else "FALLITO",
		"2 specchia verticale tornano uguali toll. 0.01 angoli mod 360", "torna uguale" if diff7v == "" else diff7v)

	# 8. DUPLICA
	amb.documento.seleziona([nome])
	await _attendi()
	var ch8 := _chiavi()
	var orig8: Dictionary = _pezzo(nome).duplicate(true)
	amb.voce("Duplica")
	await _attendi(2)
	var v8: Array = _verifica_copia(nome, ch8, orig8)
	_riga(tipo, "DUPLICA", v8[0], "un pezzo in piu' stesso tipo e altri campi uguali", v8[1])
	await _pulisci(nome, chiavi_prima)

	# 9. COPIA + INCOLLA
	amb.documento.seleziona([nome])
	await _attendi()
	var ch9 := _chiavi()
	var orig9: Dictionary = _pezzo(nome).duplicate(true)
	amb.voce("Copia")
	await _attendi()
	amb.voce("Incolla")
	await _attendi(2)
	var v9: Array = _verifica_copia(nome, ch9, orig9)
	_riga(tipo, "COPIA+INCOLLA", v9[0], "un pezzo in piu' stesso tipo e altri campi uguali", v9[1])
	await _pulisci(nome, chiavi_prima)

	# 10. RINOMINA
	var attuale: String = nome
	var r_rin: String = amb.documento.rinomina(attuale, "Prova_Nome1")
	await _attendi()
	var riuscito: bool = r_rin == "" and amb.documento.pezzi.has("Prova_Nome1") and not amb.documento.pezzi.has(attuale)
	_riga(tipo, "RINOMINA", "SUPERATO" if riuscito else "FALLITO",
		"rinomina in Prova_Nome1: c'e' il nuovo e non il vecchio",
		"risposta='%s' nuovo=%s vecchio=%s" % [r_rin, str(amb.documento.pezzi.has("Prova_Nome1")), str(amb.documento.pezzi.has(attuale))])
	if riuscito:
		attuale = "Prova_Nome1"
	var altro := ""
	if amb.documento.pezzi.has("Drain") and attuale != "Drain":
		altro = "Drain"
	else:
		for k in amb.documento.pezzi.keys():
			if str(k) != attuale and str(k) != "Prova_Nome1":
				altro = str(k)
				break
	if altro == "":
		_riga(tipo, "RINOMINA usato", "NOTA", "rinomina su nome usato (Drain) rifiutata", "nessun altro pezzo")
	else:
		var prima10: Dictionary = _pezzo(attuale).duplicate(true)
		var r_us: String = amb.documento.rinomina(attuale, altro)
		await _attendi()
		var rifiutata: bool = r_us != ""
		var invariato: bool = amb.documento.pezzi.has(attuale) and _primo_diverso(prima10, _pezzo(attuale), 0.0001, false) == ""
		if not rifiutata:
			amb.documento.rinomina(altro, attuale)
			await _attendi()
		_riga(tipo, "RINOMINA usato", "SUPERATO" if (rifiutata and invariato) else "FALLITO",
			"rinomina in '%s' rifiutata e niente cambiato" % altro,
			"risposta='%s' invariato=%s" % [r_us, str(invariato)])
	var accettati: Array = []
	for cattivo in ["", "1abc", "a b"]:
		var r_c: String = amb.documento.rinomina(attuale, cattivo)
		await _attendi()
		if r_c == "":
			accettati.append("'" + cattivo + "'")
			amb.documento.rinomina(cattivo, attuale)
			await _attendi()
	var det10 := "tutti rifiutati; pezzo=%s" % str(amb.documento.pezzi.has(attuale))
	if not accettati.is_empty():
		det10 = "accettati: " + str(accettati)
	_riga(tipo, "RINOMINA non validi", "SUPERATO" if (accettati.is_empty() and amb.documento.pezzi.has(attuale)) else "FALLITO",
		"rifiutati '', '1abc', 'a b'", det10)

	# 11. BLOCCA / SBLOCCA
	amb.documento.seleziona([attuale])
	await _attendi()
	amb.foglio.inquadra([attuale])
	await _attendi(2)
	amb.voce("Blocca")
	await _attendi(2)
	var pos_blocc: Vector2 = _posto(_pezzo(attuale))
	var pp: Array = _pixel_sul_pezzo(attuale)
	var dp_bl: Vector2 = amb.foglio.a_pixel(pp[1] + Vector2(60, 40)) - pp[0]
	await _trascina(pp[0], dp_bl)
	await _attendi()
	var spost_bl: Vector2 = _posto(_pezzo(attuale)) - pos_blocc
	_riga(tipo, "BLOCCA", "SUPERATO" if spost_bl.length() <= 0.001 else "FALLITO",
		"pezzo bloccato non si muove", "spostamento=%.3f" % spost_bl.length())
	amb.documento.seleziona([attuale])
	await _attendi()
	amb.voce("Blocca")
	await _attendi(2)
	var pp2: Array = _pixel_sul_pezzo(attuale)
	var dp2: Vector2 = amb.foglio.a_pixel(pp2[1] + Vector2(60, 40)) - pp2[0]
	await _trascina(pp2[0], dp2)
	await _attendi()
	var spost2: Vector2 = _posto(_pezzo(attuale)) - pos_blocc
	_riga(tipo, "SBLOCCA", "SUPERATO" if spost2.distance_to(Vector2(60, 40)) <= 1.5 else "FALLITO",
		"sbloccato si muove di (60,40) toll. 1.5", "spostamento=(%.2f, %.2f)" % [spost2.x, spost2.y])

	# 12. FRECCE
	amb.documento.seleziona([attuale])
	await _attendi()
	amb.foglio.grab_focus()
	await _attendi()
	var x0: float = _posto(_pezzo(attuale)).x
	await _tasto(KEY_RIGHT)
	await _attendi()
	var x1: float = _posto(_pezzo(attuale)).x
	_riga(tipo, "FRECCE", "SUPERATO" if x1 > x0 else "FALLITO",
		"tasto destra: x aumenta", "x %.2f -> %.2f" % [x0, x1])

	# 13. CANCELLA con Canc / ANNULLA
	amb.documento.seleziona([attuale])
	await _attendi()
	amb.foglio.grab_focus()
	await _attendi()
	var idx_prima: int = amb.documento.ordine.find(attuale)
	var prima13: Dictionary = _pezzo(attuale).duplicate(true)
	await _tasto(KEY_DELETE)
	await _attendi()
	var in_pezzi: bool = amb.documento.pezzi.has(attuale)
	var in_ordine: bool = amb.documento.ordine.has(attuale)
	_riga(tipo, "CANCELLA", "SUPERATO" if (not in_pezzi and not in_ordine) else "FALLITO",
		"sparito da pezzi e ordine", "in pezzi=%s in ordine=%s" % [str(in_pezzi), str(in_ordine)])
	var r_ann13: bool = amb.documento.annulla()
	await _attendi()
	var tornato: bool = amb.documento.pezzi.has(attuale)
	var esito13 := "FALLITO"
	var det13 := "annulla=%s tornato=%s" % [str(r_ann13), str(tornato)]
	if r_ann13 and tornato:
		var idx_dopo: int = amb.documento.ordine.find(attuale)
		var diff13: String = _primo_diverso(prima13, _pezzo(attuale), 0.0001, false)
		if idx_dopo == idx_prima and diff13 == "":
			esito13 = "SUPERATO"
			det13 = "torna uguale a indice %d" % idx_dopo
		elif idx_dopo != idx_prima:
			det13 = "indice ordine %d invece di %d" % [idx_dopo, idx_prima]
		else:
			det13 = diff13
	_riga(tipo, "ANNULLA cancellata", esito13, "torna uguale e allo stesso posto di ordine", det13)

	# 14. SALVA / RIAPRI
	var cartella: String = ProjectSettings.globalize_path("user://collaudo_pro/" + tipo)
	_svuota(cartella)
	var r_sal: String = amb.documento.salva(cartella)
	await _attendi()
	_riga(tipo, "SALVA", "SUPERATO" if r_sal == "" else "FALLITO",
		"salva in user://collaudo_pro/" + tipo, "risposta='%s'" % r_sal)
	if r_sal == "":
		var doc2 = amb.documento.get_script().new()
		var r_ap: String = doc2.apri(cartella)
		await _attendi()
		if r_ap != "":
			_riga(tipo, "RIAPRI", "FALLITO", "apri senza errori e pezzo identico campo per campo", "apri='%s'" % r_ap)
		elif not doc2.pezzi.has(attuale):
			_riga(tipo, "RIAPRI", "FALLITO", "apri senza errori e pezzo identico campo per campo", "pezzo %s mancante" % attuale)
		else:
			var diff14: String = _primo_diverso(_pezzo(attuale), doc2.pezzi[attuale], 0.0001, false)
			_riga(tipo, "RIAPRI", "SUPERATO" if diff14 == "" else "FALLITO",
				"apri senza errori e pezzo identico campo per campo toll. 0.0001",
				"campo per campo uguale" if diff14 == "" else diff14)
		if not (doc2 is RefCounted):
			doc2.free()
	else:
		_riga(tipo, "RIAPRI", "FALLITO", "apri senza errori e pezzo identico", "salvataggio fallito")

	# 15. BLOCCA punti (solo tipi con dragpoints)
	var pz15: Dictionary = _pezzo(attuale) if amb.documento.pezzi.has(attuale) else {}
	if pz15.get("dragpoints") is Array and not (pz15["dragpoints"] as Array).is_empty():
		amb.documento.seleziona([attuale])
		await _attendi()
		amb.voce("Blocca")
		await _attendi(2)
		var pzb: Dictionary = _pezzo(attuale)
		var json_pb := JSON.stringify(pzb, "", true)
		var dp_b: Vector2 = _v2((pzb["dragpoints"] as Array)[0].get("center", {}))
		var px_b: Vector2 = amb.foglio.a_pixel(dp_b)
		var delta_b: Vector2 = amb.foglio.a_pixel(dp_b + Vector2(60, 40)) - px_b
		await _trascina(px_b, delta_b)
		await _attendi()
		var json_pa := JSON.stringify(_pezzo(attuale), "", true)
		_riga(tipo, "BLOCCA punti", "SUPERATO" if json_pa == json_pb else "FALLITO",
			"pezzo bloccato: dragpoint non si trascina", "identico" if json_pa == json_pb else _primo_testo(json_pb, json_pa))
