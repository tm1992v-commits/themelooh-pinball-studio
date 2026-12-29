# SPDX-License-Identifier: GPL-3.0-or-later
## Cuoci PRO (MP9a): da un pack VPX scrive la cartella di cottura 2D (fondo.png, sopra.png, palla.png, atlas.png,
## distanza.bin, play2d.json, editor2d.json, pacchetto.json, tavolo/). Per ora tutto sta fermo in due immagini.
@tool
class_name CuociPro
extends Node

const PacchettoCottura := preload("res://addons/themelooh_pinball_studio/editor/pacchetto_cottura.gd")
const SALTARE := ["partgroup", "timer", "light", "flasher", "decal", "dispreel", "textbox", "lightseq"]
const EST_IMMAGINI := ["png", "jpg", "jpeg", "webp"]
const SOGLIA_SOPRA := 60.0


## Cuoce il pack in `uscita`. Ritorna {"ok", "messaggio", "avvisi", "tempi"}.
## `prima_del_sigillo`, se valida, riceve la cartella `tmp` subito prima di scrivere il manifesto (le impronte):
## ritorna "" oppure un errore; con un errore si butta `tmp` e la cottura fallisce con quel messaggio.
func cuoci(pack_dir: String, uscita: String, prima_del_sigillo := Callable()) -> Dictionary:
	var tempi := {}
	var avvisi: Array = []
	var t := Time.get_ticks_msec()

	# 1) lettura del pack e controlli sulle cartelle
	var pack: Dictionary = DatiMotorePro.leggi_pack(pack_dir)
	if str(pack.get("errore", "")) != "":
		return _esito(false, str(pack.get("errore", "")), avvisi, tempi)
	var tavola: Dictionary = pack.get("tavola", {})
	if DirAccess.dir_exists_absolute(uscita):
		if not FileAccess.file_exists(uscita.path_join("play2d.json")):
			return _esito(false, "la cartella esiste e non è una cottura (manca play2d.json): " + uscita, avvisi, tempi)
		var prima := uscita + ".prima"
		if DirAccess.dir_exists_absolute(prima) and not FileAccess.file_exists(prima.path_join("play2d.json")):
			return _esito(false, "esiste già " + prima + " e non è una cottura: non la tocco", avvisi, tempi)
	var tmp := uscita + ".tmp"
	if DirAccess.dir_exists_absolute(tmp):
		if FileAccess.file_exists(tmp.path_join("play2d.json")) or _vuota(tmp):
			_rimuovi(tmp)
		else:
			return _esito(false, "esiste già " + tmp + " e non è nostra: non la tocco", avvisi, tempi)
	t = _tempo(tempi, "leggi", t)
	var editor2d: Dictionary = DatiMotorePro.costruisci(pack)      # i valori del tavolo, prima che lo script li cambi
	t = _tempo(tempi, "editor2d", t)
	var script: Dictionary = ScriptPro.prepara(pack, pack_dir, editor2d)
	for e in script["errori"]:
		avvisi.append("script: " + str(e))
	t = _tempo(tempi, "script", t)

	# 2) forme dei pezzi
	if not ClassDB.class_exists("GeometriaVPX"):
		return _esito(false, "GeometriaVPX non è caricata", avvisi, tempi)
	var geo = ClassDB.instantiate("GeometriaVPX")
	var materiali_g: Array = []
	for m in pack.get("materiali", []):
		if m is Dictionary:
			var mm: Dictionary = (m as Dictionary).duplicate(true)
			mm["name"] = str(m.get("nome", mm.get("name", "")))
			materiali_g.append(mm)
	var parti: Array = pack.get("parti", [])
	var superfici: Array = parti.filter(func(p): return p is Dictionary and str(p.get("$type", "")) in ["surface", "ramp"])
	var nomi_img_tavolo := _nomi_immagini_disco(pack_dir)
	geo.tavolo({
		"left": float(tavola.get("left", 0.0)),
		"top": float(tavola.get("top", 0.0)),
		"right": float(tavola.get("right", 0.0)),
		"bottom": float(tavola.get("bottom", 0.0)),
		"materiali": materiali_g,
		"immagini": nomi_img_tavolo,
		"superfici": superfici,
	})
	var piano_forme: Array = []
	var ha_piano := false
	var forme_parti: Array = []
	var decalcomanie: Array = []
	var testi := {}
	var cambiati: Array = []     # i pezzi mossi o nascosti dallo script: [{"nome", "tipo", "parte", "scatti": [{"valore", "forme"}]}]
	var mobili: Array = []       # [{"nome", "pose": MobiliPro.pose, "forme": Array per scatto, "misura": Array}]
	var cam := CameraPro.per_tavolo(Rect2(float(tavola.get("left", 0.0)), float(tavola.get("top", 0.0)),
		float(tavola.get("right", 0.0)) - float(tavola.get("left", 0.0)),
		float(tavola.get("bottom", 0.0)) - float(tavola.get("top", 0.0))))
	for p in parti:
		if not p is Dictionary:
			continue
		var tp := str(p.get("$type", ""))
		if tp == "light" and bool(p.get("show_bulb_mesh", false)) and LuciPro.buona(p):
			for f in geo.forma(p).get("forme", []):
				_segna(f, p, 1.0)
				forme_parti.append(f)
		if tp == "decal":
			if DecalPro.buona(p):
				decalcomanie.append(p)
			elif bool(p.get("desktop_backdrop", false)):
				avvisi.append("%s: sta nel fondale del monitor, sul tavolo non si vede" % str(p.get("name", "")))
			continue
		if tp in ["textbox", "dispreel"] and bool(p.get("visible", true)):
			avvisi.append("%s: in Visual Pinball testo e rullo stanno nel fondale del monitor, sul tavolo non si vedono: per il punteggio c'è il tabellone" % str(p.get("name", "")))
		if SALTARE.has(tp):
			continue
		var voce: Dictionary = (script["pezzi"] as Dictionary).get(str(p.get("name", "")).to_lower(), {})
		if not voce.is_empty() and not (tp == "primitive" and (str(p.get("name", "")).to_lower() == "playfield_mesh" or bool(p.get("add_blend", false)))):
			cambiati.append_array(_cambiato(geo, pack_dir, p, voce))
			continue
		# nel muro «visible» è solo il piano di sopra: i fianchi hanno il loro
		if not bool(p.get("visible", true)) and not (tp == "surface" and bool(p.get("side_visible", true))):
			continue
		var alfa := float(p.get("alpha", 100.0)) / 100.0 if tp == "primitive" else 1.0
		# le primitive che si sommano sono l'alone di una luce: qui le luci sono spente
		if alfa <= 0.0 or (tp == "primitive" and bool(p.get("add_blend", false))):
			continue
		var nome := str(p.get("name", ""))
		var pezzo: Dictionary = MeshPro.con_mesh(pack_dir, p)
		var r: Dictionary = geo.forma(pezzo)
		var err := str(r.get("errore", ""))
		if err != "":
			avvisi.append("%s: %s" % [nome, err])
		var fs: Array = r.get("forme", [])
		if tp == "primitive" and nome.to_lower() == "playfield_mesh":
			if fs.size() > 0:
				ha_piano = true
				for f in fs:
					var ff: Dictionary = (f as Dictionary).duplicate(true)
					ff["materiale"] = str(tavola.get("playfield_material", ""))
					ff["immagine"] = str(tavola.get("image", ""))
					ff["dritte"] = true
					ff["piano_di_gioco"] = true
					piano_forme.append(ff)
			continue
		var centro: Dictionary = p.get("center", p.get("position", {}))
		var quota := float(geo.altezza_superficie(str(p.get("surface", "")), float(centro.get("x", 0.0)), float(centro.get("y", 0.0))))
		var pose: Dictionary = MobiliPro.pose(p, quota, cam)
		if not pose.is_empty():
			mobili.append(_mobile(geo, pezzo, nome, pose))
			if str(pose["solo"]) == "":
				continue
			fs = fs.filter(func(f): return not str(f.get("nome", "")).ends_with(str(pose["solo"])))   # la staffa sta ferma
		for f0 in fs:
			var f: Dictionary = buca_sopra(f0, quota) if tp == "kicker" else f0
			_segna(f, p, alfa)
			forme_parti.append(f)
	if not ha_piano:
		piano_forme.append(_piano_manuale(tavola))
	# le decalcomanie: un rettangolo appena sopra la loro superficie, come decal.cpp di VPX
	var img_decal: Dictionary = immagini(pack_dir, decalcomanie.map(func(d): return str(d.get("image", ""))))
	for p in decalcomanie:
		var cd: Dictionary = p.get("center", {})
		var qd := float(geo.altezza_superficie(str(p.get("surface", "")), float(cd.get("x", 0.0)), float(cd.get("y", 0.0))))
		var td: Texture2D = img_decal.get(str(p.get("image", "")), null)
		var rd: Dictionary = DecalPro.fai(self, p, qd, td.get_width() if td != null else 0, td.get_height() if td != null else 0)
		var fd: Dictionary = rd.get("forma", {})
		if fd.is_empty():
			continue
		_segna(fd, p, 1.0)
		fd["ordine"] = -5.0     # SetRenderStateDepthBias(-5) di decal.cpp
		forme_parti.append(fd)
		if rd.get("testo") is Image:
			testi[str(fd["immagine"])] = rd["testo"]
	t = _tempo(tempi, "forme", t)

	# 3) fondo e sopra
	var tutte: Array = []
	tutte.append_array(piano_forme)
	tutte.append_array(forme_parti)
	var sopra: Array = []
	for f in tutte:
		var d: Dictionary = f
		if _z_max(d.get("vertici", PackedVector3Array())) > SOGLIA_SOPRA:
			sopra.append(d)

	# 4) immagini usate
	var nomi_img: Array = []
	var usate: Array = tutte.duplicate()
	var luci: Array = parti.filter(func(p): return p is Dictionary and LuciPro.buona(p))
	for p in luci:
		if not bool(p.get("bulb_light", false)):
			usate.append({"immagine": str(p.get("image", ""))})
	for m in mobili:
		for gruppo in m["forme"]:
			usate.append_array(gruppo)
	for m in cambiati:
		for s in m["scatti"]:
			usate.append_array(s["forme"])
	for f in usate:
		var d: Dictionary = f
		var ni := str(d.get("immagine", ""))
		if ni != "" and not nomi_img.has(ni):
			nomi_img.append(ni)
	var mat_dict := {"::staffa": MaterialiPro.STAFFA, "::zoccolo": MaterialiPro.ZOCCOLO, "::vetro": MaterialiPro.VETRO}
	for m in pack.get("materiali", []):
		if m is Dictionary:
			var mn := str(m.get("nome", ""))
			mat_dict[mn] = m
			var mi := str(m.get("image", ""))
			if mi != "" and not nomi_img.has(mi):
				nomi_img.append(mi)
	var imgs: Dictionary = immagini(pack_dir, nomi_img)
	for nome in testi:
		var it: Image = testi[nome]
		if it != null:
			it.generate_mipmaps()
			imgs[str(nome)] = ImageTexture.create_from_image(it)
	for chiave in ["ball_image", "ball_image_decal"]:
		var nb := str(tavola.get(chiave, ""))
		var ib := _ambiente(pack_dir, nb)     # anche .hdr, che `immagini` salta
		if ib != null:
			ib.generate_mipmaps()
			imgs[nb] = ImageTexture.create_from_image(ib)
	t = _tempo(tempi, "immagini", t)

	# 5) fotografie
	var foto := FotografoPro.new()
	add_child(foto)
	foto.materiali = mat_dict
	foto.immagini = imgs
	var amb := _ambiente(pack_dir, str(tavola.get("env_image", "")))
	foto.prepara(cam, FotografoPro.luce_tavolo(tavola), amb)
	# il fondo è TUTTO il tavolo fermo: con distanza.bin il gioco non disegna sopra.png (Play2D.cpp:4100-4128)
	var img_fondo: Image = foto.scatta([{"forme": tutte}])
	var img_sopra: Image = foto.scatta([{"forme": sopra}])
	if img_fondo == null or img_sopra == null:
		foto.chiudi()
		foto.queue_free()
		return _esito(false, "serve una finestra per fotografare il tavolo", avvisi, tempi)
	# per le luci: il tavolo prima delle curve dei toni, e quanta luce da sotto passa nelle plastiche
	foto.modo(1)
	var lineare: Image = foto.scatta([{"forme": tutte}])
	var trasmessa: Image = null
	if luci.any(func(p): return bool(p.get("bulb_light", false)) and float(p.get("transmission_scale", 0.0)) > 0.0):
		foto.modo(2)
		trasmessa = foto.scatta([{"forme": tutte}])
	foto.modo(0)
	t = _tempo(tempi, "foto", t)

	# 6) distanza
	# le forme ritagliate dalla loro immagine (soglia di trasparenza) contano solo dove restano, e un pezzo «trasparente» è
	# pieno dove la sua immagine lo è: si guarda pezzo per pezzo, punto per punto (28/12/2026, il piano di Egizio ha un
	# materiale trasparente e rendeva piene tutte le plastiche che ha sopra)
	var velate: Array = tutte.filter(func(f): return foto.trasparente(f))
	var visibili: Array = []
	var piene: Array = []
	for f in tutte:
		var velata: bool = foto.trasparente(f)
		var bucata: bool = foto.bucata(f)
		var sola: Dictionary = f
		if bucata or (velata and foto.puo_essere_piena(f)):
			sola = _con_foto(foto, f, cam)
		visibili.append(sola if bucata and not velata else f)
		if not velata or sola.has("foto_sola"):
			piene.append(sola)
	var dbase: PackedFloat32Array = geo.distanze(visibili, cam.dizionario())
	var dist: PackedByteArray = dbase.to_byte_array()
	var dopaca: PackedFloat32Array = geo.distanze(piene, cam.dizionario())
	t = _tempo(tempi, "distanza", t)

	# 6b) plastiche: si fotografano da sole, nascoste dai pezzi pieni che hanno davanti. La pallina sotto si vede ancora
	foto.copri(dopaca, dopaca, Image.create(cam.w_px, cam.h_px, false, Image.FORMAT_RGBA8))
	foto.modo(3)
	var plastiche: Image = foto.scatta([{"forme": velate}])
	foto.modo(0)
	var mappa := _mappa_plastiche(plastiche)
	# ciò che non lascia passare niente è pieno, qualunque materiale abbia (come nelle cotture di VUPIICS)
	for i in mappa["pieni"]:
		dopaca[i] = minf(dopaca[i], dbase[i])
	foto.copri(dopaca, dbase, mappa["velo"])
	t = _tempo(tempi, "plastiche", t)

	# 6c) luci e bagliori
	var parti_luci := LuciPro.fotografa(geo, luci, {
		"camera": cam.dizionario(), "lineare": lineare.get_data(), "trasmessa": trasmessa.get_data() if trasmessa != null else PackedByteArray(),
		"opaca": dopaca, "tutto": dbase, "passa": mappa["trasparenza"], "tono": int(tavola.get("tonemapper", 1)),
		"esposizione": float(tavola.get("exposure", 1.0)), "bagliore": float(tavola.get("bloom_strength", 0.0)),
	}, imgs, float(tavola.get("right", 0.0)) - float(tavola.get("left", 0.0)), float(tavola.get("bottom", 0.0)) - float(tavola.get("top", 0.0)))
	t = _tempo(tempi, "luci", t)

	# 6d) pezzi cambiati dallo script e pezzi mobili, uno scatto per posa
	_fotografa_cambiati(foto, cambiati, cam, parti_luci)
	t = _tempo(tempi, "cambiati", t)
	var parti_mobili := _fotografa_mobili(foto, mobili, cam, _fotografa_palla(foto, tavola, imgs, img_fondo, cam), parti_luci)
	foto.chiudi()
	foto.queue_free()
	t = _tempo(tempi, "mobili", t)

	# 7) palla e atlante
	var palla := _immagine_palla()
	t = _tempo(tempi, "palla", t)

	# 8) play2d.json
	var p2d: Dictionary = cam.per_play2d()
	p2d["formato_play2d"] = 1
	p2d["formato_versione"] = 1
	p2d["soglia_sopra"] = SOGLIA_SOPRA
	p2d["pagine_atlante"] = (parti_mobili["pagine"] as Array).size()
	p2d["schermo"] = {"fascia": CameraPro.FASCIA_ALTO, "punteggio": [0.2, 0.01, 0.6, 0.0675]}
	if int(mappa["pixel"]) > 0:
		p2d["trasparenza"] = {"file": "trasparenza.bin", "velo": "velo.bin", "distanza_opaca": "distanza_opaca.bin", "byte_pixel": 1,
			"pezzi": velate.size(), "pixel": mappa["pixel"], "plastica_piu": "plastica_piu.png", "plastica_meno": "plastica_meno.png"}
	p2d["parti"] = parti_mobili["parti"]
	t = _tempo(tempi, "play2d", t)

	# 9) scrittura

	DirAccess.make_dir_recursive_absolute(tmp)
	if not _scrivi_png(img_fondo, tmp.path_join("fondo.png")) or not _scrivi_png(img_sopra, tmp.path_join("sopra.png")):
		_rimuovi(tmp)
		return _esito(false, "non posso scrivere fondo.png/sopra.png", avvisi, tempi)
	_scrivi_png(palla, tmp.path_join("palla.png"))
	for i in (parti_mobili["pagine"] as Array).size():
		_scrivi_png(parti_mobili["pagine"][i], tmp.path_join("atlas.png" if i == 0 else "atlas_%d.png" % i))
	if int(mappa["pixel"]) > 0:
		_scrivi_byte(dopaca.to_byte_array(), tmp.path_join("distanza_opaca.bin"))
		_scrivi_byte(mappa["trasparenza"], tmp.path_join("trasparenza.bin"))
		_scrivi_byte(mappa["trasparenza"], tmp.path_join("velo.bin"))
		_scrivi_png(mappa["piu"], tmp.path_join("plastica_piu.png"))
		var meno := Image.create(cam.w_px, cam.h_px, false, Image.FORMAT_RGBA8)
		meno.fill(Color.BLACK)
		_scrivi_png(meno, tmp.path_join("plastica_meno.png"))
	_scrivi_byte(dist, tmp.path_join("distanza.bin"))
	_scrivi_testo(tmp.path_join("play2d.json"), EsportaVPX.testo_json(p2d))
	_scrivi_testo(tmp.path_join("editor2d.json"), JSON.stringify(editor2d, "", false, true))
	_copia(pack_dir, tmp.path_join("tavolo"))
	if prima_del_sigillo.is_valid():
		var prima: Variant = prima_del_sigillo.call(tmp)
		var errore := str(prima) if prima != null else ""
		if errore != "":
			_rimuovi(tmp)
			return _esito(false, errore, avvisi, tempi)
	var man: Dictionary = PacchettoCottura.scrivi_manifesto(tmp, {"programma": "TPS modalità PRO"})
	if not bool(man.get("ok", false)):
		_rimuovi(tmp)
		return _esito(false, str(man.get("messaggio", "manifesto non scritto")), avvisi, tempi)
	t = _tempo(tempi, "scrittura", t)

	# scambio finale: uscita -> .prima, tmp -> uscita
	if DirAccess.dir_exists_absolute(uscita):
		var prima := uscita + ".prima"
		if DirAccess.dir_exists_absolute(prima):
			_rimuovi(prima)
		var er := DirAccess.rename_absolute(uscita, prima)
		if er != OK:
			_rimuovi(tmp)
			return _esito(false, "non posso rinominare " + uscita + " in .prima", avvisi, tempi)
	var er2 := DirAccess.rename_absolute(tmp, uscita)
	if er2 != OK:
		return _esito(false, "non posso rinominare .tmp in " + uscita, avvisi, tempi)
	t = _tempo(tempi, "scambio", t)
	return _esito(true, "cottura PRO scritta: " + uscita + " (" + str(tutte.size()) + " forme ferme, " + str(mobili.size()) + " pezzi mobili, " + str(cambiati.size()) + " dello script)", avvisi, tempi)


