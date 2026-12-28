# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA MP5: il fotografo della cottura PRO (MaterialiPro + FotografoPro) fotografa la rampa del test di geometria
## con materiale rosso opaco e poi trasparente: immagine, ritaglio, colori, pulizia e salvataggio.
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
		"left_wall_height_visible": 30.0,
		"right_wall_height_visible": 30.0,
		"dragpoints": [
			{"center": {"x": 100.0, "y": 1000.0}, "position_z": 0.0, "smooth": false},
			{"center": {"x": 100.0, "y": 600.0}, "position_z": 0.0, "smooth": true},
			{"center": {"x": 300.0, "y": 400.0}, "position_z": 0.0, "smooth": false},
		],
	}


func _materiale(trasparente: bool) -> Dictionary:
	return {
		"name": "mat_rampa", "type": 1, "wrap_lighting": 0.0, "roughness": 0.0,
		"glossy_image_lerp": 1.0, "thickness": 0.05, "edge": 1.0, "edge_alpha": 1.0,
		"opacity": 0.4 if trasparente else 1.0, "base_color": 0x0000FF, "glossy_color": 0,
		"clearcoat_color": 0, "is_opacity_active": trasparente,
	}


func _centro(cam: CameraPro, g, r: Dictionary, forme: Array) -> Vector2:
	var c: Dictionary = g.contorno(r, 4.0)
	var centri: PackedVector2Array = c.get("centri", PackedVector2Array())
	var altezze: PackedFloat32Array = c.get("altezze", PackedFloat32Array())
	if str(c.get("errore", "")) == "" and centri.size() > 0:
		var ci: int = centri.size() / 2
		return cam.pixel(Vector3(centri[ci].x, centri[ci].y, altezze[ci]))
	var s := Vector2.ZERO
	var n := 0
	for f in forme:
		for v in (f["vertici"] as PackedVector3Array):
			s += cam.pixel(v)
			n += 1
	return s / float(maxi(n, 1))


