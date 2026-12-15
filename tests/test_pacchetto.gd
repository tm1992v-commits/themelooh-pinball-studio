# SPDX-License-Identifier: GPL-3.0-or-later
## BAKE PACKAGE TEST (0.37-dev, 29/11/2026): versioned package with manifest, integrity check and readable result
## «riuscita / con avvisi / parziale / non riuscita» (addons/themelooh_pinball_studio/editor/pacchetto_cottura.gd,
## docs/BAKE_PACKAGE_FORMAT.md). Builds a small synthetic bake in user://, never touches real bakes.
## Optional: PACCHETTO_REALE=/path/to/bake also checks a real bake folder (read only).
## R14A (MEM-003, 07/12/2026): here also the TABLE INSIDE THE EXPORTED GAME: it is binary (it loads without the memory
## peak of the text), must be identical to the text one (deep comparison) and the game must read it by itself.
## R14B (MEM-004, 08/12/2026): in the binary the images travel as BYTES (not base64 text): the comparison is made after
## the normalization of the images (same decoded bytes, same pixels), and an old V1 binary must still be readable.
## Optional: TAVOLO_PILOTA=/path/to/pilot.tavolo also compares text and binary on the real pilot table.
## Use: godot --headless --path . res://tests/test_pacchetto.tscn
extends Node

const P := preload("res://addons/themelooh_pinball_studio/editor/pacchetto_cottura.gd")
const DIR := "user://prova_pacchetto"

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _scrivi(nome: String, testo: String) -> void:
	var f := FileAccess.open(DIR.path_join(nome), FileAccess.WRITE)
	f.store_string(testo)
	f.close()


func _png(nome: String, w: int, h: int) -> void:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.4, 0.8))
	img.save_png(DIR.path_join(nome))


func _prepara() -> void:
	var d := DirAccess.open("user://")
	if d.dir_exists("prova_pacchetto"):
		var dd := DirAccess.open(DIR)
		for f in dd.get_files():
			dd.remove(f)
	else:
		d.make_dir("prova_pacchetto")
	var inv := []
	for i in 16:
		inv.append(1.0 if i % 5 == 0 else 0.0)
	_scrivi("play2d.json", JSON.stringify({"formato_versione": 1, "larghezza": 40, "altezza": 80, "inv_vp": inv,
		"pagine_atlante": 2, "parti": [{"nome": "Flipper1", "tipo": "flipper"}]}))
	_scrivi("editor2d.json", JSON.stringify({"urti": [{"tipo": "linea"}], "fisica": {}}))
	# R4: la cottura completa ha anche la misura dei tiri (senza, il pacchetto è «con avvisi»: vedi le prove sotto)
	_scrivi("misura2d.json", JSON.stringify({"tiri": [], "prove": []}))
	_png("fondo.png", 40, 80)
	_png("sopra.png", 40, 80)
	_png("atlas.png", 16, 16)
	_png("atlas_1.png", 16, 16)
	_png("palla.png", 8, 8)


# ================================================================ R14A (MEM-003, 07/12/2026): il tavolo BINARIO
## R14A: confronto PROFONDO fra due valori del tavolo: stesso TIPO (intero o decimale, vettore, colore, lista di punti,
## stringa…) e stessi numeri, esatti (il tavolo deve tornare IDENTICO, non «quasi uguale»).
static func _uguali(a, b) -> bool:
	if typeof(a) != typeof(b):
		return false
	if typeof(a) == TYPE_FLOAT and is_nan(a) and is_nan(b):
		return true
	if typeof(a) == TYPE_DICTIONARY:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not _uguali(a[k], b[k]):
				return false
		return true
	if typeof(a) == TYPE_ARRAY:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _uguali(a[i], b[i]):
				return false
		return true
	return a == b

## R14B (MEM-004, 08/12/2026): nel file binario le immagini (e i font, i dati del motore) viaggiano come BYTE, non come
## testo base64: qui si confronta il tavolo letto dal TESTO con quello letto dal BINARIO dopo aver messo tutte e due le
## forme in byte (`FileTavolo.in_byte`, la stessa funzione che usa il salvataggio). I byte di un'immagine sono quelli del PNG.
static func _immagine_bytes(v) -> PackedByteArray:
	return v if v is PackedByteArray else Marshalls.base64_to_raw(str(v))

## R14B: i PIXEL di un'immagine del tavolo (PNG decodificato). Due tavoli danno la stessa immagine se questa è uguale.
static func _pixel(v) -> PackedByteArray:
	var img := Image.new()
	if img.load_png_from_buffer(_immagine_bytes(v)) != OK:
		return PackedByteArray()
	return img.get_data()