## Ciò che del pezzo serve alla sua luce.
static func _segna(f: Dictionary, p: Dictionary, alfa: float) -> void:
	f["luce_spenta"] = float(p.get("disable_lighting_top", 0.0))
	f["ordine"] = float(p.get("depth_bias", 0.0))
	# la luce da sotto: chi non ha la voce la lascia passare, le primitive ferme (static_rendering) no, come in VPX
	var fermo := str(p.get("$type", "")) == "primitive" and bool(p.get("static_rendering", true))
	f["ferma"] = fermo
	if fermo:      # VPX disegna prima tutto ciò che è fermo
		f["ordine"] += 1000000.0
	f["luce_sotto"] = 1.0 if fermo else float(p.get("disable_lighting_below", 0.0))
	if str(p.get("$type", "")) == "primitive":
		f["alfa"] = alfa
		f["tinta"] = int(p.get("color", 0xFFFFFF))
		f["somma"] = bool(p.get("add_blend", false))
		f["copre"] = bool(p.get("use_depth_mask", true))
		f["dritte"] = not bool(p.get("backfaces_enabled", false))     # VPX non disegna le facce girate


## D29: una buca ha il fondo sotto il piano e VUPIICS lo disegna forando il piano. Nella foto si schiaccia
## la forma in uno strato sottile appena sopra la sua superficie: vista dall'alto è uguale, le normali restano.
const BUCA_BASE := 0.2
const BUCA_SPESSORE := 0.8

