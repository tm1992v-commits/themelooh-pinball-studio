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
	if bool(rr.get("ok", false)) and _doc_esporta != null and str(_doc_esporta.cartella) != "" and _progetto_esporta != null:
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
	var rc: Dictionary = await c.cuoci(pack, cottura)
	c.queue_free()
	if not bool(rc.get("ok", false)):
		return _fallito("Cottura: " + str(rc.get("messaggio", "")))
	stato.emit("Apro la cottura…")
	var p := ProgettoEditor.new()
	var ra: Dictionary = p.esegui({"comando": "apri_cottura", "cartella": cottura})
	if not bool(ra.get("ok", false)):
		return _fallito("Apertura della cottura: " + str(ra.get("messaggio", "")))
	var rs: Dictionary = p.esegui({"comando": "salva", "cartella": pinproj})
	if not bool(rs.get("ok", false)):
		return _fallito("Salvataggio del progetto: " + str(rs.get("messaggio", "")))
	var r := {"ok": true, "messaggio": "Tavolo pronto per giocare",
		"tavolo": pinproj.path_join("tavolo.tavolo"), "progetto": p}
	_doc = doc
	_versione = versione
	_ultimo = r
	return r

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
func _consegna(src: String, dst: String, piattaforma: String) -> String:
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
				if FileAccess.file_exists(dst.path_join(str(sub)).path_join("LEGGIMI_ESPORTAZIONE.md")):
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
