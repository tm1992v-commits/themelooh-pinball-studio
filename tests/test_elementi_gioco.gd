# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI EA5 (20/12/2026) – elementi da immagine nel GIOCO, urti veri col motore VPX, campi che tornano uguali.
## SERVE UNA FINESTRA (si misurano pixel veri): godot --path . res://tests/test_elementi_gioco.tscn
## Le foto vanno in user://foto_E/ (da copiare in strumenti_privati/foto_E/).
##   1) elemento da immagine nel GIOCO: il pixel al centro è il colore della sua immagine, nessun bordo del software sopra;
##   2) nel gioco NESSUNA guida azzurra della collisione, nell'editor sì (differenza misurata);
##   3) urti veri col motore VPX: bumper da immagine (forza sua), bersaglio, buca, fionda, rampa da immagine;
##   4) `imposta` di ogni campo → salva `.tavolo` → riapri → stessi valori.
extends Node

var ok := 0
var falliti := 0
var _foto := ""
const POS := Vector2(300, 520)

class Tela extends Node2D:
	pass

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _ready() -> void:
	await get_tree().process_frame
	_immagine_prova()
	if DisplayServer.get_name() == "headless":
		print("  (senza finestra: le prove di disegno si saltano)")
	else:
		await _gioco_immagine()
		await _guide_azzurre()
	_urti_vpx()
	_imposta_riapri()
	await _tavolo_foto()
	await _pannello_bumper_pro()
	print("==== ELEMENTI IN GIOCO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)

# ================================================================ aiuti
func _immagine_prova() -> void:
	# 400 × 200: tutta arancione, con un quadrato verde al centro (così si riconosce il centro dell'immagine)
	var img := Image.create(400, 200, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.95, 0.35, 0.1))
	img.fill_rect(Rect2(160, 70, 80, 60), Color(0.1, 0.9, 0.2))
	_foto = ProjectSettings.globalize_path("user://ea5_immagine.png")
	img.save_png(_foto)
	var dir := ProjectSettings.globalize_path("user://foto_E")
	DirAccess.make_dir_recursive_absolute(dir)

func _salva_foto(nome: String, im: Image) -> void:
	if im == null:
		return
	im.save_png(ProjectSettings.globalize_path("user://foto_E/%s.png" % nome))

func _nuovo(nome: String) -> ProgettoEditor:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": nome})
	return p

## Disegno dell'EDITOR in una finestra vera (400 × 800 px, tavolo intero).
func _foto_editor(p: ProgettoEditor) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(400, 800)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var v := VistaTavolo.new()
	v.progetto = p
	v.size = Vector2(400, 800)
	vp.add_child(v)
	v.griglia = false
	v.adatta()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	var scala := v.scala
	var origine := v.origine
	vp.queue_free()
	_ultima_scala_editor = scala
	_ultima_origine_editor = origine
	return im

var _ultima_scala_editor := 1.0
var _ultima_origine_editor := Vector2.ZERO

## Disegno del GIOCO (stessa strada di GIOCA: file di prova → motore + regole + grafica), in una finestra vera.
func _foto_gioco(p: ProgettoEditor) -> Image:
	var f := ProjectSettings.globalize_path("user://ea5.tavolo")
	p.salva_prova(f)
	var d := FileTavolo.leggi(f)
	d["luci"] = FileTavolo.LUCI_BASE
	var vp := SubViewport.new()
	vp.size = Vector2i(360, 760)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var t := TavoloFisico.new(d)
	vp.add_child(t)
	var r: RegoleBase = load(str(d.get("regole", FileTavolo.REGOLE_BASE))).new()
	vp.add_child(r)
	r.salva_record = false
	r.collega(t)
	var vista := Vista2D.new()
	vp.add_child(vista)
	vista.prepara(d, t, r)
	for i in 12:
		await RenderingServer.frame_post_draw
	vista._aggiorna_camera()
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	_ultima_trasformata_gioco = vp.get_canvas_transform()
	vp.queue_free()
	return im

