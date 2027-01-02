# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA M2: nel menu dei tavoli le pagine lunghe scorrono col dito (mouse emulato).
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


func _mouse_tasto(pos: Vector2, premuto: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = premuto
	e.position = pos
	e.global_position = pos
	return e


func _mouse_mov(pos: Vector2, rel: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	return e


func _nodo_scorri(sc: ScrollContainer) -> Node:
	if sc == null:
		return null
	for c in sc.get_children():
		var s = c.get_script()
		if s != null and str(s.resource_path).ends_with("scorri_dito.gd"):
			return c
	return null


func _testo_lungo(n: int) -> String:
	var s := ""
	for i in n:
		s += "Riga di prova numero %d: il testo lungo del menu deve scorrere col dito.\n" % i
	return s


func _nuovo_menu() -> Dictionary:
	var r := RegoleFinte.new()
	var t := TavoloFinto.new()
	r.tavolo = t
	var v := VistaFinta.new()
	v.desc = {"titolo": "TAVOLO DI PROVA", "nome": "prova_m2"}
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


func _trova_scorri(m: MenuGioco) -> ScrollContainer:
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


func _rect(sc: Control) -> Rect2:
	return sc.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, sc.size)


func _ready() -> void:
	await get_tree().process_frame
	var vp := get_viewport()

	# ---------- menu vero: pagina di testo lunga ----------
	var d := _nuovo_menu()
	var m: MenuGioco = d["m"]
	await get_tree().process_frame
	m.pagina_testo("LUNGA", _testo_lungo(60), [["PULSANTE", func(): pass]])
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var sc := _trova_scorri(m)
	_prova("pagina lunga: ScrollContainer con scorri_dito", sc != null and _nodo_scorri(sc) != null)
	if sc == null:
		print("\nSCORRI_DITO %d ok, %d falliti" % [ok, falliti])
		get_tree().quit(1)
		return
	var r := _rect(sc)
	var cx := r.position.x + r.size.x * 0.5
	var cy := r.position.y + r.size.y * 0.5

	# 1) trascinare in su di 200 px
	vp.push_input(_mouse_tasto(Vector2(cx, cy), true), true)
	for i in 10:
		vp.push_input(_mouse_mov(Vector2(cx, cy - 20.0 * (i + 1)), Vector2(0, -20)), true)
	var dopo200 := sc.scroll_vertical
	_rilascia(vp, Vector2(cx, cy - 200.0))
	_prova("trascinare in su di 200 px scorre di circa 200", absf(float(dopo200) - 200.0) <= 20.0, str(dopo200))

	# 2) movimento di 8 px non scorre
	# l'inerzia della prova 1 ora parte (il movimento a vuoto prima del rilascio non azzera piu' la velocita'):
	# si ferma prima di azzerare lo scorrimento, cosi' la prova misura solo la soglia di 8 px
	var sd_ferma := _nodo_scorri(sc)
	if sd_ferma != null:
		sd_ferma._ferma()
	sc.scroll_vertical = 0
	await get_tree().process_frame
	vp.push_input(_mouse_tasto(Vector2(cx, cy), true), true)
	vp.push_input(_mouse_mov(Vector2(cx, cy - 8.0), Vector2(0, -8)), true)
	var dopo8 := sc.scroll_vertical
	_rilascia(vp, Vector2(cx, cy - 8.0))
	_prova("movimento di 8 px non scorre", dopo8 == 0, str(dopo8))

	# 5) ScreenTouch + ScreenDrag insieme al mouse emulato non raddoppiano
	sc.scroll_vertical = 0
	await get_tree().process_frame
	var st := InputEventScreenTouch.new()
	st.index = 0
	st.pressed = true
	st.position = Vector2(cx, cy)
	vp.push_input(st, true)
	var sdr := InputEventScreenDrag.new()
	sdr.index = 0
	sdr.position = Vector2(cx, cy - 100.0)
	sdr.relative = Vector2(0, -100)
	vp.push_input(sdr, true)
	vp.push_input(_mouse_tasto(Vector2(cx, cy), true), true)
	for i in 5:
		vp.push_input(_mouse_mov(Vector2(cx, cy - 20.0 * (i + 1)), Vector2(0, -20)), true)
	var doppio := sc.scroll_vertical
	_rilascia(vp, Vector2(cx, cy - 100.0))
	var st2 := InputEventScreenTouch.new()
	st2.index = 0
	st2.pressed = false
	st2.position = Vector2(cx, cy - 100.0)
	vp.push_input(st2, true)
	_prova("ScreenTouch+ScreenDrag col mouse emulato non raddoppiano", absf(float(doppio) - 100.0) <= 20.0, str(doppio))

	# 6) inerzia parte e si ferma
	sc.scroll_vertical = 0
	await get_tree().process_frame
	vp.push_input(_mouse_tasto(Vector2(cx, cy + 120.0), true), true)
	vp.push_input(_mouse_mov(Vector2(cx, cy + 90.0), Vector2(0, -30)), true)
	var prima := sc.scroll_vertical
	vp.push_input(_mouse_tasto(Vector2(cx, cy + 90.0), false), true)
	var partita := false
	var ferma := false
	var ultimo := sc.scroll_vertical
	var uguali := 0
	var inizio := Time.get_ticks_msec()
	while Time.get_ticks_msec() - inizio < 3000:
		await get_tree().process_frame
		if sc.scroll_vertical > prima:
			partita = true
		if sc.scroll_vertical == ultimo:
			uguali += 1
			if uguali >= 8 and partita:
				ferma = true
				break
		else:
			uguali = 0
			ultimo = sc.scroll_vertical
	_prova("inerzia parte e si ferma", partita and ferma, "prima %d ora %d partita %s ferma %s" % [prima, sc.scroll_vertical, str(partita), str(ferma)])

	# 7) dito fermo 150 ms poi si alza: niente inerzia, lo scorrimento non cambia nei 300 ms dopo
	sc.scroll_vertical = 0
	await get_tree().process_frame
	var sd := _nodo_scorri(sc)
	vp.push_input(_mouse_tasto(Vector2(cx, cy), true), true)
	for i in 10:
		vp.push_input(_mouse_mov(Vector2(cx, cy - 20.0 * (i + 1)), Vector2(0, -20)), true)
	var fermo_prima := sc.scroll_vertical
	var t_fermo := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_fermo < 150:
		await get_tree().process_frame
	vp.push_input(_mouse_tasto(Vector2(cx, cy - 200.0), false), true)
	var inerzia_dopo_fermo: bool = sd != null and sd._inerzia
	var fermo_uguale := true
	for i in 30:
		await get_tree().process_frame
		if sc.scroll_vertical != fermo_prima:
			fermo_uguale = false
	_prova("dito fermo 150 ms poi rilascio: nessuna inerzia", fermo_uguale and not inerzia_dopo_fermo, "scroll %d -> %d, inerzia %s" % [fermo_prima, sc.scroll_vertical, str(inerzia_dopo_fermo)])

	# 9) 5 movimenti nello stesso fotogramma e rilascio subito: l'inerzia parte e la velocita' non supera 4000
	sc.scroll_vertical = 0
	await get_tree().process_frame
	vp.push_input(_mouse_tasto(Vector2(cx, cy + 100.0), true), true)
	for i in 5:
		vp.push_input(_mouse_mov(Vector2(cx, cy + 100.0 - 40.0 * (i + 1)), Vector2(0, -40)), true)
	vp.push_input(_mouse_tasto(Vector2(cx, cy + 100.0 - 200.0), false), true)
	var vel_dopo: float = sd._velocita if sd != null else 0.0
	var inerzia_5: bool = sd != null and sd._inerzia
	var scroll_5: int = sc.scroll_vertical
	for i in 5:
		await get_tree().process_frame
	_prova("5 movimenti in un fotogramma: inerzia parte, velocita' <= 4000", inerzia_5 and absf(vel_dopo) <= 4000.0 and sc.scroll_vertical > scroll_5, "inerzia %s, velocita' %.1f, scroll %d -> %d" % [str(inerzia_5), vel_dopo, scroll_5, sc.scroll_vertical])

	# 8) con scorri_col_dito = false il nodo non c'e'
	m.scorri_col_dito = false
	await get_tree().process_frame
	m.pagina_testo("LUNGA", _testo_lungo(60), [["PULSANTE", func(): pass]])
	await get_tree().process_frame
	await get_tree().process_frame
	var sc_senza := _trova_scorri(m)
	_prova("scorri_col_dito = false: nessun nodo scorri_dito", sc_senza != null and _nodo_scorri(sc_senza) == null)
	_libera(d)
	await get_tree().process_frame

	# ---------- testo corto nel menu vero ----------
	var d2 := _nuovo_menu()
	var m2: MenuGioco = d2["m"]
	await get_tree().process_frame
	m2.pagina_testo("CORTA", "Testo corto.", [["PULSANTE", func(): pass]])
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var pannello2 := m2._strato.get_node("Pannello")
	var lista2 := pannello2.find_children("*", "ScrollContainer", true, false)
	var sc_corta: ScrollContainer = lista2[0] as ScrollContainer if not lista2.is_empty() else null
	var ok_corta := false
	var det_corta := "nessun ScrollContainer"
	if sc_corta != null:
		var sd_corta := _nodo_scorri(sc_corta)
		var rc := _rect(sc_corta)
		var ccx := rc.position.x + rc.size.x * 0.5
		var ccy := rc.position.y + rc.size.y * 0.5
		vp.push_input(_mouse_tasto(Vector2(ccx, ccy), true), true)
		vp.push_input(_mouse_mov(Vector2(ccx, ccy - 40.0), Vector2(0, -40)), true)
		vp.push_input(_mouse_mov(Vector2(ccx, ccy - 80.0), Vector2(0, -40)), true)
		_rilascia(vp, Vector2(ccx, ccy - 80.0))
		ok_corta = sd_corta != null and sc_corta.scroll_vertical == 0
		det_corta = "scroll %d, nodo %s" % [sc_corta.scroll_vertical, str(sd_corta != null)]
	_prova("testo corto: nessuno scorrimento e nessun errore", ok_corta, det_corta)
	_libera(d2)
	await get_tree().process_frame

	# ---------- contenitore con un pulsante dentro ----------
	var sc2 := ScrollContainer.new()
	sc2.position = Vector2(100, 100)
	sc2.size = Vector2(500, 300)
	sc2.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc2)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(480, 0)
	sc2.add_child(col)
	var spaziatore := Control.new()
	spaziatore.custom_minimum_size = Vector2(480, 40)
	col.add_child(spaziatore)
	var colpi := [0]
	var b := Button.new()
	b.text = "PULSANTE"
	b.custom_minimum_size = Vector2(480, 56)
	b.pressed.connect(func(): colpi[0] += 1)
	col.add_child(b)
	var l2 := Label.new()
	l2.text = _testo_lungo(40)
	l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l2.custom_minimum_size = Vector2(480, 0)
	col.add_child(l2)
	var sd2 = load("res://addons/themelooh_pinball_studio/interfaccia/scorri_dito.gd").new()
	sd2.scorri = sc2
	sc2.add_child(sd2)
	await get_tree().process_frame
	await get_tree().process_frame
	var rb := _rect(b)
	var bx := rb.position.x + rb.size.x * 0.5
	var by := rb.position.y + rb.size.y * 0.5

	# 3) trascinare partendo da sopra un pulsante scorre e il pulsante non scatta
	vp.push_input(_mouse_tasto(Vector2(bx, by), true), true)
	vp.push_input(_mouse_mov(Vector2(bx, by - 20.0), Vector2(0, -20)), true)
	vp.push_input(_mouse_mov(Vector2(bx, by - 40.0), Vector2(0, -20)), true)
	var s3 := sc2.scroll_vertical
	await get_tree().process_frame
	var rb2 := _rect(b)
	var su_pulsante := rb2.has_point(Vector2(bx, by - 40.0))
	vp.push_input(_mouse_mov(Vector2(bx, by - 40.0), Vector2.ZERO), true)
	vp.push_input(_mouse_tasto(Vector2(bx, by - 40.0), false), true)
	_prova("trascinare da sopra un pulsante scorre e il pulsante non scatta", s3 > 0 and colpi[0] == 0, "scroll %d, colpi %d, rilascio su pulsante %s" % [s3, colpi[0], str(su_pulsante)])

	# 4) tocco fermo sullo stesso pulsante scatta una volta
	sd2._ferma()   # il passo 3 lascia l'inerzia accesa: la pagina scivolerebbe e il pulsante uscirebbe dal riquadro
	sc2.scroll_vertical = 0
	await get_tree().process_frame
	await get_tree().process_frame
	var rb3 := _rect(b)
	var b3x := rb3.position.x + rb3.size.x * 0.5
	var b3y := rb3.position.y + rb3.size.y * 0.5
	vp.push_input(_mouse_tasto(Vector2(b3x, b3y), true), true)
	vp.push_input(_mouse_tasto(Vector2(b3x, b3y), false), true)
	_prova("tocco fermo sul pulsante scatta una volta", colpi[0] == 1, str(colpi[0]))

	sc2.free()
	get_tree().paused = false
	print("\nSCORRI_DITO %d ok, %d falliti" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


func _rilascia(vp: Viewport, pos: Vector2) -> void:
	vp.push_input(_mouse_mov(pos, Vector2.ZERO), true)
	vp.push_input(_mouse_tasto(pos, false), true)
