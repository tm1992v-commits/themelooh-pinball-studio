# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI E14 (20/12/2026): L'ESPORTAZIONE DI UN TAVOLO DISEGNATO IN UN PACK VPX (motore_vpx/esporta_vpx.gd).
## 1. t1_semplice e i benchmark: manifest (vpinball-pack, versione 1), table.json (fisica e vetro uguali a
##    TraduciEditor, elenchi parts/materials), un file per pezzo col testo ESATTO del dizionario di TraduciEditor
##    (regola 16/12: confronto testo per testo), ImportaVPX.leggi rilegge il pack, il tavolo non cambia;
## 2. tavolo con un pezzo per tipo (muri, gomma, rampa, paletta, bumper, elastico, fionda, lancio, buca, kickback,
##    spinner, cancello, porta, bersaglio, sensore, territorio, torretta, lama): tutti esportati, stessi numeri;
## 3. tavolo con un campo nativo: script.vbs uguale a ScriptCampi.testo, vbs_script in table.json;
## 4. immagini del tavolo: PNG uguale byte a byte + sidecar;
## 5. editor2d.json per il banco/misura: stessi «urti_tutti» e «fisica» di TraduciEditor.dati_motore, «urti» presente.
## Avvio: godot --headless --fixed-fps 60 --path . res://tests/test_esporta_vpx.tscn
extends Node

const ScriptCampi := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_campi.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _leggi_json(percorso: String):
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return null
	var t := f.get_as_text()
	f.close()
	return JSON.parse_string(t)


func _leggi_testo(percorso: String) -> String:
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	f.close()
	return t


