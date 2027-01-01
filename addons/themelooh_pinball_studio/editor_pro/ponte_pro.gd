# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## MP19: il ponte fra la modalità PRO e il resto di TPS. Cuoce il pack del documento con CuociPro, apre la cottura
## con ProgettoEditor, salva il progetto .pinproj in user://pro, lancia il gioco e l'esportazione.
## La PRO non ha fisica né gioco suoi: usa quelli di TPS.
class_name PontePro
extends Node

## Riga in basso: cosa sta facendo adesso.
signal stato(testo: String)
## Fine di un lavoro (prepara, gioca, esporta): {"ok", "messaggio", ...}.
signal finito(r: Dictionary)

const SCENA_GIOCO := "res://addons/themelooh_pinball_studio/scenes/main.tscn"

var _doc = null
var _versione := -1
var _ultimo: Dictionary = {}
var _occupato := false
var _thread: Thread = null
var _doc_esporta = null
var _progetto_esporta = null
var _piattaforma_esporta := ""
## Per le prove: gioca ed esporta non lanciano niente, prepara non cuoce; si annota in `chiamate`.
var a_vuoto := false
var chiamate: Array = []

func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null

## Copia il pack del documento, lo cuoce, apre la cottura e salva il progetto in user://pro/<nome>/<nome>.pinproj.
## Se il documento non è cambiato dall'ultima preparazione riuscita (stesso documento e stessa `versione`), non rifà nulla.
func prepara(doc: DocumentoPro) -> Dictionary:
	if a_vuoto:
		chiamate.append(["prepara"])
		return {"ok": true, "messaggio": "a vuoto"}
	if _occupato:
		stato.emit("Sto già preparando il tavolo…")
		return {"ok": false, "messaggio": "Sto già preparando il tavolo…", "tavolo": "", "progetto": null}
	if doc != null and doc == _doc and doc.versione == _versione and bool(_ultimo.get("ok", false)) \
			and FileAccess.file_exists(str(_ultimo.get("tavolo", ""))):
		return _ultimo
	_occupato = true
	var r: Dictionary = await _prepara_ora(doc)
	_occupato = false
	stato.emit(str(r.get("messaggio", "")))
	finito.emit(r)
	return r

## Prepara il tavolo e lancia il gioco di TPS (con `--debug` se richiesto).
func gioca(doc: DocumentoPro, debug := false) -> void:
	if a_vuoto:
		chiamate.append(["gioca", debug])
		return
	if _occupato:
		stato.emit("Sto già preparando il tavolo…")
		return
	var r: Dictionary = await prepara(doc)
	if not bool(r.get("ok", false)):
		return
	var args := ["--path", ProjectSettings.globalize_path("res://"), SCENA_GIOCO, "--",
		"--tavolo_file=" + str(r.get("tavolo", "")), "--finestra"]
	if debug:
		args.append("--debug")
	OS.create_process(OS.get_executable_path(), args)
	var mess := "Gioco avviato" + (" con debug" if debug else "")
	stato.emit(mess)
	finito.emit({"ok": true, "messaggio": mess, "tavolo": str(r.get("tavolo", "")), "progetto": r.get("progetto", null)})

