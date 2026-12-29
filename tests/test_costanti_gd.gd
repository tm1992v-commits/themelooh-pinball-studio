# SPDX-License-Identifier: GPL-3.0-or-later
## CP16 — le costanti di VPX (SeqUpOn, LightStateBlinking, KickerCup...) negli script in GDScript.
## Avvio: godot --headless --path . res://tests/test_costanti_gd.tscn
extends Node

const MotoreGD := preload("res://addons/themelooh_pinball_studio/motore_vpx/motore_script_gd.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _motore(nomi: Array):
	var m = MotoreGD.new()
	for i in nomi.size():
		m.script_aggiungi_pezzo(str(nomi[i]), i + 1, "")
	return m


func _valore(testo: String, nomi: Array, metodo: String) -> Variant:
	var m = _motore(nomi)
	if not m.script_esegui(testo):
		return null
	return m._istanza.call(metodo)


func _ready() -> void:
	# 1) const e = [SeqUpOn, SeqAllOff] compila
	var m = _motore([])
	var err: String = m.controlla("const e = [SeqUpOn, SeqAllOff]\nfunc f():\n\treturn e[0]\n", [])
	_prova("1 const e = [SeqUpOn, SeqAllOff] compila", err == "", err)
	# 2) SeqUpOn vale 1
	var v = _valore("func f():\n\treturn SeqUpOn\n", [], "f")
	_prova("2 SeqUpOn vale 1", v == 1, "valore %s" % str(v))
	# 3) LightStateBlinking vale 2, anche scritto lightstateblinking
	var v1 = _valore("func f():\n\treturn LightStateBlinking\n", [], "f")
	var v2 = _valore("func f():\n\treturn lightstateblinking\n", [], "f")
	_prova("3 LightStateBlinking vale 2 (e lightstateblinking vale 2)", v1 == 2 and v2 == 2, "%s / %s" % [str(v1), str(v2)])
	# 4) un pezzo chiamato KickerCup vince sulla costante
	var m4 = _motore(["KickerCup"])
	var err4: String = m4.controlla("func f():\n\tKickerCup = 1\n", ["KickerCup"])
	var c4: Array = m4._costanti_usate("KickerCup = 1\n", {})
	var v4 = _valore("func f():\n\tKickerCup = 1\n\treturn KickerCup\n", ["KickerCup"], "f")
	_prova("4 il pezzo KickerCup vince sulla costante", c4.is_empty() and err4 == "" and v4 == 1,
		"costanti %s errore [%s] valore %s" % [str(c4), err4, str(v4)])
	# 5) una var SeqUpOn = 5 dell'utente resta 5
	var v5 = _valore("var SeqUpOn = 5\nfunc f():\n\treturn SeqUpOn\n", [], "f")
	_prova("5 var SeqUpOn = 5 resta 5", v5 == 5, "valore %s" % str(v5))
	# 6) una parola inventata SeqPippo dà ancora errore alla riga giusta
	var err6: String = _motore([]).controlla("const a = SeqUpOn\nfunc f():\n\treturn SeqPippo\n", [])
	_prova("6 SeqPippo: errore alla riga 3", err6.contains("riga 3:") and err6.contains("SeqPippo"), err6)
	# 7) uno script senza costanti dà _costanti_usate vuoto
	var c7: Array = m._costanti_usate("func f():\n\treturn 1\n", {})
	_prova("7 script senza costanti: _costanti_usate vuoto", c7.is_empty(), str(c7))
	# 8-12) D39: i nomi dichiarati nello script non sono costanti VPX da sostituire
	var casi_d39 := [
		["8 enum SeqUpOn { A, B }", "enum SeqUpOn { A, B }\nfunc f():\n\treturn 1\n"],
		["9 enum senza nome", "enum { SeqUpOn, SeqDownOn }\nfunc f():\n\treturn SeqUpOn\n"],
		["10 signal SeqUpOn", "signal SeqUpOn\nfunc f():\n\tpass\n"],
		["11 @export var SeqUpOn", "@export var SeqUpOn := 3\nfunc f():\n\treturn SeqUpOn\n"],
		["12 class SeqUpOn", "class SeqUpOn:\n\tvar a = 1\nfunc f():\n\tpass\n"],
	]
	for c in casi_d39:
		var e: String = _motore([]).controlla(str(c[1]), [])
		_prova(str(c[0]), e == "", e)

	print("==== COSTANTI GD: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(falliti)