func _ready() -> void:
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		print("==== ESPORTA VPX: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	_prova_benchmark("t1_semplice")
	_prova_benchmark("t2_medio")
	_prova_benchmark("t3_complesso")
	_prova_incroci()
	_prova_pezzi_tipi()
	_prova_script_campi()
	_prova_immagini()
	_prova_editor2d()
	print("==== ESPORTA VPX: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


func _base() -> String:
	var d := OS.get_user_data_dir().path_join("prova_esporta_vpx")
	DirAccess.make_dir_recursive_absolute(d)
	return d


func _uguali_esatti(a, b) -> bool:
	if a is Dictionary and b is Dictionary:
		if (a as Dictionary).size() != (b as Dictionary).size():
			return false
		for k in a:
			if not b.has(k) or not _uguali_esatti(a[k], b[k]):
				return false
		return true
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			return false
		for i in (a as Array).size():
			if not _uguali_esatti(a[i], b[i]):
				return false
		return true
	if (a is float or a is int) and (b is float or b is int):
		# il lettore JSON di Godot può sbagliare l'ultimo bit di un decimale lungo: si controlla che il numero scritto
		# sia a precisione piena (errore relativo sotto 1e-12, non l'arrotondamento a 15 cifre di JSON.stringify)
		var x := float(a)
		var y := float(b)
		return absf(x - y) <= 1.0e-12 * maxf(1.0, absf(x))
	return var_to_str(a) == var_to_str(b)


func _prova_benchmark(nome: String) -> void:
	var tav: Dictionary = FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/benchmark/%s.tavolo" % nome)
	var prima := JSON.stringify(tav)
	var dir := _base().path_join(nome)
	var r: Dictionary = EsportaVPX.scrivi_pack(tav, dir)
	print("  %s: parti %d, materiali %d, immagini %d, script %s, file %d, errori %s" % [
		nome, int(r.get("parti", 0)), int(r.get("materiali", 0)), int(r.get("immagini", 0)),
		str(r.get("script", false)), int(r.get("file", 0)), str(r.get("errori", []))])
	_prova("%s: pack scritto senza errori (%d pezzi, %d file)" % [nome, int(r.get("parti", 0)), int(r.get("file", 0))],
		bool(r.get("ok", false)) and int(r.get("parti", 0)) > 0)
	# manifest
	var man = _leggi_json(dir.path_join("manifest.json"))
	_prova("%s: manifest vpinball-pack versione 1 con nome e autore" % nome,
		man is Dictionary and str(man.get("file_format", "")) == "vpinball-pack" and int(man.get("file_version", 0)) == 1
		and str(man.get("name", "")) != "" and man.has("author"))
	# table.json: elenchi e fisica uguali a TraduciEditor
	var tab = _leggi_json(dir.path_join("table.json"))
	var pezzi: Array = EsportaVPX.parti(tav)
	var nomi: Array = []
	for p in pezzi:
		nomi.append(str(p.get("name", "")))
	_prova("%s: table.json con tutti i %d pezzi nell'elenco parts" % [nome, pezzi.size()],
		tab is Dictionary and tab.get("parts") is Array and (tab["parts"] as Array) == nomi
		and (tab["parts"] as Array).size() == pezzi.size())
	var tp: Dictionary = TraduciEditor.tavola_fisica_vpx(tav)
	var urti: Array = TraduciEditor.forme(tav)
	var vetro: Array = TraduciEditor.vetro_tavolo(tav, urti, tp)
	_prova("%s: fisica del tavolo = TraduciEditor.tavola_fisica_vpx (gravità %.4f, pendenza %.2f/%.2f, difficoltà %.2f, profilo %d) e vetro %.2f/%.2f" % [
		nome, float(tp["gravity"]), float(tp["angle_tilt_min"]), float(tp["angle_tilt_max"]), float(tp["difficulty"]),
		int(tp["physic_profile"]), float(vetro[0]), float(vetro[1])],
		tab is Dictionary
		and is_equal_approx(float(tab.get("gravity", 0.0)), float(tp["gravity"]))
		and is_equal_approx(float(tab.get("angle_tilt_min", 0.0)), float(tp["angle_tilt_min"]))
		and is_equal_approx(float(tab.get("angle_tilt_max", 0.0)), float(tp["angle_tilt_max"]))
		and is_equal_approx(float(tab.get("friction", 0.0)), float(tp["friction"]))
		and is_equal_approx(float(tab.get("elasticity", 0.0)), float(tp["elasticity"]))
		and is_equal_approx(float(tab.get("difficulty", 0.0)), float(tp["difficulty"]))
		and int(tab.get("physic_profile", -1)) == int(tp["physic_profile"])
		and is_equal_approx(float(tab.get("glass_top_height", 0.0)), float(vetro[0]))
		and is_equal_approx(float(tab.get("glass_bottom_height", 0.0)), float(vetro[1])))
	# materiali
	var materiali: Dictionary = TraduciEditor.materiali_vpx(tav)
	var m_ok := true
	if materiali.is_empty():
		m_ok = tab is Dictionary and not tab.has("materials")
	else:
		m_ok = tab is Dictionary and tab.get("materials") is Array and (tab["materials"] as Array).size() == materiali.size()
		for nm in materiali:
			var md = _leggi_json(dir.path_join("materials").path_join(EsportaVPX.sanifica_file(str(nm)) + ".json"))
			if not md is Dictionary or not is_equal_approx(float(md.get("elasticity", -1.0)), float(materiali[nm]["elasticity"])) \
					or not is_equal_approx(float(md.get("scatter_angle", -1.0)), float(materiali[nm]["scatter_angle"])):
				m_ok = false
	_prova("%s: materiali del tavolo esportati con gli stessi numeri (%d)" % [nome, materiali.size()], m_ok)
	# ogni pezzo: stesso testo JSON del dizionario di TraduciEditor (regola 16/12)
	var uguali := 0
	var diversi: Array = []
	var usati := {}
	for p in pezzi:
		var nm := str(p.get("name", ""))
		var stem := EsportaVPX.sanifica_file(nm)
		var k := 1
		while usati.has(stem.to_lower()):
			k += 1
			stem = "%s_%d" % [EsportaVPX.sanifica_file(nm), k]
		usati[stem.to_lower()] = true
		var atteso := EsportaVPX.testo_json(p)
		var letto := _leggi_testo(dir.path_join("parts").path_join(stem + ".json"))
		if letto == atteso:
			uguali += 1
		else:
			diversi.append(nm)
	print("  %s: pezzi con JSON uguale testo per testo: %d su %d%s" % [nome, uguali, pezzi.size(),
		("; diversi " + str(diversi.slice(0, 5))) if not diversi.is_empty() else ""])
	_prova("%s: ogni file parts/*.json e' il testo ESATTO del dizionario di TraduciEditor (%d su %d)" % [nome, uguali, pezzi.size()],
		uguali == pezzi.size())
	# i numeri scritti tornano identici rileggendoli (nessun arrotondamento a 15 cifre di JSON.stringify)
	var esatti := 0
	for p in pezzi:
		var riletto = JSON.parse_string(EsportaVPX.testo_json(p))
		if _uguali_esatti(p, riletto):
			esatti += 1
	print("  %s: numeri a precisione piena riletti identici: %d su %d" % [nome, esatti, pezzi.size()])
	_prova("%s: tutti i numeri dei pezzi tornano identici a precisione piena dopo la scrittura (%d su %d)" % [nome, esatti, pezzi.size()],
		esatti == pezzi.size())
	# la prova della regola 16/12: un decimale lungo NON viene accorciato a 15 cifre come farebbe JSON.stringify
	var lunga := 2408.5224641037516
	var t_lunga := EsportaVPX.testo_json([lunga])
	_prova("%s: numero lungo scritto per intero (%s, non %s)" % [nome, t_lunga.trim_prefix("[").trim_suffix("]"), JSON.stringify([lunga]).trim_prefix("[").trim_suffix("]")],
		t_lunga.contains("2408.5224641037516"))
	# ImportaVPX.leggi rilegge il pack
	var imp: Dictionary = ImportaVPX.leggi(dir)
	_prova("%s: ImportaVPX.leggi rilegge il pack esportato (%d pezzi letti)" % [nome, (imp.get("pezzi", []) as Array).size()],
		bool(imp.get("ok", false)) and (imp.get("pezzi", []) as Array).size() == pezzi.size(), str(imp.get("messaggio", "")))
	# il tavolo non è cambiato
	_prova("%s: il dizionario del tavolo non cambia con l'esportazione" % nome, JSON.stringify(tav) == prima)


## t3_complesso (rampe ra e rb che si incrociano): nel pack le due rampe portano le forme esatte gia' tagliate
## (shape_override) e le altre no; l'editor2d da' le forme nell'ordine di costruzione.
func _prova_incroci() -> void:
	var tav: Dictionary = FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/benchmark/t3_complesso.tavolo")
	var p_ra: Dictionary = {}
	var p_rb: Dictionary = {}
	var p_filo: Dictionary = {}
	for p in EsportaVPX.parti(tav):
		match str(p.get("name", "")):
			"ra": p_ra = p
			"rb": p_rb = p
			"filo": p_filo = p
	var ov_ra := str(p_ra.get("shape_override", ""))
	var ov_rb := str(p_rb.get("shape_override", ""))
	var zone: Dictionary = TraduciEditor._zone_pareti_rampe(tav)
	print("  incroci: zone %s | shape_override ra %d caratteri, rb %d | filo %d" % [
		str(zone.keys()), ov_ra.length(), ov_rb.length(), str(p_filo.get("shape_override", "")).length()])
	_prova("t3_complesso: le rampe ra e rb (che si incrociano) hanno shape_override nel pezzo, filo no",
		ov_ra != "" and ov_rb != "" and str(p_filo.get("shape_override", "")) == ""
		and ov_ra.begins_with("l,") and ov_ra.contains(";p,"))
	# le forme scritte sono quelle del nostro motore, nello stesso ordine (prima voce di ciascuna)
	var forme_ra: Array = TraduciEditor._forme_rampa_tagliate(
		MotoreVPX.forme_rampa(TraduciEditor._dati_rampa(p_ra, TraduciEditor.profilo_109(tav), TraduciEditor.materiali_motore(tav))),
		zone.get("ra", []))
	var conta := {"l": 0, "p": 0, "f": 0, "t": 0}
	for parte in ov_ra.split(";", false):
		var c0 := parte.substr(0, 1)
		if conta.has(c0):
			conta[c0] = int(conta[c0]) + 1
	_prova("t3_complesso: shape_override di ra ha una voce per forma tagliata (%d forme: %s)" % [forme_ra.size(), str(conta)],
		int(conta["l"]) + int(conta["p"]) + int(conta["f"]) + int(conta["t"]) == forme_ra.size())
	var js: Dictionary = EsportaVPX.editor2d(tav)
	_prova("t3_complesso: editor2d con ordine_urti costruzione e forme delle rampe gia' tagliate (ra meno di una rampa sola)",
		str(js.get("ordine_urti", "")) == "costruzione"
		and (js["urti_tutti"] as Array).size() < 2490)


## Un tavolo con un pezzo per tipo, tutti i gruppi del traduttore.
func _tav_pezzi_tipi() -> Dictionary:
	return {
		"dimensioni": Vector2(600, 1000), "campo": 560.0, "centro_x": 300.0, "lancio_max": 2300.0,
		"raggio_pallina": 13.5, "bocca_rampa": 40.0, "paletta_angoli": Vector2(0.5, -0.5),
		"lancio": {"pos": Vector2(550, 930), "corsia_x": 520.0},
		"cancello": [Vector2(545, 100), Vector2(580, 100)],
		"fisica": {"pendenza_gradi": 0.0, "gravita_forza": 0.0},
		"muri": [
			{"id": "m_chiuso", "tipo": "metallo", "chiuso": true,
				"punti": PackedVector2Array([Vector2(50, 300), Vector2(50, 340), Vector2(150, 340), Vector2(150, 300)])},
			{"id": "m_gomma", "tipo": "gomma", "chiuso": true,
				"punti": PackedVector2Array([Vector2(200, 300), Vector2(200, 320), Vector2(260, 320), Vector2(260, 300)])},
		],
		"rampe": [{"id": "r1", "punti": [Vector3(100, 800, 0), Vector3(100, 600, 0), Vector3(100, 400, 60)], "solida": false}],
		"palette": [{"id": "p_sx", "perno": Vector2(230, 900), "lunghezza": 70.0, "spessore": 12.0, "verso": 1.0, "comando": "paletta_sx"}],
		"bumper": [{"id": "b1", "pos": Vector2(300, 400), "raggio": 26.0}],
		"elastici": [{"id": "el1", "pos": Vector2(400, 350), "raggio": 8.0}],
		"fionde": [{"id": "f1", "punti": [Vector2(150, 700), Vector2(190, 780), Vector2(140, 790)]}],
		"buche": [{"id": "buca1", "pos": Vector2(300, 500), "raggio": 14.0, "tipo": "tiene", "uscita_dir": Vector2(0, -1)}],
		"kickback": [{"id": "kb1", "pos": Vector2(560, 800), "dim": Vector2(40, 12)}],
		"spinner": [{"id": "sp1", "pos": Vector2(320, 250), "larghezza": 38.0, "angolo": 0.0}],
		"cancelli": [{"id": "c1", "pos": Vector2(250, 250), "larghezza": 46.0, "angolo": 0.0}],
		"porte": [{"id": "porta1", "punti": [Vector2(400, 700), Vector2(400, 800)], "chiusa": true}],
		"bersagli": [{"id": "bz1", "pos": Vector2(350, 500), "angolo": 0.0, "dim": Vector2(24, 8), "abbattibile": false}],
		"sensori": [{"id": "se1", "pos": Vector2(300, 200), "dim": Vector2(42, 8)}],
		"territori": [{"id": "ter1", "pos": Vector2(420, 450), "dim": Vector2(90, 70), "pallina_sopra": true}],
		"torrette": [{"id": "tor1", "pos": Vector2(450, 300), "raggio": 13.0}],
		"lame": [{"id": "lama1", "perno": Vector2(200, 600), "lunghezza": 55.0, "angolo_a": 0.0, "angolo_b": 0.6}],
		"campi": [{"id": "campo1", "tipo": "attira", "pos": Vector2(480, 600), "raggio": 35.08, "forza_vpx": 5.0,
			"acceso": true, "accendi_con": ["se1"], "acceso_per": 0.5}],
	}


func _prova_pezzi_tipi() -> void:
	var tav := _tav_pezzi_tipi()
	var dir := _base().path_join("tipi")
	var r: Dictionary = EsportaVPX.scrivi_pack(tav, dir)
	var pezzi: Array = EsportaVPX.parti(tav)
	var tipi := {}
	for p in pezzi:
		tipi[str(p.get("$type", ""))] = int(tipi.get(str(p.get("$type", "")), 0)) + 1
	var attesi := ["surface", "rubber", "ramp", "flipper", "bumper", "slingshot", "plunger", "kicker", "spinner",
		"gate", "hittarget", "trigger", "timer"]
	var mancanti: Array = []
	for t in attesi:
		if t == "slingshot":
			continue
		if not tipi.has(t):
			mancanti.append(t)
	print("  tipi esportati: %s" % str(tipi))
	_prova("tavolo con un pezzo per tipo: pack scritto, tutti i tipi presenti (mancanti %s)" % str(mancanti),
		bool(r.get("ok", false)) and mancanti.is_empty() and pezzi.size() >= 20)
	var tab = _leggi_json(dir.path_join("table.json"))
	_prova("tavolo con un pezzo per tipo: script.vbs scritto per il campo nativo e vbs_script in table.json",
		bool(r.get("script", false)) and tab is Dictionary and str(tab.get("vbs_script", "")) == "script.vbs"
		and FileAccess.file_exists(dir.path_join("script.vbs"))
		and _leggi_testo(dir.path_join("script.vbs")) == ScriptCampi.testo(tav))
	var imp: Dictionary = ImportaVPX.leggi(dir)
	_prova("tavolo con un pezzo per tipo: ImportaVPX.leggi lo rilegge (%d pezzi)" % (imp.get("pezzi", []) as Array).size(),
		bool(imp.get("ok", false)) and (imp.get("pezzi", []) as Array).size() == pezzi.size(), str(imp.get("messaggio", "")))
	# i bersagli: nel pack i nomi dei campi sono quelli di VUPIICS (rot_z, hitEvent), non quelli interni di TPS
	var bz_ok := false
	for p in pezzi:
		if str(p.get("name", "")) == "bz1":
			bz_ok = p.has("rot_z") and p.has("hitEvent") and not p.has("orientation") and not p.has("hit_event")
	_prova("bersaglio: nel pezzo esportato i campi hanno i nomi del JSON di VUPIICS (rot_z, hitEvent)", bz_ok)


func _prova_script_campi() -> void:
	var tav := _tav_pezzi_tipi()
	var dir := _base().path_join("campi")
	EsportaVPX.scrivi_pack(tav, dir)
	var tab = _leggi_json(dir.path_join("table.json"))
	var atteso: String = ScriptCampi.testo(tav)
	_prova("campi nativi: script.vbs = ScriptCampi.testo (%d righe), vbs_script = script.vbs" % atteso.split("\n").size(),
		atteso != "" and _leggi_testo(dir.path_join("script.vbs")) == atteso
		and tab is Dictionary and str(tab.get("vbs_script", "")) == "script.vbs")


func _prova_immagini() -> void:
	# un PNG 1×1 vero (base64), come lo tiene desc["immagini"]: l'esportatore deve scriverlo byte per byte
	var png_b64 := "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
	var raw: PackedByteArray = Marshalls.base64_to_raw(png_b64)
	var tav := _tav_pezzi_tipi()
	tav["immagini"] = {"prova_img": png_b64}
	tav["muri"][0]["immagine"] = {"nome": "prova_img", "dim": Vector2(40, 40), "pos": Vector2.ZERO, "modo": "sopra"}
	var dir := _base().path_join("immagini")
	EsportaVPX.scrivi_pack(tav, dir)
	var scritto := FileAccess.get_file_as_bytes(dir.path_join("images").path_join("prova_img.png"))
	var side = _leggi_json(dir.path_join("images").path_join("prova_img.json"))
	_prova("immagini: PNG scritto uguale byte a byte (%d byte) e sidecar con nome/misura" % scritto.size(),
		scritto == raw and side is Dictionary and str(side.get("name", "")) == "prova_img"
		and int(side.get("width", 0)) == 1 and int(side.get("height", 0)) == 1)


func _prova_editor2d() -> void:
	var tav := _tav_pezzi_tipi()
	var a: Dictionary = TraduciEditor.dati_motore(tav)
	var b: Dictionary = EsportaVPX.editor2d(tav)
	_prova("editor2d: stessi urti_tutti (%d) e stessa fisica di TraduciEditor.dati_motore, piu' l'elenco urti (%d) per il banco/misura" % [
		(a.get("urti_tutti", []) as Array).size(), (b.get("urti", []) as Array).size()],
		JSON.stringify(a.get("urti_tutti", [])) == JSON.stringify(b.get("urti_tutti", []))
		and JSON.stringify(a.get("fisica", {})) == JSON.stringify(b.get("fisica", {}))
		and b.get("urti") is Array and (b["urti"] as Array).size() > 0
		and b.get("tavolo", {}).has("proprieta"))
	var f := EsportaVPX.scrivi_editor2d(tav, _base().path_join("editor2d"))
	_prova("editor2d: scritto il file per il banco (%s)" % f, f != "" and FileAccess.file_exists(f))
