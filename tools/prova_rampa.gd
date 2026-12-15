# SPDX-License-Identifier: GPL-3.0-or-later
## Prova della pallina che SALE e SCENDE su una rampa (02/12/2026), col motore VPX e la grafica vera.
## 1) cerca un tiro che porti la pallina in alto (lanci da una zona di partenza a varie velocità: --x= --y= --dir=) e tiene quello che sale di più;
## 2) lo rifà fotografando la finestra ogni 50 ms (palla vista con e senza, per sapere se si vede) e controlla che la pallina SI VEDA sempre, tranne
##    dove la mappa delle quote dice che un pezzo sta davvero più in alto di lei. Salva le foto ritagliate e una striscia riassuntiva.
## Uso: godot --path . res://tools/prova_rampa.tscn -- --tavolo_file=F --foto_dir=CARTELLA [--mira_x=144 --mira_y=322 (imbocco della rampa, punto basso)] [--cima_x=85 --cima_y=225 (dove arriva)] [--min_quota=90]
extends Node

func _ready() -> void:
	# R4: --seme=N rende ripetibili i numeri casuali della partita (spinte, mano finta). Senza --seme resta il seme
	# casuale di ogni avvio, come prima.
	if Parametri.arg("seme") != "":
		seed(int(Parametri.arg("seme")))
	var main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(2.5).timeout
	var t: TavoloVPX = main.tavolo
	var v: Vista2D = main.vista
	main.regole.salva_record = false
	main.regole.nuova_partita()
	await get_tree().create_timer(0.5).timeout
	t.togli_tutte()
	# imbocco della rampa (punto basso) e punto a monte dove si parte: di base la rampa in alto a sinistra di Ombra (imbocco della rampa «Ramp027»)
	var mira := Vector2(float(Parametri.arg("mira_x")) if Parametri.arg("mira_x") != "" else 144.0, float(Parametri.arg("mira_y")) if Parametri.arg("mira_y") != "" else 322.0)
	var cima_rampa := Vector2(float(Parametri.arg("cima_x")) if Parametri.arg("cima_x") != "" else 85.0, float(Parametri.arg("cima_y")) if Parametri.arg("cima_y") != "" else 225.0)
	var lungo_rampa: Vector2 = (cima_rampa - mira).normalized()
	var x0 := (mira - lungo_rampa * 60.0).x
	var y0 := (mira - lungo_rampa * 60.0).y
	var min_quota := float(Parametri.arg("min_quota")) if Parametri.arg("min_quota") != "" else 90.0
	# 1) ricerca del tiro (senza foto, veloce: il tempo scorre 10 volte più in fretta)
	Engine.time_scale = 10.0
	var migliore := {"quota": -1.0}
	for dx in [-24.0, -12.0, 0.0, 12.0, 24.0]:
		for vel in [900.0, 1600.0, 2600.0]:
			for ang in [-0.08, 0.0, 0.08]:
				var pos_i: Vector2 = Vector2(x0, y0) + lungo_rampa.orthogonal() * dx
				var dir_i: Vector2 = lungo_rampa.rotated(ang)
				var r := await _tiro(t, pos_i, dir_i * vel, false, null)
				if float(r["quota"]) > float(migliore["quota"]) or (is_equal_approx(float(r["quota"]), float(migliore["quota"])) and float(r["y_min"]) < float(migliore["y_min"])):
					migliore = r
					migliore["pos"] = pos_i
					migliore["vel"] = dir_i * vel
	Engine.time_scale = 1.0
	print("RAMPA miglior tiro: parte da %s con %s mm/s: quota massima %.0f unità VPX, punto più alto y=%.0f mm" % [migliore.get("pos"), migliore.get("vel"), migliore["quota"], migliore["y_min"]])
	if float(migliore["quota"]) < min_quota:
		print("RAMPA ERRORE: nessun tiro sale oltre %.0f (miglior quota %.0f)" % [min_quota, migliore["quota"]])
		get_tree().quit(1)
		return
	# 2) lo stesso tiro con le foto
	var cartella := Parametri.arg("foto_dir")
	DirAccess.make_dir_recursive_absolute(cartella)
	var res := await _tiro(t, migliore["pos"], migliore["vel"], true, [main, v, cartella])
	print("RAMPA RISULTATO: %d foto, pallina visibile %d, nascosta giustamente (sotto un pezzo più alto) %d, nascosta SBAGLIATA %d, quota massima %.0f" % [
		res["foto"], res["visibile"], res["coperta_giusta"], res["sbagliata"], res["quota"]])
	# R7: la pallina vista ATTRAVERSO le plastiche trasparenti (alfa = trasparenza/254; 76 = opacità 0,70 = 30 %)
	print("RAMPA PLASTICHE: %d foto con la pallina sotto una plastica (alfa medio %.2f), vista %d; sotto una plastica al 30%%: %d foto, vista al 30%% %d" % [
		res["plastica"], float(res["alfa_somma"]) / maxf(1.0, float(res["plastica"])), res["plastica_vista"],
		res["plastica30"], res["plastica30_vista"]])
	get_tree().quit(1 if int(res["sbagliata"]) > 0 else 0)

