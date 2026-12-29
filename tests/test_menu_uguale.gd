# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA ME1: lo stesso menu di gioco per tutti i tavoli, con la struttura della versione browser.
##   1) titoli delle sezioni uguali e nello stesso ordine (con e senza script vero);
##   2) le voci comuni sono le stesse nei due casi; 3) ogni voce apre la sua pagina e INDIETRO torna al menu;
##   4) desc["menu"].regole vince su menu.json; 5) NUOVA PARTITA con lo script chiede conferma ed emette ricomincia una volta;
##   6) dalla tastiera si raggiungono tutte le voci; 7) il pannello sta nello schermo a 720x1280, 600x1024 e 1920x1080.
extends Node

var ok := 0
var falliti := 0


class TavoloFinto extends TavoloFisico:
	var vero := false
	func _init() -> void:
		super({})
	func script_vero_acceso() -> bool:
		return vero


class RegoleFinte extends RegoleBase:
	var nuove := 0
	func nuova_partita() -> void:
		nuove += 1


class VistaFinta extends Vista2D:
	pass


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _tasto(codice: Key, premuto: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = codice
	e.keycode = codice
	e.pressed = premuto
	return e


func _testi(m: MenuComune) -> Array:
	var r: Array = []
	for b in m.pulsanti_visibili():
		r.append((b as Button).text)
	return r


## Tutte le etichette dello strato aperto (titolo, sezioni, valori dei regolatori).
func _etichette(m: MenuComune) -> String:
	var s := ""
	if m._strato == null:
		return s
	var coda: Array = [m._strato]
	while not coda.is_empty():
		var n: Node = coda.pop_back()
		if n is Label:
			s += (n as Label).text + "\n"
		coda.append_array(n.get_children())
	return s


## Titoli delle sezioni: le Label figlie dirette della colonna, senza il titolo del menu (la prima).
func _titoli_sezioni(m: MenuComune) -> Array:
	var out: Array = []
	var pannello: Node = m._strato.get_node_or_null("Pannello") if m._strato != null else null
	if pannello == null:
		return out
	var col: Node = pannello.get_child(0)
	if col is ScrollContainer:
		col = col.get_child(0)
	var primo := true
	for c in col.get_children():
		if c is Label:
			if primo:
				primo = false
				continue
			out.append((c as Label).text)
	return out


func _ha_guida(m: MenuComune) -> bool:
	if m._strato == null:
		return false
	for c in m._strato.get_children():
		var sc = c.get_script()
		if sc != null and str(sc.resource_path).ends_with("guida_comandi.gd"):
			return true
	return false


func _crea_menu(vero: bool, desc_menu: Dictionary = {}, cartella := "") -> Dictionary:
	var r := RegoleFinte.new()
	var t := TavoloFinto.new()
	t.vero = vero
	r.tavolo = t
	var v := VistaFinta.new()
	v.desc = {"titolo": "TAVOLO DI PROVA", "nome": "prova_me1"}
	if not desc_menu.is_empty():
		v.desc["menu"] = desc_menu
	v.set("_play2d_dati_cartella", cartella)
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


## 1 e 2: struttura, sezioni, voci comuni, icona telecamera.
func _prova_struttura() -> void:
	var dv := _crea_menu(true)
	var df := _crea_menu(false)
	var mv: MenuGioco = dv["m"]
	var mf: MenuGioco = df["m"]
	var sez_v := _titoli_sezioni(mv)
	var sez_f := _titoli_sezioni(mf)
	_prova("1) sezioni uguali e nello stesso ordine con e senza lo script vero (%s)" % str(sez_v),
		sez_v == sez_f and sez_v == ["AUDIO", "SCHERMO", "GIOCO"], "senza script: %s" % str(sez_f))
	var tv := _testi(mv)
	var tf := _testi(mf)
	var comuni_v: Array = []
	for t in tv:
		if tf.has(t) and not comuni_v.has(t):
			comuni_v.append(t)
	var comuni_f: Array = []
	for t in tf:
		if tv.has(t) and not comuni_f.has(t):
			comuni_f.append(t)
	_prova("2) le voci comuni sono le stesse nei due casi (%s)" % str(comuni_v), comuni_v == comuni_f, str(comuni_f))
	var mancanti: Array = []
	for a in ["RIPRENDI", "NUOVA PARTITA", "Mostra FPS", "COMANDI", "COME SI GIOCA", "MISSIONI", "CREDITI E LICENZE", "ESCI"]:
		if not str(tv).contains(a) or not str(tf).contains(a):
			mancanti.append(a)
	_prova("2b) tutte le voci comuni ci sono sempre (mancano: %s)" % str(mancanti), mancanti.is_empty())
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		_prova("2c) SCHERMO INTERO c'è su PC in tutti e due i casi",
			tv.any(func(t): return t.begins_with("SCHERMO INTERO")) and tf.any(func(t): return t.begins_with("SCHERMO INTERO")))
	var lab_v := _etichette(mv)
	var lab_f := _etichette(mf)
	_prova("2d) senza lo script vero ci sono anche LUCI, qualità, segnaposto, 3/5 palline",
		lab_f.contains("LUCI") and tf.has("Grafica bassa") and str(tf).contains("Segnaposto grafica") and tf.has("3 palline") and tf.has("5 palline"),
		str(tf))
	_prova("2e) con lo script vero NON ci sono LUCI, qualità, segnaposto, 3/5 palline",
		not lab_v.contains("LUCI") and not tv.has("Grafica bassa") and not str(tv).contains("Segnaposto grafica")
		and not tv.has("3 palline") and not tv.has("5 palline"), str(tv))
	_prova("2f) icona della telecamera nascosta con una sola visuale (_visuali().size() < 2)",
		not mv._icona_camera.visible and not mf._icona_camera.visible and not mv._icona_menu.visible == false)
	_libera(dv)
	_libera(df)


## 3: ogni voce apre la sua pagina e INDIETRO torna al menu.
func _prova_pagine() -> void:
	var d := _crea_menu(true)
	var m: MenuGioco = d["m"]
	var prem := m.premi("COMANDI")
	_prova("3) COMANDI apre la guida ai comandi sopra il tavolo", prem and m.pagina == "comandi" and _ha_guida(m), "pagina=%s" % m.pagina)
	_prova("3b) nella guida le icone rotonde sono nascoste e c'è CHIUDI LA GUIDA",
		not m._icone.visible and _testi(m).has("CHIUDI LA GUIDA"), str(_testi(m)))
	var torna := m.premi("CHIUDI LA GUIDA")
	_prova("3c) CHIUDI LA GUIDA torna al menu principale con le icone",
		torna and m.pagina == "principale" and m._icone.visible and m._icone.visible)
	for v in ["COME SI GIOCA", "MISSIONI", "CREDITI E LICENZE", "ESCI"]:
		var premuto := m.premi(v)
		var pag := m.pagina
		var indietro := m.premi("INDIETRO") if premuto else false
		_prova("3d) %s apre la sua pagina (%s) e INDIETRO torna al menu" % [v, pag],
			premuto and pag != "principale" and pag != "" and indietro and m.pagina == "principale",
			"premuto=%s pagina=%s indietro=%s ora=%s" % [str(premuto), pag, str(indietro), m.pagina])
	var rp := m.premi("RIPRENDI")
	_prova("3e) RIPRENDI chiude il menu", rp and not m.aperto, "aperto=%s" % str(m.aperto))
	_libera(d)


func _prepara_cottura() -> String:
	var dir := "user://me1_prova_cottura"
	DirAccess.make_dir_recursive_absolute(dir)
	DirAccess.make_dir_recursive_absolute(dir.path_join("crediti"))
	var f := FileAccess.open(dir.path_join("menu.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"col_a": "#ff0000", "col_b": "#00ff00",
		"come_si_gioca": "REGOLE DALLA COTTURA", "missioni": "MISSIONI DALLA COTTURA"}))
	f.close()
	var fc := FileAccess.open(dir.path_join("crediti").path_join("CREDITI_E_LICENZE.txt"), FileAccess.WRITE)
	fc.store_string("CREDITI DALLA COTTURA")
	fc.close()
	return ProjectSettings.globalize_path(dir)


