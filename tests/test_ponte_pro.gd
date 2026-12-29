# SPDX-License-Identifier: GPL-3.0-or-later
## Prova MP19: il ponte della modalità PRO — prepara (copia pack, cuoci, apri cottura, salva .pinproj), cache,
## ricottura dopo una modifica. Il gioco e l'esportazione NON si lanciano qui.
extends Node

const Doc := preload("res://addons/themelooh_pinball_studio/editor_pro/documento_pro.gd")
const MODELLO := "res://addons/themelooh_pinball_studio/editor_pro/modello"
const COTTURA := "user://pro/nuovo/cottura"

var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

## Tutti i file della cartella: percorso relativo -> md5:dimensione.
func _foto(p: String, base := "") -> Dictionary:
	var out := {}
	var d := DirAccess.open(p)
	if d == null:
		return out
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if n != "." and n != "..":
			var q := p.path_join(n)
			var rel := n if base == "" else base.path_join(n)
			if d.current_is_dir():
				out.merge(_foto(q, rel))
			else:
				out[rel] = str(FileAccess.get_md5(q)) + ":" + str(FileAccess.get_file_as_bytes(q).size())
		n = d.get_next()
	d.list_dir_end()
	return out

func _centro_bumper(file: String) -> Vector2:
	if not FileAccess.file_exists(file):
		return Vector2(-1, -1)
	var dati = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not (dati is Dictionary):
		return Vector2(-1, -1)
	var elementi = (dati as Dictionary).get("elementi", [])
	if not (elementi is Array):
		return Vector2(-1, -1)
	for e in elementi:
		if e is Dictionary and str(e.get("nome", "")) == "Bumper1":
			var pr: Dictionary = (e as Dictionary).get("proprieta", {})
			return Vector2(float(pr.get("X", -1.0)), float(pr.get("Y", -1.0)))
	return Vector2(-1, -1)

