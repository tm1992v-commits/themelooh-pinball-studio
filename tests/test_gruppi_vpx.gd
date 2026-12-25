# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI D (20/12/2026): I GRUPPI ESPORTATI DA VUPIICS («Converti in 2D») APERTI E INSERITI IN TPS.
## T1 lettura del pack di gruppo (anche parziale senza table.json e cartella gruppi/NOME con pacchetto.json «gruppo»):
##    pezzi, materiali, immagini, testi dei file letti uguali TESTO PER TESTO a quelli scritti (regola 16/12);
## T2 apri come tavolo nuovo (senza grafica): pezzi coi campi nativi, materiali in desc["materiali_vpx"], tavolo fisico
##    in desc["tavola_fisica_vpx"], valori uguali a quelli scritti fino ai getter del mondo C++ (e prova negativa);
## T3 inserisci un gruppo in un tavolo esistente: id nuovi, spostamento al punto chiesto, un solo annulla, materiali
##    fusi per nome (vince l'ospite), salva e riapre senza perdite;
## T4 libreria «I miei elementi»: un gruppo si salva come <nome>.vpz, elenco misto .elemento/.vpz, si reinserisce;
## T5 gruppo con grafica cotta (play2d.json finto valido): apri come tavolo nuovo con la cottura; inserimento rifiutato
##    con messaggio chiaro e tavolo ospite intatto.
## Solo pack SINTETICI scritti qui (in user://), mai tavoli di terzi.
## Avvio: godot --headless --fixed-fps 60 --path . res://tests/test_gruppi_vpx.tscn
extends Node

const MM := ImportaVPX.MM

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _vicino(a: float, b: float, eps := 1.0e-4) -> bool:
	return absf(a - b) <= eps