## Prepara il tavolo e esporta in un Thread (come `_avvia_esportazione` dell'editor). La cartella `esportati`
## viene copiata accanto al documento, se il documento ha una cartella.
func esporta(doc: DocumentoPro, piattaforma: String) -> void:
	if a_vuoto:
		chiamate.append(["esporta", piattaforma])
		return
	if _occupato:
		stato.emit("Sto già preparando il tavolo…")
		return
	if _thread != null and _thread.is_alive():
		stato.emit("Un'esportazione è già in corso…")
		finito.emit({"ok": false, "messaggio": "Un'esportazione è già in corso…"})
		return
	var r: Dictionary = await prepara(doc)
	if not bool(r.get("ok", false)):
		return
	var p: ProgettoEditor = r.get("progetto", null)
	if p == null:
		finito.emit({"ok": false, "messaggio": "Nessun progetto da esportare"})
		return
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	var e_lic := LicenzePro.scrivi(doc, str(p.cartella).path_join("crediti"))
	if e_lic != "":
		finito.emit({"ok": false, "messaggio": "Licenze e crediti non scritti: " + e_lic})
		return
	_doc_esporta = doc
	_progetto_esporta = p
	_piattaforma_esporta = piattaforma
	_occupato = true
	stato.emit("Esporto per %s… (qualche decina di secondi)" % piattaforma)
	_thread = Thread.new()
	_thread.start(func(): _fine_esportazione.call_deferred(
		p.esegui({"comando": "esporta", "piattaforma": piattaforma, "conferma_utente": false})))

func _fine_esportazione(r: Dictionary) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	_occupato = false
	var rr: Dictionary = r.duplicate()
	_aggiungi_licenze(rr)
	if bool(rr.get("testo_ripreso", false)) and _doc_esporta != null:
		var tc = rr.get("testo_crediti", "")
		var testo_ripreso: String = "" if tc == null else str(tc)
		var er: String = str(_doc_esporta.imposta_gioco("crediti", testo_ripreso))
		if er != "":
			rr["messaggio"] = str(rr.get("messaggio", "")) + "\nCrediti ripresi non salvati nel documento: " + er
		else:
			rr["messaggio"] = str(rr.get("messaggio", "")) + "\nCrediti ripresi da CREDITI.txt e messi nel documento."
	if bool(rr.get("ok", false)) and _piattaforma_esporta in ["linux", "windows", "pi"]:
		var df := str(rr.get("file", ""))
		if df != "":
			rr["esportati"] = df.get_base_dir()
	elif bool(rr.get("ok", false)) and _doc_esporta != null and str(_doc_esporta.cartella) != "" and _progetto_esporta != null:
		var src := str(_progetto_esporta.cartella).path_join("esportati")
		if DirAccess.dir_exists_absolute(src):
			var cart_doc := str(_doc_esporta.cartella).simplify_path()
			var dst := cart_doc.get_base_dir().path_join("esportati").path_join(cart_doc.get_file())
			var e := _consegna(src, dst, _piattaforma_esporta)
			if e != "":
				rr["ok"] = false
				rr["messaggio"] = str(rr.get("messaggio", "")) + "\nNon ho potuto consegnare «esportati» accanto al documento: " + e
			else:
				rr["esportati"] = dst
	if bool(rr.get("ok", false)):
		var dove := str(rr.get("esportati", ""))
		if dove == "" and _progetto_esporta != null:
			dove = str(_progetto_esporta.cartella).path_join("esportati")
		if dove != "":
			rr["messaggio"] = str(rr.get("messaggio", "")) + "\nLo trovi in: " + dove
	stato.emit(str(rr.get("messaggio", "")))
	finito.emit(rr)

## CP12c: scrive CREDITI_E_LICENZE.txt e LICENZE/ nella cartella del gioco esportato.
func _aggiungi_licenze(rr: Dictionary) -> void:
	if not bool(rr.get("ok", false)):
		return
	if _doc_esporta == null or _progetto_esporta == null:
		return
	# linux, windows e pi: le licenze sono già scritte in <progetto>/crediti prima di esportare,
	# e la consegna le prende da lì. Qui non si riscrive niente accanto al programma.
	if _piattaforma_esporta == "godot":
		var fg := str(rr.get("file", ""))
		if fg == "" or not DirAccess.dir_exists_absolute(fg):
			return
		var e := LicenzePro.scrivi(_doc_esporta, fg)
		if e != "":
			rr["ok"] = false
			rr["messaggio"] = str(rr.get("messaggio", "")) + "\nLicenze e crediti non scritti: " + e
			return
	elif not (_piattaforma_esporta in ["linux", "windows", "pi"]):
		return
	var m := LicenzePro.mancanti(_doc_esporta)
	if not m.is_empty():
		rr["messaggio"] = str(rr.get("messaggio", "")) + "\nRisorse senza licenza: %d (menu Tavolo, Licenze)" % m.size()

