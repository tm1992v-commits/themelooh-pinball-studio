# SPDX-License-Identifier: GPL-3.0-or-later
## Prova ME2a: il gioco della modalita' PRO (titolo, colori, regole, missioni, crediti, pagine) vive nel pack
## in gioco_tps.json, si salva con il documento e arriva nel tavolo cotto con applica_gioco.
extends Node

const Doc := preload("res://addons/themelooh_pinball_studio/editor_pro/documento_pro.gd")

var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _rimuovi(p: String) -> void:
	if DirAccess.dir_exists_absolute(p):
		var d := DirAccess.open(p)
		if d == null:
			return
		d.list_dir_begin()
		var n := d.get_next()
		while n != "":
			if n != "." and n != "..":
				var q := p.path_join(n)
				if d.current_is_dir():
					_rimuovi(q)
				else:
					DirAccess.remove_absolute(q)
			n = d.get_next()
		d.list_dir_end()
		DirAccess.remove_absolute(p)
	elif FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)

func _elenca(base: String, rel := "") -> Array:
	var out: Array = []
	var dir := base if rel == "" else base.path_join(rel)
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		out.append(f if rel == "" else rel + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_elenca(base, d if rel == "" else rel + "/" + d))
	out.sort()
	return out

func _leggi(p: String) -> String:
	if not FileAccess.file_exists(p):
		return ""
	return FileAccess.get_file_as_string(p)

