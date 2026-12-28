# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA MP3: la libreria dell'editor PRO (GDExtension tps_editor_vpx) espone GeometriaVPX e dà le forme della rampa
## (pezzo VPX come Dictionary): forme, vertici, indici, contorno, errori e velocità.
extends Node

var ok := 0
var falliti := 0

func _prova(nome: String, condizione: bool, dettaglio: String = "") -> void:
	if condizione:
		ok += 1
		print("OK: " + nome)
	else:
		falliti += 1
		print("FALLITO: " + nome + (" — " + dettaglio if dettaglio != "" else ""))

func _rampa(tipo: int, muro_s: float, muro_d: float) -> Dictionary:
	return {
		"$type": "ramp",
		"name": "R1",
		"material": "mat_rampa",
		"image": "",
		"image_walls": true,
		"height_bottom": 0.0,
		"height_top": 80.0,
		"width_bottom": 60.0,
		"width_top": 60.0,
		"type": tipo,
		"alignment": 0,
		"visible": true,
		"radius": 6.0,
		"wire_distance_x": 38.0,
		"wire_distance_y": 88.0,
		"left_wall_height": 62.0,
		"right_wall_height": 62.0,
		"left_wall_height_visible": muro_s,
		"right_wall_height_visible": muro_d,
		"dragpoints": [
			{"center": {"x": 100.0, "y": 1000.0}, "position_z": 0.0, "smooth": false},
			{"center": {"x": 100.0, "y": 600.0}, "position_z": 0.0, "smooth": true},
			{"center": {"x": 300.0, "y": 400.0}, "position_z": 0.0, "smooth": false},
		],
	}

func _z_min_max(vertici: PackedVector3Array) -> Vector2:
	var zmin := 1e30
	var zmax := -1e30
	for v in vertici:
		zmin = minf(zmin, v.z)
		zmax = maxf(zmax, v.z)
	return Vector2(zmin, zmax)

func _riquadro(forme: Array) -> Rect2:
	var xmin := 1e30
	var xmax := -1e30
	var ymin := 1e30
	var ymax := -1e30
	for f in forme:
		var v: PackedVector3Array = f["vertici"]
		for p in v:
			xmin = minf(xmin, p.x)
			xmax = maxf(xmax, p.x)
			ymin = minf(ymin, p.y)
			ymax = maxf(ymax, p.y)
	return Rect2(xmin, ymin, xmax - xmin, ymax - ymin)

func _z_tutte(forme: Array) -> Vector2:
	var zmin := 1e30
	var zmax := -1e30
	for f in forme:
		var zz := _z_min_max(f["vertici"])
		zmin = minf(zmin, zz.x)
		zmax = maxf(zmax, zz.y)
	return Vector2(zmin, zmax)

func _lontano(forme: Array, centro: Vector2) -> float:
	var dmax := 0.0
	for f in forme:
		var v: PackedVector3Array = f["vertici"]
		for p in v:
			dmax = maxf(dmax, Vector2(p.x, p.y).distance_to(centro))
	return dmax

func _buone(forme: Array) -> bool:
	for f in forme:
		var v: PackedVector3Array = f["vertici"]
		var n: PackedVector3Array = f["normali"]
		var uv: PackedVector2Array = f["uv"]
		var idx: PackedInt32Array = f["indici"]
		if v.size() == 0 or idx.size() == 0:
			return false
		for p in v:
			if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
				return false
		for p in n:
			if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
				return false
		for p in uv:
			if not (is_finite(p.x) and is_finite(p.y)):
				return false
		for i in idx:
			if i < 0 or i >= v.size():
				return false
	return true

func _forma(forme: Array, nome: String) -> Array:
	for f in forme:
		if str(f["nome"]) == nome:
			return [f]
	return []

func _stesso_riquadro(a: Rect2, b: Rect2) -> bool:
	return a.position.distance_to(b.position) <= 0.001 and a.size.distance_to(b.size) <= 0.001

