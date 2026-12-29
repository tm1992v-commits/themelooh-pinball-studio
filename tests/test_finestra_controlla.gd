# SPDX-License-Identifier: GPL-3.0-or-later
# CP10d: prova di FinestraControllaPro («Sistema tu» + finestra) e della voce di menu.
extends Node

const FC = preload("res://addons/themelooh_pinball_studio/editor_pro/finestra_controlla_pro.gd")
const CP = preload("res://addons/themelooh_pinball_studio/editor_pro/controlla_pro.gd")
const Amb = preload("res://addons/themelooh_pinball_studio/editor_pro/ambiente_pro.gd")

var ok := 0
var falliti := 0

# Documento finto con Annulla vero, per provare «Sistema tu» senza toccare file.
class DocProva:
	var pezzi := {}
	var ordine := []
	var tavola := {"left": 0.0, "top": 0.0, "right": 500.0, "bottom": 1200.0, "name": "ProvaControlla"}
	var materiali := {}
	var immagini := {}
	var suoni := {}
	var collezioni := {}
	var lingua_script := "vbs"
	var gioco := {}
	var _passi: Array = []
	var _in_gruppo := false
	var _gp := {}
	var _gd := {}
	func script() -> String:
		return ""
	func agg(nome: String, tipo: String, campi: Dictionary = {}) -> Dictionary:
		var p := {"$type": tipo}
		for k in campi:
			p[k] = campi[k]
		pezzi[nome] = p
		if not ordine.has(nome):
			ordine.append(nome)
		return p
	func _punti(pz: Dictionary) -> Array:
		var out: Array = []
		for chiave in ["center", "position"]:
			if pz.get(chiave, null) is Dictionary:
				out.append(pz[chiave])
		if pz.get("dragpoints", null) is Array:
			for dp in pz["dragpoints"]:
				if dp is Dictionary and dp.get("center", null) is Dictionary:
					out.append(dp["center"])
		return out
	func sposta(nomi: Array, scarto: Vector2) -> void:
		var prima := {}
		var dopo := {}
		for n in nomi:
			var nm := str(n)
			if not pezzi.has(nm):
				continue
			var pz: Dictionary = pezzi[nm]
			if bool(pz.get("ui_locked", false)):
				continue
			var copia: Dictionary = pz.duplicate(true)
			for pt in _punti(copia):
				pt["x"] = float(pt["x"]) + scarto.x
				pt["y"] = float(pt["y"]) + scarto.y
			if copia != pz:
				prima[nm] = (pezzi[nm] as Dictionary).duplicate(true)
				dopo[nm] = copia
		if dopo.is_empty():
			return
		for nm in dopo:
			pezzi[nm] = (dopo[nm] as Dictionary).duplicate(true)
		if _in_gruppo:
			for nm in prima:
				if not _gp.has(nm):
					_gp[nm] = prima[nm]
			for nm in dopo:
				_gd[nm] = dopo[nm]
		else:
			_passi.append({"prima": prima, "dopo": dopo})
	func inizia_gruppo() -> void:
		_in_gruppo = true
		_gp = {}
		_gd = {}
	func fine_gruppo() -> void:
		_in_gruppo = false
		if _gp.is_empty() and _gd.is_empty():
			return
		_passi.append({"prima": _gp, "dopo": _gd})
		_gp = {}
		_gd = {}
	func annulla() -> bool:
		if _in_gruppo or _passi.is_empty():
			return false
		var s: Dictionary = _passi.pop_back()
		for nm in s["prima"]:
			pezzi[nm] = ((s["prima"] as Dictionary)[nm] as Dictionary).duplicate(true)
		return true
	func seleziona(_nomi: Array, _aggiungi := false) -> void:
		pass

func verifica(cond: bool, nome: String) -> void:
	if cond:
		ok += 1
		print("OK ", nome)
	else:
		falliti += 1
		print("FALLITO ", nome)