static func buca_sopra(f: Dictionary, quota: float) -> Dictionary:
	var v: PackedVector3Array = f.get("vertici", PackedVector3Array())
	if v.is_empty():
		return f
	var basso := v[0].z
	var alto := v[0].z
	for q in v:
		basso = minf(basso, q.z)
		alto = maxf(alto, q.z)
	if basso >= quota:
		return f
	var fuori := f.duplicate()
	var nuovi := v.duplicate()
	for i in nuovi.size():
		nuovi[i].z = quota + BUCA_BASE + (v[i].z - basso) / maxf(alto - basso, 0.001) * BUCA_SPESSORE
	fuori["vertici"] = nuovi
	return fuori


## Le forme di un pezzo cambiato dallo script, in ogni suo aspetto.
static func _cambiato(geo, pack_dir: String, p: Dictionary, voce: Dictionary) -> Array:
	var out: Array = ScriptPro.scatti(p, voce)
	for m in out:
		m["nome"] = str(p.get("name", ""))
		for s in m["scatti"]:
			var fs: Array = geo.forma(MeshPro.con_mesh(pack_dir, s["pezzo"])).get("forme", [])
			for f in fs:
				_segna(f, s["pezzo"], float(p.get("alpha", 100.0)) / 100.0 if str(p.get("$type", "")) == "primitive" else 1.0)
				f["libera"] = m["parte"].has("rif")      # si sposterà: ciò che la copre qui non la copre là
			s["forme"] = fs
	return out


