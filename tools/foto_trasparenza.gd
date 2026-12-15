## SPDX-License-Identifier: GPL-3.0-or-later
## FOTO DELLA PALLINA SOTTO UNA PLASTICA (R7, 05/12/2026): mette UNA pallina ferma a una posizione e a una quota scelte, fa
## una foto con la pallina e una senza, e dice quanto cambia il disegno (quindi se la pallina si vede, si vede attraverso la
## plastica o è nascosta). Serve alle foto «prima/dopo» della pallina sotto Ramp013 del tavolo pilota.
## Legge le tre quote come lo shader: R = primo pezzo visibile, G = parte solida sotto, B = trasparenza (0..255); su un tavolo
## senza le mappe delle plastiche G = R e B = 255, quindi la regola è quella di prima.
## Uso: godot --path . res://tools/foto_trasparenza.tscn -- --tavolo_file=F --foto_dir=CARTELLA [--x=MM] [--y=MM] [--quota=MM]
##        [--nome=prima] [--lato=160]
extends Node

const MARGINE := 2.0
const FASCIA := 1.0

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
	var q := _quote(main.desc, pos)
	var cima: float = b.quota_vpx + b.raggio_vpx
	var alfa := _alfa(q.x, cima, q.y, q.z)
	print("FOTO TRASPARENZA: pallina a (%.1f, %.1f) mm, fondo %.1f mm, centro %.1f unità, cima %.1f unità; quota visibile %.1f, parte solida %.1f, trasparenza %.0f -> alfa atteso %.2f" % [
		pos.x, pos.y, quota_mm, b.quota_vpx, cima, q.x, q.y, q.z, alfa])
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

## Le tre quote di un punto, lette dalla mappa come fa lo shader (unità VPX; trasparenza = byte 0..255).
func _quote(desc: Dictionary, p: Vector2) -> Vector3:
	var lib: Dictionary = desc.get("immagini", {})
	var img: Image = null
	if lib.has("cotto_quota"):
		var im := Image.new()
		var dati = lib["cotto_quota"]
		if im.load_png_from_buffer(dati if dati is PackedByteArray else Marshalls.base64_to_raw(str(dati))) == OK:
			img = im
	if img == null:
		return Vector3.ZERO
	var dim: Vector2 = desc.get("dimensioni", Vector2(514, 1142))
	var x := clampi(int(p.x / dim.x * img.get_width()), 0, img.get_width() - 1)
	var y := clampi(int(p.y / dim.y * img.get_height()), 0, img.get_height() - 1)
	var c := img.get_pixel(x, y)
	var u := float(desc.get("quota_mappa", {}).get("unita", 2.0))
	var q := c.r * 255.0 * u
	if desc.get("trasparenza_mappa") is Dictionary:
		return Vector3(q, c.g * 255.0 * u, c.b * 255.0)
	return Vector3(q, q, 255.0)

## La regola della pallina (la stessa di Vista2D.visibilita_pallina_vpx e dello shader): 1 = visibile, 0 = nascosta,
## in mezzo = vista attraverso una plastica (alfa = trasparenza/254).
func _alfa(quota_visibile: float, cima: float, quota_opaca: float, trasparenza: float) -> float:
	var soglia := cima + MARGINE
	var s_tr := smoothstep(soglia - FASCIA * 0.5, soglia + FASCIA * 0.5, quota_visibile)
	var s_op := smoothstep(soglia - FASCIA * 0.5, soglia + FASCIA * 0.5, quota_opaca)
	return (1.0 - s_op) * (1.0 - s_tr * (1.0 - clampf(trasparenza / 254.0, 0.0, 1.0)))