var _ultima_trasformata_gioco := Transform2D.IDENTITY

## Quanti pixel sono «azzurri» come la guida della collisione dell'editor (C_COLL = 0.2, 1.0, 0.95).
func _azzurri(im: Image) -> int:
	var n := 0
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			if c.g > 0.7 and c.b > 0.7 and c.r < c.g - 0.35:
				n += 1
	return n

# ================================================================ 1) elemento da immagine nel gioco: pixel veri
func _gioco_immagine() -> void:
	var p := _nuovo("EA5 immagine")
	var r := p.esegui({"comando": "elemento_da_immagine", "file": _foto, "categoria": "bumper", "pos": [POS.x, POS.y]})
	var e: Dictionary = p.pezzo(str(r.get("id", "")))
	var im_gioco := await _foto_gioco(p)
	_salva_foto("ea5_gioco_bumper_da_immagine", im_gioco)
	# l'immagine del pezzo si disegna su `ancora` (in 3D: la cima del bumper, non il centro del piede)
	var anc: Vector2 = PittorePezzi.ancora("bumper", e, p.desc)
	var centro_px: Vector2 = _ultima_trasformata_gioco * anc
	var cx := clampi(int(round(centro_px.x)), 0, im_gioco.get_width() - 1)
	var cy := clampi(int(round(centro_px.y)), 0, im_gioco.get_height() - 1)
	var c := im_gioco.get_pixel(cx, cy)
	# l'immagine è 400×200 con un quadrato verde al centro: nel gioco il centro del pezzo dev'essere quel verde
	var verde := c.g > 0.55 and c.g > c.r + 0.25
	print("  gioco: centro del pezzo a (%d, %d) pixel, colore %s (immagine: verde 0.1/0.9/0.2)" % [cx, cy, str(c)])
	_prova("EA5 nel GIOCO il pixel al centro del bumper da immagine è il colore della sua immagine (%s)" % str(c), verde)
	# nessun bordo del software SOPRA l'immagine: si guarda tutto il riquadro dell'immagine (meno il quadrato verde
	# al centro) e si conta quanto è ancora il colore dell'immagine (arancione) invece del disegno del bumper
	var dim_im: Vector2 = e["immagine"]["dim"]
	var scala_px: float = _ultima_trasformata_gioco.get_scale().x
	var n_im := 0
	var n_tot := 0
	var passo := 2.0
	var yy := -dim_im.y * 0.5 + 1.0
	while yy <= dim_im.y * 0.5 - 1.0:
		var xx := -dim_im.x * 0.5 + 1.0
		while xx <= dim_im.x * 0.5 - 1.0:
			if absf(xx) > 7.0 or absf(yy) > 5.5:          # fuori dal quadrato verde dell'immagine
				n_tot += 1
				var px: Vector2 = _ultima_trasformata_gioco * (anc + Vector2(xx, yy))
				var cc := im_gioco.get_pixel(clampi(int(round(px.x)), 0, im_gioco.get_width() - 1), clampi(int(round(px.y)), 0, im_gioco.get_height() - 1))
				if cc.r > cc.b + 0.25 and cc.r > 0.5:
					n_im += 1
			xx += passo
		yy += passo
	print("  gioco: immagine %.0f × %.0f mm → %.1f px/mm, %d punti su %d sono ancora il colore dell'immagine" % [dim_im.x, dim_im.y, scala_px, n_im, n_tot])
	_prova("EA5 nel GIOCO nessun bordo del software sopra l'immagine: %d punti su %d del riquadro sono l'immagine arancione" % [n_im, n_tot], n_tot > 40 and n_im >= int(float(n_tot) * 0.8))
	# la stessa tavola con il bumper senza immagine: al centro si vede il disegno del bumper (colore molto diverso)
	var p2 := _nuovo("EA5 senza immagine")
	p2.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [POS.x, POS.y]})
	var im_senza := await _foto_gioco(p2)
	_salva_foto("ea5_gioco_bumper_senza_immagine", im_senza)
	var c2 := im_senza.get_pixel(cx, cy)
	var diff := absf(c2.r - c.r) + absf(c2.g - c.g) + absf(c2.b - c.b)
	_prova("EA5 l'immagine sostituisce il disegno anche nel gioco (senza immagine il centro è %s, %d/255 di differenza)" % [str(c2), int(diff * 255.0)], diff > 0.2)
	# foto dell'editor per lo stesso pezzo
	var im_ed := await _foto_editor(p)
	_salva_foto("ea5_editor_bumper_da_immagine", im_ed)

