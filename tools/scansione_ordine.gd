# SPDX-License-Identifier: GPL-3.0-or-later
## Scansione a griglia dell'ORDINE DI DISEGNO (02/12/2026): per ogni punto del tavolo (passo in mm) mette una pallina ferma sul piano,
## fa una foto e la confronta con la foto SENZA palline: la frazione di pixel della pallina che cambia dice quanto si vede
## (0 = coperta da un pezzo che sta sopra, 1 = tutta visibile). Scrive un file JSON {dim, passo, punti:[[x, y, visibile]]};
## `tools/mappa_ordine.py` lo confronta con l'altezza vera dei pezzi del tavolo (distanza.bin della cottura) e disegna la mappa.
## Le palline di una passata stanno a 3 passi l'una dall'altra (non si toccano nel disegno): 9 passate per il passo pieno.
## Con --quote=FILE.json (da `mappa_ordine.py --quote-out`) mette le palline SOPRA il pezzo alto di ogni punto (quota del pezzo + raggio): sulle
## rampe devono vedersi sempre.
## Uso: godot --path . res://tools/scansione_ordine.tscn -- --tavolo_file=F --uscita=FILE.json [--passo=10] [--foto_dir=CARTELLA] [--quote=FILE.json]
extends Node

func _ready() -> void:
	var main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(2.5).timeout
	var t: TavoloFisico = main.tavolo
	var dim: Vector2 = main.desc["dimensioni"]
	var passo := float(Parametri.arg("passo")) if Parametri.arg("passo") != "" else 10.0
	var cartella := Parametri.arg("foto_dir")
	var salto := 3
	var v: Vista2D = main.vista
	print("SCANSIONE livello della pallina con le quote: %s" % ("SI" if v.get("_palline_vpx") != null else "NO (pallina nel livello di prima)"))
	var punti: Array = []
	var quote := {}                      # punto (arrotondato) -> quota del pezzo alto, solo con --quote
	var tutte_le_quote: Array = []
	if Parametri.arg("quote") != "":
		var jq = JSON.parse_string(FileAccess.get_file_as_string(Parametri.arg("quote")))
		tutte_le_quote = jq["punti"]
		for q in tutte_le_quote:
			quote[Vector2(float(q[0]), float(q[1])).round()] = float(q[2])
	for oy in salto:
		for ox in salto:
			var lista: Array = []
			var y := passo * 0.5 + oy * passo
			while y < dim.y:
				var x := passo * 0.5 + ox * passo
				while x < dim.x:
					if quote.is_empty() or quote.has(Vector2(x, y).round()):
						lista.append(Vector2(x, y))
					x += passo * salto
				y += passo * salto
			t.togli_tutte()
			for p in lista:
				var b := t.genera_pallina(p, Vector2.ZERO)
				b.nascosta = false
				if not quote.is_empty() and t is TavoloVPX:
					# pallina SOPRA il pezzo: il centro sta a quota del pezzo + raggio (la fisica è ferma, la grafica legge questa quota)
					var vb = (t as TavoloVPX)._vpx_di.get(b)
					if vb != null:
						vb.pos.z = float(quote[Vector2(p).round()]) + vb.radius
						b.set("quota_vpx", vb.pos.z)
						b.set("raggio_vpx", vb.radius)
			get_tree().paused = true
			await get_tree().process_frame
			await get_tree().process_frame
			# il disegno si ferma (dischi che girano, luci che respirano): le due foto, con e senza palline, devono differire SOLO per le palline
			v.process_mode = Node.PROCESS_MODE_DISABLED
			v.regia.process_mode = Node.PROCESS_MODE_DISABLED
			await get_tree().process_frame
			var con := await _foto()
			var tutte: Array = t.palline.duplicate()
			for b in tutte:
				b.nascosta = true
			v._dinamico.queue_redraw()
			v._sopra.queue_redraw()
			if v.get("_palline_vpx") != null:
				v.get("_palline_vpx").queue_redraw()
			await get_tree().process_frame
			var senza := await _foto()
			v.process_mode = Node.PROCESS_MODE_INHERIT
			v.regia.process_mode = Node.PROCESS_MODE_INHERIT
			get_tree().paused = false
			if cartella != "":
				con.save_png(cartella.path_join("passata_%d_%d.png" % [ox, oy]))
				senza.save_png(cartella.path_join("passata_%d_%d_senza.png" % [ox, oy]))
			for p in lista:
				punti.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(_visibile(con, senza, p), 0.001)])
			print("SCANSIONE passata %d/%d: %d punti" % [oy * salto + ox + 1, salto * salto, lista.size()])
	t.togli_tutte()
	var f := FileAccess.open(Parametri.arg("uscita"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"dim": [dim.x, dim.y], "passo": passo, "raggio_pallina": t.r_pallina, "punti": punti}))
	f.close()
	print("SCANSIONE finita: %d punti in %s" % [punti.size(), Parametri.arg("uscita")])
	get_tree().quit()

func _foto() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

## Frazione dei pixel del disco della pallina (raggio 70 %) che cambia rispetto alla foto senza pallina.
func _visibile(con: Image, senza: Image, mm: Vector2) -> float:
	var k := float(con.get_width()) / get_viewport().get_visible_rect().size.x
	var tr := get_viewport().get_canvas_transform()
	var c: Vector2 = tr * mm * k
	var r: float = 13.5 * tr.get_scale().x * k * 0.7
	var n := 0
	var diversi := 0
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if x < 0 or y < 0 or x >= con.get_width() or y >= con.get_height() or Vector2(x, y).distance_to(c) > r:
				continue
			n += 1
			var a := con.get_pixel(x, y)
			var s := senza.get_pixel(x, y)
			if absf(a.r - s.r) + absf(a.g - s.g) + absf(a.b - s.b) > 0.25:
				diversi += 1
	return float(diversi) / maxf(1.0, n)
