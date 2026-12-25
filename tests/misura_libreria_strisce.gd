# SPDX-License-Identifier: GPL-3.0-or-later
## MISURA DELLA FORMA delle STRISCE della libreria (K4): rasterizza ogni striscia composta da TPS (rampe dritte/curve/S,
## salite/discese, muri/guide, gomme tese e ad anello, nastro) e misura:
##  - copertura del percorso: frazione dei punti del percorso (ogni 1 mm) con almeno un pixel opaco entro 30 mm;
##  - uscita max in mm: quanto i pixel opachi escono oltre la mezza larghezza nominale della striscia;
##  - giuntura: salto di luminanza (0..255) fra i due lati di ogni confine fra due tratti (tasselli) lungo il percorso.
## Avvio (finestra, serve il disegno): godot --path . res://tests/misura_libreria_strisce.tscn
extends Node

const PittorePezzi := preload("res://addons/themelooh_pinball_studio/grafica/pittore_pezzi.gd")
const Libreria := preload("res://addons/themelooh_pinball_studio/grafica/libreria_pezzi.gd")
const SCALA := 3.0
const LATO := 1200
const O := 600.0

class Tela extends Node2D:
	var lavoro: Callable
	func _draw() -> void:
		if lavoro.is_valid():
			lavoro.call(self)

func _immagine(lavoro: Callable) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(LATO, LATO)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var tela := Tela.new()
	var base := Transform2D(0.0, Vector2(SCALA, SCALA), 0.0, Vector2(O, O))
	tela.lavoro = func(t):
		t.draw_set_transform_matrix(base)
		lavoro.call(t, base)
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