## Un tiro: pallina da `pos` con velocità `vel`; se `ctx` c'è, fotografa ogni 50 ms. Restituisce quota massima, y minima e i conteggi.
func _tiro(t: TavoloVPX, pos: Vector2, vel: Vector2, con_foto: bool, ctx) -> Dictionary:
	t.togli_tutte()
	var b := t.genera_pallina(pos, vel)
	b.nascosta = false
	var q_max := 0.0
	var y_min := 1e9
	var conta := {"foto": 0, "visibile": 0, "coperta_giusta": 0, "sbagliata": 0,
		"plastica": 0, "plastica_vista": 0, "plastica30": 0, "plastica30_vista": 0, "alfa_somma": 0.0}
	var strisce: Array = []
	var quota_img: Image = null
	var dim := Vector2(514, 1142)
	if con_foto:
		quota_img = PittorePezzi.texture(ctx[0].desc, "cotto_quota").get_image()
		dim = ctx[0].desc["dimensioni"]
	var passi := 0
	while passi < (360 if not con_foto else 900) and is_instance_valid(b) and t.palline.has(b):
		await get_tree().physics_frame
		passi += 1
		var vb = t._vpx_di.get(b)
		if vb == null:
			break
		q_max = maxf(q_max, vb.pos.z)
		y_min = minf(y_min, b.global_position.y)
		if not con_foto and b.global_position.y > pos.y + 150.0:
			break                       # è ricaduta in basso: tiro finito
		if con_foto and passi % 3 == 0 and conta["foto"] < 140:
			var v: Vista2D = ctx[1]
			get_tree().paused = true
			await get_tree().process_frame
			await get_tree().process_frame
			var con := await _foto()
			b.nascosta = true
			v._dinamico.queue_redraw()
			v._sopra.queue_redraw()
			if v.get("_palline_vpx") != null:
				v.get("_palline_vpx").queue_redraw()
			await get_tree().process_frame
			var senza := await _foto()
			b.nascosta = false
			get_tree().paused = false
			var k := float(con.get_width()) / get_viewport().get_visible_rect().size.x
			var c: Vector2 = get_viewport().get_canvas_transform() * b.global_position * k
			var r := 13.5 * get_viewport().get_canvas_transform().get_scale().x * k * 0.7
			var n := 0
			var diversi := 0
			var diversi2 := 0
			for yy in range(int(c.y - r), int(c.y + r) + 1):
				for xx in range(int(c.x - r), int(c.x + r) + 1):
					if xx < 0 or yy < 0 or xx >= con.get_width() or yy >= con.get_height() or Vector2(xx, yy).distance_to(c) > r:
						continue
					n += 1
					var p1 := con.get_pixel(xx, yy)
					var p2 := senza.get_pixel(xx, yy)
					var diff := absf(p1.r - p2.r) + absf(p1.g - p2.g) + absf(p1.b - p2.b)
					if diff > 0.10:      # (sensibile: la pallina grigia su una rampa grigia differisce poco)
						diversi += 1
					if diff > 0.02:      # R7: pallina vista ATTRAVERSO una plastica (30 %): cambia poco, ma più del rumore dell'immagine
						diversi2 += 1
			var frac := float(diversi) / maxf(1.0, n)
			var frac2 := float(diversi2) / maxf(1.0, n)
			# R7: quanto ci si aspetta di vedere la pallina, mediato su TUTTO il disco (9 punti a 13,5 mm di raggio): il solo
			# centro sbaglierebbe i fotogrammi in cui la pallina è a metà su un bordo (metà sotto l'apron, metà no).
			var qc := _quote_mappa(ctx[0].desc, quota_img, dim, b.global_position)
			var cima: float = vb.pos.z + vb.radius
			var atteso := 0.0
			for k9 in 9:
				var off := Vector2.ZERO if k9 == 0 else Vector2(9.0, 0.0).rotated(TAU * float(k9 - 1) / 8.0)
				var q3 := qc if k9 == 0 else _quote_mappa(ctx[0].desc, quota_img, dim, b.global_position + off)
				atteso += Vista2D.visibilita_pallina_vpx(q3.x, cima, q3.y, q3.z)
			atteso /= 9.0
			var alfa := Vista2D.visibilita_pallina_vpx(qc.x, cima, qc.y, qc.z)   # al centro del disco
			conta["foto"] += 1
			# SOGLIE DICHIARATE (R7): atteso ≥ 0,85 = la pallina si deve vedere tutta; atteso ≤ 0,15 = deve restare
			# praticamente nascosta (l'immagine cambia meno del 6 % del disco); in mezzo = vista in parte (attraverso una
			# plastica o a metà su un bordo): il cambiamento misurato deve stare vicino a quello atteso (±0,45).
			if atteso >= 0.85:
				if frac > 0.4:
					conta["visibile"] += 1
				else:
					conta["sbagliata"] += 1
			elif atteso <= 0.15:
				if frac2 < 0.06:
					conta["coperta_giusta"] += 1
				else:
					conta["sbagliata"] += 1
			else:
				# pallina sotto una plastica trasparente (o a metà su un bordo): si deve vedere, ma MENO che per intero.
				# R7: si contano anche i fotogrammi al 30 % (trasparenza 76 = opacità 0,70, es. Ramp013 del pilota).
				var al30 := absf(qc.z - 76.0) <= 4.0
				conta["plastica"] += 1
				conta["alfa_somma"] += alfa
				if al30:
					conta["plastica30"] += 1
				if frac2 > 0.04 and absf(frac2 - atteso) <= 0.45:
					conta["plastica_vista"] += 1
					if al30:
						conta["plastica30_vista"] += 1
				else:
					conta["sbagliata"] += 1
			print("RAMPA foto %02d: pallina (%.0f, %.0f) mm, quota %.0f, pezzo sopra %.0f, solido %.0f, trasparenza %.0f -> atteso %.2f (al centro %.2f), visto %.2f (%.2f)" % [
				conta["foto"], b.global_position.x, b.global_position.y, vb.pos.z, qc.x, qc.y, qc.z, atteso, alfa, frac, frac2])
			var ri := Rect2i(Vector2i(c) - Vector2i(40, 40), Vector2i(80, 80)).intersection(Rect2i(Vector2i.ZERO, con.get_size()))
			var img := con.get_region(ri)
			img.save_png(ctx[2].path_join("rampa_%03d.png" % conta["foto"]))
			strisce.append(img)
	if con_foto and not strisce.is_empty():
		var colonne := 10
		var righe := ceili(float(strisce.size()) / colonne)
		var foglio := Image.create(colonne * 80, righe * 80, false, Image.FORMAT_RGBA8)
		for i in strisce.size():
			(strisce[i] as Image).convert(Image.FORMAT_RGBA8)
			foglio.blit_rect(strisce[i], Rect2i(Vector2i.ZERO, (strisce[i] as Image).get_size()), Vector2i((i % colonne) * 80, (i / colonne) * 80))
		foglio.save_png(ctx[2].path_join("rampa_striscia.png"))
	conta["quota"] = q_max
	conta["y_min"] = y_min
	return conta

func _foto() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

## R7: le tre quote di un punto del tavolo lette dalla mappa come fa lo shader (x = primo pezzo visibile, y = parte solida,
## z = trasparenza 0..255). Sui tavoli senza le mappe delle plastiche y = x e z = 255 (regola di sempre).
func _quote_mappa(desc: Dictionary, img: Image, dim: Vector2, p: Vector2) -> Vector3:
	var x := clampi(int(p.x / dim.x * img.get_width()), 0, img.get_width() - 1)
	var y := clampi(int(p.y / dim.y * img.get_height()), 0, img.get_height() - 1)
	var c := img.get_pixel(x, y)
	var u := float(desc.get("quota_mappa", {}).get("unita", 2.0))
	var q := c.r * 255.0 * u
	if desc.get("trasparenza_mappa") is Dictionary:
		return Vector3(q, c.g * 255.0 * u, c.b * 255.0)
	return Vector3(q, q, 255.0)