# ================================================================ 2) guide azzurre: nell'editor sì, nel gioco no
func _guide_azzurre() -> void:
	var p := _nuovo("EA5 guida azzurra")
	p.esegui({"comando": "elemento_da_immagine", "file": _foto, "categoria": "bumper", "pos": [POS.x, POS.y]})
	var im_ed := await _foto_editor(p)
	var im_gi := await _foto_gioco(p)
	var az_ed := _azzurri(im_ed)
	var az_gi := _azzurri(im_gi)
	_salva_foto("ea5_editor_guida_azzurra", im_ed)
	_salva_foto("ea5_gioco_guida_azzurra", im_gi)
	print("  pixel azzurri (guida della collisione): editor %d, gioco %d" % [az_ed, az_gi])
	_prova("EA5 la guida azzurra c'è nell'EDITOR (%d pixel) e NON c'è nel GIOCO (%d pixel)" % [az_ed, az_gi], az_ed >= 40 and az_gi == 0)

# ================================================================ 3) urti veri col motore VPX
func _mondo(tav: Dictionary) -> Dictionary:
	return CaricaVPX.da_info(TraduciEditor.dati_motore(tav))

func _urti_vpx() -> void:
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("EA5 urti col motore VPX (serve la classe nativa MotoreVPX)", false)
		return
	# --- bumper da immagine: colpito col suo `forza` (1200 mm/s) → evento e velocità in più
	var p := _nuovo("EA5 urti")
	var rb := p.esegui({"comando": "elemento_da_immagine", "file": _foto, "categoria": "bumper", "pos": [300, 400]})
	p.esegui({"comando": "imposta", "id": str(rb["id"]), "campo": "forza", "valore": 1200.0})
	var bid := str(rb["id"])
	var w1: Dictionary = _mondo(p.desc)
	var f1: FisicaVPX = w1["fisica"]
	var S := 50.0 / 26.9875
	var VS := 25.0
	var rr := float(p.pezzo(bid).get("raggio", 26.0))
	var b1: PallaVPX = f1.nuova_pallina(Vector3(300.0 * S, (400.0 - rr - 30.0) * S, VS), Vector3(0.0, 250.0 * S / 100.0, 0.0))
	var colpito := false
	var v_prima := 0.0
	var v_dopo := 0.0
	var dopo_ms := 0
	for t in 600:
		f1.avanza_ms(1)
		var qui := false
		for ev in f1.eventi:
			if str(ev[0]) == "colpito" and str(ev[1]) == bid:
				qui = true
		f1.eventi.clear()
		if qui:
			colpito = true
		if colpito:
			dopo_ms += 1
			v_dopo = maxf(v_dopo, b1.vel.length())
			if dopo_ms > 40:
				break
		else:
			v_prima = maxf(v_prima, b1.vel.length())
	_prova("EA5 motore VPX: bumper da immagine colpito (evento «colpito:%s»), la pallina rimbalza più veloce (%.0f → %.0f mm/s)" % [bid, v_prima * 100.0 / S, v_dopo * 100.0 / S],
		colpito and v_dopo > v_prima * 1.2)
	# la forza è la SUA: con `forza` 400 la pallina esce più piano che con 1200
	p.esegui({"comando": "imposta", "id": bid, "campo": "forza", "valore": 400.0})
	var f1b: FisicaVPX = _mondo(p.desc)["fisica"]
	var b1b: PallaVPX = f1b.nuova_pallina(Vector3(300.0 * S, (400.0 - rr - 30.0) * S, VS), Vector3(0.0, 250.0 * S / 100.0, 0.0))
	var colpito2 := false
	var v_dopo2 := 0.0
	var dopo2 := 0
	for t in 600:
		f1b.avanza_ms(1)
		var qui2 := false
		for ev in f1b.eventi:
			if str(ev[0]) == "colpito" and str(ev[1]) == bid:
				qui2 = true
		f1b.eventi.clear()
		if qui2:
			colpito2 = true
		if colpito2:
			dopo2 += 1
			v_dopo2 = maxf(v_dopo2, b1b.vel.length())
			if dopo2 > 40:
				break
	_prova("EA5 motore VPX: il bumper da immagine usa la forza del pezzo (1200 → %.0f mm/s, 400 → %.0f mm/s)" % [v_dopo * 100.0 / S, v_dopo2 * 100.0 / S],
		colpito2 and v_dopo * 100.0 / S > v_dopo2 * 100.0 / S + 200.0)
	# --- bersaglio da immagine: la pallina lo colpisce
	var p2 := _nuovo("EA5 bersaglio")
	var rbe := p2.esegui({"comando": "elemento_da_immagine", "file": _foto, "categoria": "bersaglio", "pos": [300, 500]})
	var w2: Dictionary = _mondo(p2.desc)
	var f2: FisicaVPX = w2["fisica"]
	var b2: PallaVPX = f2.nuova_pallina(Vector3(300.0 * S, 560.0 * S, VS), Vector3(0.0, -900.0 * S / 100.0, 0.0))
	var colpito_b := false
	for t in 400:
		f2.avanza_ms(1)
		for ev in f2.eventi:
			if str(ev[0]) == "colpito" and str(ev[1]) == str(rbe["id"]):
				colpito_b = true
		f2.eventi.clear()
	_prova("EA5 motore VPX: bersaglio da immagine colpito dalla pallina (evento «colpito:%s»)" % str(rbe["id"]), colpito_b)
	# --- buca da immagine: la pallina ci cade dentro
	var p3 := _nuovo("EA5 buca")
	var rbu := p3.esegui({"comando": "elemento_da_immagine", "file": _foto, "categoria": "buca", "pos": [300, 500]})
	var f3: FisicaVPX = _mondo(p3.desc)["fisica"]
	f3.nuova_pallina(Vector3(300.0 * S, 470.0 * S, VS), Vector3(0.0, 300.0 * S / 100.0, 0.0))
	var presa := false
	for t in 600:
		f3.avanza_ms(1)
		for ev in f3.eventi:
			if str(ev[0]) == "entra" and str(ev[1]) == str(rbu["id"]):
				presa = true
		f3.eventi.clear()
	_prova("EA5 motore VPX: la pallina entra nella buca da immagine (evento «entra:%s»)" % str(rbu["id"]), presa)
	# --- fionda da immagine: il triangolo-fionda spara la pallina
	var p4 := _nuovo("EA5 fionda")
	var rfi := p4.esegui({"comando": "elemento_da_immagine", "file": _foto, "categoria": "fionda", "pos": [300, 500]})
	var fio: Dictionary = p4.pezzo(str(rfi["id"]))
	var pts: PackedVector2Array = ProgettoEditor.punti_2d("muri", fio)
	if pts.size() < 3:
		_prova("EA5 motore VPX: fionda da immagine col suo triangolo", false)
	else:
		var fa: Vector2 = Vector2(pts[0])
		var fb: Vector2 = Vector2(pts[2])
		var cen: Vector2 = (Vector2(pts[0]) + Vector2(pts[1]) + Vector2(pts[2])) / 3.0
		var nrm := (fb - fa).orthogonal().normalized()
		if nrm.dot((fa + fb) * 0.5 - cen) < 0.0:
			nrm = -nrm
		var f4: FisicaVPX = _mondo(p4.desc)["fisica"]
		var parto := (fa + fb) * 0.5 + nrm * 45.0
		var b4: PallaVPX = f4.nuova_pallina(Vector3(parto.x * S, parto.y * S, VS), Vector3(-nrm.x * 900.0 * S / 100.0, -nrm.y * 900.0 * S / 100.0, 0.0))
		var sparo := false
		for t in 400:
			f4.avanza_ms(1)
			for ev in f4.eventi:
				if str(ev[0]) == "fionda":
					sparo = true
			f4.eventi.clear()
		_prova("EA5 motore VPX: fionda da immagine, la pallina tocca l'elastico e l'evento «fionda» arriva", sparo)
	# --- rampa da immagine: la pallina entra e sale
	var p5 := _nuovo("EA5 rampa")
	var rra := p5.esegui({"comando": "elemento_da_immagine", "file": _foto, "categoria": "rampa", "pos": [300, 500]})
	var rp: Dictionary = p5.pezzo(str(rra["id"]))
	var punti: Array = rp.get("punti", [])
	if punti.size() < 2:
		_prova("EA5 motore VPX: rampa da immagine col suo percorso", false)
	else:
		var q0: Vector3 = punti[0]
		var qn: Vector3 = punti[punti.size() - 1]
		var su_dir := Vector2(qn.x - q0.x, qn.y - q0.y).normalized()
		var f5: FisicaVPX = _mondo(p5.desc)["fisica"]
		var p_in := Vector2(q0.x, q0.y) - su_dir * 40.0
		var b5: PallaVPX = f5.nuova_pallina(Vector3(p_in.x * S, p_in.y * S, VS), Vector3(su_dir.x * 1500.0 * S / 100.0, su_dir.y * 1500.0 * S / 100.0, 0.0))
		var z_max := 0.0
		var ci_entra := false
		for t in 1500:
			f5.avanza_ms(1)
			z_max = maxf(z_max, b5.pos.z)
			if b5.pos.z > 20.0 * S:
				ci_entra = true
		_prova("EA5 motore VPX: rampa da immagine, la pallina entra e sale (quota massima del centro %.1f VPU = %.0f mm sopra il piano)" % [z_max, z_max / S - 13.5],
			ci_entra and z_max > 25.0 * S)

