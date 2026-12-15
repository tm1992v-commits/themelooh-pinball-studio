# SPDX-License-Identifier: GPL-3.0-or-later
## Prova dell'ORDINE DI DISEGNO pallina <-> pezzi rialzati (02/12/2026). Mette una pallina ferma (senza fisica: tavolo in pausa dopo la
## nascita) in punti dati del tavolo, fa una foto e la confronta con la foto dello stesso punto SENZA pallina: se la zona della pallina cambia,
## la pallina si vede; se non cambia, è coperta da un pezzo che sta sopra. Così si controlla che la pallina passi SOTTO dischi, coperture,
## rampe e plastiche e SOPRA il piano.
## Punti: --punti=nome:x:y[:coperta|vede],... (mm sul tavolo; la parola finale è il risultato atteso). Senza, usa i punti del tavolo pilota «Ombra»
## (dischi, anelli, torre, rampe: devono coprire la pallina; il piano libero no). Esce con codice 1 se un punto non è come atteso.
## Uso: godot --path . res://tools/prova_ordine_disegno.tscn -- --tavolo_file=F [--punti=...] [--foto_dir=CARTELLA] [--resolution 720x1280]
extends Node

const PUNTI_OMBRA := "disco:278.6:129.9:coperta,alto_sx:79.5:28.9:coperta,anello_alto:173.4:115.6:coperta,torre_IB:274.5:202.3:coperta,anello_dx:382.9:151.7:coperta,rampa_dx_1:484:390.1:coperta,rampa_dx_2:484:606.9:coperta,cilindro:202.3:455.1:coperta,piano_libero:256:520:vede"

func _ready() -> void:
	var main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(2.5).timeout
	var t: TavoloFisico = main.tavolo
	var cartella := Parametri.arg("foto_dir")
	var punti := (Parametri.arg("punti") if Parametri.arg("punti") != "" else PUNTI_OMBRA).split(",")
	var sbagliati := 0
	for p in punti:
		var q := p.split(":")
		var pos := Vector2(float(q[1]), float(q[2]))
		t.togli_tutte()
		await get_tree().process_frame
		await get_tree().process_frame
		var senza := await _foto()
		var b := t.genera_pallina(pos, Vector2.ZERO)
		b.nascosta = false
		get_tree().paused = true
		await get_tree().process_frame
		await get_tree().process_frame
		var con := await _foto()
		get_tree().paused = false
		var pb := _a_schermo(con, b.global_position)
		var raggio := 12.0 * _scala(con)
		var diversi := 0
		var tot := 0
		for y in range(int(pb.y - raggio), int(pb.y + raggio) + 1):
			for x in range(int(pb.x - raggio), int(pb.x + raggio) + 1):
				if Vector2(x, y).distance_to(pb) > raggio or x < 0 or y < 0 or x >= con.get_width() or y >= con.get_height():
					continue
				tot += 1
				var c1 := con.get_pixel(x, y)
				var c2 := senza.get_pixel(x, y)
				if absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) > 0.25:
					diversi += 1
		var visibile := float(diversi) / maxf(1.0, tot) > 0.35
		var atteso := str(q[3]) if q.size() > 3 else ""
		var ok := atteso == "" or (atteso == "vede") == visibile
		if not ok:
			sbagliati += 1
		print("ORDINE %-14s pallina in %s (schermo %s): pixel cambiati %d/%d -> %s%s" % [q[0], pos, pb.round(), diversi, tot, "SI VEDE" if visibile else "COPERTA",
			"" if ok else "   <-- SBAGLIATO (atteso: %s)" % atteso])
		if cartella != "":
			con.save_png(cartella.path_join(str(q[0]) + ".png"))
	print("ORDINE_RIEPILOGO punti sbagliati: %d" % sbagliati)
	get_tree().quit(1 if sbagliati > 0 else 0)

func _foto() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

## mm del tavolo -> pixel della foto `img` (la foto può essere più grande o più piccola della finestra: --risoluzione=720)
func _k(img: Image) -> float:
	return float(img.get_width()) / get_viewport().get_visible_rect().size.x

func _a_schermo(img: Image, mm: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * mm * _k(img)

func _scala(img: Image) -> float:
	return get_viewport().get_canvas_transform().get_scale().x * _k(img)
