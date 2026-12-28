# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA MP4: la telecamera dall'alto della cottura PRO (CameraPro) e la mappa delle distanze (GeometriaVPX.distanze),
## letta con Play2DPalla.table_height_at.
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


func _quad(x0: float, y0: float, x1: float, y1: float, z: float) -> Dictionary:
	var v := PackedVector3Array([
		Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z),
	])
	return {"vertici": v, "indici": PackedInt32Array([0, 1, 2, 0, 2, 3])}


func _dati(cam: CameraPro, mappa: PackedFloat32Array) -> Play2DDati:
	var d := Play2DDati.new()
	var p: Dictionary = cam.per_play2d()
	d.larghezza = int(p["larghezza"])
	d.altezza = int(p["altezza"])
	d.baked_w = float(p["larghezza"])
	d.baked_h = float(p["altezza"])
	d.camera = PackedFloat64Array(p["camera"])
	d.inv_vp = PackedFloat64Array(p["inv_vp"])
	d.z_vicino = float(p["z_vicino"])
	d.distanza = mappa
	return d


func _rampa() -> Dictionary:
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
		"type": 0,
		"alignment": 0,
		"visible": true,
		"radius": 6.0,
		"wire_distance_x": 38.0,
		"wire_distance_y": 88.0,
		"left_wall_height": 62.0,
		"right_wall_height": 62.0,
		"left_wall_height_visible": 0.0,
		"right_wall_height_visible": 0.0,
		"dragpoints": [
			{"center": {"x": 100.0, "y": 1000.0}, "position_z": 0.0, "smooth": false},
			{"center": {"x": 100.0, "y": 600.0}, "position_z": 0.0, "smooth": true},
			{"center": {"x": 300.0, "y": 400.0}, "position_z": 0.0, "smooth": false},
		],
	}


func _ready() -> void:
	# 1) CameraPro.per_tavolo: angoli in y = 173 e 2160, x simmetriche
	var cam := CameraPro.per_tavolo(Rect2(0, 0, 952, 2162))
	var p00 := cam.pixel(Vector3(0, 0, 0))
	var p11 := cam.pixel(Vector3(952, 2162, 0))
	_prova("1a) angoli in y = 173 e 2160", absf(p00.y - 173.0) <= 0.01 and absf(p11.y - 2160.0) <= 0.01,
		"y0=%f y1=%f" % [p00.y, p11.y])
	_prova("1b) x simmetriche dentro l'immagine",
		absf(p00.x + p11.x - cam.w_px) <= 0.01 and p00.x > 0.0 and p11.x < cam.w_px,
		"x0=%f x1=%f w=%d" % [p00.x, p11.x, cam.w_px])

	# 2) quadrato a z = 0 quanto il tavolo + 100x100 a z = 80 al centro
	var forme: Array = [
		_quad(0.0, 0.0, 952.0, 2162.0, 0.0),
		_quad(426.0, 1031.0, 526.0, 1131.0, 80.0),
	]
	var t0 := Time.get_ticks_msec()
	var mappa: PackedFloat32Array = GeometriaVPX.distanze(forme, cam.dizionario())
	var ms_piano := Time.get_ticks_msec() - t0
	var dati := _dati(cam, mappa)
	var p_alto := cam.pixel(Vector3(476.0, 1081.0, 80.0))
	var q_alto := Play2DPalla.table_height_at(dati, int(floor(p_alto.x)), int(floor(p_alto.y)))
	var p_piano := cam.pixel(Vector3(200.0, 500.0, 0.0))
	var q_piano := Play2DPalla.table_height_at(dati, int(floor(p_piano.x)), int(floor(p_piano.y)))
	var q_fuori_sopra := Play2DPalla.table_height_at(dati, 2, 2)
	var q_fuori_lato := Play2DPalla.table_height_at(dati, 2, cam.h_px / 2)
	_prova("2a) quota 80 al centro del quadrato alto", absf(q_alto - 80.0) <= 0.05, "quota=%f" % q_alto)
	_prova("2b) quota 0 sul piano", absf(q_piano - 0.0) <= 0.05, "quota=%f" % q_piano)
	_prova("2c) quota -1e9 fuori", absf(q_fuori_sopra + 1e9) <= 0.05 and absf(q_fuori_lato + 1e9) <= 0.05,
		"sopra=%f lato=%f" % [q_fuori_sopra, q_fuori_lato])

	# 3) la rampa di test_geometria_vpx (0 -> 80, muri 0): la quota letta coincide con l'altezza del contorno
	var g = ClassDB.instantiate("GeometriaVPX")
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
	var r := _rampa()
	var res: Dictionary = g.forma(r)
	var forme_rampa: Array = res.get("forme", [])
	var t1 := Time.get_ticks_msec()
	var mappa_rampa: PackedFloat32Array = GeometriaVPX.distanze(forme_rampa, cam.dizionario())
	var ms_rampa := Time.get_ticks_msec() - t1
	var dati_rampa := _dati(cam, mappa_rampa)
	var c: Dictionary = g.contorno(r, 4.0)
	var letto_ok := false
	var dett := "errore=%s forme=%d" % [str(res.get("errore", "")), forme_rampa.size()]
	if str(c.get("errore", "")) == "" and forme_rampa.size() > 0:
		var centri: PackedVector2Array = c["centri"]
		var altezze: PackedFloat32Array = c["altezze"]
		var n: int = altezze.size()
		letto_ok = n >= 5
		var peggiore := 0.0
		for j in range(5):
			var i: int = clampi(roundi(float(n - 1) * (float(j) + 0.5) / 5.0), 0, n - 1)
			var pp := cam.pixel(Vector3(centri[i].x, centri[i].y, altezze[i]))
			var q := Play2DPalla.table_height_at(dati_rampa, int(floor(pp.x)), int(floor(pp.y)))
			var err := absf(q - altezze[i])
			peggiore = maxf(peggiore, err)
			if err > 0.6:
				letto_ok = false
		dett = "n=%d errore_max=%f" % [n, peggiore]
	_prova("3) rampa 0->80, muri 0: quota = altezza contorno (±0.6)", letto_ok, dett)

	# 4) tempo: piano + rampa sotto 1 secondo
	_prova("4) piano + rampa sotto 1 secondo", ms_piano + ms_rampa < 1000, "ms=%d+%d" % [ms_piano, ms_rampa])

	print("==== CAMERA PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