# ================================================================ 4) imposta ogni campo → salva → riapri → uguali
func _imposta_riapri() -> void:
	var p := _nuovo("EA5 campi")
	var bandiere := 0
	var totali := 0
	var id_per_chiave := {}
	# un pezzo per ogni tipo che si può aggiungere
	for k in SchedeEditor.ORDINE:
		var s := SchedeEditor.scheda(k)
		if s.is_empty() or s.get("senza_nuovo", false):
			continue
		var c := {"comando": "aggiungi", "tipo": k, "pos": [150 + 25 * id_per_chiave.size(), 300]}
		match k:
			"muri":
				c["punti"] = [[120, 620], [260, 620]]
			"rampe":
				c["punti"] = [[160, 700], [160, 500], [160, 340]]
			"nastri":
				c["punti"] = [[220, 700], [220, 500]]
		var r := p.esegui(c)
		if r.get("ok", false):
			id_per_chiave[k] = str(r["id"])
	# per ogni campo di ogni pezzo: valore nuovo, poi salva e riapri
	var aperti: Array = []
	for k in id_per_chiave:
		var id: String = id_per_chiave[k]
		var e: Dictionary = p.pezzo(id)
		for f in SchedeEditor.campi(k):
			var campo := str(f["k"])
			var v = null
			match str(f["tipo"]):
				"num", "angolo":
					v = 12.5
				"int":
					v = 3
				"bool":
					v = true
				"vec":
					v = [18.5, 7.5]
				"testo":
					v = "prova"
				"colore":
					v = [0.2, 0.4, 0.6, 1.0]
				"scelta":
					var vs: Array = f.get("valori", [])
					if vs.size() > 1:
						v = vs[1]
					else:
						continue
				_:
					continue
			var ri := p.esegui({"comando": "imposta", "id": id, "campo": campo, "valore": v})
			totali += 1
			if ri.get("ok", false):
				bandiere += 1
			else:
				print("  imposta rifiutata: %s.%s = %s → %s" % [k, campo, str(v), str(ri.get("messaggio", ""))])
	var cart := ProjectSettings.globalize_path("user://ea5_campi.pinproj")
	p.salva(cart)
	var q := ProgettoEditor.new()
	q.apri(cart)
	var uguali := true
	var diversi: Array = []
	for k in id_per_chiave:
		var a: Dictionary = p.pezzo(str(id_per_chiave[k]))
		var b: Dictionary = q.pezzo(str(id_per_chiave[k]))
		if b.is_empty():
			uguali = false
			diversi.append(str(id_per_chiave[k]) + " sparito")
			continue
		for campo in a:
			if str(a[campo]) != str(b.get(campo)):
				uguali = false
				diversi.append("%s.%s: «%s» contro «%s»" % [str(id_per_chiave[k]), str(campo), str(a[campo]), str(b.get(campo))])
	print("  campi impostati: %d su %d; pezzi riletti: %d" % [bandiere, totali, id_per_chiave.size()])
	_prova("EA5 imposta ogni campo → salva .tavolo → riapri: stessi valori (%d campi, %d pezzi)" % [totali, id_per_chiave.size()], uguali and bandiere == totali, str(diversi.slice(0, 6)))