func _ready() -> void:
	var g = ClassDB.instantiate("GeometriaVPX") if ClassDB.class_exists("GeometriaVPX") else null
	_prova("0) GeometriaVPX c'è", g != null)
	if g == null:
		print("==== FOTOGRAFO PRO: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	var cam := CameraPro.per_tavolo(Rect2(0.0, 0.0, 952.0, 2162.0))
	g.tavolo({
		"left": 0.0, "top": 0.0, "right": 952.0, "bottom": 2162.0,
		"materiali": [_materiale(false)],
		"immagini": [],
	})
	var r := _rampa()
	var res: Dictionary = g.forma(r)
	var forme: Array = res.get("forme", [])
	_prova("0b) la rampa dà una forma", str(res.get("errore", "")) == "" and forme.size() > 0,
		"errore=%s forme=%d" % [str(res.get("errore", "")), forme.size()])

	var foto := FotografoPro.new()
	add_child(foto)
	foto.materiali = {"mat_rampa": _materiale(false)}
	foto.immagini = {}
	foto.prepara(cam, {})

	# 1) misura dell'immagine
	var img: Image = await foto.scatta([{"forme": forme}])
	_prova("1) l'immagine ha la misura della telecamera",
		img != null and img.get_width() == cam.w_px and img.get_height() == cam.h_px,
		"img=%s attesa=%dx%d" % [str(img.get_size()) if img != null else "null", cam.w_px, cam.h_px])
	if img == null:
		print("==== FOTOGRAFO PRO: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return

	# 2) riquadro ritagliato = riquadro in pixel dei vertici (±2 px)
	var minx := 1e30
	var miny := 1e30
	var maxx := -1e30
	var maxy := -1e30
	for f in forme:
		for v in (f["vertici"] as PackedVector3Array):
			var q: Vector2 = cam.pixel(v)
			minx = minf(minx, q.x)
			miny = minf(miny, q.y)
			maxx = maxf(maxx, q.x)
			maxy = maxf(maxy, q.y)
	var rtag := FotografoPro.ritaglia(img)
	var x0 := float(rtag["x"])
	var y0 := float(rtag["y"])
	var x1 := float(rtag["x"] + rtag["w"])
	var y1 := float(rtag["y"] + rtag["h"])
	_prova("2) il ritaglio coincide col riquadro dei vertici (±2 px)",
		absf(x0 - floorf(minx)) <= 2.0 and absf(y0 - floorf(miny)) <= 2.0
		and absf(x1 - ceilf(maxx)) <= 2.0 and absf(y1 - ceilf(maxy)) <= 2.0,
		"ritaglio=(%d,%d,%d,%d) atteso=(%.1f,%.1f,%.1f,%.1f)" % [rtag["x"], rtag["y"], rtag["w"], rtag["h"], floorf(minx), floorf(miny), ceilf(maxx), ceilf(maxy)])

	# 3) centro della rampa: alfa >= 250 e rosso dominante
	var centro := _centro(cam, g, r, forme)
	var cp := Vector2i(clampi(roundi(centro.x), 0, img.get_width() - 1), clampi(roundi(centro.y), 0, img.get_height() - 1))
	var col: Color = img.get_pixelv(cp)
	_prova("3) al centro: alfa >= 250 e rosso dominante",
		col.a8 >= 250 and col.r8 > col.g8 + 60 and col.r8 > col.b8 + 60,
		"px=%s rgba=%d,%d,%d,%d" % [str(cp), col.r8, col.g8, col.b8, col.a8])

	# 5) fuori dalla rampa: alfa 0
	var fuori: Color = img.get_pixel(2, 2)
	_prova("5) fuori dalla rampa alfa 0", fuori.a8 == 0,
		"rgba=%d,%d,%d,%d" % [fuori.r8, fuori.g8, fuori.b8, fuori.a8])

	# 6) dopo lo scatto: nessuna mesh restata, viewport spento
	var restano: int = foto.find_children("*", "MeshInstance3D", true, false).size()
	var vp: SubViewport = null
	for n in foto.find_children("*", "SubViewport", true, false):
		vp = n
	var modo := -1
	if vp != null:
		modo = vp.render_target_update_mode
	_prova("6) dopo lo scatto niente mesh e viewport spento",
		restano == 0 and vp != null and (modo == SubViewport.UPDATE_DISABLED or modo == SubViewport.UPDATE_ONCE),
		"mesh=%d modo=%d" % [restano, modo])

	# 7) salva la foto
	var err := img.save_png("user://foto_rampa_pro.png")
	print("foto: %s (errore=%d)" % [ProjectSettings.globalize_path("user://foto_rampa_pro.png"), err])
	_prova("7) foto salvata in user://foto_rampa_pro.png", err == OK, "errore=%d" % err)

	# 4) trasparente: alfa al centro tra 60 e 200
	foto.materiali = {"mat_rampa": _materiale(true)}
	var img2: Image = await foto.scatta([{"forme": forme}])
	var col2 := Color(0, 0, 0, 0)
	if img2 != null:
		col2 = img2.get_pixelv(Vector2i(clampi(roundi(centro.x), 0, img2.get_width() - 1), clampi(roundi(centro.y), 0, img2.get_height() - 1)))
	_prova("4) trasparente: alfa al centro tra 60 e 200",
		img2 != null and col2.a8 >= 60 and col2.a8 <= 200,
		"rgba=%d,%d,%d,%d" % [col2.r8, col2.g8, col2.b8, col2.a8])

	var restano2: int = foto.find_children("*", "MeshInstance3D", true, false).size()
	_prova("6b) dopo il secondo scatto niente mesh", restano2 == 0, "mesh=%d" % restano2)

	# 10) il riquadro è lo stesso ritaglio dell'immagine intera (28/12/2026, per i pezzi mobili)
	var intera: Image = await foto.scatta([{"forme": forme}])
	var ri := Rect2i(Vector2i(intera.get_size()) / 4, Vector2i(intera.get_size()) / 2 + Vector2i(1, 3))
	var pezzo_img: Image = foto.scatta_riquadro([{"forme": forme}], ri)
	var peggio := 0
	var pieni := 0
	for y in range(0, ri.size.y, 3):
		for x in range(0, ri.size.x, 3):
			var a := intera.get_pixel(ri.position.x + x, ri.position.y + y)
			var b := pezzo_img.get_pixel(x, y)
			if a.a > 0.0: pieni += 1
			peggio = maxi(peggio, maxi(absi(a.a8 - b.a8), absi(roundi((a.r * a.a - b.r * b.a) * 255.0))))
	_prova("10) scatta_riquadro uguale al ritaglio di scatta", pezzo_img.get_size() == ri.size and pieni > 100 and peggio <= 8, "peggio=%d pieni=%d" % [peggio, pieni])

	# 8) the light formula of VPX, computed by hand: white environment of force 1, no lamps, Reinhard: base 128/255 = 0.502 gives
	#    0.502 * (0.502 * 0.25 + 1) / 1.502 = 0.376, in sRGB 165; opaque or transparent. An image with alpha stays transparent
	foto.chiudi()
	var bianco := Image.create(64, 32, false, Image.FORMAT_RGBF)
	bianco.fill(Color.WHITE)
	foto.prepara(cam, {"tono": 0}, bianco)
	var piano := {"vertici": PackedVector3Array([Vector3(300, 900, 20), Vector3(600, 900, 20), Vector3(600, 1200, 20), Vector3(300, 1200, 20)]),
		"normali": PackedVector3Array([Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1)]),
		"uv": PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]),
		"indici": PackedInt32Array([0, 1, 2, 0, 2, 3]), "materiale": "g", "immagine": ""}
	var pp := Vector2i(cam.pixel(Vector3(450, 1050, 20)))
	for op in [1.0, 0.4]:
		foto.materiali = {"g": {"type": 0, "base_color": 0x808080, "glossy_color": 0, "opacity": op, "is_opacity_active": true}}
		var g8: Color = (await foto.scatta([{"forme": [piano]}])).get_pixelv(pp)
		_prova("8) grigio 128 con la luce di VPX dà 165 (opacità %.1f)" % op, absi(g8.r8 - 165) <= 2 and absf(g8.a - op) <= 0.02, "rgba=%s" % str(g8))
	var velo := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	velo.fill(Color(1, 1, 1, 0.5))
	foto.immagini = {"velo": ImageTexture.create_from_image(velo)}
	foto.materiali = {"g": {"type": 0, "base_color": 0x808080, "opacity": 1.0, "is_opacity_active": true}}
	piano["immagine"] = "velo"
	var v8: Color = (await foto.scatta([{"forme": [piano]}])).get_pixelv(pp)
	_prova("9) immagine con trasparenza", absf(v8.a - 0.5) <= 0.03, "rgba=%s" % str(v8))

	foto.chiudi()
	print("==== FOTOGRAFO PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
