# SPDX-License-Identifier: GPL-3.0-or-later
## Luci della cottura PRO: FotoLuciVPX e LuciPro su un tavolo grigio di 200 x 200 (28/12/2026). Senza finestra.
extends Node

const LATO := 200
var ok := 0
var no := 0


func prova(giusto: bool, testo: String) -> void:
	if giusto:
		ok += 1
	else:
		no += 1
		print("FALLITO: ", testo)


func _scena(grigio: int, bagliore: float) -> Dictionary:
	var d := PackedByteArray()
	d.resize(LATO * LATO * 4)
	for i in LATO * LATO:
		for k in 3:
			d[i * 4 + k] = grigio
		d[i * 4 + 3] = 255
	var lontano := PackedFloat32Array()
	lontano.resize(LATO * LATO)
	lontano.fill(130000.0 * 1.001)
	var passa := PackedByteArray()
	passa.resize(LATO * LATO)
	passa.fill(255)
	return {"camera": {"w": LATO, "h": LATO, "k": 1.0, "cx": 100.0, "cy": 100.0, "cz": 130000.0}, "lineare": d, "opaca": lontano,
		"tutto": lontano.duplicate(), "passa": passa, "tono": 0, "esposizione": 1.0, "bagliore": bagliore}


func _luce(p: Dictionary = {}) -> Dictionary:
	var q := {"$type": "light", "name": "L", "center": {"x": 100.0, "y": 100.0}, "radius": 40.0, "falloff_power": 2.0, "intensity": 1.0,
		"color": 0xFFFFFF, "color2": 0xFFFFFF, "bulb_light": true, "bulb_halo_height": 0.0, "height": 0.0, "modulate_vs_add": 0.0, "dragpoints": []}
	for c in [[70, 70], [130, 70], [130, 130], [70, 130]]:
		q["dragpoints"].append({"center": {"x": float(c[0]), "y": float(c[1])}, "smooth": false})
	q.merge(p, true)
	return q


func _scatta(scena: Dictionary, p: Dictionary) -> Dictionary:
	var geo = GeometriaVPX.new()
	geo.tavolo({"left": 0.0, "top": 0.0, "right": 200.0, "bottom": 200.0})
	var c = FotoLuciVPX.new()
	c.prepara(scena)
	return c.luce(LuciPro.descrivi(geo, p, {}, 200.0, 200.0))


func _punto(f: Dictionary, x: int, y: int) -> int:
	var im: Image = f["immagine"]
	var q := Vector2i(x - int(f["x"]), y - int(f["y"]))
	return im.get_pixelv(q).r8 if Rect2i(Vector2i.ZERO, im.get_size()).has_point(q) else 0


func _ready() -> void:
	# 1) al centro: tavolo nero, luce bianca di intensità 1 -> curva Reinhard di VPX: 1·(1·0,25+1)/(1+1) = 0,625 -> sRGB 207
	var n: Dictionary = _scatta(_scena(0, 0.0), _luce())["nucleo"]
	prova(absi(_punto(n, 100, 100) - 207) <= 4, "1) valore al centro: %d" % _punto(n, 100, 100))
	# 2) fuori dal poligono niente, e verso il bordo si spegne
	prova(int(n["x"]) >= 69 and int(n["x"]) + int(n["w"]) <= 132 and _punto(n, 80, 100) < _punto(n, 95, 100), "2) resta nel poligono e cala")
	# 3) un pezzo pieno davanti la nasconde, metà di una plastica la dimezza (in lineare)
	var s := _scena(0, 0.0)
	var vicino: PackedFloat32Array = s["opaca"].duplicate()
	for i in LATO * LATO:
		if i % LATO < 100:
			vicino[i] = 129900.0
	s["opaca"] = vicino
	n = _scatta(s, _luce())["nucleo"]
	prova(_punto(n, 95, 100) == 0 and _punto(n, 105, 100) > 100, "3) nascosta dal pezzo pieno")
	s = _scena(0, 0.0)
	s["tutto"] = vicino
	var meta := PackedByteArray()
	meta.resize(LATO * LATO)
	meta.fill(127)
	s["passa"] = meta
	n = _scatta(s, _luce())["nucleo"]
	prova(_punto(n, 95, 100) > 0 and _punto(n, 95, 100) < _punto(n, 105, 100), "4) attenuata dalla plastica")
	# 5) il bagliore c'è solo se il tavolo lo vuole, ed esce dal poligono
	var forte := _luce({"intensity": 200.0})
	prova(not _scatta(_scena(40, 0.0), forte).has("alone"), "5) senza bagliore niente alone")
	var a: Dictionary = _scatta(_scena(40, 1.0), forte).get("alone", {})
	prova(not a.is_empty() and int(a["w"]) > 62 and int(a["w"]) == a["immagine"].get_width() * 4, "6) alone più largo della luce, a un quarto")
	# 7) quali luci si fotografano
	prova(LuciPro.buona(_luce()) and not LuciPro.buona(_luce({"visible": false})) and not LuciPro.buona(_luce({"color": 0, "color2": 0})), "7) scelta delle luci")
	# 8) la libreria della fisica ha già una LuciVPX: la nostra non deve prenderne il nome
	prova(ClassDB.class_exists("LuciVPX") and ClassDB.class_has_method("LuciVPX", "stato"), "8) LuciVPX del gioco intatta")
	print("==== LUCI PRO: %d OK, %d FALLITI ====" % [ok, no])
	get_tree().quit(1 if no else 0)