func _scrivi(p: String, testo: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(testo)
	f.close()


func _ready() -> void:
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		print("==== GRUPPI VPX: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	var base := OS.get_user_data_dir().path_join("prova_gruppi_vpx")
	_pulisci(base)
	DirAccess.make_dir_recursive_absolute(base)
	_prova_t1(base)
	_prova_t2(base)
	_prova_t3(base)
	_prova_t4(base)
	_prova_t5(base)
	_pulisci(base)
	print("==== GRUPPI VPX: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


func _pulisci(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(dir.path_join(f))
	for c in d.get_directories():
		_pulisci(dir.path_join(c))
	DirAccess.remove_absolute(dir)


# ================================================================ i testi dei pezzi sintetici (numeri lunghi apposta:
# regola 16/12, il testo letto deve essere IDENTICO a quello scritto, senza arrotondamenti)
const TESTO_TABLE := '{"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2162, "table_name": "Sintetico", "author": "Test TPS", "table_version": "1.0", "gravity": 2.345678901, "friction": 0.07500000298023224, "elasticity": 0.25, "elasticity_falloff": 0.0, "scatter": 0.0, "default_scatter": 0.0, "angle_tilt_min": 5.0, "angle_tilt_max": 10.0, "difficulty": 0.20000000298023224, "physic_profile": 1, "override_physics": 0, "override_physics_flipper": false, "nudge_time": 5.0, "physics_max_loops": -1, "glass_top_height": 294.1176452636719, "glass_bottom_height": 117.64705657958984}'
const TESTO_MANIFEST := '{"$type": "manifest", "file_format": "vpinball-pack", "file_version": 1, "name": "Sintetico", "author": "Test TPS"}'
const TESTO_RAMPA := '{"$type": "ramp", "dragpoints": [{"center": {"x": 300.0, "y": 900.0}, "position_z": 0.0, "smooth": false, "slingshot": false}, {"center": {"x": 300.0, "y": 700.0}, "position_z": 0.0, "smooth": false, "slingshot": false}], "width_bottom": 130.0, "width_top": 130.0, "height_bottom": 0.0, "height_top": 100.0, "type": 2, "radius": 1.512698, "wire_distance_x": 3.5, "wire_distance_y": 1.75, "left_wall_height": 62.25, "right_wall_height": 62.25, "elasticity": 0.7712345678, "elasticity_falloff": 0.15, "friction": 0.9912345678, "scatter": 3.25, "threshold": 2.5, "hitEvent": true, "collidable": true, "visible": true, "physics_material": "Gomma", "overwrite_physics": false}'
const TESTO_BUMPER := '{"$type": "bumper", "center": {"x": 450.0, "y": 600.0}, "radius": 45.0, "force": 7.0, "threshold": 1.5, "scatter": 2.25, "height_scale": 90.0, "ring_speed": 1.0, "orientation": 90.0, "collidable": true, "hit_event": true, "visible": true}'
const TESTO_GOMMA := '{"$type": "material", "elasticity": 0.654321, "elasticity_falloff": 0.25, "friction": 0.4321, "scatter_angle": 6.5}'

## Scrive un gruppo sintetico: `dir/<nome>/tavolo/` (pack completo) e `dir/<nome>/pacchetto.json` col campo «gruppo».
## `el_mat`/`fr_mat` cambiano il materiale «Gomma», `forza`/`soglia`/`disp` il bumper (per la prova negativa di T2).
func _scrivi_gruppo(dir: String, nome: String, con_grafica := false, el_mat := 0.654321, fr_mat := 0.4321,
		sc_mat := 6.5, forza := 7.0, soglia := 1.5, disp := 2.25) -> Dictionary:
	var radice := dir.path_join(nome)
	var pack := radice.path_join("tavolo")
	var mat := '{"$type": "material", "elasticity": %s, "elasticity_falloff": 0.25, "friction": %s, "scatter_angle": %s}' % [
		str(el_mat), str(fr_mat), str(sc_mat)]
	var bmp := '{"$type": "bumper", "center": {"x": 450.0, "y": 600.0}, "radius": 45.0, "force": %s, "threshold": %s, "scatter": %s, "height_scale": 90.0, "ring_speed": 1.0, "orientation": 90.0, "collidable": true, "hit_event": true, "visible": true}' % [
		str(forza), str(soglia), str(disp)]
	_scrivi(pack.path_join("table.json"), TESTO_TABLE)
	_scrivi(pack.path_join("manifest.json"), TESTO_MANIFEST)
	_scrivi(pack.path_join("parts/Rampa1.json"), TESTO_RAMPA)
	_scrivi(pack.path_join("parts/Bumper1.json"), bmp)
	_scrivi(pack.path_join("materials/Gomma.json"), mat)
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.4, 0.8))
	DirAccess.make_dir_recursive_absolute(pack.path_join("images"))
	img.save_png(pack.path_join("images/tabella.png"))
	_scrivi(pack.path_join("images/tabella.json"), "{}")
	var pac := {"schema": "pinball-editor-2d/bake", "versione_schema": 1, "tavolo": "tavolo",
		"gruppo": {"nome": nome, "con_grafica": con_grafica, "tavolo_origine": "sintetico.vpz", "pezzi": ["Rampa1", "Bumper1"]},
		"file": {}}
	_scrivi(radice.path_join("pacchetto.json"), JSON.stringify(pac))
	return {"radice": radice, "pack": pack, "rampa": TESTO_RAMPA, "bumper": bmp, "gomma": mat}


## T5: gruppo sintetico CON grafica cotta (play2d.json finto valido: inv_vp piatta dall'alto + parti; fondo.png e
## distanza.bin). Il pack ha 2 palette (LeftFlipper/RightFlipper) come un tavolo vero.
func _scrivi_gruppo_grafica(dir: String, nome: String) -> String:
	var radice := dir.path_join(nome)
	var pack := radice.path_join("tavolo")
	_scrivi(pack.path_join("table.json"), TESTO_TABLE)
	_scrivi(pack.path_join("manifest.json"), TESTO_MANIFEST)
	_scrivi(pack.path_join("parts/LeftFlipper.json"), '{"$type": "flipper", "center": {"x": 278.0, "y": 1803.0}, "flipper_radius_max": 130.0, "base_radius": 21.5, "start_angle": 121.0, "end_angle": 70.0, "visible": true, "enabled": true}')
	_scrivi(pack.path_join("parts/RightFlipper.json"), '{"$type": "flipper", "center": {"x": 596.0, "y": 1803.0}, "flipper_radius_max": 130.0, "base_radius": 21.5, "start_angle": -121.0, "end_angle": -70.0, "visible": true, "enabled": true}')
	# camera dall'alto: 952 x 2162 unità VPX tutto dentro l'immagine 500 x 1110
	var W := 500.0
	var H := 1110.0
	var vp := [2.0 / 952.0, 0.0, 0.0, 0.0, 0.0, -2.0 / 2162.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, -1.0, 1.0, 0.0, 1.0]
	_scrivi(radice.path_join("play2d.json"), JSON.stringify({"formato_versione": 1, "larghezza": W, "altezza": H,
		"camera": [0.0, 0.0, 100.0], "inv_vp": Array(ImportaCottura._inverti(vp)), "parti": []}))
	var dist := FileAccess.open(radice.path_join("distanza.bin"), FileAccess.WRITE)
	var zero := PackedByteArray()
	zero.resize(int(W * H) * 4)
	dist.store_buffer(zero)
	dist.close()
	var fondo := Image.create(int(W), int(H), false, Image.FORMAT_RGBA8)
	fondo.fill(Color(0.15, 0.25, 0.5))
	fondo.save_png(radice.path_join("fondo.png"))
	var pac := {"schema": "pinball-editor-2d/bake", "versione_schema": 1, "tavolo": "tavolo",
		"gruppo": {"nome": nome, "con_grafica": true, "tavolo_origine": "sintetico.vpz", "pezzi": ["LeftFlipper", "RightFlipper"]},
		"file": {}}
	_scrivi(radice.path_join("pacchetto.json"), JSON.stringify(pac))
	return radice


# ================================================================ T1
func _prova_t1(base: String) -> void:
	# pack PARZIALE (senza table.json: solo parts/, materials/, images/) + pacchetto.json col gruppo
	var parz := base.path_join("gruppo_parziale")
	_scrivi(parz.path_join("parts/Rampa1.json"), TESTO_RAMPA)
	_scrivi(parz.path_join("parts/Bumper1.json"), TESTO_BUMPER)
	_scrivi(parz.path_join("materials/Gomma.json"), TESTO_GOMMA)
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.9, 0.3, 0.2))
	DirAccess.make_dir_recursive_absolute(parz.path_join("images"))
	img.save_png(parz.path_join("images/tabella.png"))
	_scrivi(parz.path_join("images/tabella.json"), "{}")
	_scrivi(parz.path_join("pacchetto.json"), JSON.stringify({"schema": "pinball-editor-2d/bake", "versione_schema": 1,
		"gruppo": {"nome": "parziale", "con_grafica": false, "tavolo_origine": "kit.vpz", "pezzi": ["Rampa1", "Bumper1"]}, "file": {}}))
	var l1 := ImportaVPX.leggi(parz)
	_prova("T1: pack parziale SENZA table.json letto come gruppo (parziale, 2 pezzi, 1 materiale, 1 immagine)",
		bool(l1.get("ok", false)) and bool(l1.get("parziale", false)) and (l1["pezzi"] as Array).size() == 2
		and (l1["materiali"] as Dictionary).size() == 1 and (l1["immagini"] as Array).has("tabella.png")
		and str(l1.get("nome_gruppo", "")) == "parziale" and not bool(l1.get("con_grafica", true))
		and str((l1["gruppo"] as Dictionary).get("tavolo_origine", "")) == "kit.vpz"
		and str(l1.get("pack", "")) == parz, str(l1.get("gruppo", {})))
	_prova("T1: elenco pezzi del gruppo = nomi dei file (Bumper1, Rampa1)",
		(l1["pezzi"] as Array).map(func(x): return str(x.get("nome", ""))) == ["Bumper1", "Rampa1"])
	# TESTO PER TESTO: il testo di ogni file letto è IDENTICO a quello scritto (nessun arrotondamento di Godot)
	var testi: Dictionary = l1.get("testi", {})
	_prova("T1: i dizionari JSON dei pezzi sono uguali TESTO PER TESTO a quelli scritti (rampa e bumper)",
		str(testi.get("parts/Rampa1.json", "")) == TESTO_RAMPA and str(testi.get("parts/Bumper1.json", "")) == TESTO_BUMPER,
		"%s | %s" % [str(testi.get("parts/Rampa1.json", "")).substr(0, 80), str(testi.get("parts/Bumper1.json", "")).substr(0, 80)])
	_prova("T1: materiale e pacchetto letti testo per testo; nessun table.json inventato",
		str(testi.get("materials/Gomma.json", "")) == TESTO_GOMMA and not testi.has("table.json")
		and str(testi.get("pacchetto.json", "")) != "")
	_prova("T1: i numeri lunghi non si arrotondano (radius 1.512698, elasticità del materiale 0.654321 esatta)",
		float((l1["pezzi"] as Array)[1]["radius"]) == 1.512698
		and _vicino(float((l1["materiali"] as Dictionary)["Gomma"]["elasticity"]), 0.654321, 1.0e-12))
	# cartella di GRUPPO con il pack in tavolo/ (come la scrive VUPIICS): si legge dal suo pack
	var g := _scrivi_gruppo(base, "rampe_sintetiche")
	var l2 := ImportaVPX.leggi(g["radice"])
	_prova("T1: cartella gruppi/NOME con tavolo/ letta dal pack (table.json del tavolo, gruppo e nome del gruppo)",
		bool(l2.get("ok", false)) and not bool(l2.get("parziale", true))
		and str(l2.get("pack", "")) == str(g["pack"])
		and _vicino(float((l2["tavola"] as Dictionary).get("gravity", 0.0)), 2.345678901, 1.0e-12)
		and str(l2.get("nome_gruppo", "")) == "rampe_sintetiche" and not bool(l2.get("con_grafica", true))
		and (l2["pezzi"] as Array).size() == 2 and str((l2.get("testi", {}) as Dictionary).get("table.json", "")) == TESTO_TABLE)
	_prova("T1: i pezzi del gruppo letto da tavolo/ restano testo per testo",
		str((l2.get("testi", {}) as Dictionary).get("parts/Rampa1.json", "")) == TESTO_RAMPA)
	# lo stesso pack parziale dentro un FILE .vpz (zip): si legge uguale
	var vpz := base.path_join("parziale.vpz")
	var scritto := ImportaVPX.scrivi_vpz(parz, vpz)
	var l3 := ImportaVPX.leggi(vpz)
	_prova("T1: pack di gruppo in file .vpz letto uguale (parziale, 2 pezzi, testi identici)",
		scritto and bool(l3.get("ok", false)) and bool(l3.get("parziale", false)) and (l3["pezzi"] as Array).size() == 2
		and str((l3.get("testi", {}) as Dictionary).get("parts/Rampa1.json", "")) == TESTO_RAMPA
		and str(l3.get("nome_gruppo", "")) == "parziale", str(l3.get("messaggio", "")))
	# gruppo CON grafica: pacchetto.json dice con_grafica vero e c'è play2d.json
	var g5 := _scrivi_gruppo_grafica(base, "gruppo_grafica")
	var l4 := ImportaVPX.leggi(g5)
	_prova("T1: gruppo con grafica: con_grafica vero e cartella della grafica (play2d.json)",
		bool(l4.get("ok", false)) and bool(l4.get("con_grafica", false)) and str(l4.get("grafica", "")) == g5
		and str(l4.get("nome_gruppo", "")) == "gruppo_grafica" and str(l4.get("pack", "")) == g5.path_join("tavolo"))