## Li fotografa e li aggiunge a `dove` ({"ritagli", "fotogrammi", "parti"}). Chi non si vede mai non entra.
static func _fotografa_cambiati(foto: FotografoPro, cambiati: Array, cam: CameraPro, dove: Dictionary) -> void:
	for m in cambiati:
		var parte := {"nome": m["nome"], "tipo": m["tipo"], "fotogrammi": []}
		parte.merge(m["parte"])
		var ritagli: Array = []
		for s in m["scatti"]:
			var ri := _riquadro(s["forme"], cam)
			var img: Image = foto.scatta_riquadro([{"forme": s["forme"]}], ri)
			var r: Dictionary = FotografoPro.ritaglia(img) if img != null else {"w": 0, "h": 0, "x": 0, "y": 0}
			var vuoto := int(r["w"]) == 0
			ritagli.append(null if vuoto else img.get_region(Rect2i(r["x"], r["y"], r["w"], r["h"])))
			(parte["fotogrammi"] as Array).append({"valore": s["valore"], "w": r["w"], "h": r["h"],
				"x": 0 if vuoto else ri.position.x + int(r["x"]), "y": 0 if vuoto else ri.position.y + int(r["y"])})
		if ritagli.any(func(i): return i != null):
			(dove["ritagli"] as Array).append_array(ritagli)
			(dove["fotogrammi"] as Array).append_array(parte["fotogrammi"])
			(dove["parti"] as Array).append(parte)


