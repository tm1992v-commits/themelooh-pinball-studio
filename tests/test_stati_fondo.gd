# SPDX-License-Identifier: GPL-3.0-or-later
## Stati del fondo (26/12/2026): grafica/stati_fondo.gd legge stati.json della cottura e passa da una foto del tavolo all'altra.
## Avvio: godot --headless --path . res://tests/test_stati_fondo.tscn
extends Node
const FILE := "res://addons/themelooh_pinball_studio/grafica/stati_fondo.gd"
var ok := 0
var falliti := 0
var vere := {}

func _valuta(e: String):
	return "-1" if vere.get(e, false) else "0"

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://prova_stati")
	for n in ["fondo", "notte", "rosso"]:
		Image.create_empty(8, 8, false, Image.FORMAT_RGBA8).save_png("user://prova_stati/%s.png" % n)
	var f := FileAccess.open("user://prova_stati/stati.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"passaggio": 1.0, "stati": [{"nome": "rosso", "foto": "rosso.png", "quando": "R"}, {"nome": "notte", "foto": "notte.png", "quando": "N", "tinte": {"figura": [0.5, 0.4, 0.3], "ignota": [0, 0, 0]}}, {"nome": "rotto", "foto": "manca.png", "quando": "X"}]}))
	f.close()
	if not ResourceLoader.exists(FILE):
		_prova("il file esiste", false)
		return _fine()
	var s = load(FILE).new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_quad_copia.gdshader")
	add_child(s)
	s.set_process(false)
	_prova("carica solo gli stati con la foto", s.prepara("user://prova_stati/stati.json", ImageTexture.create_from_image(Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)), mat, _valuta) == 2)
	s.avanza(0.3)
	_prova("nessuna condizione vera: fondo normale", s.stato == "" and s.peso() == 1.0, s.stato)
	vere = {"N": true}
	s.avanza(0.3)
	_prova("la condizione vera sceglie lo stato", s.stato == "notte", s.stato)
	s.avanza(0.2)
	_prova("il passaggio e' graduale", s.peso() > 0.0 and s.peso() < 1.0, str(s.peso()))
	vere = {"N": true, "R": true}
	s.avanza(0.25)
	_prova("un passaggio iniziato finisce prima del prossimo", s.stato == "notte", s.stato)
	for i in 8:
		s.avanza(0.3)
	_prova("vince il primo della lista", s.stato == "rosso" and s.peso() == 1.0, s.stato)
	_prova("lo shader riceve la foto", mat.get_shader_parameter("stato_b") != null and mat.get_shader_parameter("peso") == 1.0)
	vere = {}
	for i in 8:
		s.avanza(0.3)
	_prova("si torna al fondo normale", s.stato == "", s.stato)
	# tinte: le scene animate prendono la luce dello stato, con lo stesso passaggio graduale
	var figura := Sprite2D.new()
	add_child(figura)
	if not s.has_method("tinge"):
		_prova("tinge le scene", false)
	else:
		s.tinge(func(n): return figura if n == "figura" else null)
		vere = {"N": true}
		s.avanza(0.3)
		s.avanza(0.5)
		_prova("tinta a meta' passaggio", figura.modulate.r < 0.99 and figura.modulate.r > 0.51, str(figura.modulate))
		s.avanza(1.0)
		_prova("tinta piena", figura.modulate.is_equal_approx(Color(0.5, 0.4, 0.3)), str(figura.modulate))
		vere = {}
		s.avanza(0.3)
		s.avanza(1.1)
		_prova("si torna al colore di sempre", figura.modulate.is_equal_approx(Color.WHITE), str(figura.modulate))
	_fine()

func _fine() -> void:
	print("ESITO: %d OK, %d falliti" % [ok, falliti])
	get_tree().quit(1 if falliti else 0)