# ================================================================ T2
## Collider del mondo C++ che soddisfano i filtri [{"i": indice, "v": valore, "eps": tolleranza}, {"tipo": N}].
func _componenti(f: FisicaVPX, filtri: Array) -> Array:
	var out: Array = []
	if f == null or f.mondo == null:
		return out
	for i in f.mondo.quanti():
		var r: PackedFloat32Array = f.mondo.leggi_collider(i)
		if r.size() < 14:
			continue
		var va := true
		for ft in filtri:
			if ft.has("tipo"):
				if int(roundf(r[7])) != int(ft["tipo"]):
					va = false
			elif not _vicino(r[int(ft["i"])], float(ft["v"]), float(ft.get("eps", 1.0e-4))):
				va = false
		if va:
			out.append(r)
	return out


func _prova_t2(base: String) -> void:
	var g := _scrivi_gruppo(base, "rampe_sintetiche")
	var q := ProgettoEditor.new()
	var r := q.esegui({"comando": "apri_gruppo", "file": g["radice"]})
	_prova("T2: gruppo aperto come tavolo nuovo (senza grafica), %d pezzi" % (int((q.desc.get("rampe", []) as Array).size()) + int((q.desc.get("bumper", []) as Array).size())),
		bool(r.get("ok", false)) and (q.desc["rampe"] as Array).size() == 1 and (q.desc["bumper"] as Array).size() == 1
		and (q.desc["muri"] as Array).size() == 1 and str(q.desc["muri"][0]["id"]) == "sponda"
		and (q.desc["palette"] as Array).is_empty(), str(r.get("messaggio", "")) if not bool(r.get("ok", false)) else "")
	_prova("T2: gruppo e crediti nel tavolo (nome «rampe_sintetiche», tavolo d'origine, attribuzione)",
		str((q.desc.get("gruppo_vpx", {}) as Dictionary).get("nome", "")) == "rampe_sintetiche"
		and str((q.desc.get("gruppo_vpx", {}) as Dictionary).get("tavolo_origine", "")) == "sintetico.vpz"
		and "Sintetico" in str((q.desc.get("attribuzione", {}) as Dictionary).get("riga", "")),
		str(q.desc.get("gruppo_vpx", {})))
	# campi nativi dei pezzi (dizionario del pezzo, nomi VUPIICS: regola E12)
	var rp: Dictionary = q.desc["rampe"][0]
	var bp: Dictionary = q.desc["bumper"][0]
	_prova("T2: campi nativi della rampa nel pezzo dell'editor (materiale, overwrite, elasticity, type, radius, pareti, hitEvent)",
		str(rp.get("physics_material", "")) == "Gomma" and rp.get("overwrite_physics", true) == false
		and _vicino(float(rp.get("elasticity", 0.0)), 0.7712345678, 1.0e-12) and int(rp.get("type", -1)) == 2
		and _vicino(float(rp.get("radius", 0.0)), 1.512698, 1.0e-12)
		and _vicino(float(rp.get("left_wall_height", 0.0)), 62.25, 1.0e-12)
		and rp.get("hitEvent", false) == true and str(rp.get("vpx", "")) == "Rampa1", str(rp.keys()))
	_prova("T2: campi nativi del bumper nel pezzo dell'editor (Force 7 → forza %.3f mm/s, threshold, scatter, height_scale, hit_event)" % float(bp.get("forza", 0.0)),
		_vicino(float(bp.get("forza", 0.0)), 7.0 * MM / 0.01, 1.0e-6) and _vicino(float(bp.get("threshold", 0.0)), 1.5, 1.0e-12)
		and _vicino(float(bp.get("scatter", 0.0)), 2.25, 1.0e-12) and _vicino(float(bp.get("height_scale", 0.0)), 90.0, 1.0e-12)
		and bool(bp.get("hit_event", false)) and str(bp.get("vpx", "")) == "Bumper1", str(bp))
	# materiali fisici e tavolo fisico del pack nel tavolo
	var mv: Array = q.desc.get("materiali_vpx", []) if q.desc.get("materiali_vpx") is Array else []
	var tf: Dictionary = q.desc.get("tavola_fisica_vpx", {}) if q.desc.get("tavola_fisica_vpx") is Dictionary else {}
	_prova("T2: materiali del pack in desc.materiali_vpx e tavolo fisico in desc.tavola_fisica_vpx",
		mv.size() == 1 and str(mv[0].get("nome", "")) == "Gomma" and _vicino(float(mv[0].get("elasticity", 0.0)), 0.654321, 1.0e-12)
		and _vicino(float(mv[0].get("friction", 0.0)), 0.4321, 1.0e-12) and _vicino(float(mv[0].get("scatter_angle", 0.0)), 6.5, 1.0e-12)
		and _vicino(float(tf.get("gravity", 0.0)), 2.345678901, 1.0e-12) and int(tf.get("physic_profile", -1)) == 1
		and _vicino(float(tf.get("glass_top_height", 0.0)), 294.1176452636719, 1.0e-12), str(mv) + " | " + str(tf))
	# i valori arrivano fino al mondo C++ (dati_motore → CaricaVPX.da_info → getter)
	var dati := TraduciEditor.dati_motore(q.desc)
	var f: FisicaVPX = CaricaVPX.da_info(dati, 0, true).get("fisica")
	var st: PackedFloat32Array = f.mondo.stato_tavolo() if f != null and f.mondo != null else PackedFloat32Array()
	_prova("T2: tavolo fisico del gruppo nel mondo C++ (profilo 10.9, difficoltà 0,2, attrito 0,075, elasticità 0,25, gravità 2,345678901)",
		st.size() == 16 and _vicino(st[0], 1.0) and _vicino(st[1], 0.20000000298023224, 1.0e-6)
		and _vicino(st[5], 0.07500000298023224, 1.0e-6) and _vicino(st[6], 0.25) and _vicino(st[10], 2.345678901, 1.0e-5), str(st))
	# la rampa ha overwrite_physics falso e materiale Gomma: nel mondo C++ valgono i valori del MATERIALE
	# (la rampa di VUPIICS non ha calo d'elasticità: il calo resta 0)
	var col_mat := _componenti(f, [{"i": 0, "v": 0.654321, "eps": 1.0e-5},
		{"i": 2, "v": 0.4321, "eps": 1.0e-4}, {"i": 3, "v": 6.5, "eps": 1.0e-3}, {"i": 4, "v": 2.5, "eps": 1.0e-4}])
	_prova("T2: la rampa del gruppo arriva al mondo C++ col MATERIALE (elasticità 0,654321, attrito 0,4321, dispersione 6,5°, soglia 2,5): %d collider" % col_mat.size(),
		col_mat.size() >= 1)
	var col_b := _componenti(f, [{"tipo": 5}, {"i": 3, "v": 2.25, "eps": 1.0e-3}, {"i": 13, "v": 90.0, "eps": 0.05}])
	var db: Array = (dati.get("fisica", {}) as Dictionary).get("bumper", [])
	_prova("T2: il bumper del gruppo arriva al mondo C++ (Force 7 VPU/VPT, soglia 1,5, dispersione 2,25°, altezza 90): %d collider, fisica %s" % [col_b.size(), str(db)],
		col_b.size() >= 1 and db.size() == 1 and _vicino(float(db[0].get("forza", 0.0)), 7.0, 1.0e-4)
		and _vicino(float(db[0].get("soglia", 0.0)), 1.5, 1.0e-4) and _vicino(float(db[0].get("dispersione_gradi", 0.0)), 2.25, 1.0e-4))
	# PROVA NEGATIVA: un secondo gruppo con altri valori dà altri numeri nel mondo C++
	var g2 := _scrivi_gruppo(base, "rampe_altre", false, 0.123456, 0.1111, 1.5, 12.0, 3.5, 8.0)
	var q2 := ProgettoEditor.new()
	var r2 := q2.esegui({"comando": "apri_gruppo", "file": g2["radice"]})
	var f2: FisicaVPX = CaricaVPX.da_info(TraduciEditor.dati_motore(q2.desc), 0, true).get("fisica")
	var col2 := _componenti(f2, [{"i": 0, "v": 0.123456, "eps": 1.0e-5}, {"i": 2, "v": 0.1111, "eps": 1.0e-4},
		{"i": 3, "v": 1.5, "eps": 1.0e-3}, {"i": 4, "v": 2.5, "eps": 1.0e-4}])
	var col2_vecchio := _componenti(f2, [{"i": 0, "v": 0.654321, "eps": 1.0e-4}])
	var colb2 := _componenti(f2, [{"tipo": 5}, {"i": 3, "v": 8.0, "eps": 1.0e-3}])
	_prova("T2 (prova negativa): materiali e bumper diversi → mondo C++ diverso (collider 0,123456: %d, 0,654321: %d, bumper scatter 8°: %d)" % [
		col2.size(), col2_vecchio.size(), colb2.size()],
		bool(r2.get("ok", false)) and col2.size() >= 1 and col2_vecchio.is_empty() and colb2.size() >= 1)


