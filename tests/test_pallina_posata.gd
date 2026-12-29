# SPDX-License-Identifier: GPL-3.0-or-later
# D33: prova che posa_palline() crea le palline dei pezzi «ball» nell'editor.
extends Node

class FisicaFinta:
	var palline: Array = []
	var chiamate: Array = []
	func nuova_pallina(p, v, r, m):
		var o := RefCounted.new()
		palline.append(o)
		chiamate.append({"p": p, "v": v, "r": r, "m": m, "o": o})
		return o

var ok := 0
var falliti := 0

func _verifica(cond: bool, nome: String) -> void:
	if cond:
		ok += 1
	else:
		falliti += 1
		print("FALLITO: " + nome)

func _nuovo_script():
	return load("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd").new()

func _ready() -> void:
	var pezzo_ball := {"nome": "Ball1", "tipo": "Ball", "dati": {"center": {"x": 100.0, "y": 200.0, "z": 40.0}, "radius": 30.0, "mass": 2.5}, "valori": {}}
	var pezzo_flip := {"nome": "Flipper1", "tipo": "Flipper", "dati": {}, "valori": {}}

	# 1) un pezzo ball -> 1 pallina con posizione, raggio e massa giusti
	var s = _nuovo_script()
	var ff := FisicaFinta.new()
	s._fisica = ff
	s._pezzi = {7: pezzo_ball, 3: pezzo_flip}
	s._ordine_pezzi = [3, 7]
	var n: int = s.posa_palline()
	_verifica(n == 1, "n=1")
	_verifica(ff.palline.size() == 1, "1 pallina")
	var ch: Dictionary = ff.chiamate[0] if ff.chiamate.size() > 0 else {}
	_verifica(ch.get("p", Vector3.ZERO) == Vector3(100.0, 200.0, 40.0), "posizione")
	_verifica(ch.get("p", Vector3.ONE).z == 40.0, "z = center.z")
	_verifica(is_equal_approx(float(ch.get("r", 0.0)), 30.0), "raggio")
	_verifica(is_equal_approx(float(ch.get("m", 0.0)), 2.5), "massa")
	# 4) _parte_palline[parte] e' quella pallina
	_verifica(s._parte_palline.get(7, null) == ch.get("o", null), "_parte_palline[7]")
	_verifica(s._palline_parte.get(ch.get("o", null), -1) == 7, "_palline_parte[o] == 7")

	# 2) chiamata due volte -> resta 1
	var n2: int = s.posa_palline()
	_verifica(n2 == 0 and ff.palline.size() == 1, "doppia chiamata resta 1")

	# 3) nessun pezzo ball -> 0
	var s2 = _nuovo_script()
	var ff2 := FisicaFinta.new()
	s2._fisica = ff2
	s2._pezzi = {3: pezzo_flip}
	s2._ordine_pezzi = [3]
	_verifica(s2.posa_palline() == 0 and ff2.palline.size() == 0, "nessun ball -> 0")

	# 5) _fisica null -> 0
	var s3 = _nuovo_script()
	s3._fisica = null
	s3._pezzi = {7: pezzo_ball}
	s3._ordine_pezzi = [7]
	_verifica(s3.posa_palline() == 0, "_fisica null -> 0")

	print("==== PALLINA POSATA: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
