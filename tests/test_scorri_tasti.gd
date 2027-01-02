# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA: nella pagina di testo lunga i tasti su/giu' scorrono il testo prima di cambiare voce.
extends Node

var ok := 0
var falliti := 0


class TavoloFinto extends TavoloFisico:
	func _init() -> void:
		super({})
	func script_vero_acceso() -> bool:
		return false


class RegoleFinte extends RegoleBase:
	pass


class VistaFinta extends Vista2D:
	pass


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _testo_lungo(n: int) -> String:
	var s := ""
	for i in n:
		s += "Riga di prova numero %d: il testo lungo del menu deve scorrere coi tasti.\n" % i
	return s


func _nuovo_menu() -> Dictionary:
	var r := RegoleFinte.new()
	var t := TavoloFinto.new()
	r.tavolo = t
	var v := VistaFinta.new()
	v.desc = {"titolo": "TAVOLO DI PROVA", "nome": "prova_scorri_tasti"}
	var m := MenuGioco.new()
	add_child(m)
	m.prepara(v, r)
	m.apri()
	return {"m": m, "r": r, "v": v, "t": t}


func _libera(d: Dictionary) -> void:
	var m: MenuGioco = d["m"]
	m.chiudi()
	m.free()
	(d["v"] as VistaFinta).free()
	(d["t"] as TavoloFinto).free()
	(d["r"] as RegoleFinte).free()
	get_tree().paused = false


func _apri(m: MenuComune, testo: String, voci: Array) -> void:
	m.pagina_testo("PROVA", testo, voci)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame


func _premi(m: MenuComune, tasto: int) -> void:
	var e := InputEventKey.new()
	e.keycode = tasto
	e.pressed = true
	m._input(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _massimo(sc: ScrollContainer) -> int:
	if sc == null:
		return 0
	var barra := sc.get_v_scroll_bar()
	return maxi(int(barra.max_value - barra.page), 0)


func _trova_scorri(m: MenuComune) -> ScrollContainer:
	var pannello := m._strato.get_node("Pannello")
	var trovati := pannello.find_children("*", "ScrollContainer", true, false)
	for n in trovati:
		var sc := n as ScrollContainer
		var vb := sc.get_v_scroll_bar()
		if vb != null and vb.max_value - vb.page > 0.5:
			return sc
	if trovati.is_empty():
		return null
	return trovati[0] as ScrollContainer


func _ready() -> void:
	await get_tree().process_frame
	var d := _nuovo_menu()
	var m: MenuGioco = d["m"]
	await get_tree().process_frame
	var voci := [["UNO", func(): pass], ["DUE", func(): pass]]

	# ---------- pagina lunga ----------
	await _apri(m, _testo_lungo(60), voci)
	var sc := _trova_scorri(m)
	if sc == null:
		_prova("pagina lunga: ScrollContainer trovato", false)
		print("\nSCORRI_TASTI %d ok, %d falliti" % [ok, falliti])
		get_tree().quit(1)
		return
	var massimo := _massimo(sc)
	_prova("pagina lunga: il testo ha qualcosa da scorrere", massimo > 0, str(massimo))

	# 1) il primo giu' scorre il testo e non cambia _sel
	var sel0 = m._sel
	var s0 := sc.scroll_vertical
	await _premi(m, KEY_DOWN)
	_prova("pagina lunga: il primo giu' sposta lo scorrimento e non cambia _sel",
		sc.scroll_vertical > s0 and m._sel == sel0,
		"scroll %d -> %d, _sel %d -> %d" % [s0, sc.scroll_vertical, sel0, m._sel])

	# 2) in al massimo 30 giu' si arriva al massimo
	var premute := 1
	massimo = _massimo(sc)
	while premute < 30 and sc.scroll_vertical < massimo:
		await _premi(m, KEY_DOWN)
		premute += 1
		massimo = _massimo(sc)
	_prova("pagina lunga: in al massimo 30 giu' si arriva al massimo",
		massimo > 0 and sc.scroll_vertical >= massimo,
		"scroll %d, massimo %d, giu' premuti %d" % [sc.scroll_vertical, massimo, premute])

	# 3) il giu' dopo (gia' in fondo) cambia _sel
	var sel1 = m._sel
	await _premi(m, KEY_DOWN)
	_prova("pagina lunga: il giu' dopo, in fondo, cambia _sel", m._sel != sel1, "_sel %d -> %d" % [sel1, m._sel])

	# 4) su riporta fino a 0
	var su_premuti := 0
	while su_premuti < 30 and sc.scroll_vertical > 0:
		await _premi(m, KEY_UP)
		su_premuti += 1
	_prova("pagina lunga: su riporta fino a 0", sc.scroll_vertical == 0,
		"scroll %d, su premuti %d" % [sc.scroll_vertical, su_premuti])

	# ---------- pagina corta ----------
	await _apri(m, "Riga corta, non c'e' niente da scorrere.", voci)
	var sc_corta := _trova_scorri(m)
	var sel2 = m._sel
	await _premi(m, KEY_DOWN)
	_prova("pagina corta: il primo giu' cambia subito _sel", m._sel != sel2,
		"_sel %d -> %d, massimo %d" % [sel2, m._sel, _massimo(sc_corta)])

	# ---------- pagina lunga con i tasti spenti ----------
	m.scorri_coi_tasti = false
	await _apri(m, _testo_lungo(60), voci)
	var sc_spenta := _trova_scorri(m)
	var sel3 = m._sel
	var s3 := sc_spenta.scroll_vertical if sc_spenta != null else 0
	await _premi(m, KEY_DOWN)
	_prova("scorri_coi_tasti=false, pagina lunga: il primo giu' cambia _sel e non scorre",
		m._sel != sel3 and sc_spenta != null and sc_spenta.scroll_vertical == s3,
		"_sel %d -> %d, scroll %d -> %d" % [sel3, m._sel, s3, sc_spenta.scroll_vertical if sc_spenta != null else -1])

	_libera(d)
	print("\nSCORRI_TASTI %d ok, %d falliti" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