## R14B: un file binario scritto a mano con la versione indicata (1 = immagini in base64, come i giochi di R14A): serve a
## provare che il lettore li accetta ancora, senza dipendere dal codice di scrittura di oggi.
static func _scrivi_binario(desc: Dictionary, percorso: String, versione: int) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(("PE2DTAV" + str(versione)).to_ascii_buffer())
	f.store_8(versione)
	f.store_var({"formato": 1, "tavolo": desc})
	f.close()

## R14A: la prima riga che comincia così (per leggere una riga stampata dal gioco). "" se non c'è.
static func _riga(testo: String, inizio: String) -> String:
	for r in testo.split("\n"):
		if r.begins_with(inizio):
			return r.strip_edges()
	return ""

## R14A: lancia il GIOCO (la scena principale del progetto) senza grafica e ritorna quello che ha stampato: serve a
## provare che cosa legge davvero all'avvio. Con tavolo_file = "" il gioco cerca da solo il tavolo del pacchetto.
func _gioco(tavolo_file: String, secondi := 2) -> String:
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--"]
	if tavolo_file != "":
		args.append("--tavolo_file=" + tavolo_file)
	args.append("--esci_dopo=%d" % secondi)
	var uscita: Array = []
	OS.execute(OS.get_executable_path(), PackedStringArray(args), uscita, true)
	return "\n".join(uscita)

## R14A: un tavolo di prova con i valori «scomodi» per il confronto fra i due formati: interi e decimali che si somigliano,
## un numero periodico, un intero grande, vettori, colori, liste di punti, un'immagine incorporata come quelle vere,
## niente e liste dentro liste.
func _tavolo_prova() -> Dictionary:
	var img := Image.create(6, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.15, 0.35, 0.75, 1.0))
	return {"titolo": "Prova Binario", "forma": "classica", "larghezza": 600, "altezza": 1000,
		"fisica": {"gravita": 680.0, "attrito": 0.1, "pallina_raggio": 15.0, "periodico": 1.0 / 3.0,
			"intero_tre": 3, "decimale_tre": 3.0, "zero": 0, "intero_grande": 1099511627776, "negativo": -0.5},
		"muri": [{"id": "m1", "a": Vector2(1.5, -2.25), "b": Vector2(600.0, 0.0), "colore": Color(0.2, 0.4, 0.8, 1.0),
			"punti": PackedVector2Array([Vector2(0.1, 0.2), Vector2(3.3, 4.4)]),
			"spessori": PackedFloat32Array([1.0, 0.5, 2.25]), "interi": PackedInt32Array([1, -2, 300])},
			{"id": "m2", "a": Vector2.ZERO, "b": Vector2(0.0, 500.0), "specchio": true, "nulla": null}],
		"immagini": {"fondo": Marshalls.raw_to_base64(img.save_png_to_buffer())},
		"lista": [1, 2.5, "tre", [4, 5.0], {"sei": 6.0, "sette": 7}]}