func _ready() -> void:
	await _corpo()
	print("==== PONTE PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)

func _corpo() -> void:
	var modello := ProjectSettings.globalize_path(MODELLO)
	var foto_prima := _foto(modello)
	var doc: DocumentoPro = Doc.new()
	var e: String = doc.nuovo(MODELLO)
	_prova("0) modello aperto", e == "", e)
	if e != "":
		return
	var cartella_prima := doc.cartella
	var ponte := PontePro.new()
	add_child(ponte)
	# 1) prepara riesce e il .tavolo c'è
	var r1: Dictionary = await ponte.prepara(doc)
	_prova("1a) prepara riesce", bool(r1.get("ok", false)), str(r1.get("messaggio", "")))
	var tavolo := str(r1.get("tavolo", ""))
	_prova("1b) il .tavolo c'è", tavolo != "" and FileAccess.file_exists(tavolo), tavolo)
	# 2) il progetto è un tavolo che il motore VPX può usare
	var p: ProgettoEditor = r1.get("progetto", null)
	_prova("2) TavoloVPX.possibile(progetto.desc)", p != null and TavoloVPX.possibile(p.desc), "" if p == null else "desc vuota")
	# 3) seconda prepara senza modifiche: non ricuoce
	var t0 := Time.get_ticks_msec()
	var r2: Dictionary = await ponte.prepara(doc)
	var dt := Time.get_ticks_msec() - t0
	_prova("3a) seconda prepara riesce", bool(r2.get("ok", false)), str(r2.get("messaggio", "")))
	_prova("3b) seconda prepara in meno di 50 ms", dt < 50, "%d ms" % dt)
	# 4) spostato un bumper: si ricuoce e il centro è quello nuovo
	doc.imposta(["Bumper1"], "center", {"x": 420.0, "y": 500.0})
	_prova("4a) bumper spostato", doc.modificato and doc.versione >= 1, "mod=%s ver=%d" % [str(doc.modificato), doc.versione])
	var mod_prima := doc.modificato
	var cart_prima := doc.cartella
	var r3: Dictionary = await ponte.prepara(doc)
	_prova("4b) si ricuoce", bool(r3.get("ok", false)), str(r3.get("messaggio", "")))
	var c := _centro_bumper(ProjectSettings.globalize_path(COTTURA).path_join("editor2d.json"))
	_prova("4c) nel nuovo editor2d.json il centro è quello nuovo",
		absf(c.x - 420.0) < 0.001 and absf(c.y - 500.0) < 0.001, str(c))
	# 5) il documento non è stato toccato
	_prova("5) doc.modificato e doc.cartella uguali a prima",
		doc.modificato == mod_prima and doc.cartella == cart_prima,
		"mod=%s/%s cart='%s'/'%s'" % [str(doc.modificato), str(mod_prima), doc.cartella, cart_prima])
	_prova("5b) doc.cartella era vuota come dopo nuovo()", cartella_prima == "" and doc.cartella == "", doc.cartella)
	# 6) la cartella modello non è cambiata
	var foto_dopo := _foto(modello)
	_prova("6) la cartella modello non è cambiata", foto_dopo == foto_prima,
		"%d file prima, %d dopo" % [foto_prima.size(), foto_dopo.size()])
	# 7) aperto un altro pack nello STESSO documento: prepara ricuoce e il .tavolo è quello nuovo
	var doc2: DocumentoPro = Doc.new()
	var e2: String = doc2.nuovo(MODELLO)
	var nuovo_bumper: String = doc2.aggiungi("bumper", Vector2(333.0, 444.0)) if e2 == "" else ""
	var pack2 := ProjectSettings.globalize_path("user://prova_ponte/pack2")
	var es: String = doc2.salva_copia(pack2) if nuovo_bumper != "" else "non creato"
	var md5_prima := FileAccess.get_md5(tavolo)
	var e7: String = doc.apri(pack2) if es == "" else es
	_prova("7a) altro pack (copia con un bumper in più) aperto nello stesso documento",
		e7 == "" and nuovo_bumper != "", "e=%s bumper=%s" % [e7, nuovo_bumper])
	var r7: Dictionary = await ponte.prepara(doc)
	var t7 := str(r7.get("tavolo", ""))
	var testo7 := FileAccess.get_file_as_string(t7) if t7 != "" else ""
	_prova("7b) prepara ricuoce e il .tavolo è quello nuovo",
		bool(r7.get("ok", false)) and t7 != "" and t7 != tavolo and FileAccess.file_exists(t7)
		and FileAccess.get_md5(t7) != md5_prima and testo7.findn(nuovo_bumper) >= 0,
		"ok=%s tavolo=%s md5=%s trovato=%s" % [str(r7.get("ok", false)), t7,
			str(FileAccess.get_md5(t7)) if t7 != "" else "", str(testo7.findn(nuovo_bumper) >= 0)])
	# 8) un file 0755 copiato con _copia_cartella resta eseguibile
	var origine8 := ProjectSettings.globalize_path("user://prova_ponte/permessi/da")
	var copia8 := ProjectSettings.globalize_path("user://prova_ponte/permessi/a")
	DirAccess.make_dir_recursive_absolute(origine8)
	var f8 := origine8.path_join("esegui.sh")
	var fo := FileAccess.open(f8, FileAccess.WRITE)
	if fo != null:
		fo.store_string("#!/bin/sh\necho ciao\n")
		fo.close()
	var pr8 := FileAccess.set_unix_permissions(f8, 493)
	var err8: String = ponte._copia_cartella(origine8, copia8)
	_prova("8) file 0755 copiato resta eseguibile",
		pr8 == OK and err8 == "" and (FileAccess.get_unix_permissions(copia8.path_join("esegui.sh")) & 73) == 73,
		"pr=%d err=%s perm=%d" % [pr8, err8, FileAccess.get_unix_permissions(copia8.path_join("esegui.sh"))])
	# ---- 9) _consegna: due tavoli nella stessa cartella non si mescolano
	var base9 := ProjectSettings.globalize_path("user://prova_ponte/consegna")
	ponte._rimuovi(base9)
	var d9 := base9.path_join("tavoli")
	var srcA := d9.path_join("lavoroA").path_join("esportati")
	var srcB := d9.path_join("lavoroB").path_join("esportati")
	for pp9 in [srcA.path_join("linux"), srcB.path_join("linux")]:
		DirAccess.make_dir_recursive_absolute(pp9)
		var fl := FileAccess.open(pp9.path_join("LEGGIMI_ESPORTAZIONE.md"), FileAccess.WRITE)
		if fl != null:
			fl.store_string("# esportazione\n")
			fl.close()
	var fa9 := FileAccess.open(srcA.path_join("linux").path_join("giocoA.txt"), FileAccess.WRITE)
	if fa9 != null:
		fa9.store_string("A")
		fa9.close()
	var fb9 := FileAccess.open(srcB.path_join("linux").path_join("giocoB.txt"), FileAccess.WRITE)
	if fb9 != null:
		fb9.store_string("B")
		fb9.close()
	var dstA := d9.path_join("esportati").path_join("tavoliA")
	var dstB := d9.path_join("esportati").path_join("tavoliB")
	var eA: String = ponte._consegna(srcA, dstA, "linux")
	var eB: String = ponte._consegna(srcB, dstB, "linux")
	_prova("9a) _consegna due tavoli riesce", eA == "" and eB == "", eA + " | " + eB)
	_prova("9b) due tavoli non si mescolano",
		FileAccess.file_exists(dstA.path_join("linux").path_join("giocoA.txt"))
		and not FileAccess.file_exists(dstA.path_join("linux").path_join("giocoB.txt"))
		and FileAccess.file_exists(dstB.path_join("linux").path_join("giocoB.txt"))
		and not FileAccess.file_exists(dstB.path_join("linux").path_join("giocoA.txt")))
	# rifatta sullo stesso: i file vecchi spariscono, l'altra piattaforma resta
	var winA := dstA.path_join("windows")
	DirAccess.make_dir_recursive_absolute(winA)
	var fwl := FileAccess.open(winA.path_join("LEGGIMI_ESPORTAZIONE.md"), FileAccess.WRITE)
	if fwl != null:
		fwl.store_string("# esportazione\n")
		fwl.close()
	var fwin := FileAccess.open(winA.path_join("gioco.exe"), FileAccess.WRITE)
	if fwin != null:
		fwin.store_string("EXE")
		fwin.close()
	DirAccess.remove_absolute(srcA.path_join("linux").path_join("giocoA.txt"))
	var fa2 := FileAccess.open(srcA.path_join("linux").path_join("giocoA2.txt"), FileAccess.WRITE)
	if fa2 != null:
		fa2.store_string("A2")
		fa2.close()
	var eA2: String = ponte._consegna(srcA, dstA, "linux")
	_prova("9c) _consegna rifatta sullo stesso riesce", eA2 == "", eA2)
	_prova("9d) i file vecchi della piattaforma spariscono",
		not FileAccess.file_exists(dstA.path_join("linux").path_join("giocoA.txt"))
		and FileAccess.file_exists(dstA.path_join("linux").path_join("giocoA2.txt")))
	_prova("9e) l'altra piattaforma resta", FileAccess.file_exists(winA.path_join("gioco.exe")))
	_prova("9f) niente .tmp rimasto", not DirAccess.dir_exists_absolute(dstA + ".tmp"))
	# cartella non nostra: errore e niente toccato
	var dstX := d9.path_join("esportati").path_join("nonMia")
	DirAccess.make_dir_recursive_absolute(dstX.path_join("linux"))
	var fx := FileAccess.open(dstX.path_join("linux").path_join("mio.txt"), FileAccess.WRITE)
	if fx != null:
		fx.store_string("MIO")
		fx.close()
	var eX: String = ponte._consegna(srcA, dstX, "linux")
	_prova("9g) cartella non nostra: errore", eX != "", eX)
	_prova("9h) cartella non nostra: niente toccato",
		FileAccess.file_exists(dstX.path_join("linux").path_join("mio.txt"))
		and not FileAccess.file_exists(dstX.path_join("linux").path_join("giocoA2.txt"))
		and not DirAccess.dir_exists_absolute(dstX + ".tmp"))
	await _tabellone()

## ME2e: il tabellone si scrive nella cottura PRIMA del sigillo (il manifesto con le impronte si scrive dopo),
## cosi' `apri_cottura` non trova file cambiati dopo la cottura.
func _tabellone() -> void:
	var png := ProjectSettings.globalize_path("user://prova_ponte/tabellone.png")
	DirAccess.make_dir_recursive_absolute(png.get_base_dir())
	var im := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	im.fill(Color(0.2, 0.3, 0.4))
	im.save_png(png)
	var doc: DocumentoPro = Doc.new()
	var e: String = doc.nuovo(MODELLO)
	var nome_img: String = doc.aggiungi_risorsa("immagine", "tabellone", png) if e == "" else ""
	var err: String = doc.imposta_gioco("tab_immagine", nome_img) if nome_img != "" else "immagine non aggiunta"
	for coppia in [["tab_x", 20.0], ["tab_y", 12.5], ["tab_largo", 60.0], ["tab_alto", 84.375]]:
		if err == "":
			err = doc.imposta_gioco(str(coppia[0]), coppia[1])
	_prova("10a) documento nuovo con immagine e numeri del tabellone",
		e == "" and nome_img != "" and err == "", "e=%s img=%s err=%s" % [e, nome_img, err])
	if err != "":
		return
	var ponte := PontePro.new()
	add_child(ponte)
	var r: Dictionary = await ponte.prepara(doc)
	_prova("10b) prepara col tabellone riesce", bool(r.get("ok", false)), str(r.get("messaggio", "")))
	var cot := ProjectSettings.globalize_path("user://pro").path_join(ponte._nome(doc)).path_join("cottura")
	var testo := FileAccess.get_file_as_string(cot.path_join("play2d.json"))
	var p2d = JSON.parse_string(testo)
	var giusto := false
	var interi_ok := testo != ""
	if p2d is Dictionary:
		var sc: Dictionary = (p2d as Dictionary).get("schermo", {})
		var pun: Array = sc.get("punteggio", []) if sc.get("punteggio") is Array else []
		var ret: Array = sc.get("retro", []) if sc.get("retro") is Array else []
		giusto = absf(float(sc.get("fascia", 0.0)) - 0.08) < 0.00001 and pun.size() == 4 and ret.size() == 4 \
			and absf(float(pun[0]) - 0.2) < 0.00001 and absf(float(pun[1]) - 0.01) < 0.00001 \
			and absf(float(pun[2]) - 0.6) < 0.00001 and absf(float(pun[3]) - 0.0675) < 0.00001 \
			and absf(float(ret[0])) < 0.00001 and absf(float(ret[1])) < 0.00001 \
			and absf(float(ret[2]) - 1.0) < 0.00001 and absf(float(ret[3]) - 0.08) < 0.00001
		for k in ["formato_play2d", "formato_versione", "pagine_atlante", "larghezza", "altezza"]:
			if not (p2d as Dictionary).has(k):
				interi_ok = false
				continue
			var n := int(p2d[k])
			var rx := RegEx.new()
			rx.compile('"' + k + '": ' + str(n) + '([,\\n])')
			if rx.search(testo) == null:
				interi_ok = false
	_prova("10c) play2d.json ha i valori del tabellone", giusto, testo.substr(0, 0))
	_prova("10d) play2d.json tiene interi formato_play2d, formato_versione, pagine_atlante, larghezza, altezza",
		interi_ok, "interi=%s" % str(interi_ok))
	var man = JSON.parse_string(FileAccess.get_file_as_string(cot.path_join("pacchetto.json")))
	var nel_man := man is Dictionary and (man as Dictionary).get("file") is Dictionary \
		and ((man as Dictionary)["file"] as Dictionary).has("fondale.png")
	_prova("10e) fondale.png c'è ed è nel manifesto",
		FileAccess.file_exists(cot.path_join("fondale.png")) and nel_man,
		"file=%s man=%s" % [str(FileAccess.file_exists(cot.path_join("fondale.png"))), str(nel_man)])
	var pe := ProgettoEditor.new()
	var ra: Dictionary = pe.esegui({"comando": "apri_cottura", "cartella": cot})
	_prova("10f) apri_cottura senza errori d'integrità", bool(ra.get("ok", false)), str(ra.get("messaggio", "")))
	# tolti i campi del tabellone: si ricuoce senza fondale.png
	doc.imposta_gioco("tab_immagine", "")
	for k in Doc.GIOCO_TABELLE:
		doc.imposta_gioco(str(k), "")
	var r2: Dictionary = await ponte.prepara(doc)
	_prova("10g) senza campi del tabellone prepara riesce", bool(r2.get("ok", false)), str(r2.get("messaggio", "")))
	_prova("10h) senza campi fondale.png non c'è più", not FileAccess.file_exists(cot.path_join("fondale.png")))
	# immagine che nel pack non c'è: errore leggibile e nessun tmp lasciato
	var doc2: DocumentoPro = Doc.new()
	var e2: String = doc2.nuovo(MODELLO)
	doc2.gioco["tab_immagine"] = "immagine_che_non_esiste_affatto"
	doc2.versione += 1
	var ponte2 := PontePro.new()
	add_child(ponte2)
	var r3: Dictionary = await ponte2.prepara(doc2) if e2 == "" else {}
	var msg := str(r3.get("messaggio", ""))
	_prova("10i) immagine mancante: errore leggibile",
		not bool(r3.get("ok", true)) and msg.findn("immagine") >= 0, msg)
	_prova("10j) immagine mancante: nessun tmp lasciato",
		not DirAccess.dir_exists_absolute(cot + ".tmp"))