# ================================================================ T3
func _conta_pezzi(p: ProgettoEditor) -> int:
	var n := 0
	for k in ProgettoEditor.LISTE:
		n += (p.desc.get(k, []) as Array).size()
	return n


func _tutti_gli_id(p: ProgettoEditor) -> Array:
	var out: Array = []
	for k in ProgettoEditor.LISTE:
		for e in p.desc.get(k, []):
			if e is Dictionary and e.has("id"):
				out.append(str(e["id"]))
	return out


func _prova_t3(base: String) -> void:
	var g := _scrivi_gruppo(base, "rampe_sintetiche")
	var h := ProgettoEditor.new()
	h.esegui({"comando": "nuovo", "modello": "base", "nome": "Ospite"})
	h.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [120, 300]})
	var n0 := _conta_pezzi(h)
	var prima_rampe: int = (h.desc.get("rampe", []) as Array).size()
	var prima_bumper: int = (h.desc.get("bumper", []) as Array).size()
	var r := h.esegui({"comando": "inserisci_gruppo", "file": g["radice"], "pos": [300, 420]})
	var ids: Array = r.get("ids", [])
	_prova("T3: gruppo inserito nel tavolo esistente: %d → %d pezzi, id nuovi %s" % [n0, _conta_pezzi(h), str(ids)],
		bool(r.get("ok", false)) and _conta_pezzi(h) == n0 + 2 and ids.size() == 2
		and (h.desc["rampe"] as Array).size() == prima_rampe + 1 and (h.desc["bumper"] as Array).size() == prima_bumper + 1)
	var tutti := _tutti_gli_id(h)
	var unici := {}
	for x in tutti:
		unici[x] = true
	_prova("T3: tutti gli id del tavolo ospite sono unici (%d pezzi, %d id)" % [tutti.size(), unici.size()], unici.size() == tutti.size())
	# posizione: i due pezzi inseriti hanno il centro (media dei loro centri) sul punto chiesto
	var r_new: Dictionary = h.desc["rampe"][h.desc["rampe"].size() - 1]
	var b_new: Dictionary = h.desc["bumper"][h.desc["bumper"].size() - 1]
	var cen := (ProgettoEditor.centro("rampe", r_new) + ProgettoEditor.centro("bumper", b_new)) * 0.5
	_prova("T3: i pezzi del gruppo sono spostati sul punto chiesto (centro %.2f × %.2f contro 300 × 420)" % [cen.x, cen.y],
		cen.distance_to(Vector2(300, 420)) < 0.01)
	_prova("T3: i campi nativi viaggiano anche nell'inserimento (rampa: materiale/elasticity/radius, bumper: forza/threshold)",
		str(r_new.get("physics_material", "")) == "Gomma" and _vicino(float(r_new.get("radius", 0.0)), 1.512698, 1.0e-12)
		and _vicino(float(r_new.get("elasticity", 0.0)), 0.7712345678, 1.0e-12)
		and _vicino(float(b_new.get("forza", 0.0)), 7.0 * MM / 0.01, 1.0e-6) and _vicino(float(b_new.get("threshold", 0.0)), 1.5, 1.0e-12))
	var mvh: Array = h.desc.get("materiali_vpx", []) if h.desc.get("materiali_vpx") is Array else []
	_prova("T3: i materiali fisici del gruppo si aggiungono a quelli dell'ospite; il tavolo fisico dell'ospite non cambia",
		mvh.size() == 1 and str(mvh[0].get("nome", "")) == "Gomma" and not h.desc.has("tavola_fisica_vpx"))
	# un solo «annulla» toglie tutti i pezzi del gruppo
	h.esegui({"comando": "annulla"})
	_prova("T3: un solo annulla toglie tutti i pezzi del gruppo (%d → %d)" % [_conta_pezzi(h), n0],
		_conta_pezzi(h) == n0 and h.trova(str(ids[0])).is_empty() and h.trova(str(ids[1])).is_empty()
		and not h.desc.has("materiali_vpx"))
	h.esegui({"comando": "ripristina"})
	_prova("T3: ripristina rimette il gruppo", _conta_pezzi(h) == n0 + 2)
	# secondo inserimento: i nomi VPX non si ripetono (come ImportParts di VUPIICS)
	var r_due := h.esegui({"comando": "inserisci_gruppo", "file": g["radice"], "pos": [420, 500]})
	var vpx_visti := {}
	var doppioni := 0
	for k in ProgettoEditor.LISTE:
		for e in h.desc.get(k, []):
			if e is Dictionary and str(e.get("vpx", "")) != "":
				var vn := str(e["vpx"]).to_lower()
				if vpx_visti.has(vn):
					doppioni += 1
				vpx_visti[vn] = true
	_prova("T3: secondo inserimento → nomi VPX unici nel tavolo (doppioni %d, %d nomi)" % [doppioni, vpx_visti.size()],
		bool(r_due.get("ok", false)) and doppioni == 0 and vpx_visti.has("rampa1_2") and vpx_visti.has("bumper1_2"), str(vpx_visti.keys()))
	# salva e riapre: nessuna perdita di campi (confronto testo)
	var cart := base.path_join("tavolo_ospite.pinproj")
	DirAccess.make_dir_recursive_absolute(cart)
	var rsal := h.esegui({"comando": "salva", "cartella": cart})
	var h2 := ProgettoEditor.new()
	var ria := h2.apri(cart)
	var prima_t := var_to_str(h.pezzo(str(r_new["id"])))
	var dopo_t := var_to_str(h2.pezzo(str(r_new["id"])))
	var prima_b := var_to_str(h.pezzo(str(b_new["id"])))
	var dopo_b := var_to_str(h2.pezzo(str(b_new["id"])))
	_prova("T3: salva e riapre il .tavolo senza perdite di campi (rampa e bumper uguali TESTO PER TESTO)",
		bool(rsal.get("ok", false)) and bool(ria.get("ok", false)) and prima_t == dopo_t and prima_b == dopo_b
		and _vicino(float(h2.pezzo(str(b_new["id"])).get("forza", 0.0)), 7.0 * MM / 0.01, 1.0e-6)
		and str(h2.pezzo(str(r_new["id"])).get("physics_material", "")) == "Gomma",
		("%d/%d" % [prima_t.length(), dopo_t.length()]))


