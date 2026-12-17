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
	_prova_tabellone()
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