## Le forme di un pezzo mobile in ogni sua posa.
static func _mobile(geo, pezzo: Dictionary, nome: String, pose: Dictionary) -> Dictionary:
	var prendi := func(posa: float) -> Array:
		var q: Dictionary = pezzo.duplicate()
		if str(pose["tipo"]) != "flipper":     # la paletta esce già ferma al suo angolo di riposo
			q["posa"] = posa
		var fs: Array = geo.forma(q).get("forme", [])
		fs = fs.filter(func(f): return str(f.get("nome", "")).ends_with(str(pose["solo"])))
		for f in fs:
			_segna(f, pezzo, 1.0)
			# la paletta nel gioco si gira sotto ciò che la copre: si fotografa intera
			f["libera"] = str((pose["extra"] as Dictionary).get("modo", "")) == "ruota"
		return fs
	var forme: Array = []
	for s in pose["scatti"]:
		forme.append(prendi.call(float(s["posa"])))
	return {"nome": nome, "pose": pose, "forme": forme, "misura": prendi.call(float(pose["misura"])) if pose.has("misura") else []}


## La forma con la sua foto da sola: `distanze` conta solo i punti che riempie del tutto.
static func _con_foto(foto: FotografoPro, f: Dictionary, cam: CameraPro) -> Dictionary:
	var ri := _riquadro([f], cam)
	var sola: Image = foto.scatta_riquadro([{"forme": [f]}], ri)
	if sola == null:
		return f
	return {"vertici": f["vertici"], "indici": f["indici"], "foto_sola": sola.get_data(), "foto_dove": ri}