func _prepara_ora(doc: DocumentoPro) -> Dictionary:
	if doc == null:
		return _fallito("Nessun documento da preparare")
	var nome := _nome(doc)
	var base := ProjectSettings.globalize_path("user://pro").path_join(nome)
	var pack := base.path_join("pack")
	var cottura := base.path_join("cottura")
	var pinproj := base.path_join(nome + ".pinproj")
	stato.emit("Copio il pack…")
	var versione := doc.versione
	var ep: String = doc.salva_copia(pack)
	if ep != "":
		return _fallito("Copia del pack: " + ep)
	stato.emit("Cuocio il tavolo…")
	var c := CuociPro.new()
	add_child(c)
	var rc: Dictionary = await c.cuoci(pack, cottura,
		func(tmp: String) -> String: return applica_tabellone(tmp, pack, doc))
	c.queue_free()
	if not bool(rc.get("ok", false)):
		return _fallito("Cottura: " + str(rc.get("messaggio", "")))
	stato.emit("Apro la cottura…")
	var p := ProgettoEditor.new()
	var ra: Dictionary = p.esegui({"comando": "apri_cottura", "cartella": cottura})
	if not bool(ra.get("ok", false)):
		return _fallito("Apertura della cottura: " + str(ra.get("messaggio", "")))
	applica_gioco(p.desc, doc.gioco)
	var rs: Dictionary = p.esegui({"comando": "salva", "cartella": pinproj})
	if not bool(rs.get("ok", false)):
		return _fallito("Salvataggio del progetto: " + str(rs.get("messaggio", "")))
	var r := {"ok": true, "messaggio": "Tavolo pronto per giocare",
		"tavolo": pinproj.path_join("tavolo.tavolo"), "progetto": p}
	_doc = doc
	_versione = versione
	_ultimo = r
	return r

## ME2a: porta nel tavolo cotto (desc) il gioco del documento PRO: `desc["menu"]` con gli stessi nomi del
## menu (`come_si_gioca` diventa `regole`, i colori diventano Color, `pagine` copiate) e il titolo in maiuscolo
## in `desc["titolo"]`. Se il tavolo e' nato qui (`nato_qui`) si toglie l'attribuzione dell'importazione e i suoi
## autori vanno in `gioco_info["autore"]`; senza `nato_qui` l'attribuzione non si tocca.
static func applica_gioco(desc: Dictionary, gioco: Dictionary) -> void:
	if gioco.is_empty():
		return
	# CL8: il codice del tavolo e la versione delle regole passano nel desc cotto
	if ClassificaTavolo.codice_valido(str(gioco.get("codice_tavolo", ""))):
		desc["codice_tavolo"] = str(gioco["codice_tavolo"])
		if gioco.has("versione_regole"):
			desc["versione_regole"] = maxi(1, int(gioco["versione_regole"]))
	var menu: Dictionary = {}
	for campo in ["titolo", "missioni", "crediti", "font", "font_titolo"]:
		if campo == "crediti":
			if gioco.has(campo):
				menu[campo] = str(gioco[campo])
		elif gioco.has(campo) and str(gioco[campo]) != "":
			menu[campo] = str(gioco[campo])
	if gioco.has("come_si_gioca") and str(gioco["come_si_gioca"]) != "":
		menu["regole"] = str(gioco["come_si_gioca"])
	for campo in ["col_a", "col_b", "col_fondo", "col_pannello", "col_testo"]:
		if gioco.has(campo) and Color.html_is_valid(str(gioco[campo])):
			menu[campo] = Color.html(str(gioco[campo]))
	if gioco.get("pagine") is Array and not (gioco["pagine"] as Array).is_empty():
		var pag: Array = []
		for e in gioco["pagine"]:
			if e is Dictionary:
				pag.append({"titolo": str((e as Dictionary).get("titolo", "")), "testo": str((e as Dictionary).get("testo", ""))})
		menu["pagine"] = pag
	desc["menu"] = menu
	if menu.has("titolo"):
		desc["titolo"] = str(menu["titolo"]).to_upper()
	if bool(gioco.get("nato_qui", false)):
		var attr = desc.get("attribuzione", null)
		desc.erase("attribuzione")
		if attr is Dictionary:
			var autori := str((attr as Dictionary).get("autori", ""))
			if autori != "":
				if not (desc.get("gioco_info") is Dictionary):
					desc["gioco_info"] = {}
				desc["gioco_info"]["autore"] = autori