# ================================================================ T4
func _prova_t4(base: String) -> void:
	var g := _scrivi_gruppo(base, "rampe_sintetiche")
	var lib := base.path_join("libreria_temp")
	DirAccess.make_dir_recursive_absolute(lib)
	# salva il gruppo nella libreria (cartella temporanea)
	var q := ProgettoEditor.new()
	var rs := q.esegui({"comando": "elemento_salva", "gruppo": g["radice"], "nome": "rampe_lib", "cartella": lib})
	var file_vpz := lib.path_join("rampe_lib.vpz")
	var fvz := FileAccess.open(file_vpz, FileAccess.READ) if FileAccess.file_exists(file_vpz) else null
	var byte_vpz := fvz.get_length() if fvz != null else 0
	if fvz != null:
		fvz.close()
	_prova("T4: gruppo salvato in libreria come rampe_lib.vpz (%d byte)" % byte_vpz,
		bool(rs.get("ok", false)) and FileAccess.file_exists(file_vpz) and byte_vpz > 100)
	# elenco misto .elemento e .vpz
	var h := ProgettoEditor.new()
	h.esegui({"comando": "nuovo", "modello": "base", "nome": "Con pezzo"})
	var bid := str(h.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [150, 250]}).get("id", ""))
	var rp := h.esegui({"comando": "elemento_salva", "id": bid, "nome": "pezzo_prova", "cartella": lib})
	var el := h.esegui({"comando": "elementi_elenco", "cartella": lib})
	_prova("T4: elenco misto della libreria: .elemento e .vpz (%s)" % str(el.get("elementi", [])),
		bool(rp.get("ok", false)) and FileAccess.file_exists(lib.path_join("pezzo_prova.elemento"))
		and (el.get("elementi", []) as Array) == ["pezzo_prova", "rampe_lib"], str(el))
	# reinserisce il gruppo .vpz in un SECONDO tavolo sintetico
	var h2 := ProgettoEditor.new()
	h2.esegui({"comando": "nuovo", "modello": "base", "nome": "Secondo"})
	var n0 := _conta_pezzi(h2)
	var ri := h2.esegui({"comando": "elemento_inserisci", "nome": "rampe_lib", "pos": [320, 380], "cartella": lib})
	_prova("T4: gruppo .vpz reinserito in un altro tavolo (%d → %d pezzi)" % [n0, _conta_pezzi(h2)],
		bool(ri.get("ok", false)) and _conta_pezzi(h2) == n0 + 2 and (h2.desc["rampe"] as Array).size() == 1
		and (h2.desc["bumper"] as Array).size() == 1, str(ri.get("messaggio", "")))
	var rr: Dictionary = h2.desc["rampe"][0]
	var bb: Dictionary = h2.desc["bumper"][0]
	_prova("T4: pezzi e campi uguali al gruppo di partenza (rampa: materiale/radius/type, bumper: forza/threshold/scatter)",
		str(rr.get("physics_material", "")) == "Gomma" and _vicino(float(rr.get("radius", 0.0)), 1.512698, 1.0e-12)
		and int(rr.get("type", -1)) == 2 and _vicino(float(bb.get("forza", 0.0)), 7.0 * MM / 0.01, 1.0e-6)
		and _vicino(float(bb.get("threshold", 0.0)), 1.5, 1.0e-12) and _vicino(float(bb.get("scatter", 0.0)), 2.25, 1.0e-12), str(bb))
	# anche il pezzo singolo .elemento si reinserisce come prima
	var ri2 := h2.esegui({"comando": "elemento_inserisci", "nome": "pezzo_prova", "pos": [200, 600], "cartella": lib})
	_prova("T4: il pezzo singolo .elemento continua a inserirsi dalla stessa libreria", bool(ri2.get("ok", false)) and h2.trova(str(ri2.get("id", ""))).size() == 2)
	# togli dalla libreria: via il file .vpz (senza Cestino: prova in cartella temporanea)
	DirAccess.remove_absolute(file_vpz)
	var el2 := h.esegui({"comando": "elementi_elenco", "cartella": lib})
	_prova("T4: tolto il .vpz l'elenco resta col solo .elemento", (el2.get("elementi", []) as Array) == ["pezzo_prova"])


