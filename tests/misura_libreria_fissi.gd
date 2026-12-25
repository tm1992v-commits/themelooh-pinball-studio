# SPDX-License-Identifier: GPL-3.0-or-later
## MISURA DELLA FORMA dei pezzi fissi della libreria (K3 revisione 1): rasterizza ogni pezzo con la libreria e con
## il disegno di sempre e misura: area opaca (mm2), lati, centro rispetto al punto del pezzo, contrasto di luminanza;
## per la fionda anche la sovrapposizione al triangolo dei punti e quanto esce fuori (mm).
## Avvio (finestra, serve il disegno): godot --path . res://tests/misura_libreria_fissi.tscn
extends Node

const PittorePezzi := preload("res://addons/themelooh_pinball_studio/grafica/pittore_pezzi.gd")
const Libreria := preload("res://addons/themelooh_pinball_studio/grafica/libreria_pezzi.gd")
const SCALA := 4.0
const LATO := 1120
const OX := 560.0
const OY := 760.0

class Tela extends Node2D:
	var lavoro: Callable
	func _draw() -> void:
		if lavoro.is_valid():
			lavoro.call(self)

func _immagine(chiave: String, e: Dictionary, desc: Dictionary, stato: Dictionary, usa_lib: bool, acc := 0.0) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(LATO, LATO)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var tela := Tela.new()
	var base := Transform2D(0.0, Vector2(SCALA, SCALA), 0.0, Vector2(OX, OY))
	tela.lavoro = func(t):
		t.draw_set_transform_matrix(base)
		if chiave == "inserti":
			if usa_lib:
				Libreria.disegna_luce(t, e, desc, base, acc)
			else:
				t.draw_set_transform_matrix(base)
				PittorePezzi.luce(t, e, desc, 0.35)
		else:
			PittorePezzi.disegna(t, chiave, e, desc, base, stato)
	vp.add_child(tela)
	add_child(vp)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null:
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img

func _misura(img: Image) -> Dictionary:
	if img == null:
		return {}
	var w := img.get_width(); var h := img.get_height()
	var dati := img.get_data()
	var n := 0; var sx := 0.0; var sy := 0.0; var sl := 0.0; var sl2 := 0.0
	var minx := 1e9; var maxx := -1e9; var miny := 1e9; var maxy := -1e9
	for y in h:
		var off := y * w * 4
		for x in w:
			var i := off + x * 4
			if dati[i + 3] > 128:
				n += 1
				var mx := (float(x) - OX) / SCALA
				var my := (float(y) - OY) / SCALA
				sx += mx; sy += my
				minx = minf(minx, mx); maxx = maxf(maxx, mx); miny = minf(miny, my); maxy = maxf(maxy, my)
				var l := (0.2126 * float(dati[i]) + 0.7152 * float(dati[i + 1]) + 0.0722 * float(dati[i + 2])) / 255.0
				sl += l; sl2 += l * l
	if n == 0:
		return {"n": 0}
	var cx := sx / float(n); var cy := sy / float(n)
	var lm := sl / float(n)
	return {"n": n, "area": float(n) / (SCALA * SCALA), "w": maxx - minx, "h": maxy - miny,
		"cx": cx, "cy": cy, "lum": lm * 255.0, "std": sqrt(maxf(sl2 / float(n) - lm * lm, 0.0)) * 255.0,
		"minx": minx, "maxx": maxx, "miny": miny, "maxy": maxy}

