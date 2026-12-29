# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA GE2a: gettone (tasto 5) e START nei tavoli senza script (modalità Semplice).
##   A) regole: un gettone si conta fino a 30, START consuma un gettone, messaggio senza gettone;
##   B) gioco vero (main.tscn, tavolo base): START senza gettone non parte, credito +1, START parte e azzera i crediti.
extends Node

var ok := 0
var falliti := 0


class RegoleFinte extends RegoleBase:
	var nuove := 0
	func nuova_partita() -> void:
		nuove += 1
		stato = GIOCO


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _azione(nome: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = nome
	e.pressed = true
	return e


func _parte_a() -> void:
	var r := RegoleFinte.new()
	var messaggi: Array = []
	r.messaggio.connect(func(a, b, d): messaggi.append([a, b, d]))
	var crediti_visti: Array = []
	r.crediti_cambiati.connect(func(n): crediti_visti.append(n))

	# senza gettone: falso, non parte, un messaggio
	var partita := r.avvia_con_gettone()
	_prova("A1 senza gettone non parte", not partita and r.nuove == 0 and r.stato == RegoleBase.ATTESA,
		"partita=%s nuove=%d stato=%d" % [str(partita), r.nuove, r.stato])
	_prova("A2 messaggio NESSUN GETTONE", messaggi.size() == 1
		and messaggi[0][0] == "NESSUN GETTONE" and messaggi[0][1] == "METTI UN GETTONE (5)" and is_equal_approx(messaggi[0][2], 2.0),
		str(messaggi))

	# 2 gettoni = 2
	var g1 := r.metti_gettone()
	var g2 := r.metti_gettone()
	_prova("A3 due gettoni = 2", g1 and g2 and r.crediti == 2, "crediti=%d" % r.crediti)

	# START parte e resta 1
	var p1 := r.avvia_con_gettone()
	_prova("A4 START parte, resta 1", p1 and r.nuove == 1 and r.crediti == 1 and r.stato == RegoleBase.GIOCO,
		"partita=%s nuove=%d crediti=%d stato=%d" % [str(p1), r.nuove, r.crediti, r.stato])

	# START in GIOCO falso e resta 1
	var p2 := r.avvia_con_gettone()
	_prova("A5 START in GIOCO falso", not p2 and r.nuove == 1 and r.crediti == 1,
		"partita=%s nuove=%d crediti=%d" % [str(p2), r.nuove, r.crediti])

	# gettone in GIOCO = 2
	var g3 := r.metti_gettone()
	_prova("A6 gettone in GIOCO = 2", g3 and r.crediti == 2, "crediti=%d" % r.crediti)

	# GAME_OVER e START riparte, resta 1
	r.stato = RegoleBase.GAME_OVER
	var p3 := r.avvia_con_gettone()
	_prova("A7 GAME_OVER riparte, resta 1", p3 and r.nuove == 2 and r.crediti == 1 and r.stato == RegoleBase.GIOCO,
		"partita=%s nuove=%d crediti=%d" % [str(p3), r.nuove, r.crediti])

	# ancora, 0
	r.stato = RegoleBase.GAME_OVER
	var p4 := r.avvia_con_gettone()
	_prova("A8 ancora, 0 crediti", p4 and r.nuove == 3 and r.crediti == 0,
		"partita=%s nuove=%d crediti=%d" % [str(p4), r.nuove, r.crediti])

	# poi non parte più
	r.stato = RegoleBase.GAME_OVER
	var p5 := r.avvia_con_gettone()
	_prova("A9 senza gettoni non parte più", not p5 and r.nuove == 3 and r.crediti == 0 and messaggi.size() == 2,
		"partita=%s nuove=%d crediti=%d messaggi=%d" % [str(p5), r.nuove, r.crediti, messaggi.size()])

	# segnale emesso con i numeri giusti: 1, 2, 1, 2, 1, 0
	_prova("A10 segnale crediti_cambiati", crediti_visti == [1, 2, 1, 2, 1, 0], str(crediti_visti))

	# nuova_partita() diretta non tocca i crediti
	r.crediti = 3
	r.nuova_partita()
	_prova("A11 nuova_partita diretta non tocca i crediti", r.crediti == 3 and r.nuove == 4,
		"crediti=%d nuove=%d" % [r.crediti, r.nuove])
	r.free()

	# 35 gettoni = 30 e gli ultimi falsi
	var q := RegoleFinte.new()
	var visti: Array = []
	q.crediti_cambiati.connect(func(n): visti.append(n))
	var primi_veri := true
	for i in 30:
		if not q.metti_gettone():
			primi_veri = false
	var ultimi_falsi := true
	for i in 5:
		if q.metti_gettone():
			ultimi_falsi = false
	_prova("A12 35 gettoni = 30, ultimi falsi", primi_veri and ultimi_falsi and q.crediti == 30
		and visti.size() == 30 and visti[0] == 1 and visti[29] == 30,
		"crediti=%d visti=%d" % [q.crediti, visti.size()])
	q.free()


func _parte_b() -> void:
	var m: Node = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(m)
	for i in 60:
		await get_tree().process_frame
	var regole = m.regole
	regole.salva_record = false

	m._unhandled_input(_azione("start"))
	_prova("B1 START senza gettone resta ATTESA", regole.stato == RegoleBase.ATTESA and regole.crediti == 0,
		"stato=%d crediti=%d" % [regole.stato, regole.crediti])

	m._unhandled_input(_azione("credito"))
	_prova("B2 credito -> 1 gettone", regole.crediti == 1, "crediti=%d" % regole.crediti)

	m._unhandled_input(_azione("start"))
	_prova("B3 START parte in GIOCO e crediti 0", regole.stato == RegoleBase.GIOCO and regole.crediti == 0,
		"stato=%d crediti=%d" % [regole.stato, regole.crediti])

	# GE2b: la scritta dell'attesa dipende dai gettoni (e si traduce)
	# in headless main non crea l'HUD: se ne fa uno qui, collegato alle stesse regole
	var hud := Hud.new()
	add_child(hud)
	hud.prepara(regole)
	var scritta0: String = hud.scritta_gettoni()
	_prova("B4 senza gettoni la scritta chiede il gettone", scritta0.contains("GETTONE"), scritta0)
	regole.metti_gettone()
	regole.metti_gettone()
	var scritta2: String = hud.scritta_gettoni()
	_prova("B5 con 2 gettoni: GETTONI 2 e START", regole.crediti == 2
		and scritta2.contains("GETTONI 2") and scritta2.contains("START"), "crediti=%d [%s]" % [regole.crediti, scritta2])
	Testi.lingua = "en"
	var en2: String = hud.scritta_gettoni()
	var cred: int = regole.crediti
	regole.crediti = 0
	var en0: String = hud.scritta_gettoni()
	regole.crediti = cred
	_prova("B6 in inglese: INSERT COIN e CREDITS 2 PRESS START", en0 == "INSERT COIN (5)"
		and en2.contains("CREDITS 2") and en2.contains("PRESS START"), "[%s] [%s]" % [en0, en2])
	Testi.lingua = "it"
	var largo := get_viewport().get_visible_rect().size.x
	hud._sotto.text = scritta2
	var lmin: float = hud._sotto.get_minimum_size().x
	_prova("B7 la scritta sta nello schermo", lmin <= largo, "min=%.1f schermo=%.1f" % [lmin, largo])
	regole.crediti = 0
	hud.queue_free()
	regole.salva_record = false
	m.queue_free()


func _joy(b: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	e.device = -1
	return e


func _parte_c() -> void:
	# GE2c: il gettone anche sul gamepad (Y), START resta su START
	Comandi.predefiniti()
	var y := _joy(JOY_BUTTON_Y)
	var st := _joy(JOY_BUTTON_START)
	_prova("C1 Y e' credito e non start", y.is_action_pressed("credito") and not y.is_action_pressed("start"),
		"credito=%s start=%s" % [str(y.is_action_pressed("credito")), str(y.is_action_pressed("start"))])
	_prova("C2 START e' start e non credito", st.is_action_pressed("start") and not st.is_action_pressed("credito"),
		"start=%s credito=%s" % [str(st.is_action_pressed("start")), str(st.is_action_pressed("credito"))])
	var k5 := InputEventKey.new()
	k5.physical_keycode = KEY_5
	k5.pressed = true
	var inv := InputEventKey.new()
	inv.physical_keycode = KEY_ENTER
	inv.pressed = true
	_prova("C3 tasti 5 e Invio restano", k5.is_action_pressed("credito") and inv.is_action_pressed("start"),
		"5=%s Invio=%s" % [str(k5.is_action_pressed("credito")), str(inv.is_action_pressed("start"))])

	var m: Node = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(m)
	for i in 60:
		await get_tree().process_frame
	var regole = m.regole
	regole.salva_record = false
	m._unhandled_input(_joy(JOY_BUTTON_Y))
	_prova("C4 Y a main -> 1 gettone", regole.crediti == 1, "crediti=%d" % regole.crediti)
	m._unhandled_input(_joy(JOY_BUTTON_START))
	_prova("C5 Y poi START a main -> parte in GIOCO", regole.stato == RegoleBase.GIOCO and regole.crediti == 0,
		"stato=%d crediti=%d" % [regole.stato, regole.crediti])
	regole.salva_record = false
	m.queue_free()


func _parte_d() -> void:
	# GE2d: suono del gettone dalle risorse importate (audio/effects/gettone.ogg: c'e' anche nei giochi esportati)
	_prova("D1 SUONI ha gettone", Audio.SUONI.has("gettone"))
	var s: AudioStream = Audio._suoni.get("gettone")
	_prova("D2 gettone caricato e lungo piu' di 0,5 s", s != null and s.get_length() > 0.5,
		"stream=%s durata=%s" % [str(s), str(s.get_length() if s else 0.0)])
	# i due testi del gettone passano da Testi.t
	var lingua := Testi.lingua
	Testi.lingua = "en"
	var r := RegoleFinte.new()
	var messaggi: Array = []
	r.messaggio.connect(func(a, b, d): messaggi.append([a, b]))
	r.avvia_con_gettone()
	Testi.lingua = lingua
	r.free()
	_prova("D3 messaggio gettone in inglese", messaggi.size() == 1
		and messaggi[0][0] == "NO CREDITS" and messaggi[0][1] == "INSERT COIN (5)", str(messaggi))


func _parte_e() -> void:
	# GE2e: a fine partita senza record la scritta dipende dai gettoni
	var r := RegoleFinte.new()
	r.tavolo = TavoloFisico.new(LayoutBase.descrizione())
	r.salva_record = false
	r.record = 100
	r.punti = 0
	var messaggi: Array = []
	r.messaggio.connect(func(a, b, d): messaggi.append([a, b, d]))
	r.crediti = 0
	r._fine_partita()
	_prova("E1 fine partita con 0 gettoni chiede il gettone", messaggi.size() == 1
		and messaggi[0][0] == "GAME OVER" and messaggi[0][1] == "METTI UN GETTONE (5)", str(messaggi))
	r.crediti = 1
	r.stato = RegoleBase.GIOCO
	r._fine_partita()
	_prova("E2 fine partita con 1 gettone dice premi START", messaggi.size() == 2
		and messaggi[1][0] == "GAME OVER" and messaggi[1][1] == "premi START", str(messaggi))
	r.punti = 200
	r.crediti = 0
	r.stato = RegoleBase.GIOCO
	r._fine_partita()
	_prova("E3 nuovo record resta NUOVO RECORD!", messaggi.size() == 3 and messaggi[2][1] == "NUOVO RECORD!", str(messaggi))
	r.free()


func _ready() -> void:
	_parte_a()
	await _parte_b()
	await _parte_c()
	_parte_d()
	_parte_e()
	print("==== GETTONI SEMPLICE: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
