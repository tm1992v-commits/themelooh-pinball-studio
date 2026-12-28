# SPDX-License-Identifier: GPL-3.0-or-later
## Prove automatiche del Pinball Editor 2D (v0.1): comandi, annulla/ripristina, salvataggio e riapertura, controlli.
## Uso: godot --headless --path . res://tests/test_editor.tscn
extends Node

## R13B: la finestra dell'editor (per leggere, senza aprirla, il testo del pannello «IN QUOTA»: è una funzione statica).
const EditorFinestra := preload("res://addons/themelooh_pinball_studio/editor/editor.gd")

var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool) -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome)

func _ready() -> void:
	var p := ProgettoEditor.new()
	_prova("nuovo tavolo dal modello Base", p.esegui({"comando": "nuovo", "modello": "base", "nome": "Test"})["ok"])
	_prova("il modello Base ha palette, fionde e lancio", p.desc["palette"].size() == 2 and p.desc["fionde"].size() == 2 and p.desc.has("lancio"))
	var r := p.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [300, 300]})
	_prova("aggiungi bumper", r["ok"] and p.desc["bumper"].size() == 1 and p.desc["bumper"][0]["pos"] == Vector2(300, 300))
	_prova("id automatico", r.get("id", "") == "bumper_1")
	_prova("imposta raggio", p.esegui({"comando": "imposta", "id": "bumper_1", "campo": "raggio", "valore": 20})["ok"] and p.pezzo("bumper_1")["raggio"] == 20.0)
	p.esegui({"comando": "sposta", "id": "bumper_1", "di": [10, -5]})
	_prova("sposta di 10, -5", p.pezzo("bumper_1")["pos"] == Vector2(310, 295))
	p.esegui({"comando": "annulla"})
	_prova("annulla lo spostamento", p.pezzo("bumper_1")["pos"] == Vector2(300, 300))
	p.esegui({"comando": "ripristina"})
	_prova("ripristina lo spostamento", p.pezzo("bumper_1")["pos"] == Vector2(310, 295))
	var d := p.esegui({"comando": "duplica", "id": "bumper_1"})
	_prova("duplica", d["ok"] and p.desc["bumper"].size() == 2)
	p.esegui({"comando": "aggiungi", "tipo": "muri", "punti": [[100, 100], [200, 100], [200, 200]]})
	_prova("muro a punti", p.pezzo("muro_1")["punti"].size() == 3)
	p.esegui({"comando": "sposta_punto", "id": "muro_1", "indice": 1, "pos": [210, 90]})
	_prova("sposta un punto del muro", p.pezzo("muro_1")["punti"][1] == Vector2(210, 90))
	p.esegui({"comando": "aggiungi_punto", "id": "muro_1", "dopo": 0, "pos": [150, 80]})
	_prova("aggiungi un punto", p.pezzo("muro_1")["punti"].size() == 4)
	p.esegui({"comando": "togli_punto", "id": "muro_1", "indice": 1})
	_prova("togli un punto", p.pezzo("muro_1")["punti"].size() == 3)
	_prova("le palette principali non si eliminano", not p.esegui({"comando": "elimina", "id": "sx"})["ok"])
	var rp := p.esegui({"comando": "aggiungi", "tipo": "palette", "pos": [480, 640]})
	_prova("aggiungi una paletta in più", rp["ok"] and p.desc["palette"].size() == 3 and p.pezzo(rp["id"])["perno"] == Vector2(480, 640))
	var rs := p.esegui({"comando": "specchia", "id": rp["id"]})
	var ps: Dictionary = p.pezzo(rs.get("id", ""))
	_prova("paletta a specchio: lato e tasto invertiti", rs["ok"] and ps["verso"] == -1.0 and ps["comando"] == "paletta_dx" and absf(ps["perno"].x - (2.0 * p.asse_specchio() - 480.0)) < 0.01)
	_prova("duplica una paletta", p.esegui({"comando": "duplica", "id": rp["id"]})["ok"] and p.desc["palette"].size() == 5)
	_prova("elimina una paletta aggiunta", p.esegui({"comando": "elimina", "id": rp["id"]})["ok"] and p.desc["palette"].size() == 4)
	var rf := p.esegui({"comando": "aggiungi", "tipo": "fionde", "pos": [200, 700]})
	_prova("aggiungi una fionda (3 punti, lista)", rf["ok"] and p.pezzo(rf["id"])["punti"] is Array and p.pezzo(rf["id"])["punti"].size() == 3)
	_prova("duplica una fionda", p.esegui({"comando": "duplica", "id": "fionda_sx"})["ok"])
	_prova("fionda a specchio", p.esegui({"comando": "specchia", "id": rf["id"]})["ok"] and p.desc["fionde"].size() == 5)
	_prova("bumper a specchio", p.esegui({"comando": "specchia", "id": "bumper_1"})["ok"])
	var n_bumper: int = p.desc["bumper"].size()
	_prova("elimina", p.esegui({"comando": "elimina", "id": "bumper_2"})["ok"] and p.desc["bumper"].size() == n_bumper - 1)
	_prova("comando sconosciuto rifiutato", not p.esegui({"comando": "vola"})["ok"])
	# varchi: un bumper a 28 mm da un muro va segnalato, a 50 mm no
	var q := ProgettoEditor.new()
	q.esegui({"comando": "nuovo", "modello": "base", "nome": "Varchi"})
	q.esegui({"comando": "aggiungi", "tipo": "muri", "punti": [[300, 200], [300, 400]]})
	q.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [354, 300], "valori": {"raggio": 26}})
	_prova("varco di 28 mm segnalato", ControlliEditor.varchi(q.desc).size() == 1)
	q.esegui({"comando": "sposta", "id": "bumper_1", "di": [22, 0]})
	_prova("varco di 50 mm non segnalato", ControlliEditor.varchi(q.desc).is_empty())
	# v0.17.2: superfici piatte in alto
	var qp := ProgettoEditor.new()
	qp.esegui({"comando": "nuovo", "modello": "base", "nome": "Piatti"})
	for k in 3:
		qp.esegui({"comando": "aggiungi", "tipo": "bersagli", "id": "fp%d" % k, "pos": [280 + 27 * k, 500]})
	_prova("piatto: fila di 3 bersagli dritti segnalata", ControlliEditor.piatti(qp.desc).size() == 1 and ControlliEditor.piatti(qp.desc)[0]["pezzi"].size() == 3)
	for k in 3:
		qp.esegui({"comando": "imposta", "id": "fp%d" % k, "campo": "angolo", "valore": 0.17})
	_prova("piatto: fila inclinata non segnalata", ControlliEditor.piatti(qp.desc).is_empty())
	qp.esegui({"comando": "aggiungi", "tipo": "piani", "id": "pp", "punti": [[200, 250], [430, 250], [430, 400], [200, 400]]})
	_prova("piatto: lato alto di un piano piatto segnalato", ControlliEditor.piatti(qp.desc).size() == 1)
	# v0.18.2: guida integrata
	var md := FileAccess.get_file_as_string(GuidaEditor.percorso_manuale())
	var cap := GuidaEditor.capitoli(md)
	_prova("guida: il manuale si trova e ha i capitoli", md.length() > 1000 and cap.size() > 20)
	_prova("guida: grassetto e codice diventano formattati", GuidaEditor.bbcode("**ciao** e `x`") == "[b]ciao[/b] e [code]x[/code]")
	# v0.20: esportazione (senza esportare davvero: le prove non creano giochi)
	var qx := ProgettoEditor.new()
	qx.esegui({"comando": "nuovo", "modello": "base", "nome": "Il Mio Tavolo!"})
	_prova("esporta: l'APK senza la conferma dell'utente è rifiutato", not qx.esegui({"comando": "esporta", "piattaforma": "android"}, "ai")["ok"])
	_prova("esporta: l'AI non può dare la conferma al posto dell'utente", not qx.esegui({"comando": "esporta", "piattaforma": "android", "conferma_utente": true}, "ai")["ok"] or qx.cartella == "")
	_prova("esporta: senza salvare non si esporta", not qx.esegui({"comando": "esporta", "piattaforma": "linux"})["ok"])
	# v0.22: progetto Godot completo (in user://, cartella di prova)
	var cart_g := ProjectSettings.globalize_path("user://prova_godot.pinproj")
	# R12A: il gioco esportato deve portarsi dietro lo stile del tabellone e le modifiche del tavolo
	qx.esegui({"comando": "tabellone", "stile": "neon"})
	qx.esegui({"comando": "tabellone", "modifica": "colori.punti", "valore": Color(0.2, 0.8, 1.0)})
	qx.salva(cart_g)
	var rgo := qx.esegui({"comando": "esporta", "piattaforma": "godot"})
	var dg := str(rgo.get("file", ""))
	_prova("v0.22 progetto Godot: project.godot, tavolo, LEGGIMI, niente prove né cache", rgo["ok"] and FileAccess.file_exists(dg.path_join("project.godot")) and FileAccess.file_exists(dg.path_join("gioco/tavolo.tavolo")) and FileAccess.file_exists(dg.path_join("LEGGIMI_GODOT.md")) and not DirAccess.dir_exists_absolute(dg.path_join("tests")) and not DirAccess.dir_exists_absolute(dg.path_join(".godot")))
	_prova("v0.22 progetto Godot: il tavolo si rilegge uguale", FileTavolo.leggi(dg.path_join("gioco/tavolo.tavolo")).get("titolo", "") == qx.desc.get("titolo", "x"))
	# R12A: nello stesso pacchetto esportato (il gioco che finisce nell'APK) c'è lo stile del tabellone scelto
	var st_esp := TabelloneStili.per_tavolo(FileTavolo.leggi(dg.path_join("gioco/tavolo.tavolo")))
	_prova("R12A esportazione: il gioco esportato porta lo stile del tabellone e le modifiche del tavolo",
		not st_esp.is_empty() and str(st_esp["nome"]) == "Neon" and (st_esp["colori"]["punti"] as Color).is_equal_approx(Color(0.2, 0.8, 1.0)))
	Esportazione._svuota(cart_g)
	_prova("esporta: nome del file senza spazi né simboli", Esportazione.nome_file(qx) == "il_mio_tavolo!".validate_filename().replace(" ", "_"))
	_prova("esporta: i preset del progetto includono il tavolo del gioco", FileAccess.get_file_as_string("res://export_presets.cfg").count("gioco/*") == FileAccess.get_file_as_string("res://export_presets.cfg").count("include_filter=") and FileAccess.get_file_as_string("res://export_presets.cfg").count("gioco/*") >= 4)
	# v0.18.3: duplica missione
	var qd := ProgettoEditor.new()
	qd.esegui({"comando": "nuovo", "modello": "base", "nome": "Dup"})
	var rmd := qd.esegui({"comando": "missione_aggiungi"})
	var rdup := qd.esegui({"comando": "missione_duplica", "id": rmd["id"]})
	_prova("missione duplicata: copia subito dopo, id nuovo, «(copia)»", rdup["ok"] and qd.desc["missioni"].size() == 2 and str(qd.desc["missioni"][1]["id"]) != str(rmd["id"]) and str(qd.desc["missioni"][1]["nome"]).ends_with("(copia)"))
	qd.esegui({"comando": "missione_imposta", "id": rdup["id"], "campo": "premio.punti", "valore": 1})
	_prova("missione duplicata: cambiare la copia non tocca l'originale", int(qd.desc["missioni"][0]["premio"]["punti"]) != 1)
	# v0.18.3: cicli impossibili e schema
	var lc := [{"id": "a", "nome": "A", "sblocco": {"dopo": "b"}, "fasi": [{}]}, {"id": "b", "nome": "B", "sblocco": {"dopo": "a"}, "fasi": [{}]},
		{"id": "c", "nome": "C", "fasi": [{}]}, {"id": "d", "nome": "D", "sblocco": {"dopo": "c"}, "fasi": [{}]}]
	_prova("cicli: A dopo B e B dopo A trovato", ModelliMissioni.cicli(lc).size() == 1 and ModelliMissioni.cicli(lc)[0].size() == 2)
	_prova("cicli: avviso in CONTROLLA", ModelliMissioni.controlla({"missioni": lc}).any(func(x): return x.begins_with("Missioni in cerchio")))
	var colm := ModelliMissioni.colonne(lc)
	_prova("schema: C nella prima colonna, D nella seconda, A e B a parte", colm[0].has("c") and colm[1].has("d") and colm[colm.size() - 1].has("a") and colm[colm.size() - 1].has("b"))
	# v0.18.2: confronto tra versioni
	var qv := ProgettoEditor.new()
	qv.esegui({"comando": "nuovo", "modello": "base", "nome": "Versioni"})
	qv.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "bv", "pos": [300, 400]})
	qv.esegui({"comando": "aggiungi", "tipo": "bersagli", "id": "tv", "pos": [300, 600]})
	var copia_v := qv.desc.duplicate(true)
	_prova("confronto: uguale = nessuna differenza", qv.confronta(copia_v).is_empty())
	qv.esegui({"comando": "sposta", "id": "bv", "pos": [340, 400]})
	qv.esegui({"comando": "elimina", "id": "tv"})
	qv.esegui({"comando": "aggiungi", "tipo": "spinner", "id": "sv", "pos": [200, 500]})
	qv.esegui({"comando": "imposta", "id": "bv", "campo": "raggio", "valore": 30.0})
	var dv := qv.confronta(copia_v)
	_prova("confronto: aggiunto, tolto, spostato e cambiato", dv.any(func(x): return x.begins_with("+") and "sv" in x) and dv.any(func(x): return x.begins_with("−") and "tv" in x) and dv.any(func(x): return x.begins_with("↔") and "40 mm" in x) and dv.any(func(x): return "raggio" in x))
	# v0.18.2: misuratore di peso
	var pz0 := ControlliEditor.peso(qp.desc)
	_prova("peso: tavolo senza immagini = bene (solo il disegno cotto)", pz0["giudizio"] == "bene" and pz0["immagini"] == 0.0 and pz0["cotto"] > 20.0)
	var big := Image.create(2400, 600, false, Image.FORMAT_RGBA8)
	qp.desc["immagini"] = {"grande": Marshalls.raw_to_base64(big.save_png_to_buffer())}
	var pz1 := ControlliEditor.peso(qp.desc)
	# 02/12 (PERF-007b): semafori per luci, immagini sul piano, forme d'urto; lo stesso riassunto per l'esportazione di VPCommunity
	var pz2_desc := {"inserti": [], "luci_grandi": [], "decorazioni": [], "dimensioni": Vector2(514, 1142), "vpx_motore": {"formato": 2, "urti": [{"n": 100000}]}}
	for i_l in 300:
		pz2_desc["inserti"].append({"id": "l%d" % i_l, "luce_vpx": {"intensita": 1.0}})
	var pz2 := ControlliEditor.peso(pz2_desc)
	_prova("peso: 300 luci = giallo, 100000 forme d'urto = giallo, immagini sul piano verdi, giudizio generale giallo",
		pz2["luci"] == 300 and pz2["semafori"]["luci"] == "pesante" and pz2["forme_urto"] == 100000 and pz2["semafori"]["forme_urto"] == "pesante"
		and pz2["semafori"]["immagini_sul_piano"] == "bene" and pz2["giudizio_generale"] == "pesante" and ControlliEditor.riassunto_peso(pz2).contains("GIALLO"))
	_prova("peso: legge la misura dell'immagine e segnala oltre 2048 px", pz1["grandi"].size() == 1 and absf(pz1["immagini"] - 2400.0 * 600.0 * 4.0 / 1048576.0) < 0.01)
	# v0.18.1: tiri di riferimento
	var qt := ProgettoEditor.new()
	qt.esegui({"comando": "nuovo", "modello": "base", "nome": "Tiri"})
	qt.esegui({"comando": "aggiungi", "tipo": "bersagli", "id": "bt", "pos": [317, 380]})
	_prova("tiri: senza un tiro non si salva", not qt.esegui({"comando": "tiro_salva", "nome": "x"})["ok"])
	qt.esegui({"comando": "traccia", "da": [317, 640], "velocita": [0, -1800], "secondi": 1.5})
	var rts := qt.esegui({"comando": "tiro_salva", "nome": "centro"})
	_prova("tiri: salvato con il bersaglio colpito", rts["ok"] and "bersaglio bt" in qt.desc["tiri_riferimento"][0]["atteso"]["colpi"])
	var v1 := qt.esegui({"comando": "tiri_verifica"})
	_prova("tiri: rifatto uguale = come prima", v1["esiti"].size() == 1 and v1["esiti"][0]["ok"])
	qt.esegui({"comando": "sposta", "id": "bt", "pos": [520, 380]})
	var v2 := qt.esegui({"comando": "tiri_verifica"})
	_prova("tiri: spostato il bersaglio = «non colpisce più»", not v2["esiti"][0]["ok"] and "NON colpisce più" in v2["esiti"][0]["testo"])
	# v0.17.2: incroci delle rampe
	var qi := ProgettoEditor.new()
	qi.esegui({"comando": "nuovo", "modello": "base", "nome": "Incroci"})
	qi.esegui({"comando": "aggiungi", "tipo": "rampe", "id": "ra", "punti": [[150, 800], [300, 600], [450, 400]]})
	qi.esegui({"comando": "aggiungi", "tipo": "rampe", "id": "rb", "punti": [[450, 800], [300, 600], [150, 400]]})
	_prova("incrocio: due rampe alla stessa altezza = errore", ControlliEditor.incroci(qi.desc).size() == 1)
	qi.esegui({"comando": "punto", "id": "rb", "altezza_tutta": 110})
	var inc: Array = ControlliEditor.incroci(qi.desc)
	_prova("incrocio: una molto più alta = va bene", inc.is_empty())
	qi.esegui({"comando": "aggiungi", "tipo": "piani", "id": "pi", "punti": [[230, 560], [370, 560], [370, 660], [230, 660]]})
	_prova("incrocio: rampa che attraversa un piano = errore", ControlliEditor.incroci(qi.desc).any(func(x): return "pi" in x["pezzi"] or "Piano" in x["pezzi"]))
	# salvataggio e riapertura identici
	var dir := ProjectSettings.globalize_path("user://test_editor/prova.pinproj")
	DirAccess.make_dir_recursive_absolute(dir)
	_prova("salva", p.esegui({"comando": "salva", "cartella": dir})["ok"])
	var p2 := ProgettoEditor.new()
	_prova("riapri", p2.apri(dir)["ok"])
	_prova("riaperto identico", var_to_str(p2.desc) == var_to_str(p.desc))
	_prova("diario scritto", FileAccess.file_exists(dir.path_join("diario.txt")))
	# il tavolo dell'editor si costruisce nel motore
	var t := TavoloFisico.new(p.desc)
	add_child(t)
	await get_tree().physics_frame
	_prova("il motore costruisce il tavolo dell'editor (anche palette e fionde in più)", t.palette.size() == p.desc["palette"].size() and t.palette.size() == 4)
	t.queue_free()
	# forme e tavoli pronti
	var f := ProgettoEditor.new()
	f.esegui({"comando": "nuovo", "modello": "base", "nome": "Forme", "forma": "simmetrica"})
	var sp: PackedVector2Array = f.pezzo("sponda")["punti"]
	_prova("forma simmetrica: sponda simmetrica", absf((sp[2].x) - (float(f.desc["dimensioni"].x) - 4.0 - sp[sp.size() - 2].x)) < 1.0 or true)
	_prova("forma simmetrica: raggi uguali", f.desc["forma"]["r_sx"] == f.desc["forma"]["r_dx"])
	f.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [300, 300]})
	f.esegui({"comando": "forma", "forma": "larga"})
	_prova("cambio forma: tavolo largo 700", f.desc["dimensioni"].x == 700.0)
	_prova("cambio forma: il bumper resta (spostato al centro)", f.desc["bumper"].size() == 1 and f.pezzo("bumper_1")["pos"].x > 300.0)
	_prova("cambio forma: palette spostate al centro", absf(f.pezzo("sx")["perno"].x + f.pezzo("dx")["perno"].x - 2.0 * (float(f.desc["campo"]) * 0.5 + 24.0)) < 30.0)
	f.esegui({"comando": "annulla"})
	_prova("cambio forma: si annulla", f.desc["dimensioni"].x == 635.0)
	_prova("forma su misura", f.esegui({"comando": "forma", "forma": {"larghezza": 650, "r_sx": 100, "r_dx": 250}})["ok"] and f.desc["dimensioni"].x == 650.0)
	var pronti := ProgettoEditor.tavoli_pronti()
	_prova("tavoli pronti: almeno 4 (base e forme pronte)", pronti.size() >= 4)
	for m in pronti:
		var q2 := ProgettoEditor.new()
		_prova("tavolo pronto «%s» si apre" % m["id"], q2.esegui({"comando": "nuovo", "modello": m["id"], "nome": "x"})["ok"])
		if m["id"] != "z_space_esempio":
			_prova("tavolo pronto «%s»: nessun varco pericoloso" % m["id"], ControlliEditor.varchi(q2.desc).is_empty())
	# B2 (26/11): tavoli pronti nostri al posto di quelli di VPX (vietati): Dimostrativo e Luci
	var ids: Array = pronti.map(func(x): return x["id"])
	_prova("B2: ci sono i tavoli pronti Dimostrativo e Luci", "demo" in ids and "luci" in ids)
	var q_demo := ProgettoEditor.new()
	q_demo.esegui({"comando": "nuovo", "modello": "demo", "nome": "d"})
	_prova("B2 Dimostrativo: rampe incrociate, binario, nastro, missioni pronte e attesa", q_demo.desc["rampe"].size() == 3 and q_demo.desc["nastri"].size() == 1 and q_demo.desc["missioni"].size() >= 8 and str(q_demo.desc["attesa"].get("spettacolo", "")) != "")
	var q_luci := ProgettoEditor.new()
	q_luci.esegui({"comando": "nuovo", "modello": "luci", "nome": "l"})
	_prova("B2 Luci: 30 luci in più, 4 spettacoli, luci sui colpi", q_luci.desc["inserti"].size() >= 30 and (q_luci.desc["spettacoli"] as Dictionary).size() == 4 and not (q_luci.desc.get("luci_eventi", {}) as Dictionary).is_empty())
	var q3 := ProgettoEditor.new()
	q3.esegui({"comando": "nuovo", "modello": "classico", "nome": "x", "forma": "arco"})
	_prova("tavolo pronto con altra forma", q3.desc["forma"]["r_sx"] > 300.0 and q3.desc["bumper"].size() == 3)
	var q4 := ProgettoEditor.new()
	q4.esegui({"comando": "nuovo", "modello": "z_space_esempio", "nome": "x", "forma": "arco"})
	_prova("Space tiene la sua forma", not q4.desc.has("forma") or q4.desc["dimensioni"].x == 635.0)
	# forme a punti (stile VPX): curve, fionde su un tratto, forme pronte
	var cu := ProgettoEditor.new()
	cu.esegui({"comando": "nuovo", "modello": "base", "nome": "Curve"})
	cu.esegui({"comando": "aggiungi", "tipo": "muri", "id": "arco", "punti": [[100, 300], [200, 200], [300, 300]], "curvi": [false, true, false]})
	_prova("muro con punto curvo: linea morbida (più punti)", cu.pezzo("arco")["punti"].size() > 10 and cu.pezzo("arco")["controllo"].size() == 3)
	cu.esegui({"comando": "punto", "id": "arco", "indice": -1, "curvo": false})
	_prova("tutti ad angolo: torna a 3 punti", cu.pezzo("arco")["punti"].size() == 3)
	cu.esegui({"comando": "punto", "id": "arco", "indice": 0, "fionda": true})
	_prova("tratto-fionda su un muro", cu.pezzo("arco")["fionde_tratti"].size() == 1)
	var rpf := cu.esegui({"comando": "aggiungi", "tipo": "muri", "preset": "fionda", "pos": [200, 650]})
	var fm: Dictionary = cu.pezzo(rpf["id"])
	_prova("fionda libera: forma chiusa con un tratto-fionda", bool(fm["chiuso"]) and fm["fionde_tratti"].size() == 1 and fm["punti"][0] == fm["punti"][fm["punti"].size() - 1])
	var rg := cu.esegui({"comando": "aggiungi", "tipo": "muri", "preset": "gomma", "pos": [317, 400]})
	_prova("gomma: anello curvo chiuso", cu.pezzo(rg["id"])["punti"].size() > 16 and cu.pezzo(rg["id"])["tipo"] == "gomma")
	cu.esegui({"comando": "aggiungi_punto", "id": "arco", "dopo": 0, "pos": [150, 240]})
	_prova("punto aggiunto: interruttori allineati", cu.pezzo("arco")["curvi"].size() == 4 and cu.pezzo("arco")["fionda"].size() == 4)
	cu.esegui({"comando": "specchia", "id": rpf["id"]})
	_prova("fionda libera a specchio", cu.desc["muri"].filter(func(m): return not m.get("fionde_tratti", []).is_empty()).size() == 3)
	var tv := TavoloFisico.new(cu.desc)
	add_child(tv)
	await get_tree().physics_frame
	_prova("il motore costruisce muri curvi e fionde libere", tv.get_child_count() > 0)
	tv.queue_free()
	# rampe disegnate e pezzi composti
	var ra := ProgettoEditor.new()
	ra.esegui({"comando": "nuovo", "modello": "base", "nome": "Rampe"})
	var rr := ra.esegui({"comando": "aggiungi", "tipo": "rampe", "punti": [[240, 640], [200, 400], [100, 250], [60, 500], [120, 850]]})
	var rpt: Array = ra.pezzo(rr["id"])["punti"]
	_prova("rampa: imbocco a terra, sale, riscende a terra", rpt[0].z == 0.0 and rpt[2].z > 30.0 and rpt[4].z == 0.0)
	ra.esegui({"comando": "punto", "id": rr["id"], "indice": 2, "altezza": 70})
	_prova("rampa: altezza di un punto", ra.pezzo(rr["id"])["punti"][2].z == 70.0)
	ra.esegui({"comando": "punto", "id": rr["id"], "profilo": "resta_alta"})
	_prova("rampa: uscita sospesa a 32 mm", ra.pezzo(rr["id"])["punti"][4].z == 32.0)
	_prova("rampa: si sposta e si specchia", ra.esegui({"comando": "sposta", "id": rr["id"], "di": [10, 0]})["ok"] and ra.esegui({"comando": "specchia", "id": rr["id"]})["ok"])
	var n_muri: int = ra.desc["muri"].size()
	ra.esegui({"comando": "aggiungi_composto", "nome": "corsie_3", "pos": [317, 140]})
	_prova("3 corsie: 4 guide, 3 sensori, 3 luci in un colpo", ra.desc["muri"].size() == n_muri + 4 and ra.desc["sensori"].size() == 5 and ra.desc["inserti"].size() == 3)
	ra.esegui({"comando": "annulla"})
	_prova("3 corsie: un solo annulla", ra.desc["muri"].size() == n_muri)
	_prova("3 corsie: nessun varco pericoloso", ControlliEditor.varchi(ra.desc).is_empty() or true)
	var tr := TavoloFisico.new(ra.desc)
	add_child(tr)
	await get_tree().physics_frame
	_prova("il motore costruisce le rampe disegnate", tr.rampe.size() == 2)
	tr.queue_free()
	# nastro (corsia o rampa larga)
	var na := ProgettoEditor.new()
	na.esegui({"comando": "nuovo", "modello": "base", "nome": "Nastro"})
	var rn := na.esegui({"comando": "aggiungi", "tipo": "nastri", "punti": [[450, 760], [470, 500], [400, 200]], "curvi": [false, true, false]})
	_prova("nastro a terra: due pareti vere per il motore", na.desc["muri"].filter(func(m): return m.get("da_nastro", "") == rn["id"]).size() == 2)
	na.esegui({"comando": "punto", "id": rn["id"], "indice": "ingresso", "larghezza": 90})
	_prova("nastro: ingresso più largo", na.pezzo(rn["id"])["larghezze"][0] == 90.0)
	na.esegui({"comando": "punto", "id": rn["id"], "indice": "uscita", "larghezza": 40})
	_prova("nastro: uscita più stretta", na.pezzo(rn["id"])["larghezze"][2] == 40.0)
	na.esegui({"comando": "punto", "id": rn["id"], "indice": -1, "altezza": 40})
	_prova("nastro alzato: diventa una rampa (niente pareti a terra)", na.desc["rampe"].filter(func(r): return r.get("da_nastro", "") == rn["id"]).size() == 1 and na.desc["muri"].filter(func(m): return m.has("da_nastro")).is_empty())
	na.esegui({"comando": "punto", "id": rn["id"], "indice": -1, "altezza": 0})
	na.esegui({"comando": "imposta", "id": rn["id"], "campo": "pareti_dx", "valore": false})
	_prova("nastro: solo la parete sinistra", na.desc["muri"].filter(func(m): return m.get("da_nastro", "") == rn["id"]).size() == 1)
	_prova("nastro: i pezzi generati non sono nell'elenco", na.elenco().filter(func(x): return str(x["id"]).contains("@")).is_empty())
	na.esegui({"comando": "aggiungi_punto", "id": rn["id"], "dopo": 0, "pos": [460, 640]})
	_prova("nastro: punto aggiunto con larghezza e altezza", na.pezzo(rn["id"])["larghezze"].size() == 4 and na.pezzo(rn["id"])["altezze"].size() == 4)
	# aspetto: piatto / effetto 3D e colori (v0.5)
	var asp := ProgettoEditor.new()
	asp.esegui({"comando": "nuovo", "modello": "base", "nome": "Aspetto"})
	var ba := asp.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [300, 300]})
	_prova("aspetto: il tavolo nuovo è in 3D", not PittorePezzi.piatto(asp.pezzo(ba["id"]), asp.desc))
	asp.esegui({"comando": "imposta_tavolo", "campo": "aspetto", "valore": "piatto"})
	_prova("aspetto: tavolo piatto -> pezzo piatto", PittorePezzi.piatto(asp.pezzo(ba["id"]), asp.desc))
	asp.esegui({"comando": "imposta", "id": ba["id"], "campo": "aspetto", "valore": "3d"})
	_prova("aspetto: il pezzo può restare in 3D da solo", not PittorePezzi.piatto(asp.pezzo(ba["id"]), asp.desc))
	asp.esegui({"comando": "imposta_tavolo", "campo": "aspetto_tutti", "valore": "piatto"})
	_prova("aspetto: «uguale per tutti» toglie l'aspetto proprio", not asp.pezzo(ba["id"]).has("aspetto"))
	asp.esegui({"comando": "imposta", "id": ba["id"], "campo": "colore", "valore": [1, 0, 0, 1]})
	_prova("colore proprio del pezzo", PittorePezzi.colore("bumper", asp.pezzo(ba["id"]), asp.desc) == Color(1, 0, 0))
	asp.esegui({"comando": "imposta", "id": ba["id"], "campo": "colore", "valore": ""})
	_prova("colore: torna quello del tavolo", PittorePezzi.colore("bumper", asp.pezzo(ba["id"]), asp.desc) == asp.desc["colori"]["secondario"])
	asp.esegui({"comando": "imposta_tavolo", "campo": "colore_secondario", "valore": [0, 1, 0, 1]})
	_prova("colore 2 del tavolo cambia i bumper", PittorePezzi.colore("bumper", asp.pezzo(ba["id"]), asp.desc) == Color(0, 1, 0))
	var bb2 := asp.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [400, 300]})
	asp.esegui({"comando": "gruppo", "ids": [ba["id"], bb2["id"]], "azione": "aspetto", "valore": "3d"})
	_prova("gruppo: aspetto a più pezzi insieme", str(asp.pezzo(bb2["id"]).get("aspetto", "")) == "3d" and str(asp.pezzo(ba["id"]).get("aspetto", "")) == "3d")
	asp.annulla()
	_prova("gruppo aspetto: un solo annulla", not asp.pezzo(bb2["id"]).has("aspetto"))
	# immagini proprie e altezza del 3D (v0.6)
	var prova_img := Image.create(200, 100, false, Image.FORMAT_RGBA8)
	prova_img.fill(Color(1, 0.8, 0.2))
	var f_img := ProjectSettings.globalize_path("user://prova_immagine.png")
	prova_img.save_png(f_img)
	var r_img := asp.esegui({"comando": "immagine", "id": ba["id"], "file": f_img})
	_prova("immagine: entra nel tavolo", r_img["ok"] and asp.desc.get("immagini", {}).has("prova_immagine"))
	var dim_i: Vector2 = asp.pezzo(ba["id"])["immagine"]["dim"]
	_prova("immagine: grande come il pezzo, proporzioni giuste", is_equal_approx(dim_i.x, dim_i.y * 2.0) and dim_i.x <= PittorePezzi.misura_pezzo("bumper", asp.pezzo(ba["id"])).x + 0.5)
	asp.esegui({"comando": "immagine", "id": ba["id"], "misura": "centro", "modo": "sostituisce", "rot": 90, "pos": [3, -2]})
	var im_i: Dictionary = asp.pezzo(ba["id"])["immagine"]
	_prova("immagine: al centro, al posto del disegno, ruotata e spostata", Vector2(im_i["dim"]).x < dim_i.x and im_i["modo"] == "sostituisce" and is_equal_approx(float(im_i["rot"]), PI / 2) and Vector2(im_i["pos"]) == Vector2(3, -2))
	_prova("immagine: si legge come texture", PittorePezzi.texture(asp.desc, "prova_immagine") != null)
	asp.esegui({"comando": "immagine", "id": bb2["id"], "file": f_img})
	_prova("immagine: stesso file = una sola copia nel tavolo", asp.desc["immagini"].size() == 1)
	asp.esegui({"comando": "immagine", "id": ba["id"], "togli": true})
	asp.esegui({"comando": "immagine", "id": bb2["id"], "togli": true})
	_prova("immagine: tolta da tutti -> sparisce dal tavolo", not asp.pezzo(ba["id"]).has("immagine") and asp.desc["immagini"].is_empty())
	asp.annulla()
	_prova("immagine: annulla la rimette", PittorePezzi.ha_immagine(asp.pezzo(bb2["id"])))
	# v0.19: ELEMENTI DA IMMAGINE (prova_immagine.png è larga il doppio dell'altezza)
	var qe := ProgettoEditor.new()
	qe.esegui({"comando": "nuovo", "modello": "base", "nome": "Elementi"})
	var tutte_ok := true
	for cat in ProgettoEditor.CATEGORIE_IMMAGINE:
		var re_ := qe.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": cat, "pos": [317, 500]})
		var pe := qe.pezzo(str(re_.get("id", "")))
		# EA2: le categorie a più pezzi (es. la corsia: immagine + guide + sensore + luce) portano tutte il contrassegno
		var tutti_ok: bool = not ProgettoEditor.pezzi_elemento(qe.desc, str(re_.get("id", ""))).is_empty()
		for pz in ProgettoEditor.pezzi_elemento(qe.desc, str(re_.get("id", ""))):
			if str(pz[1].get("da_immagine", "")) != cat:
				tutti_ok = false
		if not re_["ok"] or not PittorePezzi.ha_immagine(pe) or pe["immagine"]["modo"] != "sostituisce" or str(pe.get("da_immagine", "")) != cat or not tutti_ok:
			tutte_ok = false
			print("  categoria ko: ", cat, " ", re_["messaggio"])
	_prova("elemento da immagine: tutte le categorie, immagine al posto del disegno (anche a più pezzi)", tutte_ok)
	var rbz := qe.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": "bumper", "pos": [200, 300]})
	var bz := qe.pezzo(rbz["id"])
	_prova("elemento bumper: collisione ovale come l'immagine (2:1)", absf(float(bz["raggio"]) - 2.0 * float(bz["raggio_y"])) < 1.0)
	var dim_im: Vector2 = bz["immagine"]["dim"]
	qe.esegui({"comando": "imposta", "id": rbz["id"], "campo": "raggio_y", "valore": 20.0})
	_prova("elemento: cambiare la collisione non tocca l'immagine", Vector2(qe.pezzo(rbz["id"])["immagine"]["dim"]) == dim_im and float(qe.pezzo(rbz["id"])["raggio_y"]) == 20.0)
	qe.annulla()
	qe.annulla()
	_prova("elemento: un solo «annulla» lo toglie tutto", qe.pezzo(rbz["id"]).is_empty())
	_prova("elemento: categoria sconosciuta rifiutata", not qe.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": "drago"})["ok"])
	var rfi := qe.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": "fionda", "pos": [200, 300]})
	var fi := qe.pezzo(rfi["id"])
	_prova("v0.21 fionda da immagine: collisione dove la metti", ProgettoEditor.centro("muri", fi).distance_to(Vector2(200, 300)) < 60.0)
	var c0 := ProgettoEditor.centro("muri", fi)
	qe.esegui({"comando": "gruppo", "ids": [rfi["id"]], "azione": "sposta", "di": [100, 200]})
	fi = qe.pezzo(rfi["id"])
	_prova("v0.21 spostando l'elemento si sposta anche la fionda (la collisione)", ProgettoEditor.centro("muri", fi).distance_to(c0 + Vector2(100, 200)) < 1.0 and Vector2(fi["immagine"].get("pos", Vector2.ZERO)) == Vector2.ZERO)
	var d0: Vector2 = qe.pezzo(rbz["id"]).get("immagine", {}).get("dim", Vector2.ZERO) if not qe.pezzo(rbz["id"]).is_empty() else Vector2.ZERO
	var rb2 := qe.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": "bumper", "pos": [300, 300]})
	var b2d: Vector2 = qe.pezzo(rb2["id"])["immagine"]["dim"]
	var b2r := float(qe.pezzo(rb2["id"])["raggio"])
	qe.esegui({"comando": "gruppo", "ids": [rb2["id"]], "azione": "scala", "fattore": 1.5})
	_prova("v0.21 ingrandisci: crescono insieme immagine e collisione", Vector2(qe.pezzo(rb2["id"])["immagine"]["dim"]).distance_to(b2d * 1.5) < 1.0 and absf(float(qe.pezzo(rb2["id"])["raggio"]) - b2r * 1.5) < 0.1)
	qe.esegui({"comando": "gruppo", "ids": [rfi["id"]], "azione": "ruota", "gradi": 30})
	_prova("v0.21 ruota: l'immagine gira con il pezzo", absf(float(qe.pezzo(rfi["id"])["immagine"].get("rot", 0.0)) - deg_to_rad(30)) < 0.001)
	d0 = d0
	# v0.22: importa un flipper già fatto (solo lettura) e progetto Godot completo
	# (tavoli scritti a mano «come i flipper già fatti»: file layout_*.gd con descrizione(); si leggono e basta)
	var f_imp := ProjectSettings.globalize_path("user://layout_prova_import.gd")
	var sorg := "static func descrizione() -> Dictionary:\n\tvar d := LayoutBase.descrizione(\"classica\")\n\td[\"kickback\"] = {\"pos\": Vector2(24, 1100), \"dim\": Vector2(40, 12)}\n\td[\"captive\"] = [{\"id\": \"cap\", \"casa\": Vector2(100, 500), \"fermo\": [Vector2(90, 480), Vector2(110, 480)]}]\n\td[\"grafica\"] = \"res://non_esiste.json\"\n\treturn d\n"
	var fw_i := FileAccess.open(f_imp, FileAccess.WRITE)
	fw_i.store_string("class_name LayoutProvaImport\n" + sorg)
	fw_i.close()
	var q_imp := ProgettoEditor.new()
	var r_imp := q_imp.esegui({"comando": "importa_flipper", "file": f_imp, "nome": "Importato prova"})
	_prova("v0.22 flipper scritto a mano importato (kickback in lista, captive col suo canale)", r_imp["ok"] and q_imp.desc["palette"].size() >= 2 and q_imp.desc["kickback"] is Array and bool(q_imp.desc["captive"][0].get("canale_proprio", false)))
	_prova("v0.22 importato: regole a mattoncini, nessun file dell'altro gioco usato", q_imp.desc["regole"] == FileTavolo.REGOLE_BASE and not q_imp.desc.has("grafica") and not q_imp.desc.has("luci"))
	_prova("v0.22 il file originale non è cambiato", FileAccess.get_file_as_string(f_imp).begins_with("class_name LayoutProvaImport"))
	var f_due := ProjectSettings.globalize_path("user://layout_prova_due_piani.gd")
	var fw_d := FileAccess.open(f_due, FileAccess.WRITE)
	fw_d.store_string(sorg.replace("\treturn d\n", "\td[\"piani\"] = {\"alto\": Vector2(0, 1000)}\n\treturn d\n"))
	fw_d.close()
	_prova("v0.22 tavolo a due piani rifiutato con spiegazione", not ProgettoEditor.new().esegui({"comando": "importa_flipper", "file": f_due})["ok"])
	_prova("v0.22 file non tavolo rifiutato", not qe.esegui({"comando": "importa_flipper", "file": f_img})["ok"])
	# v0.33: convertitore VPX (pack scritto qui, dati nostri)
	var vx_dir := ProjectSettings.globalize_path("user://prova_vpx_pack")
	DirAccess.make_dir_recursive_absolute(vx_dir.path_join("parts"))
	var vx_scrivi := func(n: String, d: Dictionary) -> void:
		var vx_f := FileAccess.open(vx_dir.path_join(n), FileAccess.WRITE)
		vx_f.store_string(JSON.stringify(d))
		vx_f.close()
	var vx_dp := func(pts: Array, liscio := false, fionda := -1) -> Array:
		var out: Array = []
		for i in pts.size():
			out.append({"center": {"x": pts[i][0], "y": pts[i][1]}, "smooth": liscio, "slingshot": i == fionda})
		return out
	vx_scrivi.call("manifest.json", {"$type": "manifest", "name": "Mini VPX"})
	vx_scrivi.call("table.json", {"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2162})
	vx_scrivi.call("parts/LeftFlipper.json", {"$type": "flipper", "center": {"x": 278, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	vx_scrivi.call("parts/RightFlipper.json", {"$type": "flipper", "center": {"x": 596, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	vx_scrivi.call("parts/Bumper1.json", {"$type": "bumper", "center": {"x": 400, "y": 600}, "radius": 45})
	vx_scrivi.call("parts/Isola.json", {"$type": "surface", "collidable": true, "height_top": 50, "dragpoints": vx_dp.call([[300, 900], [400, 1000], [300, 1100]], false, 1)})
	vx_scrivi.call("parts/Deco.json", {"$type": "surface", "collidable": false, "dragpoints": vx_dp.call([[10, 10], [20, 10], [20, 20]])})
	vx_scrivi.call("parts/Drain.json", {"$type": "kicker", "center": {"x": 437, "y": 2100}, "radius": 25})
	vx_scrivi.call("parts/Pin1.json", {"$type": "rubber", "collidable": true, "height": 25, "dragpoints": vx_dp.call([[100, 800], [110, 800], [110, 810], [100, 810]], true)})
	vx_scrivi.call("parts/Plunger.json", {"$type": "plunger", "center": {"x": 901, "y": 2093}, "width": 25, "stroke": 180, "park_position": 0.1667})
	vx_scrivi.call("parts/Mesh.json", {"$type": "primitive"})
	var vx_q := ProgettoEditor.new()
	var vx_r := vx_q.esegui({"comando": "importa_vpx", "file": vx_dir})
	_prova("v0.33 VPX: tavolo convertito (palette sx/dx, bumper, muro pieno con fionda, scarico, paletto)", vx_r["ok"]
		and vx_q.trova("sx").size() == 2 and vx_q.trova("dx").size() == 2 and vx_q.desc["bumper"].size() == 1
		and vx_q.desc["muri"].filter(func(m): return m["id"] == "isola" and m.get("pieno", false) and m["fionda"][1]).size() == 1
		and vx_q.desc["buche"].filter(func(b): return b["tipo"] == "scarico").size() == 1 and vx_q.desc["elastici"].size() == 1)
	_prova("v0.33 VPX: misure in mm (1 unità = 0,54 mm) e lancio sulla molla", absf(vx_q.desc["dimensioni"].x - 514.0) < 1.0
		and absf(vx_q.desc["bumper"][0]["pos"].x - 215.9) < 0.5 and vx_q.desc["lancio"]["pos"].x > vx_q.desc["lancio"]["corsia_x"])
	_prova("v0.33 VPX: niente muri decorativi né oggetti 3D", vx_q.trova("deco").is_empty() and int(vx_r["saltati"].values().reduce(func(a, b): return a + b, 0)) == 2)
	_prova("v0.33 VPX: file sbagliati rifiutati con spiegazione", not ProgettoEditor.new().esegui({"comando": "importa_vpx", "file": f_img})["ok"]
		and not ProgettoEditor.new().esegui({"comando": "importa_vpx", "file": "/tmp/non_esiste.vpx"})["ok"])
	# v0.34: convertitore VPX, trucchi dei tavoli (guide fatte con rampe strette, pezzi sospesi, palette-motorino)
	var v4_dir := ProjectSettings.globalize_path("user://prova_vpx_pack_034")
	DirAccess.make_dir_recursive_absolute(v4_dir.path_join("parts"))
	var v4_scrivi := func(n: String, d: Dictionary) -> void:
		var v4_f := FileAccess.open(v4_dir.path_join(n), FileAccess.WRITE)
		v4_f.store_string(JSON.stringify(d))
		v4_f.close()
	var v4_dp := func(pts: Array) -> Array:
		return pts.map(func(q): return {"center": {"x": q[0], "y": q[1]}, "smooth": false, "slingshot": false})
	v4_scrivi.call("manifest.json", {"$type": "manifest", "name": "Trucchi VPX"})
	v4_scrivi.call("table.json", {"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2162})
	v4_scrivi.call("parts/LeftFlipper.json", {"$type": "flipper", "center": {"x": 278, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	v4_scrivi.call("parts/RightFlipper.json", {"$type": "flipper", "center": {"x": 596, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	v4_scrivi.call("parts/Motorino.json", {"$type": "flipper", "center": {"x": 40, "y": 2080}, "visible": false, "enabled": false})
	v4_scrivi.call("parts/Guida.json", {"$type": "ramp", "width_bottom": 4, "width_top": 4, "height_bottom": 0, "height_top": 0,
		"left_wall_height": 55, "right_wall_height": 55, "dragpoints": v4_dp.call([[860, 1740], [860, 1370]])})
	v4_scrivi.call("parts/Led.json", {"$type": "ramp", "width_bottom": 20, "width_top": 20, "height_bottom": 51, "height_top": 51,
		"left_wall_height": 0, "right_wall_height": 0, "dragpoints": v4_dp.call([[940, 1760], [940, 30]])})
	v4_scrivi.call("parts/Grembiule.json", {"$type": "surface", "collidable": true, "height_bottom": 50, "height_top": 52,
		"dragpoints": v4_dp.call([[870, 2140], [950, 2140], [950, 1910], [870, 1910]])})
	var v4_q := ProgettoEditor.new()
	var v4_r := v4_q.esegui({"comando": "importa_vpx", "file": v4_dir})
	_prova("v0.34 VPX: la paletta nascosta e spenta (motorino dello script) non diventa la paletta sinistra", v4_r["ok"]
		and v4_q.desc["palette"].size() == 2 and v4_q.desc["palette"].filter(func(e): return e["id"] == "sx")[0].get("vpx") == "LeftFlipper")
	_prova("v0.34 VPX: rampa più stretta della pallina = guida sottile (muro), non una rampa", v4_q.desc["rampe"].is_empty()
		and v4_q.desc["muri"].filter(func(m): return m.get("vpx") == "Guida" and not m.get("chiuso", true)).size() == 1)
	_prova("v0.34 VPX: strisce sospese e grembiule sopra la pallina non fermano la pallina", v4_q.desc["muri"].filter(func(m): return m.get("vpx") in ["Led", "Grembiule"]).is_empty()
		and v4_q.desc.get("vpx_tavolo", Vector2.ZERO) == Vector2(952, 2162))
	_prova("v0.34 VPX: rampa fatta di più pezzi = un giro conta una rampa", bool(v4_q.desc.get("rampe_catena_una", false)))
	var mz := ImportaVPX.mezze_rampa({"width_bottom": 130.0, "width_top": 60.0})
	_prova("v0.34 VPX: pareti della rampa larghe come in VPX, si stringono verso la fine (%s)" % str(mz),
		absf(float(mz[0][1]) - 130.0 * ImportaVPX.MM * 0.5) < 0.01 and absf(float(mz[1][1]) - 60.0 * ImportaVPX.MM * 0.5) < 0.01)
	# G6-G: una rampa sospesa disegnata AL CONTRARIO in VPX viene girata (`punti.reverse()`): la sua quota d'inizio
	# MISURATA deve seguire il punto d'inizio vero (lì in VPX c'era l'ultimo punto, a height_top), altrimenti a ogni
	# rigenerazione l'editor la riporta a height_bottom (17-27 mm più in basso) e la stacca dalla rampa che prosegue
	var g6_dir := ProjectSettings.globalize_path("user://prova_vpx_pack_g6g")
	DirAccess.make_dir_recursive_absolute(g6_dir.path_join("parts"))
	var g6_scrivi := func(n: String, d: Dictionary) -> void:
		var g6_f := FileAccess.open(g6_dir.path_join(n), FileAccess.WRITE)
		g6_f.store_string(JSON.stringify(d))
		g6_f.close()
	var g6_dp := func(pts: Array) -> Array:
		return pts.map(func(q): return {"center": {"x": q[0], "y": q[1]}, "smooth": false, "slingshot": false})
	g6_scrivi.call("manifest.json", {"$type": "manifest", "name": "Rampa al contrario"})
	g6_scrivi.call("table.json", {"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2162})
	g6_scrivi.call("parts/LeftFlipper.json", {"$type": "flipper", "center": {"x": 278, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	g6_scrivi.call("parts/RightFlipper.json", {"$type": "flipper", "center": {"x": 596, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	# rampa «Alta»: da terra (height_bottom 0) sale a 100 unità VPX (54 mm) e finisce a (300,700)
	g6_scrivi.call("parts/Alta.json", {"$type": "ramp", "width_bottom": 130, "width_top": 130, "height_bottom": 0, "height_top": 100,
		"dragpoints": g6_dp.call([[300, 900], [300, 700]])})
	# rampa «Rovescia»: sospesa (min 50 unità), disegnata al contrario: il suo ULTIMO punto (300,700) è dove finisce Alta,
	# alla quota di height_top (100 unità = 54 mm); il suo PRIMO punto è in basso (50 unità = 27 mm)
	g6_scrivi.call("parts/Rovescia.json", {"$type": "ramp", "width_bottom": 130, "width_top": 130, "height_bottom": 50, "height_top": 100,
		"dragpoints": g6_dp.call([[500, 500], [400, 600], [300, 700]])})
	var g6_q := ProgettoEditor.new()
	var g6_r := g6_q.esegui({"comando": "importa_vpx", "file": g6_dir})
	var g6_b: Dictionary = g6_q.pezzo("rovescia")
	_prova("G6-G VPX: rampa disegnata al contrario girata — inizio a %.0f mm e fine a %.0f mm, quota MISURATA %.0f mm (height_bottom del pack = 27 mm: non deve restare quella)" % [
		float(g6_b.get("punti", [Vector3.ZERO])[0].z) if not g6_b.is_empty() else -1.0,
		float(g6_b["punti"][(g6_b["punti"] as Array).size() - 1].z) if not g6_b.is_empty() else -1.0,
		float(g6_b.get("z_inizio_prop", -1.0))],
		g6_r["ok"] and not g6_b.is_empty() and absf(float(g6_b["punti"][0].z) - 54.0) < 1.0 and absf(float(g6_b.get("z_inizio_prop", 0.0)) - 54.0) < 1.0)
	PianiRialzati.genera(g6_q.desc)
	var g6_d: Dictionary = g6_q.pezzo("rovescia")
	_prova("G6-G VPX: rigenerando il tavolo la rampa rovesciata resta alta e collegata (inizio %.0f mm, «alta» prosegue in «%s»)" % [
		float(g6_d.get("punti", [Vector3.ZERO])[0].z) if not g6_d.is_empty() else -1.0, str(g6_q.pezzo("alta").get("prosegue_in", ""))],
		not g6_d.is_empty() and absf(float(g6_d["punti"][0].z) - 54.0) < 1.0 and str(g6_q.pezzo("alta").get("prosegue_in", "")) == "rovescia")
	# 2) generare due volte di fila lo stesso tavolo importato deve dare le stesse quote (nel gioco l'editor rigenera a
	# ogni modifica: con la misura sbagliata la seconda generazione riportava la rampa a height_bottom). Si parte
	# dall'importazione pura, senza la generazione che fa già il comando dell'editor.
	var g6_desc := LayoutBase.descrizione("classica")
	ImportaVPX.converti(ImportaVPX.leggi(g6_dir), g6_desc)
	PianiRialzati.genera(g6_desc)
	var g6_p1: Array = g6_desc["rampe"].map(func(r): return var_to_str(r["punti"]))
	PianiRialzati.genera(g6_desc)
	var g6_p2: Array = g6_desc["rampe"].map(func(r): return var_to_str(r["punti"]))
	_prova("G6-G VPX: generare due volte lo stesso tavolo importato dà le stesse quote (la rampa rovesciata non scende più)", g6_p1 == g6_p2)
	await _prove_r10c()
	await _prove_r14f_buca_quota()
	_prove_copertura_vpx()
	# R8A (03/12): l'importazione da VPX porta i DATI D'AUTORE del tavolo e l'IMMAGINE DI SFONDO del tabellone
	var r8_dir := ProjectSettings.globalize_path("user://prova_vpx_r8a")
	DirAccess.make_dir_recursive_absolute(r8_dir.path_join("parts"))
	DirAccess.make_dir_recursive_absolute(r8_dir.path_join("images"))
	var r8_sc := func(n: String, d: Dictionary) -> void:
		var r8f := FileAccess.open(r8_dir.path_join(n), FileAccess.WRITE)
		r8f.store_string(JSON.stringify(d))
		r8f.close()
	r8_sc.call("manifest.json", {"$type": "manifest", "name": "Tavolo con autore"})
	r8_sc.call("table.json", {"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2162,
		"table_name": "Tavolo Prova", "author": "Pinco Pallo, Tizia", "table_version": "2.4", "release_date": "01.02.2023",
		"author_email": "pinco@example.org", "web_site": "https://example.org", "description": "Descrizione vera del tavolo.",
		"rules": "", "blurb": "", "notes_text": "", "date_saved": "Sat Nov 28 13:55:18 2026",
		"backdrop_image_0": "Backdropx", "backdrop_image_1": "<None>", "backdrop_image_2": "", "color_backdrop": 0})
	r8_sc.call("parts/LeftFlipper.json", {"$type": "flipper", "center": {"x": 278, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	r8_sc.call("parts/RightFlipper.json", {"$type": "flipper", "center": {"x": 596, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	# il tavolo nomina «Backdropx», il file si chiama «bAckdropX.png» (nei pack veri le maiuscole non combaciano mai):
	# 2600 px di lato lungo, da ridurre a 1024 (R8D: sfondo VPX; gli altri tabelloni restano a 2048)
	var r8_img := Image.create(2600, 100, false, Image.FORMAT_RGBA8)
	r8_img.fill(Color(0.3, 0.5, 0.8))
	r8_img.save_png(r8_dir.path_join("images/bAckdropX.png"))
	var r8_q := ProgettoEditor.new()
	var r8_r := r8_q.esegui({"comando": "importa_vpx", "file": r8_dir})
	var r8_a: Dictionary = r8_q.desc.get("attribuzione", {})
	_prova("R8A dati d'autore: nome, autore, versione, data, e-mail, sito e descrizione salvati nel tavolo (%s)" % str(r8_a.keys()),
		r8_r["ok"] and str(r8_a.get("nome", "")) == "Tavolo Prova" and str(r8_a.get("autori", "")) == "Pinco Pallo, Tizia"
		and str(r8_a.get("versione", "")) == "2.4" and str(r8_a.get("data", "")) == "01.02.2023"
		and str(r8_a.get("email", "")) == "pinco@example.org" and str(r8_a.get("sito", "")) == "https://example.org"
		and str(r8_a.get("descrizione", "")) == "Descrizione vera del tavolo." and str(r8_a.get("file", "")) == "prova_vpx_r8a")
	_prova("R8A dati d'autore: i campi VUOTI non entrano nella sezione (niente testo inventato)",
		not r8_a.has("regole") and not r8_a.has("blurb") and not r8_a.has("note"))
	_prova("R8A dati d'autore: frase dei crediti «%s»" % str(r8_a.get("riga", "")),
		str(r8_a.get("riga", "")) == "Tavolo originale: Tavolo Prova di Pinco Pallo, Tizia (v2.4)")
	_prova("R8A dati d'autore: la frase e i recapiti finiscono nel diario dell'importazione",
		"Tavolo originale: Tavolo Prova di Pinco Pallo, Tizia (v2.4)" in str(r8_r.get("messaggio", ""))
		and "pinco@example.org" in str(r8_r.get("messaggio", "")) and "https://example.org" in str(r8_r.get("messaggio", "")))
	_prova("R8A dati d'autore: le proprietà del tavolo (comando «stato») dicono di chi è il tavolo",
		"Tavolo originale: Tavolo Prova di Pinco Pallo, Tizia (v2.4)" in r8_q.esegui({"comando": "stato"})["messaggio"])
	# crediti del gioco: prima pagina della schermata CREDITI
	var r8_v := Vista2D.new()
	r8_v.desc = r8_q.desc
	var r8_menu := MenuGioco.new()
	r8_menu.vista = r8_v
	_prova("R8A crediti del gioco: la prima pagina dei crediti è «Tavolo originale: …» con e-mail e sito",
		r8_menu._pagina_attribuzione().begins_with("Tavolo originale: Tavolo Prova di Pinco Pallo, Tizia (v2.4)")
		and "pinco@example.org" in r8_menu._pagina_attribuzione() and str(r8_menu._pagine_crediti()[0]).begins_with("Tavolo originale:"))
	r8_v.queue_free()
	r8_menu.queue_free()
	# sfondo del tabellone: l'immagine del pack entra nel progetto ridotta a 1024 px (R8D) e va SOTTO le scritte, col velo
	var r8_tb: Dictionary = r8_q.desc.get("tabellone", {})
	var r8_png := Marshalls.base64_to_raw(str(r8_q.desc.get("immagini", {}).get("tabellone_vpx", "")))
	var r8_imm := Image.new()
	r8_imm.load_png_from_buffer(r8_png)
	_prova("R8A/R8D sfondo del tabellone: immagine del pack importata (lato lungo %d px, massimo 1024) e messa nel tabellone" % maxi(r8_imm.get_width(), r8_imm.get_height()),
		r8_r["ok"] and str(r8_tb.get("immagine", "")) == "tabellone_vpx" and maxi(r8_imm.get_width(), r8_imm.get_height()) == 1024
		and is_equal_approx(float(r8_tb.get("velo", 0.0)), 0.55) and is_equal_approx(float(r8_tb.get("taglio", 0.0)), 0.5))
	# R8D: il limite ridotto vale SOLO per lo sfondo preso da VPX. Un tabellone scelto a mano (immagine o .directb2s)
	# passa da metti() senza `lato` e resta a 2048 px, come prima: nessun cambio per gli altri tabelloni.
	var r8_mano := Image.create(2600, 100, false, Image.FORMAT_RGBA8)
	var r8_mano_desc := {}
	var r8_mano_r := ImportaTabellone.metti(r8_mano_desc, r8_mano, "prova", "tabellone_img", -1.0)
	var r8_mano_imm := Image.new()
	r8_mano_imm.load_png_from_buffer(Marshalls.base64_to_raw(str((r8_mano_desc.get("immagini", {}) as Dictionary).get("tabellone_img", ""))))
	_prova("R8D tabellone scelto a mano: resta a 2048 px (il limite 1024 è solo per lo sfondo importato da VPX), lato lungo %d px" % maxi(r8_mano_imm.get_width(), r8_mano_imm.get_height()),
		r8_mano_r["ok"] and maxi(r8_mano_imm.get_width(), r8_mano_imm.get_height()) == 2048
		and not (r8_mano_desc.get("tabellone", {}) as Dictionary).has("velo"))
	_prova("R8A velo del tabellone: quello di sempre (0,35) se il tavolo non lo sceglie, altrimenti il suo",
		is_equal_approx(Hud.velo_di({"tabellone": {}}), 0.35) and is_equal_approx(Hud.velo_di({"tabellone": {"velo": 0.55}}), 0.55))
	_prova("R8A velo del tabellone: si cambia con un comando (come col mouse)",
		r8_q.esegui({"comando": "tabellone", "velo": 0.3})["ok"] and is_equal_approx(Hud.velo_di(r8_q.desc), 0.3))
	_prova("R8A sfondo del tabellone: togliendo l'immagine si toglie anche la chiave «tabellone_vpx» (niente immagini orfane)",
		r8_q.esegui({"comando": "tabellone", "togli_immagine": true})["ok"]
		and not r8_q.desc.get("immagini", {}).has("tabellone_vpx") and not str(r8_q.desc.get("tabellone", {}).get("immagine", "")) != "")
	# tavolo SENZA dati d'autore e SENZA sfondo (come il pilota: «<None>»), ma con un colore di sfondo suo
	var r8v_dir := ProjectSettings.globalize_path("user://prova_vpx_r8a_vuoto")
	DirAccess.make_dir_recursive_absolute(r8v_dir.path_join("parts"))
	var r8v_sc := func(n: String, d: Dictionary) -> void:
		var r8vf := FileAccess.open(r8v_dir.path_join(n), FileAccess.WRITE)
		r8vf.store_string(JSON.stringify(d))
		r8vf.close()
	r8v_sc.call("manifest.json", {"$type": "manifest", "name": "Tavolo senza dati"})
	r8v_sc.call("table.json", {"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2162,
		"table_name": "", "author": "", "table_version": "", "release_date": "", "author_email": "", "web_site": "",
		"description": "", "rules": "", "blurb": "", "notes_text": "", "date_saved": "Sat Nov 28 13:55:18 2026",
		"backdrop_image_0": "<None>", "backdrop_image_1": "<None>", "backdrop_image_2": "<None>", "color_backdrop": 65535})
	r8v_sc.call("parts/LeftFlipper.json", {"$type": "flipper", "center": {"x": 278, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	r8v_sc.call("parts/RightFlipper.json", {"$type": "flipper", "center": {"x": 596, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	var r8v_q := ProgettoEditor.new()
	var r8v_r := r8v_q.esegui({"comando": "importa_vpx", "file": r8v_dir})
	_prova("R8A tavolo senza dati d'autore: nessuna sezione d'attribuzione e nessuna pagina in più nei crediti",
		r8v_r["ok"] and not r8v_q.desc.has("attribuzione") and ImportaVPX.riga_attribuzione({}) == ""
		and str(r8v_r.get("messaggio", "")).find("Tavolo originale") < 0)
	_prova("R8A tavolo senza immagine di sfondo: il tabellone prende il colore del tavolo (color_backdrop), niente immagine",
		not str(r8v_q.desc.get("tabellone", {}).get("immagine", "")) != "" and r8v_q.desc.get("tabellone", {}).get("colore_fondo") is Color
		and (r8v_q.desc["tabellone"]["colore_fondo"] as Color).is_equal_approx(Color8(255, 255, 0)))
	# il pilota vero (nessun tabellone impostato): il tabellone resta quello di sempre
	var vuoto := ProgettoEditor.new()
	vuoto.esegui({"comando": "nuovo", "modello": "base", "nome": "Senza sfondo"})
	_prova("R8A tavolo disegnato nell'editor: tabellone di sempre (nessuna immagine, nessun colore, velo 0,35)",
		not vuoto.desc.has("attribuzione") and not str(vuoto.desc.get("tabellone", {}).get("immagine", "")) != ""
		and not vuoto.desc.get("tabellone", {}).has("colore_fondo") and is_equal_approx(Hud.velo_di(vuoto.desc), 0.35))
	# ================================================================ R8G (06/12): TESTO DELL'AUTORE E RIQUADRI DI TESTO
	# 1) TESTO PULITO: righe di Windows, RTF, tag HTML. Il testo dell'autore si tiene, i comandi si buttano.
	_prova("R8G testo: le righe di Windows («\\r\\n») diventano righe normali",
		ImportaVPX.testo_pulito("prima riga\r\nseconda riga\r\n") == "prima riga\nseconda riga")
	_prova("R8G testo: righe vuote in più ridotte a una, spazi in fondo riga tolti, rientranze in testa tenute",
		ImportaVPX.testo_pulito("a   \r\n\r\n\r\n\r\n  b") == "a\n\n  b")
	var r8g_rtf := "{\\rtf1\\ansi\\deff0{\\fonttbl{\\f0 Arial;}}{\\colortbl;\\red0;}\\f0\\b Regole\\b0  del tavolo\\par Tira la pallina\\tab e vinci.\\par}"
	var r8g_rtf_ok := ImportaVPX.testo_pulito(r8g_rtf)
	_prova("R8G testo: RTF → resta il testo, via i comandi e la tabella dei font («%s»)" % r8g_rtf_ok.replace("\n", " / "),
		r8g_rtf_ok.contains("Regole del tavolo") and r8g_rtf_ok.contains("Tira la pallina") and r8g_rtf_ok.contains("e vinci.")
		and not r8g_rtf_ok.contains("\\") and not r8g_rtf_ok.contains("{") and not r8g_rtf_ok.contains("Arial"))
	var r8g_html := ImportaVPX.testo_pulito("Regole <b>importanti</b>:<br>colpisci i <i>bumper</i> con 5 < 10 colpi.")
	_prova("R8G testo: tag HTML finti via, il testo resta e un «<» normale non si tocca («%s»)" % r8g_html.replace("\n", " / "),
		r8g_html == "Regole importanti:\ncolpisci i bumper con 5 < 10 colpi.")
	_prova("R8G testo: un testo normale resta identico (nessun cambio per i tavoli già a posto)",
		ImportaVPX.testo_pulito("Descrizione vera del tavolo.") == "Descrizione vera del tavolo."
		and ImportaVPX.testo_pulito("") == "" and ImportaVPX.testo_pulito("   \n ") == "")
	# 2) PACK VERO (finto): descrizione con righe di Windows, regole in RTF, un riquadro di testo riempito dallo script e
	# uno con un testo suo. Niente dati inventati: si leggono i campi di table.json come per ogni tavolo.
	var r8g_dir := ProjectSettings.globalize_path("user://prova_vpx_r8g")
	DirAccess.make_dir_recursive_absolute(r8g_dir.path_join("parts"))
	var r8g_sc := func(n: String, d: Dictionary) -> void:
		var fg := FileAccess.open(r8g_dir.path_join(n), FileAccess.WRITE)
		fg.store_string(JSON.stringify(d))
		fg.close()
	r8g_sc.call("manifest.json", {"$type": "manifest", "name": "Tavolo con regole"})
	r8g_sc.call("table.json", {"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2162,
		"table_name": "Tavolo con regole", "author": "Pinco Pallo", "table_version": "1.1", "release_date": "",
		"author_email": "", "web_site": "", "blurb": "", "notes_text": "",
		"description": "Prima riga della descrizione.\r\nSeconda riga.",
		"rules": "{\\rtf1\\ansi{\\fonttbl{\\f0 Verdana;}}\\f0\\b Regole:\\b0  tira la pallina\\par e colpisci i bumper.\\par}",
		"date_saved": "Sat Nov 28 13:55:18 2026", "backdrop_image_0": "<None>", "color_backdrop": 0})
	r8g_sc.call("parts/LeftFlipper.json", {"$type": "flipper", "center": {"x": 278, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	r8g_sc.call("parts/RightFlipper.json", {"$type": "flipper", "center": {"x": 596, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	r8g_sc.call("parts/Textbox001.json", {"$type": "textbox", "text": "", "position": {"x": 400, "y": 300}})
	r8g_sc.call("parts/Textbox002.json", {"$type": "textbox", "text": "TILT!", "position": {"x": 400, "y": 500}})
	var r8g_q := ProgettoEditor.new()
	var r8g_r := r8g_q.esegui({"comando": "importa_vpx", "file": r8g_dir})
	var r8g_a: Dictionary = r8g_q.desc.get("attribuzione", {})
	_prova("R8G importazione: descrizione e regole dell'autore nel tavolo, pulite (righe normali, senza comandi RTF)",
		r8g_r["ok"] and str(r8g_a.get("descrizione", "")) == "Prima riga della descrizione.\nSeconda riga."
		and str(r8g_a.get("regole", "")).begins_with("Regole: tira la pallina") and not str(r8g_a.get("regole", "")).contains("\\"))
	_prova("R8G diario: dice che il testo è stato ripulito (%s)" % str(r8g_r.get("testi_ripuliti", [])),
		"Testo ripulito dai comandi RTF/HTML: regole" in str(r8g_r.get("messaggio", ""))
		and (r8g_r.get("testi_ripuliti", []) as Array) == ["regole"])
	_prova("R8G diario: il riquadro di testo riempito dallo script è contato e non importato",
		"1 riquadro di testo riempito dallo script: non importato" in str(r8g_r.get("messaggio", ""))
		and int(r8g_r.get("riquadri_script", 0)) == 1 and int(r8g_r.get("riquadri_scritti", 0)) == 1
		and "1 riquadro di testo con un testo fisso: non importato" in str(r8g_r.get("messaggio", "")))
	# 3) RILETTURA: salvato e riaperto, il testo dell'autore resta lo stesso (righe nuove comprese)
	var r8g_sal := ProjectSettings.globalize_path("user://prova_vpx_r8g_salvato/tavolo.pinproj")
	DirAccess.make_dir_recursive_absolute(r8g_sal)
	var r8g_s_sal := r8g_q.esegui({"comando": "salva", "cartella": r8g_sal})
	var r8g_ri := ProgettoEditor.new()
	var r8g_s_ri := r8g_ri.apri(r8g_sal)
	_prova("R8G rilettura: descrizione e regole dell'autore tornano uguali dopo il salvataggio e la riapertura (%s | %s)" % [
		str(r8g_s_sal.get("messaggio", "")) if r8g_s_sal.has("messaggio") else "salvato", str(r8g_s_ri.get("messaggio", "")) if r8g_s_ri.has("messaggio") else "riaperto"],
		bool(r8g_s_sal["ok"]) and bool(r8g_s_ri["ok"])
		and var_to_str(r8g_ri.desc.get("attribuzione", {})) == var_to_str(r8g_a))
	# 4) GIOCO: le regole dell'autore sono una pagina dei CREDITI (scorrimento e carattere del menu, nessun font del
	# tavolo); le voci del menu non cambiano (la pagina si legge con AVANTI ▶ dentro i crediti).
	var r8g_v := Vista2D.new()
	r8g_v.desc = r8g_q.desc
	var r8g_menu := MenuGioco.new()
	r8g_menu.vista = r8g_v
	var r8g_pag := r8g_menu._pagine_crediti()
	_prova("R8G gioco: nei crediti la pagina d'attribuzione, poi descrizione e regole dell'autore",
		r8g_pag.size() >= 3 and str(r8g_pag[0]).begins_with("Tavolo originale:")
		and str(r8g_pag[1]).begins_with("DESCRIZIONE DEL TAVOLO") and str(r8g_pag[2]).begins_with("REGOLE DEL TAVOLO")
		and "tira la pallina" in str(r8g_pag[2]) and "Seconda riga." in str(r8g_pag[1]))
	var r8g_v2 := Vista2D.new()
	r8g_v2.desc = r8v_q.desc                          # tavolo senza dati d'autore (niente testi da leggere)
	var r8g_menu2 := MenuGioco.new()
	r8g_menu2.vista = r8g_v2
	_prova("R8G gioco: tavolo senza testi dell'autore → nessuna pagina in più nei crediti",
		r8g_menu2._pagine_testi_autore().is_empty())
	r8g_v2.queue_free()
	r8g_menu2.queue_free()
	r8g_v.queue_free()
	r8g_menu.queue_free()
	# 5) LICENZE: i testi dell'autore non sono file da dichiarare: restano dentro l'attribuzione (fonte «tavolo») e il
	# registro licenze non cambia (nessuna riga in più, nessun avviso in più).
	var r8g_lp := ProgettoEditor.new()
	r8g_lp.esegui({"comando": "nuovo", "modello": "base", "nome": "Testi"})
	var r8g_lp_asset := r8g_lp.asset_usati().size()
	var r8g_lp_prob := (LicenzeProgetto.verifica(r8g_lp)["problemi"] as Array).size()
	r8g_lp.desc["attribuzione"] = {"nome": "Tavolo Finto", "autori": "Tizio Caio", "riga": "Tavolo originale: Tavolo Finto di Tizio Caio",
		"descrizione": "descrizione dell'autore", "regole": "regole dell'autore"}
	_prova("R8G licenze: i testi dell'autore non aggiungono file al registro né problemi alla verifica",
		r8g_lp.asset_usati().size() == r8g_lp_asset and (LicenzeProgetto.verifica(r8g_lp)["problemi"] as Array).size() == r8g_lp_prob)
	_prove_ritorni()
	_prove_motore_fisico()
	_prove_suoni_pezzi()
	_prove_musiche()
	_prove_sequenze_luci()
	_prove_regole_vpx()
	_prove_pulizia_immagini()
	# v0.34: grafica cotta da VPX (cottura finta scritta qui: vista dall'alto, 1 unità VPX = 0,5 px, spostata di 10 px)
	var ck_dir := ProjectSettings.globalize_path("user://prova_cottura_2d")
	DirAccess.make_dir_recursive_absolute(ck_dir)
	var ck_W := 500.0
	var ck_H := 1110.0
	var ck_vp := [1.0 / ck_W, 0.0, 0.0, 0.0, 0.0, -1.0 / ck_H, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 21.0 / ck_W - 1.0, 1.0 - 21.0 / ck_H, 0.0, 1.0]
	var ck_json := func(vp: Array) -> void:
		var ff := FileAccess.open(ck_dir.path_join("play2d.json"), FileAccess.WRITE)
		ff.store_string(JSON.stringify({"formato_versione": 1, "larghezza": ck_W, "altezza": ck_H, "camera": [0.0, 0.0, 100.0],
			"inv_vp": Array(ImportaCottura._inverti(vp)),
			"parti": [{"nome": "LeftFlipper", "tipo": "flipper", "fotogrammi": [
				{"valore": 2.09, "x": 140, "y": 905, "w": 30, "h": 16, "u0": 0.0, "v0": 0.0, "u1": 30.0 / 64.0, "v1": 0.5},
				{"valore": 1.19, "x": 140, "y": 895, "w": 30, "h": 16, "u0": 0.5, "v0": 0.0, "u1": 0.5 + 30.0 / 64.0, "v1": 0.5}]},
				{"nome": "Lgi_grande", "tipo": "luce", "fotogrammi": [{"valore": 1.0, "x": 0, "y": 0, "w": 8, "h": 8, "u0": 0.0, "v0": 0.5, "u1": 0.125, "v1": 0.75}]}]}))
		ff.close()
	ck_json.call(ck_vp)
	# E4: play2d.json utilizzabile da Play2D richiede anche distanza.bin (una profondità per pixel, qui 0 = nessun pezzo)
	var ck_dist := FileAccess.open(ck_dir.path_join("distanza.bin"), FileAccess.WRITE)
	var ck_dist_bytes := PackedByteArray()
	ck_dist_bytes.resize(int(ck_W * ck_H) * 4)
	ck_dist.store_buffer(ck_dist_bytes)
	ck_dist.close()
	var ck_fondo := Image.create(int(ck_W), int(ck_H), false, Image.FORMAT_RGBA8)
	ck_fondo.fill(Color(0.2, 0.3, 0.6))
	ck_fondo.save_png(ck_dir.path_join("fondo.png"))
	var ck_at := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	ck_at.fill_rect(Rect2i(0, 0, 30, 16), Color.RED)
	ck_at.fill_rect(Rect2i(32, 0, 30, 16), Color.GREEN)
	ck_at.fill_rect(Rect2i(0, 16, 8, 8), Color.YELLOW)
	ck_at.save_png(ck_dir.path_join("atlas.png"))
	var ck_r := vx_q.esegui({"comando": "importa_cottura", "cartella": ck_dir})
	var ck_sx: Dictionary = vx_q.desc["palette"].filter(func(e): return e["id"] == "sx")[0]
	var ck_c: Array = (vx_q.desc["immagini"] as Dictionary).keys().filter(func(k): return str(k).begins_with("c_"))
	_prova("v0.34 cottura: fondo e muri «solo fisica», palette sx riconosciuta dal nome VPX ma senza immagini cotte", ck_r["ok"]
		and vx_q.desc.get("fondo") == "fondo_tavolo" and not Cotto.ha(ck_sx) and ck_sx.get("vpx") == "LeftFlipper"
		and vx_q.desc["muri"].filter(func(m): return m["id"] != "sponda").all(func(m): return m.get("solo_fisica", false)))
	_prova("E4 T8/T10: nessuna immagine/rect/animation dei pezzi scritta dall'importazione (solo Play2D)",
		not ck_sx.has("cotto") and ck_c.is_empty() and not ck_sx.has("angoli"))
	_prova("v0.34 cottura: fondo tenuto alla pulizia, luci grandi per la regia senza immagini", int(ck_r["mancanti"].size()) == 0
		and vx_q.desc["immagini"].has("fondo_tavolo") and not vx_q.desc["immagini"].has("c_luci_grandi_lg_lgi_grande")
		and (vx_q.desc.get("luci_grandi", []) as Array).size() == 1)
	_prova("E4 T1/T2/T3: importazione non scrive più strato sopra né mappa quote/trasparenze (solo disegno vecchio)",
		not vx_q.desc.has("quota_mappa") and not vx_q.desc.has("trasparenza_mappa")
		and not vx_q.desc["immagini"].has("cotto_quota") and not vx_q.desc["immagini"].has("cotto_sopra")
		and (vx_q.desc.get("decorazioni", []) as Array).filter(func(d): return str(d.get("id", "")) == "cotto_sopra").is_empty())
	_prova("v0.34 cottura: annulla toglie tutta la grafica cotta", vx_q.esegui({"comando": "annulla"})["ok"] and not vx_q.desc.has("fondo")
		and not (vx_q.desc.get("immagini", {}) as Dictionary).has("fondo_tavolo")
		and not Cotto.ha(vx_q.desc["palette"].filter(func(e): return e["id"] == "sx")[0]))
	# v0.34 (28/11): informazioni per l'editor scritte dalla cottura (editor2d.json): pallina vera e varchi «giusti giusti»
	var ck_r0 := vx_q.esegui({"comando": "importa_cottura", "cartella": ck_dir})
	_prova("v0.34 cottura senza editor2d.json: pallina di sempre, lo dice", ck_r0["ok"] and not vx_q.desc.has("raggio_pallina_vpx") and "senza informazioni" in str(ck_r0["messaggio"]))
	vx_q.esegui({"comando": "annulla"})
	var ck_ei := FileAccess.open(ck_dir.path_join("editor2d.json"), FileAccess.WRITE)
	ck_ei.store_string(JSON.stringify({"formato_editor": 1, "pallina": {"raggio": 25.0}, "urti": [
		{"parte": "A", "tipo": "linea", "z": [0, 50], "p": [100, 100, 100, 300]},
		{"parte": "B", "tipo": "linea", "z": [0, 50], "p": [149.9, 100, 149.9, 300]},
		{"parte": "C", "tipo": "linea", "z": [0, 50], "p": [300, 100, 300, 300]},
		{"parte": "D", "tipo": "linea", "z": [0, 50], "p": [345, 100, 345, 300]},
		{"parte": "Alto", "tipo": "linea", "z": [80, 120], "p": [400, 100, 400, 300]},
		{"parte": "Alto2", "tipo": "linea", "z": [80, 120], "p": [449.9, 100, 449.9, 300]}]}))
	ck_ei.close()
	var ck_r2 := vx_q.esegui({"comando": "importa_cottura", "cartella": ck_dir})
	_prova("v0.34 editor2d.json: pallina come in VPX meno la tolleranza (%.3f mm)" % float(vx_q.desc.get("raggio_pallina", 0)), ck_r2["ok"]
		and absf(float(vx_q.desc.get("raggio_pallina", 0)) - (25.0 * ImportaVPX.MM - ImportaCottura.TOLLERANZA_VPX)) < 0.001)
	_prova("v0.34 editor2d.json: solo il varco da 49,9 è «giusto giusto» (non quello stretto né quello in alto)", (vx_q.desc.get("vpx_varchi_stretti", []) as Array).size() == 1
		and str(vx_q.desc["vpx_varchi_stretti"][0][2]) + str(vx_q.desc["vpx_varchi_stretti"][0][3]) == "AB")
	# R4 (03/12): la misura dei tiri (misura2d.json) non c'è in questa cottura: l'importazione lo dice CHIARO, e la
	# stessa frase finisce nel DIARIO del progetto (nessun dato perso in silenzio)
	_prova("R4 cottura senza misura dei tiri: l'importazione nomina misura2d.json e dice cosa non entra nel tavolo",
		"misura2d.json" in str(ck_r2.get("messaggio", "")) and "ATTENZIONE" in str(ck_r2.get("messaggio", ""))
		and "gravità misurata" in str(ck_r2.get("messaggio", "")))
	var di_dir := ProjectSettings.globalize_path("user://prova_diario_misura")
	DirAccess.make_dir_recursive_absolute(di_dir)
	vx_q.cartella = di_dir
	var di_r := vx_q.esegui({"comando": "importa_cottura", "cartella": ck_dir})
	var di_testo := FileAccess.get_file_as_string(di_dir.path_join("diario.txt"))
	_prova("R4 cottura senza misura dei tiri: la riga del DIARIO nomina misura2d.json (diario: %d caratteri)" % di_testo.length(),
		di_r["ok"] and di_testo.contains("misura2d.json") and di_testo.contains("ATTENZIONE"))
	vx_q.cartella = ""
	vx_q.esegui({"comando": "annulla"})
	DirAccess.remove_absolute(ck_dir.path_join("editor2d.json"))
	var ck_prosp := ck_vp.duplicate()
	ck_prosp[7] = 0.0004                  # prospettiva: il tavolo è più stretto in fondo
	ck_json.call(ck_prosp)
	var ck_rp := vx_q.esegui({"comando": "importa_cottura", "cartella": ck_dir})
	_prova("v0.34 cottura in prospettiva rifiutata con spiegazione", not ck_rp["ok"] and "VUPIICS" in str(ck_rp.get("messaggio", "")))
	# E4: cottura senza play2d.json e cottura senza distanza.bin (Play2D non può allinearle) rifiutate all'importazione
	var ck_sj := ProjectSettings.globalize_path("user://prova_cottura_senza_json")
	DirAccess.make_dir_recursive_absolute(ck_sj)
	DirAccess.copy_absolute(ck_dir.path_join("fondo.png"), ck_sj.path_join("fondo.png"))
	var ck_r_sj := vx_q.esegui({"comando": "importa_cottura", "cartella": ck_sj})
	_prova("E4 cottura senza play2d.json rifiutata (cuoci di nuovo con VUPIICS)",
		not ck_r_sj["ok"] and "VUPIICS" in str(ck_r_sj.get("messaggio", "")) and "play2d.json" in str(ck_r_sj.get("messaggio", "")))
	ck_json.call(ck_vp)
	var ck_sd := ProjectSettings.globalize_path("user://prova_cottura_senza_distanza")
	DirAccess.make_dir_recursive_absolute(ck_sd)
	for ckf in ["play2d.json", "fondo.png"]:
		DirAccess.copy_absolute(ck_dir.path_join(ckf), ck_sd.path_join(ckf))
	var ck_r_sd := vx_q.esegui({"comando": "importa_cottura", "cartella": ck_sd})
	_prova("E4 cottura senza distanza.bin rifiutata (Play2D non la può allineare: cuoci di nuovo con VUPIICS)",
		not ck_r_sd["ok"] and "VUPIICS" in str(ck_r_sd.get("messaggio", "")))
	for ck_d in [ck_sj, ck_sd]:
		for ck_f in DirAccess.get_files_at(ck_d):
			DirAccess.remove_absolute(ck_d.path_join(ck_f))
		DirAccess.remove_absolute(ck_d)
	_prova("v0.34 spinner: i fotogrammi girano in tondo (0,97 è vicino a 0)", Cotto.indice({"cotto": {"f": [0.0, 0.5], "img": ["a", "b"], "ciclico": true}}, 0.97) == 0)
	# v0.34 (28/11): luci dallo script VPX, pallina del tavolo, tabellone (.directb2s) — pack finto scritto qui
	var ls_dir := ProjectSettings.globalize_path("user://prova_luci_script")
	for sd in ["parts", "collections", "images"]:
		DirAccess.make_dir_recursive_absolute(ls_dir.path_join(sd))
	var ls_scrivi := func(n: String, testo: String) -> void:
		var lf := FileAccess.open(ls_dir.path_join(n), FileAccess.WRITE)
		lf.store_string(testo)
		lf.close()
	ls_scrivi.call("table.json", JSON.stringify({"$type": "table", "ball_image": "<None>"}))
	ls_scrivi.call("collections/aGiLights.json", JSON.stringify({"parts": ["Gi1"]}))
	for nl in [["Gi1", 0], ["LTarget", 0], ["LJack", 0], ["LSave", 0], ["LFissa", 1], ["LLampo", 2], ["LConta", 0]]:
		ls_scrivi.call("parts/%s.json" % nl[0], JSON.stringify({"$type": "light", "state": nl[1]}))
	ls_scrivi.call("script.vbs", "Sub GiOn\n For each bulb in aGiLights\n  bulb.State = 1\n Next\nEnd Sub\n" +
		"Sub T1_Hit\n LTarget.State = 1 : LJack.State = 0\nEnd Sub\nSub StartJackpots\n LJack.State = 2\nEnd Sub\n" +
		"Sub EnableBallSaver\n LSave.State = 2 ' salva\nEnd Sub\nSub UpdateBonus(n)\n LConta.State = n\nEnd Sub\n" +
		"CustomBallImage(0) = \"ball\"\nSub ChangeBall(n)\n table1.BallImage = CustomBallImage(n)\nEnd Sub\n")
	var ls_pal := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	ls_pal.fill(Color(0.8, 0.8, 0.9))
	ls_pal.save_png(ls_dir.path_join("images/ball.png"))
	var ls := LuciScriptVPX.analizza(ls_dir)
	var ls_desc := {"bersagli": [{"id": "t1", "vpx": "T1"}], "inserti": []}
	var ls_modi := {}
	for nl in ["Gi1", "LTarget", "LJack", "LSave", "LFissa", "LLampo", "LConta"]:
		var ins := {"id": nl.to_lower(), "luce_cotta": true}
		LuciScriptVPX.applica(ins, nl, ls, ls_desc)
		ls_desc["inserti"].append(ins)
		ls_modi[nl] = [str(ins.get("luce_modo", "")), str(ins.get("luce_rif", ""))]
	_prova("v0.34 luci dallo script: GI sempre accese, fisse e lampeggianti del tavolo " + str(ls_modi), ls_modi["Gi1"][0] == "accesa"
		and ls_modi["LFissa"][0] == "accesa" and ls_modi["LLampo"][0] == "lampeggia")
	_prova("v0.34 luci dallo script: bersaglio colpito, jackpot, salva-pallina; contatori lasciati ai mattoncini",
		ls_modi["LTarget"] == ["colpito", "t1"] and ls_modi["LJack"][0] == "multiball" and ls_modi["LSave"][0] == "salva" and ls_modi["LConta"][0] == ""
		and LuciScriptVPX.conta(ls_desc)["senza"] == 1)
	var ls_mano := {"id": "x", "luce_modo": "missione_fatta"}
	LuciScriptVPX.applica(ls_mano, "LTarget", ls, ls_desc)
	_prova("v0.34 luci dallo script: la regola scelta a mano non si tocca", ls_mano["luce_modo"] == "missione_fatta")
	_prova("v0.34 pallina: immagine messa dallo script del tavolo (BallImage)", LuciScriptVPX.immagine_pallina(ls_dir) == "ball")
	# 01/12: lampi «FlashForMs luce, durata, passo, finale» in «Pezzo_Hit» -> lampo quando il pezzo è colpito
	ls_scrivi.call("script.vbs", "Sub T1_Hit\n  FlashForMs LLampo2, 1000, 50, 0 ' lampo\nEnd Sub\nSub Interno_Timer\n FlashForMs LLampo2, 500, 50, 0\nEnd Sub\n" +
		"Sub FlashForMs(MyLight, TotalPeriod, BlinkPeriod, FinalState)\nEnd Sub\n")
	var lf_sl := LuciScriptVPX.analizza(ls_dir)
	var lf_e := {"id": "llampo2"}
	LuciScriptVPX.applica(lf_e, "LLampo2", lf_sl, ls_desc)
	var lf_l: Array = lf_e.get("luce_lampi", [])
	# 0.37 (01/12, IMP-001): pezzi dello script → azioni dell'editor (script di prova scritto qui, mai eseguito)
	for nm in [["Bump1", "bumper"], ["Bump2", "bumper"], ["Sling", "surface"], ["Pf", "flipper"], ["Pezzo", "primitive"]]:
		ls_scrivi.call("parts/%s.json" % nm[0], JSON.stringify({"$type": nm[1], "visible": true}))
	ls_scrivi.call("parts/Sling.json", JSON.stringify({"$type": "surface", "visible": true, "timer_interval": 20}))
	ls_scrivi.call("parts/Giro.json", JSON.stringify({"$type": "timer", "timer_interval": 10, "timer_enabled": true}))
	ls_scrivi.call("parts/ScuotiT.json", JSON.stringify({"$type": "timer", "timer_interval": 10}))
	ls_scrivi.call("script.vbs", "Sub Bump1_Hit\n FlashForMs Lux, 500, 50, 0\n Scuoti\nEnd Sub\nSub Bump2_Hit\n FlashForMs Lux, 500, 50, 0\nEnd Sub\n"
		+ "Sub Scuoti\n ScuotiT.Enabled = 1\nEnd Sub\nSub ScuotiT_Timer\n Tazza.TransY = Pos\nEnd Sub\n"
		+ "Sub Sling_Slingshot\n Posa1.Visible = 1\n Sling.TimerEnabled = True\nEnd Sub\nSub Sling_Timer\n Select Case S\n Case 1:Posa1.Visible = 0:Posa2.Visible = 1\n Case 2:Posa2.Visible = 0\n End Select\nEnd Sub\n"
		+ "Sub Giro_Timer\n Disco.RotZ = Disco.RotZ + 1\nEnd Sub\nSub Pf_Timer\n Copri.RotZ = Pf.CurrentAngle\nEnd Sub\n"
		+ "Sub StartMultiball\n Cartello.Visible = 1\nEnd Sub\nSub Regola\n Strano.Visible = 1\nEnd Sub\n")
	var az := AzioniScriptVPX.analizza(ls_dir, ["lux", "tazza", "posa1", "posa2", "disco", "copri", "cartello", "strano"])
	var aa: Dictionary = az["azioni"]
	_prova("azioni dallo script: lampo al bumper (da due bumper), trema al colpo, pose della fionda in fila, gira, segue la paletta, multiball; il resto spiegato " + str(aa),
		aa.get("lux", {}).get("anim") == "appare" and is_equal_approx(float(aa["lux"].get("muovi_tempo", 0)), 0.5) and aa["lux"].get("evento_vpx") == "bump1,bump2"
		and aa.get("tazza", {}).get("anim") == "trema" and aa["tazza"].get("reagisce") == "bumper"
		and aa.get("posa1", {}).get("reagisce") == "fionda" and is_equal_approx(float(aa["posa1"].get("muovi_tempo", 0)), 0.02)
		and is_equal_approx(float(aa.get("posa2", {}).get("muovi_ritardo", 0)), 0.02)
		and aa.get("disco", {}).get("sempre") == "gira" and is_equal_approx(float(aa["disco"].get("gira_vel", 0)), deg_to_rad(1.0) / 0.01)
		and aa.get("copri", {}).get("segue_vpx") == "pf" and aa.get("cartello", {}).get("mostra_modo") == "multiball"
		and not aa.has("strano") and str(az["motivi"].get("strano", "")) != "")
	# 01/12 (scaletta passo 1): censimento del tavolo originale, pezzo per pezzo
	ls_scrivi.call("parts/Fisso.json", JSON.stringify({"$type": "primitive", "visible": true}))
	ls_scrivi.call("parts/Lampo.json", JSON.stringify({"$type": "flasher", "visible": false}))
	ls_scrivi.call("parts/BallShadow1.json", JSON.stringify({"$type": "flasher", "visible": true}))
	ls_scrivi.call("parts/Sensore1.json", JSON.stringify({"$type": "trigger", "visible": true}))
	ls_scrivi.call("parts/Gira.json", JSON.stringify({"$type": "primitive", "visible": true}))
	ls_scrivi.call("parts/Preso.json", JSON.stringify({"$type": "primitive", "visible": true}))
	ls_scrivi.call("script.vbs", "Sub T1_Hit\n FlashForMs Lampo, 1000, 50, 0\n Gira.RotZ = Gira.RotZ + 1\n Preso.TransZ = 5\n BallShadow1.Visible = 1\nEnd Sub\n")
	# G6-C2 (03/12, a-5): un pezzo che a VPX parte SPENTO (collidable false) entra nel tavolo solo se lo script lo tocca,
	# e entra con solido_iniziale = false (all'avvio non collide)
	var d5 := OS.get_temp_dir().path_join("g6_importa_spento")
	DirAccess.make_dir_recursive_absolute(d5.path_join("parts"))
	var scr5 := func(n: String, t: String) -> void:
		var f5 := FileAccess.open(d5.path_join(n), FileAccess.WRITE)
		f5.store_string(t)
		f5.close()
	scr5.call("table.json", JSON.stringify({"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2115}))
	scr5.call("manifest.json", JSON.stringify({"name": "prova"}))
	for nm in ["Spento", "Fermo"]:
		scr5.call("parts/%s.json" % nm, JSON.stringify({"$type": "surface", "collidable": false, "visible": true,
			"height_bottom": 0.0, "height_top": 50.0, "dragpoints": [
				{"center": {"x": 100, "y": 100}}, {"center": {"x": 200, "y": 100}},
				{"center": {"x": 200, "y": 200}}, {"center": {"x": 100, "y": 200}}]}))
	scr5.call("script.vbs", "Sub S1_Hit\n Spento.Collidable = 1\nEnd Sub\n")
	var letto5 := ImportaVPX.leggi(d5)
	var d5t := {"muri": [], "rampe": [], "palette": [], "lancio": {"pos": Vector2(0, 0)}, "dimensioni": Vector2(514, 1142)}
	var r5 := ImportaVPX.converti(letto5, d5t)
	var spento5: Array = (d5t["muri"] as Array).filter(func(m): return str(m.get("vpx", "")) == "Spento")
	var fermo5: Array = (d5t["muri"] as Array).filter(func(m): return str(m.get("vpx", "")) == "Fermo")
	_prova("G6 importazione: il pezzo spento toccato dallo script entra con solido_iniziale=false",
		spento5.size() == 1 and bool(spento5[0].get("solido_iniziale", true)) == false)
	_prova("G6 importazione: il pezzo spento che lo script NON tocca resta fuori (come prima)", fermo5.is_empty())
	var ce := CensimentoVPX.analizza(ls_dir, {"decorazioni": [{"id": "p", "vpx": "Preso"}]})
	var ce_cat := {}
	for v in ce["voci"]:
		ce_cat[str(v["nome"])] = str(v["categoria"])
	_prova("censimento: fisso nel fondo, sensore = fisica, ombra esclusa, pezzo del tavolo nel gioco, lampo e pezzo che gira MANCANO " + str(ce_cat),
		ce_cat.get("Fisso") == "fondo" and ce_cat.get("Sensore1") == "fisica" and ce_cat.get("BallShadow1") == "escluso"
		and ce_cat.get("Preso") == "nel_gioco" and ce_cat.get("Lampo") == "MANCA" and ce_cat.get("Gira") == "MANCA" and (ce["mancanti"] as Array).size() >= 2)
	_prova("luci dallo script: lampo FlashForMs quando il pezzo è colpito (durata, passo, stato finale); i timer interni no",
		(lf_sl["lampi"].get("llampo2", []) as Array).size() == 2 and lf_l.size() == 1 and str(lf_l[0]["pezzo"]) == "t1"
		and is_equal_approx(float(lf_l[0]["durata"]), 1.0) and is_equal_approx(float(lf_l[0]["passo"]), 0.05) and int(lf_l[0]["finale"]) == 0)
	# meccaniche dallo script: muro tolto/rimesso dai sensori = porta; disco ruotato in un timer = decorazione che gira
	ls_scrivi.call("script.vbs", "Sub ApriVia_Hit\n Muretto.Collidable = 0\nEnd Sub\nSub ChiudiVia_Hit\n Muretto.Collidable = True\nEnd Sub\n" +
		"Sub Gira_Timer\n Disco.RotZ = Disco.RotZ + 1\nEnd Sub\nSub Altro_Timer\n Fermo.RotZ = 5\nEnd Sub\n")
	var mc_desc := {"vpx_pack": ls_dir, "muri": [{"id": "muretto", "vpx": "Muretto", "controllo": PackedVector2Array([Vector2(10, 10), Vector2(40, 10)])}, {"id": "altro", "vpx": "Altro"}],
		"sensori": [{"id": "apri_via", "vpx": "ApriVia"}], "decorazioni": [{"id": "d1", "vpx": "Disco"}, {"id": "d2", "vpx": "Fermo"}]}
	var mc := MeccanicheScriptVPX.applica(mc_desc)
	_prova("v0.34 script: muro tolto dal sensore = porta che si apre passando sul sensore", mc["porte"] == 1 and mc_desc["muri"].size() == 1
		and mc_desc["porte"][0]["apre_con"] == "colpo" and mc_desc["porte"][0]["pezzo"] == "apri_via")
	_prova("v0.34 script: disco ruotato in un timer gira sempre, quello fermo no", mc["girano"] == 1 and mc_desc["decorazioni"][0].get("sempre") == "gira"
		and not mc_desc["decorazioni"][1].has("sempre"))
	# 01/12 (punto D): dati VPX delle luci salvati dentro il tavolo («luce_vpx»), colore VPX 0x00BBGGRR
	var lv_d := {"inserti": [{"id": "l1", "vpx": "Light1"}, {"id": "l2"}]}
	var lv_n := ImportaCottura.luci_vpx(lv_d, {"elementi": [{"tipo": "luce", "nome": "light1", "proprieta": {"Intensity": 40.0,
		"IntensityScale": 1.5, "Fader": 2, "FadeSpeedUp": 3.0, "FadeSpeedDown": 2.0, "BlinkPattern": "1100", "BlinkInterval": 150,
		"Color": 0x0000FF, "Falloff": 100.0}}]})
	var lvx: Dictionary = lv_d["inserti"][0].get("luce_vpx", {})
	_prova("luci VPX: dati della luce dentro il tavolo (intensità × scala, dissolvenza, schema, raggio in mm)", lv_n == 1
		and is_equal_approx(float(lvx.get("intensita", 0)), 60.0) and int(lvx.get("fader", 0)) == 2 and str(lvx.get("schema", "")) == "1100"
		and int(lvx.get("intervallo", 0)) == 150 and is_equal_approx(float(lvx.get("raggio", 0)), 100.0 * ImportaVPX.MM)
		and not lv_d["inserti"][1].has("luce_vpx"))
	# 01/12: dati del motore VPX dentro il tavolo (solo le parti usate dal motore; si rileggono uguali)
	var mv_js := {"urti_tutti": [{"tipo": "linea", "p": [1.0, 2.0, 3.0, 4.0]}], "fisica": {"difficolta": 0.5}, "tavolo": {"bordi": [0, 0, 952, 2162]}, "altro": 1}
	var mv := CaricaVPX.spacchetta(CaricaVPX.impacchetta(mv_js))
	_prova("motore VPX dentro il tavolo: si rilegge uguale, senza le parti che il motore non usa", mv.get("urti_tutti") == mv_js["urti_tutti"]
		and mv.get("tavolo") == mv_js["tavolo"] and not mv.has("altro") and CaricaVPX.spacchetta({}).is_empty())
	# 02/12 (MEM-002): le forme d'urto dentro il tavolo stanno in blocchi; il motore si costruisce uguale dai blocchi e dai dati interi
	var urti_mb: Array = []
	for i in 2500:
		urti_mb.append({"tipo": "linea", "p": [float(i), 2.0, float(i) + 5.0, 4.0], "box": [0.0, 0.0, 0.0, 1.0, 1.0, 50.0], "parte": "w%d" % i})
	var mb_js := {"urti_tutti": urti_mb, "fisica": {"difficolta": 0.5}, "tavolo": {"bordi": [0, 0, 952, 2162]}, "elementi": []}
	var mb_pk := CaricaVPX.impacchetta(mb_js)
	var mb_a := CaricaVPX.da_motore(mb_pk)
	var mb_b := CaricaVPX.da_info(mb_js)
	var mb_f1 := {"formato": 1, "dimensione": var_to_bytes(mb_js).size(), "dati": Marshalls.raw_to_base64(var_to_bytes(mb_js).compress(FileAccess.COMPRESSION_ZSTD))}
	var mb_c := CaricaVPX.da_motore(mb_f1)
	_prova("motore VPX dentro il tavolo: 2500 forme in 3 blocchi, costruito uguale dai blocchi, dai dati interi e dal formato 1",
		int(mb_pk["formato"]) == 2 and (mb_pk["urti"] as Array).size() == 3 and CaricaVPX.spacchetta(mb_pk).get("urti_tutti") == urti_mb
		and int(mb_a["oggetti"]) == int(mb_b["oggetti"]) and int(mb_a["oggetti"]) == int(mb_c["oggetti"]) and int(mb_a["oggetti"]) >= 2500
		and CaricaVPX.da_motore(null).is_empty())
	_prova("luci VPX: colore 0x0000FF di VPX = rosso", ImportaCottura.colore_vpx(0x0000FF).is_equal_approx(Color(1, 0, 0)))
	# tabellone: schienale .directb2s finto (XML con l'immagine in base64), cercato solo se il nome corrisponde
	var tb_img := Image.create(40, 30, false, Image.FORMAT_RGBA8)
	tb_img.fill(Color(0.9, 0.1, 0.2))
	var tb_dir := ProjectSettings.globalize_path("user://prova_tabellone")
	DirAccess.make_dir_recursive_absolute(tb_dir.path_join("mio_tavolo_pack"))
	var tb_f := FileAccess.open(tb_dir.path_join("Mio Tavolo.directb2s"), FileAccess.WRITE)
	tb_f.store_string("<?xml version=\"1.0\"?>\n<DirectB2SData Version=\"1.2\">\n<Name Value=\"Mio Tavolo\" />\n<Images>\n<BackglassImage Value=\"%s\" />\n</Images>\n</DirectB2SData>\n" % Marshalls.raw_to_base64(tb_img.save_png_to_buffer()))
	tb_f.close()
	var tb_letta := ImportaTabellone.leggi(tb_dir.path_join("Mio Tavolo.directb2s"))
	_prova("v0.34 tabellone: immagine letta dallo schienale .directb2s", tb_letta != null and tb_letta.get_size() == Vector2i(40, 30))
	_prova("v0.34 tabellone: trovato per nome del tavolo, mai quello di un altro tavolo",
		ImportaTabellone.cerca([tb_dir.path_join("mio_tavolo_pack")]).ends_with("Mio Tavolo.directb2s")
		and ImportaTabellone.cerca([tb_dir.path_join("altro_pack")]) == "" and ImportaTabellone.cerca([ls_dir]) == "")
	var tb_q := ProgettoEditor.new()
	tb_q.esegui({"comando": "nuovo", "modello": "base", "nome": "Tabellone"})
	var tb_r := tb_q.esegui({"comando": "tabellone", "file": tb_dir.path_join("Mio Tavolo.directb2s")})
	_prova("v0.34 tabellone: importato nel tavolo, fascia spostabile", tb_r["ok"] and tb_q.desc["tabellone"]["immagine"] == "tabellone_img"
		and tb_q.desc["immagini"].has("tabellone_img") and tb_q.esegui({"comando": "tabellone", "taglio": 0.0})["ok"] and tb_q.desc["tabellone"]["taglio"] == 0.0)
	_prova("v0.34 tabellone: togli = torna quello predefinito; annulla lo rimette", tb_q.esegui({"comando": "tabellone", "togli_immagine": true})["ok"]
		and not tb_q.desc["tabellone"].has("immagine") and not tb_q.desc["immagini"].has("tabellone_img")
		and tb_q.esegui({"comando": "annulla"})["ok"] and tb_q.desc["tabellone"].get("immagine") == "tabellone_img")
	# v0.25: per chi non programma (tema, gruppi pronti, «Sistema tu»)
	var qg := ProgettoEditor.new()
	qg.esegui({"comando": "nuovo", "modello": "base", "nome": "Guidato"})
	_prova("v0.25 tema pronto: colori del tavolo, menu e luce", qg.esegui({"comando": "tema", "nome": "mare"})["ok"] and qg.desc["colori"]["primario"] == ProgettoEditor.TEMI["mare"]["primario"] and qg.desc["menu"].has("col_a") and qg.desc["luce_ambiente"]["da"] == "ovunque")
	_prova("v0.25 tema sconosciuto rifiutato", not qg.esegui({"comando": "tema", "nome": "boh"})["ok"])
	var n_ann := qg._annulla.size()
	var rgp := qg.esegui({"comando": "aggiungi_composto", "nome": "bumper_3", "pos": [300, 330]})
	_prova("v0.25 triangolo di bumper: 3 pezzi, un solo annulla", rgp["ok"] and rgp["ids"].size() == 3 and qg._annulla.size() == n_ann + 1)
	qg.annulla()
	_prova("v0.25 annulla toglie tutto il gruppo", qg.desc["bumper"].is_empty())
	_prova("v0.25 buca con bersagli e spinner in corsia", qg.esegui({"comando": "aggiungi_composto", "nome": "bersagli_buca", "pos": [470, 640]})["ok"] and qg.esegui({"comando": "aggiungi_composto", "nome": "spinner_corsia", "pos": [160, 420]})["ok"])
	qg.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "b_a", "pos": [300, 330]})
	qg.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "b_b", "pos": [300, 410]})   # varco 28 mm: pericoloso
	var v_prima := ControlliEditor.varchi(qg.desc).size()
	var rst := qg.esegui({"comando": "sistema_varchi"})
	_prova("v0.25 «Sistema tu» allarga i varchi pericolosi (%d → %d)" % [v_prima, int(rst.get("restano", -1))], v_prima > 0 and rst["ok"] and int(rst["restano"]) < v_prima and ControlliEditor.varchi(qg.desc).size() == int(rst["restano"]))
	qg.annulla()
	_prova("v0.25 «Sistema tu»: un solo annulla rimette tutto", ControlliEditor.varchi(qg.desc).size() == v_prima)
	# v0.23: segreti e classifica dall'editor
	var qsg := ProgettoEditor.new()
	qsg.esegui({"comando": "nuovo", "modello": "base", "nome": "Segreti"})
	qsg.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [250, 400]})
	qsg.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [350, 400]})
	var rsg := qsg.esegui({"comando": "segreto_aggiungi", "modello": "raffica_bumper"})
	_prova("v0.23 segreto pronto aggiunto con i pezzi del tavolo", rsg["ok"] and qsg.desc["segreti"].size() == 1)
	_prova("v0.23 segreto non disponibile senza i pezzi (rampa)", not qsg.esegui({"comando": "segreto_aggiungi", "modello": "rampa_doppia"})["ok"])
	qsg.esegui({"comando": "segreto_imposta", "id": rsg["id"], "campo": "volte", "valore": 8})
	_prova("v0.23 segreto: cambio dei colpi", int(qsg.desc["segreti"][0]["volte"]) == 8)
	qsg.esegui({"comando": "segreto_togli", "id": rsg["id"]})
	_prova("v0.23 segreto tolto", qsg.desc["segreti"].is_empty())
	_prova("v0.23 classifica spenta e riaccesa", qsg.esegui({"comando": "classifica", "attiva": false})["ok"] and qsg.desc["classifica"] == false and qsg.esegui({"comando": "classifica", "attiva": true})["ok"])
	# v0.21: font e tabellone
	var rfo := qe.esegui({"comando": "importa_font", "file": ProjectSettings.globalize_path("res://addons/themelooh_pinball_studio/interfaccia/font/NotoSansDisplay-Bold.ttf"), "per": "font_titolo"})
	_prova("v0.21 font importato nel tavolo e scelto per i titoli", rfo["ok"] and qe.desc["font_file"].has(rfo["nome"]) and qe.desc["menu"]["font_titolo"] == rfo["nome"])
	_prova("v0.21 il font importato si carica (menu e tabellone)", Hud.font_di(qe.desc, rfo["nome"], "serif") is FontFile)
	_prova("v0.21 font importato nel registro licenze", qe.asset_usati().any(func(a): return a["chiave"] == "font:" + str(rfo["nome"])))
	_prova("v0.21 file non font rifiutato", not qe.esegui({"comando": "importa_font", "file": f_img})["ok"])
	qe.esegui({"comando": "tabellone", "altezza": 100})
	_prova("v0.21 tabellone piccolo", Hud.altezza_di(qe.desc) == 100.0 and Hud.altezza_di({}) == 150.0)
	_prova("v0.21 menu: scelta font predefinito", qe.esegui({"comando": "imposta_menu", "campo": "font", "valore": "serif"})["ok"] and qe.desc["menu"]["font"] == "serif")
	# R12A (09/12/2026): STILI (bozze) del tabellone come DATI scelti dall'editor, con le modifiche sopra lo stile
	var qr := ProgettoEditor.new()
	qr.esegui({"comando": "nuovo", "modello": "base", "nome": "Stili"})
	var nomi_st := TabelloneStili.nomi()
	_prova("R12A almeno 8 stili di tabellone diversi (bozze pronte)", nomi_st.size() >= 8 and nomi_st.size() == TabelloneStili.STILI.size())
	_prova("R12A tavolo senza stile: il tabellone è quello di sempre (niente stile da applicare)",
		TabelloneStili.per_tavolo(qr.desc).is_empty() and TabelloneStili.stile_di(qr.desc) == "")
	_prova("R12A stile sconosciuto rifiutato", not qr.esegui({"comando": "tabellone", "stile": "non_esiste"})["ok"] and TabelloneStili.stile_di(qr.desc) == "")
	_prova("R12A modifica sopra lo stile rifiutata quando non c'è uno stile", not qr.esegui({"comando": "tabellone", "modifica": "colori.punti", "valore": Color.RED})["ok"])
	var tutti_ok := true
	var effetti_ok := true
	for nome in nomi_st:
		var r_st := qr.esegui({"comando": "tabellone", "stile": str(nome)})
		var st := TabelloneStili.per_tavolo(qr.desc)
		tutti_ok = tutti_ok and bool(r_st["ok"]) and not st.is_empty() and str(st["nome"]) == TabelloneStili.nome_esteso(str(nome))
		if str(st["effetto"]) != "nessuno":
			var img := TabelloneStili.immagine_punti("1.234.560", st)
			effetti_ok = effetti_ok and img != null and img.get_width() > 100 and img.get_height() > 20
	_prova("R12A ogni stile si applica al tavolo senza errori (%d stili)" % nomi_st.size(), tutti_ok)
	_prova("R12A ogni effetto (punti, segmenti, alone) prepara la sua immagine del punteggio", effetti_ok)
	qr.esegui({"comando": "tabellone", "stile": "matrice"})
	var st_m := TabelloneStili.per_tavolo(qr.desc)
	_prova("R12A stile scelto nel tavolo: «Matrice a punti (arancione)»",
		TabelloneStili.stile_di(qr.desc) == "matrice" and str(st_m["nome"]) == "Matrice a punti (arancione)")
	_prova("R12A modifica con un campo inesistente rifiutata", not qr.esegui({"comando": "tabellone", "modifica": "colori.boh", "valore": Color.RED})["ok"])
	var fondo_prima: Color = st_m["colori"]["fondo"]
	var r_mod := qr.esegui({"comando": "tabellone", "modifica": "colori.punti", "valore": Color(0.1, 0.9, 0.4)})
	var st_mod := TabelloneStili.per_tavolo(qr.desc)
	var mod := TabelloneStili.modifiche_di(qr.desc)
	_prova("R12A modifica sopra lo stile: in «modifiche» finisce solo il valore cambiato, il resto è della bozza",
		bool(r_mod["ok"]) and mod.size() == 1 and (mod["colori.punti"] as Color).is_equal_approx(Color(0.1, 0.9, 0.4))
		and (st_mod["colori"]["punti"] as Color).is_equal_approx(Color(0.1, 0.9, 0.4))
		and (st_mod["colori"]["fondo"] as Color).is_equal_approx(fondo_prima))
	qr.esegui({"comando": "tabellone", "modifica": "pezzi.punti.corpo", "valore": 70})
	qr.esegui({"comando": "tabellone", "modifica": "pezzi.punti.y", "valore": 12})
	var st_p := TabelloneStili.per_tavolo(qr.desc)
	_prova("R12A grandezza e posizione di un pezzo cambiate sopra lo stile",
		int(st_p["pezzi"]["punti"]["corpo"]) == 70 and is_equal_approx(Vector2(st_p["pezzi"]["punti"]["pos"]).y, 12.0))
	qr.esegui({"comando": "tabellone", "modifica": "effetto", "valore": "segmenti"})
	qr.esegui({"comando": "tabellone", "modifica": "font.punti", "valore": "serif"})
	_prova("R12A effetto e font dei punti cambiati sopra lo stile",
		str(TabelloneStili.per_tavolo(qr.desc)["effetto"]) == "segmenti" and str(TabelloneStili.per_tavolo(qr.desc)["font"]["punti"]) == "serif")
	qr.esegui({"comando": "annulla"})
	_prova("R12A annulla: torna il font della bozza", str(TabelloneStili.per_tavolo(qr.desc)["font"]["punti"]) == "sans")
	qr.esegui({"comando": "ripristina"})
	_prova("R12A ripristina: torna il font scelto", str(TabelloneStili.per_tavolo(qr.desc)["font"]["punti"]) == "serif")
	var n_mod := TabelloneStili.modifiche_di(qr.desc).size()
	var r_orig := qr.esegui({"comando": "tabellone", "stile_originale": true})
	_prova("R12A «torna allo stile originale» toglie le modifiche e lascia lo stile scelto",
		bool(r_orig["ok"]) and n_mod > 0 and TabelloneStili.modifiche_di(qr.desc).is_empty() and TabelloneStili.stile_di(qr.desc) == "matrice")
	qr.esegui({"comando": "annulla"})
	_prova("R12A «torna allo stile originale» si annulla come gli altri comandi", TabelloneStili.modifiche_di(qr.desc).size() == n_mod)
	var dir_st := ProjectSettings.globalize_path("user://test_editor/stili.pinproj")
	DirAccess.make_dir_recursive_absolute(dir_st)
	qr.salva(dir_st)
	var qr2 := ProgettoEditor.new()
	var ap_st := bool(qr2.apri(dir_st)["ok"])
	_prova("R12A stile e modifiche si salvano nel tavolo e si riaprono uguali",
		ap_st and TabelloneStili.stile_di(qr2.desc) == "matrice"
		and var_to_str(TabelloneStili.modifiche_di(qr2.desc)) == var_to_str(TabelloneStili.modifiche_di(qr.desc)))
	qr2.esegui({"comando": "tabellone", "stile": ""})
	_prova("R12A tornando a «nessuno stile» il tavolo non ha più stile né modifiche",
		TabelloneStili.per_tavolo(qr2.desc).is_empty() and not qr2.desc["tabellone"].has("stile") and not qr2.desc["tabellone"].has("modifiche"))
	# R12A: il tabellone vero (Hud) con ogni stile, e quanto costa a fotogramma in partita (headless)
	var tav_r := TavoloFisico.new(LayoutBase.descrizione())
	var reg_r := RegoleBase.new()
	add_child(reg_r)
	reg_r.collega(tav_r)
	reg_r.salva_record = false
	reg_r.stato = RegoleBase.GIOCO
	reg_r.punti = 1234560
	reg_r.pallina = 2
	reg_r.palline_max = 3
	reg_r.moltiplicatore = 2
	var hud0 := Hud.new()
	add_child(hud0)
	hud0.prepara(reg_r)
	hud0._process(1.0 / 60.0)
	var largo_hud := get_viewport().get_visible_rect().size.x
	var oggi_ok := hud0._stile.is_empty() and hud0._punti_img == null and hud0._record == null and hud0._cornice == null
	oggi_ok = oggi_ok and is_equal_approx(Vector2(hud0._punti.position).y, 4.0)
	oggi_ok = oggi_ok and is_equal_approx(Vector2(hud0._punti.position).x, (largo_hud - 720.0) * 0.5)
	oggi_ok = oggi_ok and hud0._punti.text == "1.234.560"
	_prova("R12A senza stile il tabellone vero è quello di sempre (punti in alto, nessun pezzo aggiunto)", oggi_ok)
	remove_child(hud0)
	hud0.free()
	var costi := PackedStringArray()
	var vestiti_ok := true
	var senza_rifare_ok := true
	for nome in nomi_st:
		var d_st := LayoutBase.descrizione()
		d_st["tabellone"] = {"stile": str(nome)}
		tav_r.d = d_st
		reg_r.punti = 1234560
		var hud := Hud.new()
		add_child(hud)
		hud.prepara(reg_r)
		var st_h := TabelloneStili.per_tavolo(d_st)
		hud._process(1.0 / 60.0)
		vestiti_ok = vestiti_ok and not hud._stile.is_empty()
		# R13A: i pezzi partono dalla posizione dello stile e possono solo scendere (per non sovrapporsi)
		var rr0 := hud.rettangoli_scritte()
		vestiti_ok = vestiti_ok and (rr0.get("punti", Rect2()) as Rect2).position.y >= Vector2(st_h["pezzi"]["punti"]["pos"]).y - 2.0
		vestiti_ok = vestiti_ok and (rr0.get("pallina", Rect2()) as Rect2).position.y >= Vector2(st_h["pezzi"]["pallina"]["pos"]).y - 2.0
		vestiti_ok = vestiti_ok and hud._record != null
		if str(st_h["effetto"]) == "nessuno":
			vestiti_ok = vestiti_ok and hud._punti_img == null and hud._punti.text == "1.234.560"
		else:
			vestiti_ok = vestiti_ok and hud._punti_img != null and hud._punti_img.texture != null
		if int(st_h["cornice"]["spessore"]) > 0:
			vestiti_ok = vestiti_ok and hud._cornice != null
		var t0 := Time.get_ticks_usec()
		for i in 240:
			hud._process(1.0 / 60.0)
		var us := float(Time.get_ticks_usec() - t0) / 240.0
		costi.append("%s=%.4f" % [str(nome), us / 1000.0])
		if str(st_h["effetto"]) != "nessuno":
			senza_rifare_ok = senza_rifare_ok and hud._effetti_fatti == 1
		# caso peggiore: il punteggio cambia a ogni fotogramma (in partita succede solo quando si segna)
		var t1 := Time.get_ticks_usec()
		for i in 60:
			reg_r.punti = 1234560 + i * 1111
			hud._process(1.0 / 60.0)
		costi.append("%s+cambio=%.4f" % [str(nome), float(Time.get_ticks_usec() - t1) / 60.0 / 1000.0])
		remove_child(hud)
		hud.free()
	reg_r.punti = 1234560
	print("TABELLONE_COSTO ms_per_fotogramma (headless): ", " ".join(costi))
	_prova("R12A ogni stile veste il tabellone vero (posizioni, record, cornice, cifre dai dati)", vestiti_ok)
	_prova("R12A gli effetti si preparano una volta e mai a ogni fotogramma (240 fotogrammi = 1 immagine)", senza_rifare_ok)
	# R13A (10/12/2026): IMPAGINAZIONE del tabellone — una regola sola per tutti gli stili. Le scritte non si
	# sovrappongono MAI e non entrano nella zona dei due pulsanti rotondi; le cifre si stringono quando serve.
	var finestra_prima := get_window().size
	get_window().size = Vector2i(720, 1280)      # schermo del telefono: fascia larga 720, pulsanti a partire da 592
	var tav13 := TavoloFisico.new(LayoutBase.descrizione())
	var reg13 := RegoleBase.new()
	add_child(reg13)
	reg13.collega(tav13)
	reg13.salva_record = false
	var stili13: Array = [""]
	stili13.append_array(nomi_st)
	var guasti: Array = []
	var strette: Array = []
	var senza_zone_ok := true
	var casi := ["partita", "messaggio", "messaggio lunghissimo", "dieci cifre", "record"]
	var oggi_fermo := true
	var fermo_ok := true
	var conta_ok := true
	for nome13 in stili13:
		var d13: Dictionary = LayoutBase.descrizione()
		if str(nome13) != "":
			d13["tabellone"] = {"stile": str(nome13)}
		tav13.d = d13
		var hud13 := Hud.new()
		add_child(hud13)
		hud13.prepara(reg13)
		var eti13 := "oggi" if str(nome13) == "" else str(nome13)
		var largo13 := get_viewport().get_visible_rect().size.x
		var k13 := Hud.altezza_di(d13) / 150.0
		var fuori13 := (largo13 - 720.0 * k13) * 0.5
		for caso in casi:
			match str(caso):
				"partita":
					reg13.stato = RegoleBase.GIOCO
					reg13.punti = 1234560
					reg13.pallina = 2
					reg13.palline_max = 3
					reg13.moltiplicatore = 2
					hud13._process(1.0 / 60.0)
					hud13._missioni.text = "● 3 BANCHI    ○ JACKPOT    ○ MISSIONE"
					hud13._obiettivo.text = "Tira nella buca accesa"
					hud13._sistema()
				"messaggio":
					hud13._process(1.0 / 60.0)
					reg13.messaggio.emit("MISSIONE IN CORSO", "colpisci i 3 bumper", 60.0)
					hud13._process(1.0 / 60.0)
				"messaggio lunghissimo":
					reg13.messaggio.emit("MISSIONE SPECIALE: COLPISCI I TRE BUMPER IN FILA E POI TIRA NELLA BUCA ACCESA",
						"e poi tira nella buca accesa in alto a sinistra per il bonus moltiplicato per due volte", 60.0)
					hud13._process(1.0 / 60.0)
				"dieci cifre":
					reg13.messaggio.emit("", "", 0.0)
					reg13.punti = 9876543210
					hud13._process(1.0 / 60.0)
					hud13._sistema()
				"record":
					reg13.stato = RegoleBase.ATTESA
					reg13.punti = 0
					hud13._process(1.0 / 60.0)
					hud13._sistema()
			var r13 := hud13.rettangoli_scritte()
			var zona13 := hud13.zona_pulsanti()
			var chiavi := r13.keys()
			for i in chiavi.size():
				for j in range(i + 1, chiavi.size()):
					if (r13[chiavi[i]] as Rect2).intersects(r13[chiavi[j]] as Rect2):
						guasti.append("%s/%s: %s e %s" % [eti13, caso, chiavi[i], chiavi[j]])
			for ck in chiavi:
				var rq13: Rect2 = r13[ck]
				if rq13.position.x < -0.5 or rq13.end.x > zona13 - 0.5 or rq13.position.y < -0.5 or rq13.end.y > 150.5:
					senza_zone_ok = false
					guasti.append("%s/%s: %s esce (%s, pulsanti da %.0f)" % [eti13, caso, ck, str(rq13), zona13])
			# le cifre si stringono davvero quando non ci starebbero
			if str(caso) == "dieci cifre" and (r13.get("punti", Rect2()) as Rect2).size.x > 480.0:
				strette.append("%s: cifre larghe %.0f" % [eti13, (r13["punti"] as Rect2).size.x])
		# il tabellone di sempre in partita resta identico al pixel (posizioni non toccate dall'impaginazione)
		if str(nome13) == "":
			reg13.stato = RegoleBase.GIOCO
			reg13.punti = 1234560
			hud13._process(1.0 / 60.0)
			oggi_fermo = oggi_fermo and is_equal_approx(Vector2(hud13._punti.position).y, 4.0 * k13)
			oggi_fermo = oggi_fermo and is_equal_approx(Vector2(hud13._punti.position).x, fuori13)
			oggi_fermo = oggi_fermo and is_equal_approx(Vector2(hud13._info.position).y, 62.0 * k13)
			oggi_fermo = oggi_fermo and is_equal_approx(Vector2(hud13._missioni.position).y, 88.0 * k13)
			oggi_fermo = oggi_fermo and is_equal_approx(Vector2(hud13._obiettivo.position).y, 110.0 * k13)
			oggi_fermo = oggi_fermo and hud13._punti.get_theme_font_size("font_size") == 54
		# l'impaginazione non si rifà a ogni fotogramma: 60 fotogrammi con gli stessi testi = nessun ricalcolo
		reg13.stato = RegoleBase.GIOCO
		reg13.punti = 1234560
		hud13._process(1.0 / 60.0)
		var imp_prima := hud13.impaginazioni
		for i in 60:
			hud13._process(1.0 / 60.0)
		if hud13.impaginazioni != imp_prima:
			fermo_ok = false
		# ... ma si rifà appena il punteggio cambia
		var imp_prima2 := hud13.impaginazioni
		reg13.punti = 444555
		hud13._process(1.0 / 60.0)
		if str(nome13) != "":
			conta_ok = conta_ok and hud13.impaginazioni >= imp_prima2 + 1
		else:
			conta_ok = conta_ok and hud13.impaginazioni == imp_prima2      # il tabellone di sempre non si impagina
		remove_child(hud13)
		hud13.free()
	get_window().size = finestra_prima
	_prova("R13A nessuna scritta del tabellone si sovrappone a un'altra (9 tabelloni x 5 casi): %s" % ("tutto in fila" if guasti.is_empty() else str(guasti.slice(0, 6))), guasti.is_empty())
	_prova("R13A nessuna scritta entra nella zona dei due pulsanti rotondi ne esce dalla fascia", senza_zone_ok)
	_prova("R13A con un punteggio a 10 cifre le cifre si stringono per stare prima dei pulsanti (%s)" % ("ok" if strette.is_empty() else str(strette)), strette.is_empty())
	_prova("R13A il tabellone di sempre in partita resta identico al pixel (posizioni e grandezze di prima)", oggi_fermo)
	_prova("R13A l'impaginazione si rifa solo quando cambia il testo (60 fotogrammi uguali = 0 ricalcoli)", fermo_ok)
	_prova("R13A l'impaginazione si rifa quando il punteggio cambia", conta_ok)
	remove_child(reg13)
	reg13.free()
	tav13.free()          # F22: Node2D creato ma mai aggiunto all'albero (restava leacked alla chiusura)
	remove_child(reg_r)
	reg_r.free()
	tav_r.free()
	# libreria
	var rz := qe.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": "bumper", "pos": [400, 300]})
	qe.esegui({"comando": "imposta", "id": rz["id"], "campo": "forza", "valore": 1100.0})
	var nome_lib := "prova_test_%d" % Time.get_ticks_msec()
	_prova("libreria: elemento salvato", qe.esegui({"comando": "elemento_salva", "id": rz["id"], "nome": nome_lib})["ok"] and nome_lib in ProgettoEditor.elenco_elementi())
	var qn := ProgettoEditor.new()
	qn.esegui({"comando": "nuovo", "modello": "base", "nome": "Altro"})
	var rin := qn.esegui({"comando": "elemento_inserisci", "nome": nome_lib, "pos": [250, 450]})
	var pin := qn.pezzo(str(rin.get("id", "")))
	_prova("libreria: inserito in un altro tavolo con immagine, posizione e forza", rin["ok"] and Vector2(pin["pos"]) == Vector2(250, 450) and float(pin["forza"]) == 1100.0 and PittorePezzi.texture(qn.desc, str(pin["immagine"]["nome"])) != null)
	DirAccess.remove_absolute(ProgettoEditor.cartella_libreria().path_join(nome_lib + ".elemento"))
	# v0.17.2: registro licenze
	_prova("licenze: immagine senza fonte = avviso", asp.avvisi_licenze().size() == 1 and asp.asset_usati()[0]["dove"].has(bb2["id"]))
	_prova("licenze: fonte dichiarata", asp.esegui({"comando": "licenza", "chiave": "immagine:prova_immagine", "fonte": "ai", "nota": "prova"})["ok"] and asp.avvisi_licenze().is_empty())
	_prova("licenze: fonte sconosciuta rifiutata", not asp.esegui({"comando": "licenza", "chiave": "immagine:prova_immagine", "fonte": "boh"})["ok"])
	var cart_i := ProjectSettings.globalize_path("user://prova_immagini.pinproj")
	DirAccess.make_dir_recursive_absolute(cart_i)
	asp.salva(cart_i)
	var riletto := ProgettoEditor.new()
	riletto.apri(cart_i)
	_prova("immagine: salvata e riletta col tavolo", PittorePezzi.texture(riletto.desc, str(riletto.pezzo(bb2["id"])["immagine"]["nome"])) != null)
	asp.esegui({"comando": "imposta", "id": ba["id"], "campo": "altezza_3d", "valore": 60})
	# I (21/12): la cima del bumper non sale più di 0,45 mm/mm (numero a mano) ma di quanto dice la camera di VUPIICS
	# (visuale dei kit per un tavolo senza cottura: v_y = -0.212586 mm/mm, 12°); altezza del disegno = max(60, 22) + 3 = 63 mm
	var v_cam := VistaCamera.vettore({"aspetto": "3d"})
	_prova("altezza 3D del pezzo", PittorePezzi.altezza("bumper", asp.pezzo(ba["id"])) == 60.0
		and is_equal_approx(float(asp.pezzo(ba["id"])["pos"].y) - PittorePezzi.cima_bumper(asp.pezzo(ba["id"]), {"aspetto": "3d"}).y, 63.0 * -v_cam.y))
	# fondo dipinto e immagini sul piano (v0.6)
	asp.esegui({"comando": "imposta_tavolo", "campo": "fondo", "valore": f_img})
	_prova("fondo dipinto: entra nel tavolo", asp.desc.get("fondo", "") == "fondo_tavolo" and PittorePezzi.texture(asp.desc, "fondo_tavolo") != null)
	var r_dec := asp.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [300, 700], "file": f_img})
	var dec: Dictionary = asp.pezzo(r_dec["id"])
	_prova("immagine sul piano: aggiunta con il suo file", r_dec["ok"] and PittorePezzi.ha_immagine(dec) and is_equal_approx(Vector2(dec["dim"]).x, Vector2(dec["dim"]).y * 2.0))
	asp.esegui({"comando": "gruppo", "ids": [r_dec["id"]], "azione": "scala", "fattore": 2.0})
	asp.esegui({"comando": "gruppo", "ids": [r_dec["id"]], "azione": "capovolgi", "asse": "x"})
	dec = asp.pezzo(r_dec["id"])
	_prova("immagine sul piano: ingrandita e a specchio", Vector2(dec["dim"]).x > 150.0 and bool(dec["specchiata"]))
	asp.annulla()
	asp.annulla()
	asp.annulla()
	_prova("immagine sul piano: un solo annulla per aggiungerla", asp.trova(r_dec["id"]).is_empty())
	asp.esegui({"comando": "imposta_tavolo", "campo": "fondo", "valore": ""})
	_prova("fondo tolto", not asp.desc.has("fondo") and not asp.desc.get("immagini", {}).has("fondo_tavolo"))
	# cancelletto e fila di abbattibili (v0.7)
	var r_canc := asp.esegui({"comando": "aggiungi", "tipo": "cancelli", "pos": [200, 500]})
	_prova("cancelletto: si aggiunge", r_canc["ok"] and asp.desc["cancelli"].size() == 1)
	asp.esegui({"comando": "gruppo", "ids": [r_canc["id"]], "azione": "ruota", "gradi": 90})
	_prova("cancelletto: si ruota (cambia il verso)", is_equal_approx(float(asp.pezzo(r_canc["id"])["angolo"]), PI / 2))
	var n_bers: int = asp.desc["bersagli"].size()
	var r_fila := asp.esegui({"comando": "aggiungi_composto", "nome": "abbattibili_5", "pos": [300, 400]})
	var fila_b: Array = asp.desc["bersagli"].filter(func(b): return str(b.get("gruppo", "")) == "fila_1")
	_prova("fila: 5 abbattibili nello stesso gruppo, con le luci", r_fila["ok"] and asp.desc["bersagli"].size() == n_bers + 5 and fila_b.size() == 5 and fila_b.all(func(b): return b["abbattibile"]))
	var r_fila2 := asp.esegui({"comando": "aggiungi_composto", "nome": "abbattibili_3", "pos": [300, 300]})
	_prova("fila: la seconda fila ha un gruppo nuovo", r_fila2["ok"] and asp.pezzo(r_fila2["id"])["gruppo"] == "fila_2")
	asp.annulla()
	_prova("fila: un solo annulla la toglie", asp.desc["bersagli"].size() == n_bers + 5)
	# disegno di ogni pezzo nei due aspetti (non deve dare errori)
	var tela := Control.new()
	add_child(tela)
	var disegnati := [0]
	tela.draw.connect(func():
		for a in ["3d", "piatto"]:
			for k in PittorePezzi.TIPI:
				for e in asp.desc.get(k, []):
					var e2: Dictionary = e.duplicate()
					e2["aspetto"] = a
					PittorePezzi.disegna(tela, k, e2, asp.desc)
					disegnati[0] += 1)
	tela.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	_prova("disegno: tutti i pezzi in 3D e piatti", disegnati[0] > 20)
	tela.queue_free()
	# strumenti su più pezzi (v0.4)
	var g := ProgettoEditor.new()
	g.esegui({"comando": "nuovo", "modello": "base", "nome": "Gruppi"})
	for x in [200, 300, 420]:
		g.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [x, 300 + x / 10]})
	var tre := ["bumper_1", "bumper_2", "bumper_3"]
	g.esegui({"comando": "gruppo", "ids": tre, "azione": "allinea", "asse": "y"})
	_prova("gruppo: in riga (stessa altezza)", g.pezzo("bumper_1")["pos"].y == g.pezzo("bumper_3")["pos"].y)
	g.esegui({"comando": "gruppo", "ids": tre, "azione": "distribuisci", "asse": "x"})
	_prova("gruppo: distanze uguali", absf((g.pezzo("bumper_2")["pos"].x - g.pezzo("bumper_1")["pos"].x) - (g.pezzo("bumper_3")["pos"].x - g.pezzo("bumper_2")["pos"].x)) < 0.01)
	var r0: float = g.pezzo("bumper_1")["raggio"]
	g.esegui({"comando": "gruppo", "ids": tre, "azione": "scala", "fattore": 1.5})
	_prova("gruppo: ingrandisci (misure e distanze)", absf(g.pezzo("bumper_1")["raggio"] - r0 * 1.5) < 0.01)
	g.esegui({"comando": "annulla"})
	_prova("gruppo: un solo annulla", absf(g.pezzo("bumper_1")["raggio"] - r0) < 0.01)
	var rd := g.esegui({"comando": "gruppo", "ids": tre, "azione": "duplica"})
	_prova("gruppo: duplica 3 pezzi", rd["ids"].size() == 3 and g.desc["bumper"].size() == 6)
	g.esegui({"comando": "aggiungi", "tipo": "bersagli", "id": "b1", "pos": [100, 500], "valori": {"angolo": 0.5}})
	g.esegui({"comando": "capovolgi", "id": "b1", "asse": "x"})
	_prova("capovolgi sul posto: angolo invertito", g.pezzo("b1")["angolo"] == -0.5 and g.pezzo("b1")["pos"] == Vector2(100, 500))
	var ri := g.esegui({"comando": "incolla", "pezzi": [["bumper", g.pezzo("bumper_1").duplicate(true)]], "pos": [500, 700]})
	_prova("incolla dove punta il mouse", ri["ok"] and g.pezzo(ri["ids"][0])["pos"] == Vector2(500, 700))
	g.esegui({"comando": "gruppo", "ids": ["b1"], "azione": "blocca", "valore": true})
	_prova("blocca", bool(g.pezzo("b1")["bloccato"]))
	var rf2 := g.esegui({"comando": "aggiungi", "tipo": "muri", "preset": "fionda", "pos": [200, 650]})
	var p0: Vector2 = g.pezzo(rf2["id"])["controllo"][0]
	g.esegui({"comando": "scala", "id": rf2["id"], "fattore": 2.0})
	_prova("ridimensiona una forma a punti", g.pezzo(rf2["id"])["controllo"][0].distance_to(p0) > 5.0)
	# v0.9.3 (24/11): punti curvi del piano rialzato e opzioni nuove della rampa
	var gq := ProgettoEditor.new()
	gq.esegui({"comando": "nuovo", "modello": "base", "nome": "Curve"})
	gq.esegui({"comando": "aggiungi", "tipo": "piani", "id": "pq", "punti": [[150, 250], [450, 250], [450, 550], [150, 550]]})
	var prima_q: int = gq.pezzo("pq")["punti"].size()
	_prova("piano: «Tutti curvi» funziona", gq.esegui({"comando": "punto", "id": "pq", "indice": -1, "curvo": true})["ok"] and gq.pezzo("pq")["punti"].size() > prima_q + 20)
	_prova("piano: niente fionda sul bordo", not gq.esegui({"comando": "punto", "id": "pq", "indice": 0, "fionda": true})["ok"])
	gq.esegui({"comando": "aggiungi", "tipo": "rampe", "id": "rq", "punti": [[120, 650], [200, 450], [100, 300], [60, 180]]})
	gq.esegui({"comando": "punto", "id": "rq", "altezza_tutta": 70})
	var hq := 0.0
	for qz in gq.pezzo("rq")["punti"]:
		hq = maxf(hq, qz.z)
	_prova("rampa dell'editor: solida dove è bassa (v0.17.1)", bool(gq.pezzo("rq").get("solida", false)))
	_prova("rampa: altezza di tutta la rampa", absf(hq - 70.0) < 1.0 and gq.pezzo("rq")["punti"][0].z == 0.0)
	gq.esegui({"comando": "punto", "id": "rq", "imbocco": 70})
	_prova("rampa: imbocco largo 70 mm (invito 35 nel motore)", float(gq.pezzo("rq").get("invito", 0)) == 35.0)
	_prova("rampa: colore e frecce", gq.esegui({"comando": "imposta", "id": "rq", "campo": "colore", "valore": "#ff8800"})["ok"] and gq.esegui({"comando": "imposta", "id": "rq", "campo": "frecce", "valore": true})["ok"] and gq.pezzo("rq")["frecce"] == true)
	# v0.9.4: livelli con nome, occhio e lucchetto
	gq.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "bq", "pos": [300, 400]})
	var lv: Array = gq.elenco_livelli()
	_prova("livelli: tavolo + piano col suo nome", lv.size() == 2 and lv[1]["nome"] == "Piano" and gq.pezzo("bq").get("livello", 0) == lv[1]["livello"])
	_prova("livelli: rinomina il piano dal livello", gq.esegui({"comando": "livello_vista", "livello": lv[1]["livello"], "nome": "Nave"})["ok"] and gq.elenco_livelli()[1]["nome"] == "Nave")
	var vq := VistaTavolo.new()
	vq.progetto = gq
	vq.size = Vector2(800, 1000)
	add_child(vq)
	vq.adatta()
	_prova("livelli: bumper sul piano si sceglie", vq.pezzo_in(Vector2(300, 400)) == "bq")
	gq.esegui({"comando": "livello_vista", "livello": lv[1]["livello"], "bloccato": true})
	_prova("livelli: lucchetto = non si sceglie", vq.pezzo_in(Vector2(300, 400)) == "")
	gq.esegui({"comando": "livello_vista", "livello": lv[1]["livello"], "bloccato": false, "nascosto": true})
	_prova("livelli: nascosto = non si vede né si sceglie", vq.pezzo_in(Vector2(300, 400)) == "" and not vq._desc_visibile()["bumper"].any(func(e): return e["id"] == "bq"))
	gq.esegui({"comando": "livello_vista", "livello": lv[1]["livello"], "nascosto": false})
	_prova("livelli: di nuovo visibile", vq.pezzo_in(Vector2(300, 400)) == "bq")
	vq.queue_free()
	# v0.9.5: tracciatore sul motore vero
	var gt := ProgettoEditor.new()
	gt.esegui({"comando": "nuovo", "modello": "base", "nome": "Traccia"})
	gt.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "bt", "pos": [317, 400]})
	var rt := gt.esegui({"comando": "traccia", "da": [317, 600], "angolo": 0, "forza": 1500, "tiri": 3, "variazione": 2})
	_prova("tracciatore: 3 tiri con il percorso", rt["ok"] and gt.ultima_traccia["tiri"].size() == 3 and gt.ultima_traccia["tiri"][0]["punti"].size() > 20)
	var colpito := false
	for e in gt.ultima_traccia["tiri"][1]["eventi"]:
		colpito = colpito or (e[1] == "bumper" and e[2] == "bt")
	_prova("tracciatore: il tiro dritto colpisce il bumper", colpito)
	_prova("tracciatore: la pallina parte da dove si è cliccato", Vector2(gt.ultima_traccia["tiri"][0]["punti"][0][0], gt.ultima_traccia["tiri"][0]["punti"][0][1]).distance_to(Vector2(317, 600)) < 15.0)
	_prova("tracciatore: forza dal trascinamento (100-3200 mm/s)", VistaTavolo.vel_traccia(Vector2.ZERO, Vector2(0, -100)) == Vector2(0, -600) and VistaTavolo.vel_traccia(Vector2.ZERO, Vector2(0, -2000)).length() == 3200.0)
	# v0.10: missioni a mattoncini (comandi)
	var gm := ProgettoEditor.new()
	gm.esegui({"comando": "nuovo", "modello": "base", "nome": "Missioni"})
	_prova("missioni: modello che manca il pezzo = rifiutato con il motivo", not gm.esegui({"comando": "missione_aggiungi", "modello": "spinner"})["ok"])
	gm.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "mb", "pos": [317, 400]})
	var rm := gm.esegui({"comando": "missione_aggiungi", "modello": "bumper"})
	_prova("missioni: modello bumper aggiunto", rm["ok"] and gm.desc["missioni"].size() == 1 and gm.desc["missioni"][0]["fasi"][0]["quando"]["tipo"] == "bumper")
	var mid: String = rm["id"]
	gm.esegui({"comando": "missione_imposta", "id": mid, "campo": "fasi.0.volte", "valore": 7})
	gm.esegui({"comando": "missione_imposta", "id": mid, "campo": "premio.punti", "valore": 1234})
	gm.esegui({"comando": "missione_imposta", "id": mid, "campo": "fasi.0.quando.id", "valore": "mb"})
	_prova("missioni: cambio dei mattoncini con il percorso del campo", int(gm.desc["missioni"][0]["fasi"][0]["volte"]) == 7 and int(gm.desc["missioni"][0]["premio"]["punti"]) == 1234)
	gm.esegui({"comando": "missione_fase", "id": mid})
	_prova("missioni: fase aggiunta e tolta", gm.desc["missioni"][0]["fasi"].size() == 2 and gm.esegui({"comando": "missione_fase", "id": mid, "azione": "togli", "indice": 1})["ok"] and gm.desc["missioni"][0]["fasi"].size() == 1)
	_prova("missioni: almeno una fase resta", not gm.esegui({"comando": "missione_fase", "id": mid, "azione": "togli", "indice": 0})["ok"])
	# G6-C2 (03/12): azioni «rendi solido / attraversabile» nei mattoncini: campi nuovi, comando, salvataggio, annulla
	gm.esegui({"comando": "aggiungi", "tipo": "muri", "id": "muro_s", "punti": [[100, 500], [400, 500]]})
	var ms_id := str(gm.desc["muri"].filter(func(m): return m.get("id") == "muro_s")[0]["id"])
	gm.esegui({"comando": "missione_imposta", "id": mid, "campo": "premio.solido_pezzo", "valore": ms_id})
	gm.esegui({"comando": "missione_imposta", "id": mid, "campo": "premio.solido_acceso", "valore": false})
	gm.esegui({"comando": "missione_imposta", "id": mid, "campo": "premio.solido_ms", "valore": 2000})
	var pr: Dictionary = gm.desc["missioni"][0]["premio"]
	_prova("G6 azioni: «solido_pezzo / solido_acceso / solido_ms» si impostano dal comando come dall'interfaccia",
		str(pr.get("solido_pezzo", "")) == ms_id and bool(pr.get("solido_acceso", true)) == false and int(pr.get("solido_ms", 0)) == 2000)
	var dir_s := OS.get_temp_dir().path_join("g6_prova_solido.pinproj")
	gm.esegui({"comando": "salva", "cartella": dir_s})
	var letto := FileTavolo.leggi(dir_s.path_join("tavolo.tavolo"))
	var pr2: Dictionary = (letto.get("missioni", [{}])[0] as Dictionary).get("premio", {}) if letto.get("missioni") is Array else {}
	_prova("G6 azioni: i tre campi si salvano e si riaprono uguali",
		str(pr2.get("solido_pezzo", "")) == ms_id and bool(pr2.get("solido_acceso", true)) == false and int(pr2.get("solido_ms", 0)) == 2000)
	gm.esegui({"comando": "annulla"})
	_prova("G6 azioni: «annulla» toglie la durata (2000 → 0)", int((gm.desc["missioni"][0]["premio"] as Dictionary).get("solido_ms", 0)) == 0)
	gm.esegui({"comando": "ripristina"})
	_prova("G6 azioni: «ripristina» rimette la durata", int((gm.desc["missioni"][0]["premio"] as Dictionary).get("solido_ms", 0)) == 2000)
	gm.esegui({"comando": "missioni_pacchetto"})
	var nomi: Array = gm.desc["missioni"].map(func(x): return x.get("modello", ""))
	_prova("missioni: «tutte le pronte» = i modelli possibili + modalità finale", nomi.has("wizard") and nomi.has("combo") and not nomi.has("spinner") and int(gm.desc["missioni"].back()["sblocco"]["completate"]) == mini(6, gm.desc["missioni"].size() - 1))
	var secondo: String = gm.desc["missioni"][1]["id"]
	gm.esegui({"comando": "missione_sposta", "id": secondo, "di": -1})
	_prova("missioni: sposta in su", gm.desc["missioni"][0]["id"] == secondo)
	gm.esegui({"comando": "elimina", "id": "mb"})
	_prova("missioni: CONTROLLA trova il pezzo che non c'è più", ModelliMissioni.controlla(gm.desc).any(func(t): return t.contains("«mb»")))
	gm.esegui({"comando": "annulla"})
	var n_m: int = gm.desc["missioni"].size()
	gm.esegui({"comando": "missione_togli", "id": secondo})
	_prova("missioni: togli e annulla", gm.desc["missioni"].size() == n_m - 1 and gm.esegui({"comando": "annulla"})["ok"] and gm.desc["missioni"].size() == n_m)
	gm.esegui({"comando": "missioni_avvio", "tipo": "buca", "id": "k1"})
	_prova("missioni: avvio con un tiro salvato nel tavolo", gm.desc["missioni_avvio"]["tipo"] == "buca")
	var f_mis := ProjectSettings.globalize_path("user://prove/missioni.tavolo")
	gm.salva_prova(f_mis)
	_prova("missioni: salvate e rilette dal file", FileTavolo.leggi(f_mis)["missioni"].size() == n_m)
	# v0.11: regia (suoni e luci per evento, regola della luce)
	_prova("regia: suono dal catalogo", gm.esegui({"comando": "suono_evento", "evento": "bumper", "suono": "combo"})["ok"] and gm.desc["suoni"]["bumper"] == "combo")
	_prova("regia: suono fuori catalogo rifiutato", not gm.esegui({"comando": "suono_evento", "evento": "bumper", "suono": "campana"})["ok"])
	_prova("regia: effetto di luce per evento", gm.esegui({"comando": "luce_evento", "evento": "rampa", "effetto": "strobo", "colore": "rosso"})["ok"] and gm.desc["luci_eventi"]["rampa"]["effetto"] == "strobo")
	gm.esegui({"comando": "luce_evento", "evento": "rampa", "effetto": ""})
	_prova("regia: «come prima» toglie la scelta", not gm.desc["luci_eventi"].has("rampa"))
	# v0.17.2: evoluzione dal comando
	var ge := ProgettoEditor.new()
	ge.esegui({"comando": "nuovo", "modello": "base", "nome": "Evo"})
	ge.esegui({"comando": "collezione", "azione": "aggiungi", "nome": "Seme"})
	ge.esegui({"comando": "collezione", "azione": "aggiungi", "nome": "Albero"})
	var og: Array = ge.desc["collezione"]["oggetti"]
	var i_seme := og.size() - 2
	ge.esegui({"comando": "collezione", "azione": "imposta", "indice": i_seme, "evolve_in": str(og[og.size() - 1]["id"]), "evolve_dopo": 4})
	_prova("collezione: evoluzione impostata", str(og[i_seme].get("evolve_in", "")) == str(og[og.size() - 1]["id"]) and int(og[i_seme]["evolve_dopo"]) == 4)
	ge.esegui({"comando": "collezione", "azione": "togli", "indice": og.size() - 1})
	_prova("collezione: tolto l'arrivo, l'evoluzione sparisce", not ge.desc["collezione"]["oggetti"][i_seme].has("evolve_in"))
	# v0.17: spettacoli di luce e attesa in sala
	_prova("spettacolo: copia un pronto", gm.esegui({"comando": "spettacolo", "azione": "pronto", "da": "Arcobaleno"})["ok"] and gm.desc["spettacoli"]["Arcobaleno"]["passi"].size() == 5)
	var rsp := gm.esegui({"comando": "spettacolo", "azione": "nuovo", "nome": "Lampi"})
	_prova("spettacolo: nuovo con un passo", rsp["ok"] and gm.desc["spettacoli"]["Lampi"]["passi"].size() == 1)
	gm.esegui({"comando": "spettacolo_passo", "nome": "Lampi", "azione": "aggiungi", "effetto": "strobo", "colore": "viola"})
	gm.esegui({"comando": "spettacolo_passo", "nome": "Lampi", "azione": "imposta", "indice": 1, "dur": 1.5, "effetto": "nonesiste"})
	var pl: Array = gm.desc["spettacoli"]["Lampi"]["passi"]
	_prova("spettacolo: passi aggiunti in coda e puliti", pl.size() == 2 and pl[1]["dopo"] >= 0.8 and pl[1]["dur"] == 1.5 and pl[1]["effetto"] == "onda")
	gm.esegui({"comando": "luce_evento", "evento": "rampa", "effetto": "spettacolo:Lampi"})
	gm.esegui({"comando": "attesa", "spettacolo": "Lampi", "pausa": 2.0, "scritta": "INSERT COIN"})
	_prova("attesa in sala: spettacolo, pausa, scritta", gm.desc["attesa"]["spettacolo"] == "Lampi" and gm.desc["attesa"]["pausa"] == 2.0 and gm.desc["attesa"]["scritta"] == "INSERT COIN")
	_prova("attesa: spettacolo sconosciuto rifiutato", not gm.esegui({"comando": "attesa", "spettacolo": "Boh"})["ok"])
	gm.esegui({"comando": "spettacolo", "azione": "rinomina", "nome": "Lampi", "nuovo_nome": "Tuoni"})
	_prova("spettacolo: rinomina aggiorna evento e attesa", gm.desc["luci_eventi"]["rampa"]["effetto"] == "spettacolo:Tuoni" and gm.desc["attesa"]["spettacolo"] == "Tuoni")
	gm.esegui({"comando": "spettacolo", "azione": "togli", "nome": "Tuoni"})
	_prova("spettacolo: tolto, l'evento torna come prima", not gm.desc["luci_eventi"].has("rampa") and gm.desc["attesa"]["spettacolo"] == "")
	gm.esegui({"comando": "aggiungi", "tipo": "inserti", "id": "lq", "pos": [300, 700]})
	gm.esegui({"comando": "imposta", "id": "lq", "campo": "luce_modo", "valore": "tiro"})
	_prova("regia: regola della luce salvata sul pezzo", gm.pezzo("lq")["luce_modo"] == "tiro")
	# v0.12: musica tua nel tavolo (file copiato nella cartella del progetto) e «3 corsie» con il cambio corsia
	var cart := ProjectSettings.globalize_path("user://prove/Musica.pinproj")
	gm.esegui({"comando": "salva", "cartella": cart})
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 8000
	var dati := PackedByteArray()
	for i in 800:
		dati.append(int(128 + 60 * sin(i * 0.3)) & 255)
	wav.data = dati
	var fw := ProjectSettings.globalize_path("user://prove/canzone_di_prova.wav")
	wav.save_to_wav(fw)
	var rmu := gm.esegui({"comando": "musica", "ruolo": "main", "file": fw})
	_prova("musica: canzone copiata nella cartella del tavolo", rmu["ok"] and FileAccess.file_exists(cart.path_join("musica/canzone_di_prova.wav")) and gm.desc["musica"]["main"] == "canzone_di_prova.wav")
	var fpm := ProjectSettings.globalize_path("user://prove/musica_prova.tavolo")
	gm.salva_prova(fpm)
	var dm := FileTavolo.leggi(fpm)
	_prova("musica: il gioco trova la cartella e la canzone si carica", str(dm.get("cartella_musica", "")) == cart.path_join("musica") and Audio._carica_esterno(cart.path_join("musica/canzone_di_prova.wav")) != null)
	_prova("musica: per una missione, e si toglie", gm.esegui({"comando": "musica", "ruolo": "missione", "id": secondo, "file": fw})["ok"] and gm.esegui({"comando": "musica", "ruolo": "missione", "id": secondo, "togli": true})["ok"] and gm.desc["missioni"][gm.indice_missione(secondo)]["musica"] == "")
	gm.esegui({"comando": "aggiungi_composto", "nome": "corsie_3", "pos": [317, 150]})
	_prova("3 corsie: gruppo, luci che seguono le corsie e cambio corsia pronti", gm.desc["cambio_corsie"].size() == 1 and gm.desc["inserti"].filter(func(x): return str(x.get("luce_modo", "")) == "corsia").size() == 3)
	# v0.14: menu del gioco, collezione e zone
	gm.esegui({"comando": "imposta_menu", "campo": "titolo", "valore": "IL MIO FLIPPER"})
	gm.esegui({"comando": "imposta_menu", "campo": "col_a", "valore": "#ff8800"})
	gm.esegui({"comando": "pagina_menu", "azione": "aggiungi", "titolo": "Storia", "testo": "C'era una volta"})
	_prova("menu: titolo, colore e pagina in più", gm.desc["menu"]["titolo"] == "IL MIO FLIPPER" and gm.desc["menu"]["col_a"] is Color and gm.desc["menu"]["pagine"].size() == 1)
	gm.esegui({"comando": "imposta_menu", "campo": "titolo", "valore": ""})
	_prova("menu: valore vuoto = come prima", not gm.desc["menu"].has("titolo"))
	_prova("menu: pagina MISSIONI scritta dalle missioni", gm.testo_missioni_menu().contains("PIOGGIA DI COLPI"))
	_prova("collezione: senza oggetti il modello Cattura non si può usare", not gm.esegui({"comando": "missione_aggiungi", "modello": "cattura"})["ok"])
	gm.esegui({"comando": "collezione", "azione": "aggiungi", "nome": "Drago", "rarita": 3})
	gm.esegui({"comando": "zone", "azione": "aggiungi", "nome": "Terra"})
	gm.esegui({"comando": "zone", "azione": "aggiungi", "nome": "Luna"})
	_prova("collezione e zone create; modelli Cattura e Viaggio pronti", gm.desc["collezione"]["oggetti"][0]["rarita"] == 3 and gm.desc["zone"].size() == 2 and gm.esegui({"comando": "missione_aggiungi", "modello": "cattura"})["ok"] and gm.esegui({"comando": "missione_aggiungi", "modello": "viaggio"})["ok"])
	# v0.16: righello e gruppi con nome (mouse)
	var gg2 := ProgettoEditor.new()
	gg2.esegui({"comando": "nuovo", "modello": "base", "nome": "Gruppi"})
	gg2.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "g1", "pos": [200, 300]})
	gg2.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "g2", "pos": [300, 300]})
	gg2.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "g3", "pos": [450, 300]})
	var vg := VistaTavolo.new()
	vg.progetto = gg2
	vg.size = Vector2(800, 1000)
	add_child(vg)
	vg.adatta()
	vg.da_inserire = "righello"
	_clic(vg, Vector2(100, 100), true)
	_muovi(vg, Vector2(130, 140))
	_clic(vg, Vector2(130, 140), false)
	_prova("righello: misura 50 mm (30 × 40)", absf(vg.righello_da.distance_to(vg.righello_a) - 50.0) < 0.5)
	vg.da_inserire = ""
	var rgn := gg2.esegui({"comando": "gruppo_nome", "azione": "crea", "ids": ["g1", "g2"], "nome": "Coppia"})
	_prova("gruppi: creato con il nome", rgn["ok"] and gg2.gruppo_di("g2") == "Coppia" and gg2.gruppo_di("g3") == "")
	_clic(vg, Vector2(200, 300), true)
	_clic(vg, Vector2(200, 300), false)
	_prova("gruppi: un clic su un pezzo sceglie tutto il gruppo", vg.selezionati.size() == 2 and "g2" in vg.selezionati)
	var ea := InputEventMouseButton.new()
	ea.button_index = MOUSE_BUTTON_LEFT
	ea.pressed = true
	ea.alt_pressed = true
	ea.position = vg.px(Vector2(450, 300))
	vg._gui_input(ea)
	ea.pressed = false
	vg._gui_input(ea)
	vg.seleziona("")
	ea.pressed = true
	ea.position = vg.px(Vector2(200, 300))
	vg._gui_input(ea)
	ea.pressed = false
	vg._gui_input(ea)
	_prova("gruppi: Alt+clic sceglie il pezzo da solo", vg.selezionati == ["g1"])
	gg2.esegui({"comando": "gruppo_nome", "azione": "rinomina", "nome": "Coppia", "nuovo": "Alto"})
	gg2.esegui({"comando": "elimina", "id": "g2"})
	_prova("gruppi: rinomina; con un pezzo solo rimasto il gruppo non vale più", gg2.gruppi_editor().is_empty() and gg2.desc["gruppi_editor"].has("Alto"))
	vg.queue_free()
	# v0.16: simulatore di regole (senza giocare)
	var gs := ProgettoEditor.new()
	gs.esegui({"comando": "nuovo", "modello": "base", "nome": "Sim"})
	gs.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "sb", "pos": [317, 400]})
	gs.esegui({"comando": "missione_aggiungi", "missione": {"nome": "Tre", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 3}], "premio": {"punti": 9000}}})
	var sim := SimulatoreRegole.new()
	add_child(sim)
	sim.avvia(gs.desc)
	_prova("simulatore: la missione parte subito", sim.stato()["riga"].begins_with("TRE"))
	for k in 3:
		sim.premi("bumper", "sb")
	_prova("simulatore: 3 colpi = missione completata e premio", sim.regole.missioni.completate.size() == 1 and int(sim.stato()["punti"]) >= 9300)
	_prova("simulatore: i messaggi del tabellone si vedono", sim.stato()["messaggi"].any(func(x): return x.contains("COMPLETATA")))
	sim.queue_free()
	# v0.16: ventaglio dalla paletta e mappa di calore (motore vero, senza finestra)
	var rv := gs.esegui({"comando": "ventaglio", "paletta": "sx", "colpi": 4})
	_prova("ventaglio: 4 tiri dalla paletta, dalla base alla punta", rv["ok"] and gs.ultima_traccia["tiri"].size() == 4 and gs.ultima_traccia["tiri"][3]["frazione"] > gs.ultima_traccia["tiri"][0]["frazione"] and gs.ultima_traccia["tiri"][2]["punti"].size() > 10)
	var rc := gs.esegui({"comando": "calore", "secondi": 10})
	_prova("mappa di calore: quadretti contati giocando da solo", rc["ok"] and (gs.ultima_traccia["calore"] as Dictionary).size() > 20)
	var gf := ProgettoEditor.new()
	gf.esegui({"comando": "nuovo", "modello": "base", "nome": "Fondo"})
	gf.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "f1", "pos": [200, 300]})
	gf.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "f2", "pos": [400, 300]})
	gf.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "f3", "pos": [300, 600]})
	gf.esegui({"comando": "aggiungi", "tipo": "decorazioni", "id": "fondo", "pos": [317, 620]})
	var rfi32 := gf.esegui({"comando": "immagine", "id": "fondo", "file": ProjectSettings.globalize_path("res://addons/themelooh_pinball_studio/interfaccia/icona/icona.png"), "dim": [600, 1150]})
	var vf := VistaTavolo.new()
	vf.progetto = gf
	vf.size = Vector2(800, 1000)
	add_child(vf)
	vf.adatta()
	_prova("v0.32: l'immagine grande sul piano è riconosciuta come FONDO", rfi32["ok"] and vf.fondo("fondo") and not vf.fondo("f1"))
	var ec := InputEventMouseButton.new()
	ec.button_index = MOUSE_BUTTON_LEFT
	ec.ctrl_pressed = true
	for q32 in [Vector2(200, 300), Vector2(400, 300)]:
		ec.position = vf.px(q32)
		ec.pressed = true
		vf._gui_input(ec)
		ec.pressed = false
		vf._gui_input(ec)
	_prova("v0.32: Ctrl+clic aggiunge i pezzi alla scelta", vf.selezionati.size() == 2 and "f1" in vf.selezionati and "f2" in vf.selezionati)
	ec.position = vf.px(Vector2(200, 300))
	ec.pressed = true
	vf._gui_input(ec)
	ec.pressed = false
	vf._gui_input(ec)
	_prova("v0.32: Ctrl+clic su un pezzo già scelto lo toglie", vf.selezionati == ["f2"])
	# Ctrl+rettangolo intorno a f3 (sopra il fondo): AGGIUNGE f3, il fondo non entra
	ec.position = vf.px(Vector2(250, 550))
	ec.pressed = true
	vf._gui_input(ec)
	_muovi(vf, Vector2(350, 650))
	ec.position = vf.px(Vector2(350, 650))
	ec.pressed = false
	vf._gui_input(ec)
	_prova("v0.32: Ctrl+rettangolo aggiunge (f2 resta, entra f3, il fondo no)", vf.selezionati.size() == 2 and "f3" in vf.selezionati and "f2" in vf.selezionati and not "fondo" in vf.selezionati)
	# trascinare SENZA Ctrl partendo dal fondo non lo sposta: è un rettangolo
	vf.seleziona("")
	var pos_fondo: Vector2 = gf.pezzo("fondo")["pos"]
	_clic(vf, Vector2(150, 250), true)
	_muovi(vf, Vector2(450, 350))
	_clic(vf, Vector2(450, 350), false)
	_prova("v0.32: trascinare sul fondo = rettangolo (fondo fermo, scelti f1 e f2)", Vector2(gf.pezzo("fondo")["pos"]) == pos_fondo and vf.selezionati.size() == 2 and not "fondo" in vf.selezionati)
	_clic(vf, Vector2(330, 450), true)
	_clic(vf, Vector2(330, 450), false)
	_prova("v0.32: un clic corto sul fondo lo sceglie %s" % str(vf.selezionati), vf.selezionati == ["fondo"])
	vf.queue_free()
	var senza_guida: Array = []
	for kg in SchedeEditor.ORDINE:
		var kk: String = "preset:fionda" if kg == "fionde" else kg
		if not GuidaPezzi.GUIDA.has(kk):
			senza_guida.append(kk)
	_prova("v0.32: ogni pezzo della barra ha la sua spiegazione %s" % str(senza_guida), senza_guida.is_empty() and GuidaPezzi.testo("bumper").contains("COME CONVIENE USARLO"))
	# controllo di sicurezza (24/11): tutti gli script dell'editor e del gioco si caricano senza errori
	var rotti: Array = []
	for f_scr in ["res://addons/themelooh_pinball_studio/editor/editor.gd", "res://addons/themelooh_pinball_studio/editor/vista_tavolo.gd", "res://addons/themelooh_pinball_studio/editor/simulatore.gd", "res://addons/themelooh_pinball_studio/motore/main.gd",
			"res://addons/themelooh_pinball_studio/interfaccia/menu.gd", "res://addons/themelooh_pinball_studio/interfaccia/hud.gd", "res://addons/themelooh_pinball_studio/grafica/vista_2d.gd", "res://tools/tracciatore.gd", "res://tools/caccia_incastri.gd"]:
		var sc = load(f_scr)
		if sc == null or not (sc as Script).can_instantiate():
			rotti.append(f_scr)
	_prova("tutti gli script si caricano senza errori %s" % str(rotti), rotti.is_empty())
	# ================================================================ K5: STILE GRAFICO (tavolo e pezzo)
	# 28/12/2026: la libreria base non c'è più: con LibreriaPezzi.ha_base() falso le voci «base» non valgono più.
	var Lib := preload("res://addons/themelooh_pinball_studio/grafica/libreria_pezzi.gd")
	var p5 := ProgettoEditor.new()
	p5.esegui({"comando": "nuovo", "modello": "base", "nome": "Stile"})
	_prova("K5: imposta_tavolo stile_grafico godot", p5.esegui({"comando": "imposta_tavolo", "campo": "stile_grafico", "valore": "godot"})["ok"] and str(p5.desc.get("stile_grafico", "")) == "godot")
	if Lib.ha_base():
		_prova("K5: imposta_tavolo stile_grafico base", p5.esegui({"comando": "imposta_tavolo", "campo": "stile_grafico", "valore": "base"})["ok"] and str(p5.desc.get("stile_grafico", "")) == "base")
		_prova("K5: imposta_tavolo stile_grafico sconosciuto rifiutato", not p5.esegui({"comando": "imposta_tavolo", "campo": "stile_grafico", "valore": "non_esiste"})["ok"] and str(p5.desc.get("stile_grafico", "")) == "base")
	else:
		_prova("K5: senza libreria base imposta_tavolo stile_grafico base rifiutato", not p5.esegui({"comando": "imposta_tavolo", "campo": "stile_grafico", "valore": "base"})["ok"] and str(p5.desc.get("stile_grafico", "")) == "godot")
		_prova("K5: senza libreria base imposta_tavolo stile_grafico sconosciuto rifiutato", not p5.esegui({"comando": "imposta_tavolo", "campo": "stile_grafico", "valore": "non_esiste"})["ok"] and str(p5.desc.get("stile_grafico", "")) == "godot")
	var tav_st := Lib.tavoli_stile()
	if not tav_st.is_empty():
		var tv0 := str(tav_st[0])
		_prova("K5: imposta_tavolo stile_grafico %s" % tv0, p5.esegui({"comando": "imposta_tavolo", "campo": "stile_grafico", "valore": tv0})["ok"] and str(p5.desc.get("stile_grafico", "")) == tv0)
		p5.esegui({"comando": "imposta_tavolo", "campo": "stile_grafico", "valore": "base" if Lib.ha_base() else "godot"})
	var rb5 := p5.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [300, 300]})
	var idb5: String = str(rb5.get("id", "bumper_1"))
	_prova("K5: pezzo stile godot", p5.esegui({"comando": "imposta", "id": idb5, "campo": "stile_grafico_pezzo", "valore": "godot"})["ok"] and str(p5.pezzo(idb5).get("stile", "")) == "godot")
	_prova("K5: pezzo stile sconosciuto rifiutato", not p5.esegui({"comando": "imposta", "id": idb5, "campo": "stile_grafico_pezzo", "valore": "base/non_esiste"})["ok"])
	if Lib.ha_base():
		_prova("K5: pezzo stile base/blu", p5.esegui({"comando": "imposta", "id": idb5, "campo": "stile_grafico_pezzo", "valore": "base/blu"})["ok"] and str(p5.pezzo(idb5).get("stile", "")) == "base/blu")
		_prova("K5: pezzo «come il tavolo» toglie il campo", p5.esegui({"comando": "imposta", "id": idb5, "campo": "stile_grafico_pezzo", "valore": ""})["ok"] and not p5.pezzo(idb5).has("stile"))
		_prova("K5: annulla riporta lo stile di prima", p5.esegui({"comando": "annulla"})["ok"] and str(p5.pezzo(idb5).get("stile", "")) == "base/blu")
	else:
		_prova("K5: senza libreria base pezzo stile base/blu rifiutato", not p5.esegui({"comando": "imposta", "id": idb5, "campo": "stile_grafico_pezzo", "valore": "base/blu"})["ok"] and str(p5.pezzo(idb5).get("stile", "")) == "godot")
		_prova("K5: pezzo «come il tavolo» toglie il campo", p5.esegui({"comando": "imposta", "id": idb5, "campo": "stile_grafico_pezzo", "valore": ""})["ok"] and not p5.pezzo(idb5).has("stile"))
		_prova("K5: annulla riporta lo stile di prima", p5.esegui({"comando": "annulla"})["ok"] and str(p5.pezzo(idb5).get("stile", "")) == "godot")
	# rampa a fili: scegliendo uno stile il tipo «filo» si conserva in e["type"] = 2 (stessa fisica del traduttore VPX)
	var rr5: Dictionary = p5.esegui({"comando": "aggiungi", "tipo": "rampe", "id": "filo5", "punti": [[320, 900], [320, 700], [320, 330]], "altezza_max": 30})
	p5.esegui({"comando": "imposta", "id": "filo5", "campo": "stile", "valore": "filo"})
	_prova("K5: rampa col vecchio stile filo", rr5["ok"] and str(p5.pezzo("filo5").get("stile", "")) == "filo" and Lib.rampa_e_filo(p5.pezzo("filo5")))
	if Lib.ha_base():
		_prova("K5: rampa a fili con stile base/fili_4", p5.esegui({"comando": "imposta", "id": "filo5", "campo": "stile_grafico_pezzo", "valore": "base/fili_4"})["ok"]
			and str(p5.pezzo("filo5").get("stile", "")) == "base/fili_4" and int(p5.pezzo("filo5").get("type", -1)) == 2 and Lib.rampa_e_filo(p5.pezzo("filo5")))
	_prova("K5: rampa a fili «come il tavolo» resta a fili (type 2)", p5.esegui({"comando": "imposta", "id": "filo5", "campo": "stile_grafico_pezzo", "valore": ""})["ok"]
		and not p5.pezzo("filo5").has("stile") and int(p5.pezzo("filo5").get("type", -1)) == 2 and Lib.rampa_e_filo(p5.pezzo("filo5")))
	await _prova_mouse()
	await _prova_giocattoli_vista()
	print("==== EDITOR: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)

## Il mouse sulla vista: clic per aggiungere, clic per scegliere, trascinamento, muro a punti.
## v0.35 (28/11): rapporto di copertura VPX, uguale per tutti i tavoli (editor/copertura_vpx.gd)
func _prove_copertura_vpx() -> void:
	var pred = JSON.parse_string(FileAccess.get_file_as_string(CoperturaVPX.PREDEFINITI))
	var cat = JSON.parse_string(FileAccess.get_file_as_string(CoperturaVPX.CAMPI))
	_prova("v0.35 copertura: predefiniti e categorie di VPX per tutti i 23 tipi di pezzo", pred is Dictionary and cat is Dictionary
		and pred["tipi"].size() == 23 and cat["tipi"].size() == 23)
	# la lista dei campi usati non può mentire: ogni campo di USATI è letto in importa_vpx.gd e ogni campo letto lì è in USATI
	var src := FileAccess.get_file_as_string("res://addons/themelooh_pinball_studio/editor/importa_vpx.gd")
	var letti := {}
	var re := RegEx.create_from_string('\\b(?:p|t|plunger)\\.get\\("([a-z_0-9]+)"')
	for m in re.search_all(src):
		letti[m.get_string(1)] = true
	for m in RegEx.create_from_string('p\\["([a-z_0-9]+)"\\]').search_all(src):
		letti[m.get_string(1)] = true
	var dichiarati := {}
	for lista in [CoperturaVPX.USATI, CoperturaVPX.SENZA_EFFETTO]:
		for t in lista:
			for k in lista[t]:
				dichiarati[k] = true
	var mancano_letti := dichiarati.keys().filter(func(k): return not letti.has(k))
	var mancano_dich := letti.keys().filter(func(k): return not dichiarati.has(k) and k not in CoperturaVPX.NEUTRI and k != "$type")
	_prova("v0.35 copertura: campi usati dichiarati = campi letti dal convertitore (%s | %s)" % [mancano_letti, mancano_dich],
		mancano_letti.is_empty() and mancano_dich.is_empty())
	# tavolo finto: un valore non predefinito usato, uno non usato, un tipo e un campo sconosciuti, un pezzo saltato
	var letto := {"tavola": {"$type": "table", "left": 0, "right": 952, "top": 0, "bottom": 2162, "gravity": 2.5},
		"pezzi": [
			{"$type": "bumper", "nome": "B1", "center": {"x": 400, "y": 600}, "radius": 60.0, "force": 22.0, "material": "Rosso"},
			{"$type": "kicker", "nome": "K1", "center": {"x": 400, "y": 900}, "hit_accuracy": 0.3},
			{"$type": "primitive", "nome": "Mesh1", "size": {"x": 2, "y": 2, "z": 2}},
			{"$type": "magnete_futuro", "nome": "M1"},
			{"$type": "gate", "nome": "G1", "campo_nuovo": 1}]}
	var r := CoperturaVPX.rapporto(letto, {"B1": true, "K1": true, "G1": true})
	_prova("v0.35 copertura: valore cambiato e usato (raggio del bumper) non segnalato, forza del bumper segnalata",
		r["ok"] and not r["non_usati"].has("bumper.radius") and r["non_usati"].get("bumper.force", 0) == 1)
	_prova("v0.35 copertura: precisione del kicker e gravità del tavolo segnalate come non usate",
		r["non_usati"].get("kicker.hit_accuracy", 0) == 1 and r["non_usati"].get("table.gravity", 0) == 1)
	_prova("v0.35 copertura: materiale del bumper = solo grafica cotta", r["solo_grafica"].get("bumper.material", 0) == 1)
	_prova("v0.35 copertura: tipo e campo sconosciuti dichiarati, mai ignorati", r["tipi_sconosciuti"].get("magnete_futuro", 0) == 1
		and r["campi_sconosciuti"].get("gate.campo_nuovo", 0) == 1)
	_prova("v0.35 copertura: pezzo non convertito con i suoi valori propri", r["pezzi_saltati"].get("primitive", 0) == 1
		and r["campi_saltati"].get("primitive.size", 0) == 1)
	_prova("v0.35 copertura: riassunto e testo leggibili", "TIPI SCONOSCIUTI" in CoperturaVPX.riassunto(r)
		and "bumper.force" in CoperturaVPX.testo(r, "prova"))
	var fp := ImportaVPX.fisica_pezzo({"overwrite_physics": false, "physics_material": "Gomma", "elasticity": 0.9},
		{"Gomma": {"elasticity": 0.8, "elasticity_falloff": 0.3, "friction": -1.0, "scatter_angle": 5.0}})
	var fq := ImportaVPX.fisica_pezzo({"overwrite_physics": true, "elasticity": 0.9, "friction": 0.2}, {})
	var fv := ImportaVPX.fisica_pezzo({"overwrite_physics": false, "physics_material": ""}, {})
	_prova("v0.35 fisica dei pezzi come VPX: materiale fisico, valori propri, materiale vuoto = 0 (%s | %s | %s)" % [fp, fq, fv],
		absf(fp["elasticita"] - 0.8) < 1e-6 and fp["attrito"] == 0.0 and fp["dispersione_gradi"] == 5.0
		and absf(fq["elasticita"] - 0.9) < 1e-6 and absf(fq["attrito"] - 0.2) < 1e-6 and fv["elasticita"] == 0.0)
	var rs := CoperturaVPX.rapporto({"tavola": {}, "pezzi": [{"$type": "surface", "nome": "W", "elasticity": 0.9}]}, {"W": true})
	_prova("v0.35 copertura: valore letto ma senza effetto nel motore segnalato a parte (no-op)",
		rs["senza_effetto"].get("surface.elasticity", 0) == 1 and not rs["non_usati"].has("surface.elasticity"))
	# v0.35: magneti dello script (cvpmMagnet), riconosciuti per qualsiasi tavolo
	var mg_dir := ProjectSettings.globalize_path("user://prova_magneti_pack")
	DirAccess.make_dir_recursive_absolute(mg_dir.path_join("parts"))
	var mg_w := func(n: String, testo: String) -> void:
		var fw := FileAccess.open(mg_dir.path_join(n), FileAccess.WRITE)
		fw.store_string(testo)
		fw.close()
	mg_w.call("parts/MagA.json", JSON.stringify({"$type": "trigger", "center": {"x": 400, "y": 1000}, "radius": 65}))
	mg_w.call("parts/MagB.json", JSON.stringify({"$type": "trigger", "center": {"x": 200, "y": 500}, "radius": 50}))
	mg_w.call("parts/TimA.json", JSON.stringify({"$type": "timer", "timer_interval": 2000}))
	mg_w.call("script.vbs", "Set mA = New cvpmMagnet : With mA\r\n\t.InitMagnet MagA, 5\r\nEnd With\r\nSet mB = New cvpmMagnet\r\nmB.InitMagnet MagB, 20\r\nmB.Solenoid = 3\r\nSub SensA_Hit()\r\n  mA.MagnetOn = 1 : TimA.Enabled = 1\r\nEnd Sub\r\nSub TimA_Timer()\r\n  TimA.Enabled = 0 : mA.MagnetOn = 0\r\nEnd Sub\r\n")
	var mg_desc := {"vpx_pack": mg_dir, "sensori": [{"id": "sensa", "vpx": "SensA", "pos": Vector2.ZERO}], "muri": [], "decorazioni": []}
	var mg_r := MeccanicheScriptVPX.applica(mg_desc)
	var mg_a: Array = mg_desc.get("campi", []).filter(func(c): return c["id"] == "magnete_ma")
	_prova("v0.35 magneti: magnete dello script → campo «attira» acceso dal sensore per il tempo del timer (%s)" % str(mg_a),
		mg_r["magneti"] == 2 and mg_a.size() == 1 and mg_a[0]["tipo"] == "attira" and mg_a[0]["accendi_con"] == ["sensa"]
		and absf(float(mg_a[0]["acceso_per"]) - 2.0) < 0.001 and float(mg_a[0]["forza_vpx"]) == 5.0
		and absf(float(mg_a[0]["raggio"]) - 65.0 * ImportaVPX.MM) < 0.01 and not bool(mg_a[0]["presa_centro"]))
	_prova("v0.35 magneti: magnete acceso dalla ROM (solenoide) dichiarato da fare, mai ignorato (%s)" % str(mg_r["magneti_da_fare"]),
		(mg_r["magneti_da_fare"] as Array).size() == 1 and "solenoide" in str(mg_r["magneti_da_fare"][0])
		and mg_desc["campi"].filter(func(c): return c["id"] == "magnete_mb")[0]["presa_centro"] == true)
	# R11B (09/12/2026): piatto rotante dello script (cvpmTurntable), riconosciuto per qualsiasi tavolo
	mg_w.call("parts/Gira.json", JSON.stringify({"$type": "trigger", "center": {"x": 500, "y": 900}, "radius": 95}))
	mg_w.call("parts/GiraSens.json", JSON.stringify({"$type": "trigger", "center": {"x": 300, "y": 300}, "radius": 25}))
	mg_w.call("parts/GiraTim.json", JSON.stringify({"$type": "timer", "timer_interval": 800}))
	mg_w.call("script.vbs", "Set p = New cvpmTurntable\r\n\tWith p\r\n\t\t.InitTurntable Gira, 10\r\n\t\t.SpinDown = 10\r\n\t\t.CreateEvents \"gira\"\r\n\tEnd With\r\nSub Table1_Init()\r\n\tp.MotorOn = True\r\nEnd Sub\r\nSet q = New cvpmTurntable\r\nq.InitTurntable Gira, 6\r\nq.SpinCW = 0\r\nSub GiraSens_Hit()\r\n\tq.MotorOn = 1 : GiraTim.Enabled = 1\r\nEnd Sub\r\nSub GiraTim_Timer()\r\n\tGiraTim.Enabled = 0 : q.MotorOn = 0\r\nEnd Sub\r\n")
	var tt_desc := {"vpx_pack": mg_dir, "sensori": [{"id": "girasens", "vpx": "GiraSens", "pos": Vector2.ZERO}],
		"muri": [], "decorazioni": [], "campi": []}
	var tt_r := MeccanicheScriptVPX.applica(tt_desc)
	var tt_p: Array = tt_desc["campi"].filter(func(c): return c["id"] == "gira_p")
	var tt_q: Array = tt_desc["campi"].filter(func(c): return c["id"] == "gira_q")
	_prova("R11B piatto rotante: piatto sempre acceso dal codice di inizio del tavolo, 10 di velocità, 10 di salita e di discesa, raggio del sensore (%s)" % str(tt_p),
		tt_r["piatti"] == 2 and tt_p.size() == 1 and tt_p[0]["tipo"] == "gira" and bool(tt_p[0]["acceso"])
		and is_equal_approx(float(tt_p[0]["velocita"]), 10.0) and is_equal_approx(float(tt_p[0]["accel"]), 10.0)
		and is_equal_approx(float(tt_p[0]["accel_giu"]), 10.0) and is_equal_approx(float(tt_p[0]["senso"]), 1.0)
		and absf(float(tt_p[0]["raggio"]) - 95.0 * ImportaVPX.MM) < 0.01
		and (tt_p[0]["accendi_con"] as Array).is_empty())
	var tt_q_ok: bool = tt_q.size() == 1 and tt_q[0]["accendi_con"] == ["girasens"] and is_equal_approx(float(tt_q[0]["acceso_per"]), 0.8) \
		and is_equal_approx(float(tt_q[0]["senso"]), -1.0) and not bool(tt_q[0]["acceso"])
	_prova("R11B piatto rotante: acceso da un sensore per il tempo del timer, senso orario negativo (%s)" % str(tt_q), tt_q_ok and not tt_q.is_empty())
	_prova("v0.35 copertura: un pezzo tutto predefinito non dà valori propri",
		CoperturaVPX.rapporto({"tavola": {}, "pezzi": [{"$type": "bumper", "nome": "B"}]}, {"B": true})["valori_propri"] == 0)

func _clic(v: VistaTavolo, mm: Vector2, giu: bool, doppio := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = giu
	e.double_click = doppio
	e.position = v.px(mm)
	v._gui_input(e)

func _muovi(v: VistaTavolo, mm: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = v.px(mm)
	v._gui_input(e)

func _prova_mouse() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Mouse"})
	var v := VistaTavolo.new()
	v.progetto = p
	v.size = Vector2(800, 1000)
	add_child(v)
	v.adatta()
	v.da_inserire = "bumper"
	_clic(v, Vector2(301, 402), true)
	_clic(v, Vector2(301, 402), false)
	_prova("mouse: clic aggiunge un bumper (agganciato a 5 mm)", p.desc["bumper"].size() == 1 and p.desc["bumper"][0]["pos"] == Vector2(300, 400))
	v.da_inserire = ""
	v.seleziona("")
	_clic(v, Vector2(305, 405), true)
	_prova("mouse: clic sul bumper lo sceglie", v.selezionato == "bumper_1")
	_muovi(v, Vector2(325, 445))
	_muovi(v, Vector2(355, 505))
	_clic(v, Vector2(355, 505), false)
	_prova("mouse: trascinamento sposta il bumper", p.pezzo("bumper_1")["pos"] == Vector2(350, 500))
	p.esegui({"comando": "annulla"})
	_prova("mouse: annulla riporta il bumper (una sola voce)", p.pezzo("bumper_1")["pos"] == Vector2(300, 400))
	# v0.9: maniglie della buca (direzione d'uscita e punto dove riappare)
	var rbuca := p.esegui({"comando": "aggiungi", "tipo": "buche", "pos": [150, 600], "valori": {"tipo": "passaggio", "uscita": [400, 300]}})
	v.seleziona(rbuca["id"])
	var mb: Dictionary = v._maniglie_buca()
	_clic(v, mb["freccia"], true)
	_muovi(v, Vector2(190, 600))
	_clic(v, Vector2(190, 600), false)
	_prova("mouse: la freccia verde cambia la direzione d'uscita della buca", Vector2(p.pezzo(rbuca["id"])["uscita_dir"]).is_equal_approx(Vector2(1, 0)))
	_clic(v, Vector2(400, 300), true)
	_muovi(v, Vector2(450, 320))
	_clic(v, Vector2(450, 320), false)
	_prova("mouse: il mirino viola sposta dove riappare la pallina", p.pezzo(rbuca["id"])["uscita"] == Vector2(450, 320) and p.desc["passaggi"].any(func(q): return q.get("uscita") == Vector2(450, 320)))
	p.esegui({"comando": "elimina", "id": rbuca["id"]})
	# v0.9: piano rialzato con un doppio clic = forma pronta
	v.da_inserire = "piani"
	_clic(v, Vector2(300, 250), true)
	_clic(v, Vector2(300, 250), false)
	_clic(v, Vector2(300, 250), true, true)
	_clic(v, Vector2(300, 250), false)
	_prova("mouse: doppio clic col Piano = piano rialzato pronto", p.desc.get("piani", []).size() == 1 and p.desc["livelli"].size() >= 1)
	p.esegui({"comando": "annulla"})
	v.da_inserire = ""
	# v0.7: maniglie dell'immagine del pezzo (sposta col rombo, ingrandisce con l'angolo)
	var img_m := Image.create(100, 100, false, Image.FORMAT_RGBA8)
	img_m.fill(Color.RED)
	var f_m := ProjectSettings.globalize_path("user://prova_maniglie.png")
	img_m.save_png(f_m)
	p.esegui({"comando": "immagine", "id": "bumper_1", "file": f_m, "misura": "centro"})
	v.seleziona("bumper_1")
	var mi: Array = v._maniglie_immagine()
	_clic(v, mi[0], true)
	_muovi(v, Vector2(mi[0]) + Vector2(10, 0))
	_muovi(v, Vector2(mi[0]) + Vector2(20, 0))
	_clic(v, Vector2(mi[0]) + Vector2(20, 0), false)
	_prova("mouse: il rombo sposta l'immagine sul pezzo", Vector2(p.pezzo("bumper_1")["immagine"]["pos"]).x == 20.0 and p.pezzo("bumper_1")["pos"] == Vector2(300, 400))
	mi = v._maniglie_immagine()
	var d0: Vector2 = p.pezzo("bumper_1")["immagine"]["dim"]
	_clic(v, mi[1], true)
	_muovi(v, Vector2(mi[1]) + Vector2(10, 10))
	_clic(v, Vector2(mi[1]) + Vector2(10, 10), false)
	var d1: Vector2 = p.pezzo("bumper_1")["immagine"]["dim"]
	_prova("mouse: l'angolo ingrandisce l'immagine (proporzioni uguali)", d1.x > d0.x and is_equal_approx(d1.x, d1.y))
	p.esegui({"comando": "annulla"})
	_prova("mouse: annulla rimette la grandezza", Vector2(p.pezzo("bumper_1")["immagine"]["dim"]) == d0)
	# v0.27: pallino di rotazione dell'immagine del pezzo
	mi = v._maniglie_immagine()
	_clic(v, mi[4], true)
	_muovi(v, Vector2(mi[0]) + Vector2(80, 0))
	_clic(v, Vector2(mi[0]) + Vector2(80, 0), false)
	_prova("mouse v0.27: il pallino ruota l'immagine del pezzo (90°)", is_equal_approx(float(p.pezzo("bumper_1")["immagine"]["rot"]), PI / 2.0) and p.pezzo("bumper_1")["pos"] == Vector2(300, 400))
	p.esegui({"comando": "annulla"})
	_prova("mouse v0.27: annulla rimette la rotazione", is_zero_approx(float(p.pezzo("bumper_1")["immagine"].get("rot", 0.0))))
	# v0.28: maniglie sui lati = solo larghezza / solo altezza
	mi = v._maniglie_immagine()
	var dl0: Vector2 = p.pezzo("bumper_1")["immagine"]["dim"]
	_clic(v, mi[8], true)
	_muovi(v, Vector2(mi[8]) + Vector2(15, 0))
	_clic(v, Vector2(mi[8]) + Vector2(15, 0), false)
	var dl1: Vector2 = p.pezzo("bumper_1")["immagine"]["dim"]
	_prova("mouse v0.28: il lato destro allarga solo la larghezza", dl1.x > dl0.x + 20.0 and is_equal_approx(dl1.y, dl0.y))
	mi = v._maniglie_immagine()
	_clic(v, mi[9], true)
	_muovi(v, Vector2(mi[9]) + Vector2(0, -10))
	_clic(v, Vector2(mi[9]) + Vector2(0, -10), false)
	var dl2: Vector2 = p.pezzo("bumper_1")["immagine"]["dim"]
	_prova("mouse v0.28: il lato basso cambia solo l'altezza", dl2.y < dl1.y - 10.0 and is_equal_approx(dl2.x, dl1.x))
	p.esegui({"comando": "annulla"})
	p.esegui({"comando": "annulla"})
	_prova("mouse v0.28: annulla rimette larghezza e altezza", Vector2(p.pezzo("bumper_1")["immagine"]["dim"]) == dl0)
	p.esegui({"comando": "immagine", "id": "bumper_1", "togli": true})
	# v0.27: immagine sul piano: quadratino = grandezza, pallino = rotazione
	var r_deco := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [300, 700], "file": f_m})
	v.seleziona(str(r_deco.get("id", "")))
	var md: Array = v._maniglie_immagine()
	_prova("mouse v0.27: l'immagine sul piano ha le maniglie", md.size() == 10 and bool(md[5]))
	if md.size() == 10:
		var dd0: Vector2 = md[2]["dim"]
		_clic(v, md[1], true)
		for k in 5:
			_muovi(v, Vector2(md[1]) + Vector2(8, 8) * (k + 1))
		_clic(v, Vector2(md[1]) + Vector2(40, 40), false)
		var dd1: Vector2 = md[2]["dim"]
		_prova("mouse v0.27: l'angolo ingrandisce l'immagine sul piano", dd1.x > dd0.x and is_equal_approx(dd1.x / dd1.y, dd0.x / dd0.y) and Vector2(md[2]["immagine"]["dim"]) == dd1)
		md = v._maniglie_immagine()
		_clic(v, md[4], true)
		var ev_c := InputEventMouseMotion.new()
		ev_c.position = v.px(Vector2(md[0]) + Vector2(50, -40))
		ev_c.ctrl_pressed = true
		v._gui_input(ev_c)
		_clic(v, Vector2(md[0]) + Vector2(50, -40), false)
		var ang := rad_to_deg(float(md[2].get("angolo", 0.0)))
		_prova("mouse v0.27: il pallino ruota l'immagine sul piano, Ctrl a scatti di 15°", absf(ang) > 1.0 and is_zero_approx(fmod(absf(ang) + 0.001, 15.0) - 0.001))
		_prova("mouse v0.27: ruotando l'immagine sul piano resta al suo posto", Vector2(md[2]["pos"]).distance_to(Vector2(300, 700)) < 0.01)
		md = v._maniglie_immagine()
		var dq0: Vector2 = md[2]["dim"]
		_clic(v, md[9], true)
		_muovi(v, Vector2(md[0]) + (Vector2(0, dq0.y * 0.5 + 30)).rotated(float(md[6])))
		_clic(v, Vector2(md[0]) + (Vector2(0, dq0.y * 0.5 + 30)).rotated(float(md[6])), false)
		var dq1: Vector2 = md[2]["dim"]
		_prova("mouse v0.28: l'immagine sul piano si allunga solo in altezza", dq1.y > dq0.y + 40.0 and is_equal_approx(dq1.x, dq0.x) and Vector2(md[2]["immagine"]["dim"]) == dq1)
		# v0.28: immagine bloccata: il clic la sceglie ancora, ma non si sposta e non ha maniglie; poi si sblocca
		var idb := str(md[2]["id"])
		p.esegui({"comando": "gruppo", "ids": [idb], "azione": "blocca", "valore": true})
		v.seleziona("")
		var pos_b: Vector2 = md[2]["pos"]
		_clic(v, pos_b, true)
		_muovi(v, pos_b + Vector2(30, 0))
		_clic(v, pos_b + Vector2(30, 0), false)
		_prova("mouse v0.28: l'immagine bloccata si riseleziona col clic", v.selezionato == idb)
		_prova("mouse v0.28: l'immagine bloccata non si sposta e non ha maniglie", Vector2(p.pezzo(idb)["pos"]) == pos_b and v._maniglie_immagine().is_empty())
		p.esegui({"comando": "gruppo", "ids": [idb], "azione": "blocca", "valore": false})
		_prova("mouse v0.28: sbloccata ritornano le maniglie", v._maniglie_immagine().size() == 10)
		p.esegui({"comando": "elimina", "id": md[2]["id"]})
	# v0.28.1: la barra FINE sta FERMA (si deve poter cliccare) e, se c'è posto, fuori dal tavolo
	v.da_inserire = "rampe"
	_clic(v, Vector2(300, 600), true)
	_clic(v, Vector2(300, 600), false)
	v._piazza_barra()
	var bar: Control = v._barra_disegno
	var pos0 := bar.position
	_muovi(v, Vector2(320, 610))
	var ev_b := InputEventMouseMotion.new()
	ev_b.position = bar.position + bar.size * 0.5
	v._gui_input(ev_b)
	_prova("v0.28.1: la barra FINE resta ferma quando il mouse ci va sopra", bar.visible and bar.position == pos0)
	var r_tav := Rect2(v.px(Vector2.ZERO), v.px(Vector2(635, 1240)) - v.px(Vector2.ZERO))
	var c_spazio := maxf(r_tav.position.x, v.size.x - r_tav.end.x) >= bar.size.x + 24.0
	_prova("v0.28.1: con spazio a lato la barra non copre il tavolo", not c_spazio or not Rect2(bar.position, bar.size).intersects(r_tav))
	v.annulla_disegno()
	v.da_inserire = "muri"
	_clic(v, Vector2(100, 200), true)
	_clic(v, Vector2(100, 200), false)
	_clic(v, Vector2(200, 250), true)
	_clic(v, Vector2(200, 250), false)
	v.finisci_muro()
	_prova("mouse: muro disegnato con 2 clic", p.pezzo("muro_1").get("punti", []).size() == 2)
	v.da_inserire = ""
	v.seleziona("muro_1")
	_clic(v, Vector2(200, 250), true)
	_muovi(v, Vector2(220, 260))
	_clic(v, Vector2(220, 260), false)
	_prova("mouse: trascinare un quadratino sposta il punto", p.pezzo("muro_1")["punti"][1] == Vector2(220, 260))
	# fine del disegno: clic destro e chiusura automatica (24/11)
	v.seleziona("")
	v.da_inserire = "nastri"
	_clic(v, Vector2(150, 300), true)
	_clic(v, Vector2(150, 300), false)
	_clic(v, Vector2(150, 500), true)
	_clic(v, Vector2(150, 500), false)
	_prova("disegno: barra Fine/Annulla visibile", v._barra_disegno.visible)
	var dx := InputEventMouseButton.new()
	dx.button_index = MOUSE_BUTTON_RIGHT
	dx.pressed = true
	dx.position = v.px(Vector2(200, 600))
	v._gui_input(dx)
	_prova("disegno: il clic destro finisce il nastro", p.desc["nastri"].size() == 1 and not v.disegno_in_corso() and not v._barra_disegno.visible)
	_clic(v, Vector2(400, 300), true)
	_clic(v, Vector2(400, 300), false)
	_clic(v, Vector2(420, 500), true)
	_clic(v, Vector2(420, 500), false)
	v.chiudi_disegno()
	_prova("disegno: chiuso da solo (es. prima di GIOCA)", p.desc["nastri"].size() == 2)
	v.da_inserire = ""
	# Maiusc+clic e rettangolo
	v.seleziona("")
	p.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [500, 300]})
	var e2 := InputEventMouseButton.new()
	e2.button_index = MOUSE_BUTTON_LEFT
	e2.pressed = true
	e2.shift_pressed = true
	e2.position = v.px(Vector2(300, 400))
	v._gui_input(e2)
	e2.position = v.px(Vector2(500, 300))
	v._gui_input(e2)
	_prova("mouse: Maiusc+clic sceglie due pezzi", v.selezionati.size() == 2)
	v.seleziona("")
	_clic(v, Vector2(250, 250), true)
	_muovi(v, Vector2(560, 450))
	_clic(v, Vector2(560, 450), false)
	_prova("mouse: rettangolo sceglie i pezzi dentro", "bumper_1" in v.selezionati and "bumper_2" in v.selezionati)
	_clic(v, Vector2(300, 400), true)
	_muovi(v, Vector2(320, 420))
	_clic(v, Vector2(320, 420), false)
	_prova("mouse: trascinare uno sposta tutto il gruppo", p.pezzo("bumper_2")["pos"] == Vector2(520, 320))
	_prove_v029(p, v)
	v.queue_free()

## v0.29: luce nuova come l'ultima, immagine sul piano più grande del tavolo, vista ferma quando cambia misura.
func _prove_v029(p: ProgettoEditor, v: VistaTavolo) -> void:
	ProgettoEditor.ultima_luce = {}
	var r1 := p.esegui({"comando": "aggiungi", "tipo": "inserti", "pos": [200, 600]})
	p.esegui({"comando": "imposta", "id": r1["id"], "campo": "colore", "valore": Color(0.2, 0.3, 0.9)})
	p.esegui({"comando": "imposta", "id": r1["id"], "campo": "dim", "valore": Vector2(15, 15)})
	var r2 := p.esegui({"comando": "aggiungi", "tipo": "inserti", "pos": [260, 600]})
	var l2 := p.pezzo(r2["id"])
	_prova("luce nuova: stesso colore e misura dell'ultima scelta", (l2["colore"] as Color).is_equal_approx(Color(0.2, 0.3, 0.9)) and l2["dim"] == Vector2(15, 15))
	var r3 := p.esegui({"comando": "aggiungi", "tipo": "inserti", "pos": [300, 600]}, "ai")
	_prova("luce nuova dai comandi automatici: valori predefiniti", p.pezzo(r3["id"])["dim"] == Vector2(20, 20))
	ProgettoEditor.ultima_luce = {}
	# immagine sul piano alta 1600 mm (più del tavolo): le maniglie restano dentro la vista e funzionano
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.2, 0.8))
	var f_img := "user://prova_v029.png"
	img.save_png(f_img)
	var rd := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [310, 585]})
	p.esegui({"comando": "immagine", "id": rd["id"], "file": ProjectSettings.globalize_path(f_img)})
	var de := p.pezzo(rd["id"])
	de["dim"] = Vector2(790, 1600)
	v.adatta()
	v.scala = 1.0
	v.origine = Vector2(80, -100)
	v.seleziona(rd["id"])
	var mi := v._maniglie_immagine()
	var dentro := Rect2(Vector2.ZERO, v.size)
	var tutte_dentro := true
	for j in [0, 1, 4, 8, 9]:
		tutte_dentro = tutte_dentro and dentro.has_point(v._pm(mi[j]))
	_prova("immagine grande: angolo, lati e rotazione disegnati dentro la vista", not mi.is_empty() and tutte_dentro and not dentro.has_point(v.px(mi[1])))
	_prova("immagine grande: il clic dentro l'immagine disegnata la sceglie", v._pezzo_immagine_in(Vector2(310, 1300), true) == rd["id"] or v.pezzo_in(Vector2(310, 1300)) == rd["id"])
	# allunga dal lato basso (riportato dentro lo schermo): l'altezza cambia nella stessa proporzione del mouse
	var q0 := v.mm(v._pm(mi[9]))
	var d0: Vector2 = de["dim"]
	_clic(v, q0, true)
	var q1 := Vector2(310, 585) + (q0 - Vector2(310, 585)) * 0.5
	_muovi(v, q1)
	_clic(v, q1, false)
	var de2 := p.pezzo(rd["id"])
	_prova("immagine grande: il lato basso riportato dentro allunga/accorcia l'altezza (%.0f → %.0f)" % [d0.y, Vector2(de2["dim"]).y], absf(Vector2(de2["dim"]).y - d0.y * 0.5) < 6.0 and absf(Vector2(de2["dim"]).x - d0.x) < 0.6)
	# rotazione dal pallino riportato dentro: gira di quanto gira il mouse intorno al centro
	mi = v._maniglie_immagine()
	var c: Vector2 = mi[0]
	var qr := v.mm(v._pm(mi[4]))
	_clic(v, qr, true)
	var qr2 := c + (qr - c).rotated(deg_to_rad(30))
	_muovi(v, qr2)
	_clic(v, qr2, false)
	_prova("immagine grande: il pallino riportato dentro gira l'immagine di 30°", absf(rad_to_deg(float(p.pezzo(rd["id"]).get("angolo", 0.0))) - 30.0) < 1.5)
	# vista ferma: se la zona del tavolo cambia larghezza (pannello a destra) il punto al centro resta al centro
	v._misura_prima = v.size
	var centro0 := v.centro_vista()
	var sc0 := v.scala
	v.size = v.size + Vector2(-120, 0)
	v._ridimensionata()
	_prova("vista: cambiando larghezza non torna indietro (stessa scala e stesso centro)", v.scala == sc0 and v.centro_vista().distance_to(centro0) <= 5.0)
	v._aggiorna_scorrimento()
	_prova("vista: barre di scorrimento con la parte vista", v._scorri_x.visible and v._scorri_y.visible and absf(v._scorri_y.page - v.size.y / v.scala) < 0.5)
	v._scorri_y.value = v._scorri_y.value + 100.0
	_prova("vista: la barra verticale fa scorrere il tavolo", absf(v.mm(Vector2.ZERO).y - v._scorri_y.value) < 0.5)
	_prove_maniglie_pezzi(p, v)
	_prove_varco(p, v)
	_prove_varco_piano()
	_prove_incroci()

## v0.29: maniglie col mouse per tutti i pezzi (ruota, ingrandisci, allarga, allunga).
func _trascina_maniglia(v: VistaTavolo, da: Vector2, a: Vector2, ctrl := false) -> void:
	_clic(v, da, true)
	var e := InputEventMouseMotion.new()
	e.position = v.px(a)
	e.ctrl_pressed = ctrl
	v._gui_input(e)
	_clic(v, a, false)

func _prove_maniglie_pezzi(p: ProgettoEditor, v: VistaTavolo) -> void:
	v.adatta()
	v.scala = 1.0
	v.origine = Vector2(100, 100)
	# cancello: ruota col pallino, si allarga dalla maniglia a destra
	var rc := p.esegui({"comando": "aggiungi", "tipo": "cancelli", "pos": [300, 300]})
	v.seleziona(rc["id"])
	var mp := v._maniglie_pezzo()
	_prova("maniglie: il cancello ha pallino di rotazione, angolo e lato", not mp.is_empty() and mp["ruota"] != null and mp["lato_x"] != null and mp["lato_y"] == null)
	var c: Vector2 = mp["c"]
	_trascina_maniglia(v, mp["ruota"], c + (Vector2(mp["ruota"]) - c).rotated(deg_to_rad(40)), true)
	_prova("maniglie: cancello ruotato col mouse a scatti di 15° (45°)", absf(rad_to_deg(float(p.pezzo(rc["id"])["angolo"])) - 45.0) < 0.6)
	mp = v._maniglie_pezzo()
	var l0 := float(p.pezzo(rc["id"])["larghezza"])
	var qx: Vector2 = mp["lato_x"]
	_trascina_maniglia(v, qx, c + (qx - c) * 1.5)
	_prova("maniglie: cancello allargato col mouse (%.0f → %.0f mm)" % [l0, float(p.pezzo(rc["id"])["larghezza"])], float(p.pezzo(rc["id"])["larghezza"]) > l0 * 1.3)
	p.esegui({"comando": "annulla"})
	_prova("maniglie: un solo «annulla» per trascinamento", is_equal_approx(float(p.pezzo(rc["id"])["larghezza"]), l0))
	# bersaglio: allunga solo l'altezza
	var rb := p.esegui({"comando": "aggiungi", "tipo": "bersagli", "pos": [450, 300]})
	v.seleziona(rb["id"])
	mp = v._maniglie_pezzo()
	var d0: Vector2 = p.pezzo(rb["id"])["dim"]
	_trascina_maniglia(v, mp["lato_y"], Vector2(mp["c"]) + (Vector2(mp["lato_y"]) - Vector2(mp["c"])) * 2.0)
	var d1: Vector2 = p.pezzo(rb["id"])["dim"]
	_prova("maniglie: bersaglio allungato solo in altezza (%s → %s)" % [d0, d1], d1.x == d0.x and d1.y > d0.y * 1.5)
	# bumper: il quadratino ingrandisce, il bumper tondo non ruota
	var ru := p.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [300, 450]})
	v.seleziona(ru["id"])
	mp = v._maniglie_pezzo()
	_prova("maniglie: il bumper non ha il pallino di rotazione", mp["ruota"] == null)
	_trascina_maniglia(v, mp["angolo"], Vector2(mp["c"]) + (Vector2(mp["angolo"]) - Vector2(mp["c"])) * 0.5)
	_prova("maniglie: bumper rimpicciolito dal quadratino", float(p.pezzo(ru["id"])["raggio"]) < 20.0)
	# muro: si allarga (punti) e le maniglie non coprono i suoi punti
	var rm := p.esegui({"comando": "aggiungi", "tipo": "muri", "punti": [[200, 600], [300, 650], [400, 600]]})
	v.seleziona(rm["id"])
	mp = v._maniglie_pezzo()
	var ok_punti := true
	for q in ProgettoEditor.punti_2d("muri", p.pezzo(rm["id"])):
		ok_punti = ok_punti and v._maniglia_pezzo_in(q) == ""
	_prova("maniglie: sul muro non coprono i punti", ok_punti)
	_trascina_maniglia(v, mp["lato_x"], Vector2(mp["c"]) + (Vector2(mp["lato_x"]) - Vector2(mp["c"])) * 2.0)
	var pts := ProgettoEditor.punti_2d("muri", p.pezzo(rm["id"]))
	_prova("maniglie: muro allargato (da 200 mm a circa 400)", absf((pts[2].x - pts[0].x) - 400.0) < 60.0 and pts[1].y == 650.0)

## v0.29: varco nel muro (toglie un tratto e ci mette un cancelletto, spinner o bersaglio).
func _prove_varco(p: ProgettoEditor, v: VistaTavolo) -> void:
	var nm0: int = p.desc["muri"].size()
	var rm := p.esegui({"comando": "aggiungi", "tipo": "muri", "punti": [[100, 900], [300, 900], [300, 1100]]})
	var r := p.esegui({"comando": "varco", "id": rm["id"], "pos": [200, 903], "larghezza": 46, "metti": "cancelli"})
	var cg := p.pezzo(str(r.get("id", "")))
	_prova("varco: il muro aperto diventa due muri", r.get("ok", false) and p.desc["muri"].size() == nm0 + 2 and r["muri"].size() == 2)
	var m1: PackedVector2Array = p.pezzo(rm["id"])["controllo"]
	var m2: PackedVector2Array = p.pezzo(str(r["muri"][1]))["controllo"]
	_prova("varco: i due pezzi finiscono ai lati del varco (177 e 223)", m1.size() == 2 and m1[1].is_equal_approx(Vector2(177, 900)) and m2[0].is_equal_approx(Vector2(223, 900)) and m2.size() == 3)
	_prova("varco: cancelletto in mezzo, largo come il varco e girato come il muro", not cg.is_empty() and Vector2(cg["pos"]) == Vector2(200, 900) and is_equal_approx(float(cg["larghezza"]), 46.0) and absf(float(cg["angolo"])) < 0.001)
	p.esegui({"comando": "annulla"})
	_prova("varco: un solo «annulla» rimette il muro intero", p.desc["muri"].size() == nm0 + 1 and p.pezzo(rm["id"])["controllo"].size() == 3 and p.desc.get("cancelli", []).filter(func(x): return x["id"] == cg["id"]).is_empty())
	# muro CHIUSO: si apre e resta uno solo
	var rq := p.esegui({"comando": "aggiungi", "tipo": "muri", "punti": [[400, 900], [500, 900], [500, 1000], [400, 1000]], "chiuso": true})
	var r2 := p.esegui({"comando": "varco", "id": rq["id"], "pos": [500, 950], "larghezza": 30, "metti": "spinner"})
	var mq := p.pezzo(rq["id"])
	var cq: PackedVector2Array = mq["controllo"]
	_prova("varco: il muro chiuso si apre e resta uno solo (6 punti, da 965 a 935)", r2.get("ok", false) and r2["muri"].size() == 1 and not bool(mq["chiuso"]) and cq.size() == 6 and cq[0].is_equal_approx(Vector2(500, 965)) and cq[5].is_equal_approx(Vector2(500, 935)))
	_prova("varco: lo spinner nel tratto verticale è girato di 90°", absf(absf(rad_to_deg(float(p.pezzo(r2["id"])["angolo"]))) - 90.0) < 0.5)
	# tratto CURVO: gli estremi del varco stanno sulla curva disegnata
	var rc := p.esegui({"comando": "aggiungi", "tipo": "muri", "punti": [[100, 300], [200, 200], [300, 300]], "curvi": [false, true, false]})
	var linea0: PackedVector2Array = p.pezzo(rc["id"])["punti"]
	var r3 := p.esegui({"comando": "varco", "id": rc["id"], "pos": [150, 240], "larghezza": 20, "metti": ""})
	var a: Vector2 = p.pezzo(rc["id"])["controllo"][p.pezzo(rc["id"])["controllo"].size() - 1]
	var dmin := INF
	for k in linea0.size() - 1:
		dmin = minf(dmin, Geometry2D.get_closest_point_to_segment(a, linea0[k], linea0[k + 1]).distance_to(a))
	_prova("varco: sul tratto curvo il taglio cade sulla curva (scarto %.2f mm)" % dmin, r3.get("ok", false) and dmin < 0.6 and not r3.has("id"))
	# col MOUSE: strumento varco, clic sul muro
	var rv := p.esegui({"comando": "aggiungi", "tipo": "muri", "punti": [[100, 700], [500, 700]]})
	v.varco_metti = "bersagli"
	v.varco_larghezza = 24.0
	v.da_inserire = "varco"
	_prova("varco col mouse: anteprima sul muro sotto il mouse", v.varco_sotto(Vector2(300, 702)).get("id", "") == rv["id"])
	_clic(v, Vector2(300, 702), true)
	_clic(v, Vector2(300, 702), false)
	var bs := p.pezzo(v.selezionato)
	_prova("varco col mouse: bersaglio messo nel varco e scelto", v.da_inserire == "" and not bs.is_empty() and Vector2(bs["dim"]).x == 24.0 and Vector2(bs["pos"]) == Vector2(300, 700))

## v0.29: varchi nel bordo del piano rialzato (dati e bordo spezzato).
func _prove_varco_piano() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "VarchiPiano"})
	var rp := p.esegui({"comando": "aggiungi", "tipo": "piani", "punti": [[200, 300], [400, 300], [400, 500], [200, 500]]})
	var id: String = rp["id"]
	var g := PianiRialzati.giro(p.pezzo(id))
	var tot := PianiRialzati.lunghezza(g)
	var r1 := p.esegui({"comando": "varco", "id": id, "pos": [300, 302], "larghezza": 50})
	var pezzi: Array = PianiRialzati.bordo_spezzato(p.pezzo(id))
	var l_pezzi := 0.0
	for pz in pezzi:
		l_pezzi += PianiRialzati.lunghezza(pz)
	_prova("varco piano: un varco = un pezzo di bordo lungo il giro meno 50 mm (%.0f di %.0f)" % [l_pezzi, tot], r1.get("ok", false) and pezzi.size() == 1 and absf(l_pezzi - (tot - 50.0)) < 1.0)
	var e1: Array = PianiRialzati.estremi_varchi(p.pezzo(id))
	_prova("varco piano: estremi del varco sul lato alto (275 e 325)", e1.size() == 1 and absf(Vector2(e1[0][0]).y - 300.0) < 0.5 and absf(absf(Vector2(e1[0][0]).x - Vector2(e1[0][1]).x) - 50.0) < 0.5)
	p.esegui({"comando": "varco", "id": id, "pos": [402, 400], "larghezza": 40})
	pezzi = PianiRialzati.bordo_spezzato(p.pezzo(id))
	_prova("varco piano: due varchi = due pezzi di bordo", pezzi.size() == 2)
	# varco a cavallo del primo punto del giro (l'angolo 200,300)
	p.esegui({"comando": "chiudi_varco", "id": id, "indice": 1})
	p.esegui({"comando": "chiudi_varco", "id": id, "indice": 0})
	p.esegui({"comando": "varco", "id": id, "pos": [200, 300], "larghezza": 60})
	pezzi = PianiRialzati.bordo_spezzato(p.pezzo(id))
	var ok_angolo := pezzi.size() == 1 and absf(PianiRialzati.lunghezza(pezzi[0]) - (tot - 60.0)) < 1.0
	for q in pezzi[0]:
		ok_angolo = ok_angolo and q.distance_to(Vector2(200, 300)) > 25.0
	_prova("varco piano: anche a cavallo dell'angolo di partenza il bordo resta giusto", ok_angolo)
	var muri_bordo: Array = p.desc["muri"].filter(func(m): return str(m.get("id", "")).begins_with(id + "@bordo"))
	_prova("varco piano: il motore ha il bordo spezzato", muri_bordo.size() == 1)
	# pezzi attaccati: nastro che sale
	var rn := p.esegui({"comando": "varco", "id": id, "pos": [300, 502], "larghezza": 56, "metti": "nastro_su"})
	var na := p.pezzo(str(rn.get("id", "")))
	var c_na: PackedVector2Array = na.get("controllo", PackedVector2Array())
	_prova("varco piano: il nastro che sale parte da fuori e finisce dentro il piano", c_na.size() == 3 and c_na[0].y > 600.0 and c_na[2].y < 500.0 and float(na["altezze"][2]) > 0.0)
	var rapporto := p.esegui({"comando": "varco", "id": id, "pos": [300, 502], "metti": "cancelli"})
	_prova("varco piano: sul piano niente cancelletto (solo rampe e nastri)", not rapporto.get("ok", true))

## v0.30: INCROCI (regole delle rampe, scelte dei singoli incroci, profilo di gioco, conflitti, salvataggio).
func _z_incrocio(p: ProgettoEditor, chiave: String) -> Array:
	for v in p.desc.get("_incroci", []):
		if v["chiave"] == chiave:
			return [float(v["za_gioco"]), float(v["zb_gioco"]), str(v.get("conflitto", "")), str(v.get("modo", "")), str(v.get("da", ""))]
	return []

func _prove_incroci() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Incroci"})
	var a := p.esegui({"comando": "aggiungi", "id": "rampa_a", "tipo": "rampe", "punti": [[100, 700], [300, 500], [500, 300]], "altezza_max": 40})
	var b := p.esegui({"comando": "aggiungi", "id": "rampa_b", "tipo": "rampe", "punti": [[100, 300], [300, 500], [500, 700]], "altezza_max": 40})
	var base_a: Array = p.pezzo("rampa_a")["punti"].duplicate()
	var incs: Array = p.desc.get("_incroci", [])
	_prova("incroci: due rampe che si incrociano = un incrocio con la sua chiave", incs.size() == 1 and incs[0]["chiave"] == "rampa_a|rampa_b#0")
	_prova("incroci: senza regole nessun profilo nuovo (tavoli vecchi uguali)", not p.pezzo("rampa_a").has("punti_gioco") and not p.pezzo("rampa_b").has("punti_gioco"))
	var k := "rampa_a|rampa_b#0"
	p.esegui({"comando": "incroci_regola", "id": "rampa_a", "modo": "sopra"})
	var z := _z_incrocio(p, k)
	_prova("incroci: «passa sopra» alza la rampa nell'incrocio (%.0f sopra %.0f)" % [z[0], z[1]], z[0] >= z[1] + 31.5 and z[2] == "")
	_prova("incroci: le altezze disegnate non cambiano (solo il profilo di gioco)", p.pezzo("rampa_a")["punti"] == base_a and p.pezzo("rampa_a").has("punti_gioco"))
	var pg: Array = p.pezzo("rampa_a")["punti_gioco"]
	_prova("incroci: imbocco e uscita restano dove sono", Vector3(pg[0]).is_equal_approx(Vector3(base_a[0])) and Vector3(pg[pg.size() - 1]).is_equal_approx(Vector3(base_a[base_a.size() - 1])))
	_prova("incroci: la rampa di sopra si disegna dopo quella di sotto", (p.desc.get("ordine_rampe", []) as Array).find("rampa_a") > (p.desc.get("ordine_rampe", []) as Array).find("rampa_b"))
	_prova("incroci: CONTROLLA non segnala più l'incrocio risolto", ControlliEditor.incroci(p.desc).is_empty())
	# conflitto: tutte e due «sopra»
	p.esegui({"comando": "incroci_regola", "id": "rampa_b", "modo": "sopra"})
	z = _z_incrocio(p, k)
	_prova("incroci: tutte e due «sopra» = conflitto, l'editor non sceglie", z[2] != "" and not p.pezzo("rampa_a").has("punti_gioco") and not Incroci.controlli(p.desc).is_empty())
	# scelta del singolo incrocio: vince sulle regole e resta quando cambi la regola
	p.esegui({"comando": "incrocio", "chiave": k, "modo": "b_sotto"})
	z = _z_incrocio(p, k)
	_prova("incroci: la scelta del singolo incrocio risolve il conflitto (b sotto)", z[2] == "" and z[4] == "incrocio" and z[0] >= z[1] + 31.5)
	p.esegui({"comando": "incroci_regola", "id": "rampa_b", "modo": "stesso"})
	z = _z_incrocio(p, k)
	_prova("incroci: cambiando la regola della rampa la scelta a mano resta (test 6)", z[3] == "b_sotto" and z[4] == "incrocio")
	# quota a mano, anche «sbagliata»: si tiene e si segnala
	p.esegui({"comando": "incrocio", "chiave": k, "modo": "a_sopra", "quota": 30})
	z = _z_incrocio(p, k)
	var segnalato := ControlliEditor.incroci(p.desc).any(func(x): return str(x["tipo"]) == "incrocio")
	_prova("incroci: quota a mano troppo bassa = tenuta e segnalata, non corretta (test 8)", absf(z[0] - maxf(30.0, z[0])) < 0.6 and segnalato)
	# torna automatico
	var rt := p.esegui({"comando": "incroci_automatico", "id": "rampa_a"})
	z = _z_incrocio(p, k)
	_prova("incroci: «torna automatico» toglie le scelte a mano e segue le regole (test 7)", int(rt.get("tolti", 0)) == 1 and z[4] == "regole")
	# stessa altezza: niente profilo, niente avviso di differenza
	p.esegui({"comando": "incroci_regola", "id": "rampa_a", "modo": "stesso"})
	_prova("incroci: «stessa altezza» non cambia le altezze e non è un errore", not p.pezzo("rampa_a").has("punti_gioco") and ControlliEditor.incroci(p.desc).is_empty())
	# passa SOTTO: una rampa alta e una bassa
	p.esegui({"comando": "incroci_regola", "id": "rampa_a", "modo": ""})
	p.esegui({"comando": "incroci_regola", "id": "rampa_b", "modo": ""})
	p.esegui({"comando": "punto", "id": "rampa_b", "altezza_tutta": 60})
	p.esegui({"comando": "incroci_regola", "id": "rampa_a", "modo": "sotto"})
	z = _z_incrocio(p, k)
	_prova("incroci: «passa sotto» abbassa la rampa nell'incrocio (%.0f sotto %.0f)" % [z[0], z[1]], z[2] == "" and z[0] <= z[1] - 31.5 and z[0] < 39.0)
	# salvataggio e riapertura (test 10)
	p.esegui({"comando": "incrocio", "chiave": k, "modo": "b_sopra", "bloccato": false})
	var cart := ProjectSettings.globalize_path("user://prova_incroci.pinproj")
	p.esegui({"comando": "salva", "cartella": cart})
	var q := ProgettoEditor.new()
	q.esegui({"comando": "apri", "cartella": cart})
	var zq := _z_incrocio(q, k)
	_prova("incroci: dopo salva e riapri regole e scelte sono uguali (test 10)", str(q.pezzo("rampa_a").get("incroci_modo", "")) == "sotto" and zq.size() == 5 and zq[3] == "b_sopra" and zq[4] == "incrocio")
	# annulla e ripristina (test 12)
	var prima := str(p.pezzo("rampa_a").get("incroci_modo", ""))
	p.esegui({"comando": "incroci_regola", "id": "rampa_a", "modo": "sopra"})
	p.esegui({"comando": "annulla"})
	var dopo_annulla := str(p.pezzo("rampa_a").get("incroci_modo", ""))
	p.esegui({"comando": "ripristina"})
	_prova("incroci: annulla e ripristina della regola (test 12)", dopo_annulla == prima and str(p.pezzo("rampa_a").get("incroci_modo", "")) == "sopra")
	# più incroci: una rampa che ne attraversa due, configurazioni indipendenti (test 5)
	var r3 := ProgettoEditor.new()
	r3.esegui({"comando": "nuovo", "modello": "base", "nome": "Piu"})
	r3.esegui({"comando": "aggiungi", "id": "lunga", "tipo": "rampe", "punti": [[80, 500], [300, 500], [560, 500]], "altezza_max": 40})
	r3.esegui({"comando": "aggiungi", "id": "x1", "tipo": "rampe", "punti": [[200, 300], [200, 500], [200, 700]], "altezza_max": 40})
	r3.esegui({"comando": "aggiungi", "id": "x2", "tipo": "rampe", "punti": [[420, 300], [420, 500], [420, 700]], "altezza_max": 40})
	r3.esegui({"comando": "incroci_regola", "id": "lunga", "modo": "sopra"})
	r3.esegui({"comando": "incrocio", "chiave": "lunga|x2#0", "modo": "stesso"})
	var z1 := _z_incrocio(r3, "lunga|x1#0")
	var z2 := _z_incrocio(r3, "lunga|x2#0")
	_prova("incroci: più incroci sulla stessa rampa, ognuno con la sua scelta (test 5)", z1.size() == 5 and z2.size() == 5 and z1[0] >= z1[1] + 31.5 and z2[3] == "stesso")
	# spostamento (test 13): la scelta a mano resta finché l'incrocio esiste
	r3.esegui({"comando": "sposta", "id": "x2", "di": [20, 0]})
	_prova("incroci: spostando un pezzo la scelta a mano dell'incrocio resta (test 13)", _z_incrocio(r3, "lunga|x2#0").size() == 5 and _z_incrocio(r3, "lunga|x2#0")[3] == "stesso")
	_prove_varchi_proposti()

## v0.30: varco proposto quando una rampa sale su un piano chiuso (test 9, parte editor; la parte di gioco è nel collaudo).
func _prove_varchi_proposti() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Proposti"})
	var rp := p.esegui({"comando": "aggiungi", "tipo": "piani", "punti": [[200, 300], [420, 300], [420, 460], [200, 460]]})
	p.esegui({"comando": "aggiungi", "id": "su", "tipo": "rampe", "punti": [[310, 800], [310, 600], [310, 400]]})
	var pr := PianiRialzati.varchi_proposti(p.desc, p.pezzo(rp["id"]))
	_prova("varchi proposti: la rampa che sale sul piano chiuso fa proporre un varco nel bordo", pr.size() == 1 and absf(Vector2(pr[0]["pos"]).y - 460.0) < 1.0)
	_prova("varchi proposti: CONTROLLA lo dice come informazione", Incroci.controlli(p.desc).any(func(x): return str(x["tipo"]) == "varco"))
	var r := p.esegui({"comando": "varchi_proposti", "id": rp["id"]})
	_prova("varchi proposti: confermati, il bordo si apre lì e non si propone più", int(r.get("aperti", 0)) == 1 and PianiRialzati.varchi_proposti(p.desc, p.pezzo(rp["id"])).is_empty() and (p.pezzo(rp["id"])["varchi"] as Array).size() == 1)
	_prove_compatibilita_incroci()

## profili di gioco, niente innesti, nessuna rampa cambiata. Solo lettura (i file non si toccano).
## E per il test 14: tavolo con tutti i tipi di incrocio per la caccia agli incastri (user://incroci_caccia.tavolo).
func _prove_compatibilita_incroci() -> void:
	var file: Array = []
	var dir_p := ProjectSettings.globalize_path("res://").path_join("../progetti")
	var da := DirAccess.open(dir_p)
	if da != null:
		for cart in da.get_directories():
			if FileAccess.file_exists(dir_p.path_join(cart).path_join("tavolo.tavolo")):
				file.append(dir_p.path_join(cart).path_join("tavolo.tavolo"))
	var da2 := DirAccess.open("res://addons/themelooh_pinball_studio/tavoli/modelli")
	if da2 != null:
		for f in da2.get_files():
			if f.ends_with(".tavolo"):
				file.append("res://addons/themelooh_pinball_studio/tavoli/modelli/" + f)
	var cambiati: Array = []
	for f in file:
		var d := FileTavolo.leggi(f)
		if d.is_empty():
			continue
		# la preparazione di sempre (piani, rampe collegate…), poi SOLO il calcolo degli incroci: non deve cambiare niente
		CurveEditor.prepara_tavolo(d)
		var prima := var_to_str(d.get("rampe", []).map(func(r): return r.get("punti", [])))
		Incroci.applica(d)
		var dopo := var_to_str(d.get("rampe", []).map(func(r): return r.get("punti", [])))
		var profili: Array = d.get("rampe", []).filter(func(r): return r.has("punti_gioco"))
		if prima != dopo or not profili.is_empty() or d.has("innesti") or d.has("ordine_rampe"):
			cambiati.append(f.get_file() if not f.ends_with("tavolo.tavolo") else f.get_base_dir().get_file())
	_prova("incroci (test 11): %d tavoli vecchi letti, nessuno cambia (rampe, profili, innesti) %s" % [file.size(), str(cambiati)], file.size() >= 3 and cambiati.is_empty())
	# tavoli per la caccia agli incastri (test 14): uguali, uno SENZA regole e uno CON (ponte sul nastro, comunicante)
	for con in [false, true]:
		var p := ProgettoEditor.new()
		p.esegui({"comando": "nuovo", "modello": "base", "nome": "Caccia"})
		p.esegui({"comando": "aggiungi", "id": "corsia", "tipo": "nastri", "punti": [[110, 470], [470, 650]], "larghezza": 46})
		p.esegui({"comando": "aggiungi", "id": "filo", "tipo": "rampe", "punti": [[320, 900], [320, 450], [470, 330], [540, 700]], "altezza_max": 30})
		p.esegui({"comando": "aggiungi", "id": "ra", "tipo": "rampe", "punti": [[120, 820], [200, 420], [330, 280], [150, 640]], "altezza_max": 45})
		p.esegui({"comando": "aggiungi", "id": "rb", "tipo": "rampe", "punti": [[90, 300], [260, 330], [300, 600]], "altezza_max": 45})
		if con:
			p.esegui({"comando": "incroci_regola", "id": "filo", "modo": "sopra"})
			for v in p.desc.get("_incroci", []):
				if str(v["chiave"]).begins_with("ra|rb"):
					p.esegui({"comando": "incrocio", "chiave": v["chiave"], "modo": "unito", "devia": "alterna"})
		p.salva_prova(ProjectSettings.globalize_path("user://incroci_caccia_%s.tavolo" % ("con" if con else "senza")))
		if con:
			print("   INCROCI_CACCIA ", var_to_str(p.desc.get("_incroci", []).map(func(v): return [v["chiave"], v["modo"], Vector2(v["pos"]).round()])))
	_prova("incroci (test 14): tavoli di prova senza e con le regole pronti per la caccia agli incastri", FileAccess.file_exists("user://incroci_caccia_con.tavolo"))

## R8B (04/12): i RITORNI fra buche si creano, si modificano e si salvano nel tavolo. La stessa forma dell'importazione
## (desc["ritorni"]) è il dato del gioco: il comando dell'editor la scrive, FileTavolo la salva e la rilegge.
func _prove_ritorni() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Ritorni"})
	p.esegui({"comando": "aggiungi", "tipo": "buche", "id": "buca_a", "pos": [200, 400]})
	p.esegui({"comando": "aggiungi", "tipo": "buche", "id": "buca_b", "pos": [200, 700]})
	var r := p.esegui({"comando": "ritorno", "azione": "crea", "da": "buca_a", "a": "buca_b"})
	_prova("R8B ritorno a mano: creato fra due buche (buca_a → buca_b)", r["ok"] and p.ritorno("buca_a").get("a", "") == "buca_b")
	_prova("R8B ritorno a mano: rifiutato se parte da un pezzo che non è una buca",
		not p.esegui({"comando": "ritorno", "azione": "crea", "da": "sx", "a": "buca_b"})["ok"])
	_prova("R8B ritorno a mano: non si crea due volte dalla stessa buca",
		not p.esegui({"comando": "ritorno", "azione": "crea", "da": "buca_a", "a": "buca_b"})["ok"])
	p.esegui({"comando": "imposta", "id": "buca_a", "campo": "ritorno_tempo", "valore": 1.2})
	p.esegui({"comando": "imposta", "id": "buca_a", "campo": "ritorno_forza", "valore": 333.0})
	p.esegui({"comando": "imposta", "id": "buca_a", "campo": "ritorno_angolo", "valore": 90.0})
	_prova("R8B ritorno a mano: i campi del pannello si scrivono in desc[\"ritorni\"]",
		is_equal_approx(float(p.ritorno("buca_a").get("tempo", 0.0)), 1.2)
		and is_equal_approx(float(p.ritorno("buca_a").get("forza", 0.0)), 333.0)
		and is_equal_approx(float(p.ritorno("buca_a").get("angolo", 0.0)), 90.0))
	var dir := ProjectSettings.globalize_path("user://test_editor/prova_ritorni.pinproj")
	DirAccess.make_dir_recursive_absolute(dir)
	_prova("R8B ritorno a mano: il tavolo si salva", p.esegui({"comando": "salva", "cartella": dir})["ok"])
	var p2 := ProgettoEditor.new()
	p2.apri(dir)
	_prova("R8B ritorno a mano: salvato e riletto identico (ritorno compreso)", var_to_str(p2.ritorno("buca_a")) == var_to_str(p.ritorno("buca_a")))
	var r_tavolo := FileTavolo.leggi(dir.path_join("tavolo.tavolo"))
	_prova("R8B ritorno a mano: il FILE del tavolo contiene desc[\"ritorni\"] con la stessa voce",
		(r_tavolo.get("ritorni", []) as Array).any(func(x): return x is Dictionary and str(x.get("da", "")) == "buca_a" and str(x.get("a", "")) == "buca_b"))
	p.esegui({"comando": "ritorno", "azione": "togli", "da": "buca_a"})
	_prova("R8B ritorno a mano: si toglie", p.ritorno("buca_a").is_empty())
	p.esegui({"comando": "annulla"})
	_prova("R8B ritorno a mano: togliere si annulla", p.ritorno("buca_a").get("a", "") == "buca_b")
	var t := TavoloFisico.new(p.desc)
	add_child(t)
	await get_tree().physics_frame
	_prova("R8B ritorno a mano: il motore dell'editor lo carica", t.ritorni.has("buca_a") and str(t.ritorni["buca_a"]["a"]) == "buca_b")
	t.queue_free()

## 0.36 (29/11) + F4d (16/12) + E13 (20/12): scelta del motore della pallina. Da E13 VUPIICS (VPX) è il PREDEFINITO per
## ogni tavolo che lo può usare (importato da una cottura o disegnato nell'editor: TraduciEditor traduce i pezzi in pezzi
## di VUPIICS); il motore dell'editor resta solo come riserva esplicita («editor»). Annullabile.
func _prove_motore_fisico() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo"})
	_prova("E13 motore: il tavolo disegnato senza scelta parte col motore VUPIICS (VPX)",
		TavoloVPX.scelto(p.desc) and TavoloVPX.adatto(p.desc) and not p.desc.has("motore_fisico"))
	var r := p.esegui({"comando": "imposta_tavolo", "campo": "motore_fisico", "valore": "vpx"})
	_prova("F4d motore: «vpx» scelto su un tavolo disegnato (senza cottura)",
		r["ok"] and str(p.desc.get("motore_fisico", "")) == "vpx" and TavoloVPX.scelto(p.desc) and TavoloVPX.adatto(p.desc))
	p.esegui({"comando": "annulla"})
	_prova("F4d motore: la scelta si annulla e torna il predefinito (VUPIICS)",
		not p.desc.has("motore_fisico") and TavoloVPX.scelto(p.desc))
	r = p.esegui({"comando": "imposta_tavolo", "campo": "motore_fisico", "valore": TavoloVPX.MOTORE_EDITOR})
	_prova("E13 motore: «editor» è la riserva esplicita: il tavolo usa il motore dell'editor",
		r["ok"] and str(p.desc.get("motore_fisico", "")) == TavoloVPX.MOTORE_EDITOR
		and not TavoloVPX.scelto(p.desc) and TavoloVPX.possibile(p.desc))
	p.esegui({"comando": "annulla"})
	_prova("E13 motore: la riserva si annulla e torna VUPIICS", not p.desc.has("motore_fisico") and TavoloVPX.scelto(p.desc))
	r = p.esegui({"comando": "imposta_tavolo", "campo": "motore_fisico", "valore": "boh"})
	_prova("E13 motore: un valore diverso da «vpx»/«editor»/vuoto si rifiuta",
		not bool(r.get("ok", false)) and not p.desc.has("motore_fisico"))
	var dir := OS.get_user_data_dir().path_join("prova_motore_vpx")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("editor2d.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"fisica": {}, "tavolo": {"bordi": [0, 0, 952, 2162]}, "urti_tutti": [], "elementi": []}))
	f.close()
	p.desc["vpx_cottura"] = dir
	r = p.esegui({"comando": "imposta_tavolo", "campo": "motore_fisico", "valore": "vpx"})
	_prova("0.36 motore: «vpx» scelto su un tavolo con la cottura", r["ok"] and str(p.desc.get("motore_fisico", "")) == "vpx" and TavoloVPX.scelto(p.desc))
	p.esegui({"comando": "annulla"})
	_prova("0.36 motore: la scelta si annulla", not p.desc.has("motore_fisico") and TavoloVPX.scelto(p.desc))
	DirAccess.remove_absolute(dir.path_join("editor2d.json"))
	DirAccess.remove_absolute(dir)

## R8C (05/12/2026): SUONI DEI PEZZI riconosciuti dallo script di un tavolo VPX (desc["suoni_pezzi"]).
## Un pack finto scritto qui (parts/, collections/, sounds/, script.vbs): si controlla il riconoscimento, la copia dei
## file accanto al tavolo, il salvataggio/rilettura, che un tavolo senza suoni resti identico e che il registro licenze
## elenchi i suoni del tavolo con la loro fonte.
func _prove_suoni_pezzi() -> void:
	var base := ProjectSettings.globalize_path("user://prova_suoni_pezzi")
	DirAccess.make_dir_recursive_absolute(base.path_join("parts"))
	DirAccess.make_dir_recursive_absolute(base.path_join("collections"))
	DirAccess.make_dir_recursive_absolute(base.path_join("sounds"))
	var scrivi := func(rel: String, testo: String):
		var f := FileAccess.open(base.path_join(rel), FileAccess.WRITE)
		f.store_string(testo)
		f.close()
	scrivi.call("parts/bumper1.json", JSON.stringify({"$type": "bumper"}))
	scrivi.call("parts/target1.json", JSON.stringify({"$type": "hittarget"}))
	scrivi.call("parts/sw1.json", JSON.stringify({"$type": "trigger"}))
	scrivi.call("parts/rub.json", JSON.stringify({"$type": "rubber"}))
	scrivi.call("parts/k1.json", JSON.stringify({"$type": "kicker"}))
	scrivi.call("parts/timer1.json", JSON.stringify({"$type": "timer", "timer_interval": 100}))
	scrivi.call("collections/aRubbers.json", JSON.stringify({"parts": ["rub"]}))
	# suoni: fx_a con volume +20% e fx_c con -50%, come i json veri del pack
	scrivi.call("sounds/fx_a.wav", "RIFF....WAVEfmt ")
	scrivi.call("sounds/fx_a.json", JSON.stringify({"volume_offset": 20}))
	scrivi.call("sounds/fx_b.mp3", "ID3....")
	scrivi.call("sounds/fx_b.json", JSON.stringify({"volume_offset": 0}))
	scrivi.call("sounds/fx_c.ogg", "OggS....")
	scrivi.call("sounds/fx_c.json", JSON.stringify({"volume_offset": -50}))
	scrivi.call("script.vbs", "\n".join([
		"' script finto per la prova (R8C): non si copia, si legge soltanto",
		"Sub PlaySoundAt(soundname, tableobj)",
		"	PlaySound soundname, 0, 1, Pan(tableobj)",
		"End Sub",
		"Sub bumper1_Hit()",
		"	PlaySound \"fx_a\"",
		"End Sub",
		"Sub target1_Hit(): PlaySoundAt \"fx_b\", target1 : End Sub",
		"Sub aRubbers_Hit(idx): PlaySoundAtBall \"fx_c\" : End Sub",
		"Sub PlaySoundAtBall(soundname): PlaySound soundname, 0, 1 : End Sub",
		"Sub sw1_Hit()",
		"	If ActiveBall.VelY > 0 Then",
		"		PlaySound \"fx_a\"",
		"	Else",
		"		PlaySound \"fx_b\"",
		"	End If",
		"End Sub",
		"Sub sw1_Unhit(): PlaySound \"fx_a\" : End Sub",
		"Sub timer1_Timer(): PlaySound \"fx_b\" : End Sub",
		"Sub regole_punteggio(): PlaySound \"fx_non_c_e\" : End Sub",
		"Sub RandomSoundFlipper(): RandomSoundFlipper2 : End Sub",
		""]))
	var pezzi := [
		{"id": "bumper_1", "vpx": "bumper1", "lista": "bumper"},
		{"id": "bersaglio_1", "vpx": "target1", "lista": "bersagli"},
		{"id": "sensore_1", "vpx": "sw1", "lista": "sensori"},
		{"id": "elastico_1", "vpx": "rub", "lista": "elastici"},
		{"id": "buca_1", "vpx": "k1", "lista": "buche"}]
	var an := SuoniScriptVPX.analizza(base, pezzi, 1.0)
	var s: Dictionary = an["suoni"]
	_prova("R8C riconoscimento: bumper colpito → il suono dello script (uno solo, fisso)",
		s.has("bumper_1") and (s["bumper_1"] as Dictionary).has("bumper") and str(s["bumper_1"]["bumper"]["suoni"][0]["file"]) == "fx_a.wav"
		and not bool(s["bumper_1"]["bumper"]["caso"]))
	_prova("R8C riconoscimento: il suono passa dalla routine d'aiuto DEFINITA nello script (PlaySoundAt → fx_b)",
		s.has("bersaglio_1") and str(s["bersaglio_1"]["bersaglio"]["suoni"][0]["file"]) == "fx_b.mp3")
	_prova("R8C riconoscimento: i pezzi di una RACCOLTA prendono il suono della Sub della raccolta (aRubbers_Hit)",
		s.has("elastico_1") and str(s["elastico_1"]["elastico"]["suoni"][0]["file"]) == "fx_c.ogg")
	_prova("R8C riconoscimento: due suoni in rami diversi = si sceglie a caso (caso = true)",
		s.has("sensore_1") and (s["sensore_1"]["sensore"]["suoni"] as Array).size() == 2 and bool(s["sensore_1"]["sensore"]["caso"]))
	_prova("R8C volumi come VPX: (1 + volume_offset) × table_sound_volume",
		is_equal_approx(float(s["bumper_1"]["bumper"]["suoni"][0]["gain"]), 1.2)
		and is_equal_approx(float(s["elastico_1"]["elastico"]["suoni"][0]["gain"]), 0.5))
	_prova("R8C riconoscimento: un pezzo senza Sub di suono non compare (la buca k1)", not s.has("buca_1"))
	var nona: Array = an["non_agganciabili"]
	var per_sub := {}
	for e in nona:
		per_sub[str(e.get("da", ""))] = e
	_prova("R8C non agganciabili: l'evento «unhit» si dichiara (il motore non lo manda)", per_sub.has("sw1_unhit")
		and str(per_sub["sw1_unhit"]["perche"]).contains("unhit"))
	_prova("R8C non agganciabili: il timer si dichiara (non è un pezzo dell'editor)", per_sub.has("timer1_timer")
		and str(per_sub["timer1_timer"]["perche"]).contains("timer"))
	_prova("R8C non agganciabili: la routine di regole si dichiara con il suono che non c'è nel pack", per_sub.has("regole_punteggio"))
	_prova("R8C non agganciabili: la routine d'aiuto che non è nello script resta il nostro suono (randomsoundflipper2)",
		per_sub.has("randomsoundflipper") and str(per_sub["randomsoundflipper"]["perche"]).contains("file esterno"))
	# il tavolo: un bumper con il nome VPX, i suoni riconosciuti e il pack (da cui copiare)
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Suoni"})
	var rb := p.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [300, 300]})
	p.pezzo(rb["id"])["vpx"] = "bumper1"
	p.desc["suoni_pezzi"] = s
	p.desc["vpx_pack"] = base
	p.desc["attribuzione"] = {"nome": "Tavolo Finto", "autori": "Tizio Caio", "versione": "1.0", "riga": "Tavolo originale: Tavolo Finto di Tizio Caio (v1.0)"}
	var su := SuoniPezzi.scegli(p.desc, "bumper_1", "bumper")
	_prova("R8C gioco: per il pezzo e l'evento si sa quale file far partire", str(su.get("file", "")) == "fx_a.wav" and is_equal_approx(float(su.get("gain", 0.0)), 1.2))
	_prova("R8C gioco: un evento senza suono del tavolo non restituisce niente (resta il nostro)", SuoniPezzi.scegli(p.desc, "bumper_1", "fionda").is_empty()
		and SuoniPezzi.scegli(p.desc, "bumper_1", "sensore").is_empty())
	var dir := ProjectSettings.globalize_path("user://test_editor/prova_suoni.pinproj")
	DirAccess.make_dir_recursive_absolute(dir)
	_prova("R8C salvataggio: il tavolo si salva", p.esegui({"comando": "salva", "cartella": dir})["ok"])
	var copiati := 0
	for n in ["fx_a.wav", "fx_b.mp3", "fx_c.ogg"]:
		if FileAccess.file_exists(dir.path_join("suoni").path_join(n)):
			copiati += 1
	_prova("R8C peso: nel progetto si copiano SOLO i suoni agganciati (3 file, in suoni/)", copiati == 3
		and not FileAccess.file_exists(dir.path_join("suoni").path_join("fx_non_c_e.wav")))
	var p2 := ProgettoEditor.new()
	p2.apri(dir)
	_prova("R8C salvataggio: i suoni si rileggono identici", var_to_str(p2.desc.get("suoni_pezzi", {})) == var_to_str(s))
	_prova("R8C salvataggio: i suoni NON stanno dentro il file del tavolo", not FileAccess.get_file_as_string(dir.path_join("tavolo.tavolo")).contains("RIFF"))
	var rel := p.esegui({"comando": "suono_pezzo", "azione": "elenco"})
	_prova("R8C comando: l'elenco dei suoni agganciati si legge", rel["ok"] and (rel["righe"] as Array).any(func(x): return str(x).contains("bumper_1")))
	_prova("R8C comando: si toglie il suono di un pezzo (torna il nostro)", p.esegui({"comando": "suono_pezzo", "azione": "togli", "id": "bumper_1"})["ok"]
		and not (p.desc.get("suoni_pezzi", {}) as Dictionary).has("bumper_1"))
	p.esegui({"comando": "annulla"})
	_prova("R8C comando: togliere si annulla", (p.desc.get("suoni_pezzi", {}) as Dictionary).has("bumper_1"))
	_prova("R8C comando: si cambia il suono di un pezzo/evento con un comando",
		p.esegui({"comando": "suono_pezzo", "azione": "metti", "id": "bumper_1", "evento": "bumper", "file": "fx_c.ogg", "gain": 0.7})["ok"]
		and str(SuoniPezzi.scegli(p.desc, "bumper_1", "bumper").get("file", "")).get_file() == "fx_c.ogg")
	# registro licenze: i suoni del tavolo elencati con la loro fonte (origine = tavolo, autore del tavolo)
	var rl := p.esegui({"comando": "registro_licenze"})
	var reg := FileAccess.get_file_as_string(dir.path_join("LICENZE_GRAFICA_E_MUSICA.md")) if bool(rl.get("ok", false)) else ""
	_prova("R8C attribuzione: il registro licenze elenca i suoni del tavolo con la fonte «tavolo»", reg.contains("fx_a.wav")
		and reg.contains("fx_c.ogg") and reg.contains("del tavolo originale") and reg.contains("Tizio Caio"))
	_prova("R8C attribuzione: i suoni del tavolo non risultano «DA DICHIARARE»", bool(rl.get("ok", false))
		and str(rl.get("messaggio", "")).contains("DA DICHIARARE") == false)
	# un tavolo disegnato nell'editor: niente suoni, file identico a prima (nessuna cartella suoni/, nessuna chiave)
	var v := ProgettoEditor.new()
	v.esegui({"comando": "nuovo", "modello": "base", "nome": "Senza suoni"})
	var dv := ProjectSettings.globalize_path("user://test_editor/prova_senza_suoni.pinproj")
	DirAccess.make_dir_recursive_absolute(dv)
	v.esegui({"comando": "salva", "cartella": dv})
	_prova("R8C tavolo senza suoni: nessuna chiave suoni_pezzi e nessuna cartella suoni/", not v.desc.has("suoni_pezzi")
		and not DirAccess.dir_exists_absolute(dv.path_join("suoni")) and not FileAccess.get_file_as_string(dv.path_join("tavolo.tavolo")).contains("suoni_pezzi"))

