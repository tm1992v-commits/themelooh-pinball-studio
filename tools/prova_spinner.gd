# SPDX-License-Identifier: GPL-3.0-or-later
## Prova degli SPINNER (e dei CANCELLETTI, --famiglia=cancelli) con la grafica (02/12/2026): per ogni spinner del tavolo lancia una pallina contro la lamina (nei due versi) e guarda
## 1) il motore: l'angolo vero della lamina cambia? 2) il gioco: arrivano gli eventi «spinner» (punti, suono, luci)? 3) lo schermo: l'immagine
## della lamina cambia davvero (foto in sequenza ritagliate sullo spinner, con --foto_dir=CARTELLA; conta quante foto sono diverse dalla prima).
## Esce con codice 1 se uno spinner non gira sullo schermo o non dà eventi.
## Con --partita=SECONDI invece gioca una partita automatica vera e controlla le stesse cose sulle parti colpite (valori mostrati, foto quando cambiano).
## Uso: godot --path . res://tools/prova_spinner.tscn -- --tavolo_file=F [--foto_dir=CARTELLA] [--solo=ID] [--famiglia=spinner|cancelli] [--partita=SECONDI]
extends Node

func _ready() -> void:
	var main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(2.5).timeout
	var t: TavoloFisico = main.tavolo
	var v: Vista2D = main.vista
	var cartella := Parametri.arg("foto_dir")
	var guasti := 0
	main.regole.salva_record = false
	if Parametri.arg("partita") != "":
		await _partita(main, t, v, famiglia_arg(), float(Parametri.arg("partita")), cartella)
		return
	main.regole.nuova_partita()
	await get_tree().create_timer(0.5).timeout
	t.togli_tutte()
	var famiglia := Parametri.arg("famiglia") if Parametri.arg("famiglia") != "" else "spinner"
	var evento_nome := "spinner" if famiglia == "spinner" else "cancello"
	for sp in main.desc.get(famiglia if famiglia == "spinner" else "cancelli", []):
		var id := str(sp["id"])
		if Parametri.arg("solo") != "" and Parametri.arg("solo") != id:
			continue
		if sp.has("rampa"):
			continue
		var migliore := {}
		for verso in [1.0, -1.0]:
			var dir: Vector2 = Vector2(0, -1).rotated(float(sp.get("angolo", 0.0))) * verso
			var contati := [0]                 # (una funzione anonima copia i numeri: serve un elenco)
			var cb := func(tipo: String, eid: String, _p: Vector2):
				if tipo == evento_nome and eid == id:
					contati[0] += 1
			t.evento.connect(cb)
			t.togli_tutte()
			var b := t.genera_pallina(Vector2(sp["pos"]) - dir * 90.0, dir * 1500.0)
			b.nascosta = false
			var angoli: Array = []
			var foto: Array = []
			var punti0: int = main.regole.punti
			for f in 72:
				await get_tree().physics_frame
				angoli.append(snappedf(_valore(t, v, famiglia, id), 0.01))
				if f % 3 == 0 and f < 45:
					await RenderingServer.frame_post_draw
					foto.append(_ritaglio(v, Vector2(sp["pos"])))
			t.evento.disconnect(cb)
			var eventi: int = contati[0]
			var visti := {}
			for a in angoli:
				visti[a] = true
			var diverse := 0
			for i in range(1, foto.size()):
				if _differenza(foto[0], foto[i]) > 0.02:
					diverse += 1
			var r := {"verso": verso, "eventi": eventi, "angoli_distinti": visti.size(), "foto_diverse": diverse, "foto": foto, "punti": int(main.regole.punti) - punti0,
				"angolo_max": angoli.max(), "angolo_min": angoli.min()}
			if migliore.is_empty() or int(r["eventi"]) > int(migliore["eventi"]) or (int(r["eventi"]) == int(migliore["eventi"]) and int(r["foto_diverse"]) > int(migliore["foto_diverse"])):
				migliore = r
		# (le foto cambiano anche perché passa la pallina: conta l'angolo che la lamina assume davvero sullo schermo)
		var ok: bool = int(migliore["eventi"]) > 0 and int(migliore["angoli_distinti"]) >= 5 and int(migliore["foto_diverse"]) > 0
		if not ok:
			guasti += 1
		print("%s %s: verso %+d, eventi %d, punti %d, angoli diversi %d (da %.2f a %.2f rad), foto diverse dalla prima %d su %d -> %s" % [famiglia.to_upper(), id, int(migliore["verso"]),
			migliore["eventi"], migliore["punti"], migliore["angoli_distinti"], migliore["angolo_min"], migliore["angolo_max"], migliore["foto_diverse"],
			(migliore["foto"] as Array).size() - 1, "OK" if ok else "NON GIRA / NESSUN EVENTO"])
		if cartella != "":
			DirAccess.make_dir_recursive_absolute(cartella)
			var lista: Array = migliore["foto"]
			var foglio := Image.create(lista.size() * 96, 96, false, Image.FORMAT_RGBA8)
			for i in lista.size():
				foglio.blit_rect(lista[i], Rect2i(Vector2i.ZERO, lista[i].get_size()), Vector2i(i * 96, 0))
			foglio.save_png(cartella.path_join("%s_sequenza.png" % id))
			for i in lista.size():
				(lista[i] as Image).save_png(cartella.path_join("%s_%02d.png" % [id, i]))
	print("%s_RIEPILOGO guasti=%d" % [famiglia.to_upper(), guasti])
	get_tree().quit(1 if guasti > 0 else 0)