# ================================================================ T5
func _prova_t5(base: String) -> void:
	var dir := _scrivi_gruppo_grafica(base, "gruppo_grafica")
	var q := ProgettoEditor.new()
	var r := q.esegui({"comando": "apri_gruppo", "file": dir})
	_prova("T5: gruppo CON grafica aperto come tavolo nuovo (2 palette, fondo cotto, grafica cotta, aspetto piatto)",
		bool(r.get("ok", false)) and (q.desc["palette"] as Array).size() == 2
		and str(q.desc.get("fondo", "")) == "fondo_tavolo" and bool(q.desc.get("grafica_cotta", false))
		and str(q.desc.get("aspetto", "")) == "piatto"
		and bool((q.desc.get("gruppo_vpx", {}) as Dictionary).get("con_grafica", false)), str(r.get("messaggio", "")))
	_prova("T5: la grafica cotta del gruppo è nel tavolo (fondo_tavolo fra le immagini)", (q.desc.get("immagini", {}) as Dictionary).has("fondo_tavolo"))
	# inserimento in un tavolo esistente: RIFIUTATO con messaggio chiaro e nessuna modifica al tavolo ospite
	var h := ProgettoEditor.new()
	h.esegui({"comando": "nuovo", "modello": "base", "nome": "Ospite"})
	var prima := var_to_str(h.desc)
	var ri := h.esegui({"comando": "inserisci_gruppo", "file": dir, "pos": [300, 500]})
	_prova("T5: inserimento di un gruppo con grafica cotta rifiutato con messaggio chiaro, tavolo intatto",
		not bool(ri.get("ok", true)) and "grafica cotta" in str(ri.get("messaggio", "")).to_lower()
		and var_to_str(h.desc) == prima, str(ri.get("messaggio", "")))
	# T5b: un gruppo CON grafica di soli pezzi (nessuna paletta: es. rampe) si apre lo stesso con la sua cottura
	var dir_r := _scrivi_gruppo_grafica(base, "gruppo_grafica_rampe")
	# il pack di questo gruppo è di soli pezzi (una rampa, nessuna paletta) — la grafica finta resta la stessa
	DirAccess.remove_absolute(dir_r.path_join("tavolo/parts/LeftFlipper.json"))
	DirAccess.remove_absolute(dir_r.path_join("tavolo/parts/RightFlipper.json"))
	_scrivi(dir_r.path_join("tavolo/parts/Rampa1.json"), TESTO_RAMPA)
	var q_r := ProgettoEditor.new()
	var rr5 := q_r.esegui({"comando": "apri_gruppo", "file": dir_r})
	_prova("T5b: gruppo con grafica SENZA palette (solo rampe) aperto col fondo cotto (grafica_cotta, aspetto piatto)",
		bool(rr5.get("ok", false)) and (q_r.desc["palette"] as Array).is_empty() and (q_r.desc["rampe"] as Array).size() == 1
		and str(q_r.desc.get("fondo", "")) == "fondo_tavolo" and bool(q_r.desc.get("grafica_cotta", false))
		and not ("NON importata" in str(rr5.get("messaggio", ""))), str(rr5.get("messaggio", "")))
	# e da un .vpz della libreria: il gruppo salvato dalla cartella con grafica è il solo pack → si inserisce (senza grafica)
	var lib := base.path_join("libreria_t5")
	DirAccess.make_dir_recursive_absolute(lib)
	var rl := q.esegui({"comando": "elemento_salva", "gruppo": dir, "nome": "gruppo_grafica_lib", "cartella": lib})
	var ri2 := h.esegui({"comando": "elemento_inserisci", "nome": "gruppo_grafica_lib", "pos": [300, 500], "cartella": lib})
	_prova("T5: il pack del gruppo salvato in libreria (.vpz) si inserisce senza grafica cotta (2 palette in più)",
		bool(rl.get("ok", false)) and bool(ri2.get("ok", false)) and (h.desc["palette"] as Array).size() == 4, str(ri2.get("messaggio", "")))