## Riquadro in pixel delle forme, largo 4 pixel in più, dentro l'immagine.
static func _riquadro(forme: Array, cam: CameraPro) -> Rect2i:
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for f in forme:
		for v in f.get("vertici", PackedVector3Array()):
			var q := cam.pixel(v)
			mn = mn.min(q)
			mx = mx.max(q)
	if mx.x < mn.x:
		return Rect2i()
	return Rect2i(Vector2i(mn.floor()) - Vector2i(4, 4), Vector2i((mx - mn).ceil()) + Vector2i(9, 9)).intersection(Rect2i(0, 0, cam.w_px, cam.h_px))


## Quanto sporge l'immagine dall'asse (pixel), da una parte o dall'altra.
static func _sporgenza(img: Image, origine: Vector2i, perno: Array, asse: Array) -> float:
	var m := 0.0
	if img == null:
		return m
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				var d := Vector2(origine.x + x + 0.5 - float(perno[0]), origine.y + y + 0.5 - float(perno[1]))
				m = maxf(m, absf(d.x * -float(asse[1]) + d.y * float(asse[0])))
	return m


const ORDINE := ["trigger", "bersaglio", "bumper", "lanciatore", "cancello", "spinner", "flipper"]


## {"parti": per play2d.json, "pagine": immagini dell'atlante}
func _fotografa_mobili(foto: FotografoPro, mobili: Array, cam: CameraPro, palla: Dictionary, luci: Dictionary) -> Dictionary:
	var ritagli: Array = (luci["ritagli"] as Array).duplicate()
	var fotogrammi: Array = (luci["fotogrammi"] as Array).duplicate()     # stessi indici dei ritagli
	var parti: Array = (luci["parti"] as Array).duplicate()
	for tipo in ORDINE:
		for m in mobili:
			var pose: Dictionary = m["pose"]
			if str(pose["tipo"]) != tipo:
				continue
			var parte := {"nome": m["nome"], "tipo": tipo, "fotogrammi": []}
			parte.merge(pose["parte"])
			for i in (pose["scatti"] as Array).size():
				var ri := _riquadro(m["forme"][i], cam)
				var img: Image = foto.scatta_riquadro([{"forme": m["forme"][i]}], ri)
				var fr: Dictionary = (pose["scatti"][i] as Dictionary).duplicate()
				fr.erase("posa")
				fr.merge(pose["extra"])
				if pose.has("misura"):
					var rm := _riquadro(m["misura"], cam)
					var disteso := _sporgenza(img, ri.position, fr["perno"], fr["asse"])
					var appeso := _sporgenza(foto.scatta_riquadro([{"forme": m["misura"]}], rm), rm.position, fr["perno"], fr["asse"])
					fr["scala_min"] = clampf(appeso / disteso, 0.02, 1.0) if disteso > 0.0 else 1.0
				var r: Dictionary = FotografoPro.ritaglia(img) if img != null else {"w": 0, "h": 0, "x": 0, "y": 0}
				var vuoto := int(r["w"]) == 0
				fr.merge({"x": 0 if vuoto else ri.position.x + int(r["x"]), "y": 0 if vuoto else ri.position.y + int(r["y"]), "w": r["w"], "h": r["h"]})
				ritagli.append(null if vuoto else img.get_region(Rect2i(r["x"], r["y"], r["w"], r["h"])))
				fotogrammi.append(fr)
				(parte["fotogrammi"] as Array).append(fr)
			parti.append(parte)
	ritagli.append(palla["ritaglio"])
	fotogrammi.append(palla["fotogramma"])
	parti.append({"nome": "palla", "tipo": "palla", "fotogrammi": [palla["fotogramma"]]})
	var atl: Dictionary = MobiliPro.impacchetta(ritagli)
	for i in fotogrammi.size():
		(fotogrammi[i] as Dictionary).merge(atl["posti"][i])
	return {"parti": parti, "pagine": atl["pagine"]}


