## SPDX-License-Identifier: GPL-3.0-or-later
## FOTO DELLA PALLINA SOTTO UNA PLASTICA (R7, 05/12/2026): mette UNA pallina ferma a una posizione e a una quota scelte, fa
## una foto con la pallina e una senza, e dice quanto cambia il disegno (quindi se la pallina si vede, si vede attraverso la
## plastica o è nascosta). Serve alle foto «prima/dopo» della pallina sotto Ramp013 del tavolo pilota.
## F23 (20/12/2026): le quote cotte non esistono più (E4). Con Play2D la vista attesa della pallina viene dalla stessa
## maschera che la disegna (Play2DPalla.maschera, da distanza.bin/trasparenza.bin, Play2D.cpp 1580-2031).
## Uso: godot --path . res://tools/foto_trasparenza.tscn -- --tavolo_file=F --foto_dir=CARTELLA [--x=MM] [--y=MM] [--quota=MM]
##        [--nome=prima] [--lato=160]
extends Node

const Play2DPalla := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_palla.gd")

func _ready() -> void:
	var file := Parametri.arg("tavolo_file")
	if file == "":
		print("FOTO TRASPARENZA: serve --tavolo_file=FILE")
		get_tree().quit(2)
		return
	var main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(2.5).timeout
	var t: TavoloVPX = main.tavolo
	var v: Vista2D = main.vista
	main.regole.salva_record = false
	main.regole.nuova_partita()
	await get_tree().create_timer(0.5).timeout
	if not t is TavoloVPX or t.fisica == null:
		print("FOTO TRASPARENZA: questo tavolo non usa il motore VPX (serve per la mappa delle quote)")
		get_tree().quit(2)
		return
	t.togli_tutte()
	var pos := Vector2(float(Parametri.arg("x")) if Parametri.arg("x") != "" else 484.8,
		float(Parametri.arg("y")) if Parametri.arg("y") != "" else 612.7)
	var quota_mm := float(Parametri.arg("quota")) if Parametri.arg("quota") != "" else 0.0
	var nome := Parametri.arg("nome") if Parametri.arg("nome") != "" else "pallina"
	var lato := int(Parametri.arg("lato")) if Parametri.arg("lato") != "" else 160
	var cartella := Parametri.arg("foto_dir")
	DirAccess.make_dir_recursive_absolute(cartella)
	# pallina ferma: si ferma il tempo PRIMA di crearla, così non cade né rotola mentre si fotografa
	get_tree().paused = true
	var b := t.genera_pallina(pos, Vector2.ZERO)
	b.nascosta = false
	t.imposta_quota_pallina(b, quota_mm)
	await _ridisegna(v)
	var img := await _foto()
	var p2dv = v.play2d_vista() if v.has_method("play2d_vista") else null
	if p2dv == null:
		print("FOTO TRASPARENZA: questo tavolo non usa Play2D (serve una cottura con play2d.json)")
		get_tree().paused = false
		get_tree().quit(2)
		return
	var vb = t._vpx_di.get(b)
	var ball := {"pos": vb.pos if vb != null else Vector3.ZERO, "raggio": float(vb.radius) if vb != null else 25.0,
		"visibile": true, "immagine": "", "decal": "", "decal_mode": 0}
	var mm: Dictionary = Play2DPalla.maschera(p2dv.dati, ball, p2dv.scelte, v.play2d_fonte(), 0.0)
	var alfa := 0.0
	if bool(mm.get("disegna", false)):
		alfa = 1.0 if bool(mm.get("intera", false)) else float(mm.get("visibili", 0)) / maxf(1.0, float(mm.get("n_disco", 0)))
	print("FOTO TRASPARENZA: pallina a (%.1f, %.1f) mm, fondo %.1f mm, centro %.1f unità; visibili %d su %d -> alfa atteso %.2f" % [
		pos.x, pos.y, quota_mm, b.quota_vpx, int(mm.get("visibili", 0)), int(mm.get("n_disco", 0)), alfa])
	b.nascosta = true
	await _ridisegna(v)
	var senza := await _foto()
	b.nascosta = false
	await _ridisegna(v)
	var k := float(img.get_width()) / get_viewport().get_visible_rect().size.x
	var c: Vector2 = get_viewport().get_canvas_transform() * pos * k
	var r := 13.5 * get_viewport().get_canvas_transform().get_scale().x * k * 0.7
	var n := 0
	var d1 := 0
	var d2 := 0
	for yy in range(int(c.y - r), int(c.y + r) + 1):
		for xx in range(int(c.x - r), int(c.x + r) + 1):
			if xx < 0 or yy < 0 or xx >= img.get_width() or yy >= img.get_height() or Vector2(xx, yy).distance_to(c) > r:
				continue
			n += 1
			var p1 := img.get_pixel(xx, yy)
			var p2 := senza.get_pixel(xx, yy)
			var diff := absf(p1.r - p2.r) + absf(p1.g - p2.g) + absf(p1.b - p2.b)
			if diff > 0.10:
				d1 += 1
			if diff > 0.02:
				d2 += 1
	print("FOTO TRASPARENZA: visto %.2f (soglia 0,10) e %.2f (soglia 0,02) sui %d pixel del disco" % [
		float(d1) / maxf(1.0, n), float(d2) / maxf(1.0, n), n])
	var mezza := lato / 2
	var ri := Rect2i(Vector2i(c) - Vector2i(mezza, mezza), Vector2i(lato, lato)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(ri).save_png(cartella.path_join("%s.png" % nome))
	senza.get_region(ri).save_png(cartella.path_join("%s_senza.png" % nome))
	print("FOTO TRASPARENZA: salvate %s.png e %s_senza.png in %s" % [nome, nome, cartella])
	get_tree().paused = false
	get_tree().quit(0)

func _ridisegna(v: Vista2D) -> void:
	v._dinamico.queue_redraw()
	v._sopra.queue_redraw()
	if v.get("_palline_vpx") != null:
		v.get("_palline_vpx").queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame

func _foto() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()