# ================================================================ tavolo con elementi da immagine per la FOTO del gioco (--foto)
## Salva un tavolo con tre elementi da immagine (bumper, corsia, fionda) e le loro immagini, per la foto del gioco
## con `--tavolo_file=... --foto=...`: serve a far vedere a occhio che l'elemento da immagine si vede nel gioco.
func _tavolo_foto() -> void:
	var dir := ProjectSettings.globalize_path("user://foto_E")
	DirAccess.make_dir_recursive_absolute(dir)
	var f_bumper := _disegna_bumper(dir.path_join("ea5_img_bumper.png"))
	var f_corsia := _disegna_corsia(dir.path_join("ea5_img_corsia.png"))
	var f_fionda := _disegna_fionda(dir.path_join("ea5_img_fionda.png"))
	var p := _nuovo("Elementi da immagine")
	p.esegui({"comando": "elemento_da_immagine", "file": f_bumper, "categoria": "bumper", "pos": [200, 330]})
	p.esegui({"comando": "elemento_da_immagine", "file": f_bumper, "categoria": "bumper", "pos": [400, 330]})
	p.esegui({"comando": "elemento_da_immagine", "file": f_corsia, "categoria": "corsia", "pos": [300, 600]})
	p.esegui({"comando": "elemento_da_immagine", "file": f_fionda, "categoria": "fionda", "pos": [300, 820]})
	p.salva_prova(dir.path_join("ea5_tavolo_foto.tavolo"))
	_salva_foto("ea5_editor_elementi_da_immagine", await _foto_editor(p))
	print("  tavolo per la foto: ", dir.path_join("ea5_tavolo_foto.tavolo"))

