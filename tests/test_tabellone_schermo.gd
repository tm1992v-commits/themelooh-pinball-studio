# SPDX-License-Identifier: GPL-3.0-or-later
## Prova TB6: schermo del tabellone a puntini (tavolozza, formati, aggiornamenti, imposta, shader).
extends Node

const Schermo := preload("res://addons/themelooh_pinball_studio/grafica/tabellone/schermo.gd")
const SHADER := "res://addons/themelooh_pinball_studio/grafica/tabellone/punti.gdshader"
const TABELLA := [
	[0, 63, 63, 63],
	[31, 255, 125, 83],
	[63, 255, 151, 95],
	[95, 255, 169, 105],
	[127, 255, 184, 112],
	[159, 255, 196, 119],
	[191, 255, 207, 126],
	[223, 255, 218, 132],
	[255, 255, 227, 137],
]

var ok := 0
var falliti := 0

func _verifica(nome: String, condizione: bool, dettaglio := "") -> void:
	if condizione:
		ok += 1
	else:
		falliti += 1
		print("FALLITO: %s %s" % [nome, dettaglio])

func _ready() -> void:
	_prova_shader()
	var s = Schermo.new()
	_prova_tavolozza(s)
	_prova_colore_da_numero()
	_prova_aggiorna(s)
	_prova_imposta(s)
	print("==== TABELLONE SCHERMO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)

func _prova_shader() -> void:
	var sh = load(SHADER)
	_verifica("shader caricato", sh is Shader)
	if not (sh is Shader):
		return
	var nomi: Array = []
	for u in sh.get_shader_uniform_list():
		nomi.append(u.get("name", ""))
	for atteso in ["punti", "tavolozza", "colori", "tinta", "forza", "fusione"]:
		_verifica("uniform %s" % atteso, atteso in nomi, str(nomi))

func _prova_tavolozza(s) -> void:
	var t = s.materiale.get_shader_parameter("tavolozza")
	_verifica("tavolozza creata subito", t is Texture2D)
	if not (t is Texture2D):
		return
	var img: Image = t.get_image()
	_verifica("tavolozza 256x1", img.get_width() == 256 and img.get_height() == 1)
	for riga in TABELLA:
		var c: Color = img.get_pixel(int(riga[0]), 0)
		var r := c.r * 255.0
		var g := c.g * 255.0
		var b := c.b * 255.0
		var buono := absf(r - riga[1]) <= 2.0 and absf(g - riga[2]) <= 2.0 and absf(b - riga[3]) <= 2.0
		_verifica("tavolozza livello %d" % riga[0], buono, "%.1f,%.1f,%.1f" % [r, g, b])

func _prova_colore_da_numero() -> void:
	var c: Color = Schermo.colore_da_numero(255 + 128 * 256 + 64 * 65536)
	_verifica("colore_da_numero", absf(c.r - 1.0) < 0.01 and absf(c.g - 128.0 / 255.0) < 0.01 and absf(c.b - 64.0 / 255.0) < 0.01,
		"%.3f,%.3f,%.3f" % [c.r, c.g, c.b])

func _floats(valori: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(valori.size() * 4)
	for i in valori.size():
		b.encode_float(i * 4, float(valori[i]))
	return b

func _prova_aggiorna(s) -> void:
	# formato sconosciuto, dati corti, misure <= 0: false e niente toccato
	_verifica("formato 3 rifiutato", s.aggiorna({"larghezza": 2, "altezza": 2, "formato": 3, "frame_id": 1, "dati": PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])}) == false)
	_verifica("dati corti rifiutati", s.aggiorna({"larghezza": 2, "altezza": 2, "formato": 1, "frame_id": 1, "dati": _floats([1.0, 2.0])}) == false)
	_verifica("misura zero rifiutata", s.aggiorna({"larghezza": 0, "altezza": 2, "formato": 1, "frame_id": 1, "dati": PackedByteArray()}) == false)
	_verifica("niente toccato dopo rifiuti", s.frame_id == -1 and s.texture == null and s.aggiornamenti == 0)

	# formato 1: float 0.0..1.0 -> L8
	var dati1: PackedByteArray = _floats([1.0, 0.0, 0.5, 31.0 / 255.0, 96.0 / 255.0, 200.0 / 255.0, 12.0 / 255.0, 40.0 / 255.0])
	var buono1: bool = s.aggiorna({"larghezza": 4, "altezza": 2, "formato": 1, "frame_id": 10, "dati": dati1})
	_verifica("aggiorna formato 1", buono1)
	_verifica("misure formato 1", s.larghezza == 4 and s.altezza == 2 and s.formato == 1 and s.frame_id == 10)
	_verifica("contatore formato 1", s.aggiornamenti == 1)
	_verifica("uniform punti", s.materiale.get_shader_parameter("punti") == Vector2(4, 2))
	_verifica("uniform colori falso", s.materiale.get_shader_parameter("colori") == false)
	if s.texture != null:
		var im: Image = s.texture.get_image()
		_verifica("texture L8 4x2", im.get_width() == 4 and im.get_height() == 2)
		_verifica("livello 1.0 in L8", absf(im.get_pixel(0, 0).r * 255.0 - 255.0) <= 2.0, str(im.get_pixel(0, 0).r * 255.0))
		_verifica("livello 0.0 in L8", absf(im.get_pixel(1, 0).r * 255.0 - 0.0) <= 2.0, str(im.get_pixel(1, 0).r * 255.0))
		_verifica("livello 0.5 in L8", absf(im.get_pixel(2, 0).r * 255.0 - 127.5) <= 2.0, str(im.get_pixel(2, 0).r * 255.0))
	else:
		_verifica("texture creata", false)

	# stesso frame e stessa misura: false
	var vecchia = s.texture
	_verifica("stesso frame false", s.aggiorna({"larghezza": 4, "altezza": 2, "formato": 1, "frame_id": 10, "dati": dati1}) == false)
	_verifica("stesso frame non conta", s.aggiornamenti == 1)

	# nuovo frame stessa misura e formato
	var dati2: PackedByteArray = _floats([0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8])
	_verifica("nuovo frame stesso formato", s.aggiorna({"larghezza": 4, "altezza": 2, "formato": 1, "frame_id": 11, "dati": dati2}) == true)
	_verifica("contatore nuovo frame", s.aggiornamenti == 2)
	if DisplayServer.get_name() == "headless":
		_verifica("headless ricrea la texture", s.texture != vecchia and s.aggiornamenti_sul_posto == 0)
	else:
		_verifica("sul posto senza ricreare", s.texture == vecchia and s.aggiornamenti_sul_posto == 1)

	# formato 2: RGB8, 2x2
	var rgb := PackedByteArray([255, 0, 0, 0, 255, 0, 0, 0, 255, 128, 128, 128])
	_verifica("aggiorna formato 2", s.aggiorna({"larghezza": 2, "altezza": 2, "formato": 2, "frame_id": 12, "dati": rgb}) == true)
	_verifica("misure formato 2", s.larghezza == 2 and s.altezza == 2 and s.formato == 2)
	_verifica("uniform colori vero", s.materiale.get_shader_parameter("colori") == true)
	_verifica("contatore formato 2", s.aggiornamenti == 3)
	if s.texture != null:
		var im2: Image = s.texture.get_image()
		_verifica("texture RGB 2x2", im2.get_width() == 2 and im2.get_height() == 2)
		_verifica("pixel rosso", im2.get_pixel(0, 0).r > 0.98 and im2.get_pixel(0, 0).g < 0.02)