## Polilinea (mm) da una PackedVector2Array con passo 1 mm.
func _densi(pts: Array, passo := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.size() < 2:
		return out
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var L := a.distance_to(b)
		var n := maxi(1, int(ceil(L / passo)))
		for k in n:
			out.append(a.lerp(b, float(k) / float(n)))
	out.append(pts[pts.size() - 1])
	return out

func _punto_piu_vicino(p: Vector2, densa: PackedVector2Array) -> Array:
	var best := 1e9
	var bs := 0.0
	var bperp := 0.0
	var acc := 0.0
	for i in range(1, densa.size()):
		var a := densa[i - 1]; var b := densa[i]
		var seg := a.distance_to(b)
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		var q := a + ab * t
		var d := p.distance_to(q)
		if d < best:
			best = d
			bs = acc + seg * t
			bperp = absf((p - a).cross(ab)) / maxf(seg, 0.0001)   # distanza dalla RETTA del tratto (non dal capo)
		acc += seg
	return [best, bs, acc, bperp]

func _misura(img: Image, pts: Array, hw_atteso: float, tile: float) -> Dictionary:
	if img == null:
		return {}
	var w := img.get_width(); var h := img.get_height()
	var dati := img.get_data()
	var densa := _densi(pts, 1.0)
	var densa_n := _densi(pts, 2.0)
	var lung := 0.0
	for i in range(1, densa.size()):
		lung += densa[i].distance_to(densa[i - 1])
	# ---- pixel opachi: area, uscita massima, luminanza per ascissa
	var n_op := 0
	var uscita_max := -1e9
	var max_perp := 0.0
	var max_pos := Vector2.ZERO
	var per_s := {}        # s (intero mm) -> [somma luminanza, conteggio]
	var passo := 3
	for y in range(0, h, passo):
		var off := y * w * 4
		for x in range(0, w, passo):
			var i := off + x * 4
			if dati[i + 3] > 128:
				n_op += 1
				var p := Vector2((float(x) - O) / SCALA, (float(y) - O) / SCALA)
				var r := _punto_piu_vicino(p, densa_n)
				var d: float = r[3]
				if d > max_perp:
					max_perp = d
					max_pos = p
				uscita_max = maxf(uscita_max, d - hw_atteso)
				var ks := int(r[1])
				if not per_s.has(ks):
					per_s[ks] = [0.0, 0.0]
				var l := 0.2126 * float(dati[i]) + 0.7152 * float(dati[i + 1]) + 0.0722 * float(dati[i + 2])
				per_s[ks][0] += l
				per_s[ks][1] += 1.0
	# ---- copertura: punti del percorso ogni 1 mm, pixel opaco entro 30 mm dal centro
	var coperti := 0
	var campioni := 0
	for i in range(0, densa.size(), 1):
		campioni += 1
		var p := densa[i]
		var trovato := false
		var raggio_px := int(ceil(30.0 * SCALA / float(passo)))
		var cx := int(round(p.x * SCALA + O)); var cy := int(round(p.y * SCALA + O))
		for dy in range(-raggio_px, raggio_px + 1, 2):
			for dx in range(-raggio_px, raggio_px + 1, 2):
				if dx * dx + dy * dy > raggio_px * raggio_px:
					continue
				var xx := cx + dx * passo; var yy := cy + dy * passo
				if xx >= 0 and xx < w and yy >= 0 and yy < h and dati[(yy * w + xx) * 4 + 3] > 128:
					trovato = true
					break
			if trovato:
				break
		if trovato:
			coperti += 1
	# ---- giunture: ai confini dei tasselli (ogni `tile` mm) confronta la luminanza media a sinistra e a destra
	var giunture: Array = []
	if tile > 1.0:
		var k := 1
		while float(k) * tile < lung - 2.0:
			var s0 := float(k) * tile
			var a := [0.0, 0.0]; var b := [0.0, 0.0]
			for ss in [int(s0) - 2, int(s0) - 1, int(s0), int(s0) + 1, int(s0) + 2]:
				if per_s.has(ss):
					if ss < s0: a[0] += per_s[ss][0]; a[1] += per_s[ss][1]
					else: b[0] += per_s[ss][0]; b[1] += per_s[ss][1]
			if a[1] > 0.0 and b[1] > 0.0:
				giunture.append(absf(a[0] / a[1] - b[0] / b[1]))
			k += 1
	var gmax := 0.0
	for g in giunture:
		gmax = maxf(gmax, g)
	return {"n_op": n_op, "area": float(n_op) * float(passo * passo) / (SCALA * SCALA), "lung": lung, "max_pos": max_pos,
		"copertura": float(coperti) / float(maxi(campioni, 1)), "max_perp": max_perp,
		"uscita": maxf(0.0, uscita_max), "giunture": giunture.size(), "giuntura_max": gmax}

func _voce(tipo: String, stile: String) -> Dictionary:
	var v = Libreria.indice().get("voci", {}).get(tipo, {}).get(stile, {})
	return v if v is Dictionary else {}

func _ready() -> void:
	await get_tree().process_frame
	print("\n=== MISURA STRISCE (rasterizzate a %.1f px/mm; uscita = quanto esce oltre la mezza larghezza nominale) ===" % SCALA)
	print("striscia | percorso_mm | copertura | uscita_max_mm | giuntura_max (n) | area_mm2")
	var righe: Array = []
	var casi: Array = []
	# -------------------- rampe
	var r_blu := _voce("rampa", "plastica_blu")
	var r_fili := _voce("rampa", "fili_metallo")
	casi.append(["rampa dritta piano plastica_blu", "rampa", {"punti": [Vector3(-150, 0, 30), Vector3(150, 0, 30)], "larghezza": 50.0, "libreria": "plastica_blu"}, 25.0, float(r_blu["striscia"]["lunghezza_tratto_mm"]) * 50.0 / float(r_blu["striscia"]["larghezza_visiva_mm"])])
	casi.append(["rampa dritta salita plastica_blu", "rampa", {"punti": [Vector3(-150, 0, 0), Vector3(0, 0, 25), Vector3(150, 0, 50)], "larghezza": 50.0, "libreria": "plastica_blu"}, 25.0, float(r_blu["striscia"]["lunghezza_tratto_mm"]) * 50.0 / float(r_blu["striscia"]["larghezza_visiva_mm"])])
	casi.append(["rampa dritta discesa plastica_rossa", "rampa", {"punti": [Vector3(-150, 0, 50), Vector3(0, 0, 25), Vector3(150, 0, 0)], "larghezza": 50.0, "libreria": "plastica_rossa"}, 25.0, float(_voce("rampa", "plastica_rossa")["striscia"]["lunghezza_tratto_mm"]) * 50.0 / float(_voce("rampa", "plastica_rossa")["striscia"]["larghezza_visiva_mm"])])
	var arco: Array = []
	for k in 7:
		var a := deg_to_rad(180.0 + 90.0 * float(k) / 6.0)
		arco.append(Vector3(cos(a) * 110.0, sin(a) * 110.0, 30.0))
	casi.append(["rampa curva 90 larga plastica_verde", "rampa", {"punti": arco, "larghezza": 50.0, "libreria": "plastica_verde"}, 25.0, float(_voce("rampa", "plastica_verde")["striscia"]["lunghezza_tratto_mm"]) * 50.0 / float(_voce("rampa", "plastica_verde")["striscia"]["larghezza_visiva_mm"])])
	var stretto: Array = []
	for k in 7:
		var a2 := deg_to_rad(180.0 + 90.0 * float(k) / 6.0)
		stretto.append(Vector3(cos(a2) * 48.0, sin(a2) * 48.0, 30.0))
	casi.append(["rampa curva stretta 90 fili 2", "rampa", {"punti": stretto, "larghezza": 46.0, "libreria": "fili_metallo"}, 23.0, float(r_fili["striscia"]["lunghezza_tratto_mm"]) * 46.0 / float(r_fili["striscia"]["larghezza_visiva_mm"])])
	casi.append(["rampa a S 4 fili", "rampa", {"punti": [Vector3(-150, 40, 0), Vector3(-90, -20, 15), Vector3(-20, 30, 30), Vector3(60, -30, 30), Vector3(150, 10, 15)], "larghezza": 46.0, "libreria": "fili_4"}, 23.0, float(_voce("rampa", "fili_4")["striscia"]["lunghezza_tratto_mm"]) * 46.0 / float(_voce("rampa", "fili_4")["striscia"]["larghezza_visiva_mm"])])
	casi.append(["rampa dritta 3 fili sinistra", "rampa", {"punti": [Vector3(-140, 0, 20), Vector3(140, 0, 20)], "larghezza": 46.0, "libreria": "fili_3_sx"}, 23.0, float(_voce("rampa", "fili_3_sx")["striscia"]["lunghezza_tratto_mm"]) * 46.0 / float(_voce("rampa", "fili_3_sx")["striscia"]["larghezza_visiva_mm"])])
	casi.append(["rampa dritta 3 fili destra", "rampa", {"punti": [Vector3(-140, 0, 20), Vector3(140, 0, 20)], "larghezza": 46.0, "libreria": "fili_3_dx"}, 23.0, float(_voce("rampa", "fili_3_dx")["striscia"]["lunghezza_tratto_mm"]) * 46.0 / float(_voce("rampa", "fili_3_dx")["striscia"]["larghezza_visiva_mm"])])
	casi.append(["rampa dritta 1 filo", "rampa", {"punti": [Vector3(-140, 0, 20), Vector3(140, 0, 20)], "larghezza": 46.0, "libreria": "filo_1"}, 23.0, float(_voce("rampa", "filo_1")["striscia"]["lunghezza_tratto_mm"]) * 46.0 / float(_voce("rampa", "filo_1")["striscia"]["larghezza_visiva_mm"])])
	# -------------------- muri / guide / gomme
	var vl := _voce("muri", "legno")
	var hw_l := maxf(float(vl["striscia"]["ancora"][1]), 1.0 - float(vl["striscia"]["ancora"][1])) * float(vl["striscia"]["altezza_mm"])
	casi.append(["muro legno angolo 90", "muro", {"punti": PackedVector2Array([Vector2(-150, -80), Vector2(-150, 40), Vector2(150, 40)]), "tipo": "legno", "libreria": true}, hw_l, float(vl["striscia"]["lunghezza_tratto_mm"])])
	var vm := _voce("muri", "metallo")
	var hw_m := maxf(float(vm["striscia"]["ancora"][1]), 1.0 - float(vm["striscia"]["ancora"][1])) * float(vm["striscia"]["altezza_mm"])
	var arco_m: Array = []
	for k in 7:
		var a3 := deg_to_rad(180.0 + 180.0 * float(k) / 6.0)
		arco_m.append(Vector2(cos(a3) * 110.0, sin(a3) * 110.0))
	casi.append(["muro metallo curva larga", "muro", {"punti": PackedVector2Array(arco_m), "tipo": "metallo", "libreria": true}, hw_m, float(vm["striscia"]["lunghezza_tratto_mm"])])
	var vp := _voce("muri", "plastica_sopra")
	var hw_p := maxf(float(vp["striscia"]["ancora"][1]), 1.0 - float(vp["striscia"]["ancora"][1])) * float(vp["striscia"]["altezza_mm"])
	casi.append(["muro plastica sopra tinta", "muro", {"punti": PackedVector2Array([Vector2(-150, 0), Vector2(150, 0)]), "tipo": "metallo", "libreria": "plastica_sopra", "colore": Color(0.25, 0.7, 1.0)}, hw_p, float(vp["striscia"]["lunghezza_tratto_mm"])])
	var vg := _voce("muri", "gomma_rossa")
	var hw_g := maxf(float(vg["striscia"]["ancora"][1]), 1.0 - float(vg["striscia"]["ancora"][1])) * float(vg["striscia"]["altezza_mm"])
	casi.append(["gomma tesa fra due paletti", "muro", {"punti": PackedVector2Array([Vector2(-130, 0), Vector2(130, 0)]), "tipo": "gomma", "libreria": "gomma_rossa"}, hw_g, float(vg["striscia"]["lunghezza_tratto_mm"])])
	var ovale: Array = []
	for k in 12:
		var a4 := TAU * float(k) / 12.0
		ovale.append(Vector2(cos(a4) * 95.0, sin(a4) * 48.0))
	casi.append(["gomma ad anello ovale", "muro", {"punti": PackedVector2Array(ovale), "tipo": "gomma", "chiuso": true, "libreria": "gomma"}, hw_g, float(_voce("muri", "gomma")["striscia"]["lunghezza_tratto_mm"])])
	casi.append(["blocco chiuso legno", "muro", {"punti": PackedVector2Array([Vector2(-80, -45), Vector2(75, -55), Vector2(90, 40), Vector2(-65, 55)]), "tipo": "legno", "chiuso": true, "libreria": true}, 90.0, 0.0])
	# -------------------- nastro
	var vn := _voce("nastro", "standard")
	var casi_n: Array = [
		["nastro dritto (corsia)", PackedVector2Array([Vector2(-140, 0), Vector2(140, 0)]), PackedFloat32Array([46.0, 46.0]), PackedFloat32Array([0.0, 0.0])],
		["nastro a S in salita", PackedVector2Array([Vector2(-140, 40), Vector2(-60, -30), Vector2(40, 30), Vector2(140, -20)]), PackedFloat32Array([46.0, 46.0, 46.0, 46.0]), PackedFloat32Array([0.0, 14.0, 28.0, 28.0])],
	]
	var vedi: Dictionary = {}
	for cn in casi_n:
		var n := {"colore": Color(0.2, 0.55, 0.95), "materiale": "metallo", "larghezza_pareti": 20.0, "pareti_sx": true, "pareti_dx": true, "libreria": true, "aspetto": "piatto"}
		var img := await _immagine(func(t, base):
			Libreria.disegna_nastro(t, n, {}, base, cn[1], cn[2], cn[3]))
		var hw_n := 23.0 + hw_p * 0.5
		var pts_n: Array = []
		for i in cn[1].size(): pts_n.append(cn[1][i])
		var m := _misura(img, pts_n, hw_n, float(vn["striscia"]["lunghezza_tratto_mm"]))
		var nome: String = cn[0]
		print("%-38s | %6.1f | %6.3f | %8.2f | %5.1f (%d) | %7.1f" % [nome, m["lung"], m["copertura"], m["uscita"], m["giuntura_max"], m["giunture"], m["area"]])
		righe.append([nome, m])
	# -------------------- casi
	for c in casi:
		if c[1] == "rampa":
			c[2]["aspetto"] = "piatto"
		var img2 := await _immagine(func(t, base):
			if c[1] == "rampa":
				Libreria.disegna_rampa(t, c[2], {}, base)
			else:
				PittorePezzi.disegna(t, "muri", c[2], {}, base, {}))
		var pts_c: Array = []
		if c[1] == "rampa":
			var gr: Array = []
			for q in c[2]["punti"]: gr.append(q)
			for q in Binario.levigato(gr): pts_c.append(Vector2(q.x, q.y))
			if bool(c[2].get("chiuso", false)):
				pts_c.append(pts_c[0])
		else:
			for q in c[2]["punti"]: pts_c.append(q)
			if bool(c[2].get("chiuso", false)):
				pts_c.append(pts_c[0])
		var m2 := _misura(img2, pts_c, float(c[3]), float(c[4]))
		var nome2: String = c[0]
		print("%-38s | %6.1f | %6.3f | %8.2f | %5.1f (%d) | %7.1f" % [nome2, m2["lung"], m2["copertura"], m2["uscita"], m2["giuntura_max"], m2["giunture"], m2["area"]])
		righe.append([nome2, m2])
	var f := FileAccess.open("/tmp/k4/misura_strisce.txt", FileAccess.WRITE)
	if f:
		for r in righe:
			f.store_line(var_to_str(r))
		f.close()
	get_tree().quit()
