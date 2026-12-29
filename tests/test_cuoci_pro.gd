# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA MP9a: CuociPro scrive la cartella di cottura PRO da un pack VPX (due immagini, palla, atlante, distanza,
## play2d.json, editor2d.json, pacchetto.json, tavolo/) e rifiuta le cartelle che non sono cotture.
extends Node

const PacchettoCottura := preload("res://addons/themelooh_pinball_studio/editor/pacchetto_cottura.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, condizione: bool, dettaglio: String = "") -> void:
	if condizione:
		ok += 1
		print("OK: " + nome)
	else:
		falliti += 1
		print("FALLITO: " + nome + (" — " + dettaglio if dettaglio != "" else ""))


func _scrivi(percorso: String, testo: String) -> void:
	DirAccess.make_dir_recursive_absolute(percorso.get_base_dir())
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	f.store_string(testo)
	f.close()


func _rimuovi(percorso: String) -> void:
	if not DirAccess.dir_exists_absolute(percorso):
		return
	var d := DirAccess.open(percorso)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(percorso.path_join(f))
	for sub in d.get_directories():
		_rimuovi(percorso.path_join(sub))
	DirAccess.remove_absolute(percorso)


func _materiale(colore: int) -> Dictionary:
	return {
		"$type": "material", "type": 0, "roughness": 0.05, "opacity": 1.0, "base_color": colore,
		"glossy_color": 0, "is_opacity_active": false, "elasticity": 0.3, "elasticity_falloff": 0.0,
		"friction": 0.3, "scatter_angle": 0.0,
	}


func _rampa() -> Dictionary:
	return {
		"$type": "ramp", "name": "Rampa", "material": "Rosso", "image": "",
		"image_walls": true,
		"height_bottom": 0.0, "height_top": 100.0,
		"width_bottom": 60.0, "width_top": 60.0,
		"type": 0, "alignment": 0, "visible": true,
		"radius": 6.0, "wire_distance_x": 38.0, "wire_distance_y": 88.0,
		"left_wall_height": 62.0, "right_wall_height": 62.0,
		"left_wall_height_visible": 30.0, "right_wall_height_visible": 30.0,
		"dragpoints": [
			{"center": {"x": 200.0, "y": 1600.0}, "position_z": 0.0, "smooth": false},
			{"center": {"x": 200.0, "y": 700.0}, "position_z": 0.0, "smooth": false},
		],
	}


func _muro() -> Dictionary:
	return {
		"$type": "surface", "name": "Muro", "image": "", "material": "Playfield",
		"side_image": "", "side_material": "", "top_material": "",
		"height_bottom": 0.0, "height_top": 50.0,
		"side_visible": true, "visible": true,
		"is_bottom_solid": false, "droppable": false,
		"dragpoints": [
			{"center": {"x": 100.0, "y": 100.0}, "position_z": 0.0, "smooth": false},
			{"center": {"x": 300.0, "y": 100.0}, "position_z": 0.0, "smooth": false},
			{"center": {"x": 300.0, "y": 140.0}, "position_z": 0.0, "smooth": false},
			{"center": {"x": 100.0, "y": 140.0}, "position_z": 0.0, "smooth": false},
		],
	}


func _bumper() -> Dictionary:
	return {
		"$type": "bumper", "name": "Tondo", "material": "",
		"center": {"x": 300.0, "y": 500.0},
		"radius": 45.0, "height_scale": 90.0, "orientation": 90.0,
		"base_material": "", "skirt_material": "", "ring_material": "",
		"surface": "", "cap_visible": true, "base_visible": true,
		"ring_visible": true, "skirt_visible": true,
	}


func _ready() -> void:
	var base := "user://prova_pro"
	_rimuovi(base)
	var pack := base.path_join("pack")
	var uscita := base.path_join("uscita")
	_scrivi(pack.path_join("table.json"), '{"$type":"table","name":"Table1","left":0,"top":0,"right":952,"bottom":2162,"glass_top_height":400,"glass_bottom_height":400,"playfield_material":"Playfield","image":"","materials":["Playfield","Rosso"],"parts":["Rampa","Muro","Tondo","TargaRossa","TargaTesto","Scritta"],"collections":[],"vbs_script":"script.vbs"}')
	_scrivi(pack.path_join("manifest.json"), '{"$type":"manifest","file_format":"vpinball-pack","file_version":1,"name":"Prova","author":"","version":"1"}')
	_scrivi(pack.path_join("script.vbs"), "Option Explicit")
	_scrivi(pack.path_join("materials/Playfield.json"), EsportaVPX.testo_json(_materiale(0x604020)))
	_scrivi(pack.path_join("materials/Rosso.json"), EsportaVPX.testo_json(_materiale(255)))
	_scrivi(pack.path_join("parts/Rampa.json"), EsportaVPX.testo_json(_rampa()))
	_scrivi(pack.path_join("parts/Muro.json"), EsportaVPX.testo_json(_muro()))
	_scrivi(pack.path_join("parts/Tondo.json"), EsportaVPX.testo_json(_bumper()))

	# decalcomanie (immagine e testo) e riquadro di testo: la targa rossa, la targa con scritta e la «Scritta»
	var img_rossa := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img_rossa.fill(Color(1.0, 0.0, 0.0, 1.0))
	DirAccess.make_dir_recursive_absolute(pack.path_join("images"))
	img_rossa.save_png(ProjectSettings.globalize_path(pack.path_join("images/Rosso64.png")))
	_scrivi(pack.path_join("images/Rosso64.json"), '{"$type":"image","name":"Rosso64","import_path":"Rosso64.png","width":64,"height":64,"alpha_test":1.0,"opaque":true}')
	_scrivi(pack.path_join("parts/TargaRossa.json"), '{"$type":"decal","name":"TargaRossa","center":{"x":700,"y":1800},"width":120.0,"height":120.0,"rotation":0.0,"type":1,"sizing_type":2,"image":"Rosso64","material":"","surface":"","text":"","color":0,"vertical_text":false,"desktop_backdrop":false,"font":{"name":"Arial","size":142500,"weight":400,"italic":false}}')
	_scrivi(pack.path_join("parts/TargaTesto.json"), '{"$type":"decal","name":"TargaTesto","center":{"x":450,"y":1800},"width":200.0,"height":60.0,"rotation":0.0,"type":0,"sizing_type":2,"image":"Rosso64","material":"","surface":"","text":"PROVA","color":0,"vertical_text":false,"desktop_backdrop":false,"font":{"name":"Arial","size":142500,"weight":400,"italic":false}}')
	_scrivi(pack.path_join("parts/Scritta.json"), '{"$type":"textbox","name":"Scritta","text":"CIAO","v1":{"x":10,"y":10},"v2":{"x":110,"y":60},"visible":true}')

	var cuoci := CuociPro.new()
	add_child(cuoci)

	# 1) cuoci riesce e non dà avvisi
	var r: Dictionary = await cuoci.cuoci(pack, uscita)
	var avvisi: Array = r.get("avvisi", [])
	var avvisi_attesi := avvisi.all(func(a): return str(a).contains("Scritta"))
	_prova("1) cuoci riesce e avvisi solo per la Scritta",
		bool(r.get("ok", false)) and avvisi_attesi,
		"ok=%s messaggio=%s avvisi=%s" % [str(r.get("ok", false)), str(r.get("messaggio", "")), str(avvisi)])

	# 1b) decalcomanie sul fondo: TargaRossa rossa al centro, punto libero non rosso,
	# TargaTesto con pixel chiari e scuri, avvisi con Scritta e senza Targa
	var cam1 := CameraPro.per_tavolo(Rect2(0.0, 0.0, 952.0, 2162.0))
	var ff1: Image = Image.load_from_file(ProjectSettings.globalize_path(uscita.path_join("fondo.png")))
	if ff1 != null:
		var p_rossa := cam1.pixel(Vector3(700.0, 1800.0, 0.0))
		var c_rossa := ff1.get_pixel(clampi(roundi(p_rossa.x), 0, ff1.get_width() - 1), clampi(roundi(p_rossa.y), 0, ff1.get_height() - 1))
		_prova("7a) TargaRossa rossa al centro (700,1800)",
			c_rossa.r > c_rossa.g + 0.2 and c_rossa.r > c_rossa.b + 0.2,
			"rgba=%.3f,%.3f,%.3f,%.3f" % [c_rossa.r, c_rossa.g, c_rossa.b, c_rossa.a])
		var p_libero := cam1.pixel(Vector3(700.0, 1650.0, 0.0))
		var c_libero := ff1.get_pixel(clampi(roundi(p_libero.x), 0, ff1.get_width() - 1), clampi(roundi(p_libero.y), 0, ff1.get_height() - 1))
		_prova("7b) punto (700,1650) libero, non rosso",
			not (c_libero.r > c_libero.g + 0.2 and c_libero.r > c_libero.b + 0.2),
			"rgba=%.3f,%.3f,%.3f,%.3f" % [c_libero.r, c_libero.g, c_libero.b, c_libero.a])
		var lum_min := 1.0
		var lum_max := 0.0
		for ty in range(1772, 1829, 2):
			for tx in range(352, 549, 2):
				var pt := cam1.pixel(Vector3(float(tx), float(ty), 0.0))
				var ct := ff1.get_pixel(clampi(roundi(pt.x), 0, ff1.get_width() - 1), clampi(roundi(pt.y), 0, ff1.get_height() - 1))
				var lum := ct.r * 0.299 + ct.g * 0.587 + ct.b * 0.114
				lum_min = minf(lum_min, lum)
				lum_max = maxf(lum_max, lum)
		_prova("7c) TargaTesto con pixel chiari e scuri (scarto > 0.3)",
			lum_max - lum_min > 0.3,
			"min=%.3f max=%.3f scarto=%.3f" % [lum_min, lum_max, lum_max - lum_min])
	else:
		_prova("7) fondo.png leggibile per le decalcomanie", false, "fondo.png assente o illeggibile")
	var con_scritta := false
	var con_targa := false
	for a in avvisi:
		if str(a).contains("Scritta"):
			con_scritta = true
		if str(a).contains("Targa"):
			con_targa = true
	_prova("7d) avvisi con Scritta e senza Targa", con_scritta and not con_targa, str(avvisi))

	# 2) file della cottura e misura di distanza.bin
	var w := 0
	var h := 0
	if FileAccess.file_exists(uscita.path_join("play2d.json")):
		var js = JSON.parse_string(FileAccess.get_file_as_string(uscita.path_join("play2d.json")))
		if js is Dictionary:
			w = int(js.get("larghezza", 0))
			h = int(js.get("altezza", 0))
	var mancanti: Array = []
	for n in ["play2d.json", "fondo.png", "sopra.png", "palla.png", "atlas.png", "distanza.bin", "editor2d.json", "pacchetto.json", "tavolo/table.json"]:
		if not FileAccess.file_exists(uscita.path_join(n)):
			mancanti.append(n)
	var dl := -1
	if FileAccess.file_exists(uscita.path_join("distanza.bin")):
		var fa := FileAccess.open(uscita.path_join("distanza.bin"), FileAccess.READ)
		if fa != null:
			dl = fa.get_length()
			fa.close()
	_prova("2) file della cottura e distanza.bin di w*h*4 byte",
		mancanti.is_empty() and w > 0 and h > 0 and dl == w * h * 4,
		"mancanti=%s w=%d h=%d byte=%d attesi=%d" % [str(mancanti), w, h, dl, w * h * 4])

	# 3) misure delle due immagini, fondo opaco al centro, sopra con pixel opachi e angolo trasparente
	var fondo: Image = Image.load_from_file(ProjectSettings.globalize_path(uscita.path_join("fondo.png")))
	var sopra: Image = Image.load_from_file(ProjectSettings.globalize_path(uscita.path_join("sopra.png")))
	_prova("3a) fondo e sopra misurano w x h",
		fondo != null and sopra != null and fondo.get_width() == w and fondo.get_height() == h and sopra.get_width() == w and sopra.get_height() == h,
		"fondo=%s sopra=%s attesa=%dx%d" % [str(fondo.get_size()) if fondo != null else "null", str(sopra.get_size()) if sopra != null else "null", w, h])
	if fondo != null and sopra != null and fondo.get_width() == w and fondo.get_height() == h:
		var cam := CameraPro.per_tavolo(Rect2(0.0, 0.0, 952.0, 2162.0))
		var pc := cam.pixel(Vector3(476.0, 1081.0, 0.0))
		var cf := fondo.get_pixel(clampi(roundi(pc.x), 0, w - 1), clampi(roundi(pc.y), 0, h - 1))
		_prova("3b) fondo opaco al centro del tavolo", cf.a > 0.9, "alpha=%.3f" % cf.a)
		var opachi := 0
		for y in range(0, h, 4):
			for x in range(0, w, 4):
				if sopra.get_pixel(x, y).a > 0.5:
					opachi += 1
		var ang := sopra.get_pixel(2, 2)
		_prova("3c) sopra con pixel opachi e angolo (2,2) trasparente", opachi > 0 and ang.a <= 0.01,
			"opachi=%d angolo=%.3f" % [opachi, ang.a])

	# 4) verifica del pacchetto: nessun errore
	var rv: Dictionary = PacchettoCottura.verifica(uscita)
	print(PacchettoCottura.breve(rv))
	var errori: Array = []
	for v in rv.get("voci", []):
		if str(v.get("livello", "")) == "errore":
			errori.append(str(v.get("cosa", "")) + ": " + str(v.get("dettaglio", "")))
	_prova("4) PacchettoCottura.verifica senza voci di errore", errori.is_empty(), str(errori))

	# 5) rifare cuoci: ok, nasce .prima e non resta .tmp
	var r2: Dictionary = await cuoci.cuoci(pack, uscita)
	_prova("5) rifare cuoci lascia .prima e non .tmp",
		bool(r2.get("ok", false)) and DirAccess.dir_exists_absolute(uscita + ".prima") and not DirAccess.dir_exists_absolute(uscita + ".tmp"),
		"ok=%s prima=%s tmp=%s" % [str(r2.get("ok", false)), str(DirAccess.dir_exists_absolute(uscita + ".prima")), str(DirAccess.dir_exists_absolute(uscita + ".tmp"))])

	# 6) cartella con dentro solo nota.txt: errore e nota.txt intatto
	var sporca := base.path_join("sporca")
	_scrivi(sporca.path_join("nota.txt"), "non toccare")
	var r3: Dictionary = await cuoci.cuoci(sporca, sporca)
	var nota_ok := FileAccess.file_exists(sporca.path_join("nota.txt")) and FileAccess.get_file_as_string(sporca.path_join("nota.txt")) == "non toccare"
	_prova("6) cartella non cottura: errore e nota.txt intatto", not bool(r3.get("ok", true)) and nota_ok, str(r3.get("messaggio", "")))

	print("fondo.png: " + ProjectSettings.globalize_path(uscita.path_join("fondo.png")))
	print("sopra.png: " + ProjectSettings.globalize_path(uscita.path_join("sopra.png")))
	print("tempi: " + str(r2.get("tempi", {})))
	print("==== CUOCI PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