func di_tipo(v: Array, tipo: String) -> Array:
	return v.filter(func(x): return x.get("tipo", "") == tipo)

func x_di(d, nome: String) -> float:
	return float(((d.pezzi[nome] as Dictionary)["center"] as Dictionary)["x"])

func due_bumper(distanza: float) -> DocProva:
	var d := DocProva.new()
	d.agg("B1", "bumper", {"center": {"x": 100.0, "y": 100.0}, "radius": 40.0})
	d.agg("B2", "bumper", {"center": {"x": 100.0 + distanza, "y": 100.0}, "radius": 40.0})
	return d

func _ready() -> void:
	# 1) varco finto di 50 fra due bumper (raggi 40, centri a 130)
	var d1 := due_bumper(130.0)
	var v: Array = CP.problemi(d1)
	var vv := di_tipo(v, "varchi")
	verifica(vv.size() == 1 and is_equal_approx(float(vv[0].get("misura", 0.0)), 50.0),
		"1) varco finto di 50 (%s)" % str(vv))

	# 2) sistema sposta il pezzo più piccolo di 70 - 50 = 20 e il varco sparisce
	var r: Dictionary = FC.sistema(d1)
	verifica(r["spostati"] == ["B1"] and (r["lasciati"] as Array).is_empty()
		and is_equal_approx(x_di(d1, "B1"), 80.0) and di_tipo(CP.problemi(d1), "varchi").is_empty(),
		"2) sistema risolve il varco (spostati %s, lasciati %s, x %s)" % [str(r["spostati"]), str(r["lasciati"]), str(x_di(d1, "B1"))])

	# 3) un solo Annulla riporta tutto indietro
	var a1: bool = d1.annulla()
	var a2: bool = d1.annulla()
	verifica(a1 and not a2 and is_equal_approx(x_di(d1, "B1"), 100.0),
		"3) un solo Annulla riporta tutto (annulla=%s,%s x=%s)" % [str(a1), str(a2), str(x_di(d1, "B1"))])

	# 4) pezzo bloccato: lasciato dov'è
	var d2 := due_bumper(130.0)
	(d2.pezzi["B1"] as Dictionary)["ui_locked"] = true
	var r2: Dictionary = FC.sistema(d2)
	verifica((r2["spostati"] as Array).is_empty() and (r2["lasciati"] as Array).size() == 1
		and is_equal_approx(x_di(d2, "B1"), 100.0),
		"4) pezzo bloccato lasciato (spostati %s, lasciati %d)" % [str(r2["spostati"]), (r2["lasciati"] as Array).size()])

	# 5) limite 35: il varco più stretto ammesso da ControllaPro (40) sposta di 30, mai oltre 35
	var d5 := due_bumper(120.0)
	var v5 := di_tipo(CP.problemi(d5), "varchi")
	var r5: Dictionary = FC.sistema(d5)
	verifica(v5.size() == 1 and is_equal_approx(float(v5[0].get("misura", 0.0)), 40.0)
		and r5["spostati"] == ["B1"] and is_equal_approx(x_di(d5, "B1"), 70.0) and FC.SPOSTA_MAX == 35.0,
		"5) spostamento al limite (misura %s, x %s, massimo %s)" % [str(v5[0].get("misura", 0.0)) if v5.size() > 0 else "?", str(x_di(d5, "B1")), str(FC.SPOSTA_MAX)])

	# 5b) D40: il varco di 45 sparisce ma ne nasce uno di ~42 dall'altro lato: niente spostato
	var d6 := DocProva.new()
	d6.agg("MuroA", "surface", {"collidable": true, "height_bottom": 0.0, "height_top": 20.0, "dragpoints": [{"center": {"x": 100.0, "y": 300.0}}, {"center": {"x": 150.0, "y": 300.0}}, {"center": {"x": 150.0, "y": 700.0}}, {"center": {"x": 100.0, "y": 700.0}}]})
	d6.agg("Pezzo", "surface", {"collidable": true, "height_bottom": 0.0, "height_top": 20.0, "dragpoints": [{"center": {"x": 195.0, "y": 395.0}}, {"center": {"x": 215.0, "y": 395.0}}, {"center": {"x": 215.0, "y": 415.0}}, {"center": {"x": 195.0, "y": 415.0}}]})
	d6.agg("MuroB", "surface", {"collidable": true, "height_bottom": 0.0, "height_top": 20.0, "dragpoints": [{"center": {"x": 273.0, "y": 100.0}}, {"center": {"x": 323.0, "y": 100.0}}, {"center": {"x": 323.0, "y": 700.0}}, {"center": {"x": 273.0, "y": 700.0}}]})
	var v6 := di_tipo(CP.problemi(d6), "varchi")
	var r6: Dictionary = FC.sistema(d6)
	verifica(v6.size() == 1 and is_equal_approx(float(v6[0].get("misura", 0.0)), 45.0)
		and (r6["spostati"] as Array).is_empty() and (r6["lasciati"] as Array).size() == 1
		and is_equal_approx(float(d6.pezzi["Pezzo"]["dragpoints"][0]["center"]["x"]), 195.0),
		"5b) D40 varco spostato non conta (varchi %d, spostati %s, lasciati %d)" % [v6.size(), str(r6["spostati"]), (r6["lasciati"] as Array).size()])

	# 6) finestra: titolo, misura, conto e pulsante
	var d3 := due_bumper(130.0)
	var w = FC.new()
	add_child(w)
	w.apri(d3)
	await get_tree().process_frame
	# due bumper: 3 indispensabili mancanti + 1 varco = 4 potenziali
	verifica(w.title == "Controlla il tavolo" and w.size == Vector2i(620, 520)
		and w.conto.text == "4 da guardare" and w.elenco.item_count == 4
		and not w.pulsante_sistema.disabled,
		"6) finestra con conto giusto (%s, %d voci, %s, pulsante spento=%s)" % [w.conto.text, w.elenco.item_count, str(w.size), str(w.pulsante_sistema.disabled)])

	# 7) clic su una voce → segnale scelto
	var preso := []
	w.scelto.connect(func(nomi: Array, pos: Vector2): preso.append([nomi, pos]))
	w.elenco.item_selected.emit(3)
	await get_tree().process_frame
	verifica(preso.size() == 1 and preso[0][0] == ["B1", "B2"] and (preso[0][1] as Vector2) != Vector2.ZERO,
		"7) clic → segnale scelto (%s)" % str(preso))

	# 8) «Tutto a posto»: flipper, plunger e kicker dentro la tavola, niente altro
	var d4 := DocProva.new()
	d4.agg("F", "flipper", {"center": {"x": 100.0, "y": 900.0}})
	d4.agg("P", "plunger", {"center": {"x": 400.0, "y": 900.0}})
	d4.agg("K", "kicker", {"center": {"x": 200.0, "y": 200.0}})
	var v4: Array = CP.problemi(d4)
	var w2 = FC.new()
	add_child(w2)
	w2.apri(d4)
	await get_tree().process_frame
	verifica(v4.is_empty() and w2.conto.text == "Tutto a posto" and w2.elenco.item_count == 0
		and w2.pulsante_sistema.disabled,
		"8) Tutto a posto (%s, %d voci, pulsante spento=%s)" % [w2.conto.text, w2.elenco.item_count, str(w2.pulsante_sistema.disabled)])

	# 9) la voce «Controlla…» c'è nel menu Tavolo con F7
	var trovata := false
	for m in Amb.MENU:
		if str(m[0]) == "Tavolo":
			for voce in m[1]:
				if str(voce[0]) == "Controlla…" and str(voce[1]) == "F7" and voce[2] == false:
					trovata = true
	verifica(trovata, "9) la voce Controlla… (F7) è nel menu Tavolo")

	w.hide()
	w2.hide()
	w.queue_free()
	w2.queue_free()
	print("==== FINESTRA CONTROLLA: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