## Quanto è girata/aperta la parte adesso, come la disegna la grafica: angolo della lamina dello spinner, apertura 0..1 del cancelletto.
func famiglia_arg() -> String:
	return Parametri.arg("famiglia") if Parametri.arg("famiglia") != "" else "spinner"

## Partita automatica vera di --partita secondi: per ogni parte registra eventi, valori diversi mostrati dalla grafica e foto quando il valore cambia.
func _partita(main: Node, t: TavoloFisico, v: Vista2D, famiglia: String, secondi: float, cartella: String) -> void:
	var evento_nome := "spinner" if famiglia == "spinner" else "cancello"
	var parti: Array = main.desc.get(famiglia if famiglia == "spinner" else "cancelli", [])
	var ev := {}
	var valori := {}
	var foto_n := {}
	t.evento.connect(func(tipo: String, eid: String, _p: Vector2):
		if tipo == evento_nome:
			ev[eid] = int(ev.get(eid, 0)) + 1)
	t.autoplay = true
	main.regole.nuova_partita()
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < secondi:
		await get_tree().process_frame
		for sp in parti:
			var id := str(sp["id"])
			var val := snappedf(_valore(t, v, famiglia, id), 0.05)
			var visti: Dictionary = valori.get(id, {})
			if not visti.has(val):
				visti[val] = true
				valori[id] = visti
				if cartella != "" and int(foto_n.get(id, 0)) < 12:
					await RenderingServer.frame_post_draw
					DirAccess.make_dir_recursive_absolute(cartella)
					_ritaglio(v, Vector2(sp["pos"])).save_png(cartella.path_join("partita_%s_%02d.png" % [id, int(foto_n.get(id, 0))]))
					foto_n[id] = int(foto_n.get(id, 0)) + 1
	var guasti := 0
	for sp in parti:
		var id := str(sp["id"])
		var n := int((valori.get(id, {}) as Dictionary).size())
		var e := int(ev.get(id, 0))
		var ok := e == 0 or n >= 3        # se la pallina ha colpito la parte, la grafica deve aver mostrato valori diversi
		if not ok:
			guasti += 1
		print("PARTITA_%s %s: eventi %d, valori diversi mostrati %d -> %s" % [famiglia.to_upper(), id, e, n, ("OK" if e > 0 else "mai colpito") if ok else "NON SI MUOVE"])
	print("PARTITA_%s_RIEPILOGO guasti=%d" % [famiglia.to_upper(), guasti])
	get_tree().quit(1 if guasti > 0 else 0)

func _valore(t: TavoloFisico, v: Vista2D, famiglia: String, id: String) -> float:
	if famiglia == "spinner":
		return float(v._spinner_ang.get(id, 0.0))
	if "cancello_apertura" in t and (t.cancello_apertura as Dictionary).has(id):
		return float(t.cancello_apertura[id])
	return clampf(1.0 - (t.t_gioco - float(t.cancelli_t.get(id, -9.0))) / 0.4, 0.0, 1.0)

func _ritaglio(v: Vista2D, mm: Vector2) -> Image:
	var img := get_viewport().get_texture().get_image()
	var k := float(img.get_width()) / get_viewport().get_visible_rect().size.x
	var c: Vector2 = get_viewport().get_canvas_transform() * mm * k
	var r := Rect2i(Vector2i(c) - Vector2i(48, 48), Vector2i(96, 96))
	var out := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	out.blit_rect(img.get_region(r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))), Rect2i(0, 0, 96, 96), Vector2i(maxi(0, -r.position.x), maxi(0, -r.position.y)))
	return out

func _differenza(a: Image, b: Image) -> float:
	var n := 0
	var tot := 0
	for y in range(0, 96, 2):
		for x in range(0, 96, 2):
			tot += 1
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.3:
				n += 1
	return float(n) / float(tot)