func _prova_imposta(s) -> void:
	var cambi := [s._toccamenti]
	s.imposta(Color(1.0, 0.5, 0.25), 1.5, 2, 0.3)
	_verifica("imposta tinta", s.materiale.get_shader_parameter("tinta") == Color(1.0, 0.5, 0.25))
	_verifica("imposta forza", is_equal_approx(float(s.materiale.get_shader_parameter("forza")), 1.5))
	_verifica("imposta fusione", is_equal_approx(float(s.materiale.get_shader_parameter("fusione")), 0.3))
	_verifica("stile 2 grande", is_equal_approx(float(s.materiale.get_shader_parameter("scala")), 1.2))
	var t2 = s.materiale.get_shader_parameter("tavolozza")
	_verifica("tavolozza stile 2 cambiata", t2 is Texture2D and t2.get_image().get_pixel(255, 0).r > 0.95 and t2.get_image().get_pixel(255, 0).g < 0.4)
	var dopo_primo: int = s._toccamenti
	_verifica("imposta ha toccato il materiale", dopo_primo > cambi[0], str(dopo_primo))
	s.imposta(Color(1.0, 0.5, 0.25), 1.5, 2, 0.3)
	_verifica("imposta non ripete", s._toccamenti == dopo_primo, "%d -> %d" % [dopo_primo, s._toccamenti])
	s.imposta(Color(1.0, 0.5, 0.25), 0.75, 2, 0.3)
	_verifica("imposta cambia forza", s._toccamenti > dopo_primo)
	s.imposta(Color(1.0, 0.5, 0.25), 0.75, 1, 0.3)
	_verifica("stile 1 piccolo", is_equal_approx(float(s.materiale.get_shader_parameter("scala")), 1.0))
	s.imposta(Color(1.0, 0.5, 0.25), 0.75, 5, 0.3)
	var t5 = s.materiale.get_shader_parameter("tavolozza")
	_verifica("stile 5 bianco piccolo", is_equal_approx(float(s.materiale.get_shader_parameter("scala")), 1.0)
		and t5 is Texture2D and t5.get_image().get_pixel(255, 0).g > 0.95)
	s.imposta(Color(1.0, 0.5, 0.25), 0.75, 6, 0.3)
	_verifica("stile 6 bianco grande", is_equal_approx(float(s.materiale.get_shader_parameter("scala")), 1.2))
