# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA: GuidaComandi, la guida ai comandi disegnata sopra il tavolo.
##   1) i tasti sono tradotti in italiano (lancio = Spazio, start = Invio) e senza pulsanti del joystick;
##   2) le ZONE coprono tutto lo schermo (somma delle aree = 1.0) e ognuna ha rett / titolo / azione;
##   3) azione_in() dà l'azione giusta nel centro di ogni zona e "" fuori schermo;
##   4) il nodo si aggiunge all'albero a 600x1024 e a 1280x720 e dopo due fotogrammi non dà errori.
## Avvio: godot --headless --path . res://tests/test_guida_comandi.tscn
extends Node

const Guida := preload("res://addons/themelooh_pinball_studio/interfaccia/guida_comandi.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _ready() -> void:
	await get_tree().process_frame
	var g: Control = Guida.new()

	var t_lancio: String = g.tasti("lancio")
	_prova("tasti(\"lancio\") = %s contiene Spazio" % t_lancio, "Spazio" in t_lancio, t_lancio)
	var t_start: String = g.tasti("start")
	_prova("tasti(\"start\") = %s contiene Invio" % t_start, "Invio" in t_start, t_start)

	# Nessun pulsante del joystick in nessuna azione delle ZONE.
	var con_pulsante := ""
	var azioni_viste := 0
	for zona in Guida.ZONE:
		var azione: String = zona["azione"]
		azioni_viste += 1
		var t: String = g.tasti(azione)
		if "Pulsante" in t:
			con_pulsante += "%s: %s  " % [azione, t]
	_prova("nessun Pulsante nelle azioni delle ZONE (%d azioni)" % azioni_viste, con_pulsante.is_empty(), con_pulsante)

	# Somma delle aree delle ZONE = 1.0 (coprono tutto lo schermo).
	var somma := 0.0
	var forma_ok := true
	for zona in Guida.ZONE:
		if not (zona.get("rett") is Rect2 and zona.get("titolo") is String and zona.get("azione") is String):
			forma_ok = false
		var r: Rect2 = zona["rett"]
		somma += r.size.x * r.size.y
	_prova("ZONE: forma dei dizionari (rett, titolo, azione)", forma_ok)
	_prova("ZONE: le aree coprono tutto lo schermo (somma = %.4f)" % somma, absf(somma - 1.0) < 0.0001, str(somma))

	# azione_in(): nel centro di ogni zona dà la sua azione, fuori dallo schermo "".
	var dim := Vector2(1280.0, 720.0)
	var centro_ok := true
	var centro_err := ""
	for zona in Guida.ZONE:
		var r: Rect2 = zona["rett"]
		var p := Vector2((r.position.x + r.size.x * 0.5) * dim.x, (r.position.y + r.size.y * 0.5) * dim.y)
		var a: String = Guida.azione_in(p, dim)
		if a != zona["azione"]:
			centro_ok = false
			centro_err += "atteso %s, avuto %s a %s  " % [zona["azione"], a, p]
	_prova("azione_in() nel centro di ogni zona dà la sua azione", centro_ok, centro_err)
	var fuori: bool = Guida.azione_in(Vector2(-5.0, -5.0), dim) == "" and Guida.azione_in(dim + Vector2(5.0, 5.0), dim) == ""
	_prova("azione_in() fuori schermo = \"\"", fuori)

	# Il nodo entra nell'albero a due misure diverse: dopo due fotogrammi deve essere vivo e senza errori.
	g.free()
	var primo: bool = await _prova_nodo(600.0, 1024.0)
	_prova("nodo 600x1024 aggiunto all'albero: dopo due fotogrammi nessun errore", primo)
	var secondo: bool = await _prova_nodo(1280.0, 720.0)
	_prova("nodo 1280x720 aggiunto all'albero: dopo due fotogrammi nessun errore", secondo)

	print("RISULTATO ok=%d falliti=%d" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)


func _prova_nodo(larghezza: float, altezza: float) -> bool:
	var g: Control = Guida.new()
	g.size = Vector2(larghezza, altezza)
	add_child(g)
	for i in 2:
		await get_tree().process_frame
	var bene := is_instance_valid(g) and g.is_inside_tree() and g.mouse_filter == Control.MOUSE_FILTER_IGNORE
	if bene:
		# rimisura il nodo: «resized» deve rifare il disegno senza errori
		g.size = Vector2(larghezza * 0.5, altezza * 0.5)
		for i in 2:
			await get_tree().process_frame
		bene = is_instance_valid(g) and g.is_inside_tree()
	g.queue_free()
	await get_tree().process_frame
	return bene