## ME2c: mette il tabellone scelto nella cottura: `fondale.png` dall'immagine del pack e `schermo.retro`
## (e `backglass`, il nome letto da Play2DDati) = [0, 0, 1, fascia] in play2d.json; coi numeri ricalcola
## `schermo.punteggio` dentro la fascia. Senza campi del tabellone play2d.json non si tocca.
static func applica_tabellone(cottura: String, pack: String, doc) -> String:
	if doc == null:
		return ""
	var g: Dictionary = doc.gioco if doc.gioco is Dictionary else {}
	# ME2d: sfondo dietro al tavolo: `sfondo.png` dalla stessa immagine del pack; play2d.json non si tocca.
	var sfondo := str(g.get("sfondo_immagine", ""))
	var dst_sfondo := cottura.path_join("sfondo.png")
	if sfondo == "":
		if FileAccess.file_exists(dst_sfondo):
			DirAccess.remove_absolute(dst_sfondo)
	else:
		var src_s := _file_immagine_pack(pack, sfondo)
		if src_s == "":
			return "manca il file dell'immagine «%s» nel pack: %s" % [sfondo, pack]
		var img_s := Image.new()
		if img_s.load(src_s) != OK:
			return "immagine dello sfondo non leggibile: " + src_s
		if img_s.save_png(dst_sfondo) != OK:
			return "non posso salvare sfondo.png in " + cottura
	var con_immagine := str(g.get("tab_immagine", "")) != ""
	var con_numeri := false
	for k in DocumentoPro.GIOCO_TABELLE:
		if g.has(k):
			con_numeri = true
	if not con_immagine and not con_numeri:
		return ""
	var pj := cottura.path_join("play2d.json")
	if not FileAccess.file_exists(pj):
		return "manca play2d.json nella cottura: " + cottura
	var letto = JSON.parse_string(FileAccess.get_file_as_string(pj))
	if not (letto is Dictionary):
		return "play2d.json non valido: " + pj
	var p2d: Dictionary = _interi(letto)
	var sc: Dictionary = (p2d.get("schermo", {}) as Dictionary).duplicate(true) if p2d.get("schermo") is Dictionary else {}
	var fascia := float(sc.get("fascia", CameraPro.FASCIA_ALTO))
	if fascia <= 0.0:
		fascia = CameraPro.FASCIA_ALTO
	sc["fascia"] = fascia
	if con_immagine:
		var nome := str(g["tab_immagine"])
		var src := _file_immagine_pack(pack, nome)
		if src == "":
			return "manca il file dell'immagine «%s» nel pack: %s" % [nome, pack]
		var img := Image.new()
		if img.load(src) != OK:
			return "immagine del tabellone non leggibile: " + src
		if img.save_png(cottura.path_join("fondale.png")) != OK:
			return "non posso salvare fondale.png in " + cottura
		sc["retro"] = [0.0, 0.0, 1.0, fascia]
		sc["backglass"] = [0.0, 0.0, 1.0, fascia]
	if con_numeri:
		var x := float(g.get("tab_x", DocumentoPro.TAB_PRECEDENTE["tab_x"]))
		var y := float(g.get("tab_y", DocumentoPro.TAB_PRECEDENTE["tab_y"]))
		var l := float(g.get("tab_largo", DocumentoPro.TAB_PRECEDENTE["tab_largo"]))
		var a := float(g.get("tab_alto", DocumentoPro.TAB_PRECEDENTE["tab_alto"]))
		sc["punteggio"] = [x / 100.0, y / 100.0 * fascia, l / 100.0, a / 100.0 * fascia]
	p2d["schermo"] = sc
	var f := FileAccess.open(pj, FileAccess.WRITE)
	if f == null:
		return "non posso riscrivere play2d.json: " + pj
	f.store_string(EsportaVPX.testo_json(p2d))
	f.close()
	return ""