## Disegni di prova (PNG con sfondo trasparente) per la foto del gioco.
func _disegna_bumper(percorso: String) -> String:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 256:
		for x in 256:
			var d := Vector2(x - 128, y - 128).length() / 128.0
			if d <= 1.0:
				var c := Color(0.95, 0.15, 0.2) if d > 0.62 else (Color(1.0, 0.95, 0.85) if d > 0.34 else Color(1.0, 0.72, 0.1))
				c = c.darkened(clampf((d - 0.75) * 1.6, 0.0, 0.45))
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	img.save_png(percorso)
	return percorso

func _disegna_corsia(percorso: String) -> String:
	var img := Image.create(200, 400, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.12, 0.16, 0.26, 0.85))
	for y in 400:
		for x in 200:
			if x < 14 or x > 185:
				img.set_pixel(x, y, Color(0.75, 0.78, 0.85, 1.0))
	# tre frecce in giù
	for k in 3:
		var cy := 70 + k * 120
		for y in range(cy - 24, cy + 24):
			var largh := int(34.0 * (1.0 - absf(float(y - cy)) / 24.0))
			for x in range(100 - largh, 100 + largh):
				if x >= 0 and x < 200:
					img.set_pixel(x, y, Color(1.0, 0.85, 0.25, 1.0))
	img.save_png(percorso)
	return percorso