## La pallina al centro del tavolo, a sei decimi dell'altezza: lo stesso punto delle cotture di VUPIICS.
## {"ritaglio": Image, "fotogramma": per play2d.json}
static func _fotografa_palla(foto: FotografoPro, tavola: Dictionary, imgs: Dictionary, fondo: Image, cam: CameraPro) -> Dictionary:
	var c := Vector3((float(tavola.get("left", 0.0)) + float(tavola.get("right", 0.0))) * 0.5,
		lerpf(float(tavola.get("top", 0.0)), float(tavola.get("bottom", 0.0)), 0.6), 25.0)
	var q := cam.pixel(c)
	var lato := ceili(cam.k * cam.cz * 25.0 / (cam.cz - 50.0)) + 4
	var ri := Rect2i(Vector2i(q.round()) - Vector2i(lato, lato), Vector2i(lato, lato) * 2)
	var nome := str(tavola.get("ball_image", ""))
	var graffi := str(tavola.get("ball_image_decal", ""))
	var img := foto.scatta_palla(c, 25.0, fondo, {"immagine": imgs.get(nome), "graffi": imgs.get(graffi),
		"sferica": bool(tavola.get("ball_spherical_mapping", true)), "riflesso": float(tavola.get("ball_playfield_reflection_strength", 1.0))}, ri)
	var r: Dictionary = FotografoPro.ritaglia(img)
	return {"ritaglio": img.get_region(Rect2i(r["x"], r["y"], r["w"], r["h"])), "fotogramma": {"valore": 0.0, "bx": c.x, "by": c.y,
		"x": ri.position.x + int(r["x"]), "y": ri.position.y + int(r["y"]), "w": r["w"], "h": r["h"],
		"immagine": nome, "decal": graffi, "decal_mode": int(bool(tavola.get("ball_decal_mode", false)))}}


## Dall'immagine dei soli pezzi trasparenti: quanto passa (trasparenza.bin: 255 = niente davanti, se no 1..254) e il loro
## colore già moltiplicato («velo» per i pezzi mobili, «piu» per la pallina: il gioco fa t·B + V).
static func _mappa_plastiche(img: Image) -> Dictionary:
	var d := img.get_data()
	var n := img.get_width() * img.get_height()
	var passa := PackedByteArray()
	passa.resize(n)
	passa.fill(255)
	var piu := PackedByteArray()
	piu.resize(n * 4)
	var velo := PackedByteArray()
	velo.resize(n * 4)
	var pieni := PackedInt32Array()
	var pixel := 0
	for i in n:
		var a := d[i * 4 + 3]
		if a == 0:
			continue
		if a >= 254:
			pieni.append(i)
			continue
		pixel += 1
		passa[i] = roundi(254.0 * (255 - a) / 255.0)
		for k in 3:
			var v := roundi(d[i * 4 + k] * a / 255.0)
			piu[i * 4 + k] = v
			velo[i * 4 + k] = v
		piu[i * 4 + 3] = 255
		velo[i * 4 + 3] = a
	return {"trasparenza": passa, "pieni": pieni, "pixel": pixel, "piu": Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, piu),
		"velo": Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, velo)}


## Immagini usate dalle forme (nome -> Texture2D): cerca images/NOME.EST (png, jpg, jpeg, webp; .hdr si ignora).
static func immagini(pack_dir: String, nomi: Array) -> Dictionary:
	var out := {}
	var dir_img := pack_dir.path_join("images")
	if not DirAccess.dir_exists_absolute(dir_img):
		return out
	var files := DirAccess.get_files_at(dir_img)
	for nome in nomi:
		var n := str(nome)
		if n == "":
			continue
		var base := MeshPro._sanitize_file_name(n)
		var bl := base.to_lower()
		if EST_IMMAGINI.has(bl.get_extension()):
			bl = bl.get_basename()
		for f in files:
			var fl := str(f).to_lower()
			if not EST_IMMAGINI.has(fl.get_extension()):
				continue
			if MeshPro._sanitize_file_name(fl.get_basename()) != bl:
				continue
			var img := Image.load_from_file(ProjectSettings.globalize_path(dir_img.path_join(f)))
			if img == null:
				break
			img.generate_mipmaps()
			var tx := ImageTexture.create_from_image(img)
			var scheda = JSON.parse_string(FileAccess.get_file_as_string(dir_img.path_join(str(f).get_basename() + ".json")))
			if scheda is Dictionary:
				tx.set_meta("soglia", float(scheda.get("alpha_test", -1.0)) / 255.0)
			out[n] = tx
			break
	return out


