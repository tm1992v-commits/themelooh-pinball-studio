# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA M1: gli FPS si scelgono dal menu (60/55/50); la scelta vale subito e resta salvata;
## un valore fuori dai tre non cambia nulla; main.gd accende fps_fissi solo su mobile o con --fps_automatici.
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


func _ready() -> void:
	await get_tree().process_frame
	var prima = Parametri.valore("grafica", "fps_massimi", 60)
	# menu costruito una volta sola, senza aprire altre pagine
	var r := RegoleFinte.new()
	var t := TavoloFinto.new()
	r.tavolo = t
	var v := VistaFinta.new()
	v.desc = {"titolo": "TAVOLO DI PROVA", "nome": "prova_fps"}
	var m := MenuGioco.new()
	add_child(m)
	m.prepara(v, r)
	m.apri()
	await get_tree().process_frame
	if not OS.has_feature("web"):
		var testi := ""
		for b in m.pulsanti_visibili():
			testi += (b as Button).text + "|"
		_prova("riga FPS nel menu (60/55/50)", testi.contains("60 FPS") and testi.contains("55 FPS") and testi.contains("50 FPS"), testi)
	MenuGioco.imposta_fps(50)
	_prova("imposta_fps(50): Engine.max_fps 50", Engine.max_fps == 50, str(Engine.max_fps))
	_prova("imposta_fps(50): Parametri 50", int(Parametri.valore("grafica", "fps_massimi", 60)) == 50, str(Parametri.valore("grafica", "fps_massimi", 60)))
	MenuGioco.imposta_fps(55)
	_prova("imposta_fps(55): Engine.max_fps 55", Engine.max_fps == 55, str(Engine.max_fps))
	_prova("imposta_fps(55): Parametri 55", int(Parametri.valore("grafica", "fps_massimi", 60)) == 55, str(Parametri.valore("grafica", "fps_massimi", 60)))
	MenuGioco.imposta_fps(60)
	_prova("imposta_fps(60): Engine.max_fps 60", Engine.max_fps == 60, str(Engine.max_fps))
	_prova("imposta_fps(60): Parametri 60", int(Parametri.valore("grafica", "fps_massimi", 60)) == 60, str(Parametri.valore("grafica", "fps_massimi", 60)))
	MenuGioco.imposta_fps(7)
	_prova("imposta_fps(7): resta 60", Engine.max_fps == 60 and int(Parametri.valore("grafica", "fps_massimi", 60)) == 60, str(Engine.max_fps) + " / " + str(Parametri.valore("grafica", "fps_massimi", 60)))
	var testo := FileAccess.get_file_as_string("res://addons/themelooh_pinball_studio/motore/main.gd")
	var condizione_ok := false
	var riga_trovata := ""
	for riga in testo.split("\n"):
		if riga.contains("Engine.max_fps > 0") and riga.contains("fps_automatici") and riga.contains("mobile") and riga.contains('"web"'):
			condizione_ok = true
			riga_trovata = riga
	_prova("main.gd: condizione con mobile e fps_automatici", condizione_ok, riga_trovata)
	Parametri.imposta("grafica", "fps_massimi", prima)
	m.chiudi()
	m.free()
	v.free()
	t.free()
	r.free()
	get_tree().paused = false
	print("\n==== FPS MENU: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