## Rileggendo play2d.json i numeri scritti interi dalla cottura tornano decimali (1 → 1.0): qui si rimettono
## interi (formato_play2d, formato_versione, pagine_atlante, larghezza, altezza e tutti gli altri) cosi' il file
## riscritto resta com'era, numero per numero.
static func _interi(v: Variant) -> Variant:
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _interi(v[k])
		return d
	if v is Array:
		var a: Array = []
		for x in v:
			a.append(_interi(x))
		return a
	if v is float and is_finite(v) and v == floor(v) and absf(v) < 1e15:
		return int(v)
	return v

## File dell'immagine nel pack (images/<sanifica>.json → import_path; altrimenti stesso nome base non .json).
static func _file_immagine_pack(pack: String, nome: String) -> String:
	var dir := pack.path_join("images")
	var san := EsportaVPX.sanifica_file(nome)
	var pj := dir.path_join(san + ".json")
	if FileAccess.file_exists(pj):
		var j = JSON.parse_string(FileAccess.get_file_as_string(pj))
		if j is Dictionary:
			var imp := str((j as Dictionary).get("import_path", ""))
			if imp != "" and FileAccess.file_exists(dir.path_join(imp)):
				return dir.path_join(imp)
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			var fn := str(f)
			if fn.get_extension().to_lower() == "json":
				continue
			if fn.get_basename() == san or fn.get_basename() == nome:
				return dir.path_join(fn)
	return ""

func _fallito(m: String) -> Dictionary:
	return {"ok": false, "messaggio": m, "tavolo": "", "progetto": null}

## Nome della cartella di lavoro in user://pro: dalla cartella del documento (`nuovo` se non ce l'ha; se la
## cartella si chiama `tavolo`, quello sopra), con 6 cifre dell'md5 della cartella per non mescolare due tavoli
## con lo stesso nome in cartelle diverse.
func _nome(doc: DocumentoPro) -> String:
	var c := str(doc.cartella).strip_edges()
	if c == "":
		return "nuovo"
	c = c.simplify_path()
	var nome := c.get_file()
	if nome == "tavolo":
		nome = c.get_base_dir().get_file()
	if nome == "":
		nome = "nuovo"
	return nome + "_" + c.md5_text().substr(0, 6)