## L'immagine d'ambiente del tavolo (di solito .hdr), o null.
static func _ambiente(pack_dir: String, nome: String) -> Image:
	if nome == "":
		return null
	var base := MeshPro._sanitize_file_name(nome).to_lower()
	var dir_img := pack_dir.path_join("images")
	if not DirAccess.dir_exists_absolute(dir_img):
		return null
	for f in DirAccess.get_files_at(dir_img):
		var e := str(f).get_extension().to_lower()
		if str(f).get_basename().to_lower() == base and (e == "hdr" or EST_IMMAGINI.has(e)):
			return Image.load_from_file(ProjectSettings.globalize_path(dir_img.path_join(f)))
	return null


static func _nomi_immagini_disco(pack_dir: String) -> Array:
	var out: Array = []
	var dir_img := pack_dir.path_join("images")
	if not DirAccess.dir_exists_absolute(dir_img):
		return out
	for f in DirAccess.get_files_at(dir_img):
		var fl := str(f).to_lower()
		if EST_IMMAGINI.has(fl.get_extension()):
			out.append(str(f).get_basename())
	return out


static func _piano_manuale(tavola: Dictionary) -> Dictionary:
	var l := float(tavola.get("left", 0.0))
	var t := float(tavola.get("top", 0.0))
	var r := float(tavola.get("right", 0.0))
	var b := float(tavola.get("bottom", 0.0))
	var vertici := PackedVector3Array([
		Vector3(l, t, 0.0), Vector3(r, t, 0.0), Vector3(r, b, 0.0), Vector3(l, b, 0.0),
	])
	var normali := PackedVector3Array([
		Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1),
	])
	var uv := PackedVector2Array([
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1),
	])
	var indici := PackedInt32Array([0, 1, 2, 0, 2, 3])
	return {
		"nome": "piano",
		"piano_di_gioco": true,
		"materiale": str(tavola.get("playfield_material", "")),
		"immagine": str(tavola.get("image", "")),
		"vertici": vertici,
		"normali": normali,
		"uv": uv,
		"indici": indici,
	}


static func _z_max(vertici: PackedVector3Array) -> float:
	var z := -1e30
	for v in vertici:
		z = maxf(z, v.z)
	return z


static func _immagine_palla() -> Image:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(63.5, 63.5)
	var raggio := 60.0
	var luce := Vector3(-0.5, -0.5, 0.7).normalized()
	for y in s:
		for x in s:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var d := p.distance_to(c)
			if d >= raggio:
				continue
			var alfa := clampf((raggio - d) / 2.0, 0.0, 1.0)
			var n := Vector2((p.x - c.x) / raggio, (p.y - c.y) / raggio)
			var z := sqrt(maxf(0.0, 1.0 - n.length_squared()))
			var lum := clampf(Vector3(n.x, n.y, z).dot(luce), 0.0, 1.0)
			var g := 0.35 + 0.6 * lum
			img.set_pixel(x, y, Color(g, g, g, alfa))
	return img


func _esito(ok: bool, messaggio: String, avvisi: Array, tempi: Dictionary) -> Dictionary:
	return {"ok": ok, "messaggio": messaggio, "avvisi": avvisi, "tempi": tempi}


func _tempo(tempi: Dictionary, passo: String, inizio: int) -> int:
	var ora := Time.get_ticks_msec()
	tempi[passo] = ora - inizio
	return ora


static func _scrivi_png(img: Image, percorso: String) -> bool:
	return img.save_png(percorso) == OK


static func _scrivi_byte(dati: PackedByteArray, percorso: String) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f != null:
		f.store_buffer(dati)
		f.close()


static func _scrivi_testo(percorso: String, testo: String) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f != null:
		f.store_string(testo)
		f.close()


static func _vuota(percorso: String) -> bool:
	var d := DirAccess.open(percorso)
	if d == null:
		return false
	return d.get_files().is_empty() and d.get_directories().is_empty()


static func _rimuovi(percorso: String) -> void:
	if not DirAccess.dir_exists_absolute(percorso):
		return
	var d := DirAccess.open(percorso)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(percorso.path_join(f))
	for sub in d.get_directories():
		_rimuovi(percorso.path_join(sub))
	DirAccess.remove_absolute(percorso)


static func _copia(da: String, a: String) -> void:
	DirAccess.make_dir_recursive_absolute(a)
	var d := DirAccess.open(da)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.copy_absolute(da.path_join(f), a.path_join(f))
	for sub in d.get_directories():
		_copia(da.path_join(sub), a.path_join(sub))
