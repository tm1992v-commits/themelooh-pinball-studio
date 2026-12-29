# SPDX-License-Identifier: GPL-3.0-or-later
## Prove di DecalPro (forma della decalcomania della cottura PRO).
## Avvio: godot --headless --path . res://tests/test_decal_pro.tscn (e con finestra: --audio-driver Dummy)
extends Node

const D = preload("res://addons/themelooh_pinball_studio/cottura_pro/decal_pro.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _immagine(rot: float) -> Dictionary:
	return {"$type": "decal", "name": "foto", "type": 1, "sizing_type": 2, "visible": true,
		"center": {"x": 435.0, "y": 1350.0}, "width": 200.0, "height": 60.0, "rotation": rot,
		"image": "foto.png", "material": "m1", "font": {"name": "Arial", "size": 142500, "weight": 400, "italic": false}}


func _ready() -> void:
	await get_tree().process_frame

	_prova("parole(\"a  b\\nc\") = 3", D.parole("a  b\nc").size() == 3, str(D.parole("a  b\nc")))

	var p: Dictionary = _immagine(0.0)
	var mis: Vector2 = D.misura(p, {}, 0, 0)
	_prova("sizing_type 2: misura (200, 60)", mis.is_equal_approx(Vector2(200, 60)), str(mis))
	var r: Dictionary = D.fai(self, p, 10.0, 0, 0)
	var f: Dictionary = r["forma"]
	var v: PackedVector3Array = f["vertici"]
	_prova("non girata: A = (335, 1320, 10.2)", v[0].is_equal_approx(Vector3(335, 1320, 10.2)), str(v[0]))
	_prova("non girata: C = (535, 1380, 10.2)", v[2].is_equal_approx(Vector3(535, 1380, 10.2)), str(v[2]))
	_prova("forma: indici e immagine", f["indici"] == PackedInt32Array([0, 1, 2, 0, 2, 3]) and f["immagine"] == "foto.png",
		"%s %s" % [str(f["indici"]), str(f["immagine"])])

	var v90: PackedVector3Array = D.fai(self, _immagine(90.0), 10.0, 0, 0)["forma"]["vertici"]
	var xmin := 1e9
	var xmax := -1e9
	var ymin := 1e9
	var ymax := -1e9
	for q in v90:
		xmin = minf(xmin, q.x)
		xmax = maxf(xmax, q.x)
		ymin = minf(ymin, q.y)
		ymax = maxf(ymax, q.y)
	_prova("girata 90: larga 60, alta 200", is_equal_approx(xmax - xmin, 60.0) and is_equal_approx(ymax - ymin, 200.0),
		"larga %s alta %s" % [str(xmax - xmin), str(ymax - ymin)])

	var p1: Dictionary = _immagine(0.0)
	p1["sizing_type"] = 1
	p1["width"] = 10.0
	var m1: Vector2 = D.misura(p1, {}, 128, 64)
	_prova("sizing_type 1, 128x64, height 60: (120, 60)", m1.is_equal_approx(Vector2(120, 60)), str(m1))

	var pb: Dictionary = _immagine(0.0)
	_prova("buona vera per l'immagine", D.buona(pb))
	pb["visible"] = false
	_prova("buona falsa con visible falso", not D.buona(pb))
	pb = _immagine(0.0)
	pb["desktop_backdrop"] = true
	_prova("buona falsa con desktop_backdrop", not D.buona(pb))
	var pt: Dictionary = _immagine(0.0)
	pt["type"] = 0
	pt["text"] = "   \n"
	_prova("buona falsa con testo vuoto", not D.buona(pt))

	var pv := {"$type": "decal", "name": "verticale", "type": 0, "sizing_type": 1, "visible": true,
		"center": {"x": 200.0, "y": 300.0}, "width": 10.0, "height": 30.0, "rotation": 0.0,
		"text": "A B", "vertical_text": true, "color": 0, "image": "", "material": "",
		"font": {"name": "Arial", "size": 14250, "weight": 400, "italic": false}}
	var mv: Vector2 = D.misura(pv, {}, 0, 0)
	var atteso := 3.0 * 14250.0 / 2545.0
	_prova("verticale \"A B\" sizing 1: alta 3 * size / 2545",
		is_equal_approx(mv.y, atteso) and is_equal_approx(mv.x, 10.0),
		"%s atteso alta %s" % [str(mv), str(atteso)])

	if DisplayServer.get_name() == "headless":
		print("SALTATI (headless): testo FABBRICA in immagine")
	else:
		var pt2 := {"$type": "decal", "name": "scritta", "type": 0, "sizing_type": 0, "visible": true,
			"center": {"x": 200.0, "y": 300.0}, "width": 100.0, "height": 30.0, "rotation": 0.0,
			"text": "FABBRICA", "vertical_text": false, "color": 0, "image": "", "material": "",
			"font": {"name": "Arial", "size": 14250, "weight": 400, "italic": false}}
		var rr: Dictionary = D.fai(self, pt2, 0.0, 0, 0)
		var img: Image = rr["testo"]
		if img == null:
			_prova("testo FABBRICA: immagine", false, "immagine null")
		else:
			var neri := 0
			var bianchi := 0
			for y in img.get_height():
				for x in img.get_width():
					var c: Color = img.get_pixel(x, y)
					if c.r < 0.16 and c.g < 0.16 and c.b < 0.16:
						neri += 1
					elif c.r > 0.84 and c.g > 0.84 and c.b > 0.84:
						bianchi += 1
			_prova("testo FABBRICA: pixel neri e bianchi", neri > 0 and bianchi > 0, "neri %d bianchi %d" % [neri, bianchi])
			_prova("testo FABBRICA: larga > alta", img.get_width() > img.get_height(),
				"%d x %d" % [img.get_width(), img.get_height()])
		var rv: Dictionary = D.fai(self, pv, 0.0, 0, 0)
		var iv: Image = rv["testo"]
		if iv == null:
			_prova("verticale \"A B\": immagine", false, "immagine null")
		else:
			_prova("verticale \"A B\": alta > larga", iv.get_height() > iv.get_width(),
				"%d x %d" % [iv.get_width(), iv.get_height()])

	print("==== DECAL PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