func _ready() -> void:
	# 1) la classe esiste
	var g = ClassDB.instantiate("GeometriaVPX") if ClassDB.class_exists("GeometriaVPX") else null
	_prova("1) la classe GeometriaVPX esiste", g != null)
	if g == null:
		print("==== GEOMETRIA VPX: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return

	g.tavolo({
		"left": 0.0, "top": 0.0, "right": 952.0, "bottom": 2162.0,
		"materiali": [{
			"name": "mat_rampa", "type": 1, "wrap_lighting": 0.0, "roughness": 0.0,
			"glossy_image_lerp": 1.0, "thickness": 0.05, "edge": 1.0, "edge_alpha": 1.0,
			"opacity": 1.0, "base_color": 11836159, "glossy_color": 0, "clearcoat_color": 0,
			"is_opacity_active": false,
		}],
		"immagini": [],
	})

	# 2) rampa piatta: una forma, indici validi, z 0..110, nome e materiale
	var r2 = _rampa(0, 30.0, 30.0)
	var res2: Dictionary = g.forma(r2)
	var forme2: Array = res2.get("forme", [])
	var forma_ok: bool = res2.get("errore", "") == "" and forme2.size() == 1
	var indici_ok: bool = false
	var z_ok: bool = false
	var nome_ok: bool = false
	if forma_ok:
		var f: Dictionary = forme2[0]
		var v: PackedVector3Array = f["vertici"]
		var idx: PackedInt32Array = f["indici"]
		indici_ok = idx.size() > 0 and idx.size() % 3 == 0
		for i in idx:
			if i < 0 or i >= v.size():
				indici_ok = false
		var zz := _z_min_max(v)
		z_ok = absf(zz.x - 0.0) <= 0.01 and absf(zz.y - 110.0) <= 0.01
		nome_ok = str(f.get("nome", "")) == "R1" and str(f.get("materiale", "")) == "mat_rampa"
	_prova("2a) rampa piatta: una forma, indici validi", forma_ok and indici_ok,
		"errore=%s forme=%d" % [str(res2.get("errore", "?")), forme2.size()])
	_prova("2b) rampa piatta: z da 0 a 110, nome e materiale", z_ok and nome_ok,
		"vertici=%d" % [forme2[0]["vertici"].size() if forma_ok else 0])

	# 3) i sei tipi 0..5 danno tutti una forma non vuota
	var tipi_ok: bool = true
	var tipi_dettaglio := ""
	for tipo in range(6):
		var res: Dictionary = g.forma(_rampa(tipo, 30.0, 30.0))
		var forme: Array = res.get("forme", [])
		if res.get("errore", "") != "" or forme.size() < 1 or forme[0]["vertici"].size() == 0 or forme[0]["indici"].size() == 0:
			tipi_ok = false
			tipi_dettaglio += "tipo %d: errore=%s forme=%d; " % [tipo, str(res.get("errore", "")), forme.size()]
	_prova("3) i sei tipi 0..5 danno una forma non vuota", tipi_ok, tipi_dettaglio)

	# 4) muri visibili 0/0: z massima 80
	var res4: Dictionary = g.forma(_rampa(0, 0.0, 0.0))
	var z4_ok: bool = false
	if res4.get("errore", "") == "" and res4.get("forme", []).size() == 1:
		var zz4 := _z_min_max(res4["forme"][0]["vertici"])
		z4_ok = absf(zz4.y - 80.0) <= 0.01
	_prova("4) muri visibili 0/0: z massima 80", z4_ok)

	# VPX moves the middle points by one unit normal (ramp.cpp) and never marks the last point as a control point
	# (dragpoint.h, GetRgVertex): measured on the original code on 28/12/2026
	# 5) contorno: 2n punti, n altezze, prima 0 e ultima 80, centri, croci
	var c: Dictionary = g.contorno(_rampa(0, 30.0, 30.0), 4.0)
	var c_ok: bool = false
	var c_dett := str(c.get("errore", ""))
	if c.get("errore", "") == "":
		var cont: PackedVector2Array = c["contorno"]
		var altezze: PackedFloat32Array = c["altezze"]
		var croci: PackedByteArray = c["croci"]
		var centri: PackedVector2Array = c["centri"]
		var n: int = altezze.size()
		var quante_croci := 0
		for x in croci:
			if x != 0:
				quante_croci += 1
		var centro_primo := Vector2.ZERO
		var centro_ultimo := Vector2.ZERO
		if centri.size() > 0:
			centro_primo = centri[0]
			centro_ultimo = centri[centri.size() - 1]
		c_ok = n > 0 and cont.size() == 2 * n and croci.size() == n and centri.size() == n \
			and absf(altezze[0] - 0.0) <= 0.01 and absf(altezze[n - 1] - 80.0) <= 0.01 \
			and centro_primo.distance_to(Vector2(100.0, 1000.0)) <= 1.001 \
			and centro_ultimo.distance_to(Vector2(300.0, 400.0)) <= 1.001 \
			and quante_croci == 2
		c_dett = "n=%d contorno=%d croci=%d primo=%s ultimo=%s" % [n, cont.size(), quante_croci, str(centro_primo), str(centro_ultimo)]
	_prova("5) contorno della rampa", c_ok, c_dett)

	# 6) tipo ignoto e rampa con un punto: errore non vuoto, nessun arresto
	var ignoto: Dictionary = g.forma({"$type": "boh"})
	var res_un_punto := _rampa(0, 30.0, 30.0)
	res_un_punto["dragpoints"] = [{"center": {"x": 100.0, "y": 1000.0}, "position_z": 0.0, "smooth": false}]
	var un_punto: Dictionary = g.forma(res_un_punto)
	var err_ok: bool = str(ignoto.get("errore", "")) != "" and ignoto.get("forme", []).size() == 0 \
		and str(un_punto.get("errore", "")) != "" and un_punto.get("forme", []).size() == 0
	_prova("6) tipo ignoto e rampa con un punto danno errore", err_ok,
		"ignoto=%s un_punto=%s" % [str(ignoto.get("errore", "")), str(un_punto.get("errore", ""))])

	# 7) 200 chiamate di forma in meno di 2 secondi
	var t0 := Time.get_ticks_msec()
	for i in range(200):
		g.forma(r2)
	var dt := Time.get_ticks_msec() - t0
	_prova("7) 200 chiamate di forma in meno di 2 secondi", dt < 2000, "ms=%d" % dt)

	# 8) muro quadrato 100x100 chiuso (4 punti, 0->50): fianchi + piano, z 0..50, riquadro uguale ai punti
	var muro := {
		"$type": "surface", "name": "M1", "image": "", "material": "",
		"side_image": "", "side_material": "", "top_material": "",
		"height_bottom": 0.0, "height_top": 50.0,
		"side_visible": true, "visible": true,
		"is_bottom_solid": false, "droppable": false,
		"dragpoints": [
			{"center": {"x": 100.0, "y": 100.0}, "position_z": 0.0, "smooth": false},
			{"center": {"x": 200.0, "y": 100.0}, "position_z": 0.0, "smooth": false},
			{"center": {"x": 200.0, "y": 200.0}, "position_z": 0.0, "smooth": false},
			{"center": {"x": 100.0, "y": 200.0}, "position_z": 0.0, "smooth": false},
		],
	}
	var rm: Dictionary = g.forma(muro)
	var fm: Array = rm.get("forme", [])
	var muro_ok: bool = rm.get("errore", "") == "" and fm.size() == 2
	var muro_dett := "errore=%s forme=%d" % [str(rm.get("errore", "")), fm.size()]
	if muro_ok:
		var zm := _z_min_max(fm[0]["vertici"])
		var rq := _riquadro(fm)
		muro_ok = absf(zm.x - 0.0) <= 0.01 and absf(zm.y - 50.0) <= 0.01 \
			and absf(rq.position.x - 100.0) <= 0.01 and absf(rq.end.x - 200.0) <= 0.01 \
			and absf(rq.position.y - 100.0) <= 0.01 and absf(rq.end.y - 200.0) <= 0.01
		muro_dett = "z=%s riquadro=%s" % [str(zm), str(rq)]
	_prova("8) muro quadrato 100x100 chiuso", muro_ok, muro_dett)
	# 8b) fianchi e piano di sopra: ognuno con il suo materiale e la sua immagine, come Surface::Render (28/12/2026)
	var muro_img := muro.duplicate(true)
	muro_img.merge({"image": "sopra", "side_image": "lato", "top_material": "MatSopra", "side_material": "MatLato"}, true)
	var fmi: Array = g.forma(muro_img).get("forme", [])
	_prova("8b) muro: materiale e immagine dei fianchi e del piano", fmi.size() == 2
		and fmi[0]["materiale"] == "MatLato" and fmi[0]["immagine"] == "lato"
		and fmi[1]["materiale"] == "MatSopra" and fmi[1]["immagine"] == "sopra", str(fmi.map(func(f): return [f["materiale"], f["immagine"]])))
	# 8c) rampa piatta con image_walls spento: l'immagine solo sul piano, le sponde senza
	var rampa_img := {"$type": "ramp", "name": "R", "type": 0, "image": "legno", "image_walls": false, "material": "M", "visible": true,
		"height_bottom": 0.0, "height_top": 50.0, "width_bottom": 60.0, "width_top": 60.0,
		"left_wall_height_visible": 30.0, "right_wall_height_visible": 30.0,
		"dragpoints": [{"center": {"x": 300.0, "y": 900.0}}, {"center": {"x": 300.0, "y": 500.0}}]}
	var fri: Array = g.forma(rampa_img).get("forme", [])
	_prova("8c) rampa: immagine solo sul piano", fri.size() == 2 and fri[0]["immagine"] == "legno" and fri[1]["immagine"] == ""
		and fri[0]["indici"].size() > 0 and fri[1]["indici"].size() == 2 * fri[0]["indici"].size(),
		str(fri.map(func(f): return [f["immagine"], f["indici"].size()])))

	# 9) muro con side_visible falso: resta solo il tetto (tutte le z = 50)
	var muro_tetto := muro.duplicate(true)
	muro_tetto["side_visible"] = false
	var rt: Dictionary = g.forma(muro_tetto)
	var ft: Array = rt.get("forme", [])
	var tetto_ok: bool = rt.get("errore", "") == "" and ft.size() == 1
	var tetto_dett := "errore=%s forme=%d" % [str(rt.get("errore", "")), ft.size()]
	if tetto_ok:
		var zt := _z_min_max(ft[0]["vertici"])
		tetto_ok = absf(zt.x - 50.0) <= 0.01 and absf(zt.y - 50.0) <= 0.01
		tetto_dett = "z=%s" % str(zt)
	_prova("9) muro con side_visible falso: solo il tetto", tetto_ok, tetto_dett)

	# 10) gomma ad anello su 4 punti lisci, height_top 25, spessore 8: z 21..29, indici validi
	var gomma := {
		"$type": "rubber", "name": "G1", "material": "",
		"height_top": 25.0, "hit_height": 35.0, "thickness": 8,
		"rot_x": 0.0, "rot_y": 0.0, "rot_z": 0.0,
		"static_rendering": true, "visible": true,
		"dragpoints": [
			{"center": {"x": 300.0, "y": 300.0}, "position_z": 0.0, "smooth": true},
			{"center": {"x": 400.0, "y": 300.0}, "position_z": 0.0, "smooth": true},
			{"center": {"x": 400.0, "y": 400.0}, "position_z": 0.0, "smooth": true},
			{"center": {"x": 300.0, "y": 400.0}, "position_z": 0.0, "smooth": true},
		],
	}
	var rg: Dictionary = g.forma(gomma)
	var fg: Array = rg.get("forme", [])
	var gomma_ok: bool = rg.get("errore", "") == "" and fg.size() == 1
	var gomma_dett := "errore=%s forme=%d" % [str(rg.get("errore", "")), fg.size()]
	if gomma_ok:
		var vg: PackedVector3Array = fg[0]["vertici"]
		var ig: PackedInt32Array = fg[0]["indici"]
		var zg := _z_min_max(vg)
		var id_ok: bool = ig.size() > 0 and ig.size() % 3 == 0
		for i in ig:
			if i < 0 or i >= vg.size():
				id_ok = false
		gomma_ok = absf(zg.x - 21.0) <= 0.3 and absf(zg.y - 29.0) <= 0.3 and id_ok
		gomma_dett = "z=%s indici=%d validi=%s" % [str(zg), ig.size(), str(id_ok)]
	_prova("10) gomma ad anello", gomma_ok, gomma_dett)

	# 11) paletta al centro (400,1800), angolo 120, lunghezza 117.65: due forme, punto lontano 125..135
	var paletta := {
		"$type": "flipper", "name": "P1", "material": "",
		"center": {"x": 400.0, "y": 1800.0},
		"start_angle": 120.0, "end_angle": 70.0,
		"base_radius": 20.589, "end_radius": 11.765,
		"flipper_radius_max": 117.65, "height": 50.0,
		"rubber_thickness": 5.883, "rubber_height": 17.647, "rubber_width": 23.53,
		"surface": "", "rubber_material": "", "visible": true,
	}
	var rp: Dictionary = g.forma(paletta)
	var fp: Array = rp.get("forme", [])
	var centro_p := Vector2(400.0, 1800.0)
	var pal_ok: bool = rp.get("errore", "") == "" and fp.size() == 2
	var pal_dett := "errore=%s forme=%d" % [str(rp.get("errore", "")), fp.size()]
	var dmax1 := 0.0
	var rq1 := Rect2()
	if pal_ok:
		var n0 := str(fp[0]["nome"])
		var n1 := str(fp[1]["nome"])
		dmax1 = _lontano(fp, centro_p)
		rq1 = _riquadro(fp)
		pal_ok = n0.ends_with("Base") and n1.ends_with("Rubber") and dmax1 >= 125.0 and dmax1 <= 135.0
		pal_dett = "nomi=%s,%s lontano=%.3f" % [n0, n1, dmax1]
	_prova("11) paletta: due forme e lunghezza", pal_ok, pal_dett)

	# 12) paletta con posa 70: il riquadro cambia, la lunghezza massima resta uguale
	var paletta_posa := paletta.duplicate(true)
	paletta_posa["posa"] = 70.0
	var rp2: Dictionary = g.forma(paletta_posa)
	var fp2: Array = rp2.get("forme", [])
	var posa_ok: bool = rp2.get("errore", "") == "" and fp2.size() == 2
	var posa_dett := "errore=%s forme=%d" % [str(rp2.get("errore", "")), fp2.size()]
	if posa_ok:
		var dmax2 := _lontano(fp2, centro_p)
		var rq2 := _riquadro(fp2)
		posa_ok = absf(dmax2 - dmax1) <= 0.1 and (absf(rq2.position.x - rq1.position.x) > 0.5 or absf(rq2.position.y - rq1.position.y) > 0.5)
		posa_dett = "lontano=%.3f rq1=%s rq2=%s" % [dmax2, str(rq1), str(rq2)]
	_prova("12) paletta con posa 70", posa_ok, posa_dett)

	# 13) bumper raggio 45 a (300,500): quattro forme, centro del coperchio a (300,500) +-1
	var bumper := {
		"$type": "bumper", "name": "B1", "material": "",
		"center": {"x": 300.0, "y": 500.0},
		"radius": 45.0, "height_scale": 90.0, "orientation": 90.0,
		"base_material": "", "skirt_material": "", "ring_material": "",
		"surface": "", "cap_visible": true, "base_visible": true,
		"ring_visible": true, "skirt_visible": true,
	}
	var rb: Dictionary = g.forma(bumper)
	var fb: Array = rb.get("forme", [])
	var bump_ok: bool = rb.get("errore", "") == "" and fb.size() == 4
	var bump_dett := "errore=%s forme=%d" % [str(rb.get("errore", "")), fb.size()]
	var z_bumper := Vector2.ZERO
	if bump_ok:
		var nomi_b := ""
		var centro_cap := Vector2.ZERO
		var trovati := 0
		for f in fb:
			var nb := str(f["nome"])
			nomi_b += nb + ","
			if nb.ends_with("Base") or nb.ends_with("Ring") or nb.ends_with("Skirt") or nb.ends_with("Cap"):
				trovati += 1
			if nb.ends_with("Cap"):
				centro_cap = _riquadro([f]).get_center()
		z_bumper = _z_tutte(fb)
		bump_ok = trovati == 4 and centro_cap.distance_to(Vector2(300.0, 500.0)) <= 1.0
		bump_dett = "nomi=%s cap=%s" % [nomi_b, str(centro_cap)]
	_prova("13) bumper: quattro forme e centro del coperchio", bump_ok, bump_dett)

	# 14) bumper appoggiato su un muro alto 50 (surface): tutto sale di 50
	g.tavolo({
		"left": 0.0, "top": 0.0, "right": 952.0, "bottom": 2162.0,
		"materiali": [], "immagini": [],
		"superfici": [{
			"$type": "surface", "name": "Muro50", "image": "", "material": "",
			"side_image": "", "side_material": "", "top_material": "",
			"height_bottom": 0.0, "height_top": 50.0,
			"side_visible": true, "visible": true,
			"is_bottom_solid": false, "droppable": false,
			"dragpoints": [
				{"center": {"x": 100.0, "y": 100.0}, "position_z": 0.0, "smooth": false},
				{"center": {"x": 900.0, "y": 100.0}, "position_z": 0.0, "smooth": false},
				{"center": {"x": 900.0, "y": 2000.0}, "position_z": 0.0, "smooth": false},
				{"center": {"x": 100.0, "y": 2000.0}, "position_z": 0.0, "smooth": false},
			],
		}],
	})
	var bumper_su := bumper.duplicate(true)
	bumper_su["surface"] = "Muro50"
	var rbs: Dictionary = g.forma(bumper_su)
	var fbs: Array = rbs.get("forme", [])
	var su_ok: bool = rbs.get("errore", "") == "" and fbs.size() == 4
	var su_dett := "errore=%s forme=%d" % [str(rbs.get("errore", "")), fbs.size()]
	if su_ok:
		var z_su := _z_tutte(fbs)
		su_ok = absf((z_su.x - z_bumper.x) - 50.0) <= 0.01 and absf((z_su.y - z_bumper.y) - 50.0) <= 0.01
		su_dett = "z=%s prima=%s" % [str(z_su), str(z_bumper)]
	_prova("14) bumper appoggiato su un muro alto 50", su_ok, su_dett)

	# 15) cancello: forme valide, centro del riquadro entro la lunghezza dal centro
	var gate := {
		"$type": "gate", "name": "G1", "material": "",
		"center": {"x": 400.0, "y": 600.0},
		"length": 100.0, "height": 50.0, "rotation": -60.0,
		"surface": "", "type": 1, "show_bracket": true,
		"angle_min": 0.0, "angle_max": 1.571, "two_way": false,
	}
	var rgate: Dictionary = g.forma(gate)
	var fgate: Array = rgate.get("forme", [])
	var gate_ok: bool = rgate.get("errore", "") == "" and fgate.size() >= 1 and _buone(fgate)
	var gate_dett := "errore=%s forme=%d" % [str(rgate.get("errore", "")), fgate.size()]
	if gate_ok:
		var cg := _riquadro(fgate).get_center()
		gate_ok = cg.distance_to(Vector2(400.0, 600.0)) <= 100.0
		gate_dett = "centro=%s" % str(cg)
	_prova("15) cancello: forme valide e centro", gate_ok, gate_dett)
	# la staffa non ha immagine: coordinate a zero, non ciò che c'era in memoria
	var uv_staffa := true
	for f in fgate:
		if str(f["nome"]).ends_with("Bracket"):
			for q in f["uv"]:
				uv_staffa = uv_staffa and q == Vector2.ZERO
	_prova("15b) staffa del cancello senza coordinate a caso", uv_staffa, "")

	# 16) cancello: tutti p7i tipi 1..4
	var gtipi_ok := true
	var gtipi_dett := ""
	for t in range(1, 5):
		var gt_p: Dictionary = gate.duplicate(true)
		gt_p["type"] = t
		var r_tipo: Dictionary = g.forma(gt_p)
		var f_tipo: Array = r_tipo.get("forme", [])
		if r_tipo.get("errore", "") != "" or f_tipo.size() < 1 or not _buone(f_tipo):
			gtipi_ok = false
			gtipi_dett += "tipo=%d errore=%s forme=%d;" % [t, str(r_tipo.get("errore", "")), f_tipo.size()]
	_prova("16) cancello: tipi 1..4", gtipi_ok, gtipi_dett)

	# 17) cancello con posa 0 e 90: il filo cambia riquadro, la staffa no
	var gate_p0: Dictionary = gate.duplicate(true)
	gate_p0["posa"] = 0.0
	var gate_p90: Dictionary = gate.duplicate(true)
	gate_p90["posa"] = 90.0
	var fg0: Array = g.forma(gate_p0).get("forme", [])
	var fg90: Array = g.forma(gate_p90).get("forme", [])
	var gw0 := _forma(fg0, "G1Wire")
	var gw90 := _forma(fg90, "G1Wire")
	var gb0 := _forma(fg0, "G1Bracket")
	var gb90 := _forma(fg90, "G1Bracket")
	var gposa_ok: bool = gw0.size() == 1 and gw90.size() == 1 and gb0.size() == 1 and gb90.size() == 1
	var gposa_dett := "filo=%d/%d staffa=%d/%d" % [gw0.size(), gw90.size(), gb0.size(), gb90.size()]
	if gposa_ok:
		gposa_ok = not _stesso_riquadro(_riquadro(gw0), _riquadro(gw90)) and _stesso_riquadro(_riquadro(gb0), _riquadro(gb90))
		gposa_dett = "filo0=%s filo90=%s" % [str(_riquadro(gw0)), str(_riquadro(gw90))]
	_prova("17) cancello con posa 0 e 90", gposa_ok, gposa_dett)

	# 18) rotella: forme valide, centro del riquadro entro la lunghezza dal centro
	var rotella := {
		"$type": "spinner", "name": "S1", "material": "",
		"center": {"x": 300.0, "y": 700.0},
		"length": 94.0, "height": 60.0, "rotation": -36.0,
		"surface": "", "show_bracket": true, "angle_min": 0.0, "angle_max": 0.0,
	}
	var rs: Dictionary = g.forma(rotella)
	var fs: Array = rs.get("forme", [])
	var spin_ok: bool = rs.get("errore", "") == "" and fs.size() >= 1 and _buone(fs)
	var spin_dett := "errore=%s forme=%d" % [str(rs.get("errore", "")), fs.size()]
	if spin_ok:
		var cs := _riquadro(fs).get_center()
		spin_ok = cs.distance_to(Vector2(300.0, 700.0)) <= 94.0
		spin_dett = "centro=%s" % str(cs)
	_prova("18) rotella: forme valide e centro", spin_ok, spin_dett)

	# 17b) the wire of a gate is as wide as VPX draws it (scaled by length), not 1 unit as in the OBJ export
	var largo := _forma(g.forma({"$type": "gate", "name": "GL", "center": {"x": 300.0, "y": 700.0}, "length": 100.0, "height": 50.0,
		"rotation": 0.0, "type": 1, "show_bracket": true}).get("forme", []), "GLWire")
	_prova("17b) filo del cancello largo come in VPX", largo.size() == 1 and _riquadro(largo).size.x > 50.0 and _riquadro(largo).size.x < 160.0,
		"larghezza=%s" % (str(_riquadro(largo).size) if largo.size() == 1 else "?"))

	# 19) rotella con posa 0 e 90: la piastra cambia riquadro, la staffa no
	var spin_p0: Dictionary = rotella.duplicate(true)
	spin_p0["posa"] = 0.0
	spin_p0["rotation"] = 0.0     # with the axis along x the height of the box on the table is the reach across the axis
	var spin_p90: Dictionary = rotella.duplicate(true)
	spin_p90["posa"] = 90.0
	spin_p90["rotation"] = 0.0
	var fs0: Array = g.forma(spin_p0).get("forme", [])
	var fs90: Array = g.forma(spin_p90).get("forme", [])
	var sp0 := _forma(fs0, "S1Plate")
	var sp90 := _forma(fs90, "S1Plate")
	var sb0 := _forma(fs0, "S1Bracket")
	var sb90 := _forma(fs90, "S1Bracket")
	var spos_ok: bool = sp0.size() == 1 and sp90.size() == 1 and sb0.size() == 1 and sb90.size() == 1
	var spos_dett := "piastra=%d/%d staffa=%d/%d" % [sp0.size(), sp90.size(), sb0.size(), sb90.size()]
	if spos_ok:
		spos_ok = absf(_riquadro(sp0).size.y - 0.055 * 94.0) < 0.1 and absf(_riquadro(sp90).size.y - 0.5625 * 94.0) < 0.1 and _stesso_riquadro(_riquadro(sb0), _riquadro(sb90))
		spos_dett = "piastra0=%s piastra90=%s" % [str(_riquadro(sp0)), str(_riquadro(sp90))]
	_prova("19) rotella con posa 0 e 90", spos_ok, spos_dett)

	# 20) bersaglio: forme valide, centro del riquadro vicino alla posizione
	var bers := {
		"$type": "hittarget", "name": "H1", "material": "",
		"rot_z": 70.0, "target_type": 7,
		"position": {"x": 767.0, "y": 1190.0, "z": 0.0},
		"size": {"x": 32.0, "y": 32.0, "z": 32.0},
	}
	var rht: Dictionary = g.forma(bers)
	var fht: Array = rht.get("forme", [])
	var ht_ok: bool = rht.get("errore", "") == "" and fht.size() >= 1 and _buone(fht)
	var ht_dett := "errore=%s forme=%d" % [str(rht.get("errore", "")), fht.size()]
	if ht_ok:
		var ch := _riquadro(fht).get_center()
		ht_ok = ch.distance_to(Vector2(767.0, 1190.0)) <= 32.0
		ht_dett = "centro=%s" % str(ch)
	_prova("20) bersaglio: forme valide e centro", ht_ok, ht_dett)

	# 21) bersaglio: tutti p7i target_type 1..9
	var htt_ok := true
	var htt_dett := ""
	for t in range(1, 10):
		var bp: Dictionary = bers.duplicate(true)
		bp["target_type"] = t
		var r_tipo: Dictionary = g.forma(bp)
		var f_tipo: Array = r_tipo.get("forme", [])
		if r_tipo.get("errore", "") != "" or f_tipo.size() < 1 or not _buone(f_tipo):
			htt_ok = false
			htt_dett += "tipo=%d errore=%s forme=%d;" % [t, str(r_tipo.get("errore", "")), f_tipo.size()]
	_prova("21) bersaglio: target_type 1..9", htt_ok, htt_dett)

	# 22) bersaglio che cade con posa -52: la z minima scende di 52
	var b_cade := bers.duplicate(true)
	b_cade["target_type"] = 2
	b_cade["posa"] = 0.0
	var b_cade2 := b_cade.duplicate(true)
	b_cade2["posa"] = -52.0
	var fc1: Array = g.forma(b_cade).get("forme", [])
	var fc2: Array = g.forma(b_cade2).get("forme", [])
	var cade_ok: bool = fc1.size() == 1 and fc2.size() == 1
	var cade_dett := "forme=%d/%d" % [fc1.size(), fc2.size()]
	if cade_ok:
		var zc1 := _z_tutte(fc1)
		var zc2 := _z_tutte(fc2)
		cade_ok = absf((zc2.x - zc1.x) + 52.0) <= 0.01 and absf((zc2.y - zc1.y) + 52.0) <= 0.01
		cade_dett = "z prima=%s dopo=%s" % [str(zc1), str(zc2)]
	_prova("22) bersaglio che cade con posa -52", cade_ok, cade_dett)

	# 23) bersaglio fisso con posa 13: la base non si muove (<= 1), la cima sì
	var b_fis := bers.duplicate(true)
	b_fis["target_type"] = 9
	b_fis["posa"] = 0.0
	var b_fis2 := b_fis.duplicate(true)
	b_fis2["posa"] = 13.0
	var ff1: Array = g.forma(b_fis).get("forme", [])
	var ff2: Array = g.forma(b_fis2).get("forme", [])
	var fis_ok: bool = ff1.size() == 1 and ff2.size() == 1
	var fis_dett := "forme=%d/%d" % [ff1.size(), ff2.size()]
	if fis_ok:
		var vf1: PackedVector3Array = ff1[0]["vertici"]
		var vf2: PackedVector3Array = ff2[0]["vertici"]
		fis_ok = vf1.size() == vf2.size() and vf1.size() > 0
		if fis_ok:
			var z1 := _z_min_max(vf1)
			var dbase := 0.0
			var dcima := 1e30
			for p7i in vf1.size():
				var d: float = vf2[p7i].distance_to(vf1[p7i])
				if vf1[p7i].z <= z1.x + 0.001:
					dbase = maxf(dbase, d)
				if vf1[p7i].z >= z1.y - 0.001:
					dcima = minf(dcima, d)
			fis_ok = dbase <= 1.0 and dcima > 1.0
			fis_dett = "z=%s base=%.3f cima=%.3f" % [str(z1), dbase, dcima]
	_prova("23) bersaglio fisso con posa 13", fis_ok, fis_dett)

	# 24) cancello e rotella appoggiati su un muro alto 50: tutto sale di 50
	g.tavolo({
		"left": 0.0, "top": 0.0, "right": 952.0, "bottom": 2162.0,
		"materiali": [], "immagini": [],
		"superfici": [{
			"$type": "surface", "name": "Muro50", "image": "", "material": "",
			"side_image": "", "side_material": "", "top_material": "",
			"height_bottom": 0.0, "height_top": 50.0,
			"side_visible": true, "visible": true,
			"is_bottom_solid": false, "droppable": false,
			"dragpoints": [
				{"center": {"x": 100.0, "y": 100.0}, "position_z": 0.0, "smooth": false},
				{"center": {"x": 900.0, "y": 100.0}, "position_z": 0.0, "smooth": false},
				{"center": {"x": 900.0, "y": 2000.0}, "position_z": 0.0, "smooth": false},
				{"center": {"x": 100.0, "y": 2000.0}, "position_z": 0.0, "smooth": false},
			],
		}],
	})
	var gate_su: Dictionary = gate.duplicate(true)
	gate_su["surface"] = "Muro50"
	var rgs: Dictionary = g.forma(gate_su)
	var fgs: Array = rgs.get("forme", [])
	var gsu_ok: bool = rgs.get("errore", "") == "" and fgs.size() >= 1
	var gsu_dett := "errore=%s forme=%d" % [str(rgs.get("errore", "")), fgs.size()]
	if gsu_ok:
		var zg0 := _z_tutte(fgate)
		var zg1 := _z_tutte(fgs)
		gsu_ok = absf((zg1.x - zg0.x) - 50.0) <= 0.01 and absf((zg1.y - zg0.y) - 50.0) <= 0.01
		gsu_dett = "z prima=%s dopo=%s" % [str(zg0), str(zg1)]
	_prova("24) cancello appoggiato su un muro alto 50", gsu_ok, gsu_dett)

	var spin_su: Dictionary = rotella.duplicate(true)
	spin_su["surface"] = "Muro50"
	var rss: Dictionary = g.forma(spin_su)
	var fss: Array = rss.get("forme", [])
	var ssu_ok: bool = rss.get("errore", "") == "" and fss.size() >= 1
	var ssu_dett := "errore=%s forme=%d" % [str(rss.get("errore", "")), fss.size()]
	if ssu_ok:
		var zs0 := _z_tutte(fs)
		var zs1 := _z_tutte(fss)
		ssu_ok = absf((zs1.x - zs0.x) - 50.0) <= 0.01 and absf((zs1.y - zs0.y) - 50.0) <= 0.01
		ssu_dett = "z prima=%s dopo=%s" % [str(zs0), str(zs1)]
	_prova("25) rotella appoggiata su un muro alto 50", ssu_ok, ssu_dett)

	# 26) buca: forme valide, indici, centro del riquadro entro il raggio
	var buca := {
		"$type": "kicker", "name": "K1", "material": "",
		"center": {"x": 420.0, "y": 820.0},
		"radius": 25.0, "surface": "", "type": 3, "orientation": 0.0,
	}
	var rbuca: Dictionary = g.forma(buca)
	var fbuca: Array = rbuca.get("forme", [])
	var buca_ok: bool = rbuca.get("errore", "") == "" and fbuca.size() >= 1 and _buone(fbuca)
	var buca_dett := "errore=%s forme=%d" % [str(rbuca.get("errore", "")), fbuca.size()]
	if buca_ok:
		var cbuca := _riquadro(fbuca).get_center()
		buca_ok = cbuca.distance_to(Vector2(420.0, 820.0)) <= 25.0
		buca_dett = "centro=%s" % str(cbuca)
	_prova("26) buca: forme valide e centro", buca_ok, buca_dett)

	# 27) buca: tipi 0..6; lo 0 (invisibile) non dà forme né errori
	var btipi_ok := true
	var btipi_dett := ""
	for t in range(0, 7):
		var bk: Dictionary = buca.duplicate(true)
		bk["type"] = t
		var rbk: Dictionary = g.forma(bk)
		var fbk: Array = rbk.get("forme", [])
		if t == 0:
			if rbk.get("errore", "") != "" or fbk.size() != 0:
				btipi_ok = false
				btipi_dett += "tipo=0 errore=%s forme=%d;" % [str(rbk.get("errore", "")), fbk.size()]
		elif rbk.get("errore", "") != "" or fbk.size() < 1 or not _buone(fbk):
			btipi_ok = false
			btipi_dett += "tipo=%d errore=%s forme=%d;" % [t, str(rbk.get("errore", "")), fbk.size()]
	_prova("27) buca: tipi 0..6", btipi_ok, btipi_dett)

	# 28) sensore: forme valide, indici, centro del riquadro entro il raggio
	var sens := {
		"$type": "trigger", "name": "T1", "material": "",
		"center": {"x": 500.0, "y": 900.0},
		"radius": 32.0, "surface": "", "shape": 1, "rotation": 0.0,
		"scale_x": 1.0, "scale_y": 1.0, "wire_thickness": 0.0,
	}
	var rsen: Dictionary = g.forma(sens)
	var fsen: Array = rsen.get("forme", [])
	var sen_ok: bool = rsen.get("errore", "") == "" and fsen.size() >= 1 and _buone(fsen)
	var sen_dett := "errore=%s forme=%d" % [str(rsen.get("errore", "")), fsen.size()]
	if sen_ok:
		var csen := _riquadro(fsen).get_center()
		sen_ok = csen.distance_to(Vector2(500.0, 900.0)) <= 32.0
		sen_dett = "centro=%s" % str(csen)
	_prova("28) sensore: forme valide e centro", sen_ok, sen_dett)

	# 29) sensore: tutte le shape 0..7; la 0 (TriggerNone) non dà forme né errori
	var stipi_ok := true
	var stipi_dett := ""
	for t in range(0, 8):
		var ts: Dictionary = sens.duplicate(true)
		ts["shape"] = t
		var rts: Dictionary = g.forma(ts)
		var fts: Array = rts.get("forme", [])
		if t == 0:
			if rts.get("errore", "") != "" or fts.size() != 0:
				stipi_ok = false
				stipi_dett += "shape=0 errore=%s forme=%d;" % [str(rts.get("errore", "")), fts.size()]
		elif rts.get("errore", "") != "" or fts.size() < 1 or not _buone(fts):
			stipi_ok = false
			stipi_dett += "shape=%d errore=%s forme=%d;" % [t, str(rts.get("errore", "")), fts.size()]
	_prova("29) sensore: shape 0..7", stipi_ok, stipi_dett)

	# 30) sensore con posa 20: tutti i vertici salgono di 20
	var sens_p := sens.duplicate(true)
	sens_p["posa"] = 20.0
	var fsp: Array = g.forma(sens_p).get("forme", [])
	var sposa_ok: bool = fsp.size() >= 1 and _buone(fsp)
	var sposa_dett := "forme=%d" % fsp.size()
	if sposa_ok:
		var zs0 := _z_tutte(fsen)
		var zs1 := _z_tutte(fsp)
		sposa_ok = absf((zs1.x - zs0.x) - 20.0) <= 0.01 and absf((zs1.y - zs0.y) - 20.0) <= 0.01
		sposa_dett = "z prima=%s dopo=%s" % [str(zs0), str(zs1)]
	_prova("30) sensore con posa 20", sposa_ok, sposa_dett)

	# 31) primitiva a 4 lati, grandezza 100: riquadro 100x100x100
	var prim := {
		"$type": "primitive", "name": "P1", "material": "",
		"position": {"x": 250.0, "y": 350.0, "z": 0.0},
		"size": {"x": 100.0, "y": 100.0, "z": 100.0},
		"sides": 4, "use_mesh": false, "draw_textures_inside": false,
	}
	var rpr: Dictionary = g.forma(prim)
	var fpr: Array = rpr.get("forme", [])
	var pr_ok: bool = rpr.get("errore", "") == "" and fpr.size() == 1 and _buone(fpr)
	var pr_dett := "errore=%s forme=%d" % [str(rpr.get("errore", "")), fpr.size()]
	if pr_ok:
		var rqp := _riquadro([fpr[0]])
		var zpp := _z_tutte(fpr)
		pr_ok = absf(rqp.size.x - 100.0) <= 0.1 and absf(rqp.size.y - 100.0) <= 0.1 and absf((zpp.y - zpp.x) - 100.0) <= 0.1
		pr_ok = pr_ok and rqp.get_center().distance_to(Vector2(250.0, 350.0)) <= 100.0
		pr_dett = "rq=%s z=%s" % [str(rqp), str(zpp)]
	_prova("31) primitiva a 4 lati: riquadro 100x100x100", pr_ok, pr_dett)

	# 32) primitiva con use_mesh e mesh vuota: errore «primitiva senza mesh»
	var pr_vuota: Dictionary = prim.duplicate(true)
	pr_vuota["use_mesh"] = true
	var rpv: Dictionary = g.forma(pr_vuota)
	var fpv: Array = rpv.get("forme", [])
	_prova("32) primitiva use_mesh senza mesh: errore", str(rpv.get("errore", "")) == "primitiva senza mesh" and fpv.size() == 0,
		"errore=%s forme=%d" % [str(rpv.get("errore", "")), fpv.size()])

	# 33) primitiva con mesh_dati = un triangolo: 3 vertici, scalati e spostati da size e position
	var pr_mesh := {
		"$type": "primitive", "name": "PM", "material": "",
		"position": {"x": 300.0, "y": 400.0, "z": 10.0},
		"size": {"x": 2.0, "y": 3.0, "z": 4.0},
		"sides": 4, "use_mesh": true, "draw_textures_inside": false,
		"mesh_dati": {
			"vertici": PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)]),
			"normali": PackedVector3Array([Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 1.0)]),
			"uv": PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0)]),
			"indici": PackedInt32Array([0, 1, 2]),
		},
	}
	var rpm: Dictionary = g.forma(pr_mesh)
	var fpm: Array = rpm.get("forme", [])
	var pm_ok: bool = rpm.get("errore", "") == "" and fpm.size() == 1 and _buone(fpm)
	var pm_dett := "errore=%s forme=%d" % [str(rpm.get("errore", "")), fpm.size()]
	if pm_ok:
		var vpm: PackedVector3Array = fpm[0]["vertici"]
		pm_ok = vpm.size() == 3 and fpm[0]["indici"].size() == 3
		if pm_ok:
			pm_ok = vpm[0].distance_to(Vector3(300.0, 400.0, 10.0)) <= 0.001 \
				and vpm[1].distance_to(Vector3(302.0, 400.0, 10.0)) <= 0.001 \
				and vpm[2].distance_to(Vector3(300.0, 403.0, 10.0)) <= 0.001
			pm_dett = "vertici=%s" % str(vpm)
		else:
			pm_dett = "vertici=%d indici=%d" % [vpm.size(), fpm[0]["indici"].size()]
	_prova("33) primitiva con mesh_dati triangolo", pm_ok, pm_dett)

	# 34) buca e sensore appoggiati su un muro alto 50: tutto sale di 50
	var buca_su: Dictionary = buca.duplicate(true)
	buca_su["surface"] = "Muro50"
	var rbsu: Dictionary = g.forma(buca_su)
	var fbsu: Array = rbsu.get("forme", [])
	var bsu_ok: bool = rbsu.get("errore", "") == "" and fbsu.size() >= 1
	var bsu_dett := "errore=%s forme=%d" % [str(rbsu.get("errore", "")), fbsu.size()]
	if bsu_ok:
		var zbu0 := _z_tutte(fbuca)
		var zbu1 := _z_tutte(fbsu)
		bsu_ok = absf((zbu1.x - zbu0.x) - 50.0) <= 0.01 and absf((zbu1.y - zbu0.y) - 50.0) <= 0.01
		bsu_dett = "z prima=%s dopo=%s" % [str(zbu0), str(zbu1)]
	_prova("34) buca appoggiata su un muro alto 50", bsu_ok, bsu_dett)

	var sens_su: Dictionary = sens.duplicate(true)
	sens_su["surface"] = "Muro50"
	var rssu: Dictionary = g.forma(sens_su)
	var fssu: Array = rssu.get("forme", [])
	var ssu2_ok: bool = rssu.get("errore", "") == "" and fssu.size() >= 1
	var ssu2_dett := "errore=%s forme=%d" % [str(rssu.get("errore", "")), fssu.size()]
	if ssu2_ok:
		var zse0 := _z_tutte(fsen)
		var zse1 := _z_tutte(fssu)
		ssu2_ok = absf((zse1.x - zse0.x) - 50.0) <= 0.01 and absf((zse1.y - zse0.y) - 50.0) <= 0.01
		ssu2_dett = "z prima=%s dopo=%s" % [str(zse0), str(zse1)]
	_prova("35) sensore appoggiato su un muro alto 50", ssu2_ok, ssu2_dett)

	if g is RefCounted:
		pass
	# 28/12: la targhetta dello spinner e il filo del cancello hanno il materiale del pezzo anche senza staffa
	for tipo in ["spinner", "gate"]:
		var nomi: Array = []
		for f in g.forma({"$type": tipo, "name": "Z", "center": {"x": 100.0, "y": 100.0}, "material": "Lamiera", "show_bracket": false}).get("forme", []):
			nomi.append(str(f["materiale"]))
		_prova("materiale di " + tipo + " senza staffa", nomi.size() > 0 and nomi.all(func(n): return n == "Lamiera"), str(nomi))
	# 36-37) molla (lanciatore): fotogramma dalla posa y della punta; i tre tipi danno una forma valida
	var molla := {
		"$type": "plunger", "name": "Molla1", "material": "Lamiera", "image": "molla.png",
		"center": {"x": 900.0, "y": 2000.0}, "width": 25.0, "height": 20.0, "stroke": 80.0,
		"park_position": 0.1666667, "surface": "", "type": 1, "visible": true,
	}
	var m1920 := molla.duplicate(true)
	m1920["posa"] = 1920.0
	var r1920: Dictionary = g.forma(m1920)
	var f1920: Array = r1920.get("forme", [])
	var m2000 := molla.duplicate(true)
	m2000["posa"] = 2000.0
	var r2000: Dictionary = g.forma(m2000)
	var f2000: Array = r2000.get("forme", [])
	var y1920 := _y_min_molla(f1920)
	var y2000 := _y_min_molla(f2000)
	var ok36: bool = f1920.size() == 1 and f2000.size() == 1 \
		and absf(y1920 - 1920.0) <= 0.01 and absf(y2000 - 2000.0) <= 0.01 \
		and _indici_molla_validi(f1920) and _indici_molla_validi(f2000) \
		and str(f1920[0]["materiale"]) == "Lamiera" and str(f1920[0]["immagine"]) == "molla.png"
	_prova("36) molla moderna: posa 1920 -> y minima 1920, posa 2000 -> 2000", ok36,
		"errore=%s forme=%d y1920=%s y2000=%s" % [str(r1920.get("errore", "")), f1920.size(),
		str(y1920), str(y2000)])
	var ok37 := true
	var dett37 := ""
	for tt in [2, 1, 3]:
		var mt := molla.duplicate(true)
		mt["type"] = tt
		if tt == 3:
			mt["tip_shape"] = "0 .34; 2 .6; 3 .64; 5 .7; 7 .84; 8 .88; 9 .9; 11 .92; 14 .92; 39 .84"
		var rmt: Dictionary = g.forma(mt)
		var fmt: Array = rmt.get("forme", [])
		var buono: bool = rmt.get("errore", "") == "" and fmt.size() == 1
		if buono:
			var vt: PackedVector3Array = fmt[0]["vertici"]
			var nt: PackedVector3Array = fmt[0]["normali"]
			buono = vt.size() > 0 and (fmt[0]["indici"] as PackedInt32Array).size() > 0 and _indici_molla_validi(fmt)
			if buono:
				for v in vt:
					if not (is_finite(v.x) and is_finite(v.y) and is_finite(v.z)):
						buono = false
				for v in nt:
					if not (is_finite(v.x) and is_finite(v.y) and is_finite(v.z)):
						buono = false
		if not buono:
			ok37 = false
			dett37 += " tipo=%d errore=%s forme=%d;" % [tt, str(rmt.get("errore", "")), fmt.size()]
	_prova("37) molla piatta, moderna e su misura: forma non vuota e valori finiti", ok37, dett37)
	# 38..43) disegno dall'alto dell'editor VPX (12 pezzi)
	var gd := GeometriaVPX.new()
	var pre_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://addons/themelooh_pinball_studio/dati/predefiniti_vpx.json"))
	var tipi_disegno := ["bumper", "flipper", "gate", "hittarget", "kicker", "plunger", "primitive", "ramp", "rubber", "spinner", "surface", "trigger"]
	var pronti := {}
	for tt in tipi_disegno:
		var p: Dictionary = pre_json["tipi"][tt].duplicate(true)
		if p.has("center"):
			p["center"]["x"] = 400.0
			p["center"]["y"] = 900.0
		if p.has("position"):
			p["position"]["x"] = 400.0
			p["position"]["y"] = 900.0
		if tt in ["surface", "rubber", "trigger"]:
			var dp: Array = []
			for q in [[350.0, 850.0], [450.0, 850.0], [450.0, 950.0], [350.0, 950.0]]:
				dp.append({"center": {"x": q[0], "y": q[1], "z": 0.0}, "smooth": false, "slingshot": false,
					"has_auto_texture": true, "texture_coord": 0.0})
			p["dragpoints"] = dp
		if tt == "ramp":
			p["dragpoints"] = [
				{"center": {"x": 400.0, "y": 800.0, "z": 0.0}, "smooth": false, "slingshot": false,
					"has_auto_texture": true, "texture_coord": 0.0},
				{"center": {"x": 400.0, "y": 1000.0, "z": 0.0}, "smooth": false, "slingshot": false,
					"has_auto_texture": true, "texture_coord": 0.0}]
		if tt == "primitive":
			p["use_mesh"] = false
		pronti[tt] = p
	var ok38 := true
	var dett38 := ""
	for tt in tipi_disegno:
		var a1: Array = gd.disegno(pronti[tt], 1)
		var a2: Array = gd.disegno(pronti[tt], 2)
		var fin := true
		for tr in a1 + a2:
			for pt in (tr["p"] as PackedVector2Array):
				if not (is_finite(pt.x) and is_finite(pt.y)):
					fin = false
		if a1.size() + a2.size() == 0 or not fin:
			ok38 = false
			dett38 += "%s:%d/%d fin=%s;" % [tt, a1.size(), a2.size(), str(fin)]
	_prova("38) disegno dei 12 tipi: tratti non vuoti e punti finiti", ok38, dett38)
	# 39) bumper raggio 45: passata 2 con cerchi di raggio 45 e 67.5 al centro (400,900)
	var pb: Dictionary = pronti["bumper"].duplicate(true)
	pb["radius"] = 45.0
	var d2b: Array = gd.disegno(pb, 2)
	var c45 := false
	var c675 := false
	var raggi_b := ""
	for tr in d2b:
		if int(tr["t"]) == 2:
			var pp: PackedVector2Array = tr["p"]
			raggi_b += "%s " % str(tr["r"])
			if pp.size() == 1 and absf(pp[0].x - 400.0) < 0.01 and absf(pp[0].y - 900.0) < 0.01:
				if absf(float(tr["r"]) - 45.0) < 0.01:
					c45 = true
				if absf(float(tr["r"]) - 67.5) < 0.01:
					c675 = true
	_prova("39) bumper: cerchi di raggio 45 e 67.5 al centro", c45 and c675, "raggi=%s" % raggi_b)
	# 40) rampa: il primo poligono della passata 2 uguale a contorno(p, 7.0)
	var pr40: Dictionary = pronti["ramp"]
	var d2r: Array = gd.disegno(pr40, 2)
	var primo := PackedVector2Array()
	for tr in d2r:
		if int(tr["t"]) == 1:
			primo = tr["p"]
			break
	var cont40: PackedVector2Array = gd.contorno(pr40, 7.0).get("contorno", PackedVector2Array())
	var ok40: bool = primo.size() > 0 and primo.size() == cont40.size()
	var max_err := 0.0
	if ok40:
		for i in primo.size():
			max_err = maxf(max_err, maxf(absf(primo[i].x - cont40[i].x), absf(primo[i].y - cont40[i].y)))
		ok40 = max_err <= 0.01
	_prova("40) rampa: primo poligono della passata 2 = contorno(p, 7.0)", ok40,
		"punti=%d/%d err=%.4f" % [primo.size(), cont40.size(), max_err])
	# 41) cancello two_way vero: più tratti che con falso
	var pg1: Dictionary = pronti["gate"].duplicate(true)
	pg1["two_way"] = false
	var pg2: Dictionary = pronti["gate"].duplicate(true)
	pg2["two_way"] = true
	var n1: int = (gd.disegno(pg1, 1) as Array).size() + (gd.disegno(pg1, 2) as Array).size()
	var n2: int = (gd.disegno(pg2, 1) as Array).size() + (gd.disegno(pg2, 2) as Array).size()
	_prova("41) cancello two_way: più tratti che senza", n2 > n1, "falso=%d vero=%d" % [n1, n2])
	# 42) 500 bumper in due passate in meno di 1 secondo
	var t_disegno := Time.get_ticks_msec()
	for i in 500:
		gd.disegno(pb, 1)
		gd.disegno(pb, 2)
	var ms_disegno := Time.get_ticks_msec() - t_disegno
	_prova("42) 500 bumper in due passate in meno di 1 secondo", ms_disegno < 1000, "ms=%d" % ms_disegno)
	# 43) partgroup: Array vuoto
	var ppg: Dictionary = pre_json["tipi"]["partgroup"].duplicate(true)
	var v43a: Array = gd.disegno(ppg, 1)
	var v43b: Array = gd.disegno(ppg, 2)
	_prova("43) partgroup: disegno vuoto", v43a.is_empty() and v43b.is_empty(), "p1=%d p2=%d" % [v43a.size(), v43b.size()])
	# 44..47) disegno dall'alto degli ultimi 8 pezzi
	var tipi_nuovi := ["ball", "decal", "dispreel", "flasher", "light", "lightseq", "textbox", "timer"]
	var pronti8 := {}
	for tt in tipi_nuovi:
		var p: Dictionary = pre_json["tipi"][tt].duplicate(true)
		if p.has("center"):
			p["center"]["x"] = 400.0
			p["center"]["y"] = 900.0
		if tt in ["flasher", "light"]:
			var dp: Array = []
			for q in [[350.0, 850.0], [450.0, 850.0], [450.0, 950.0], [350.0, 950.0]]:
				dp.append({"center": {"x": q[0], "y": q[1], "z": 0.0}, "smooth": false, "slingshot": false,
					"has_auto_texture": true, "texture_coord": 0.0})
			p["dragpoints"] = dp
		if tt in ["dispreel", "textbox"]:
			p["v1"] = {"x": 300.0, "y": 300.0}
			p["v2"] = {"x": 400.0, "y": 350.0}
		pronti8[tt] = p
	var ok44 := true
	var dett44 := ""
	for tt in tipi_nuovi:
		var a1: Array = gd.disegno(pronti8[tt], 1)
		var a2: Array = gd.disegno(pronti8[tt], 2)
		var fin := true
		for tr in a1 + a2:
			for pt in (tr["p"] as PackedVector2Array):
				if not (is_finite(pt.x) and is_finite(pt.y)):
					fin = false
		if a1.size() + a2.size() == 0 or not fin:
			ok44 = false
			dett44 += "%s:%d/%d fin=%s;" % [tt, a1.size(), a2.size(), str(fin)]
	_prova("44) disegno degli ultimi 8 tipi: tratti non vuoti e punti finiti", ok44, dett44)
	# 45) pallina raggio 25: un cerchio di raggio 25 al centro (400,900)
	var d2ball: Array = gd.disegno(pronti8["ball"], 2)
	var c25 := false
	var raggi_p := ""
	for tr in d2ball:
		if int(tr["t"]) == 2:
			var pp: PackedVector2Array = tr["p"]
			raggi_p += "%s " % str(tr["r"])
			if pp.size() == 1 and absf(pp[0].x - 400.0) < 0.01 and absf(pp[0].y - 900.0) < 0.01 and absf(float(tr["r"]) - 25.0) < 0.01:
				c25 = true
	_prova("45) pallina raggio 25: cerchio di raggio 25 al centro", c25, "raggi=%s" % raggi_p)
	# 46) decalcomania 100x40 girata di 90 gradi: poligono largo 40 e alto 100
	var pdec: Dictionary = pronti8["decal"].duplicate(true)
	pdec["width"] = 100.0
	pdec["height"] = 40.0
	pdec["rotation"] = 90.0
	var d1dec: Array = gd.disegno(pdec, 1)
	var dminx := 1e30
	var dmaxx := -1e30
	var dminy := 1e30
	var dmaxy := -1e30
	for tr in d1dec:
		if int(tr["t"]) == 1:
			for pt in (tr["p"] as PackedVector2Array):
				dminx = minf(dminx, pt.x)
				dmaxx = maxf(dmaxx, pt.x)
				dminy = minf(dminy, pt.y)
				dmaxy = maxf(dmaxy, pt.y)
	var larg46: float = dmaxx - dminx
	var alt46: float = dmaxy - dminy
	_prova("46) decalcomania 100x40 girata di 90 gradi: largo 40, alto 100", absf(larg46 - 40.0) <= 0.01 and absf(alt46 - 100.0) <= 0.01,
		"largo=%.4f alto=%.4f" % [larg46, alt46])
	# 47) tutti i 20 tipi hanno tratti; partgroup no
	var ok47 := true
	var dett47 := ""
	for tt in tipi_disegno + tipi_nuovi:
		var pz: Dictionary = pronti[tt] if pronti.has(tt) else pronti8[tt]
		var b1: Array = gd.disegno(pz, 1)
		var b2: Array = gd.disegno(pz, 2)
		if b1.size() + b2.size() == 0:
			ok47 = false
			dett47 += "%s:0;" % tt
	var ppg47: Dictionary = pre_json["tipi"]["partgroup"].duplicate(true)
	if (gd.disegno(ppg47, 1) as Array).size() + (gd.disegno(ppg47, 2) as Array).size() != 0:
		ok47 = false
		dett47 += "partgroup:tratti;"
	_prova("47) tutti i 20 tipi hanno tratti, partgroup no", ok47, dett47)
	print("==== GEOMETRIA VPX: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)

func _y_min_molla(forme: Array) -> float:
	var m := 1e30
	for f in forme:
		for v in (f["vertici"] as PackedVector3Array):
			m = minf(m, v.y)
	return m

func _indici_molla_validi(forme: Array) -> bool:
	for f in forme:
		var n: int = (f["vertici"] as PackedVector3Array).size()
		var idx: PackedInt32Array = f["indici"]
		if n == 0 or idx.size() == 0 or idx.size() % 3 != 0:
			return false
		for i in idx:
			if i < 0 or i >= n:
				return false
	return true