## R14A: i due formati (testo e binario) sullo stesso tavolo, il gioco che li legge, e il pacchetto del gioco esportato.
func _prova_tavolo_binario() -> void:
	var dir := ProjectSettings.globalize_path(DIR)
	var testo := dir.path_join("r14a_testo.tavolo")
	var binario := dir.path_join("r14a_binario.tavolo.bin")
	var casi := [["tavolo di prova", _tavolo_prova()],
		["tavolo d'esempio (classico)", FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/modelli/classico.tavolo")]]
	var pilota := OS.get_environment("TAVOLO_PILOTA")
	if pilota != "" and FileAccess.file_exists(pilota):
		casi.append(["pilota", FileTavolo.leggi(pilota)])
	# R14B: quante immagini ha il tavolo dell'ultimo caso (0 = tavolo senza immagini, es. quello d'esempio): la prova del
	# gioco in TESTO non può pretendere immagini base64 su un tavolo che non ne ha
	var immagini_del_caso := 0
	for caso in casi:
		var d: Dictionary = caso[1]
		var e1 := FileTavolo.salva(d, testo)
		var e2 := FileTavolo.salva_binario(d, binario)
		var da_testo := FileTavolo.leggi(testo)
		var da_binario := FileTavolo.leggi(binario)
		var pesi := "testo %.2f MB, binario %.2f MB" % [FileAccess.get_file_as_bytes(testo).size() / 1048576.0,
			FileAccess.get_file_as_bytes(binario).size() / 1048576.0]
		# R14B: dopo la normalizzazione delle immagini (tutte e due le forme in byte) i due tavoli devono essere IDENTICI
		_prova("R14B: %s — binario = testo dopo la normalizzazione delle immagini (numeri e byte compresi)" % caso[0],
			e1 == OK and e2 == OK and not da_testo.is_empty() and not da_binario.is_empty()
			and _uguali(FileTavolo.in_byte(da_testo), da_binario),
			"%s / %s, chiavi %d e %d, %s" % [e1, e2, da_testo.size(), da_binario.size(), pesi])
		_prova("R14A: %s — il formato si riconosce da solo (binario sì, testo no)" % caso[0],
			FileTavolo.e_binario(binario) and not FileTavolo.e_binario(testo))
		# R14B: nel binario le immagini sono BYTE (non testo base64) e sono gli stessi byte (e gli stessi pixel) del testo
		var it: Dictionary = da_testo.get("immagini", {}) if da_testo.get("immagini") is Dictionary else {}
		var ib: Dictionary = da_binario.get("immagini", {}) if da_binario.get("immagini") is Dictionary else {}
		immagini_del_caso = it.size()
		var byte_ok := it.size() == ib.size()          # le stesse immagini nei due formati (0 immagini = niente da provare)
		var stessi_byte := true
		var stessi_pixel := true
		var pixel_provati := 0
		for nome in it:
			if not ib.has(nome) or not (ib[nome] is PackedByteArray) or _immagine_bytes(it[nome]) != _immagine_bytes(ib[nome]):
				byte_ok = false
				stessi_byte = false
			if pixel_provati < 3 and it[nome] is String:       # i pixel: su qualche immagine, per non rifare il PNG di tutte
				pixel_provati += 1
				if _pixel(it[nome]) != _pixel(ib.get(nome, PackedByteArray())) or _pixel(it[nome]).is_empty():
					stessi_pixel = false
		_prova("R14B: %s — nel binario le immagini sono byte (base64=%d) e gli STESSI byte del testo" % [caso[0], PittorePezzi.immagini_in_base64(da_binario)],
			byte_ok and stessi_byte and PittorePezzi.immagini_in_base64(da_binario) == 0,
			"immagini %d nel testo, %d nel binario, base64 nel binario %d" % [it.size(), ib.size(), PittorePezzi.immagini_in_base64(da_binario)])
		_prova("R14B: %s — stessi PIXEL decodificati (%d immagini provate)" % [caso[0], pixel_provati], stessi_pixel)
	# interi e decimali restano del loro tipo (un intero non deve diventare 3.0 né viceversa)
	var file_prova := dir.path_join("r14a_prova.bin")
	var f: Dictionary = _tavolo_prova().get("fisica", {})
	var fb: Dictionary = FileTavolo.leggi(file_prova).get("fisica", {}) if FileTavolo.salva_binario(_tavolo_prova(), file_prova, false) == OK else {}
	_prova("R14A: interi e decimali restano del loro tipo nel binario",
		typeof(fb.get("intero_tre")) == TYPE_INT and typeof(fb.get("decimale_tre")) == TYPE_FLOAT
		and int(fb.get("intero_tre", 0)) == int(f.get("intero_tre", -1)) and float(fb.get("decimale_tre", 0.0)) == float(f.get("decimale_tre", -1.0)),
		"%s / %s" % [typeof(fb.get("intero_tre")), typeof(fb.get("decimale_tre"))])
	if pilota == "" or not FileAccess.file_exists(pilota):
		print("(R14A: pilota non provato, TAVOLO_PILOTA non impostato)")
	# R14B: il file binario della versione 1 (immagini in base64, come i giochi esportati da R14A) si legge ancora, e il
	# gioco lo carica: i pacchetti già esportati continuano a funzionare
	var v1 := dir.path_join("r14b_v1.tavolo.bin")
	_scrivi_binario(_tavolo_prova(), v1, 1)
	var da_v1 := FileTavolo.leggi(v1)
	_prova("R14B: il file binario V1 (immagini in base64) si legge ancora e dà lo stesso tavolo",
		FileTavolo.e_binario(v1) and _uguali(FileTavolo.in_byte(da_v1), FileTavolo.in_byte(_tavolo_prova())))
	# R14B: una versione che non conosciamo non si legge a caso (né come testo né come binario)
	var v9 := dir.path_join("r14b_v9.tavolo.bin")
	_scrivi_binario(_tavolo_prova(), v9, 9)
	_prova("R14B: un file binario di una versione futura non si spaccia per un tavolo", not FileTavolo.e_binario(v9) and FileTavolo.leggi(v9).is_empty())
	# il GIOCO: carica il binario, e se il binario non c'è ripiega sul testo (pacchetti vecchi)
	var out_b := _gioco(binario)
	var out_t := _gioco(testo)
	var out_v1 := _gioco(v1)
	# R14B: nel gioco il tavolo V2 arriva con le immagini già in byte (nessuna stringa base64 da costruire)
	_prova("R14B: nel gioco il tavolo BINARIO V2 arriva con le immagini in byte (base64=0)", out_b.contains("formato=binario")
		and out_b.contains("immagini_base64=0") and out_b.contains("MOTORE DELLA PALLINA"), _riga(out_b, "TAVOLO_FILE"))
	_prova("R14B: nel gioco il tavolo in TESTO arriva con le immagini in base64 (come sempre: %d immagini)" % immagini_del_caso,
		out_t.contains("formato=testo") and out_t.contains("immagini_base64=%d" % immagini_del_caso)
		and out_t.contains("MOTORE DELLA PALLINA"), _riga(out_t, "TAVOLO_FILE"))
	_prova("R14B: il gioco carica ancora un tavolo BINARIO V1 (immagini in base64)",
		out_v1.contains("formato=binario") and out_v1.contains("immagini_base64=%d" % (_tavolo_prova().get("immagini", {}) as Dictionary).size())
		and out_v1.contains("MOTORE DELLA PALLINA"), _riga(out_v1, "TAVOLO_FILE"))
	_prova("R14A: il gioco carica il tavolo BINARIO", out_b.contains("formato=binario") and out_b.contains("MOTORE DELLA PALLINA"),
		out_b.right(200))
	_prova("R14A: il gioco carica ancora il tavolo in TESTO (pacchetti vecchi)", out_t.contains("formato=testo") and out_t.contains("MOTORE DELLA PALLINA"),
		out_t.right(200))
	_prova("R14A: stesso tavolo nei due formati = stesso motore nel gioco", _riga(out_b, "MOTORE DELLA PALLINA") == _riga(out_t, "MOTORE DELLA PALLINA")
		and _riga(out_b, "MOTORE DELLA PALLINA") != "", _riga(out_b, "MOTORE DELLA PALLINA") + " | " + _riga(out_t, "MOTORE DELLA PALLINA"))
	# il PACCHETTO del gioco esportato: dentro c'è il binario, non il testo, e il tavolo è quello del progetto
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova Pacchetto R14A"})
	p.cartella = dir.path_join("r14a_progetto/Prova.pinproj")
	DirAccess.make_dir_recursive_absolute(p.cartella)
	var atteso := p.desc.duplicate(false)
	atteso.erase("cartella_musica")
	atteso.erase("tiri_riferimento")
	var g := dir.path_join("r14a_gioco")
	var r := Esportazione.prepara_gioco(p, g)
	_prova("R14A: nel pacchetto del gioco il tavolo è BINARIO e il testo non c'è",
		bool(r.get("ok", false)) and FileAccess.file_exists(g.path_join(FileTavolo.NOME_BINARIO)) and not FileAccess.file_exists(g.path_join(FileTavolo.NOME_TESTO)),
		str(r))
	_prova("R14A: il tavolo del pacchetto è quello del progetto (confronto profondo)",
		_uguali(FileTavolo.in_byte(atteso), FileTavolo.leggi(g.path_join(FileTavolo.NOME_BINARIO))))
	# e il gioco, lanciato come dentro il pacchetto (senza dire quale tavolo), trova e legge il binario
	var gioco := Esportazione.cartella_gioco()
	if DirAccess.dir_exists_absolute(gioco):          # resti di una prova interrotta
		Esportazione._svuota(gioco)
		DirAccess.remove_absolute(gioco)
	var r2 := Esportazione.prepara_gioco(p)
	var out := _gioco("")
	Esportazione._svuota(gioco)
	if DirAccess.dir_exists_absolute(gioco):
		DirAccess.remove_absolute(gioco)
	_prova("R14A: il gioco esportato trova da solo il tavolo binario (res://gioco/)",
		bool(r2.get("ok", false)) and out.contains("formato=binario") and out.contains("res://gioco/" + FileTavolo.NOME_BINARIO)
		and out.contains("MOTORE DELLA PALLINA"), out.right(300))
	_prova("R14A: finita l'esportazione la cartella gioco/ del progetto non resta", not DirAccess.dir_exists_absolute(gioco))
	# e il SORGENTE di un Rilascio ufficiale: il testo si mette da parte per compilare e torna al suo posto
	var sorg := dir.path_join("r14a_sorgente")
	DirAccess.make_dir_recursive_absolute(sorg.path_join("gioco"))
	FileTavolo.salva(_tavolo_prova(), sorg.path_join("gioco/tavolo.tavolo"))
	var tb := Rilascio.tavolo_binario(sorg)
	var pronto := bool(tb.get("ok", false)) and FileAccess.file_exists(sorg.path_join(Rilascio.TAVOLO_BINARIO)) \
		and not FileAccess.file_exists(sorg.path_join(Rilascio.TAVOLO_TESTO))
	Rilascio.tavolo_testo(sorg, tb)
	_prova("R14A: per compilare il rilascio il gioco prende il tavolo binario, il sorgente tiene il testo",
		pronto and FileAccess.file_exists(sorg.path_join(Rilascio.TAVOLO_TESTO))
		and not FileAccess.file_exists(sorg.path_join(Rilascio.TAVOLO_BINARIO))
		and _uguali(FileTavolo.leggi(sorg.path_join(Rilascio.TAVOLO_TESTO)), _tavolo_prova()),
		"pronto=%s, testo=%s, binario=%s" % [pronto, FileAccess.file_exists(sorg.path_join(Rilascio.TAVOLO_TESTO)), FileAccess.file_exists(sorg.path_join(Rilascio.TAVOLO_BINARIO))])


func _ready() -> void:
	var cart := ProjectSettings.globalize_path(DIR)
	_prepara()
	var r := P.verifica(cart)
	_prova("old bake without manifest = «con avvisi» (integrity cannot be checked)", r["esito"] == "con avvisi" and not r["manifesto"], r["testo"])
	var m := P.scrivi_manifesto(cart, {"programma": "test"})
	_prova("manifest written with every file", m["ok"] and int(m["file"]) == 8, str(m))
	r = P.verifica(cart)
	_prova("complete bake with manifest = «riuscita»", r["esito"] == "riuscita" and r["manifesto"], r["testo"])
	# R4 (03/12): la misura dei tiri (misura2d.json) è un dato che si può perdere: se manca, il pacchetto lo DICE
	DirAccess.remove_absolute(cart.path_join("misura2d.json"))
	P.scrivi_manifesto(cart, {"programma": "test"})                 # manifesto rifatto: integrità a posto, manca il dato
	r = P.verifica(cart)
	_prova("bake without the measured physics (misura2d.json) = «con avvisi», message names the file",
		r["esito"] == "con avvisi" and "misura2d.json" in r["testo"], r["testo"])
	_scrivi("misura2d.json", JSON.stringify({"tiri": [], "prove": []}))
	P.scrivi_manifesto(cart, {"programma": "test"})
	r = P.verifica(cart)
	_prova("measure back in the bake = «riuscita» again (only the file matters here: it is read at import)",
		r["esito"] == "riuscita", r["testo"])
	_png("atlas_1.png", 17, 16)
	r = P.verifica(cart)
	_prova("changed atlas page = «parziale» (integrity)", r["esito"] == "parziale" and "atlas_1.png" in r["testo"], r["testo"])
	_prepara()
	DirAccess.remove_absolute(cart.path_join("editor2d.json"))
	r = P.verifica(cart)
	_prova("missing engine physics file (editor2d.json) = «parziale»", r["esito"] == "parziale", r["testo"])
	_prepara()
	DirAccess.remove_absolute(cart.path_join("play2d.json"))
	r = P.verifica(cart)
	_prova("missing play2d.json = «non riuscita»", r["esito"] == "non riuscita", r["testo"])
	_prepara()
	_scrivi("pacchetto.json", JSON.stringify({"schema": P.SCHEMA, "versione_schema": P.VERSIONE_SCHEMA + 1, "file": {}}))
	r = P.verifica(cart)
	_prova("newer schema = «non riuscita» with a clear message", r["esito"] == "non riuscita" and "aggiorna il plugin" in r["testo"], r["testo"])
	_prepara()
	_png("fondo.png", 30, 80)
	r = P.verifica(cart)
	_prova("background of the wrong size = warning", r["esito"] == "con avvisi" and "30x80" in r["testo"], r["testo"])
	r = P.verifica(cart.path_join("non_esiste"))
	_prova("missing folder = «non riuscita»", r["esito"] == "non riuscita", r["testo"])
	var vera := OS.get_environment("PACCHETTO_REALE")
	if vera != "":
		r = P.verifica(vera)
		print(r["testo"])
		_prova("real bake can be imported (not «non riuscita»)", r["esito"] != "non riuscita", r["testo"])
	_prova_tavolo_binario()
	print("==== PACCHETTO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
