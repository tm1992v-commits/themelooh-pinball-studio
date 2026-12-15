# SPDX-License-Identifier: GPL-3.0-or-later
## Prova dei ROLLOVER (trigger) che si abbassano al passaggio della pallina (02/12/2026), col motore VPX e la grafica vera.
## Mette sul rollover scelto (--sensore=tr11) tre immagini finte di colore (alzato = rosso, a metà = giallo, abbassato = verde) con i dati di
## animazione nel formato dell'importazione (limite, velocità), manda una pallina sul rollover e fotografa ogni ~50 ms: il colore deve andare
## rosso → giallo → verde quando la pallina entra e tornare verde → giallo → rosso quando esce. Controlla anche gli eventi «entra/esce» del motore.
## Salva le foto ritagliate in --foto_dir e una striscia. Esce con codice 1 se la sequenza non è giusta.
## Uso: godot --path . res://tools/prova_rollover.tscn -- --tavolo_file=F --foto_dir=CARTELLA [--sensore=sw4] [--vel=500]
extends Node

func _png(col: Color, lato: int) -> String:
	var img := Image.create(lato, lato, false, Image.FORMAT_RGBA8)
	img.fill(col)
	return Marshalls.raw_to_base64(img.save_png_to_buffer())

func _ready() -> void:
	var id := Parametri.arg("sensore") if Parametri.arg("sensore") != "" else "sw4"
	var desc: Dictionary = FileTavolo.leggi(Parametri.arg("tavolo_file"))
	var sn: Dictionary = {}
	for e in desc["sensori"]:
		if str(e["id"]) == id:
			sn = e
	if sn.is_empty():
		print("ROLLOVER ERRORE: sensore %s non trovato" % id)
		get_tree().quit(1)
		return
	var pos: Vector2 = sn["pos"]
	for k in [["giu", Color(0, 1, 0)], ["meta", Color(1, 1, 0)], ["su", Color(1, 0, 0)]]:
		desc["immagini"]["prova_trigger_" + k[0]] = _png(k[1], 24)
	var r := Rect2(pos - Vector2(14, 14), Vector2(28, 28))
	sn["cotto"] = {"f": [0.0, 0.5, 1.0], "img": ["prova_trigger_giu", "prova_trigger_meta", "prova_trigger_su"], "rect": [r, r, r],
		"ciclico": false, "limite": 25.0, "velocita": 0.25}          # 25 unità VPX a 0,25 unità/ms = 0,1 s per scendere (in VPX 1 unità/ms: con la pallina lenta si vedono tutti gli stati)
	var temp := OS.get_temp_dir().path_join("prova_rollover.tavolo")
	FileTavolo.salva(desc, temp)
	Parametri.argomenti["tavolo_file"] = temp
	var main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(2.5).timeout
	var t: TavoloVPX = main.tavolo
	var v: Vista2D = main.vista
	main.regole.salva_record = false
	main.regole.nuova_partita()
	await get_tree().create_timer(0.5).timeout
	t.togli_tutte()
	var eventi := []
	t.evento.connect(func(tipo: String, eid: String, _p: Vector2): if tipo == "sensore" and eid == id: eventi.append(tipo))
	var cartella := Parametri.arg("foto_dir")
	DirAccess.make_dir_recursive_absolute(cartella)
	# la pallina arriva da sotto e attraversa il rollover piano, poi rallenta e si ferma oltre
	var vel := float(Parametri.arg("vel")) if Parametri.arg("vel") != "" else 500.0
	var b := t.genera_pallina(pos + Vector2(0, 70), Vector2(0, -vel))
	b.nascosta = false
	var sequenza: Array = []
	var foto: Array = []
	var dentro_visto := false
	var i := 0
	for passo in 150:
		await get_tree().physics_frame
		if passo % 3 != 0:
			continue
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var k := float(img.get_width()) / get_viewport().get_visible_rect().size.x
		var c: Vector2 = get_viewport().get_canvas_transform() * pos * k
		var ri := Rect2i(Vector2i(c) - Vector2i(24, 24), Vector2i(48, 48)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var cr := img.get_region(ri)
		var rosso := 0
		var giallo := 0
		var verde := 0
		for y in cr.get_height():
			for x in cr.get_width():
				var p := cr.get_pixel(x, y)
				if p.r > 0.85 and p.g < 0.25 and p.b < 0.25:
					rosso += 1
				elif p.r > 0.85 and p.g > 0.85 and p.b < 0.25:
					giallo += 1
				elif p.g > 0.85 and p.r < 0.25 and p.b < 0.25:
					verde += 1
		var stato := "rosso" if rosso >= maxi(giallo, verde) and rosso > 20 else ("giallo" if giallo >= verde and giallo > 20 else ("verde" if verde > 20 else "coperto"))
		dentro_visto = dentro_visto or int(t.sensori_dentro.get(id, 0)) > 0
		sequenza.append(stato)
		foto.append(cr)
		i += 1
	# sequenza compressa (senza ripetizioni)
	var compressa: Array = []
	for s in sequenza:
		if s != "coperto" and (compressa.is_empty() or compressa[-1] != s):
			compressa.append(s)
	print("ROLLOVER %s: eventi sensore %d, dentro visto %s, sequenza dei colori %s" % [id, eventi.size(), dentro_visto, str(compressa)])
	var foglio := Image.create(10 * 48, ceili(foto.size() / 10.0) * 48, false, Image.FORMAT_RGBA8)
	for n in foto.size():
		(foto[n] as Image).convert(Image.FORMAT_RGBA8)
		foglio.blit_rect(foto[n], Rect2i(Vector2i.ZERO, (foto[n] as Image).get_size()), Vector2i((n % 10) * 48, (n / 10) * 48))
		(foto[n] as Image).save_png(cartella.path_join("rollover_%03d.png" % n))
	foglio.save_png(cartella.path_join("rollover_striscia.png"))
	# giusto: parte rosso, scende (giallo e/o verde), poi torna rosso
	var ok: bool = eventi.size() > 0 and dentro_visto and compressa.size() >= 3 and compressa[0] == "rosso" and (compressa.has("verde") or compressa.has("giallo")) and compressa[-1] == "rosso"
	print("ROLLOVER %s" % ("OK" if ok else "SEQUENZA SBAGLIATA"))
	get_tree().quit(0 if ok else 1)