## 4: desc["menu"] vince su menu.json (testi e colori); crediti dalla cartella crediti della cottura.
func _prova_cottura() -> void:
	var cart := _prepara_cottura()
	var d1 := _crea_menu(false, {}, cart)
	var m1: MenuGioco = d1["m"]
	m1.premi("COME SI GIOCA")
	_prova("4) senza desc[\"menu\"] il testo di COME SI GIOCA viene da menu.json",
		_etichette(m1).contains("REGOLE DALLA COTTURA"), _etichette(m1).substr(0, 120))
	m1.premi("INDIETRO")
	m1.premi("MISSIONI")
	_prova("4b) senza desc[\"menu\"] le MISSIONI vengono da menu.json", _etichette(m1).contains("MISSIONI DALLA COTTURA"))
	m1.premi("INDIETRO")
	_prova("4c) i colori di menu.json si usano quando il tavolo non li sceglie",
		m1.col_a == Color.html("#ff0000") and m1.col_b == Color.html("#00ff00"), "%s %s" % [str(m1.col_a), str(m1.col_b)])
	m1.premi("CREDITI E LICENZE")
	_prova("4d) i crediti vengono dalla cartella crediti della cottura", _etichette(m1).contains("CREDITI DALLA COTTURA"))
	_libera(d1)
	var col_tavolo := Color(0.1, 0.2, 0.3)
	var d2 := _crea_menu(false, {"regole": "REGOLE DEL TAVOLO", "missioni": "MISSIONI DEL TAVOLO", "col_a": col_tavolo}, cart)
	var m2: MenuGioco = d2["m"]
	m2.premi("COME SI GIOCA")
	var test_v := _etichette(m2)
	_prova("4e) desc[\"menu\"].regole vince su menu.json", test_v.contains("REGOLE DEL TAVOLO") and not test_v.contains("REGOLE DALLA COTTURA"),
		test_v.substr(0, 120))
	m2.premi("INDIETRO")
	m2.premi("MISSIONI")
	_prova("4f) desc[\"menu\"].missioni vince su menu.json", _etichette(m2).contains("MISSIONI DEL TAVOLO") and not _etichette(m2).contains("MISSIONI DALLA COTTURA"))
	_prova("4g) il colore di desc[\"menu\"] vince su quello di menu.json (e l'altro resta di menu.json)",
		m2.col_a == col_tavolo and m2.col_b == Color.html("#00ff00"), "%s %s" % [str(m2.col_a), str(m2.col_b)])
	_libera(d2)
	var d3 := _crea_menu(false)
	var m3: MenuGioco = d3["m"]
	m3.premi("CREDITI E LICENZE")
	_prova("4h) senza cartella crediti nella cottura i crediti sono quelli di oggi",
		m3.pagina == "crediti_1" and _etichette(m3).contains("TAVOLO DI PROVA")
		and _etichette(m3).contains("Realizzato con TheMelooh Pinball Studio") and not _etichette(m3).contains("CREDITI DALLA COTTURA"),
		_etichette(m3).substr(0, 160))
	_libera(d3)


