# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA D1c7 (18/12/2026): la texture del DMD (DmdVista) da un fotogramma finto 128x32: dimensioni giuste, pixel
## accesi dove il frame è acceso, e NESSUN aggiornamento se il frame_id non cambia. Senza finestra, senza tavoli.
## Avvio: godot --headless --path . res://tests/test_dmd_vista.tscn
extends Node

var ok := 0
var falliti := 0

const DmdVista := preload("res://addons/themelooh_pinball_studio/grafica/dmd_vista.gd")

func _ready() -> void:
	await get_tree().process_frame
	ok = 0
	falliti = 0
	# fotogramma 1: 128x32 LUM32F, acceso il punto (10, 5)
	var d1 := {"larghezza": 128, "altezza": 32, "formato": 1, "frame_id": 7, "dati": PackedByteArray()}
	var b := PackedByteArray()
	b.resize(128 * 32 * 4)
	b.encode_float((5 * 128 + 10) * 4, 1.0)
	d1["dati"] = b
	var v = DmdVista.new()
	var agg1: bool = v.aggiorna(d1)
	if agg1 and v.texture != null and v.texture.get_size() == Vector2(128, 32):
		ok += 1
		print("OK       texture 128x32 creata (aggiornamenti=", v.aggiornamenti, ")")
	else:
		falliti += 1
		print("FALLITO  texture: ", agg1, " ", v.texture.get_size() if v.texture != null else Vector2.ZERO)
	var img: Image = v.texture.get_image()
	var acceso := img.get_pixel(10, 5).r
	var spento := img.get_pixel(0, 0).r
	if acceso > 0.9 and spento < 0.1:
		ok += 1
		print("OK       pixel acceso dove il frame è acceso (", acceso, "), spento altrove (", spento, ")")
	else:
		falliti += 1
		print("FALLITO  pixel: acceso=", acceso, " spento=", spento)
	var agg2: bool = v.aggiorna(d1)
	if not agg2 and v.aggiornamenti == 1:
		ok += 1
		print("OK       frame_id uguale: nessun aggiornamento (aggiornamenti=", v.aggiornamenti, ")")
	else:
		falliti += 1
		print("FALLITO  frame_id uguale: aggiornato=", agg2, " aggiornamenti=", v.aggiornamenti)
	# fotogramma 2: frame_id nuovo, acceso il punto (20, 6) a metà luminanza
	var d2 := {"larghezza": 128, "altezza": 32, "formato": 1, "frame_id": 8, "dati": PackedByteArray()}
	var b2 := PackedByteArray()
	b2.resize(128 * 32 * 4)
	b2.encode_float((6 * 128 + 20) * 4, 0.5)
	d2["dati"] = b2
	var agg3: bool = v.aggiorna(d2)
	img = v.texture.get_image()
	var mezzo := img.get_pixel(20, 6).r
	if agg3 and v.aggiornamenti == 2 and v.frame_id == 8 and absf(mezzo - 0.5) < 0.05 and img.get_pixel(10, 5).r < 0.1:
		ok += 1
		print("OK       frame_id nuovo: texture rifatta, pixel (20,6)=", mezzo)
	else:
		falliti += 1
		print("FALLITO  frame_id nuovo: agg=", agg3, " n=", v.aggiornamenti, " mezzo=", mezzo)
	# SRGB888: tre byte per punto
	var d3 := {"larghezza": 4, "altezza": 2, "formato": 2, "frame_id": 9, "dati": PackedByteArray()}
	var b3 := PackedByteArray()
	b3.resize(4 * 2 * 3)
	b3[0] = 255
	b3[1] = 128
	b3[2] = 0
	d3["dati"] = b3
	var v3 = DmdVista.new()
	if v3.aggiorna(d3) and v3.texture.get_size() == Vector2(4, 2):
		var c: Color = v3.texture.get_image().get_pixel(0, 0)
		if c.r > 0.9 and c.g > 0.4 and c.g < 0.6 and c.b < 0.1:
			ok += 1
			print("OK       SRGB888: 4x2, pixel (0,0) = ", c)
		else:
			falliti += 1
			print("FALLITO  SRGB888 pixel: ", c)
	else:
		falliti += 1
		print("FALLITO  SRGB888: texture non creata")
	# dizionario vuoto: nessun aggiornamento, nessun crash
	if not v.aggiorna({}):
		ok += 1
		print("OK       dizionario vuoto: nessun aggiornamento")
	else:
		falliti += 1
		print("FALLITO  dizionario vuoto")
	# H1: SRGB565 (formato 3) decodificato in RGB8 come prima: 5-6-5 espanso con *255/31 e *255/63
	var d4 := {"larghezza": 4, "altezza": 2, "formato": 3, "frame_id": 12, "dati": PackedByteArray()}
	var b4 := PackedByteArray()
	b4.resize(4 * 2 * 2)
	var colori565 := [0xF800, 0x07E0, 0x001F, 0xFFFF, 0x8410, 0x0000, 0x7BEF, 0x4208]
	for i in colori565.size():
		b4[i * 2] = int(colori565[i]) & 0xFF
		b4[i * 2 + 1] = (int(colori565[i]) >> 8) & 0xFF
	d4["dati"] = b4
	var v4 = DmdVista.new()
	if v4.aggiorna(d4) and v4.texture.get_size() == Vector2(4, 2):
		var img4: Image = v4.texture.get_image()
		var c0 := img4.get_pixel(0, 0)
		var c4b := img4.get_pixel(0, 1)
		if int(round(c0.r * 255.0)) == 255 and int(round(c0.g * 255.0)) == 0 and int(round(c0.b * 255.0)) == 0 \
			and int(round(img4.get_pixel(1, 0).g * 255.0)) == 255 and int(round(img4.get_pixel(2, 0).b * 255.0)) == 255 \
			and int(round(img4.get_pixel(3, 0).r * 255.0)) == 255 and int(round(img4.get_pixel(3, 0).g * 255.0)) == 255 \
			and int(round(img4.get_pixel(3, 0).b * 255.0)) == 255 \
			and int(round(c4b.r * 255.0)) == 131 and int(round(c4b.g * 255.0)) == 129 and int(round(c4b.b * 255.0)) == 131:
			ok += 1
			print("OK       SRGB565: 4x2, rosso/verde/blu/bianco e 0x8410=(131,129,131) uguali")
		else:
			falliti += 1
			print("FALLITO  SRGB565 pixel: (0,0)=", c0, " (0,1)=", c4b)
	else:
		falliti += 1
		print("FALLITO  SRGB565: texture non creata")
	_prova_tabellone()
	_prova_formato2()
	print("==== DMD VISTA: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


## D1c7b: il tabellone in alto (Hud) mostra il DMD quando c'è un fotogramma e nessun flasher DMD del tavolo lo
## mostra; proporzioni del DMD mantenute (4:1) e centrato nella fascia.
func _prova_tabellone() -> void:
	var HudScript = load("res://addons/themelooh_pinball_studio/interfaccia/hud.gd")
	var hud = HudScript.new()
	hud._alto = 150.0
	hud.prepara_dmd()
	var d := {"larghezza": 128, "altezza": 32, "formato": 1, "frame_id": 3, "dati": PackedByteArray()}
	var b := PackedByteArray()
	b.resize(128 * 32 * 4)
	b.encode_float((5 * 128 + 10) * 4, 1.0)
	d["dati"] = b
	if not HudScript.mostra_dmd_in_tabellone(d, false, true):
		falliti += 1
		print("FALLITO  tabellone: con fotogramma e nessun flasher DMD dovrebbe mostrarlo")
	else:
		ok += 1
		print("OK       tabellone: con fotogramma e nessun flasher DMD -> mostra il DMD")
	if HudScript.mostra_dmd_in_tabellone(d, true, true):
		falliti += 1
		print("FALLITO  tabellone: con un flasher DMD non dovrebbe mostrarlo")
	else:
		ok += 1
		print("OK       tabellone: con un flasher DMD -> NON lo mostra")
	if HudScript.mostra_dmd_in_tabellone({}, false, true) or HudScript.mostra_dmd_in_tabellone(d, false, false):
		falliti += 1
		print("FALLITO  tabellone: senza fotogramma o senza script vero non dovrebbe mostrarlo")
	else:
		ok += 1
		print("OK       tabellone: senza fotogramma (o senza script vero) resta com'era")
	var mostrato: bool = hud.aggiorna_dmd(d, true)
	var nodo: TextureRect = hud._dmd_nodo
	if mostrato and nodo != null and nodo.visible and nodo.texture != null and nodo.texture.get_size() == Vector2(128, 32):
		ok += 1
		print("OK       tabellone: nodo DMD visibile, texture 128x32")
	else:
		falliti += 1
		print("FALLITO  tabellone: nodo/texture ", mostrato, " ", nodo)
	var r := Rect2(nodo.position, nodo.size)
	if absf(r.size.x / r.size.y - 4.0) < 0.001 and r.size.x <= 720.0 and r.size.y <= 150.0 \
		and absf(r.position.x - (720.0 - r.size.x) * 0.5) < 0.01 and absf(r.position.y - (150.0 - r.size.y) * 0.5) < 0.01:
		ok += 1
		print("OK       tabellone: proporzioni 4:1 centrato nella fascia (", r.size.x, "x", r.size.y, " in ", r.position, ")")
	else:
		falliti += 1
		print("FALLITO  tabellone riquadro: ", r)
	if not hud.aggiorna_dmd(d, false) and not nodo.visible:
		ok += 1
		print("OK       tabellone: non mostrato -> nodo nascosto")
	else:
		falliti += 1
		print("FALLITO  tabellone: nascondere")
	# D1c7c: uniformi del materiale del tabellone = valori di Settings_properties.inl per il profilo 1 (Plasma)
	# dopo la stessa conversione di SetupDMDRender (Renderer.cpp:334-346, 1125-1149)
	var mat: ShaderMaterial = nodo.material
	var vci: Vector4 = mat.get_shader_parameter("vColor_Intensity")
	var sca: Vector4 = mat.get_shader_parameter("staticColor_Alpha")
	var dp: Vector4 = mat.get_shader_parameter("displayProperties")
	var vra: Vector4 = mat.get_shader_parameter("vRes_Alpha_time")
	var inv := func(c: float) -> float:
		return c / 12.92 if c <= 0.04045 else pow(c / 1.055 + 0.055 / 1.055, 2.4)
	var tr: float = inv.call(255.0 / 255.0)
	var tg: float = inv.call(82.0 / 255.0)
	var tb: float = inv.call(45.0 / 255.0)
	var ul: float = inv.call(64.0 / 255.0)
	if absf(vci.x - tr * 25.0) < 1e-3 and absf(vci.y - tg * 25.0) < 1e-3 and absf(vci.z - tb * 25.0) < 1e-3 \
		and absf(vci.w - 0.1) < 1e-6 \
		and absf(sca.x - ul) < 1e-4 and absf(sca.y - ul) < 1e-4 and absf(sca.z - ul) < 1e-4 and absf(sca.w - 2.0) < 1e-6 \
		and absf(dp.x - 0.0) < 1e-6 and absf(dp.y - 0.56) < 1e-6 and absf(dp.z - 0.53) < 1e-6 \
		and absf(vra.x - 128.0) < 1e-6 and absf(vra.y - 32.0) < 1e-6 and absf(vra.z) < 1e-6:
		ok += 1
		print("OK       uniformi profilo 1 (Plasma): DotTint 0x2D52FF, DotBrightness 25, DotSize 0.6, DotSharpness 0.90, DiffuseGlow 0.1")
	else:
		falliti += 1
		print("FALLITO  uniformi profilo 1: vci=", vci, " sca=", sca, " dp=", dp, " vra=", vra)
	var sh = load("res://addons/themelooh_pinball_studio/grafica/dmd_vivo.gdshader")
	if sh is Shader and (sh as Shader).code.length() > 100:
		ok += 1
		print("OK       dmd_vivo.gdshader si carica (", (sh as Shader).code.length(), " caratteri)")
	else:
		falliti += 1
		print("FALLITO  dmd_vivo.gdshader non caricato")
	hud.free()


## gli stessi colori, le uniformi accendono coloredDMD (displayProperties.x = 1) e lo shader campiona la texture del
## CanvasItem (TEXTURE), non un sampler mai riempito (era la causa del DMD spento nel tabellone).
func _prova_formato2() -> void:
	var d := {"larghezza": 8, "altezza": 4, "formato": 2, "frame_id": 11, "dati": PackedByteArray()}
	var b := PackedByteArray()
	b.resize(8 * 4 * 3)  # tutto nero = punti spenti
	# indice del punto -> tre byte RGB: rosso, verde, bianco, colore scuro
	var accesi := {0: [255, 0, 0], 1: [0, 255, 0], 2: [255, 255, 255], 9: [12, 34, 56]}
	for idx in accesi:
		var c3: Array = accesi[idx]
		b[int(idx) * 3] = int(c3[0])
		b[int(idx) * 3 + 1] = int(c3[1])
		b[int(idx) * 3 + 2] = int(c3[2])
	d["dati"] = b
	var v = DmdVista.new()
	if v.aggiorna(d) and v.formato == 2 and v.texture != null and v.texture.get_size() == Vector2(8, 4):
		var img: Image = v.texture.get_image()
		var uguali := true
		for idx in accesi:
			var c3: Array = accesi[idx]
			var px := img.get_pixel(int(idx) % 8, int(idx) / 8)
			if int(round(px.r * 255.0)) != int(c3[0]) or int(round(px.g * 255.0)) != int(c3[1]) \
				or int(round(px.b * 255.0)) != int(c3[2]):
				uguali = false
		var spento := img.get_pixel(4, 0)
		if uguali and spento.r == 0.0 and spento.g == 0.0 and spento.b == 0.0:
			ok += 1
			print("OK       SRGB888 a schermo: 8x4, colori dei punti accesi uguali al fotogramma (0,0)=", img.get_pixel(0, 0),
				" (1,0)=", img.get_pixel(1, 0), " (2,0)=", img.get_pixel(2, 0), " (1,1)=", img.get_pixel(1, 1))
		else:
			falliti += 1
			print("FALLITO  SRGB888 colori: uguali=", uguali, " spento=", spento)
	else:
		falliti += 1
		print("FALLITO  SRGB888 a schermo: texture non creata (", v.formato, ", ", v.texture, ")")
	# uniformi del formato 2: coloredDMD = 1 (displayProperties.x), tinta del punto (1,1,1)*25, dimensioni del DMD
	var u: Dictionary = DmdVista.uniformi_dmd(1, false, Color(1, 1, 1), 1.0, 8, 4, 0.0, 2)
	var vci: Vector4 = u["vColor_Intensity"]
	var sca: Vector4 = u["staticColor_Alpha"]
	var dp: Vector4 = u["displayProperties"]
	var vra: Vector4 = u["vRes_Alpha_time"]
	if absf(dp.x - 1.0) < 1e-6 and absf(vci.x - 25.0) < 1e-3 and absf(vci.y - 25.0) < 1e-3 and absf(vci.z - 25.0) < 1e-3 \
		and absf(vci.w - 0.1) < 1e-6 and absf(sca.w - 2.0) < 1e-6 \
		and absf(vra.x - 8.0) < 1e-6 and absf(vra.y - 4.0) < 1e-6:
		ok += 1
		print("OK       SRGB888 uniformi: coloredDMD=1, vColor_Intensity=(25,25,25,0.1), vRes_Alpha_time=(8,4)")
	else:
		falliti += 1
		print("FALLITO  SRGB888 uniformi: dp=", dp, " vci=", vci, " sca=", sca, " vra=", vra)
	# lo stesso fotogramma nel tabellone (HUD): texture con gli stessi colori e uniformi del formato colorato
	var HudScript = load("res://addons/themelooh_pinball_studio/interfaccia/hud.gd")
	var hud = HudScript.new()
	hud._alto = 150.0
	hud.prepara_dmd()
	var mostrato: bool = hud.aggiorna_dmd(d, true)
	var nodo: TextureRect = hud._dmd_nodo
	if mostrato and nodo != null and nodo.visible and nodo.texture != null \
		and nodo.texture.get_size() == Vector2(8, 4) and nodo.texture.get_image().get_pixel(0, 0).r > 0.99 \
		and nodo.texture.get_image().get_pixel(1, 0).g > 0.99:
		ok += 1
		print("OK       tabellone SRGB888: nodo visibile, texture 8x4 con i colori del fotogramma")
	else:
		falliti += 1
		print("FALLITO  tabellone SRGB888: mostrato=", mostrato, " nodo=", nodo, " texture=", nodo.texture if nodo != null else null)
	var mat: ShaderMaterial = nodo.material
	var hdp: Vector4 = mat.get_shader_parameter("displayProperties")
	var hvra: Vector4 = mat.get_shader_parameter("vRes_Alpha_time")
	var hvci: Vector4 = mat.get_shader_parameter("vColor_Intensity")
	if absf(hdp.x - 1.0) < 1e-6 and absf(hvra.x - 8.0) < 1e-6 and absf(hvra.y - 4.0) < 1e-6 \
		and absf(hvci.x - 25.0) < 1e-3 and absf(hvci.z - 25.0) < 1e-3:
		ok += 1
		print("OK       tabellone SRGB888 uniformi: coloredDMD=1, vRes_Alpha_time=(8,4), vColor_Intensity.x=25")
	else:
		falliti += 1
		print("FALLITO  tabellone SRGB888 uniformi: dp=", hdp, " vra=", hvra, " vci=", hvci)
	hud.free()
	# lo shader campiona la texture del CanvasItem (TEXTURE): il 18/12 campionava `displayTex`, un sampler che nessuno
	# riempiva -> texelFetch dava nero e si vedevano solo i punti spenti (la griglia grigia). Q1b.
	var sh = load("res://addons/themelooh_pinball_studio/grafica/dmd_vivo.gdshader")
	var codice: String = (sh as Shader).code if sh is Shader else ""
	if codice.contains("texelFetch(TEXTURE") and not codice.contains("texelFetch(displayTex") \
		and not codice.contains("uniform sampler2D displayTex"):
		ok += 1
		print("OK       dmd_vivo.gdshader campiona TEXTURE (la texture del nodo), non un sampler displayTex mai impostato")
	else:
		falliti += 1
		print("FALLITO  dmd_vivo.gdshader: sampler displayTex non riempito")
