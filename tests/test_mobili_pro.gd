# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA MP15a: MobiliPro calcola le pose dei pezzi mobili (scatti, perno, asse, misura)
## e impacchetta in pagine RGBA8 l'atlante dei ritagli.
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


func _ready() -> void:
	var cam: CameraPro = CameraPro.per_tavolo(Rect2(0, 0, 952, 2162))

	# 1) paletta: uno scatto, valore 2.1118, perno = pixel(center, quota)
	var fl: Dictionary = MobiliPro.pose({
		"$type": "flipper", "visible": true, "start_angle": 121.0,
		"center": {"x": 200.0, "y": 1500.0}}, 10.0, cam)
	var sc: Array = fl.get("scatti", [])
	var atteso: Vector2 = cam.pixel(Vector3(200.0, 1500.0, 10.0))
	var ok1 := sc.size() == 1 and absf(float(sc[0]["valore"]) - 2.1118) <= 0.001 \
		and absf(float(sc[0]["posa"]) - 121.0) <= 1e-4 and str(fl.get("tipo", "")) == "flipper" \
		and str(fl.get("solo", "x")) == "" and str(fl.get("extra", {}).get("modo", "")) == "ruota"
	if ok1:
		var perno: Array = fl["extra"]["perno"]
		ok1 = perno.size() == 2 and absf(float(perno[0]) - atteso.x) <= 1e-4 \
			and absf(float(perno[1]) - atteso.y) <= 1e-4
	_prova("1) paletta start 121: scatto 2.1118 e perno = pixel", ok1, str(fl))

	# 2) cancello normale: posa 90, misura 0, asse unitario, rotation 90 -> asse ~ [0, 1]
	var ga: Dictionary = MobiliPro.pose({
		"$type": "gate", "visible": true, "center": {"x": 300.0, "y": 900.0}, "rotation": 90.0}, 0.0, cam)
	var gsc: Array = ga.get("scatti", [])
	var asse: Array = ga.get("extra", {}).get("asse", [])
	var ok2 := str(ga.get("tipo", "")) == "cancello" and str(ga.get("solo", "x")) == "Wire" \
		and gsc.size() == 1 and absf(float(gsc[0]["posa"]) - 90.0) <= 1e-3 \
		and absf(float(ga.get("misura", 1.0))) <= 1e-4 and asse.size() == 2
	if ok2:
		var lung := Vector2(float(asse[0]), float(asse[1])).length()
		ok2 = absf(lung - 1.0) <= 1e-3 and absf(float(asse[0])) <= 1e-3 \
			and absf(float(asse[1]) - 1.0) <= 1e-3 and str(ga["extra"].get("modo", "")) == "stringi"
	_prova("2) cancello normale: posa 90, misura 0, asse unitario [0,1]", ok2, "%s asse=%s" % [str(ga), str(asse)])

	# 3) cancello con angle_max 1.0 -> valore 1.0
	var g3: Dictionary = MobiliPro.pose({
		"$type": "gate", "visible": true, "center": {"x": 300.0, "y": 900.0}, "angle_max": 1.0}, 0.0, cam)
	var s3: Array = g3.get("scatti", [])
	_prova("3) cancello angle_max 1.0: valore 1.0",
		s3.size() == 1 and absf(float(s3[0]["valore"]) - 1.0) <= 1e-5, str(g3))

	# 4) cancello two_way con angle_min 0.5 -> misura 0
	var g4: Dictionary = MobiliPro.pose({
		"$type": "gate", "visible": true, "two_way": true, "angle_min": 0.5,
		"center": {"x": 300.0, "y": 900.0}}, 0.0, cam)
	_prova("4) cancello two_way angle_min 0.5: misura 0",
		absf(float(g4.get("misura", 1.0))) <= 1e-5 and g4.get("scatti", []).size() == 1, str(g4))

	# 5) spinner: 0/0 non limitato -> posa 90; -30/30 -> posa 30
	var sp1: Dictionary = MobiliPro.pose({
		"$type": "spinner", "visible": true, "center": {"x": 400.0, "y": 1200.0}}, 0.0, cam)
	var sp2: Dictionary = MobiliPro.pose({
		"$type": "spinner", "visible": true, "angle_min": -30.0, "angle_max": 30.0,
		"center": {"x": 400.0, "y": 1200.0}}, 0.0, cam)
	var ok5: bool = str(sp1.get("tipo", "")) == "spinner" and str(sp1.get("solo", "x")) == "Plate" \
		and sp1.get("scatti", []).size() == 1 and absf(float(sp1["scatti"][0]["posa"]) - 90.0) <= 1e-4
	if ok5:
		ok5 = sp2.get("scatti", []).size() == 1 and absf(float(sp2["scatti"][0]["posa"]) - 30.0) <= 1e-4
	_prova("5) spinner 0/0 -> 90 e -30/30 -> 30", ok5, "sp1=%s sp2=%s" % [str(sp1), str(sp2)])

	# 6) bersaglio tipo 2 -> 5 valori crescenti da -52 a 0; tipo 4 -> 4 valori fino a 13
	var b2: Dictionary = MobiliPro.pose({"$type": "hittarget", "visible": true, "target_type": 2}, 0.0, cam)
	var b4: Dictionary = MobiliPro.pose({"$type": "hittarget", "visible": true, "target_type": 4}, 0.0, cam)
	var v2: Array = []
	for s in b2.get("scatti", []):
		v2.append(float(s["valore"]))
	var v4: Array = []
	for s in b4.get("scatti", []):
		v4.append(float(s["valore"]))
	var crescente := func(a: Array) -> bool:
		for k in range(1, a.size()):
			if a[k] < a[k - 1]:
				return false
		return true
	var ok6: bool = str(b2.get("tipo", "")) == "bersaglio" and v2.size() == 5 \
		and absf(v2[0] + 52.0) <= 1e-4 and absf(v2[4]) <= 1e-4 and crescente.call(v2) \
		and v4.size() == 4 and absf(v4[0]) <= 1e-4 and absf(v4[3] - 13.0) <= 1e-4 \
		and crescente.call(v4)
	_prova("6) bersaglio tipo 2 (5 da -52 a 0) e tipo 4 (4 fino a 13)", ok6, "v2=%s v4=%s" % [str(v2), str(v4)])

	# 7) sensore forma 6 (WireD): -25, -12.5, 0 e animazione forma WireD; forma 0 -> {}
	var tr: Dictionary = MobiliPro.pose({
		"$type": "trigger", "visible": true, "shape": 6,
		"center": {"x": 500.0, "y": 700.0}, "radius": 40.0}, 0.0, cam)
	var tv: Array = []
	for s in tr.get("scatti", []):
		tv.append(float(s["valore"]))
	var anim: Dictionary = tr.get("parte", {}).get("animazione", {})
	var ok7 := str(tr.get("tipo", "")) == "trigger" and tv.size() == 3 \
		and absf(tv[0] + 25.0) <= 1e-4 and absf(tv[1] + 12.5) <= 1e-4 and absf(tv[2]) <= 1e-4 \
		and str(anim.get("forma", "")) == "WireD"
	var tr0: Dictionary = MobiliPro.pose({"$type": "trigger", "visible": true, "shape": 0}, 0.0, cam)
	_prova("7) trigger forma 6 -> -25,-12.5,0 WireD; forma 0 -> {}", ok7 and tr0.is_empty(),
		"tv=%s anim=%s zero=%s" % [str(tv), str(anim), str(tr0)])

	# 8) bumper offset 52.2959 scala 70 -> limite -87.2959 e anello = valore; tutto nascosto -> {}
	var bu: Dictionary = MobiliPro.pose({
		"$type": "bumper", "ring_drop_offset": 52.2959, "height_scale": 70.0}, 0.0, cam)
	var bsc: Array = bu.get("scatti", [])
	var ok8: bool = str(bu.get("tipo", "")) == "bumper" and bsc.size() == 3 \
		and absf(float(bsc[0]["valore"]) + 87.2959) <= 1e-4 \
		and str(bu.get("solo", "x")) == "" and bu.get("extra", {}).size() == 2
	if ok8:
		for s in bsc:
			if absf(float(s.get("anello", 999.0)) - float(s["valore"])) > 1e-6:
				ok8 = false
	var bun: Dictionary = MobiliPro.pose({
		"$type": "bumper", "ring_visible": false, "cap_visible": false,
		"base_visible": false, "skirt_visible": false}, 0.0, cam)
	_prova("8) bumper limite -87.2959 con anello = valore; tutto nascosto -> {}",
		ok8 and bun.is_empty(), "bu=%s nascosto=%s" % [str(bu), str(bun)])

	# 9) visible falso -> {}
	var vf: Dictionary = MobiliPro.pose({"$type": "flipper", "visible": false, "start_angle": 10.0}, 0.0, cam)
	_prova("9) visible falso -> {}", vf.is_empty(), str(vf))

	# 10) impacchetta 40 rettangoli colorati con lato 256
	var lato := 256
	var colori: Array = []
	var misure: Array = []
	var ritagli: Array = []
	for i in 40:
		var w := 20 + (i * 13) % 40
		var h := 15 + (i * 7) % 35
		var col := Color8((i * 6) % 256, (255 - i * 6) % 256, (i * 37) % 256, 255)
		var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
		im.fill(col)
		ritagli.append(im)
		colori.append(col)
		misure.append(Vector2i(w, h))
	var pac: Dictionary = MobiliPro.impacchetta(ritagli, lato)
	var pagine: Array = pac.get("pagine", [])
	var posti: Array = pac.get("posti", [])
	var ok10 := pagine.size() >= 1 and posti.size() == 40
	var dett10 := "pagine=%d posti=%d" % [pagine.size(), posti.size()]
	var rett: Array = []
	for pi in pagine.size():
		var img_p: Image = pagine[pi]
		if img_p.get_width() != lato or img_p.get_height() > lato or img_p.get_height() <= 0 \
				or img_p.get_height() % 4 != 0:
			ok10 = false
			dett10 += " pagina %d misura %dx%d" % [pi, img_p.get_width(), img_p.get_height()]
		rett.append([])
	if ok10:
		for i in 40:
			var po: Dictionary = posti[i]
			var pi: int = int(po["pagina"])
			if pi < 0 or pi >= pagine.size():
				ok10 = false
				dett10 += " posti[%d] pagina %d" % [i, pi]
				break
			var img_p: Image = pagine[pi]
			var wf := float(img_p.get_width())
			var hf := float(img_p.get_height())
			var x0 := roundi(float(po["u0"]) * wf)
			var y0 := roundi(float(po["v0"]) * hf)
			var x1 := roundi(float(po["u1"]) * wf)
			var y1 := roundi(float(po["v1"]) * hf)
			var m: Vector2i = misure[i]
			if x1 - x0 != m.x or y1 - y0 != m.y or x0 < 0 or y0 < 0 or x1 > lato or y1 > img_p.get_height():
				ok10 = false
				dett10 += " rett %d %s != %s" % [i, str(Rect2i(x0, y0, x1 - x0, y1 - y0)), str(m)]
				break
			rett[pi].append(Rect2i(x0, y0, x1 - x0, y1 - y0))
			var c: Color = img_p.get_pixel(x0 + (x1 - x0) / 2, y0 + (y1 - y0) / 2)
			var att: Color = colori[i]
			if absf(c.r - att.r) > 0.01 or absf(c.g - att.g) > 0.01 or absf(c.b - att.b) > 0.01:
				ok10 = false
				dett10 += " colore %d %s != %s" % [i, str(c), str(att)]
				break
	if ok10:
		for pi in rett.size():
			var lista: Array = rett[pi]
			for a in lista.size():
				for b in range(a + 1, lista.size()):
					var ra: Rect2i = lista[a]
					var rb: Rect2i = lista[b]
					var gx: int = maxi(ra.position.x - (rb.position.x + rb.size.x),
						rb.position.x - (ra.position.x + ra.size.x))
					var gy: int = maxi(ra.position.y - (rb.position.y + rb.size.y),
						rb.position.y - (ra.position.y + ra.size.y))
					if gx < 2 and gy < 2:
						ok10 = false
						dett10 += " toccati in pagina %d: %s %s" % [pi, str(ra), str(rb)]
						break
				if not ok10:
					break
			if not ok10:
				break
	_prova("10) impacchetta 40 rettangoli lato 256: pagine, distanze, colori", ok10, dett10)

	# 11) null e immagine più grande del lato
	var grande := Image.create(400, 100, false, Image.FORMAT_RGBA8)
	grande.fill(Color(1, 0, 0, 1))
	var alta := Image.create(50, 400, false, Image.FORMAT_RGBA8)
	alta.fill(Color(0, 1, 0, 1))
	var pac11: Dictionary = MobiliPro.impacchetta([null, grande, alta], 256)
	var pg11: Array = pac11.get("pagine", [])
	var po11: Array = pac11.get("posti", [])
	var ok11 := po11.size() == 3 and pg11.size() >= 1
	var dett11 := "pagine=%d posti=%s" % [pg11.size(), str(po11)]
	if ok11:
		var p0: Dictionary = po11[0]
		ok11 = int(p0["pagina"]) == 0 and float(p0["u0"]) == 0.0 and float(p0["u1"]) == 0.0 \
			and float(p0["v0"]) == 0.0 and float(p0["v1"]) == 0.0
		for k in [1, 2]:
			var pk: Dictionary = po11[k]
			var piki: int = int(pk["pagina"])
			if piki < 0 or piki >= pg11.size():
				ok11 = false
				break
			var imgk: Image = pg11[piki]
			ok11 = ok11 and float(pk["u1"]) > float(pk["u0"]) and float(pk["v1"]) > float(pk["v0"]) \
				and imgk.get_width() == 256 and imgk.get_height() <= 256
		ok11 = ok11 and grande.get_width() == 400 and grande.get_height() == 100
	_prova("11) null e immagini più grandi del lato", ok11, dett11)

	# 12) elenco vuoto -> 1 pagina 4x4
	var pac12: Dictionary = MobiliPro.impacchetta([])
	var pg12: Array = pac12.get("pagine", [])
	var ok12: bool = pg12.size() == 1 and pac12.get("posti", []).size() == 0
	if ok12:
		var img12: Image = pg12[0]
		ok12 = img12.get_width() == 4 and img12.get_height() == 4 \
			and img12.get_pixel(0, 0).a == 0.0
	_prova("12) elenco vuoto -> 1 pagina 4x4 trasparente", ok12, str(pac12))

	# 13-14) molla: tipo lanciatore, valori crescenti da y-stroke a y col riposo, passo <= 2 pixel; vuoto se nascosta
	var mo: Dictionary = MobiliPro.pose({
		"$type": "plunger", "visible": true, "center": {"x": 900.0, "y": 2000.0},
		"stroke": 80.0, "park_position": 0.1666667}, 0.0, cam)
	var ms: Array = mo.get("scatti", [])
	var mv: Array = []
	for s in ms:
		mv.append(float(s["valore"]))
	var ok13: bool = str(mo.get("tipo", "")) == "lanciatore" and mv.size() >= 2 and mv.size() <= 90 \
		and absf(float(mv[0]) - 1920.0) <= 1e-4 and absf(float(mv[mv.size() - 1]) - 2000.0) <= 1e-4
	if ok13:
		var riposo := 1920.0 + 0.1666667 * 80.0
		var c_riposo := false
		for i in mv.size():
			if absf(float(mv[i]) - riposo) <= 1e-3:
				c_riposo = true
			if i > 0:
				if float(mv[i]) <= float(mv[i - 1]):
					ok13 = false
				if (float(mv[i]) - float(mv[i - 1])) * cam.k > 2.0 + 1e-6:
					ok13 = false
			if absf(float(ms[i]["posa"]) - float(ms[i]["valore"])) > 1e-6:
				ok13 = false
		if not c_riposo:
			ok13 = false
	_prova("13) molla: tipo lanciatore, valori crescenti da 1920 a 2000 col riposo", ok13,
		"tipo=%s n=%d primo=%s ultimo=%s" % [str(mo.get("tipo", "")), mv.size(),
		str(mv[0]) if mv.size() > 0 else "?", str(mv[mv.size() - 1]) if mv.size() > 0 else "?"])
	var mo_vis: Dictionary = MobiliPro.pose({
		"$type": "plunger", "visible": false, "center": {"x": 900.0, "y": 2000.0}, "stroke": 80.0}, 0.0, cam)
	_prova("14) molla non visibile -> {}", mo_vis.is_empty(), str(mo_vis))
	print("==== MOBILI PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