func _scrivi(p: String, testo: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(testo)
	f.close()

## CL8: un tavolo nato qui ha nato_qui e il suo codice, nient'altro
func _gioco_nato(g: Dictionary) -> bool:
	return g.size() == 2 and bool(g.get("nato_qui", false)) \
		and ClassificaTavolo.codice_valido(str(g.get("codice_tavolo", "")))

func _pack_minimo(p: String) -> void:
	DirAccess.make_dir_recursive_absolute(p)
	_scrivi(p.path_join("table.json"), JSON.stringify({"parts": [], "materials": [], "collections": []}, "\t"))
	_scrivi(p.path_join("script.vbs"), "' prova\r\n")

func _ready() -> void:
	var base := ProjectSettings.globalize_path("user://prova_gioco")
	_rimuovi(base)
	DirAccess.make_dir_recursive_absolute(base)
	var modello := base.path_join("modello")
	_pack_minimo(modello)

	# ---- 1. pack senza gioco_tps.json: resta senza e con gli stessi file; tavolo Nuovo ha solo nato_qui
	var doc = Doc.new()
	var r: String = doc.apri(modello)
	_prova("1 apri pack senza gioco", r == "", r)
	_prova("1 gioco vuoto all'apertura", doc.gioco.is_empty(), str(doc.gioco))
	var salvato1 := base.path_join("salvato1")
	r = doc.salva(salvato1)
	_prova("1 salva", r == "", r)
	_prova("1 resta senza gioco_tps.json", not FileAccess.file_exists(salvato1.path_join("gioco_tps.json")))
	_prova("1 stessi file", _elenca(modello) == _elenca(salvato1), str(_elenca(salvato1)))
	var nuovo = Doc.new()
	r = nuovo.nuovo(modello)
	_prova("1 nuovo", r == "", r)
	_prova("1 nuovo ha nato_qui e un codice valido, nient'altro", _gioco_nato(nuovo.gioco), str(nuovo.gioco))
	_prova("1 nuovo: nato_qui non si imposta", nuovo.imposta_gioco("nato_qui", false) != "" and _gioco_nato(nuovo.gioco), str(nuovo.gioco))
	_prova("1 nuovo: vuotare i campi non toglie nato_qui",
		nuovo.imposta_gioco("titolo", "x") == "" and nuovo.imposta_gioco("titolo", "") == "" and _gioco_nato(nuovo.gioco), str(nuovo.gioco))

	# ---- 2. tutti i campi, salva, riapri: uguali (accenti, virgolette, righe a capo)
	var doc2 = Doc.new()
	_prova("2 apri", doc2.apri(modello) == "")
	var attesi := {
		"titolo": "Città «però»", "come_si_gioca": "Premi \"LANCIO\"\npoi la pallina",
		"missioni": "Fai 1000 punti\nperché sì", "crediti": "Un tavolo di Àccènti",
		"font": "sans", "font_titolo": "serif",
		"col_a": "#ff8000", "col_b": "#204080", "col_fondo": "#000010cc",
		"col_pannello": "#101020ee", "col_testo": "#ffffff",
		"pagine": [{"titolo": "Storia", "testo": "Riga 1\nRiga \"2\""}, {"titolo": "Altro", "testo": "Città"}],
	}
	var errori: Array = []
	for c in attesi:
		var e: String = doc2.imposta_gioco(c, attesi[c])
		if e != "":
			errori.append(c + ": " + e)
	_prova("2 imposta tutti i campi", errori.is_empty(), str(errori))
	var salvato2 := base.path_join("salvato2")
	r = doc2.salva(salvato2)
	_prova("2 salva", r == "", r)
	_prova("2 gioco_tps.json scritto", FileAccess.file_exists(salvato2.path_join("gioco_tps.json")))
	var doc3 = Doc.new()
	r = doc3.apri(salvato2)
	_prova("2 riapri", r == "", r)
	_prova("2 gioco uguale dopo riapri", doc3.gioco == doc2.gioco, str(doc3.gioco).left(200))
	_prova("2 testi uguali", str(doc3.gioco.get("titolo", "")) == attesi["titolo"] \
		and str(doc3.gioco.get("come_si_gioca", "")) == attesi["come_si_gioca"] \
		and str(doc3.gioco.get("missioni", "")) == attesi["missioni"] \
		and str(doc3.gioco.get("crediti", "")) == attesi["crediti"])
	_prova("2 pagine uguali", doc3.gioco.get("pagine") == attesi["pagine"], str(doc3.gioco.get("pagine")))
	_prova("2 colori validi e uguali", Color.html_is_valid(str(doc3.gioco.get("col_a", ""))) \
		and Color.html(str(doc3.gioco.get("col_a", ""))) == Color.html(attesi["col_a"]) \
		and Color.html(str(doc3.gioco.get("col_fondo", ""))) == Color.html(attesi["col_fondo"]), str(doc3.gioco))

	# ---- 3. annulla e ripeti
	var d3 = Doc.new()
	d3.apri(modello)
	d3.imposta_gioco("titolo", "Prima")
	d3.imposta_gioco("titolo", "Dopo")
	_prova("3 valore messo", str(d3.gioco.get("titolo", "")) == "Dopo", str(d3.gioco))
	_prova("3 annulla", d3.annulla() and str(d3.gioco.get("titolo", "")) == "Prima", str(d3.gioco))
	_prova("3 ripeti", d3.ripeti() and str(d3.gioco.get("titolo", "")) == "Dopo", str(d3.gioco))
	_prova("3 annulla fino in fondo", d3.annulla() and d3.annulla() and d3.gioco.is_empty(), str(d3.gioco))

	# ---- 4. riempire, salvare, svuotare e salvare
	var pack4 := base.path_join("pack4")
	_pack_minimo(pack4)
	var d4 = Doc.new()
	d4.apri(pack4)
	d4.imposta_gioco("crediti", "Fatti in casa")
	d4.imposta_gioco("missioni", "Missioni una")
	var r4a: String = d4.salva()
	_prova("4 salva con gioco", r4a == "" and FileAccess.file_exists(pack4.path_join("gioco_tps.json")), r4a)
	_prova("4 crediti vuoti: la chiave resta e vale stringa vuota",
		d4.imposta_gioco("crediti", "") == "" and d4.gioco.has("crediti") \
			and d4.gioco["crediti"] is String and str(d4.gioco.get("crediti", "x")) == "", str(d4.gioco))
	var r4b: String = d4.salva()
	_prova("4 salva con crediti vuoti", r4b == "", r4b)
	var g4 = JSON.parse_string(_leggi(pack4.path_join("gioco_tps.json")))
	_prova("4 crediti vuoti anche nel file salvato",
		g4 is Dictionary and g4.has("crediti") and g4["crediti"] is String and str(g4.get("crediti", "x")) == "", str(g4))
	var d4r = Doc.new()
	d4r.apri(pack4)
	_prova("4 riaperto: crediti c'e' e vale stringa vuota",
		d4r.gioco.has("crediti") and d4r.gioco["crediti"] is String and str(d4r.gioco.get("crediti", "x")) == "", str(d4r.gioco))
	_prova("4 missioni svuotate: la chiave sparisce",
		d4.imposta_gioco("missioni", "") == "" and not d4.gioco.has("missioni"), str(d4.gioco))
	_prova("4 crediti null: la chiave sparisce",
		d4.imposta_gioco("crediti", null) == "" and not d4.gioco.has("crediti"), str(d4.gioco))
	var r4c: String = d4.salva()
	_prova("4 salva senza crediti", r4c == "", r4c)
	var g4b = JSON.parse_string(_leggi(pack4.path_join("gioco_tps.json")))
	_prova("4 senza crediti: nel file resta solo il codice del tavolo",
		g4b is Dictionary and g4b.keys() == ["codice_tavolo"], str(g4b))
	# salva, cambia, salva, annulla, salva: il codice e' sempre lo stesso
	var cod4: String = str(d4.gioco["codice_tavolo"])
	d4.imposta_gioco("crediti", "Altro")
	d4.salva()
	while d4.annulla():
		pass
	d4.salva()
	_prova("4 annulla e risalva: stesso codice", ClassificaTavolo.codice_valido(cod4) and str(d4.gioco.get("codice_tavolo", "")) == cod4 and _leggi(pack4.path_join("gioco_tps.json")).contains(cod4), str(d4.gioco))

	# ---- 5. campo sconosciuto e colore sbagliato rifiutati senza passi
	var d5 = Doc.new()
	d5.apri(modello)
	d5.imposta_gioco("titolo", "Titolo")
	var v5: int = d5.versione
	var p5: int = d5._passi.size()
	_prova("5 campo sconosciuto rifiutato", d5.imposta_gioco("boh", "x") != "")
	_prova("5 nato_qui rifiutato", d5.imposta_gioco("nato_qui", true) != "")
	_prova("5 colore sbagliato rifiutato", d5.imposta_gioco("col_a", "non-un-colore") != "")
	_prova("5 colore non testo rifiutato", d5.imposta_gioco("col_b", 12) != "")
	_prova("5 pagine sbagliate rifiutate", d5.imposta_gioco("pagine", [1]) != "" and d5.imposta_gioco("pagine", "no") != "")
	_prova("5 niente passi ne' versione", d5.versione == v5 and d5._passi.size() == p5 \
		and d5.gioco == {"titolo": "Titolo"}, str(d5.gioco))
	_prova("5 valore uguale: nessun passo", d5.imposta_gioco("titolo", "Titolo") == "" and d5.versione == v5, str(d5.versione))

	# ---- 6. file rotto: il tavolo si apre lo stesso
	var pack6 := base.path_join("pack6")
	_pack_minimo(pack6)
	_scrivi(pack6.path_join("gioco_tps.json"), "{questo non e' un dizionario")
	var d6 = Doc.new()
	var r6: String = d6.apri(pack6)
	_prova("6 file rotto: si apre lo stesso", r6 == "" and d6.gioco.is_empty(), r6 + " / " + str(d6.gioco))
	_scrivi(pack6.path_join("gioco_tps.json"), "[1, 2, 3]")
	var d6b = Doc.new()
	_prova("6 non dizionario: gioco vuoto", d6b.apri(pack6) == "" and d6b.gioco.is_empty(), str(d6b.gioco))

	# ---- 7. salva_copia lo porta con se'
	var doc7 = Doc.new()
	_prova("7 apri per copia", doc7.apri(salvato2) == "")
	var copia7 := base.path_join("copia7")
	var r7: String = doc7.salva_copia(copia7)
	_prova("7 salva_copia", r7 == "", r7)
	_prova("7 gioco_tps.json nella copia", _leggi(copia7.path_join("gioco_tps.json")) != "" \
		and _leggi(copia7.path_join("gioco_tps.json")) == _leggi(salvato2.path_join("gioco_tps.json")))

	# ---- 8. applica_gioco
	var desc_vuoto := {"titolo": "vecchio", "attribuzione": {"nome": "Origine", "autori": "Tale", "riga": "Tavolo originale: Origine di Tale"}}
	var prima := desc_vuoto.duplicate(true)
	PontePro.applica_gioco(desc_vuoto, {})
	_prova("8 con {} il desc resta identico", desc_vuoto == prima, str(desc_vuoto))
	var desc8 := {"attribuzione": {"nome": "Origine", "autori": "Tale", "riga": "Tavolo originale: Origine di Tale"}}
	var g8 := {"titolo": "Città", "come_si_gioca": "Regole mie", "missioni": "M1", "crediti": "C mia",
		"font": "sans", "font_titolo": "serif", "col_a": "ff8000ff", "col_b": "204080ff",
		"col_fondo": "000010cc", "col_pannello": "101020ee", "col_testo": "ffffffff",
		"pagine": [{"titolo": "P", "testo": "T"}]}
	PontePro.applica_gioco(desc8, g8)
	var m8: Dictionary = desc8.get("menu", {}) if desc8.get("menu") is Dictionary else {}
	_prova("8 come_si_gioca diventa regole", str(m8.get("regole", "")) == "Regole mie", str(m8))
	_prova("8 colori di tipo Color", m8.get("col_a") is Color and m8.get("col_b") is Color and m8.get("col_fondo") is Color \
		and m8.get("col_pannello") is Color and m8.get("col_testo") is Color \
		and (m8["col_a"] as Color) == Color.html("ff8000ff"), str(m8.get("col_a")))
	_prova("8 titolo in maiuscolo anche in desc", str(desc8.get("titolo", "")) == "CITTÀ" and str(m8.get("titolo", "")) == "Città", str(desc8.get("titolo")))
	_prova("8 pagine copiate", m8.get("pagine") == [{"titolo": "P", "testo": "T"}], str(m8.get("pagine")))
	_prova("8 missioni crediti font", str(m8.get("missioni", "")) == "M1" and str(m8.get("crediti", "")) == "C mia" \
		and str(m8.get("font", "")) == "sans" and str(m8.get("font_titolo", "")) == "serif")
	_prova("8 senza nato_qui l'attribuzione resta", desc8.get("attribuzione") is Dictionary \
		and str(desc8["attribuzione"].get("autori", "")) == "Tale" and not desc8.has("gioco_info"), str(desc8))
	var desc9 := {"attribuzione": {"nome": "Origine", "autori": "Tale", "riga": "Tavolo originale: Origine di Tale"}}
	PontePro.applica_gioco(desc9, {"nato_qui": true, "titolo": "Fatto qui"})
	_prova("8 nato_qui: attribuzione sparisce", not desc9.has("attribuzione"), str(desc9))
	_prova("8 nato_qui: autori in gioco_info.autore", desc9.get("gioco_info") is Dictionary \
		and str(desc9["gioco_info"].get("autore", "")) == "Tale", str(desc9.get("gioco_info")))
	_prova("8 nato_qui non finisce in menu", not (desc9.get("menu", {}) as Dictionary).has("nato_qui"), str(desc9.get("menu")))
	_prova("8 nato_qui: titolo in maiuscolo", str(desc9.get("titolo", "")) == "FATTO QUI", str(desc9.get("titolo")))
	var desc10 := {"attribuzione": {"nome": "Origine", "riga": "Tavolo originale: Origine"}}
	PontePro.applica_gioco(desc10, {"nato_qui": true})
	_prova("8 nato_qui senza autori: niente gioco_info", not desc10.has("attribuzione") and not desc10.has("gioco_info"), str(desc10))

	# ---- 9. salva con un altro nome (cartella nuova) lo conserva
	var doc11 = Doc.new()
	doc11.apri(modello)
	doc11.imposta_gioco("titolo", "Altro nome")
	var altra := base.path_join("altra_cartella")
	var r11: String = doc11.salva(altra)
	_prova("9 salva in cartella nuova", r11 == "" and FileAccess.file_exists(altra.path_join("gioco_tps.json")), r11)
	var doc12 = Doc.new()
	_prova("9 riaperto lo conserva", doc12.apri(altra) == "" and str(doc12.gioco.get("titolo", "")) == "Altro nome", str(doc12.gioco))

	# ---- 10. tabellone: campi buoni e sbagliati, annulla/ripeti, rinomina e togli immagine
	var pack10 := base.path_join("pack10")
	_pack_minimo(pack10)
	DirAccess.make_dir_recursive_absolute(pack10.path_join("images"))
	_scrivi(pack10.path_join("images/Fondo.json"), JSON.stringify({"import_path": "Fondo.png"}))
	var img10 := Image.create(4, 2, false, Image.FORMAT_RGBA8)
	img10.fill(Color(1, 0, 0))
	img10.save_png(pack10.path_join("images/Fondo.png"))
	var d10 = Doc.new()
	_prova("10 apri pack con immagine", d10.apri(pack10) == "" and d10.immagini.has("Fondo"), str(d10.immagini.keys()))
	_prova("10 immagine inesistente rifiutata", d10.imposta_gioco("tab_immagine", "Boh") != "" and not d10.gioco.has("tab_immagine"), str(d10.gioco))
	var e10: Array = [d10.imposta_gioco("tab_immagine", "Fondo"), d10.imposta_gioco("tab_x", 10),
		d10.imposta_gioco("tab_y", 5), d10.imposta_gioco("tab_largo", 60), d10.imposta_gioco("tab_alto", 50)]
	_prova("10 campi buoni", e10.count("") == e10.size() \
		and str(d10.gioco.get("tab_immagine", "")) == "Fondo" \
		and float(d10.gioco.get("tab_x", -1)) == 10.0 and float(d10.gioco.get("tab_alto", -1)) == 50.0, str(e10))
	_prova("10 numeri sbagliati rifiutati",
		d10.imposta_gioco("tab_x", -1) != "" and d10.imposta_gioco("tab_x", 101) != "" \
		and d10.imposta_gioco("tab_x", "boh") != "" and d10.imposta_gioco("tab_largo", 4) != "" \
		and d10.imposta_gioco("tab_alto", 4) != "" and d10.imposta_gioco("tab_x", 50) != "" \
		and d10.imposta_gioco("tab_alto", 96) != "" and float(d10.gioco.get("tab_x", -1)) == 10.0, str(d10.gioco))
	_prova("10 annulla toglie tab_alto", d10.annulla() and not d10.gioco.has("tab_alto"), str(d10.gioco))
	_prova("10 ripeti rimette tab_alto", d10.ripeti() and float(d10.gioco.get("tab_alto", -1)) == 50.0, str(d10.gioco))
	_prova("10 campo vuoto toglie il numero", d10.imposta_gioco("tab_largo", "") == "" and not d10.gioco.has("tab_largo"), str(d10.gioco))
	_prova("10 annulla rimette il numero", d10.annulla() and float(d10.gioco.get("tab_largo", -1)) == 60.0, str(d10.gioco))
	var er10: String = d10.rinomina_risorsa("immagine", "Fondo", "Cielo")
	_prova("10 rinomina: il tabellone segue", er10 == "" and d10.immagini.has("Cielo") \
		and str(d10.gioco.get("tab_immagine", "")) == "Cielo", er10 + " " + str(d10.gioco))
	_prova("10 annulla rinomina: tabellone torna", d10.annulla() and d10.immagini.has("Fondo") \
		and str(d10.gioco.get("tab_immagine", "")) == "Fondo", str(d10.gioco))
	_prova("10 ripeti rinomina: tabellone segue", d10.ripeti() and str(d10.gioco.get("tab_immagine", "")) == "Cielo", str(d10.gioco))
	var passi10: int = d10._passi.size()
	d10.togli_risorsa("immagine", "Cielo")
	_prova("10 togli immagine: campo tolto nello stesso passo",
		not d10.immagini.has("Cielo") and not d10.gioco.has("tab_immagine") and d10._passi.size() == passi10 + 1, str(d10.gioco))
	_prova("10 annulla togli: immagine e campo tornano", d10.annulla() and d10.immagini.has("Cielo") \
		and str(d10.gioco.get("tab_immagine", "")) == "Cielo", str(d10.gioco))

	# ---- 11. applica_tabellone su una cottura finta
	var c11 := base.path_join("cottura11")
	DirAccess.make_dir_recursive_absolute(c11)
	var p2d_testo := '{"formato_play2d": 1, "schermo": {"fascia": 0.08, "punteggio": [0.2, 0.01, 0.6, 0.0675]}}'
	_scrivi(c11.path_join("play2d.json"), p2d_testo)
	var d11 = Doc.new()
	var e11a: String = PontePro.applica_tabellone(c11, pack10, d11)
	_prova("11 senza campi: nessun errore", e11a == "", e11a)
	_prova("11 senza campi: play2d.json identico byte per byte", _leggi(c11.path_join("play2d.json")) == p2d_testo)
	_prova("11 senza campi: nessun fondale.png", not FileAccess.file_exists(c11.path_join("fondale.png")))
	d11.gioco = {"tab_immagine": "Fondo", "tab_x": 25, "tab_y": 10, "tab_largo": 50, "tab_alto": 60}
	var e11: String = PontePro.applica_tabellone(c11, pack10, d11)
	_prova("11 applica senza errore", e11 == "", e11)
	_prova("11 fondale.png nella cottura", FileAccess.file_exists(c11.path_join("fondale.png")))
	var j11 = JSON.parse_string(_leggi(c11.path_join("play2d.json")))
	var sc11: Dictionary = (j11 as Dictionary).get("schermo", {}) if j11 is Dictionary else {}
	var retro11: Array = sc11.get("retro", []) if sc11.get("retro") is Array else []
	var punt11: Array = sc11.get("punteggio", []) if sc11.get("punteggio") is Array else []
	_prova("11 retro [0,0,1,0.08]", retro11.size() == 4 and absf(float(retro11[0])) <= 0.0001 \
		and absf(float(retro11[1])) <= 0.0001 and absf(float(retro11[2]) - 1.0) <= 0.0001 \
		and absf(float(retro11[3]) - 0.08) <= 0.0001, str(retro11))
	_prova("11 punteggio dentro la fascia", punt11.size() == 4 and absf(float(punt11[0]) - 0.25) <= 0.0001 \
		and absf(float(punt11[1]) - 0.008) <= 0.0001 and absf(float(punt11[2]) - 0.5) <= 0.0001 \
		and absf(float(punt11[3]) - 0.048) <= 0.0001, str(punt11))
	var c11b := base.path_join("cottura11b")
	DirAccess.make_dir_recursive_absolute(c11b)
	_scrivi(c11b.path_join("play2d.json"), p2d_testo)
	var d11b = Doc.new()
	d11b.gioco = {"tab_x": 0}
	PontePro.applica_tabellone(c11b, pack10, d11b)
	var j11b = JSON.parse_string(_leggi(c11b.path_join("play2d.json")))
	var sc11b: Dictionary = (j11b as Dictionary).get("schermo", {}) if j11b is Dictionary else {}
	var punt11b: Array = sc11b.get("punteggio", []) if sc11b.get("punteggio") is Array else []
	_prova("11 solo un numero: gli altri restano la posizione di oggi",
		punt11b.size() == 4 and absf(float(punt11b[0])) <= 0.0001 and absf(float(punt11b[1]) - 0.01) <= 0.0001 \
		and absf(float(punt11b[2]) - 0.6) <= 0.0001 and absf(float(punt11b[3]) - 0.0675) <= 0.0001, str(punt11b))
	_prova("11 solo numeri: nessun fondale.png", not FileAccess.file_exists(c11b.path_join("fondale.png")))

	# ---- 12. ME2d: sfondo dietro al tavolo (campo, annulla/ripeti, rinomina, togli) e sfondo.png nella cottura
	var pack12 := base.path_join("pack12")
	_pack_minimo(pack12)
	DirAccess.make_dir_recursive_absolute(pack12.path_join("images"))
	_scrivi(pack12.path_join("images/Fondo.json"), JSON.stringify({"import_path": "Fondo.png"}))
	_scrivi(pack12.path_join("images/Sfondo.json"), JSON.stringify({"import_path": "Sfondo.png"}))
	var img_fondo12 := Image.create(4, 2, false, Image.FORMAT_RGBA8)
	img_fondo12.fill(Color(1, 0, 0))
	img_fondo12.save_png(pack12.path_join("images/Fondo.png"))
	var img_sfondo12 := Image.create(5, 3, false, Image.FORMAT_RGBA8)
	img_sfondo12.fill(Color(0.2, 0.6, 0.9))
	img_sfondo12.save_png(pack12.path_join("images/Sfondo.png"))
	var d12 = Doc.new()
	_prova("12 apri pack con due immagini", d12.apri(pack12) == "" and d12.immagini.has("Sfondo") and d12.immagini.has("Fondo"), str(d12.immagini.keys()))
	_prova("12 sfondo inesistente rifiutato", d12.imposta_gioco("sfondo_immagine", "Boh") != "" and not d12.gioco.has("sfondo_immagine"), str(d12.gioco))
	_prova("12 imposta sfondo", d12.imposta_gioco("sfondo_immagine", "Sfondo") == "" \
		and str(d12.gioco.get("sfondo_immagine", "")) == "Sfondo", str(d12.gioco))
	_prova("12 annulla toglie lo sfondo", d12.annulla() and not d12.gioco.has("sfondo_immagine"), str(d12.gioco))
	_prova("12 ripeti rimette lo sfondo", d12.ripeti() and str(d12.gioco.get("sfondo_immagine", "")) == "Sfondo", str(d12.gioco))
	var er12: String = d12.rinomina_risorsa("immagine", "Sfondo", "Cielo")
	_prova("12 rinomina: lo sfondo segue", er12 == "" and str(d12.gioco.get("sfondo_immagine", "")) == "Cielo", er12 + " " + str(d12.gioco))
	_prova("12 annulla rinomina: lo sfondo torna", d12.annulla() and str(d12.gioco.get("sfondo_immagine", "")) == "Sfondo", str(d12.gioco))
	_prova("12 ripeti rinomina: lo sfondo segue", d12.ripeti() and str(d12.gioco.get("sfondo_immagine", "")) == "Cielo", str(d12.gioco))
	d12.imposta_gioco("tab_immagine", "Cielo")
	var passi12: int = d12._passi.size()
	d12.togli_risorsa("immagine", "Cielo")
	_prova("12 togli immagine: tabellone e sfondo tolti nello stesso passo",
		not d12.immagini.has("Cielo") and not d12.gioco.has("tab_immagine") and not d12.gioco.has("sfondo_immagine") \
			and d12._passi.size() == passi12 + 1, str(d12.gioco) + " passi " + str(d12._passi.size() - passi12))
	_prova("12 annulla togli: tabellone e sfondo tornano", d12.annulla() \
		and str(d12.gioco.get("tab_immagine", "")) == "Cielo" and str(d12.gioco.get("sfondo_immagine", "")) == "Cielo", str(d12.gioco))
	var c12 := base.path_join("cottura12")
	DirAccess.make_dir_recursive_absolute(c12)
	_scrivi(c12.path_join("play2d.json"), p2d_testo)
	var d12c = Doc.new()
	d12c.gioco = {"sfondo_immagine": "Sfondo"}
	var e12a: String = PontePro.applica_tabellone(c12, pack12, d12c)
	_prova("12 sfondo applicato senza errore", e12a == "", e12a)
	_prova("12 play2d.json non toccato dallo sfondo", _leggi(c12.path_join("play2d.json")) == p2d_testo)
	var sf12 := c12.path_join("sfondo.png")
	_prova("12 sfondo.png nella cottura", FileAccess.file_exists(sf12))
	if FileAccess.file_exists(sf12):
		var orig12 := Image.load_from_file(pack12.path_join("images/Sfondo.png"))
		var cop12 := Image.load_from_file(sf12)
		_prova("12 sfondo.png con gli stessi pixel dell'originale",
			orig12 != null and cop12 != null and cop12.get_width() == 5 and cop12.get_height() == 3 \
				and cop12.get_data() == orig12.get_data(),
			str(cop12.get_size() if cop12 != null else Vector2i.ZERO))
	else:
		_prova("12 sfondo.png con gli stessi pixel dell'originale", false, "manca sfondo.png")
	d12c.gioco = {"sfondo_immagine": ""}
	var e12b: String = PontePro.applica_tabellone(c12, pack12, d12c)
	_prova("12 campo svuotato: sfondo.png tolto", e12b == "" and not FileAccess.file_exists(sf12), e12b)
	d12c.gioco = {"tab_immagine": "Fondo", "tab_x": 25, "tab_y": 10, "tab_largo": 50, "tab_alto": 60,
		"sfondo_immagine": "Sfondo"}
	var e12c: String = PontePro.applica_tabellone(c12, pack12, d12c)
	var j12 = JSON.parse_string(_leggi(c12.path_join("play2d.json")))
	var sc12: Dictionary = (j12 as Dictionary).get("schermo", {}) if j12 is Dictionary else {}
	_prova("12 tabellone e sfondo insieme: fondale.png e sfondo.png",
		e12c == "" and FileAccess.file_exists(c12.path_join("fondale.png")) and FileAccess.file_exists(sf12) \
			and sc12.get("retro") is Array, e12c + " " + str(sc12.keys()))

	# ---- 13. CL8: codice del tavolo e versione delle regole
	var na13 = Doc.new()
	na13.nuovo(modello)
	var nb13 = Doc.new()
	nb13.nuovo(modello)
	var ca13 := str(na13.gioco.get("codice_tavolo", ""))
	var cb13 := str(nb13.gioco.get("codice_tavolo", ""))
	_prova("13 due nuovi: codici validi e diversi", ClassificaTavolo.codice_valido(ca13) \
		and ClassificaTavolo.codice_valido(cb13) and ca13 != cb13, ca13 + " / " + cb13)
	var pack13 := base.path_join("pack13")
	_pack_minimo(pack13)
	var d13 = Doc.new()
	_prova("13 apri pack senza gioco", d13.apri(pack13) == "" and d13.gioco.is_empty(), str(d13.gioco))
	d13.imposta_gioco("titolo", "Con codice")
	var r13: String = d13.salva()
	var cod13 := str(d13.gioco.get("codice_tavolo", ""))
	_prova("13 salva crea il codice", r13 == "" and ClassificaTavolo.codice_valido(cod13), r13 + " " + str(d13.gioco))
	var d13b = Doc.new()
	_prova("13 salva e riapri: stesso codice", d13b.apri(pack13) == "" \
		and str(d13b.gioco.get("codice_tavolo", "")) == cod13, str(d13b.gioco))
	var copia13 := base.path_join("copia13")
	var rc13: String = d13.salva_copia(copia13)
	var d13c = Doc.new()
	_prova("13 salva_copia: stesso codice", rc13 == "" and d13c.apri(copia13) == "" \
		and str(d13c.gioco.get("codice_tavolo", "")) == cod13, rc13 + " " + str(d13c.gioco))
	var desc13 := {}
	PontePro.applica_gioco(desc13, {"codice_tavolo": cod13, "versione_regole": 3})
	_prova("13 applica_gioco porta codice e versione", str(desc13.get("codice_tavolo", "")) == cod13 \
		and int(desc13.get("versione_regole", 0)) == 3, str(desc13))
	var desc13b := {"codice_tavolo": "x", "versione_regole": 9}
	PontePro.applica_gioco(desc13b, {"codice_tavolo": "non-valido", "versione_regole": 2})
	_prova("13 applica_gioco: codice non valido non tocca13 desc", str(desc13b.get("codice_tavolo", "")) == "x" \
		and int(desc13b.get("versione_regole", 0)) == 9, str(desc13b))
	var d13d = Doc.new()
	d13d.apri(modello)
	var solo13 := base.path_join("solo13")
	var rs13: String = d13d.salva(solo13)
	_prova("13 pack importato senza gioco: dopo salva nessun gioco_tps.json", rs13 == "" \
		and d13d.gioco.is_empty() and not FileAccess.file_exists(solo13.path_join("gioco_tps.json")),
		rs13 + " " + str(d13d.gioco))

	print("==== GIOCO PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