## Consegna l'esportazione `src` in `dst` senza mescolare piattaforme ne' tavoli: copia in `<dst>.tmp`, poi
## mette al suo posto solo la sottocartella `<piattaforma>`. Se `dst` esiste ed e' una nostra esportazione
## (una sottocartella con LEGGIMI_ESPORTAZIONE.md) toglie solo la vecchia `<piattaforma>`; se esiste ma non
## e' nostra, errore e non si tocca niente.
func _consegna(src: String, dst: String, quale: String) -> String:
	var piattaforma := "progetto_godot" if quale == "godot" else quale     # D36: la cartella del progetto si chiama così
	if piattaforma == "" or not DirAccess.dir_exists_absolute(src.path_join(piattaforma)):
		return "Non trovo l'esportazione per «" + piattaforma + "» in " + src
	var tmp := dst + ".tmp"
	if DirAccess.dir_exists_absolute(tmp) or FileAccess.file_exists(tmp):
		var er0 := _rimuovi(tmp)
		if er0 != "":
			return er0
	if DirAccess.dir_exists_absolute(dst) or FileAccess.file_exists(dst):
		var nostra := false
		if DirAccess.dir_exists_absolute(dst):
			for sub in DirAccess.get_directories_at(dst):
				if FileAccess.file_exists(dst.path_join(str(sub)).path_join("LEGGIMI_ESPORTAZIONE.md")) or str(sub).begins_with("progetto_godot"):
					nostra = true
					break
		if not nostra:
			return "La cartella esiste e non e' una nostra esportazione: non tocco niente (" + dst + ")"
		var ec := _copia_cartella(src.path_join(piattaforma), tmp)
		if ec != "":
			_rimuovi(tmp)
			return ec
		var vecchia := dst.path_join(piattaforma)
		if DirAccess.dir_exists_absolute(vecchia):
			if quale == "godot":      # può essere stato modificato in Godot: si mette da parte, non si cancella
				var ora := Time.get_datetime_string_from_system().replace(":", "-")
				if DirAccess.rename_absolute(vecchia, vecchia + ".prima_" + ora) != OK:
					_rimuovi(tmp)
					return "Non riesco a mettere da parte " + vecchia
			else:
				var er1 := _rimuovi(vecchia)
				if er1 != "":
					_rimuovi(tmp)
					return er1
		if DirAccess.rename_absolute(tmp, vecchia) != OK:
			_rimuovi(tmp)
			return "Non riesco a mettere al suo posto " + vecchia
		return ""
	var ec2 := _copia_cartella(src.path_join(piattaforma), tmp)
	if ec2 != "":
		_rimuovi(tmp)
		return ec2
	DirAccess.make_dir_recursive_absolute(dst)
	if DirAccess.rename_absolute(tmp, dst.path_join(piattaforma)) != OK:
		_rimuovi(tmp)
		return "Non riesco a mettere al suo posto " + dst.path_join(piattaforma)
	return ""

func _rimuovi(p: String) -> String:
	if DirAccess.dir_exists_absolute(p):
		var d := DirAccess.open(p)
		if d == null:
			return "non riesco ad aprire " + p
		d.list_dir_begin()
		var n := d.get_next()
		while n != "":
			if n != "." and n != "..":
				var q := p.path_join(n)
				if d.current_is_dir():
					var e := _rimuovi(q)
					if e != "":
						d.list_dir_end()
						return e
				elif DirAccess.remove_absolute(q) != OK:
					d.list_dir_end()
					return "non riesco a togliere " + q
			n = d.get_next()
		d.list_dir_end()
		if DirAccess.remove_absolute(p) != OK:
			return "non riesco a togliere " + p
	elif FileAccess.file_exists(p):
		if DirAccess.remove_absolute(p) != OK:
			return "non riesco a togliere " + p
	return ""

func _copia_cartella(src: String, dst: String) -> String:
	var e0 := DirAccess.make_dir_recursive_absolute(dst)
	if e0 != OK and e0 != ERR_ALREADY_EXISTS:
		return "non riesco a creare " + dst
	var d := DirAccess.open(src)
	if d == null:
		return "non riesco ad aprire " + src
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if n != "." and n != "..":
			var a := src.path_join(n)
			var b := dst.path_join(n)
			if d.current_is_dir():
				var e := _copia_cartella(a, b)
				if e != "":
					d.list_dir_end()
					return e
			elif DirAccess.copy_absolute(a, b) != OK:
				d.list_dir_end()
				return "non riesco a copiare " + a
			else:
				FileAccess.set_unix_permissions(b, FileAccess.get_unix_permissions(a))
		n = d.get_next()
	d.list_dir_end()
	return ""