## 5: NUOVA PARTITA con e senza lo script vero.
func _prova_nuova_partita() -> void:
	var d1 := _crea_menu(true)
	var m1: MenuGioco = d1["m"]
	var conta := [0]
	m1.ricomincia.connect(func(): conta[0] += 1)
	m1.premi("NUOVA PARTITA")
	_prova("5) NUOVA PARTITA con lo script vero chiede conferma",
		m1.pagina == "ricomincia" and _etichette(m1).contains("La partita di adesso finisce") and _testi(m1).has("SÌ, NUOVA PARTITA"),
		"pagina=%s voci=%s" % [m1.pagina, str(_testi(m1))])
	m1.premi("SÌ, NUOVA PARTITA")
	_prova("5b) SÌ, NUOVA PARTITA emette ricomincia una volta sola", conta[0] == 1, "volte=%d" % conta[0])
	_libera(d1)
	var d2 := _crea_menu(false)
	var m2: MenuGioco = d2["m"]
	var conta2 := [0]
	m2.ricomincia.connect(func(): conta2[0] += 1)
	m2.premi("NUOVA PARTITA")
	_prova("5c) senza lo script vero NUOVA PARTITA riparte subito, senza conferma né ricomincia",
		(d2["r"] as RegoleFinte).nuove == 1 and not m2.aperto and conta2[0] == 0,
		"nuove=%d aperto=%s ricomincia=%d" % [(d2["r"] as RegoleFinte).nuove, str(m2.aperto), conta2[0]])
	_libera(d2)


## 6: dalla tastiera si raggiungono tutte le voci (con e senza script vero).
func _prova_tastiera() -> void:
	for vero in [true, false]:
		var d := _crea_menu(vero)
		var m: MenuGioco = d["m"]
		var totale := m.pulsanti_visibili().size()
		var visti := {}
		for i in range(totale):
			visti[m._sel] = true
			m._input(_tasto(KEY_DOWN, true))
		_prova("6) dalla tastiera si raggiungono tutte le voci (script=%s, %d)" % [str(vero), totale],
			visti.size() == totale, "%d su %d" % [visti.size(), totale])
		_libera(d)


## 7: il pannello sta nello schermo a 720x1280, 600x1024 e 1920x1080.
func _prova_schermo() -> void:
	var prima := get_window().size
	for dim in [Vector2i(720, 1280), Vector2i(600, 1024), Vector2i(1920, 1080)]:
		get_window().size = dim
		await get_tree().process_frame
		await get_tree().process_frame
		for vero in [true, false]:
			var d := _crea_menu(vero)
			var m: MenuGioco = d["m"]
			get_tree().paused = false
			await get_tree().process_frame
			var s := get_viewport().get_visible_rect().size
			var r := m.pannello_rect()
			var dentro := r.position.x >= -0.5 and r.position.y >= -0.5 and r.position.x + r.size.x <= s.x + 0.5 and r.position.y + r.size.y <= s.y + 0.5
			_prova("7) pannello nello schermo a %dx%d (script=%s): canvas %s, pannello %s" % [dim.x, dim.y, str(vero), str(s), str(r)], dentro)
			_libera(d)
	get_window().size = prima
	await get_tree().process_frame


func _ready() -> void:
	await get_tree().process_frame
	_prova_struttura()
	_prova_pagine()
	_prova_cottura()
	_prova_nuova_partita()
	_prova_tastiera()
	await _prova_schermo()
	print("\n==== MENU UGUALE: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