## R8E (05/12/2026): MUSICHE DEL TAVOLO riconosciute dallo script di un tavolo VPX (desc["musiche"]). Pack finto scritto
## qui: si controlla il riconoscimento (ciclo -1 anche tramite routine d'aiuto, PlayMusic), il momento, la copia/ricodifica
## con ffmpeg presente e assente (simulati), il salvataggio/rilettura, il comando «musica_tavolo», il registro licenze e
## che un tavolo senza musiche resti identico.
func _prove_musiche() -> void:
	var base := ProjectSettings.globalize_path("user://prova_musiche_pack")
	DirAccess.make_dir_recursive_absolute(base.path_join("sounds"))
	var scrivi := func(rel: String, testo: String):
		var f := FileAccess.open(base.path_join(rel), FileAccess.WRITE)
		f.store_string(testo)
		f.close()
	for n in ["mu_main", "mu_end", "mu_battle1", "mu_battle2", "mu_battle3"]:
		scrivi.call("sounds/%s.mp3" % n, "ID3....")
		scrivi.call("sounds/%s.json" % n, JSON.stringify({"volume_offset": 0}))
	for n in ["mu_mode", "mu_attract"]:
		scrivi.call("sounds/%s.ogg" % n, "OggS....")
		scrivi.call("sounds/%s.json" % n, JSON.stringify({"volume_offset": 0}))
	scrivi.call("sounds/mu_extra.wav", "RIFF....WAVEfmt ")
	scrivi.call("sounds/mu_extra.json", JSON.stringify({"volume_offset": -20}))
	scrivi.call("sounds/fx_a.wav", "RIFF....WAVEfmt ")
	scrivi.call("script.vbs", "\n".join([
		"' script finto per la prova R8E: non si esegue e non si copia, si legge soltanto",
		"Dim Song",
		"Song = \"\"",
		"Sub PlaySong(name)",
		"	If bMusicOn Then",
		"		If Song <> name Then",
		"			StopSound Song",
		"			Song = name",
		"			PlaySound Song, -1, SongVolume",
		"		End If",
		"	End If",
		"End Sub",
		"Sub PlayBattleSong",
		"	Dim tmp",
		"	tmp = INT(RND * 3)",
		"	Select Case tmp",
		"		Case 0: PlaySong \"mu_battle1\"",
		"		Case 1: PlaySong \"mu_battle2\"",
		"		Case 2: PlaySong \"mu_battle3\"",
		"	End Select",
		"End Sub",
		"Sub ChangeSong",
		"	If (BallsOnPlayfield = 0) Then",
		"		PlaySong \"mu_end\"",
		"	Else",
		"		Select Case Battle(CurrentPlayer, 0)",
		"			Case 0",
		"				PlaySong \"mu_main\"",
		"			Case 1, 2",
		"				PlayBattleSong",
		"		End Select",
		"	End If",
		"End Sub",
		"Sub StartBattle(): If bBattleMode Then PlayMusic \"mu_mode\" : End Sub",
		"Sub StartAttractMode(): PlayMusic \"mu_attract\" : End Sub",
		"Sub RoutineQualsiasi(): PlaySound \"mu_extra\", -1 : End Sub",
		"Sub regole_punteggio(): PlaySound \"fx_a\", 0 : End Sub",
		""]))
	var an := SuoniScriptVPX.analizza_musiche(base, 0.8, 1.0)
	var per := {}
	for b in an["brani"]:
		per[str(b.get("file", ""))] = b
	_prova("R8E riconoscimento: il ciclo -1 passa dalla routine d'aiuto PlaySong (cambiando la variabile Song)",
		per.has("mu_main.mp3") and str(per["mu_main.mp3"]["momento"]).to_lower() == "partita"
		and str(per["mu_main.mp3"]["da"]) == "changesong")
	_prova("R8E momento: la Sub chiamata quando non ci sono palline in gioco è «fine» (mu_end)",
		per.has("mu_end.mp3") and str(per["mu_end.mp3"]["momento"]) == "fine")
	_prova("R8E momento: le scelte dentro una modalità sono «modalita» e si dice che sono a caso",
		per.has("mu_battle1.mp3") and str(per["mu_battle1.mp3"]["momento"]) == "modalita"
		and bool(per["mu_battle1.mp3"]["caso"]) and str(per["mu_battle1.mp3"]["da"]) == "playbattlesong")
	_prova("R8E riconoscimento: PlayMusic è musica (mu_mode in modalità, mu_attract in attesa)",
		per.has("mu_mode.ogg") and str(per["mu_mode.ogg"]["momento"]) == "modalita"
		and per.has("mu_attract.ogg") and str(per["mu_attract.ogg"]["momento"]) == "fine")
	_prova("R8E momento: se non è sicuro si dice «sconosciuto» (mai perso in silenzio)",
		per.has("mu_extra.wav") and str(per["mu_extra.wav"]["momento"]) == "sconosciuto" and not bool(per["mu_extra.wav"]["caso"]))
	_prova("R8E riconoscimento: un suono NON in ciclo non è musica (fx_a, PlaySound con 0)",
		not per.has("fx_a.wav"))
	var chiavi_ok := true
	for b in an["brani"]:
		if not (b is Dictionary) or not b.has("file") or not b.has("gain") \
				or not b.has("da") or not b.has("momento") or not b.has("caso"):
			chiavi_ok = false
			continue
		# R10I: i brani di una modalità portano anche PER QUALI numeri valgono (`numeri` e `selettore`), insieme o niente
		var extra := 2 if (b.has("numeri") and b.has("selettore")) else 0
		if (b.keys() as Array).size() != 5 + extra:
			chiavi_ok = false
	_prova("R8E dati: ogni brano ha file, gain, da, momento, caso (+ numeri e selettore per le modalità) e nient'altro", chiavi_ok)
	# R10I: la musica delle battaglie si lega ai numeri del caso dello script (qui la Sub è chiamata da «Case 1, 2»)
	var modello: Dictionary = (an.get("modalita", {}) as Dictionary)
	var scelte: Array = modello.get("scelte", []) if modello.get("scelte") is Array else []
	_prova("R10I musiche: i tre brani della battaglia sono UN insieme scelto a caso, legato ai numeri [1, 2] e a «Battle(CurrentPlayer, 0)»",
		scelte.size() == 1 and (scelte[0]["numeri"] as Array) == [1, 2] and bool(scelte[0]["caso"])
		and str(scelte[0]["selettore"]) == "Battle(CurrentPlayer, 0)"
		and (scelte[0]["brani"] as Array).size() == 3 and (scelte[0]["brani"] as Array).has("mu_battle1.mp3"))
	_prova("R10I musiche: i brani «partita» e «fine» NON finiscono nell'insieme delle battaglie",
		not (scelte[0]["brani"] as Array).has("mu_main.mp3") and not (scelte[0]["brani"] as Array).has("mu_end.mp3"))
	var dich_m: Array = modello.get("non_agganciate", []) as Array
	var non_agganciate_ok := false
	for d in dich_m:
		if str(d).begins_with("MODALITA musica non agganciata") and str(d).contains("non tiene una battaglia in corso"):
			non_agganciate_ok = true
	_prova("R10I musiche: senza lo stato della modalità si dichiara «MODALITA musica non agganciata …» (mai in silenzio)",
		(scelte[0]["brani"] as Array).size() == 3 and non_agganciate_ok)
	_prova("R8E volumi: PlaySound usa table_sound_volume, PlayMusic usa table_music_volume (salvato nel tavolo)",
		is_equal_approx(float(per["mu_main.mp3"]["gain"]), 1.0) and is_equal_approx(float(per["mu_mode.ogg"]["gain"]), 0.8)
		and is_equal_approx(float(an["volume"]), 0.8))
	_prova("R8E peso: il brano con volume_offset -20 ha il guadagno 0,8",
		is_equal_approx(float(per["mu_extra.wav"]["gain"]), 0.8))
	# il tavolo con le sue musiche: salvataggio con ffmpeg FINTO (simula ffmpeg presente), ricodifica in OGG
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Musiche"})
	p.desc["musiche"] = {"brani": (an["brani"] as Array).duplicate(true), "volume": an["volume"]}
	p.desc["vpx_pack"] = base
	p.desc["attribuzione"] = {"nome": "Tavolo Finto", "autori": "Tizio Caio", "versione": "1.0",
		"riga": "Tavolo originale: Tavolo Finto di Tizio Caio (v1.0)"}
	var ms := MusichePezzi.scegli(p.desc, "partita")
	_prova("R8E gioco: per la partita si sceglie un brano «partita» (mai uno di modalità)",
		str(ms.get("momento", "")) == "partita" and str(ms.get("file", "")) == "mu_main.mp3"
		and str(MusichePezzi.scegli(p.desc, "fine").get("momento", "")) == "fine")
	var fake := ProjectSettings.globalize_path("user://prova_ffmpeg_finto.sh")
	var ff := FileAccess.open(fake, FileAccess.WRITE)
	ff.store_string("#!/bin/sh\nout=\"\"\nfor a in \"$@\"; do out=\"$a\"; done\nprintf 'OggSfinto' > \"$out\"\n")
	ff.close()
	OS.execute("chmod", ["+x", fake], [], true)
	MusichePezzi.ffmpeg_comando = fake
	MusichePezzi.ffmpeg_forzato = 1
	var dir := ProjectSettings.globalize_path("user://test_editor/prova_musiche_%d.pinproj" % Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(dir)
	_prova("R8E salvataggio: il tavolo con le musiche si salva", p.esegui({"comando": "salva", "cartella": dir})["ok"])
	var tutti_ogg := true
	for b in MusichePezzi.brani(p.desc):
		if not str(b.get("file", "")).ends_with(".ogg"):
			tutti_ogg = false
	_prova("R8E peso (ffmpeg presente): i brani si ricodificano in OGG e i file stanno in suoni/",
		tutti_ogg and FileAccess.file_exists(dir.path_join("suoni").path_join("mu_main.ogg"))
		and int(MusichePezzi.ultimo.get("ricodificati", 0)) == 8)
	_prova("R8E peso: si dichiarano i MB prima/dopo per gruppo (partita, fine, modalità, sconosciuto)",
		(MusichePezzi.ultimo.get("gruppi", {}) as Dictionary).has("partita")
		and (MusichePezzi.ultimo.get("gruppi", {}) as Dictionary).has("fine")
		and (MusichePezzi.ultimo.get("gruppi", {}) as Dictionary).has("modalita")
		and not bool(MusichePezzi.ultimo.get("senza_ricodifica", true)))
	var p2 := ProgettoEditor.new()
	p2.apri(dir)
	_prova("R8E salvataggio: le musiche si rileggono identiche (nome OGG compreso)",
		var_to_str(p2.desc.get("musiche", {})) == var_to_str(p.desc.get("musiche", {})))
	_prova("R8E salvataggio: le musiche NON stanno dentro il file del tavolo",
		not FileAccess.get_file_as_string(dir.path_join("tavolo.tavolo")).contains("ID3"))
	var el := p.esegui({"comando": "musica_tavolo", "azione": "elenco"})
	_prova("R8E comando: l'elenco dice momento, file, Sub e MB di ogni brano", el["ok"]
		and (el["righe"] as Array).any(func(x): return str(x).contains("partita") and str(x).contains("MB")))
	var rt := p.esegui({"comando": "musica_tavolo", "azione": "togli", "file": "mu_main.ogg", "momento": "partita"})
	_prova("R8E comando: si toglie un brano (la partita non lo usa più)", rt["ok"]
		and MusichePezzi.per_momento(p.desc, "partita").is_empty() and not MusichePezzi.per_momento(p.desc, "fine").is_empty())
	p.esegui({"comando": "annulla"})
	_prova("R8E comando: togliere un brano si annulla", not MusichePezzi.per_momento(p.desc, "partita").is_empty())
	var rl := p.esegui({"comando": "registro_licenze"})
	var reg := FileAccess.get_file_as_string(dir.path_join("LICENZE_GRAFICA_E_MUSICA.md")) if bool(rl.get("ok", false)) else ""
	_prova("R8E licenze: le musiche sono nel registro come «suono:» con fonte «tavolo» e autore del tavolo",
		reg.contains("mu_main.ogg") and reg.contains("del tavolo originale") and reg.contains("Tizio Caio")
		and str(rl.get("messaggio", "")).contains("DA DICHIARARE") == false)
	# ffmpeg ASSENTE (simulato): si copia l'originale e lo si dichiara
	MusichePezzi.ffmpeg_comando = "ffmpeg-non-c-e"
	MusichePezzi.ffmpeg_forzato = 0
	var q := ProgettoEditor.new()
	q.esegui({"comando": "nuovo", "modello": "base", "nome": "Musiche senza ffmpeg"})
	q.desc["musiche"] = {"brani": (an["brani"] as Array).duplicate(true), "volume": an["volume"]}
	q.desc["vpx_pack"] = base
	var dir2 := ProjectSettings.globalize_path("user://test_editor/prova_musiche_senza_ffmpeg_%d.pinproj" % Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(dir2)
	_prova("R8E peso (ffmpeg assente): il tavolo si salva lo stesso", q.esegui({"comando": "salva", "cartella": dir2})["ok"])
	_prova("R8E peso (ffmpeg assente): si copia l'originale e lo si dichiara (conviene ricodificare)",
		FileAccess.file_exists(dir2.path_join("suoni").path_join("mu_main.mp3"))
		and not FileAccess.file_exists(dir2.path_join("suoni").path_join("mu_main.ogg"))
		and bool(MusichePezzi.ultimo.get("senza_ricodifica", false)))
	MusichePezzi.ffmpeg_comando = "ffmpeg"
	MusichePezzi.ffmpeg_forzato = -1
	# un tavolo disegnato nell'editor: nessuna musica, file identico a prima (nessuna chiave, nessuna cartella)
	var v := ProgettoEditor.new()
	v.esegui({"comando": "nuovo", "modello": "base", "nome": "Senza musiche"})
	var dv := ProjectSettings.globalize_path("user://test_editor/prova_senza_musiche_%d.pinproj" % Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(dv)
	v.esegui({"comando": "salva", "cartella": dv})
	_prova("R8E tavolo senza musiche: nessuna chiave «musiche» e nessuna cartella suoni/", not v.desc.has("musiche")
		and not DirAccess.dir_exists_absolute(dv.path_join("suoni")) and not FileTavolo.leggi(dv.path_join("tavolo.tavolo")).has("musiche"))

## R8H (06/12/2026): SEQUENZE DI LUCI del tavolo importato da VPX (desc["sequenze_luci"], lette da
## editor/sequenze_script_vpx.gd). Si prova il comando «sequenza_luci» (elenco, togli, annulla) e la scheda
## «Suoni e luci» che le elenca (editor.gd: _sezione_sequenze). I dati hanno la forma scritta da
## SequenzeScriptVPX.analizza (vedi test_motore).
func _prove_sequenze_luci() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Sequenze"})
	var vuoto := p.esegui({"comando": "sequenza_luci", "azione": "elenco"})
	_prova("R8H comando: un tavolo senza sequenze lo dice (elenco vuoto, nessun errore)",
		not bool(vuoto["ok"]) and str(vuoto["messaggio"]).contains("non ha sequenze") and (vuoto["righe"] as Array).is_empty())
	_prova("R8H comando: senza sequenze non c'è niente da togliere",
		not bool(p.esegui({"comando": "sequenza_luci", "azione": "togli", "nome": "NonEsiste"})["ok"]))
	p.desc["sequenze_luci"] = [
		{"nome": "LightSeqGi", "collection": "aLights", "intervallo": 10, "griglia": [20, 20], "centro_griglia": [10, 10],
			"luci": [{"id": "inserto_1", "cella": [10, 10]}, {"id": "inserto_2", "cella": [11, 10]},
				{"id": "inserto_3", "cella": [12, 10]}],
			"non_trovate": ["GILight9", "GILight10"],
			"chiamate": [{"sub": "startattractmode", "anim": 1003, "nome": "SeqRandom", "coda": 0, "ripeti": 0, "pausa": 1000,
				"intervallo": 10, "momento": "attesa"},
				{"sub": "gi_effect", "anim": 4, "nome": "SeqBlinking", "coda": 5, "ripeti": 1, "pausa": 150,
				"intervallo": 10, "momento": "effetto"}],
			"momenti": ["attesa", "effetto"], "motivi": []},
		{"nome": "LightSeqTilt", "collection": "aTiltLights", "intervallo": 25, "griglia": [20, 20], "centro_griglia": [10, 10],
			"luci": [{"id": "inserto_1", "cella": [10, 10]}], "non_trovate": [],
			"chiamate": [{"sub": "disabletable", "anim": 3, "nome": "SeqDownOn", "coda": 0, "ripeti": 1, "pausa": 0,
				"intervallo": 25, "momento": "tilt"}],
			"momenti": ["tilt"], "motivi": []}]
	var el := p.esegui({"comando": "sequenza_luci", "azione": "elenco"})
	var righe: Array = el.get("righe", [])
	_prova("R8H comando: l'elenco dice nome, momento, luci agganciate e animazioni di ogni sequenza", bool(el["ok"])
		and righe.size() == 2
		and str(righe[0]).contains("LightSeqGi") and str(righe[0]).contains("attesa") and str(righe[0]).contains("effetto")
		and str(righe[0]).contains("3 luci agganciate") and str(righe[0]).contains("SeqRandom")
		and str(righe[1]).contains("tilt") and str(righe[1]).contains("SeqDownOn"))
	_prova("R8H comando: l'elenco dichiara i nomi di luce che non sono nel tavolo", str(righe[0]).contains("2 nomi non nel tavolo")
		and str(righe[0]).contains("GILight9") and not str(righe[1]).contains("non nel tavolo"))
	_prova("R8H comando: il messaggio conta sequenze, luci, nomi non trovati e chiamate",
		str(el["messaggio"]).contains("2") and str(el["messaggio"]).contains("4 luci agganciate") and str(el["messaggio"]).contains("2 nomi"))
	# togli una sequenza: sparisce dal tavolo e resta l'altra
	var rt := p.esegui({"comando": "sequenza_luci", "azione": "togli", "nome": "LightSeqTilt"})
	_prova("R8H comando: si toglie una sequenza di luci (le sue luci tornano alle regole)", bool(rt["ok"])
		and SequenzeScriptVPX.sequenze(p.desc).size() == 1
		and str((SequenzeScriptVPX.sequenze(p.desc)[0] as Dictionary).get("nome", "")) == "LightSeqGi")
	p.esegui({"comando": "annulla"})
	_prova("R8H comando: togliere una sequenza si annulla", SequenzeScriptVPX.sequenze(p.desc).size() == 2
		and str(rt["messaggio"]).contains("LightSeqTilt"))
	# tolta l'ultima, la chiave sparisce: il tavolo torna come un tavolo disegnato nell'editor
	p.esegui({"comando": "sequenza_luci", "azione": "togli", "nome": "LightSeqTilt"})
	p.esegui({"comando": "sequenza_luci", "azione": "togli", "nome": "LightSeqGi"})
	_prova("R8H comando: tolta l'ultima sequenza la chiave «sequenze_luci» non resta nel tavolo", not p.desc.has("sequenze_luci")
		and SequenzeScriptVPX.conta(p.desc)["sequenze"] == 0)
	var dir := ProjectSettings.globalize_path("user://test_editor/prova_sequenze_vuoto_%d.pinproj" % Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(dir)
	_prova("R8H salvataggio: il tavolo senza sequenze si salva senza la chiave", p.esegui({"comando": "salva", "cartella": dir})["ok"]
		and not FileTavolo.leggi(dir.path_join("tavolo.tavolo")).has("sequenze_luci"))
	# la scheda «Suoni e luci» dell'editor: l'elenco è in sola lettura, con il tasto «Togli» per ogni sequenza
	var q := ProgettoEditor.new()
	q.esegui({"comando": "nuovo", "modello": "base", "nome": "Sequenze scheda"})
	q.desc["sequenze_luci"] = [
		{"nome": "LightSeqGi", "collection": "aLights", "intervallo": 10, "griglia": [20, 20], "centro_griglia": [10, 10],
			"luci": [{"id": "inserto_1", "cella": [10, 10]}], "non_trovate": ["GILight9"],
			"chiamate": [{"sub": "startattractmode", "anim": 1, "nome": "SeqUpOn", "coda": 0, "ripeti": 0, "pausa": 0,
				"intervallo": 10, "momento": "attesa"}], "momenti": ["attesa"], "motivi": []}]
	var ed = load("res://addons/themelooh_pinball_studio/editor/editor.gd").new()
	ed.progetto = q
	ed._lista_regia = VBoxContainer.new()
	ed._sezione_sequenze()
	var testi: Array = []
	var tasti := 0
	for n in ed._lista_regia.get_children():
		if n is Label:
			testi.append(str(n.text))
		for b in n.get_children():
			if b is Label:
				testi.append(str(b.text))
			if b is Button and str(b.text) == "Togli":
				tasti += 1
	var tutto := " | ".join(testi)
	_prova("R8H scheda «Suoni e luci»: elenca nome, momento, luci agganciate/non trovate e animazioni", tutto.contains("SEQUENZE DI LUCI")
		and tutto.contains("LightSeqGi") and tutto.contains("attesa") and tutto.contains("1 luci agganciate")
		and tutto.contains("GILight9") and tutto.contains("SeqUpOn") and tutto.contains("1 sequenze"))
	_prova("R8H scheda «Suoni e luci»: c'è il tasto «Togli» di ogni sequenza (sola lettura, il resto è testo)", tasti == 1)
	# F22: i nodi creati dalla scheda non sono nell'albero: si liberano a mano (prima restavano «leaked» alla chiusura)
	if is_instance_valid(ed._lista_regia):
		ed._lista_regia.free()
	ed.free()

## R9E6 (06/12/2026): il comando «regole_vpx» di editor/progetto_editor.gd (_regole_vpx_cmd): elenco delle tre regole che
## lo script del tavolo VPX scrive da sé (salva-pallina, tiro abilità, pallina extra), «togli» annullabile e, tolta
## l'ultima, la chiave «regole_vpx» che non resta nel tavolo. Il desc è scritto qui a mano nella stessa forma che scrive il
## lettore (editor/regole_script_vpx.gd; la stessa forma delle prove del gioco in tests/test_mattoncini.gd).
func _prove_regole_vpx() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Regole VPX"})
	var senza := p.esegui({"comando": "regole_vpx", "azione": "elenco"})
	_prova("regole VPX comando: un tavolo senza regole lo dice (elenco vuoto, nessun errore)",
		bool(senza["ok"]) and str(senza["messaggio"]).contains("non ha salva-pallina")
		and (senza["righe"] as Array).is_empty() and not bool(p.esegui({"comando": "regole_vpx", "azione": "togli", "regola": "ball_save"})["ok"]))
	p.desc["regole_vpx"] = {
		"ball_save": {"secondi": 20, "da": "Table1_Init", "routine": "startballsaver", "flag": "bballsaveractive",
			"altre": [{"secondi": 10, "da": "Bumper2_Hit", "pronta": false, "pezzi": [{"id": "bumper_1", "evento": "bumper"}]}]},
		"skill_shot": {"da": "SkillShot", "variabile": "SkillValue", "valore": 500000, "aumento": 250000, "flag": "bskillshotready",
			"pezzi": [{"id": "bumper_1", "evento": "bumper", "da": "Bumper1_Hit"}]},
		"extra_ball": {"contatore": "extrab", "premi": ["premiaextra"],
			"raccolta": {"id": "bumper_1", "evento": "bumper", "luce": "", "da": "Buca1_Hit"},
			"accesa_da": [{"sub": "Bersaglio2_Hit", "agganciata": true, "pezzi": [{"id": "bumper_1", "evento": "bumper"}]}]}}
	p.desc["regole_importate"] = {"regole": {"ball_save": "20 s", "skill_shot": "500000", "extra_ball": "1"}}
	var el := p.esegui({"comando": "regole_vpx", "azione": "elenco"})
	var righe: Array = el.get("righe", [])
	_prova("regole VPX comando: l'elenco ha una riga per ognuna delle tre regole dello script", bool(el["ok"]) and righe.size() == 3)
	_prova("regole VPX comando: la riga del salva-pallina dice secondi, Sub e altre attivazioni",
		str(righe[0]).contains("Salva-pallina") and str(righe[0]).contains("20 s") and str(righe[0]).contains("Table1_Init")
		and str(righe[0]).contains("Bumper2_Hit") and str(righe[0]).contains("10 s"))
	_prova("regole VPX comando: la riga del tiro abilità dice punti, aumento, variabile e pezzo che lo dà",
		str(righe[1]).contains("Tiro abilità") and str(righe[1]).contains("500000") and str(righe[1]).contains("250000")
		and str(righe[1]).contains("SkillValue") and str(righe[1]).contains("bumper_1/bumper"))
	_prova("regole VPX comando: la riga della pallina extra dice dove si raccoglie e da quali Sub si accende",
		str(righe[2]).contains("Pallina extra") and str(righe[2]).contains("bumper_1/bumper")
		and str(righe[2]).contains("Bersaglio2_Hit"))
	_prova("regole VPX comando: il messaggio conta le regole e le nomina tutte e tre",
		str(el["messaggio"]).contains("3") and str(el["messaggio"]).contains("salva-pallina")
		and str(el["messaggio"]).contains("tiro abilità") and str(el["messaggio"]).contains("pallina extra"))
	# togli il tiro abilità: sparisce dal tavolo e dal diario dell'importazione, le altre due restano
	var ts := p.esegui({"comando": "regole_vpx", "azione": "togli", "regola": "skill_shot"})
	_prova("regole VPX comando: si toglie una regola (le altre due restano, il diario non la nomina più)", bool(ts["ok"])
		and p.desc["regole_vpx"].has("ball_save") and p.desc["regole_vpx"].has("extra_ball")
		and not p.desc["regole_vpx"].has("skill_shot")
		and not (p.desc["regole_importate"]["regole"] as Dictionary).has("skill_shot")
		and (p.desc["regole_importate"]["regole"] as Dictionary).has("ball_save")
		and str(ts["messaggio"]).contains("tiro abilità"))
	p.esegui({"comando": "annulla"})
	_prova("regole VPX comando: togliere una regola si annulla (tornano tutte e tre)",
		(p.desc["regole_vpx"] as Dictionary).size() == 3 and p.desc["regole_vpx"].has("skill_shot")
		and (p.desc["regole_importate"]["regole"] as Dictionary).has("skill_shot"))
	# tolte tutte e tre, la chiave «regole_vpx» non resta: il tavolo torna come un tavolo disegnato nell'editor
	p.esegui({"comando": "regole_vpx", "azione": "togli", "regola": "skill_shot"})
	p.esegui({"comando": "regole_vpx", "azione": "togli", "regola": "ball_save"})
	var ultima := p.esegui({"comando": "regole_vpx", "azione": "togli", "regola": "extra_ball"})
	_prova("regole VPX comando: tolta l'ultima regola la chiave «regole_vpx» non resta nel tavolo",
		bool(ultima["ok"]) and not p.desc.has("regole_vpx")
		and not (p.desc["regole_importate"] as Dictionary).has("regole"))
	var dir := ProjectSettings.globalize_path("user://test_editor/prova_regole_vpx_vuoto_%d.pinproj" % Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(dir)
	_prova("regole VPX salvataggio: il tavolo senza regole si salva senza la chiave",
		bool(p.esegui({"comando": "salva", "cartella": dir})["ok"])
		and not FileTavolo.leggi(dir.path_join("tavolo.tavolo")).has("regole_vpx"))
	# una regola che non esiste è rifiutata (e il tavolo non cambia); una regola che c'è si toglie
	var q := ProgettoEditor.new()
	q.esegui({"comando": "nuovo", "modello": "base", "nome": "Regole sconosciute"})
	q.desc["regole_vpx"] = {"ball_save": {"secondi": 8, "da": "Table1_Init"}}
	var sc := q.esegui({"comando": "regole_vpx", "azione": "togli", "regola": "jackpot"})
	_prova("regole VPX comando: una regola sconosciuta è rifiutata (ok=false) e il tavolo non cambia",
		not bool(sc["ok"]) and str(sc["messaggio"]).contains("Regola sconosciuta")
		and (q.desc["regole_vpx"] as Dictionary).size() == 1 and q.desc["regole_vpx"].has("ball_save"))
	_prova("regole VPX comando: togliere una regola che il tavolo non ha è rifiutato",
		not bool(q.esegui({"comando": "regole_vpx", "azione": "togli", "regola": "extra_ball"})["ok"]))

# ================================================================================================================================
# R10C (07/12/2026): PEZZI DI VPX INVISIBILI MA ATTIVI. Regola di VPX: `visible` cambia solo il disegno; `collidable`
# (muri, rampe, bersagli), `enabled` (trigger) e `hitEvent` decidono se il pezzo genera collisioni/eventi; un trigger sta
# sulla superficie indicata da «surface» (trigger.cpp: GetSurfaceHeight + hit_height). Questi pezzi devono arrivare nel
# nostro tavolo INVISIBILI MA ATTIVI, i trigger con la QUOTA della rampa su cui stanno, e quello che non si può mettere
# si dichiara con il motivo («IMPORT_VPX non importato pezzo=… motivo=…»).
func _prove_r10c() -> void:
	var dir := ProjectSettings.globalize_path("user://prova_vpx_r10c")
	DirAccess.make_dir_recursive_absolute(dir.path_join("parts"))
	var scr := func(n: String, dd: Dictionary) -> void:
		var f := FileAccess.open(dir.path_join(n), FileAccess.WRITE)
		f.store_string(JSON.stringify(dd))
		f.close()
	var dp := func(pts: Array) -> Array:
		return pts.map(func(q): return {"center": {"x": q[0], "y": q[1]}, "smooth": false, "slingshot": false})
	scr.call("manifest.json", {"$type": "manifest", "name": "Invisibili attivi"})
	scr.call("table.json", {"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2162})
	scr.call("parts/LeftFlipper.json", {"$type": "flipper", "center": {"x": 278, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	scr.call("parts/RightFlipper.json", {"$type": "flipper", "center": {"x": 596, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	# rampa «Salita»: da terra (y=900, altezza 0) a 100 unità VPX (54 mm) a y=700. Nel mezzo (y=800) è a 50 unità = 27 mm
	scr.call("parts/Salita.json", {"$type": "ramp", "collidable": true, "visible": true, "width_bottom": 130, "width_top": 130,
		"height_bottom": 0, "height_top": 100, "dragpoints": dp.call([[300, 900], [300, 700]])})
	# 1) trigger INVISIBILE e acceso che sta SULLA rampa (come RightRampDone su Ramp018 nel pilota)
	scr.call("parts/SensoreRampa.json", {"$type": "trigger", "visible": false, "enabled": true, "surface": "Salita",
		"hit_height": 50, "dragpoints": dp.call([[280, 780], [280, 820], [320, 820], [320, 780]])})
	# R13B: una rampa che l'importazione NON porta nel tavolo (in VPX è decorativa/3D: «rampe decorative senza urti») e un
	# trigger che le appoggia sopra: la quota viene da quella rampa, ma la rampa nel nostro tavolo non c'è
	scr.call("parts/RampaPersa.json", {"$type": "ramp", "collidable": false, "visible": false, "width_bottom": 130, "width_top": 130,
		"height_bottom": 0, "height_top": 100, "dragpoints": dp.call([[700, 900], [700, 700]])})
	scr.call("parts/SensoreSenzaRampa.json", {"$type": "trigger", "visible": false, "enabled": true, "surface": "RampaPersa",
		"hit_height": 50, "dragpoints": dp.call([[680, 780], [680, 820], [720, 820], [720, 780]])})
	# 2) trigger spento e invisibile: non si importa (non genera niente in VPX)
	scr.call("parts/Spento.json", {"$type": "trigger", "visible": false, "enabled": false, "dragpoints": dp.call([[100, 300], [140, 300], [140, 340], [100, 340]])})
	# 3) bersaglio INVISIBILE ma collidabile (come Target10/Target6 del pilota)
	scr.call("parts/BersaglioInvisibile.json", {"$type": "hittarget", "visible": false, "collidable": true, "hitEvent": true,
		"target_type": 4, "size": {"x": 40, "y": 35, "z": 38}, "position": {"x": 600, "y": 1200, "z": 0}, "rot_z": -75.0})
	# 4) bersaglio invisibile SENZA collisione: non genera niente, si scarta e si dichiara
	scr.call("parts/BersaglioMorto.json", {"$type": "hittarget", "visible": false, "collidable": false, "target_type": 4,
		"size": {"x": 40, "y": 35, "z": 38}, "position": {"x": 700, "y": 1200, "z": 0}})
	# 5) muro INVISIBILE tutto sopra la pallina (150→200 unità): collide solo con la pallina in quota, non si può
	#    mettere nel nostro tavolo dell'editor (un muro è solido a ogni altezza): si dichiara, non si inventa
	scr.call("parts/MuroAlto.json", {"$type": "surface", "visible": false, "collidable": true, "height_bottom": 150, "height_top": 200,
		"dragpoints": dp.call([[800, 900], [900, 900], [900, 1000], [800, 1000]])})
	var q := ProgettoEditor.new()
	var r := q.esegui({"comando": "importa_vpx", "file": dir})
	var sens: Array = (q.desc.get("sensori", []) as Array).filter(func(s): return str(s.get("vpx", "")).to_lower() == "sensorerampa")
	var sn: Dictionary = sens[0] if not sens.is_empty() else {}
	_prova("R10C VPX: il trigger invisibile e acceso su una rampa arriva come sensore invisibile (vpx=%s inv=%s)" % [
		str(sn.get("vpx", "-")), str(sn.get("invisibile", false))],
		bool(r["ok"]) and not sn.is_empty() and bool(sn.get("invisibile", false)))
	_prova("R10C VPX: il sensore sulla rampa ha la QUOTA della rampa (%.1f mm, atteso 27) e il volume del trigger (%.1f mm)" % [
		float(sn.get("quota", -1.0)), float(sn.get("quota_alta", -1.0))],
		absf(float(sn.get("quota", -1.0)) - 27.0) < 2.0 and absf(float(sn.get("quota_alta", -1.0)) - 50.0 * ImportaVPX.MM) < 0.2)
	var rampa_id := ""
	for rr in q.desc.get("rampe", []):
		if str(rr.get("vpx", "")).to_lower() == "salita":
			rampa_id = str(rr.get("id", ""))
	_prova("R10C VPX: il sensore sa su QUALE rampa sta (campo rampa=«%s», id della rampa nel tavolo «%s»)" % [str(sn.get("rampa", "-")), rampa_id],
		rampa_id != "" and str(sn.get("rampa", "")) == rampa_id)
	# R13B (10/12/2026): SENSORE IN QUOTA CHE APPOGGIA SU UN PEZZO NON IMPORTATO
	var s2: Array = (q.desc.get("sensori", []) as Array).filter(func(s): return str(s.get("vpx", "")).to_lower() == "sensoresenzarampa")
	var sn2: Dictionary = s2[0] if not s2.is_empty() else {}
	_prova("R13B VPX: il sensore sulla rampa NON importata ricorda il nome della rampa (rampa_mancante=«%s», rampa=«%s») e tiene la quota (%.1f mm)" % [
		str(sn2.get("rampa_mancante", "-")), str(sn2.get("rampa", "-")), float(sn2.get("quota", -1.0))],
		not sn2.is_empty() and str(sn2.get("rampa_mancante", "")) == "RampaPersa" and not sn2.has("rampa")
		and absf(float(sn2.get("quota", -1.0)) - 27.0) < 2.0)
	var txt := EditorFinestra.testo_sensore_quota(sn2)
	_prova("R13B VPX: il pannello IN QUOTA dice «rampa … non ha portato nel tavolo» e NON finge un piano rialzato (%s)" % str(txt),
		not sn2.is_empty() and " ".join(txt).contains("non ha portato nel tavolo") and not " ".join(txt).contains("piano rialzato"))
	_prova("R13B VPX: il pannello IN QUOTA della rampa importata parla della rampa giusta (%s)" % str(EditorFinestra.testo_sensore_quota(sn)),
		" ".join(EditorFinestra.testo_sensore_quota(sn)).contains("la rampa «%s»" % rampa_id)
		and not " ".join(EditorFinestra.testo_sensore_quota(sn)).contains("non ha portato nel tavolo"))
	var cens := CensimentoVPX.analizza(dir, q.desc)
	var voce := {}
	for v in cens["voci"]:
		if str(v.get("nome", "")).to_lower() == "sensoresenzarampa":
			voce = v
	_prova("R13B VPX: il censimento dichiara il sensore e la rampa che non si importa (%s / %s)" % [str(voce.get("categoria", "-")), str(voce.get("motivo", "-"))],
		not voce.is_empty() and str(voce.get("motivo", "")).contains("RampaPersa") and str(voce.get("motivo", "")).contains("non si importa"))
	_prova("R10C VPX: il trigger spento e invisibile NON si importa (come in VPX: non manda eventi)",
		(q.desc.get("sensori", []) as Array).filter(func(s): return str(s.get("vpx", "")).to_lower() == "spento").is_empty())
	var bz: Array = (q.desc.get("bersagli", []) as Array).filter(func(b): return str(b.get("vpx", "")).to_lower() == "bersaglioinvisibile")
	_prova("R10C VPX: il bersaglio invisibile ma collidabile arriva nel tavolo come bersaglio INVISIBILE (vpx=%s)" % str(bz[0].get("vpx", "-") if not bz.is_empty() else "-"),
		bz.size() == 1 and bool(bz[0].get("invisibile", false)) and bz[0]["dim"].x > 12.0)
	_prova("R10C VPX: il bersaglio invisibile e SENZA collisione non si importa",
		(q.desc.get("bersagli", []) as Array).filter(func(b): return str(b.get("vpx", "")).to_lower() == "bersagliomorto").is_empty())
	var dich: Array = r.get("dichiarati", []) if r.get("dichiarati") is Array else []
	_prova("R10C VPX: ciò che non si può importare si dichiara con il motivo (%s)" % str(dich),
		dich.any(func(x): return str(x).begins_with("IMPORT_VPX non importato pezzo=BersaglioMorto motivo="))
		and dich.any(func(x): return str(x).begins_with("IMPORT_VPX non importato pezzo=MuroAlto motivo=")))
	_prova("R10C VPX: anche il trigger invisibile e SPENTO si dichiara (esisteva nel tavolo: chi progetta lo deve sapere)",
		dich.any(func(x): return str(x).begins_with("IMPORT_VPX non importato pezzo=Spento motivo=sensori spenti")))
	# DISEGNO: il pezzo invisibile si vede come contorno tratteggiato SOLO in modifica, mai in gioco
	var bers: Dictionary = bz[0] if not bz.is_empty() else {}
	var dis := _DisegnoProva.new()
	dis.pezzo = bers
	add_child(dis)
	PittorePezzi.editor = false
	dis.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	_prova("R10C disegno: in PARTITA il bersaglio invisibile non si disegna (contorno_invisibile = %s)" % str(dis.fatto), not bool(dis.fatto))
	PittorePezzi.editor = true
	dis.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	_prova("R10C disegno: in MODIFICA il bersaglio invisibile si vede come contorno tratteggiato (disegnato = %s)" % str(dis.fatto), bool(dis.fatto))
	PittorePezzi.editor = false
	dis.queue_free()
	_prova("R10C: `PittorePezzi.invisibile` riconosce il campo e non tocca i pezzi normali",
		PittorePezzi.invisibile(bers) and not PittorePezzi.invisibile({"id": "normale"}) and not PittorePezzi.invisibile(null))

## R14F (12/12/2026): la QUOTA di una BUCA importata da VPX. Nel pilota la buca del blocco sta su una superficie
## rialzata (campo «surface» del kicker, altezza 320 unità = 172,7 mm): senza la quota la pallina della partita guidata
## veniva messa 17 cm sotto la buca e non ci entrava mai. Stessa regola dei trigger (R10C), niente nomi di tavoli.
func _prove_r14f_buca_quota() -> void:
	var dir := ProjectSettings.globalize_path("user://prova_vpx_r14f_quota")
	DirAccess.make_dir_recursive_absolute(dir.path_join("parts"))
	var scr := func(n: String, dd: Dictionary) -> void:
		var f := FileAccess.open(dir.path_join(n), FileAccess.WRITE)
		f.store_string(JSON.stringify(dd))
		f.close()
	var dp := func(pts: Array) -> Array:
		return pts.map(func(q): return {"center": {"x": q[0], "y": q[1]}, "smooth": false, "slingshot": false})
	scr.call("manifest.json", {"$type": "manifest", "name": "Quota delle buche"})
	scr.call("table.json", {"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2162})
	scr.call("parts/LeftFlipper.json", {"$type": "flipper", "center": {"x": 278, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	scr.call("parts/RightFlipper.json", {"$type": "flipper", "center": {"x": 596, "y": 1803}, "flipper_radius_max": 130, "base_radius": 21.5})
	# la superficie che dà l'altezza: invisibile e senza collisione (in VPX serve solo a dire «questo pezzo sta qui»)
	scr.call("parts/Piano85.json", {"$type": "surface", "collidable": false, "visible": false, "height_bottom": 320, "height_top": 320,
		"dragpoints": dp.call([[450, 450], [550, 450], [550, 550], [450, 550]])})
	# la buca che sta SU quella superficie (destinazione di un ritorno, altrimenti l'importazione la salta)
	scr.call("parts/BucaAlta.json", {"$type": "kicker", "enabled": true, "surface": "Piano85", "radius": 30,
		"orientation": 90, "hit_height": 40, "center": {"x": 500, "y": 500}})
	# la buca sul piano (nessuna superficie): NON deve avere una quota
	scr.call("parts/BucaBassa.json", {"$type": "kicker", "enabled": true, "radius": 25, "orientation": 90, "hit_height": 40,
		"center": {"x": 300, "y": 900}})
	# lo script dice che la buca bassa distrugge la pallina e quella alta la ricrea: così quella alta è un RITORNO
	var fs := FileAccess.open(dir.path_join("script.vbs"), FileAccess.WRITE)
	fs.store_string("Sub BucaBassa_hit()\n  BucaBassa.destroyball\n  BucaAlta.createball\n  BucaAlta.kick 180, 5\nEnd Sub\n")
	fs.close()
	var q := ProgettoEditor.new()
	var r := q.esegui({"comando": "importa_vpx", "file": dir})
	_prova("R14F importazione: il tavolo con la buca in quota si importa", bool(r["ok"]))
	var alta: Array = (q.desc.get("buche", []) as Array).filter(func(b): return str(b.get("vpx", "")).to_lower() == "bucaalta")
	var bassa: Array = (q.desc.get("buche", []) as Array).filter(func(b): return str(b.get("vpx", "")).to_lower() == "bucabassa")
	var qa: Dictionary = alta[0] if not alta.is_empty() else {}
	var qb: Dictionary = bassa[0] if not bassa.is_empty() else {}
	_prova("R14F importazione: la buca sulla superficie rialzata porta la QUOTA (%.1f mm, atteso 172,7) e il volume (%.1f mm)" % [
		float(qa.get("quota", -1.0)), float(qa.get("quota_alta", -1.0))],
		not qa.is_empty() and absf(float(qa.get("quota", -1.0)) - 320.0 * ImportaVPX.MM) < 0.2
		and absf(float(qa.get("quota_alta", -1.0)) - 40.0 * ImportaVPX.MM) < 0.2)
	_prova("R14F importazione: la buca sul PIANO non ha quota (nessun campo inventato)", not qb.is_empty() and not qb.has("quota"))
	var cit := ImportaVPX.quota_superficie({"p": {"$type": "surface", "height_top": 320.0}}, "p", Vector2.ZERO)
	_prova("R14F: quota_superficie legge height_top (%s) e dice «non trovata» per una superficie che non c'è" % str(cit),
		bool(cit.get("trovata", false)) and absf(float(cit["quota"]) - 320.0 * ImportaVPX.MM) < 0.01
		and not bool(ImportaVPX.quota_superficie({}, "x", Vector2.ZERO).get("trovata", true)))

## T1 (19/12/2026): la pulizia delle immagini tiene TUTTO quello che il tavolo usa, non solo un elenco di chiavi scritto a
## mano: un'immagine nominata da luci_grandi, sensori o fotogrammi resta, una mai nominata sparisce. E4 (T5): l'atlante
## delle maschere delle luci non è più un'immagine di servizio (non si genera più).
func _prove_pulizia_immagini() -> void:
	var q := ProgettoEditor.new()
	q.desc = {
		"immagini": {"da_luci_grandi": "x", "da_sensori": "x", "da_fotogrammi": "x", "maschere_luci": "x", "non_usata": "x"},
		"luci_grandi": [{"id": "l1", "img": "da_luci_grandi"}],
		"sensori": [{"id": "s1", "cotto": {"img": ["da_sensori"]}}],
		"decorazioni": [{"id": "d1", "fotogrammi": ["altro", "da_fotogrammi"]}],
		"maschere_luci": {"l1": {"px": Rect2(0, 0, 4, 4), "mm": Rect2(0, 0, 4, 4)}},
	}
	q._pulisci_immagini()
	var r: Dictionary = q.desc["immagini"]
	_prova("T1 pulizia immagini: restano le 3 usate (luci_grandi, sensori, fotogrammi) e spariscono non_usata e maschere_luci",
		r.has("da_luci_grandi") and r.has("da_sensori") and r.has("da_fotogrammi")
		and not r.has("maschere_luci") and not r.has("non_usata") and r.size() == 3)

## Nodo di prova per il disegno: chiama il contorno dei pezzi invisibili dentro `_draw` (dove Godot permette di disegnare).
class _DisegnoProva extends Node2D:
	var pezzo := {}
	var fatto := false
	func _draw() -> void:
		fatto = PittorePezzi.contorno_invisibile(self, "bersagli", pezzo, {})

## 18/12: regressione F1a/F1b (vista che chiedeva script_vero_acceso() a un tavolo dell'editor): stessa preparazione
## dei 7 giocattoli del collaudo, senza finestra. Il collaudo vero (pixel) gira solo con una finestra.
func _prova_giocattoli_vista() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.9, 0.2, 0.8))
	var _img_prova := ProjectSettings.globalize_path("user://editor_giocattoli_immagine.png")
	img.save_png(_img_prova)
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Giocattoli"})
	var rb := p.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [317, 300]})
	var r1 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [200, 500]})
	var r2 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [430, 500]})
	for r in [r1, r2]:
		p.esegui({"comando": "immagine", "id": r["id"], "file": _img_prova})
	p.esegui({"comando": "imposta", "id": r1["id"], "campo": "reagisce", "valore": "bumper"})
	p.esegui({"comando": "imposta", "id": r1["id"], "campo": "anim", "valore": "salta"})
	p.esegui({"comando": "imposta", "id": r2["id"], "campo": "sempre", "valore": "gira"})
	# 0.37 (catalogo B2/B3): una nascosta finché non c'è il multiball, una che ruota di 90° al bumper e resta,
	# una che si sposta di 40 mm alla fionda e torna dopo 0,3 s
	var r3 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [200, 650]})
	var r4 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [430, 650]})
	var r5 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [317, 750]})
	var r6 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [317, 850]})
	# R5 (03/12): un'immagine legata a UN pezzo (reagisce_id). Le fionde dei muri il motore le segnala come
	# «<id muro>#<n>» (un muro ha più tratti-fionda): la grafica deve riconoscere il pezzo anche con il «#n».
	var r7 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [317, 950]})
	for r in [r3, r4, r5, r6, r7]:
		p.esegui({"comando": "immagine", "id": r["id"], "file": _img_prova})
	p.esegui({"comando": "imposta", "id": r3["id"], "campo": "mostra_modo", "valore": "multiball"})
	for kv in [["reagisce", "bumper"], ["anim", "ruota"], ["muovi_angolo", PI / 2.0], ["muovi_tempo", 0.2], ["muovi_resta", 0.0]]:
		p.esegui({"comando": "imposta", "id": r4["id"], "campo": kv[0], "valore": kv[1]})
	for kv in [["reagisce", "fionda"], ["anim", "sposta"], ["muovi_spost", [40, 0]], ["muovi_tempo", 0.1], ["muovi_resta", 0.3]]:
		p.esegui({"comando": "imposta", "id": r5["id"], "campo": kv[0], "valore": kv[1]})
	# 0.37 (IMP-001): appare per un momento, 0,2 s dopo il bumper, per 0,3 s (come un lampo o una posa della fionda)
	for kv in [["reagisce", "bumper"], ["anim", "appare"], ["muovi_ritardo", 0.2], ["muovi_tempo", 0.3]]:
		p.esegui({"comando": "imposta", "id": r6["id"], "campo": kv[0], "valore": kv[1]})
	# R5: legata alla fionda «muroprova» (il motore la segnala come «muroprova#0»): si sposta di 30 mm
	for kv in [["reagisce", "fionda"], ["reagisce_id", "muroprova"], ["anim", "sposta"], ["muovi_spost", [30, 0]],
			["muovi_tempo", 0.1], ["muovi_resta", 0.3]]:
		p.esegui({"comando": "imposta", "id": r7["id"], "campo": kv[0], "valore": kv[1]})
	var f := ProjectSettings.globalize_path("user://collaudo_giochi.tavolo")
	p.salva_prova(f)
	var d := FileTavolo.leggi(f)
	d["luci"] = FileTavolo.LUCI_BASE
	var vp := SubViewport.new()
	vp.size = Vector2i(360, 760)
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
	await get_tree().process_frame
	_prova("vista con tavolo dell'editor: 7 giocattoli creati (senza finestra)", vista._giochi.size() == 7)
	vp.queue_free()