func _disegna_fionda(percorso: String) -> String:
	var img := Image.create(220, 200, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 200:
		for x in 220:
			# triangolo pieno con bordo
			var dentro := y > 20 + x * 0.75 and y > 20 + (220 - x) * 0.75
			if dentro:
				var bordo := (y < 32 + x * 0.75) or (y < 32 + (220 - x) * 0.75) or y < 60
				img.set_pixel(x, y, Color(0.95, 0.55, 0.9, 1.0) if bordo else Color(0.55, 0.2, 0.65, 1.0))
	img.save_png(percorso)
	return percorso

# ================================================================ pannello del bumper con «Avanzate» (EA4)
## Apre l'editor vero, sceglie un bumper ovale e guarda il pannello: con «Avanzate» acceso c'è l'avviso del motore
## VUPIICS e i due pulsanti della forma libera; il pulsante «gomma» trasforma davvero il bumper. Spento, l'avviso non c'è.
func _pannello_bumper_pro() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var ed: Node = load("res://addons/themelooh_pinball_studio/editor/editor.tscn").instantiate()
	add_child(ed)
	await get_tree().process_frame
	var p := _nuovo("EA4 pannello")
	var rb := p.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [300, 400], "valori": {"raggio": 30.0, "raggio_y": 18.0}})
	var bid := str(rb["id"])
	ed.progetto.desc = p.desc
	ed.avanzate = false
	ed.vista.seleziona(bid)
	ed._ricostruisci_pannello = true
	ed._aggiorna_pannello()
	await get_tree().process_frame
	var semplice := _testo_pannello(ed)
	ed.avanzate = true
	ed._ricostruisci_pannello = true
	ed._aggiorna_pannello()
	for i in 3:
		await get_tree().process_frame
	var pro_txt := _testo_pannello(ed)
	var bottoni: Array = ed._pannello.find_children("*", "Button", true, false)
	var b_gomma: Button = null
	var b_fionda: Button = null
	for b in bottoni:
		if str(b.text) == "Forma libera: gomma":
			b_gomma = b
		elif str(b.text) == "Forma libera: fionda":
			b_fionda = b
	_prova("EA4 pannello del bumper ovale con Avanzate: c'è l'avviso del motore VUPIICS e i due pulsanti della forma libera (%s)" % ("trovati" if b_gomma != null and b_fionda != null else "MANCANO"),
		semplice.find("ROTONDO") < 0 and pro_txt.find("ROTONDO") >= 0 and b_gomma != null and b_fionda != null)
	if b_gomma != null:
		b_gomma.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		_prova("EA4 il pulsante «Forma libera: gomma» del pannello trasforma il bumper in un muro di gomma (%d bumper, %d muri in più)" % [
			(ed.progetto.desc["bumper"] as Array).size(), (ed.progetto.desc["muri"] as Array).size()],
			(ed.progetto.desc["bumper"] as Array).size() == 0 and _muri_gomma(ed.progetto.desc) >= 1)
	ed.queue_free()
	await get_tree().process_frame

func _testo_pannello(ed: Node) -> String:
	var t := ""
	for l in ed._pannello.find_children("*", "Label", true, false):
		t += str(l.text) + "\n"
	return t

func _muri_gomma(desc: Dictionary) -> int:
	var n := 0
	for m in desc.get("muri", []):
		if str(m.get("tipo", "")) == "gomma" and bool(m.get("chiuso", false)):
			n += 1
	return n