func _dentro_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2 := (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3 := (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	var neg := (d1 < 0.0) or (d2 < 0.0) or (d3 < 0.0)
	var pos := (d1 > 0.0) or (d2 > 0.0) or (d3 > 0.0)
	return not (neg and pos)

func _dist_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> float:
	if _dentro_tri(p, a, b, c):
		return 0.0
	var d := 1e9
	for l in [[a, b], [b, c], [c, a]]:
		var q: Vector2 = l[0]; var r: Vector2 = l[1]
		var t := clampf((p - q).dot(r - q) / maxf((r - q).length_squared(), 1e-6), 0.0, 1.0)
		d = minf(d, p.distance_to(q + (r - q) * t))
	return d

func _ready() -> void:
	await get_tree().process_frame
	var righe: Array = []
	var desc0 := {}
	var dt := {"libreria_pezzi": true}
	var casi: Array = [
		["bumper blu", "bumper", {"pos": Vector2.ZERO, "raggio": 26.0}, {"libreria": "blu"}, {}],
		["bumper acceso", "bumper", {"pos": Vector2.ZERO, "raggio": 26.0, "acceso": true}, {"libreria": "blu"}, {}],
		["palette gomma", "palette", {"perno": Vector2.ZERO, "lunghezza": 60.0, "verso": 1.0}, {"libreria": "gomma"}, {}],
		["spinner", "spinner", {"pos": Vector2.ZERO, "angolo": 0.0, "larghezza": 38.0}, {"libreria": true}, {}],
		["cancello piastra chiuso", "cancelli", {"pos": Vector2.ZERO, "angolo": 0.0, "larghezza": 46.0, "type": 3}, {"libreria": true}, {"apertura": 0.0}],
		["cancello piastra aperto", "cancelli", {"pos": Vector2.ZERO, "angolo": 0.0, "larghezza": 46.0, "type": 3}, {"libreria": true}, {"apertura": 1.0}],
		["bersaglio fisso", "bersagli", {"pos": Vector2.ZERO, "angolo": 0.0, "dim": Vector2(24, 8), "target_type": 4}, {"libreria": true}, {}],
		["bersaglio colpito", "bersagli", {"pos": Vector2.ZERO, "angolo": 0.0, "dim": Vector2(24, 8), "target_type": 4}, {"libreria": true}, {"flash": 0.8}],
		["bersaglio giu", "bersagli", {"pos": Vector2.ZERO, "angolo": 0.0, "dim": Vector2(24, 8), "target_type": 2, "abbattibile": true}, {"libreria": true}, {"giu": true}],
		["buca coppa", "buche", {"pos": Vector2.ZERO, "raggio": 14.0, "kicker_type": 2}, {"libreria": true}, {}],
		["paletto gomma", "elastici", {"pos": Vector2.ZERO, "raggio": 6.0}, {"libreria": true}, {}],
		["sensore filo A", "sensori", {"pos": Vector2.ZERO, "dim": Vector2(36, 8), "shape": 1}, {"libreria": true}, {}],
		["sensore stella premuto", "sensori", {"pos": Vector2.ZERO, "dim": Vector2(30, 30), "shape": 2}, {"libreria": true}, {"premuto": true}],
		["luce inserto spento", "inserti", {"pos": Vector2.ZERO, "dim": Vector2(22, 22)}, {"libreria": "inserto_rosso"}, {}],
	]
	var desc_pal := {"paletta_angoli": Vector2(0.4, 0.0)}
	for c in casi:
		var chiave: String = c[1]
		var e_lib: Dictionary = (c[2] as Dictionary).duplicate()
		for k in c[3]: e_lib[k] = c[3][k]
		var e_old: Dictionary = (c[2] as Dictionary).duplicate()
		var desc_lib := dt if c[1] == "inserti" else desc0
		var desc_old := desc0
		if chiave == "palette":
			desc_lib = desc_pal; desc_old = desc_pal
		var il := await _immagine(chiave, e_lib, desc_lib, c[4], true)
		var io := await _immagine(chiave, e_old, desc_old, c[4], false)
		var ml := _misura(il); var mo := _misura(io)
		righe.append([c[0], ml, mo])
		print("MISURA %s | LIB area %.0f mm2 lati %.2f centro (%.1f,%.1f) lum %.0f std %.0f | VECCHIO area %.0f lati %.2f centro (%.1f,%.1f) std %.0f" % [
			c[0], ml.get("area", 0.0), ml.get("w", 0.0) / maxf(ml.get("h", 0.001), 0.001), ml.get("cx", 0.0), ml.get("cy", 0.0), ml.get("lum", 0.0), ml.get("std", 0.0),
			mo.get("area", 0.0), mo.get("w", 0.0) / maxf(mo.get("h", 0.001), 0.001), mo.get("cx", 0.0), mo.get("cy", 0.0), mo.get("std", 0.0)])
	# ---- fionda: copertura del triangolo dei punti e quanto esce fuori
	var tri := [Vector2(-30, -25), Vector2(0, 40), Vector2(30, -25)]
	var ef_lib := {"punti": tri, "libreria": true}
	var ef_old := {"punti": tri}
	var im_l := await _immagine("fionde", ef_lib, desc0, {}, true)
	var im_o := await _immagine("fionde", ef_old, desc0, {}, false)
	for coppia in [["fionda LIB", im_l], ["fionda VECCHIA", im_o]]:
		var im: Image = coppia[1]
		var w := im.get_width(); var h := im.get_height(); var dati := im.get_data()
		# maschera del triangolo (pixel con centro dentro) e pixel opachi
		var a: Vector2 = tri[0]; var b: Vector2 = tri[1]; var c2: Vector2 = tri[2]
		var minx := floorf((minf(a.x, minf(b.x, c2.x)) + 2.0) * SCALA + OX); var maxx := ceilf((maxf(a.x, maxf(b.x, c2.x)) - 2.0) * SCALA + OX)
		var miny := floorf((minf(a.y, minf(b.y, c2.y)) + 2.0) * SCALA + OY); var maxy := ceilf((maxf(a.y, maxf(b.y, c2.y)) - 2.0) * SCALA + OY)
		var tot := 0; var cop := 0; var fuori_max := 0.0; var n_op := 0; var fuori_p := Vector2.ZERO
		for y in range(maxi(0, int(miny)), mini(h, int(maxy))):
			var off := y * w * 4
			for x in range(maxi(0, int(minx)), mini(w, int(maxx))):
				var p := Vector2((float(x) - OX) / SCALA, (float(y) - OY) / SCALA)
				var dentro := _dentro_tri(p, a, b, c2)
				var op := dati[off + x * 4 + 3] > 128
				if dentro:
					tot += 1
					if op:
						cop += 1
				if op:
					n_op += 1
					var dq := _dist_tri(p, a, b, c2)
					if dq > fuori_max:
						fuori_max = dq
						fuori_p = p
		# controlla anche i pixel opachi fuori dal riquadro (se la sagoma esce molto)
		var copertura := float(cop) / maxf(1.0, float(tot))
		print("FIONDA_SUM %s | copertura %.3f | fuori_max %.2f mm in (%.1f, %.1f) | pixel_opachi %d" % [coppia[0], copertura, fuori_max, fuori_p.x, fuori_p.y, n_op])
	var f := FileAccess.open("/tmp/k3/misura.txt", FileAccess.WRITE)
	if f:
		for r in righe:
			f.store_line(var_to_str(r))
		f.close()
	get_tree().quit()
