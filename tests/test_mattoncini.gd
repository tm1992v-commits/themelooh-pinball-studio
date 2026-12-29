# SPDX-License-Identifier: GPL-3.0-or-later
## Prove dell'interprete delle MISSIONI A MATTONCINI (v0.10), senza fisica: i colpi si simulano uno per uno.
## Uso: godot --headless --path . res://tests/test_mattoncini.tscn
extends Node

var ok := 0
var falliti := 0
var messaggi: Array = []

func _prova(nome: String, vero: bool) -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome)

func _regole() -> RegoleBase:
	var r := RegoleBase.new()
	r.salva_record = false
	r.stato = RegoleBase.GIOCO
	# tavolo finto (non messo in scena: niente fisica), serve solo per leggere «tilt» quando si danno i punti
	r.tavolo = TavoloFisico.new(load("res://tests/test_motore.gd").descrizione())
	add_child(r)
	r.messaggio.connect(func(a, b, _d): messaggi.append(a + " | " + b))
	return r

## R14F (12/12/2026): le missioni RIPETIBILI si giocano A ROTAZIONE. Dopo l'ultima giocata si riparte da quella dopo,
## in ordine, senza ripetere la stessa finché non sono tornate tutte. Prima la seconda tornata restituiva sempre la PRIMA
## ripetibile: sul pilota un banco prendeva tutte le partite e il banco che accende la luce del blocco non tornava più.
## Il primo giro e le missioni non ripetibili non devono cambiare.
func _rotazione_ripetibili() -> void:
	var mis := [
		{"id": "a", "nome": "A", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 1}]},
		{"id": "b", "nome": "B", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 1}]},
		{"id": "c", "nome": "C", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 1}]}]
	var mr := _m({"bumper": [{"id": "b1"}], "missioni": mis})
	var m: Mattoncini = mr[0]
	var ordine: Array = [int(m.corrente)]
	var t := 2.0
	for giro in 6:
		m.evento("bumper", "b1", Vector2.ZERO, t + 0.1)    # completa quella in corso
		t += 3.0
		m.tick(t)                                          # passa la pausa e fa partire la prossima
		ordine.append(int(m.corrente))
	_prova("R14F rotazione: 3 ripetibili, due giri nell'ordine 0,1,2,0,1,2 (visto %s)" % str(ordine),
		ordine == [0, 1, 2, 0, 1, 2, 0])
	# una sola ripetibile: si ripete sempre lei (nessuna rotazione da fare)
	mr = _m({"bumper": [{"id": "b1"}], "missioni": [mis[0]]})
	m = mr[0]
	var solo: Array = [int(m.corrente)]
	t = 2.0
	for giro in 3:
		m.evento("bumper", "b1", Vector2.ZERO, t + 0.1)
		t += 3.0
		m.tick(t)
		solo.append(int(m.corrente))
	_prova("R14F rotazione: con UNA sola ripetibile si ripete sempre quella (%s)" % str(solo), solo == [0, 0, 0, 0])
	# una NON ripetibile in mezzo: il primo giro resta 0,1,2 e poi ruotano solo le ripetibili (a, b, a, b…)
	mr = _m({"bumper": [{"id": "b1"}], "missioni": [
		mis[0], mis[1], {"id": "w", "nome": "W", "ripeti": false, "fasi": [{"quando": {"tipo": "bumper"}, "volte": 1}]}]})
	m = mr[0]
	var misto: Array = [int(m.corrente)]
	t = 2.0
	for giro in 6:
		m.evento("bumper", "b1", Vector2.ZERO, t + 0.1)
		t += 3.0
		m.tick(t)
		misto.append(int(m.corrente))
	_prova("R14F rotazione: primo giro identico (0,1,2) e poi solo le ripetibili a turno (visto %s)" % str(misto),
		misto == [0, 1, 2, 0, 1, 0, 1])

func _m(desc: Dictionary) -> Array:
	var r := _regole()
	var m := Mattoncini.new(desc, r)
	m.nuova_partita()
	m.inizio_pallina(0.0)
	m.tick(2.0)
	return [m, r]

func _ready() -> void:
	_prove_timer_script()
	_prove_meccanismo_script()
	_rotazione_ripetibili()
	var base := {"bumper": [{"id": "b1"}, {"id": "b2"}], "bersagli": [{"id": "t1", "gruppo": "g"}, {"id": "t2", "gruppo": "g"}, {"id": "t3", "gruppo": "g"}, {"id": "x", "gruppo": ""}],
		"rampe": [{"id": "r1"}, {"id": "r2"}], "buche": [{"id": "k"}]}
	# 1) conta
	var d := base.duplicate()
	d["missioni"] = [{"id": "m1", "nome": "Meteore", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 3}], "premio": {"punti": 10000}}]
	var mr := _m(d)
	var m: Mattoncini = mr[0]
	var r: RegoleBase = mr[1]
	_prova("la prima missione parte da sola", m.corrente == 0)
	for i in 2:
		m.evento("bumper", "b1", Vector2.ZERO, 3.0)
	m.evento("bersaglio", "t1", Vector2.ZERO, 3.0)
	_prova("conta: 2/3 (il bersaglio non conta)", m.conta == 2 and m.riga().ends_with("2/3"))
	m.evento("bumper", "b2", Vector2.ZERO, 3.5)
	_prova("conta: completata con il premio", m.completate.has("m1") and r.punti == 10000 and m.corrente == -1)
	m.tick(4.0)
	_prova("dopo la pausa non riparte subito", m.corrente == -1)
	m.tick(6.5)
	_prova("missione ripetibile riparte dopo la pausa", m.corrente == 0)
	# 2) tutti del gruppo
	d = base.duplicate()
	d["missioni"] = [{"id": "m2", "fasi": [{"quando": {"tipo": "bersaglio", "gruppo": "g"}, "modo": "tutti"}]}]
	mr = _m(d)
	m = mr[0]
	m.evento("bersaglio", "t1", Vector2.ZERO, 3.0)
	m.evento("bersaglio", "t1", Vector2.ZERO, 3.1)
	m.evento("bersaglio", "x", Vector2.ZERO, 3.2)
	m.evento("bersaglio", "t2", Vector2.ZERO, 3.3)
	_prova("tutti: doppioni e altri gruppi non contano (2/3)", m.conta == 2 and m.corrente == 0)
	m.evento("bersaglio", "t3", Vector2.ZERO, 3.4)
	_prova("tutti: completata", m.completate.has("m2"))
	# 3) sequenza
	d = base.duplicate()
	d["missioni"] = [{"id": "m3", "fasi": [{"quando": {"tipo": "qualsiasi"}, "modo": "sequenza", "ids": ["r1", "k", "r2"]}]}]
	mr = _m(d)
	m = mr[0]
	m.evento("rampa", "r1", Vector2.ZERO, 3.0)
	m.evento("rampa", "r2", Vector2.ZERO, 3.1)
	_prova("sequenza: ordine sbagliato riparte da capo", m.passo_seq == 0)
	m.evento("rampa", "r1", Vector2.ZERO, 3.2)
	m.evento("bumper", "b1", Vector2.ZERO, 3.25)
	m.evento("buca", "k", Vector2.ZERO, 3.3)
	m.evento("rampa", "r2", Vector2.ZERO, 3.4)
	_prova("sequenza: r1 → buca → r2 completata (gli altri colpi non disturbano)", m.completate.has("m3"))
	# 4) combo
	d = base.duplicate()
	d["missioni"] = [{"id": "m4", "fasi": [{"quando": {"tipo": "rampa"}, "modo": "combo", "volte": 3, "finestra": 2.0}]}]
	mr = _m(d)
	m = mr[0]
	m.evento("rampa", "r1", Vector2.ZERO, 3.0)
	m.evento("rampa", "r2", Vector2.ZERO, 4.0)
	m.evento("rampa", "r1", Vector2.ZERO, 7.0)
	_prova("combo: troppo lento riparte da 1", m.conta == 1)
	m.evento("rampa", "r1", Vector2.ZERO, 8.0)
	m.evento("rampa", "r2", Vector2.ZERO, 9.5)
	_prova("combo ×3 entro 2 s: completata", m.completate.has("m4"))
	# 5) hurry-up
	d = base.duplicate()
	d["missioni"] = [{"id": "m5", "fasi": [{"quando": {"tipo": "buca"}, "modo": "hurry_up", "cala": 10000, "premio": {"punti": 300000, "minimo": 50000}}]}]
	mr = _m(d)
	m = mr[0]
	r = mr[1]
	m.tick(12.0)
	_prova("hurry-up: il valore cala col tempo (300.000 → 200.000 in 10 s)", absf(m.hurry_valore - 200000.0) < 1.0)
	m.evento("buca", "k", Vector2.ZERO, 12.0)
	_prova("hurry-up: preso, vale quanto mostrato", r.punti == 200000)
	# 6) tempo scaduto e fasi
	d = base.duplicate()
	d["missioni"] = [{"id": "m6", "tempo": 20.0, "fasi": [{"quando": {"tipo": "bumper"}, "volte": 2, "premio": {"punti": 1000}}, {"quando": {"tipo": "rampa"}, "volte": 1}], "premio": {"punti": 5000}}]
	mr = _m(d)
	m = mr[0]
	r = mr[1]
	m.evento("bumper", "b1", Vector2.ZERO, 3.0)
	m.evento("bumper", "b1", Vector2.ZERO, 3.0)
	_prova("fasi: la fase 1 dà il suo premio e passa alla 2", m.fase == 1 and r.punti == 1000 and m.riga().contains("fase 2/2"))
	m.tick(23.0)
	_prova("tempo scaduto: missione fallita", m.corrente == -1 and not m.completate.has("m6") and messaggi.back().contains("FALLITA"))
	# 7) sblocco (wizard) e avvio con un tiro
	d = base.duplicate()
	d["missioni_avvio"] = {"tipo": "buca", "id": "k"}
	d["missioni"] = [{"id": "a", "ripeti": false, "fasi": [{"quando": {"tipo": "bumper"}, "volte": 1}]},
		{"id": "w", "nome": "Wizard", "sblocco": {"completate": 1}, "fasi": [{"quando": {"tipo": "rampa"}, "volte": 1}], "premio": {"pallina_extra": true}}]
	mr = _m(d)
	m = mr[0]
	r = mr[1]
	_prova("avvio con un tiro: missione pronta, non ancora partita", m.pronta == 0 and m.corrente == -1)
	m.evento("bumper", "b1", Vector2.ZERO, 3.0)
	_prova("prima del tiro i colpi non contano", m.corrente == -1)
	m.evento("buca", "k", Vector2.ZERO, 3.1)
	m.evento("bumper", "b1", Vector2.ZERO, 3.2)
	_prova("il tiro nella buca la fa partire", m.completate.has("a"))
	m.tick(10.0)
	_prova("sblocco: il wizard è pronto dopo 1 missione", m.pronta == 1)
	m.evento("buca", "k", Vector2.ZERO, 10.1)
	m.evento("rampa", "r1", Vector2.ZERO, 10.2)
	_prova("premio pallina extra", r.extra_palline == 1)
	m.tick(20.0)
	_prova("missione non ripetibile non torna: il wizard si ripete", m.pronta == 1)
	_luci()
	_palette()
	_modalita()
	_collezione_zone()
	await _partita_vera()
	await _pezzi_nuovi()
	await _piano_staccato()
	await _nastro_solido()
	await _prigioniera()
	await _bumper_ovale()
	await _rampa_da_immagine()
	_segreti_e_classifica()
	_conquista()
	await _cannone_e_torretta()
	_modelli_034()
	_cambio_missione()
	_luci_ritmo()
	await _test_evento_in_attesa()
	await _test_azione_solido()

## G6-C2 (03/12): l'azione «rendi attraversabile per N ms» eseguita da una MISSIONE cambia davvero la collisione del
## tavolo (e la ripristina sul tempo del gioco).
func _test_azione_solido() -> void:
	var r := RegoleBase.new()
	r.salva_record = false
	r.stato = RegoleBase.GIOCO
	r.tavolo = TavoloFisico.new(load("res://tests/test_motore.gd").descrizione())
	add_child(r)
	add_child(r.tavolo)                  # _ready: è lì che nasce la collisione comandabile
	await get_tree().physics_frame
	await get_tree().physics_frame
	var id := "canale_sx"
	_prova("azione solido: il muro è acceso all'inizio", r.tavolo.solido_acceso(id))
	var dm := {"bumper": [{"id": "b1"}], "bersagli": [], "rampe": [], "buche": [], "muri": [],
		"missioni": [{"id": "m_solido", "nome": "Solido", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 1}],
			"premio": {"punti": 0, "solido_pezzo": id, "solido_acceso": false, "solido_ms": 2000}}]}
	var m := Mattoncini.new(dm, r)
	m.nuova_partita()
	m.inizio_pallina(0.0)
	m.tick(2.0)
	m.evento("bumper", "b1", Vector2.ZERO, 3.0)
	_prova("azione solido: il premio della missione rende il muro attraversabile", not r.tavolo.solido_acceso(id))
	var t0 := r.tavolo.t_gioco
	while r.tavolo.t_gioco - t0 < 1.5:
		await get_tree().physics_frame
	_prova("azione solido: dopo %.0f ms è ancora attraversabile (durata 2000 ms)" % ((r.tavolo.t_gioco - t0) * 1000.0), not r.tavolo.solido_acceso(id))
	while r.tavolo.t_gioco - t0 < 2.5:
		await get_tree().physics_frame
	_prova("azione solido: passati i 2000 ms il muro torna solido", r.tavolo.solido_acceso(id))
	r.tavolo.queue_free()
	r.queue_free()

	_test_punti_script()
	_test_bonus_script()
	_test_banchi_script()
	_test_regole_vpx_gioco()
	_test_luci_script()
	_test_multiball_script()
	_test_multiball_gioco()
	_test_effetti_luci()
	_test_modalita_script()
	_test_modalita_gioco()
	_test_modalita_musiche()

	print("==== MATTONCINI: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)

## PARTITA VERA (motore e regole dei tavoli nuovi): tavolo Base + 1 bumper, missione «bumper ×3»; palline lanciate
## contro il bumper finché la missione si completa. Avvio con --fixed-fps 60 (fisica più veloce del tempo reale).
func _partita_vera() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Partita"})
	p.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "bb", "pos": [317, 400]})
	p.esegui({"comando": "missione_aggiungi", "missione": {"nome": "Tre colpi", "fasi": [{"quando": {"tipo": "bumper", "id": "bb"}, "volte": 3}], "premio": {"punti": 70000}}})
	var tavolo := TavoloFisico.new(p.desc)
	add_child(tavolo)
	var regole: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	regole.salva_record = false
	add_child(regole)
	regole.collega(tavolo)
	regole.nuova_partita()
	for i in 480:
		await get_tree().physics_frame
	_prova("partita vera: la missione è partita da sola", regole.missioni.corrente == 0 and regole.riga_missioni().begins_with("TRE COLPI"))
	for k in 6:
		if regole.missioni.completate.has(p.desc["missioni"][0]["id"]):
			break
		var b := tavolo.genera_pallina(Vector2(317, 600), Vector2(randf_range(-30, 30), -1400))
		b.dal_lancio = 9.0
		for i in 240:
			await get_tree().physics_frame
	_prova("partita vera: 3 colpi sul bumper = missione completata, premio dato (punti %d)" % regole.punti, regole.missioni.completate.has(p.desc["missioni"][0]["id"]) and regole.punti >= 70000)
	# CL1: fine partita con un punteggio da classifica = si scrive il nome (classifica senza file nei test)
	_prova("classifica: nelle prove non si scrive il file", regole.classifica != null and not regole.classifica.salva)
	regole._fine_partita()
	_prova("classifica: a fine partita si scrive il nome", regole.scrive_iniziali() and regole.scrittura.nome == "")
	# nome "B A": B, poi A, poi spazio
	for c in ["B", " ", "A"]:
		for k in 60:
			if regole.scrittura.scelto() == c:
				break
			regole.iniziali_cambia(1)
		regole.iniziali_conferma()
	for k in 60:
		if regole.scrittura.scelto() == ScritturaNome.FINE:
			break
		regole.iniziali_cambia(1)
	regole.iniziali_conferma()
	_prova("classifica: nome «B A» al primo posto", not regole.scrive_iniziali() and regole.classifica.voci[0][0] == "B A")
	regole.queue_free()
	tavolo.queue_free()

## v0.11: luci che seguono il gioco (RegiaDati.stato_luce) e suoni/effetti scelti per evento.
func _luci() -> void:
	var d := {"bumper": [{"id": "b1"}, {"id": "b2"}], "bersagli": [{"id": "t1", "gruppo": "g"}],
		"missioni": [{"id": "m", "fasi": [{"quando": {"tipo": "bumper", "id": "b2"}, "volte": 3}]}]}
	var r: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	r.tavolo = TavoloFisico.new(load("res://tests/test_motore.gd").descrizione())
	r.stato = RegoleBase.GIOCO
	add_child(r)
	r.missioni = Mattoncini.new(d, r)
	r.missioni.nuova_partita()
	r.missioni.inizio_pallina(0.0)
	r.missioni.tick(2.0)
	var barra := func(k): return RegiaDati.stato_luce({"luce_modo": "progresso", "luce_parte": k, "luce_su": 3}, r)
	_prova("luci: barra spenta a inizio missione", barra.call(1) == 0)
	r.missioni.evento("bumper", "b2", Vector2.ZERO, 3.0)
	r.missioni.evento("bumper", "b2", Vector2.ZERO, 3.0)
	_prova("luci: barra 2/3 = due luci accese, la terza no", barra.call(1) == 1 and barra.call(2) == 1 and barra.call(3) == 0)
	_prova("luci: guida al tiro lampeggia sul pezzo chiesto, non sugli altri", RegiaDati.stato_luce({"luce_modo": "tiro", "luce_rif": "b2"}, r) == 2 and RegiaDati.stato_luce({"luce_modo": "tiro", "luce_rif": "b1"}, r) == 0)
	_prova("luci: missione in corso", RegiaDati.stato_luce({"luce_modo": "missione_in_corso"}, r) == 2)
	r.missioni.evento("bumper", "b2", Vector2.ZERO, 3.0)
	_prova("luci: missione fatta accesa, in corso spenta", RegiaDati.stato_luce({"luce_modo": "missione_fatta", "luce_rif": "m"}, r) == 1 and RegiaDati.stato_luce({"luce_modo": "missione_in_corso"}, r) == 0)
	r.colpiti = {"t1": true}
	r.multiball = true
	_prova("luci: pezzo colpito e multiball", RegiaDati.stato_luce({"luce_modo": "colpito", "luce_rif": "t1"}, r) == 1 and RegiaDati.stato_luce({"luce_modo": "multiball"}, r) == 1)
	# 0.37 (catalogo B2): un'immagine sul piano si vede con le stesse regole delle luci
	_prova("immagini: «quando si vede» segue la regola (multiball sì, pezzo non colpito no, senza regola sempre)",
		Vista2D.stato_mostra({"mostra_modo": "multiball"}, r) == 1 and Vista2D.stato_mostra({"mostra_modo": "colpito", "mostra_rif": "t9"}, r) == 0
		and Vista2D.stato_mostra({}, r) == 1 and Vista2D.stato_mostra({"mostra_modo": "multiball"}, null) == 1)
	var ds := {"suoni": {"bumper": "", "rampa": "combo"}, "luci_eventi": {"bumper": {"effetto": "flash", "colore": "viola"}}}
	_prova("suoni: scelto, nessuno, come prima", RegiaDati.suono(ds, "rampa") == "combo" and RegiaDati.suono(ds, "bumper") == "" and RegiaDati.suono(ds, "fionda") == null)
	var ef = RegiaDati.effetto_luce(ds, "bumper")
	_prova("luci: effetto scelto per evento (lampo viola)", ef is Array and ef[0]["tipo"] == "flash" and ef[0]["col"] == RegiaDati.COLORI["viola"] and RegiaDati.effetto_luce(ds, "rampa") == null)
	r.queue_free()
	# v0.18.3: modo «stato» (tieni vivo) ed ENERGIA
	var dst := {"bumper": [{"id": "b1"}], "missioni": [{"id": "ms", "fasi": [{"quando": {"tipo": "bumper"}, "modo": "stato", "durata": 10.0, "finestra": 3.0}], "premio": {"punti": 7000}}]}
	var rst := _m(dst)
	var mst: Mattoncini = rst[0]
	var r_st: RegoleBase = rst[1]
	mst.evento("bumper", "b1", Vector2.ZERO, 3.0)
	mst.tick(5.0)
	mst.evento("bumper", "b1", Vector2.ZERO, 5.5)
	mst.tick(9.0)                     # 3,5 s senza colpi: si spegne
	_prova("stato: troppo tempo senza colpi = si spegne", mst.stato_da < 0.0 and mst.corrente == 0)
	for k in 5:
		mst.evento("bumper", "b1", Vector2.ZERO, 10.0 + k * 2.5)
		mst.tick(10.0 + k * 2.5 + 0.1)
	_prova("stato: tenuto vivo 10 s = fase fatta", mst.completate.has("ms") and r_st.punti >= 7000)
	r_st.queue_free()
	var den := {"bumper": [{"id": "b1"}], "spinner": [{"id": "s1"}], "missioni": [{"id": "me", "energia": {"luci": 3, "cala": 2.0, "ricarica": {"tipo": "spinner"}},
		"fasi": [{"quando": {"tipo": "bumper"}, "volte": 50}]}]}
	var ren := _m(den)
	var men: Mattoncini = ren[0]
	men.tick(4.1)
	_prova("energia: cala col tempo", men.energia == 2.0 and men.riga().contains("⚡2/3"))
	men.evento("spinner", "s1", Vector2.ZERO, 4.5)
	_prova("energia: si ricarica con il tiro scelto", men.energia == 3.0)
	men.tick(6.6)
	men.tick(8.7)
	men.tick(10.8)
	_prova("energia: a zero la missione è persa", men.corrente == -1 and not men.completate.has("me"))
	ren[1].queue_free()
	# v0.17.2: evoluzioni nella collezione
	var de := {"bumper": [{"id": "b1"}], "collezione": {"nome": "Bestie", "premio_completa": 50000, "oggetti": [
		{"id": "uovo", "nome": "Uovo", "rarita": 1, "punti": 100, "evolve_in": "drago", "evolve_dopo": 3},
		{"id": "drago", "nome": "Drago", "rarita": 3, "punti": 1000}]},
		"missioni": [{"id": "mc", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 99}]}]}
	var re := _m(de)
	var me: Mattoncini = re[0]
	var r_e: RegoleBase = re[1]
	var evoluto := []
	r_e.effetto.connect(func(n, _q): evoluto.append(n))
	for i in 2:
		me.cattura(Vector2.ZERO)
	_prova("evoluzione: il drago non esce mai a caso", me.presi.get("uovo", 0) == 2 and not me.presi.has("drago"))
	me.cattura(Vector2.ZERO)
	_prova("evoluzione: alla 3ª cattura l'uovo diventa drago", me.presi.has("drago") and evoluto.has("evoluzione"))
	_prova("evoluzione: così la collezione si completa", evoluto.has("collezione_completa"))
	r_e.queue_free()
	# v0.17: spettacoli di luce
	var dsp := {"spettacoli": {"Mio": {"passi": [{"dopo": 0.0, "effetto": "flash", "colore": "rosso", "dur": 0.3}, {"dopo": 0.5, "effetto": "spazzata", "colore": "verde", "dur": 0.8, "verso": "giu", "grande": true}]}},
		"luci_eventi": {"rampa": {"effetto": "spettacolo:Mio"}, "bumper": {"effetto": "spettacolo:Festa"}}}
	var es: Array = RegiaDati.effetto_luce(dsp, "rampa")
	_prova("spettacolo: due passi a tempo per l'evento", es.size() == 2 and es[1]["dopo"] == 0.5 and es[1]["verso"] == 1.0 and es[1]["grande"] and es[0]["col"] == RegiaDati.COLORI["rosso"])
	_prova("spettacolo pronto usabile senza copiarlo", RegiaDati.effetto_luce(dsp, "bumper").size() == RegiaDati.SPETTACOLI_PRONTI["Festa"].size())
	_prova("spettacolo: durata", is_equal_approx(RegiaDati.durata_spettacolo(dsp["spettacoli"]["Mio"]["passi"]), 1.3))
	var dm: Dictionary = {"bumper": [{"id": "b1"}]}
	dm["missioni"] = [{"id": "ms", "inizio": {"spettacolo": "Mio"}, "fasi": [{"quando": {"tipo": "bumper"}, "volte": 9}]}]
	var rr := _regole()
	var visti_sp: Array = []
	rr.effetto.connect(func(n, _q): visti_sp.append(n))
	var mm := Mattoncini.new(dm, rr)
	mm.nuova_partita()
	mm.inizio_pallina(0.0)
	mm.tick(2.0)
	_prova("missione: azione «spettacolo di luce»", visti_sp.has("spettacolo:Mio"))
	rr.queue_free()
	r.queue_free()

## v0.12: cambio corsia e scelta della missione con le palette.
func _palette() -> void:
	var dt: Dictionary = load("res://tests/test_motore.gd").descrizione()
	dt["sensori"] = [{"id": "c3", "pos": Vector2(300, 100), "dim": Vector2(30, 8), "gruppo": "alte"},
		{"id": "c1", "pos": Vector2(100, 100), "dim": Vector2(30, 8), "gruppo": "alte"},
		{"id": "c2", "pos": Vector2(200, 100), "dim": Vector2(30, 8), "gruppo": "alte"}]
	dt["cambio_corsie"] = [{"gruppo": "alte", "premio": {"punti": 25000, "bonus_x": 1}}]
	dt["missioni_avvio"] = {"tipo": "buca", "id": "vuk", "scelta": true}
	dt["missioni"] = [{"id": "a", "nome": "Alfa", "fasi": [{"quando": {"tipo": "corsie"}, "volte": 1}]},
		{"id": "b", "nome": "Beta", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 1}]}]
	var r: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	r.tavolo = TavoloFisico.new(dt)
	r.stato = RegoleBase.GIOCO
	add_child(r)
	r.missioni = Mattoncini.new(dt, r)
	r.missioni.nuova_partita()
	r._inizio_pallina()
	r.missioni.tick(2.0)
	_prova("corsie: ordinate da sinistra a destra", r._ordine_corsie["alte"] == ["c1", "c2", "c3"])
	r._evento_tavolo("sensore", "c1", Vector2.ZERO)
	_prova("corsie: passaggio = luce accesa", r.corsia_accesa("c1") and not r.corsia_accesa("c2"))
	r.palette_premuta(1)
	_prova("corsie: paletta destra sposta la luce a destra", r.corsia_accesa("c2") and not r.corsia_accesa("c1"))
	r.palette_premuta(-1)
	r.palette_premuta(-1)
	_prova("corsie: paletta sinistra, giro completo", r.corsia_accesa("c3"))
	# le 3 palette di prima hanno anche girato la scelta: 0 → 1 → 0 → 1
	var prima_sc: int = r.missioni.pronta
	r.missioni.cambia_scelta(1)
	_prova("scelta: missione pronta, la paletta la cambia (Beta → Alfa)", prima_sc == 1 and r.missioni.pronta == 0)
	r._evento_tavolo("buca", "vuk", Vector2.ZERO)
	_prova("scelta: il tiro fa partire quella scelta (Alfa)", r.missioni.corrente == 0)
	var p0 := r.punti
	r._evento_tavolo("sensore", "c1", Vector2.ZERO)
	r._evento_tavolo("sensore", "c2", Vector2.ZERO)
	_prova("corsie: tutte accese = premio, si spengono, e la missione «corsie» è fatta", r.punti - p0 >= 25000 and r.moltiplicatore == 2 and not r.corsia_accesa("c3") and r.missioni.completate.has("a"))
	r.queue_free()

## v0.13: MODALITÀ con priorità (interrompe la missione, poi questa riprende) e tabellone in inglese.
func _modalita() -> void:
	var d := {"bumper": [{"id": "b1"}], "rampe": [{"id": "r1"}],
		"missioni": [{"id": "n1", "nome": "Normale", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 1}]},
			{"id": "n2", "nome": "Lunga", "tempo": 30.0, "fasi": [{"quando": {"tipo": "bumper"}, "volte": 5}]},
			{"id": "w", "nome": "Finale", "nome_en": "Wizard", "priorita": 1, "sblocco": {"completate": 1}, "fasi": [{"quando": {"tipo": "rampa"}, "volte": 1}]}]}
	var mr := _m(d)
	var m: Mattoncini = mr[0]
	_prova("modalità: non entra nella fila delle missioni normali", m.corrente == 0)
	m.evento("bumper", "b1", Vector2.ZERO, 3.0)
	m.tick(6.0)
	_prova("modalità: dopo 1 missione normale parte da sola", m.corrente == 2)
	m.evento("rampa", "r1", Vector2.ZERO, 7.0)
	m.tick(10.0)
	_prova("modalità finita: si torna alle missioni normali", m.corrente == 1)
	m.evento("bumper", "b1", Vector2.ZERO, 10.5)
	m.evento("bumper", "b1", Vector2.ZERO, 10.6)
	m.tick(20.0)
	_prova("la modalità non riparte finché non si completa un'altra missione normale", m.corrente == 1 and m.conta == 2)
	m.normali_fatte += 1          # come se si fosse completata un'altra missione normale
	m.tick(21.0)
	_prova("modalità di nuovo sbloccata: interrompe la missione in corso", m.corrente == 2 and m.sospese.size() == 1)
	m.tick(40.0)
	m.evento("rampa", "r1", Vector2.ZERO, 40.0)
	_prova("la missione interrotta riprende da dov'era (2/5) e la pausa non consuma il suo tempo", m.corrente == 1 and m.conta == 2 and m.obiettivo(40.0).ends_with("s") and 40.0 - m.inizio_missione < 30.0)
	Testi.lingua = "en"
	_prova("inglese: nome inglese della missione e testi del tabellone", Mattoncini.nome_di(d["missioni"][2]) == "Wizard" and m.riga().begins_with("LUNGA") and Testi.t("PALLINA %d") % 2 == "BALL 2" and m.testo_fase() == "a bumper ×5")
	Testi.lingua = "it"

## v0.14: catture (collezione con rarità) e viaggi tra zone.
func _collezione_zone() -> void:
	var d := {"bumper": [{"id": "b1"}], "buche": [{"id": "k"}],
		"collezione": {"nome": "Creature", "premio_completa": 500000, "oggetti": [{"id": "a", "nome": "Drago", "rarita": 3, "punti": 1000},
			{"id": "b", "nome": "Gatto", "rarita": 1, "punti": 1000}]},
		"zone": [{"nome": "Terra"}, {"nome": "Luna"}],
		"missioni": [{"id": "c", "nome": "Cattura", "zone": [0], "fasi": [{"quando": {"tipo": "buca"}, "volte": 1}], "premio": {"cattura": true}},
			{"id": "v", "nome": "Viaggio", "zone": [0], "sblocco": {"collezione": 2}, "fasi": [{"quando": {"tipo": "bumper"}, "volte": 1}], "premio": {"zona_avanti": true}},
			{"id": "l", "nome": "Lunare", "zone": [1], "fasi": [{"quando": {"tipo": "bumper"}, "volte": 2}]}]}
	var mr := _m(d)
	var m: Mattoncini = mr[0]
	var r: RegoleBase = mr[1]
	_prova("zone: si parte dalla prima, il tabellone la mostra", m.zona == 0 and m.nome_zona() == "Terra")
	m.evento("buca", "k", Vector2.ZERO, 3.0)
	_prova("cattura: un oggetto preso, con i suoi punti", m.presi.size() == 1 and r.punti >= 1000)
	m.tick(6.0)
	_prova("sblocco «collezione»: il viaggio aspetta 2 oggetti (si ripete la cattura)", m.corrente == 0)
	m.evento("buca", "k", Vector2.ZERO, 6.5)
	_prova("cattura: prima gli oggetti mancanti → collezione completa con il premio", m.presi.size() == 2 and r.punti >= 502000)
	m.tick(10.0)
	_prova("viaggio sbloccato", m.corrente == 1)
	m.evento("bumper", "b1", Vector2.ZERO, 10.5)
	m.tick(14.0)
	_prova("viaggio: zona 2, e partono solo le missioni della Luna", m.zona == 1 and m.corrente == 2 and m.riga().begins_with("LUNARE"))
	var rr: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rr.missioni = m
	_prova("luci: zona 2 accesa, oggetto preso acceso", RegiaDati.stato_luce({"luce_modo": "zona", "luce_parte": 2}, rr) == 1 and RegiaDati.stato_luce({"luce_modo": "preso", "luce_rif": "a"}, rr) == 1)
	rr.free()

## v0.15: scoop, deviatore sul piano e porta comandata da una missione, sul motore vero.
func _pezzi_nuovi() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Pezzi"})
	p.esegui({"comando": "aggiungi_composto", "nome": "scoop", "pos": [200, 400]})
	p.esegui({"comando": "aggiungi", "tipo": "lame", "id": "dev", "pos": [430, 420], "valori": {"angolo_a": 2.3562, "angolo_b": 0.7854}})
	p.esegui({"comando": "aggiungi", "tipo": "porte", "id": "porta1", "pos": [317, 250]})
	p.esegui({"comando": "missione_aggiungi", "missione": {"nome": "Apri", "inizio": {"apri_porta": "porta1", "lama": "dev", "lama_verso": "b"}, "fasi": [{"quando": {"tipo": "buca"}, "volte": 9}]}})
	var t := TavoloFisico.new(p.desc)
	add_child(t)
	var ev: Array = []
	t.evento.connect(func(tipo, id, _q): ev.append(tipo + ":" + id))
	await get_tree().physics_frame
	# scoop: la pallina sale dentro l'apertura, viene presa e risputata verso il basso
	var b := t.genera_pallina(Vector2(200, 560), Vector2(0, -900))
	b.dal_lancio = 9.0
	var uscita := false
	for i in 600:
		await get_tree().physics_frame
		if ev.has("buca:buca_1") and is_instance_valid(b) and not b.tenuta and b.linear_velocity.y > 300.0:
			uscita = true
			break
	_prova("scoop: presa (evento buca) e risputata verso il basso", ev.has("buca:buca_1") and uscita)
	t.togli_tutte()
	await get_tree().physics_frame
	# deviatore: la pallina lo colpisce → evento e cambio di lato
	var prima: bool = t.lame_in_b["dev"]
	var b2 := t.genera_pallina(Vector2(408, 560), Vector2(0, -1200))
	b2.dal_lancio = 9.0
	for i in 720:
		await get_tree().physics_frame
		if t.lame_in_b["dev"] != prima:
			break
	_prova("deviatore: colpito, cambia lato", ev.has("lama:dev") and t.lame_in_b["dev"] != prima)
	t.togli_tutte()
	t.queue_free()
	# porta e deviatore comandati dalla missione (regole vere)
	var t2 := TavoloFisico.new(p.desc)
	add_child(t2)
	var regole: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	regole.salva_record = false
	add_child(regole)
	regole.collega(t2)
	regole.nuova_partita()
	for i in 600:
		await get_tree().physics_frame
	_prova("missione: all'inizio apre la porta e porta il deviatore in B", t2.porte_aperte["porta1"] and t2.lame_in_b["dev"])
	regole.queue_free()
	t2.queue_free()

func _piano_staccato() -> void:
	for sotto in [false, true]:
		var p := ProgettoEditor.new()
		p.esegui({"comando": "nuovo", "modello": "base", "nome": "Piano"})
		p.esegui({"comando": "aggiungi", "tipo": "piani", "id": "pz", "punti": [[180, 300], [450, 300], [450, 480], [180, 480]]})
		if sotto:
			p.esegui({"comando": "imposta", "id": "pz", "campo": "passa_sotto", "valore": true})
		var t := TavoloFisico.new(p.desc)
		add_child(t)
		await get_tree().physics_frame
		var b := t.genera_pallina(Vector2(315, 620), Vector2(0, -1400))
		b.dal_lancio = 9.0
		var dentro := false
		var rimbalzo := false
		for i in 240:
			await get_tree().physics_frame
			if not is_instance_valid(b):
				break
			if b.livello == 0 and Geometry2D.is_point_in_polygon(b.global_position, PackedVector2Array([Vector2(190, 310), Vector2(440, 310), Vector2(440, 470), Vector2(190, 470)])):
				dentro = true
			if b.global_position.y > 490.0 and b.linear_velocity.y > 200.0 and i > 5:
				rimbalzo = true
		if sotto:
			_prova("piano sui pilastri: la pallina del tavolo ci passa sotto", dentro)
		else:
			_prova("piano staccato: la pallina del tavolo ci sbatte contro (non entra)", not dentro and rimbalzo)
			# sul piano: la pallina messa lassù resta sul piano e non cade attraverso il fianco
			t.togli_tutte()
			await get_tree().physics_frame
			var c := t.genera_pallina(Vector2(315, 400), Vector2(500, -300))
			c.dal_lancio = 9.0
			c.imposta_livello(int(p.pezzo("pz")["livello"]), 40.0)
			for i in 240:
				await get_tree().physics_frame
			_prova("piano staccato: la pallina sul piano resta sul piano", is_instance_valid(c) and c.livello > 0)
			t.queue_free()
			await get_tree().physics_frame
			# con una RAMPA che finisce dentro il piano la pallina ci sale (il fianco non la ferma)
			p.esegui({"comando": "aggiungi", "tipo": "rampe", "id": "rs", "punti": [[120, 760], [110, 560], [220, 420]]})
			t = TavoloFisico.new(p.desc)
			add_child(t)
			await get_tree().physics_frame
			var salite := 0
			for k in 3:
				var d := t.genera_pallina(Vector2(122, 830), Vector2(0, -1500.0 - 250.0 * k))
				d.dal_lancio = 9.0
				var su := false
				for i in 300:
					await get_tree().physics_frame
					if is_instance_valid(d) and d.livello > 0 and not d.sul_binario() and Geometry2D.is_point_in_polygon(d.global_position, PackedVector2Array([Vector2(180, 300), Vector2(450, 300), Vector2(450, 480), Vector2(180, 480)])):
						su = true
						break
				if su:
					salite += 1
				t.togli_tutte()
				await get_tree().physics_frame
			_prova("piano staccato: con la rampa la pallina sale sul piano (%d/3)" % salite, salite >= 2)
		t.queue_free()
		await get_tree().physics_frame

## dove è basso le sue pareti fermano la pallina del tavolo; si sale solo dalla bocca, larga come l'ingresso.
func _nastro_solido() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Nastro"})
	var rn := p.esegui({"comando": "aggiungi", "tipo": "nastri", "punti": [[315, 1005], [105, 315]]})
	var idn := str(rn.get("id", "nastro_1"))
	p.esegui({"comando": "punto", "id": idn, "indice": "ingresso", "larghezza": 200.0})
	p.esegui({"comando": "punto", "id": idn, "indice": 1, "altezza": 90.0})
	var t := TavoloFisico.new(p.desc)
	add_child(t)
	var ev: Array = []
	t.evento.connect(func(tipo, id, _q): ev.append(tipo + ":" + id))
	await get_tree().physics_frame
	# di lato, dove il nastro è basso: la pallina ci sbatte e non arriva alla linea centrale
	var centro := Vector2(315, 1005).lerp(Vector2(105, 315), 0.25)
	var b := t.genera_pallina(centro + Vector2(150, 0), Vector2(-1500, 0))
	b.dal_lancio = 9.0
	var passata := false
	for i in 120:
		await get_tree().physics_frame
		if is_instance_valid(b) and not b.sul_binario() and b.global_position.x < centro.x:
			passata = true
	_prova("nastro alzato: di lato la pallina ci sbatte (non lo attraversa)", not passata)
	t.togli_tutte()
	await get_tree().physics_frame
	# dalla bocca larga, anche lontano dal centro: la pallina sale sul nastro
	var dir := (Vector2(105, 315) - Vector2(315, 1005)).normalized()
	var lato := dir.orthogonal()
	var salite := 0
	for off in [-70.0, 0.0, 70.0]:
		ev.clear()
		var c := t.genera_pallina(Vector2(315, 1005) - dir * 60.0 + lato * off, dir * 1900.0)
		c.dal_lancio = 9.0
		var su := false
		for i in 240:
			await get_tree().physics_frame
			if is_instance_valid(c) and c.sul_binario() and c.altezza > 40.0:
				su = true
				break
		if su:
			salite += 1
		t.togli_tutte()
		await get_tree().physics_frame
	_prova("nastro alzato: dalla bocca larga si sale anche di lato (%d/3)" % salite, salite == 3)
	t.queue_free()
	await get_tree().physics_frame

## v0.17.2: pallina prigioniera aggiunta dall'editor, sul motore vero.
func _prigioniera() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prigioniera"})
	var r := p.esegui({"comando": "aggiungi", "tipo": "captive", "pos": [317, 420]})
	var id := str(r.get("id", ""))
	_prova("prigioniera: aggiunta con canale, fermo e bersaglio", r["ok"] and p.pezzo(id).has("bersaglio") and p.desc["muri"].filter(func(m): return str(m.get("da_captive", "")) == id).size() == 1)
	_prova("prigioniera: il canale non dà varchi pericolosi", ControlliEditor.varchi(p.desc).filter(func(v): return id + "@canale" in v["pezzi"]).is_empty())
	var t := TavoloFisico.new(p.desc)
	add_child(t)
	var ev: Array = []
	t.evento.connect(func(tipo, i, _q): ev.append(tipo + ":" + i))
	await get_tree().physics_frame
	var b := t.genera_pallina(Vector2(317, 600), Vector2(0, -1600))
	b.dal_lancio = 9.0
	for i in 240:
		await get_tree().physics_frame
		if ev.has("captive:" + id):
			break
	_prova("prigioniera: colpita, corre al bersaglio in fondo (evento)", ev.has("captive:" + id))
	var dentro := false
	for i in 240:
		await get_tree().physics_frame
		if is_instance_valid(b) and b.global_position.distance_to(Vector2(317, 420 - 45)) < 30.0:
			dentro = true
	var cb: Node2D = t.captive[id]
	_prova("prigioniera: la pallina di gioco non entra nel canale, la prigioniera torna a casa", not dentro and cb.global_position.distance_to(Vector2(317, 420)) < 20.0)
	t.queue_free()
	await get_tree().physics_frame

## v0.19: bumper OVALE (elemento da immagine): la pallina sbatte sulla forma vera, non sul cerchio.
func _bumper_ovale() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Ovale"})
	p.esegui({"comando": "aggiungi", "tipo": "bumper", "id": "ov", "pos": [317, 400], "valori": {"raggio": 60.0, "raggio_y": 15.0, "forza": 900.0}})
	var t := TavoloFisico.new(p.desc)
	add_child(t)
	var ev: Array = []
	t.evento.connect(func(tipo, id, _q): ev.append(tipo + ":" + id))
	await get_tree().physics_frame
	var b := t.genera_pallina(Vector2(357, 600), Vector2(0, -1500))
	b.dal_lancio = 9.0
	var min_y := 9999.0
	for i in 200:
		await get_tree().physics_frame
		if is_instance_valid(b):
			min_y = minf(min_y, b.global_position.y)
	_prova("bumper ovale: colpito sulla forma ovale (non sul cerchio grande)", ev.has("bumper:ov") and min_y > 400.0 + 15.0 and min_y < 400.0 + 45.0)
	t.queue_free()
	await get_tree().physics_frame

## v0.19: rampa da immagine: pareti larghe come il disegno, la pallina sale entrando di lato e arriva in cima.
func _rampa_da_immagine() -> void:
	var img := Image.create(120, 300, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.3, 0.5, 0.9))
	var f := ProjectSettings.globalize_path("user://rampa_prova.png")
	img.save_png(f)
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "RampaImg"})
	var r := p.esegui({"comando": "elemento_da_immagine", "file": f, "categoria": "rampa", "pos": [200, 600]})
	var ra := p.pezzo(str(r.get("id", "")))
	_prova("rampa da immagine: creata con immagine e larghezza del disegno", r["ok"] and PittorePezzi.sostituisce(ra) and float(ra["larghezza"]) >= 34.0)
	var t := TavoloFisico.new(p.desc)
	add_child(t)
	await get_tree().physics_frame
	var bin: Binario = t.rampe[ra["id"]]
	_prova("rampa da immagine: il motore usa la sua larghezza", bin.larga() and is_equal_approx(bin.mezza(0.0), float(ra["larghezza"]) * 0.5))
	var a: Vector3 = ra["punti"][0]
	var b: Vector3 = ra["punti"][1]
	var dir := (Vector2(b.x, b.y) - Vector2(a.x, a.y)).normalized()
	var bp := t.genera_pallina(Vector2(a.x, a.y) - dir * 50.0 + dir.orthogonal() * float(ra["larghezza"]) * 0.3, dir * 2200.0)
	bp.dal_lancio = 9.0
	var su := false
	for i in 300:
		await get_tree().physics_frame
		if is_instance_valid(bp) and bp.sul_binario() and bp.altezza > 30.0:
			su = true
			break
	_prova("rampa da immagine: la pallina entra di lato e sale", su)
	t.queue_free()
	await get_tree().physics_frame


func _segreti_e_classifica() -> void:
	var d := {"segreti": [
		{"id": "raf", "nome": "Raffica", "tipo": "raffica", "quando": {"tipo": "bumper"}, "volte": 3, "secondi": 2.0, "punti": 100},
		{"id": "fila", "nome": "Fila", "tipo": "di_fila", "ids": ["r1", "b1", "r1"], "punti": 100},
		{"id": "entro", "nome": "Entro", "tipo": "entro", "primo": "kb", "poi": "r1", "secondi": 5.0, "punti": 100},
		{"id": "tutti", "nome": "Tutti", "tipo": "tutti", "ids": ["s1", "s2"], "punti": 100}]}
	var sg := Segreti.new(d)
	sg.azzera_partita()
	sg.evento("bumper", "x", 0.0)
	sg.evento("bumper", "y", 3.0)
	_prova("segreto raffica: colpi lenti non bastano", sg.evento("bumper", "x", 3.5).is_empty())
	_prova("segreto raffica: 3 colpi in 2 s lo scoprono", sg.evento("bumper", "x", 4.0).size() == 1 and sg.scoperti.has("raf"))
	_prova("segreto: una volta sola per partita", sg.evento("bumper", "x", 4.1).is_empty() and sg.evento("bumper", "x", 4.2).is_empty())
	sg.evento("rampa", "r1", 5.0)
	sg.evento("buca", "zz", 5.5)                         # (pezzo fuori elenco: non interrompe)
	sg.evento("rampa", "r1", 6.0)                        # sbagliato: riparte da r1
	sg.evento("buca", "b1", 6.5)
	_prova("segreto di fila: rampa, buca, rampa", sg.evento("rampa", "r1", 7.0).any(func(x): return x["id"] == "fila"))
	sg.evento("kickback", "kb", 10.0)
	_prova("segreto entro: troppo tardi non vale", not sg.evento("rampa", "r1", 16.0).any(func(x): return x["id"] == "entro"))
	sg.evento("kickback", "kb", 20.0)
	_prova("segreto entro: rampa entro 5 s dal kickback", sg.evento("rampa", "r1", 22.0).any(func(x): return x["id"] == "entro"))
	sg.evento("sensore", "s1", 30.0)
	sg.azzera_pallina()
	_prova("segreto tutti: la pallina nuova ricomincia", sg.evento("sensore", "s2", 31.0).is_empty())
	_prova("segreto tutti: tutti nella stessa pallina", sg.evento("sensore", "s1", 32.0).size() == 1)
	sg.azzera_partita()
	_prova("partita nuova: i segreti si possono riscoprire", sg.scoperti.is_empty())
	# classifica (senza file)
	var cl := ClassificaTavolo.new("prova_test", false)
	_prova("classifica: vuota = 11 posti liberi, 0 punti fuori", cl.voci.size() == 11 and cl.posizione(0) == -1 and cl.posizione(500) == 0)
	cl.inserisci("ABC", 5000)
	cl.inserisci("XYZ", 9000)
	_prova("classifica: in ordine dal migliore", cl.voci[0][0] == "XYZ" and cl.voci[1][0] == "ABC" and cl.posizione(6000) == 1)
	_prova("classifica: testo per il menu", cl.testo().begins_with(" 1.  XYZ"))

## v0.31: CONQUISTA DEI TERRITORI (Color Domination Pinball): inchiostro, luci, conquista, rivali con preavviso,
## difesa, armi, torrette catturate. Senza fisica: gli eventi si simulano.
func _conquista() -> void:
	var r := _regole()
	var pitture: Array = []
	r.pittura.connect(func(cosa, d): pitture.append(cosa))
	var d := {"rampe": [{"id": "rampa_a", "punti": [Vector3(0, 0, 0), Vector3(0, -100, 40)]}],
		"territori": [{"id": "ta", "nome": "A", "pos": Vector2(100, 100), "dim": Vector2(100, 80), "luci": 3, "tiri": "rampa_a, b1"},
			{"id": "tb", "nome": "B", "pos": Vector2(400, 100), "dim": Vector2(100, 80), "luci": 2, "tiri": "b2"}],
		"torrette": [{"id": "to1", "pos": Vector2(250, 300), "cattura": 8.0}],
		"conquista": {"inchiostro": {"max": 30.0, "ricarica": ["base"]}, "rivali": {"primo": 50.0, "intervallo": [20.0, 20.0], "preavviso": 3.0, "squadre": 1},
			"armi": [{"nome": "Sparacolore", "modo": "normale", "costo": 10.0}, {"nome": "Siluro", "modo": "grande", "costo": 10.0}, {"nome": "Ventaglio", "modo": "ventaglio", "costo": 10.0}]}}
	_prova("conquista: attiva solo con regole e territori", Conquista.attiva(d) and not Conquista.attiva({"conquista": {}}))
	var c := Conquista.new(d, r)
	_prova("conquista: tiri letti dal testo con le virgole", Conquista.tiri_di(d["territori"][0]) == ["rampa_a", "b1"])
	c.evento("rampa", "rampa_a", Vector2.ZERO, 1.0)
	c.evento("bumper", "b1", Vector2.ZERO, 1.5)
	_prova("conquista: 2 tiri = 2 luci, inchiostro 30 → 10", int(c.luci["ta"]) == 2 and is_equal_approx(c.inchiostro, 10.0))
	_prova("conquista: ogni luce dipinge una macchia", pitture.count("macchia") >= 2)
	c.evento("rampa", "rampa_a", Vector2.ZERO, 2.0)
	_prova("conquista: 3 luci = territorio del giocatore", int(c.proprietario["ta"]) == 1 and c.conquiste == 1)
	var luci_b := int(c.luci["tb"])
	c.evento("bumper", "b2", Vector2.ZERO, 2.5)
	_prova("conquista: senza inchiostro non si dipinge", int(c.luci["tb"]) == luci_b and messaggi.any(func(x): return x.begins_with("INCHIOSTRO FINITO")))
	c.evento("buca", "base", Vector2.ZERO, 3.0)
	_prova("conquista: la BASE ricarica l'inchiostro", is_equal_approx(c.inchiostro, 30.0))
	_prova("conquista: copertura 1 su 2 = 50%, moltiplicatore ×3", is_equal_approx(c.copertura(), 0.5) and c.moltiplicatore() == 3)
	# rivali: preavviso, poi conquista; difesa durante il preavviso
	c.tick(49.0)
	_prova("rivali: niente attacco prima del tempo", c.attacco.is_empty())
	c.tick(50.0)
	_prova("rivali: attacco ANNUNCIATO (preavviso)", not c.attacco.is_empty() and pitture.has("preavviso"))
	var bersaglio := str(c.attacco["territorio"])
	_prova("rivali: puntano prima ai territori del giocatore", bersaglio == "ta")
	c.tick(53.1)
	_prova("rivali: dopo il preavviso il territorio è perso", int(c.proprietario["ta"]) == 2 and pitture.has("tiro"))
	c.tick(73.2)
	var bers2 := str(c.attacco.get("territorio", ""))
	var tiro_difesa := "rampa_a" if bers2 == "ta" else "b2"
	c.evento("rampa" if bers2 == "ta" else "bumper", tiro_difesa, Vector2.ZERO, 74.0)
	_prova("rivali: colpire il territorio durante il preavviso lo DIFENDE", bers2 != "" and c.attacco.is_empty() and c.difese == 1)
	# congelamento
	c.attiva_potenziamento("congela", 80.0)
	c.tick(80.5)
	c.tick(94.0)
	_prova("congelamento: i rivali non attaccano", c.attacco.is_empty())
	# torretta catturata: spara il colore del giocatore su un territorio non suo
	var prima := pitture.count("tiro")
	c.evento("torretta", "to1", Vector2.ZERO, 300.0)
	_prova("torretta colpita: diventa del giocatore e spara", float(c.torretta_mia["to1"]) > 300.0 and pitture.count("tiro") == prima + 1)
	# armi
	c.nuova_partita()
	_prova("nuova partita: tutto neutro e inchiostro pieno", c.posseduti(1) == 0 and is_equal_approx(c.inchiostro, 30.0) and pitture.has("pulisci"))
	c.cambia_arma(1)
	c.evento("rampa", "rampa_a", Vector2.ZERO, 1.0)
	_prova("Siluro: il primo tiro carica (0 luci)", int(c.luci["ta"]) == 0)
	c.evento("rampa", "rampa_a", Vector2.ZERO, 2.0)
	_prova("Siluro: il secondo vale 3 luci (conquista)", int(c.proprietario["ta"]) == 1)
	c.cambia_arma(1)
	c.ricarica(Vector2.ZERO)
	c.evento("bumper", "b2", Vector2.ZERO, 3.0)
	_prova("Ventaglio: dipinge anche i territori vicini", int(c.luci["tb"]) >= 1)
	_prova("riga del tabellone", c.riga().begins_with("INCHIOSTRO"))
	r.queue_free()

## v0.31: CANNONE spara-pallina e TORRETTA nel motore vero (con fisica).
func _cannone_e_torretta() -> void:
	var d: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d["buche"] = [{"id": "can", "pos": Vector2(300, 600), "raggio": 16.0, "tipo": "cannone", "tempo": 9.0, "uscita_dir": Vector2(0, 1),
		"uscita_vel": 1200.0, "angolo_a": -1.5707963, "angolo_b": -1.5707963, "periodo": 4.0}]
	d["torrette"] = [{"id": "tor", "pos": Vector2(150, 400), "raggio": 13.0, "forza": 420.0}]
	var tav := TavoloFisico.new(d)
	add_child(tav)
	await get_tree().physics_frame
	var eventi: Array = []
	tav.evento.connect(func(tipo, id, _p): eventi.append(tipo + ":" + id))
	var b := tav.genera_pallina(Vector2(300, 560), Vector2(0, 300))
	for i in 60:
		await get_tree().physics_frame
	_prova("cannone: la pallina resta nella buca", b.tenuta and tav.cannone_carico())
	_prova("cannone: il tasto di lancio spara", tav.spara_cannoni())
	for i in 6:
		await get_tree().physics_frame
	_prova("cannone: spara dove punta la canna (in alto)", not b.tenuta and b.linear_velocity.y < -600.0 and eventi.has("cannone:can"))
	var b2 := tav.genera_pallina(Vector2(150, 340), Vector2(0, 600))
	for i in 40:
		await get_tree().physics_frame
	_prova("torretta: il piede respinge la pallina ed emette l'evento", eventi.has("torretta:tor") and b2.global_position.y < 400.0)
	tav.queue_free()

## v0.34 (28/11): i 5 modelli nuovi (idee dal tavolo pilota) e le regole di luce nuove.
func _modelli_034() -> void:
	var dt := {"dimensioni": Vector2(514, 1142), "bumper": [{"id": "b1"}], "spinner": [{"id": "s1"}], "rampe": [{"id": "r1"}],
		"sensori": [{"id": "c1"}], "bersagli": [{"id": "la", "gruppo": "parola"}, {"id": "lb", "gruppo": "parola"}, {"id": "lc", "gruppo": "parola"}, {"id": "solo"}],
		"buche": [{"id": "fuori", "tipo": "tiene", "pos": Vector2(300, -20)}, {"id": "piramide", "tipo": "tiene", "pos": Vector2(200, 500)},
			{"id": "drain", "tipo": "scarico", "pos": Vector2(257, 1130)}]}
	for k in ["parola", "battaglie", "lock", "mistero", "salva_veloce"]:
		_prova("modello %s: si crea sul tavolo di prova" % k, not ModelliMissioni.crea(k, dt).has("errore"))
	_prova("modello parola: le lettere sono il gruppo di bersagli", ModelliMissioni.crea("parola", dt)["fasi"][0]["ids"] == ["la", "lb", "lc"])
	_prova("modello lock: mai una buca fuori dal tavolo né lo scarico", ModelliMissioni.crea("lock", dt)["fasi"][0]["quando"]["id"] == "piramide")
	_prova("modello mistero: senza buche spiega perché", ModelliMissioni.crea("mistero", {"bumper": [{"id": "b"}]}).has("errore"))
	# battaglie: ogni volta una variante diversa
	var d := dt.duplicate()
	var bt := ModelliMissioni.crea("battaglie", dt)
	bt["id"] = "bt"
	d["missioni"] = [bt]
	var mr := _m(d)
	var m: Mattoncini = mr[0]
	var r: RegoleBase = mr[1]
	var prima := m.variante
	var testo1 := m.riga()
	_prova("battaglie: parte con la prima sfida (%s)" % testo1, m.corrente == 0 and prima == 0 and bt["varianti"].size() >= 4)
	m.tick(40.0)
	m.tick(44.0)
	_prova("battaglie: tempo scaduto, la volta dopo è un'altra sfida (%s)" % m.riga(), m.corrente == 0 and m.variante == 1 and m.riga() != testo1)
	var vf: Array = m.fasi_di(bt)
	_prova("battaglie: le fasi sono quelle della sfida in gioco", vf == bt["varianti"][1]["fasi"])
	# lock: due palline bloccate, la terza buca = multiball
	var lk := ModelliMissioni.crea("lock", dt)
	lk["id"] = "lk"
	d = dt.duplicate()
	d["missioni"] = [lk]
	mr = _m(d)
	m = mr[0]
	r = mr[1]
	m.evento("buca", "piramide", Vector2.ZERO, 3.0)
	m.evento("buca", "piramide", Vector2.ZERO, 3.5)
	var info_l := {"luce_modo": "lock", "luce_parte": 2}
	_prova("lock: 2 palline bloccate, la luce del 2° lock è accesa", m.bloccate == 2 and RegiaDati.stato_luce(info_l, _con_missioni(m)) == 1
		and RegiaDati.stato_luce({"luce_modo": "lock", "luce_parte": 3}, _con_missioni(m)) == 0)
	m.evento("buca", "piramide", Vector2.ZERO, 4.0)
	_prova("lock: la terza libera tutte = multiball", r.multiball and m.bloccate == 0 and m.completate.has("lk"))
	# mistero: dopo il «accendi», la buca dà un premio a caso
	var ms := ModelliMissioni.crea("mistero", dt)
	ms["id"] = "ms"
	d = dt.duplicate()
	d["missioni"] = [ms]
	mr = _m(d)
	m = mr[0]
	r = mr[1]
	for i in 10:
		m.evento("spinner", "s1", Vector2.ZERO, 3.0 + i * 0.1)
	messaggi.clear()
	m.evento("buca", "piramide", Vector2.ZERO, 5.0)
	_prova("mistero: la buca dà il premio misterioso", messaggi.any(func(x): return str(x).begins_with(Testi.t("PREMIO MISTERIOSO"))) and m.completate.has("ms"))
	var tipi := {}
	for i in 200:
		tipi[m.misterioso(Vector2.ZERO)] = true
	_prova("mistero: escono premi diversi (%d tipi su 200 estrazioni)" % tipi.size(), tipi.size() >= 5)
	# salva-pallina veloce
	var sv := ModelliMissioni.crea("salva_veloce", dt)
	sv["id"] = "sv"
	d = dt.duplicate()
	d["missioni"] = [sv]
	mr = _m(d)
	m = mr[0]
	r = mr[1]
	r.t = 3.0
	for i in 15:
		m.evento("spinner", "s1", Vector2.ZERO, 3.0)
	_prova("salva veloce: per 20 s ogni pallina persa torna (anche due volte)", r.salva_tutte_fino > 22.0 and r.salva_attivo())
	# luci nuove
	r.moltiplicatore = 3
	r.punti_x = 2
	_prova("luci: bonus ×3 accende le luci ×2 e ×3, non la ×4", RegiaDati.stato_luce({"luce_modo": "bonus_x", "luce_parte": 3}, r) == 1
		and RegiaDati.stato_luce({"luce_modo": "bonus_x", "luce_parte": 4}, r) == 0 and RegiaDati.stato_luce({"luce_modo": "punti_x", "luce_parte": 2}, r) == 1)
	var pw := ModelliMissioni.crea("parola", dt)
	pw["id"] = "pw"
	d = dt.duplicate()
	d["missioni"] = [pw]
	mr = _m(d)
	m = mr[0]
	r = mr[1]
	m.evento("bersaglio", "la", Vector2.ZERO, 3.0)
	var rl := _con_missioni(m)
	_prova("luci: lettera presa accesa, lettera da prendere lampeggia", RegiaDati.stato_luce({"luce_modo": "lettera", "luce_rif": "la"}, rl) == 1
		and RegiaDati.stato_luce({"luce_modo": "lettera", "luce_rif": "lb"}, rl) == 2)

func _luci_ritmo() -> void:
	var r := _regole()
	var info := {"luce_modo": "lampeggia", "luce_schema": "0010", "luce_passo": 0.5}
	var stati := []
	for k in 4:
		r.t = k * 0.5 + 0.1
		stati.append(RegiaDati.stato_luce(info, r))
	_prova("luci: ritmo del tavolo importato rispettato (0010 ogni 0,5 s): %s" % str(stati), stati == [0, 0, 1, 0])
	var dt := {"bumper": [{"id": "b1"}], "spinner": [{"id": "s1"}], "rampe": [{"id": "r1"}]}
	var bt := ModelliMissioni.crea("battaglie", dt)
	bt["id"] = "bt"
	var sp := ModelliMissioni.crea("spinner", dt)
	sp["id"] = "sp"
	var d := dt.duplicate()
	d["missioni"] = [sp, bt]
	var mr := _m(d)
	var m: Mattoncini = mr[0]
	var lb := {"luce_modo": "missione_in_corso", "luce_rif": "@battaglie"}
	var prima := RegiaDati.stato_luce(lb, _con_missioni(m))
	for i in 30:
		m.evento("spinner", "s1", Vector2.ZERO, 3.0)
	m.tick(6.0)
	_prova("luci delle battaglie: spente durante un'altra missione, lampeggiano durante le battaglie", prima == 0 and m.corrente == 1
		and RegiaDati.stato_luce(lb, _con_missioni(m)) == 2)

## Regole dei tavoli nuovi (fuori scena) con le missioni date: per leggere le luci che dipendono dalle missioni.
func _con_missioni(m: Mattoncini) -> RegoleBase:
	var rt: RegoleBase = load("res://addons/themelooh_pinball_studio/tavoli/base/regole_tavolo.gd").new()
	rt.set("missioni", m)
	rt.free.call_deferred()
	return rt

## v0.34: «cambia missione se non avanzi»: una missione ferma lascia il posto alla successiva, poi torna.
func _cambio_missione() -> void:
	var d := {"bumper": [{"id": "b1"}], "spinner": [{"id": "s1"}], "missioni_avvio": {"tipo": "subito", "cambia_dopo": 30.0},
		"missioni": [{"id": "dura", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 5}]}, {"id": "facile", "fasi": [{"quando": {"tipo": "spinner"}, "volte": 1}]}]}
	var mr := _m(d)
	var m: Mattoncini = mr[0]
	m.evento("bumper", "b1", Vector2.ZERO, 20.0)
	m.tick(45.0)
	_prova("cambio missione: un progresso rimanda il cambio", m.corrente == 0)
	m.tick(51.0)
	m.tick(53.0)
	_prova("cambio missione: ferma da 30 s → parte la successiva", m.corrente == 1)
	m.evento("spinner", "s1", Vector2.ZERO, 54.0)
	m.tick(57.0)
	_prova("cambio missione: finita l'altra, torna quella saltata", m.completate.has("facile") and m.corrente == 0)
	var d2 := d.duplicate(true)
	d2["missioni_avvio"] = {"tipo": "subito"}
	mr = _m(d2)
	m = mr[0]
	m.tick(200.0)
	_prova("cambio missione spento (come prima): si resta sulla missione", m.corrente == 0)

## G6-D (03/12/2026): un evento che arriva mentre NESSUNA missione è in corso non deve perdersi.
## `inizio_pallina` mette una pausa di 1,5 s prima di armare la prossima missione: un sensore toccato subito dopo il lancio
## (skill shot!) arrivava in quella pausa e veniva buttato via. Con il codice di prima questa prova FALLISCE.
func _test_evento_in_attesa() -> void:
	var r := _regole()
	var d := {"bumper": [{"id": "b1"}], "bersagli": [], "rampe": [], "buche": [], "muri": [],
		"missioni": [{"id": "m_sens", "nome": "Sensore", "fasi": [{"quando": {"tipo": "sensore"}, "volte": 1}], "premio": {"punti": 50}}]}
	var m := Mattoncini.new(d, r)
	m.nuova_partita()
	m.inizio_pallina(0.0)                     # pausa: nessuna missione armata fino a t = 1,5 s
	m.evento("sensore", "s1", Vector2.ZERO, 0.2)   # arriva DURANTE la pausa
	_prova("evento in attesa: mentre nessuna missione è in corso l'evento non fa partire niente", m.corrente < 0 and m.completate.is_empty())
	m.tick(1.6)                               # ora la missione si arma
	_prova("evento in attesa: l'evento arrivato durante la pausa conta per la missione appena partita",
		m.completate.has("m_sens") and r.punti >= 50)
	# e un evento VECCHIO (oltre la finestra di 2 s) non deve contare per una missione che parte dopo
	var r2 := _regole()
	var m2 := Mattoncini.new(d, r2)
	m2.nuova_partita()
	m2.inizio_pallina(0.0)
	m2.evento("sensore", "s1", Vector2.ZERO, 0.2)
	m2.tick(3.0)                              # 2,8 s dopo: fuori dalla finestra di attesa
	_prova("evento in attesa: un evento troppo vecchio non conta (niente missioni «indietro nel tempo»)", not m2.completate.has("m_sens"))

## R9 (06/12/2026): PUNTI AGLI EVENTI DEI PEZZI letti dallo script di VPX (editor/regole_script_vpx.gd) e applicati dal
## gioco (tavoli/base/regole_tavolo.gd) SOLO per quel pezzo/evento; un tavolo senza punti del tavolo dà gli stessi punti
## di prima. Script finto con tutti i casi del compito: numero fisso, variabile con assegnazione, AddScore2, due
## AddScore, If, raccolta, variabile non risolta e tavolo con le regole nella ROM.
func _test_punti_script() -> void:
	var script := """Sub AddScore(points)
    If(Tilted = False)Then
        Score(CurrentPlayer) = Score(CurrentPlayer) + points * PlayfieldMultiplier(CurrentPlayer)
    End if
End Sub

Sub AddScore2(points)
    Score(CurrentPlayer) = Score(CurrentPlayer) + points
End Sub

Dim BumperValue(4)
BumperValue(i) = 210

Sub B1_Hit
    AddScore 1000
End Sub

Sub B2_Hit
    AddScore BumperValue(CurrentPlayer)
End Sub

Sub B3_Hit
    AddScore2 700
End Sub

Sub B4_Hit
    AddScore 100
    AddScore 200
End Sub

Sub B5_Hit
    If Qualcosa Then
        AddScore 5000
    Else
        AddScore 10000
    End If
End Sub

Sub coll_Hit(idx)
    AddScore 42
End Sub

Sub U1_Hit
    AddScore AltroValore
End Sub
"""
	var pezzi := [{"id": "b1", "vpx": "B1", "lista": "bumper"}, {"id": "b2", "vpx": "B2", "lista": "bumper"},
		{"id": "b3", "vpx": "B3", "lista": "bumper"}, {"id": "b4", "vpx": "B4", "lista": "bumper"},
		{"id": "b5", "vpx": "B5", "lista": "bumper"}, {"id": "c1", "vpx": "c1", "lista": "sensori"},
		{"id": "u1", "vpx": "U1", "lista": "bumper"}]
	var r := RegoleScriptVPX.analizza_testo(script, {"coll": ["c1"]}, pezzi)
	var p: Dictionary = r["punti"]
	_prova("punti script: numero fisso (AddScore 1000)", int(p["b1"]["bumper"]["punti"]) == 1000 and not bool(p["b1"]["bumper"]["condizionato"]))
	_prova("punti script: variabile con l'assegnazione nello script (BumperValue = 210)",
		int(p["b2"]["bumper"]["punti"]) == 210 and str(p["b2"]["bumper"]["variabile"]) == "BumperValue")
	_prova("punti script: AddScore2 trovata dal corpo, non dal nome", int(p["b3"]["bumper"]["punti"]) == 700 and str(p["b3"]["bumper"]["da"]) == "b3_hit")
	_prova("punti script: due AddScore incondizionati si sommano (100+200)", int(p["b4"]["bumper"]["punti"]) == 300)
	_prova("punti script: dentro un If vale il primo valore ed è condizionato",
		int(p["b5"]["bumper"]["punti"]) == 5000 and bool(p["b5"]["bumper"]["condizionato"]))
	_prova("punti script: raccolta <raccolta>_Hit(idx) agganciata al pezzo", int(p["c1"]["sensore"]["punti"]) == 42)
	_prova("punti script: variabile non certa NON inventata (dichiarata nei non risolti)",
		not p.has("u1") and (r["riassunto"]["non_risolti"] as Array).any(func(e): return str(e.get("da", "")) == "u1_hit"))
	var molt: Array = r["riassunto"]["moltiplicatori"]
	_prova("punti script: il moltiplicatore del piano è solo il suo nome", molt.has("PlayfieldMultiplier"))
	var rom := RegoleScriptVPX.analizza_testo("Sub B1_Hit\n    vpmTimer.PulseSw 52\nEnd Sub", {}, pezzi)
	_prova("punti script: tavolo con le regole nella ROM dichiarato", bool(rom["riassunto"]["rom"])
		and RegoleScriptVPX.riassunto({"regole_importate": rom["riassunto"]}).contains("ROM"))
	# ---- il gioco applica i punti del tavolo al posto dei nostri, solo per quel pezzo/evento
	var d: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d["punti_pezzi"] = {"bumper_palco": {"bumper": {"punti": 4321, "da": "Bumper1_Hit", "condizionato": false, "variabile": ""}}}
	var rt: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rt.salva_record = false
	rt.tavolo = TavoloFisico.new(d)
	add_child(rt)
	rt.stato = RegoleBase.GIOCO
	rt.punti = 0
	rt._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)
	_prova("punti script nel gioco: quelli del tavolo al posto dei nostri", rt.punti == 4321)
	rt._evento_tavolo("bersaglio", "fila_t0", Vector2.ZERO)
	_prova("punti script nel gioco: gli altri pezzi/eventi tengono i nostri punti", rt.punti == 4321 + 500)
	# tavolo senza punti del tavolo: punteggio identico a prima (bumper 100, fionda 10)
	var d2: Dictionary = load("res://tests/test_motore.gd").descrizione()
	var rt2: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rt2.salva_record = false
	rt2.tavolo = TavoloFisico.new(d2)
	add_child(rt2)
	rt2.stato = RegoleBase.GIOCO
	rt2.punti = 0
	rt2._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)
	rt2._evento_tavolo("fionda", "f1", Vector2.ZERO)
	_prova("punti script: tavolo senza punti del tavolo identico a prima (100+10)", rt2.punti == 110)
	rt.queue_free()
	rt2.queue_free()

## R9B (06/12/2026): BONUS DI FINE PALLINA e MOLTIPLICATORE letti dallo script di VPX (editor/regole_script_vpx.gd) e
## giocati da tavoli/base/regole_tavolo.gd. Script finto con 3 voci, contatori alzati da eventi di pezzi (uno dentro un
## If), una raccolta, il moltiplicatore con il massimo scritto e la Sub che lo alza.
func _test_bonus_script() -> void:
	var script := """Const MaxMultiplier = 4
Dim LaneBonus, TargetBonus, RampBonus
Dim BonusMultiplier(4)
Dim BonusHeldPoints(4)

Sub AddScore(points)
    Score(CurrentPlayer) = Score(CurrentPlayer) + points
End Sub

Sub ResetForNewGame()
    Dim i
    For i = 1 To 4
        BonusMultiplier(i) = 1
        BonusHeldPoints(i) = 0
    Next
    LaneBonus = 0
    TargetBonus = 0
    RampBonus = 0
End Sub

Sub M1_Hit
    If Tilted Then Exit Sub
    LaneBonus = LaneBonus + 1
    AddScore 5000
End Sub

Sub M2_Hit
    If AltreCondizioni = 1 Then
        TargetBonus = TargetBonus + 2
    End If
    AddScore 5000
End Sub

Sub coll_Hit(idx)
    RampBonus = RampBonus + 1
End Sub

Sub CheckBonusX
    If LightA.State + LightB.State = 2 Then
        AddBonusMultiplier 1
    End If
End Sub

Sub M3_Hit
    LaneBonus = LaneBonus + 1
    CheckBonusX
End Sub

Sub AddBonusMultiplier(n)
    Dim NewBonusLevel
    if(BonusMultiplier(CurrentPlayer) + n <= MaxMultiplier)then
        NewBonusLevel = BonusMultiplier(CurrentPlayer) + n
        SetBonusMultiplier(NewBonusLevel)
    Else
        AddScore 50000
    End If
End Sub

Sub SetBonusMultiplier(Level)
    BonusMultiplier(CurrentPlayer) = Level
End Sub

Sub EndOfBall()
    Dim AwardPoints, TotalBonus
    If NOT Tilted Then
        AwardPoints = LaneBonus * 1000
        TotalBonus = AwardPoints
        DMD CL(FormatScore(AwardPoints)), CL("LANE BONUS " & LaneBonus), "", eBlink, eNone, eNone, 800, False, ""
        AwardPoints = TargetBonus * 2000
        TotalBonus = TotalBonus + AwardPoints
        DMD CL(FormatScore(AwardPoints)), CL("TARGET HITS " & TargetBonus), "", eBlink, eNone, eNone, 800, False, ""
        AwardPoints = RampBonus * 10000
        TotalBonus = TotalBonus + AwardPoints
        TotalBonus = TotalBonus * BonusMultiplier(CurrentPlayer) + BonusHeldPoints(CurrentPlayer)
        AddScore TotalBonus
    End If
End Sub
"""
	var pezzi := [{"id": "m1", "vpx": "M1", "lista": "bumper"}, {"id": "m2", "vpx": "M2", "lista": "bumper"},
		{"id": "m3", "vpx": "M3", "lista": "bumper"}, {"id": "c1", "vpx": "c1", "lista": "sensori"}]
	var r := RegoleScriptVPX.analizza_testo(script, {"coll": ["c1"]}, pezzi)
	var b: Dictionary = r["bonus"]
	_prova("bonus script: la Sub di fine pallina si trova dal corpo", not b.is_empty() and str(b.get("sub", "")) == "endofball")
	var voci: Array = b.get("voci", [])
	_prova("bonus script: 3 voci contatore × valore con l'etichetta della stringa vicina",
		voci.size() == 3 and str(voci[0]["nome"]) == "LANE BONUS" and str(voci[0]["contatore"]) == "LaneBonus"
		and int(voci[0]["valore"]) == 1000 and str(voci[1]["nome"]) == "TARGET HITS" and int(voci[1]["valore"]) == 2000
		and int(voci[2]["valore"]) == 10000)
	var p_lane: Array = voci[0]["pezzi"]
	_prova("bonus script: gli eventi dei pezzi che alzano il contatore (m1 e m3, non condizionati)",
		(p_lane as Array).any(func(x): return str(x["id"]) == "m1" and str(x["evento"]) == "bumper" and int(x["quanto"]) == 1)
		and (p_lane as Array).any(func(x): return str(x["id"]) == "m3")
		and not (p_lane as Array).any(func(x): return bool(x["condizionato"])))
	var p_targ: Array = voci[1]["pezzi"]
	_prova("bonus script: incremento di 2 dentro un If → quanto=2 e condizionato",
		(p_targ as Array).any(func(x): return str(x["id"]) == "m2" and int(x["quanto"]) == 2 and bool(x["condizionato"])))
	var p_ramp: Array = voci[2]["pezzi"]
	_prova("bonus script: incremento che arriva dalla raccolta (coll_Hit → pezzo c1)",
		(p_ramp as Array).any(func(x): return str(x["id"]) == "c1" and str(x["evento"]) == "sensore"))
	_prova("bonus script: in tilt il bonus non si dà (le voci stanno dentro If NOT Tilted)", not bool(b.get("in_tilt", true)))
	var m: Dictionary = b.get("moltiplicatore", {})
	_prova("bonus script: moltiplicatore con nome, valore iniziale e massimo scritto (×1, max 4)",
		str(m.get("nome", "")) == "BonusMultiplier" and int(m.get("iniziale", 0)) == 1 and int(m.get("massimo", 0)) == 4)
	var da: Array = m.get("da", [])
	var alza_da_pezzo := false
	for x in da:
		if str(x.get("sub", "")) != "addbonusmultiplier":
			continue
		for p in (x.get("pezzi", []) as Array):
			if str(p["id"]) == "m3":
				alza_da_pezzo = true
	_prova("bonus script: chi alza il moltiplicatore (AddBonusMultiplier, dai pezzi che ci arrivano)", alza_da_pezzo)
	_prova("bonus script: il riassunto del diario dice le voci e il moltiplicatore",
		RegoleScriptVPX.riassunto({"regole_importate": r["riassunto"]}).contains("LANE BONUS")
		and RegoleScriptVPX.riassunto({"regole_importate": r["riassunto"]}).contains("BonusMultiplier"))
	# ---- il gioco: contatori alzati dagli eventi, voci del tavolo, totale × moltiplicatore letto, tilt
	var d: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d["classifica"] = false
	d["bonus_tavolo"] = {"voci": [
			{"nome": "LANE BONUS", "contatore": "LaneBonus", "valore": 1000,
				"pezzi": [{"id": "bumper_palco", "evento": "bumper", "quanto": 1, "condizionato": false}]},
			{"nome": "TARGET HITS", "contatore": "TargetBonus", "valore": 2000,
				"pezzi": [{"id": "fila_t0", "evento": "bersaglio", "quanto": 2, "condizionato": true}]}],
		"moltiplicatore": {"nome": "BonusMultiplier", "iniziale": 3, "massimo": 5, "da": []}, "in_tilt": false}
	var rt: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rt.salva_record = false
	rt.collega(TavoloFisico.new(d))
	add_child(rt)
	rt.stato = RegoleBase.GIOCO
	rt.punti = 0
	rt.moltiplicatore = rt.moltiplicatore_iniziale()
	_prova("bonus nel gioco: il moltiplicatore parte dal valore iniziale letto (3)", rt.moltiplicatore == 3)
	rt._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)
	rt._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)
	rt._evento_tavolo("bersaglio", "fila_t0", Vector2.ZERO)
	var voci_g: Array = rt._voci_bonus()
	_prova("bonus nel gioco: le voci sono quelle del tavolo, coi contatori alzati dagli eventi (2×1000 + 2×2000)",
		voci_g.size() == 2 and int(voci_g[0][1]) == 2000 and int(voci_g[1][1]) == 4000)
	_prova("bonus nel gioco: totale × moltiplicatore (6.000 × 3 = 18.000)", rt.totale_bonus(voci_g) == 18000)
	rt.tavolo.tilt = true
	_prova("bonus nel gioco: in tilt niente bonus", rt.totale_bonus(voci_g) == 0)
	rt.tavolo.tilt = false
	rt.contatori = {}
	_prova("bonus nel gioco: contatori azzerati a inizio pallina", rt.totale_bonus(rt._voci_bonus()) == 0)
	rt.queue_free()
	# tavolo senza bonus del tavolo: voci identiche a prima (BUMPER e BERSAGLIO × 100)
	var d2: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d2["classifica"] = false
	var rt2: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rt2.salva_record = false
	rt2.collega(TavoloFisico.new(d2))
	add_child(rt2)
	rt2.stato = RegoleBase.GIOCO
	rt2.punti = 0
	rt2._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)
	rt2._evento_tavolo("bersaglio", "fila_t0", Vector2.ZERO)
	var voci_v: Array = rt2._voci_bonus()
	_prova("bonus nel gioco: tavolo senza bonus identico a prima (BUMPER 100 + BERSAGLIO 100)",
		voci_v.size() == 2 and str(voci_v[0][0]) == "BUMPER" and int(voci_v[0][1]) == 100
		and str(voci_v[1][0]) == "BERSAGLIO" and int(voci_v[1][1]) == 100 and rt2.totale_bonus(voci_v) == 200)
	# ---- R9C (06/12): il moltiplicatore dei punti si applica UNA volta sola, dentro `aggiungi_punti`; i chiamanti
	# passano i punti BASE. Prima i chiamanti passavano `PUNTI * punti_x` e `aggiungi_punti` moltiplicava di nuovo:
	# con punti_x=3 il bumper da 100 dava 900 invece di 300 (doppio moltiplicatore, difetto preesistente).
	# Con punti_x=1 i punti devono restare IDENTICI a prima: lo si prova su più eventi.
	rt2.punti = 0
	rt2.punti_x = 1
	for ev in [["bumper", "bumper_palco"], ["fionda", "fionda_sx"], ["rampa", "rampa_1"], ["buca", "buca_1"]]:
		var prima1: int = rt2.punti
		rt2._evento_tavolo(str(ev[0]), str(ev[1]), Vector2.ZERO)
		print("R9C punti_x=1: %s/%s → +%d" % [str(ev[0]), str(ev[1]), rt2.punti - prima1])
	_prova("R9C punti_x=1: eventi identici a prima (100+10+2000+1000 = 3110)", rt2.punti == 3110)
	rt2.punti = 0
	rt2.punti_x = 3
	rt2._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)
	print("R9C moltiplicatore dei punti: punti_x=3 bumper=100 → dati=%d (atteso 300)" % rt2.punti)
	_prova("R9C doppio moltiplicatore corretto: ×3 su bumper 100 = 300 (non 900)", rt2.punti == 300)
	rt2.queue_free()
	# premio di MISSIONE: stesso conto, una volta sola (10000 base: 10000 con punti_x=1, 30000 con punti_x=3).
	var dm: Dictionary = load("res://tests/test_motore.gd").descrizione()
	dm["classifica"] = false
	dm["missioni"] = [{"id": "mx", "nome": "Meteore", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 2}], "premio": {"punti": 10000}}]
	var mrm := _m(dm)
	var mm: Mattoncini = mrm[0]
	var rm: RegoleBase = mrm[1]
	mm.evento("bumper", "bumper_palco", Vector2.ZERO, 3.0)
	mm.evento("bumper", "bumper_palco", Vector2.ZERO, 3.5)
	_prova("R9C premio di missione con punti_x=1: 10000 (come prima)", mm.completate.has("mx") and rm.punti == 10000)
	var mrm3 := _m(dm)
	var mm3: Mattoncini = mrm3[0]
	var rm3: RegoleBase = mrm3[1]
	rm3.punti_x = 3
	mm3.evento("bumper", "bumper_palco", Vector2.ZERO, 3.0)
	mm3.evento("bumper", "bumper_palco", Vector2.ZERO, 3.5)
	_prova("R9C premio di missione con punti_x=3: 30000 (moltiplicato una volta sola)", mm3.completate.has("mx") and rm3.punti == 30000)
	rm.queue_free()
	rm3.queue_free()

## R9D (06/12/2026): BANCHI DI BERSAGLI letti dallo script di VPX (editor/regole_script_vpx.gd) e diventati MISSIONI a
## mattoncini. Script finto con un banco da 3 (condizione «somma degli stati = 3», premio con If/Else e una routine di
## effetti) e uno da 5 (condizione «tutti = 1 in And», contatore del bonus, raccolta, chiamate non lette).
func _test_banchi_script() -> void:
	var script := """Sub AddScore(points)
    Score(CurrentPlayer) = Score(CurrentPlayer) + points
End Sub

Dim MonstersKilled(4)
Dim BonusMultiplier(4)

Sub EndOfBall()
    Dim AwardPoints, TotalBonus
    If NOT Tilted Then
        AwardPoints = MonstersKilled(CurrentPlayer) * 5000
        TotalBonus = AwardPoints
        TotalBonus = TotalBonus * BonusMultiplier(CurrentPlayer)
        AddScore TotalBonus
    End If
End Sub

Sub LightEffect(n)
    Flasher1.Visible = 1
    LightZ.State = 1
End Sub

Sub TargetA_Hit
    AddScore 1000
    LightA.State = 1
    Check3BankTargets
End Sub

Sub TargetB_Hit
    AddScore 1000
    LightB.State = 1
    Check3BankTargets
End Sub

Sub TargetC_Hit
    AddScore 1000
    LightC.State = 1
    Check3BankTargets
End Sub

Sub Check3BankTargets
    If lightA.state + lightB.state + lightC.state = 3 Then
        LightA.state = 0
        LightB.state = 0
        LightC.state = 0
        LightEffect 1
        If LightZ.State = 1 Then
            AddScore 30000
        Else
            LightZ.State = 1
            AddScore 15000
        End If
    End If
End Sub

Sub TargetD_Hit
    AddScore 2000
    LightD.State = 1
    Check5BankTargets
End Sub

Sub TargetE_Hit
    AddScore 2000
    LightE.State = 1
    Check5BankTargets
End Sub

Sub TargetF_Hit
    AddScore 2000
    LightF.State = 1
    Check5BankTargets
End Sub

Sub TargetG_Hit
    AddScore 2000
    LightG.State = 1
    Check5BankTargets
End Sub

Sub coll_Hit(idx)
    LightH.State = 1
    Check5BankTargets
End Sub

Sub Check5BankTargets
    If LightD.State = 1 AND LightE.State = 1 AND LightF.State = 1 AND LightG.State = 1 AND LightH.State = 1 Then
        MonstersKilled(CurrentPlayer) = MonstersKilled(CurrentPlayer) + 1
        AddScore 50000
        FlashEffect 1
        DMD "FOUND", "ITEMS"
        LightD.State = 0
        LightE.State = 0
        LightF.State = 0
        LightG.State = 0
        LightH.State = 0
    End If
End Sub
"""
	var pezzi := [{"id": "ta", "vpx": "TargetA", "lista": "bersagli"}, {"id": "tb", "vpx": "TargetB", "lista": "bersagli"},
		{"id": "tc", "vpx": "TargetC", "lista": "bersagli"}, {"id": "td", "vpx": "TargetD", "lista": "bersagli"},
		{"id": "te", "vpx": "TargetE", "lista": "bersagli"}, {"id": "tf", "vpx": "TargetF", "lista": "bersagli"},
		{"id": "tg", "vpx": "TargetG", "lista": "bersagli"}, {"id": "h1", "vpx": "h1", "lista": "sensori"}]
	var luci := [{"id": "i_la", "vpx": "LightA"}, {"id": "i_lb", "vpx": "LightB"}, {"id": "i_lc", "vpx": "LightC"},
		{"id": "i_ld", "vpx": "LightD"}, {"id": "i_le", "vpx": "LightE"}, {"id": "i_lf", "vpx": "LightF"},
		{"id": "i_lg", "vpx": "LightG"}, {"id": "i_lh", "vpx": "LightH"}]
	var r := RegoleScriptVPX.analizza_testo(script, {"coll": ["h1"]}, pezzi, luci)
	var banchi: Array = r["banchi"]
	_prova("banchi script: due banchi trovati dal corpo", banchi.size() == 2)
	var b3: Dictionary = banchi[0] if banchi.size() > 0 else {}
	var b5: Dictionary = banchi[1] if banchi.size() > 1 else {}
	_prova("banchi script: banco da 3 (somma degli stati = 3) con le tre luci del nostro tavolo",
		str(b3.get("nome", "")) == "check3banktargets" and (b3.get("luci", []) as Array) == ["i_la", "i_lb", "i_lc"])
	var p3: Array = b3.get("pezzi", [])
	_prova("banchi script: i pezzi che accendono le luci (TargetA/B/C → LightA/B/C)",
		(p3 as Array).size() == 3 and (p3 as Array).any(func(x): return str(x["id"]) == "ta" and str(x["luce"]) == "i_la")
		and (p3 as Array).any(func(x): return str(x["id"]) == "tc" and str(x["luce"]) == "i_lc" and str(x["evento"]) == "bersaglio"))
	var pr3: Dictionary = b3.get("premio", {})
	_prova("banchi script: premio da 3 con If/Else = il ramo «prima volta» (15000) e condizionato",
		int(pr3.get("punti", 0)) == 15000 and bool(pr3.get("condizionato", false)))
	_prova("banchi script: il ramo «ripeti» resta scritto nella nota (30000)",
		(pr3.get("note", []) as Array).any(func(x): return str(x).contains("30000")))
	_prova("banchi script: la routine di effetti si salva solo come nome (LightEffect)",
		(pr3.get("effetti", []) as Array).has("lighteffect") and bool(b3.get("reset", false)))
	_prova("banchi script: banco da 5 (tutti = 1 in And), 4 bersagli + 1 pezzo della raccolta",
		str(b5.get("nome", "")) == "check5banktargets" and (b5.get("pezzi", []) as Array).size() == 5
		and (b5.get("pezzi", []) as Array).any(func(x): return str(x["id"]) == "h1" and str(x["evento"]) == "sensore"))
	var pr5: Dictionary = b5.get("premio", {})
	_prova("banchi script: premio da 5 senza condizioni (50000)", int(pr5.get("punti", 0)) == 50000 and not bool(pr5.get("condizionato", true)))
	_prova("banchi script: il contatore del bonus alzato dal banco (MonstersKilled +1)",
		(pr5.get("contatori", []) as Array).any(func(x): return str(x["nome"]) == "MonstersKilled" and int(x["quanto"]) == 1))
	_prova("banchi script: FlashEffect è un effetto (solo il nome), DMD resta dichiarata come non letta",
		(pr5.get("effetti", []) as Array).has("flasheffect") and (pr5.get("non_letti", []) as Array).has("dmd"))
	_prova("banchi script: il diario dice i banchi trovati",
		RegoleScriptVPX.riassunto({"regole_importate": r["riassunto"]}).contains("Banchi di bersagli"))
	# ---- le MISSIONI dell'editor nate dai banchi (mattoncini veri)
	var mis := RegoleScriptVPX.missioni_dai_banchi(banchi, {})
	_prova("banchi → missioni: una missione per banco, ripetibile e con l'origine dichiarata",
		mis.size() == 2 and bool(mis[0].get("ripeti", false)) and str(mis[0].get("origine", "")) == "dal tavolo originale"
		and str(mis[1].get("origine_sub", "")) == "check5banktargets")
	var f0: Dictionary = (mis[0].get("fasi", []) as Array)[0]
	_prova("banchi → missioni: modo «tutti» sui pezzi del banco, premio in punti",
		str(f0.get("modo", "")) == "tutti" and (f0.get("ids", []) as Array).size() == 3 and str(f0.get("quando", {}).get("tipo", "")) == "bersaglio"
		and int(mis[0].get("premio", {}).get("punti", 0)) == 15000)
	_prova("banchi → missioni: il contatore del bonus è un premio del mattoncino",
		(mis[1].get("premio", {}).get("bonus_contatori", []) as Array).size() == 1
		and str((mis[1].get("premio", {}).get("bonus_contatori", []) as Array)[0].get("contatore", "")) == "MonstersKilled")
	_prova("banchi → missioni: nome leggibile", str(mis[0].get("nome", "")) == "Banco di 3 bersagli")
	# ---- le luci del banco diventano le luci della missione; le regole del progettista non si toccano
	var dl := {"inserti": [{"id": "i_la", "luce_modo": ""}, {"id": "i_ld", "luce_modo": "colpito", "luce_da_script": true},
		{"id": "i_lb", "luce_modo": "accesa"}]}
	var fatte := RegoleScriptVPX.applica_luci_banchi(banchi, dl)
	_prova("banchi → luci: le luci del banco prendono «lettera» col pezzo da colpire (2 su 3, quella del progettista resta)",
		fatte == 2 and str(dl["inserti"][0].get("luce_modo", "")) == "lettera" and str(dl["inserti"][0].get("luce_rif", "")) == "ta"
		and str(dl["inserti"][2].get("luce_modo", "")) == "accesa")
	# ---- tavolo SENZA banchi: nessun banco, nessuna missione in più (identico a prima)
	var senza := RegoleScriptVPX.analizza_testo("Sub B1_Hit\n    AddScore 500\nEnd Sub\n\nSub AddScore(p)\n    Score(CurrentPlayer) = Score(CurrentPlayer) + p\nEnd Sub\n", {}, [{"id": "b1", "vpx": "B1", "lista": "bumper"}], [])
	_prova("banchi: tavolo senza banchi = nessun banco e nessuna missione", (senza["banchi"] as Array).is_empty()
		and RegoleScriptVPX.missioni_dai_banchi(senza["banchi"], {}).is_empty()
		and not RegoleScriptVPX.riassunto({"regole_importate": senza["riassunto"]}).contains("Banchi"))
	# ---- il gioco: la missione del banco si completa coi suoi pezzi, dà i punti e alza il contatore del bonus
	var d: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d["classifica"] = false
	d["missioni"] = mis
	d["bonus_tavolo"] = {"voci": [{"nome": "FOUND ITEMS", "contatore": "MonstersKilled", "valore": 5000, "pezzi": []}],
		"moltiplicatore": {"nome": "BonusMultiplier", "iniziale": 1, "massimo": 0, "da": []}, "in_tilt": false}
	var mr2 := _m(d)
	var mm: Mattoncini = mr2[0]
	var rm: RegoleBase = mr2[1]
	_prova("banchi nel gioco: la prima missione è il banco da 3", mm.corrente == 0)
	mm.evento("bersaglio", "ta", Vector2.ZERO, 3.0)
	mm.evento("bersaglio", "tb", Vector2.ZERO, 3.2)
	_prova("banchi nel gioco: 2 pezzi su 3 non completano il banco", mm.conta == 2 and mm.corrente == 0)
	mm.evento("bersaglio", "tc", Vector2.ZERO, 3.4)
	_prova("banchi nel gioco: banco da 3 completato col premio del ramo «prima volta» (15000)",
		mm.completate.has("banco_1") and rm.punti == 15000)
	mm.tick(7.0)                                  # dopo la pausa parte la missione dopo
	_prova("banchi nel gioco: dopo il banco da 3 parte il banco da 5", mm.corrente == 1)
	for x in [["bersaglio", "td"], ["bersaglio", "te"], ["bersaglio", "tf"], ["bersaglio", "tg"], ["sensore", "h1"]]:
		mm.evento(str(x[0]), str(x[1]), Vector2.ZERO, 8.0)
	_prova("banchi nel gioco: banco da 5 completato (50000) e contatore del bonus alzato di 1",
		mm.completate.has("banco_2") and rm.punti == 65000 and int(rm.contatori.get("bonus:monsterskilled", 0)) == 1)
	rm.queue_free()
	# ---- R9D: il premio del banco NON si somma alla vecchia regola «fila di bersagli giù» (PUNTI_FILA)
	var d4: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d4["classifica"] = false
	var rt4: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rt4.salva_record = false
	rt4.collega(TavoloFisico.new(d4))
	add_child(rt4)
	rt4.stato = RegoleBase.GIOCO
	rt4.punti = 0
	for i in 3:
		rt4.tavolo.bersagli_giu["fila_t%d" % i] = true
		rt4._evento_tavolo("bersaglio", "fila_t%d" % i, Vector2.ZERO)
	_prova("fila: senza banchi la vecchia regola dà PUNTI_FILA (3×500 + 5000)", rt4.punti == 6500)
	rt4.queue_free()
	var d5: Dictionary = d4.duplicate(true)
	d5["banchi_tavolo"] = [{"nome": "check3banktargets", "luci": [], "premio": {"punti": 0},
		"pezzi": [{"id": "fila_t0", "evento": "bersaglio", "luce": ""}, {"id": "fila_t1", "evento": "bersaglio", "luce": ""},
			{"id": "fila_t2", "evento": "bersaglio", "luce": ""}]}]
	var rt5: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rt5.salva_record = false
	rt5.collega(TavoloFisico.new(d5))
	add_child(rt5)
	rt5.stato = RegoleBase.GIOCO
	rt5.punti = 0
	for i in 3:
		rt5.tavolo.bersagli_giu["fila_t%d" % i] = true
		rt5._evento_tavolo("bersaglio", "fila_t%d" % i, Vector2.ZERO)
	_prova("fila: con il banco importato la vecchia regola NON si somma (3×500 soli)", rt5.punti == 1500)
	rt5.queue_free()

## R9E4 (06/12/2026): SALVA-PALLINA, TIRO ABILITÀ e PALLINA EXTRA del tavolo (desc["regole_vpx"], letti dallo script di
## un tavolo VPX da editor/regole_script_vpx.gd) nel GIOCO: tavoli/base/regole_tavolo.gd. I desc sono scritti qui a mano
## nella stessa forma che scrive il lettore; i pezzi sono quelli di tests/test_motore.gd (bumper_palco, fila_t0..2, vuk).
func _test_regole_vpx_gioco() -> void:
	# La lista degli eventi dei PEZZI deve essere quella che aggancia il lettore dei suoni/regole (EVENTI_LISTA): se una
	# delle due cambia, questa prova lo dice invece di lasciare il gioco con una lista sua.
	var da_eventi_lista: Array = []
	for lista in SuoniScriptVPX.EVENTI_LISTA:
		for ev in SuoniScriptVPX.EVENTI_LISTA[lista]:
			var nostro := str(SuoniScriptVPX.EVENTI_LISTA[lista][ev])
			if nostro != "" and not da_eventi_lista.has(nostro):
				da_eventi_lista.append(nostro)
	var pezzi_ordinati: Array = RegoleBase.EVENTI_PEZZI.duplicate()
	da_eventi_lista.sort()
	pezzi_ordinati.sort()
	_prova("regole VPX: gli eventi dei pezzi sono quelli di SuoniScriptVPX.EVENTI_LISTA (%s)" % ", ".join(pezzi_ordinati),
		pezzi_ordinati == da_eventi_lista)
	var d: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d["classifica"] = false
	# i punti del bumper del tiro abilità vengono dalla VARIABILE del tiro: la voce di punti_pezzi ha quella variabile
	d["punti_pezzi"] = {"bumper_palco": {"bumper": {"punti": 100, "variabile": "SkillValue", "da": "Bumper1_Hit"}}}
	d["regole_vpx"] = {
		"ball_save": {"secondi": 20, "da": "Table1_Init", "routine": "startballsaver", "flag": "bballsaveractive",
			"altre": [
				{"secondi": 10, "da": "Bumper2_Hit", "pronta": false, "pezzi": [{"id": "fila_t0", "evento": "bersaglio"}]},
				{"secondi": 999, "da": "PremioCaso", "caso": true, "pezzi": [{"id": "fila_t1", "evento": "bersaglio"}]},
				{"secondi": 999, "da": "SenzaPezzi"}]},
		"skill_shot": {"da": "SkillShot", "variabile": "SkillValue", "valore": 500000, "aumento": 250000, "flag": "bskillshotready",
			"pezzi": [{"id": "bumper_palco", "evento": "bumper", "da": "Bumper1_Hit"}]},
		"extra_ball": {"contatore": "extrab", "premi": ["premiaextra"],
			"raccolta": {"id": "vuk", "evento": "buca", "luce": "", "da": "Buca1_Hit"},
			"accesa_da": [
				{"sub": "Bersaglio2_Hit", "agganciata": true, "pezzi": [{"id": "fila_t2", "evento": "bersaglio"}]},
				{"sub": "PremioCaso", "caso": true, "agganciata": false, "pezzi": [{"id": "fila_t1", "evento": "bersaglio"}]}]}}
	var rt: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rt.salva_record = false
	rt.collega(TavoloFisico.new(d))
	add_child(rt)
	rt.stato = RegoleBase.GIOCO
	rt._azzera_partita()                  # partita nuova come nel gioco: il premio del tiro abilità parte dal valore letto
	# ---- 1) SALVA-PALLINA: i secondi sono quelli del tavolo (20), non i nostri 8
	rt.t = 100.0
	rt._avvia_salva()
	_prova("regole VPX salva-pallina: i secondi sono quelli del tavolo (20, non i nostri 8)",
		is_equal_approx(rt.secondi_salva_pallina(), 20.0) and is_equal_approx(rt.salva_fino, 120.0))
	# le «altre» attivazioni agganciate riaccendono il salva-pallina da un evento di un pezzo (10 s)
	rt.t = 130.0
	rt.salva_fino = 0.0
	rt._evento_tavolo("bersaglio", "fila_t0", Vector2.ZERO)
	_prova("regole VPX salva-pallina: l'altra attivazione agganciata riaccende 10 s dal pezzo", is_equal_approx(rt.salva_fino, 140.0))
	# le altre (premio a caso, senza pezzi) NON si agganciano
	rt.salva_fino = 0.0
	rt._evento_tavolo("bersaglio", "fila_t1", Vector2.ZERO)
	_prova("regole VPX salva-pallina: l'attivazione di un premio a caso non si aggancia", rt.salva_fino == 0.0)
	# ---- R9E8 (06/12/2026): una voce con una LUCE di condizione (id nostro, mappato dal lettore) vale solo se quella luce
	# è ACCESA al momento dell'evento; con lo stato non leggibile non si aggancia. Le luci sono inserti con la loro regola.
	var d8: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d8["classifica"] = false
	d8["inserti"] = [{"id": "l_acc", "luce_modo": "accesa"}, {"id": "l_spenta", "luce_modo": "multiball"},
		{"id": "l_colpita", "luce_modo": "colpito", "luce_rif": "bumper_palco"}]
	d8["regole_vpx"] = {"ball_save": {"secondi": 20, "da": "Table1_Init", "altre": [
		{"secondi": 7, "da": "Accesa_Hit", "luce": "l_acc", "pezzi": [{"id": "fila_t0", "evento": "bersaglio"}]},
		{"secondi": 7, "da": "Spenta_Hit", "luce": "l_spenta", "pezzi": [{"id": "fila_t1", "evento": "bersaglio"}]},
		{"secondi": 7, "da": "Ignota_Hit", "luce": "l_ignota", "pezzi": [{"id": "fila_t2", "evento": "bersaglio"}]},
		{"secondi": 7, "da": "Colpita_Hit", "luce": "l_colpita", "pezzi": [{"id": "bumper_palco", "evento": "bumper"}]}]},
		"extra_ball": {"contatore": "extrab", "premi": ["premiaextra"],
			"raccolta": {"id": "vuk", "evento": "buca", "luce": "l_spenta"}, "accesa_da": []}}
	var rt8: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rt8.salva_record = false
	rt8.collega(TavoloFisico.new(d8))
	add_child(rt8)
	rt8.stato = RegoleBase.GIOCO
	rt8._azzera_partita()
	rt8.t = 150.0
	rt8._evento_tavolo("bersaglio", "fila_t0", Vector2.ZERO)
	_prova("R9E8 salva-pallina: con la luce di condizione ACCESA la voce si aggancia (7 s)", is_equal_approx(rt8.salva_fino, 157.0))
	rt8.salva_fino = 0.0
	rt8._evento_tavolo("bersaglio", "fila_t1", Vector2.ZERO)
	_prova("R9E8 salva-pallina: con la luce di condizione SPENTA la voce NON si aggancia", rt8.salva_fino == 0.0)
	rt8.salva_fino = 0.0
	rt8._evento_tavolo("bersaglio", "fila_t2", Vector2.ZERO)
	_prova("R9E8 salva-pallina: con lo stato della luce non leggibile la voce NON si aggancia", rt8.salva_fino == 0.0)
	rt8.salva_fino = 0.0
	rt8._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)
	_prova("R9E8 salva-pallina: la luce accesa DAL colpo stesso non vale come condizione (prima dell'evento era spenta)",
		rt8.salva_fino == 0.0)
	rt8.extra_accese = 1
	rt8.extra_palline = 0
	rt8._evento_tavolo("buca", "vuk", Vector2.ZERO)
	_prova("R9E8 pallina extra: con la luce della raccolta SPENTA non si raccoglie", rt8.extra_accese == 1 and rt8.extra_palline == 0)
	rt8._extra_vpx["raccolta"]["luce"] = "l_acc"
	rt8._evento_tavolo("buca", "vuk", Vector2.ZERO)
	_prova("R9E8 pallina extra: con la luce della raccolta ACCESA si raccoglie", rt8.extra_accese == 0 and rt8.extra_palline == 1)
	rt8.queue_free()
	# ---- 2) TIRO ABILITÀ: armato a inizio pallina, 500000 poi 750000
	rt.t = 200.0
	rt.punti = 0
	rt._inizio_pallina()
	_prova("regole VPX tiro abilità: è armato a inizio pallina e la pallina è fuori dalla corsia",
		rt.tiro_abilita_armato() and rt.tavolo.pallina_in_corsia == null)
	rt._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)
	_prova("regole VPX tiro abilità: il primo colpo dà 500000 (la voce del tiro non somma i suoi 100)",
		rt.punti == 500000 and int(rt._tiro_valore) == 750000)
	# R13F2: il tiro abilità si prende UNA volta sola e la Sub dello script fa `Exit Sub`: niente altro da quel colpo
	_prova("R13F2 tiro abilità: preso una volta sola, poi è spento", not rt.tiro_abilita_armato())
	rt._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)
	_prova("R13F2 tiro abilità: il colpo dopo NON ripete il premio (i punti non cambiano)", rt.punti == 500000)
	# ---- 3) un colpo su un ALTRO pezzo lo spegne; da spento i punti della voce del tiro non si danno (0)
	rt.t = 260.0
	var cavia := Pallina.new()
	rt.tavolo.pallina_in_corsia = cavia     # a inizio pallina la pallina è nella molla
	rt._inizio_pallina()                     # pallina nuova: il tiro abilità torna armato
	_prova("R13F2 tiro abilità: a inizio pallina è armato ma la finestra del lancio non è ancora aperta (pallina in corsia)",
		rt.tiro_abilita_armato() and not rt.tiro_abilita_prendibile())
	rt.tavolo.pallina_in_corsia = null
	cavia.free()
	_prova("R13F2 tiro abilità: quando la pallina lascia la molla la finestra si apre", rt.tiro_abilita_prendibile())
	var prima := rt.punti
	rt._evento_tavolo("bersaglio", "fila_t0", Vector2.ZERO)
	_prova("regole VPX tiro abilità: il colpo su un altro pezzo lo spegne", not rt.tiro_abilita_armato()
		and rt.punti == prima + 500)
	prima = rt.punti
	rt._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)
	_prova("regole VPX tiro abilità: spento, il pezzo del tiro non dà più niente (0 punti)", rt.punti == prima)
	# ---- 4) armato in CORSIA non si spegne: la finestra si apre quando la pallina lascia la molla
	rt.t = 300.0
	rt._inizio_pallina()
	var in_corsia := Pallina.new()
	rt.tavolo.pallina_in_corsia = in_corsia
	rt._evento_tavolo("bersaglio", "fila_t0", Vector2.ZERO)
	_prova("regole VPX tiro abilità: con la pallina in corsia il colpo su un pezzo non lo spegne", rt.tiro_abilita_armato())
	# ---- 5) gli avvisi del MOTORE non sono colpi: «rampa_entrata» (e simili) non lo spengono, un pezzo sì
	rt.tavolo.pallina_in_corsia = null
	in_corsia.free()
	for ev in ["rampa_entrata", "deviatore", "lama", "lancio", "ricaduta"]:
		rt._evento_tavolo(ev, "x", Vector2.ZERO)
	_prova("regole VPX tiro abilità: rampa_entrata/deviatore/lama/lancio/ricaduta NON lo spengono", rt.tiro_abilita_armato())
	rt._evento_tavolo("spinner", "sp1", Vector2.ZERO)
	_prova("regole VPX tiro abilità: uno spinner (pezzo) lo spegne", not rt.tiro_abilita_armato())
	# ---- 6) PALLINA EXTRA: si accende solo dall'evento agganciato e si raccoglie col pezzo letto
	rt.extra_accese = 0
	rt.extra_palline = 0
	rt._evento_tavolo("bersaglio", "fila_t1", Vector2.ZERO)      # premio a caso: non agganciato
	_prova("regole VPX pallina extra: il premio a caso non l'accende", rt.extra_accese == 0)
	rt._evento_tavolo("bersaglio", "fila_t2", Vector2.ZERO)      # agganciata
	_prova("regole VPX pallina extra: l'evento agganciato l'accende", rt.extra_accese == 1)
	rt._evento_tavolo("buca", "vuk", Vector2.ZERO)               # raccolta
	_prova("regole VPX pallina extra: si raccoglie nella buca letta dallo script", rt.extra_accese == 0 and rt.extra_palline == 1)
	rt._evento_tavolo("buca", "vuk", Vector2.ZERO)               # senza luce accesa non si raccoglie più
	_prova("regole VPX pallina extra: senza una accesa non se ne raccolgono altre", rt.extra_palline == 1)
	rt.queue_free()
	# ---- 6b) R13F2 SUPER JACKPOT: la luce si accende SOLO quando la somma delle luci del jackpot è 0 (condizione dello
	# script, `multiball.jackpot.super.cond`), e non si accende se una luce della condizione non è nel nostro tavolo.
	var ds: Dictionary = load("res://tests/test_motore.gd").descrizione()
	ds["classifica"] = false
	ds["inserti"] = [{"id": "l_jp", "luce_modo": "multiball"}, {"id": "l_sup", "luce_modo": "multiball"}]
	ds["regole_vpx"] = {"multiball": {"flag": "bmultiballmode", "avvio": {"sub": "Start", "palline": 3},
		"jackpot": {"valore": 1000, "premio_sub": "Award", "variabile": "jackpot", "incrementi": [],
			"premi": [{"da": "Bumper1_Hit", "luce": "l_jp", "pezzi": [{"id": "bumper_palco", "evento": "bumper"}], "pos": 1}],
			"luci_multiball": ["l_jp"], "luci_battaglia": [],
			"super": {"sub": "AwardSuper", "fattore": 4, "luci": ["l_sup"],
				"cond": {"luci": ["l_jp"], "somma": 0, "attese": 1},
				"premi": [{"da": "Bumper1_Hit", "luce": "l_sup", "pezzi": [{"id": "bumper_palco", "evento": "bumper"}], "pos": 2}]}}}}
	var rts: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rts.salva_record = false
	rts.collega(TavoloFisico.new(ds))
	add_child(rts)
	rts.stato = RegoleBase.GIOCO
	rts._azzera_partita()
	rts._avvia_multiball_vpx()                # le luci del jackpot si accendono (light del multiball)
	_prova("R13F2 super jackpot: con la luce del jackpot ACCESA la condizione «somma = 0» non vale",
		not rts.super_jackpot_pronto())
	rts._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)     # jackpot: la luce si spegne (come `lightXX.State = 0`)
	_prova("R13F2 super jackpot: la luce del jackpot preso si spegne davvero (non resta accesa)",
		int(rts.stato_luce_gioco("l_jp")) == 0)
	_prova("R13F2 super jackpot: preso l'ultimo jackpot la condizione dello script vale (somma = 0)", rts.super_jackpot_pronto())
	rts._evento_tavolo("bumper", "bumper_palco", Vector2.ZERO)     # super jackpot
	_prova("R13F2 super jackpot: dopo il super i jackpot si riaccendono (come `StartJackpots`) e la condizione torna falsa",
		not rts.super_jackpot_pronto() and int(rts.stato_luce_gioco("l_jp")) == 2)
	# una luce della condizione che il nostro tavolo non ha: la condizione non si può valutare → NON si accende
	rts._mb_jackpot["super"]["cond"] = {"luci": ["l_jp", "l_ignota"], "somma": 0, "attese": 2}
	_prova("R13F2 super jackpot: con una luce della condizione che non conosciamo NON si accende (non si inventa)",
		not rts.super_jackpot_pronto())
	rts.queue_free()
	# ---- 7) TAVOLO SENZA REGOLE: identico a prima (la buca dà i nostri 1000 punti, niente tiro abilità)
	var d2: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d2["classifica"] = false
	var rt2: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rt2.salva_record = false
	rt2.collega(TavoloFisico.new(d2))
	add_child(rt2)
	rt2.stato = RegoleBase.GIOCO
	rt2.punti = 0
	rt2.t = 10.0
	rt2._inizio_pallina()
	rt2._evento_tavolo("buca", "vuk", Vector2.ZERO)
	_prova("regole VPX: un tavolo senza regole resta identico (buca 1000 punti, nessun tiro abilità)",
		rt2.punti == 1000 and not rt2.tiro_abilita_armato() and is_equal_approx(rt2.secondi_salva_pallina(), 8.0))
	rt2.queue_free()

## R10A (07/12/2026): LETTURA contro SCRITTURA nelle luci dello script, lo SCAMBIO fra due luci e l'ACCENSIONE al
## completamento di un banco che è già una missione. Gli script sono finti e scritti qui (si leggono, non si eseguono).
func _test_luci_script() -> void:
	var pezzi := [{"id": "ta", "vpx": "TargetA", "lista": "bersagli"}, {"id": "tb", "vpx": "TargetB", "lista": "bersagli"},
		{"id": "tc", "vpx": "TargetC", "lista": "bersagli"},
		{"id": "fionda_sx", "vpx": "LeftSlingShot", "lista": "fionde"},
		{"id": "fionda_dx", "vpx": "RightSlingShot", "lista": "fionde"}]
	var luci := [{"id": "i_la", "vpx": "LightA"}, {"id": "i_lb", "vpx": "LightB"}, {"id": "i_lc", "vpx": "LightC"},
		{"id": "i_l5", "vpx": "Light5"}, {"id": "i_l9", "vpx": "Light9"}, {"id": "i_lx", "vpx": "LightX"}]
	# ---- 1) LETTURA dentro un If: nessun modo (era il difetto: «colpito» per ripiego)
	var s1 := "Sub sw1_Hit\n    If Light5.State = 1 Then\n        EnableBallSaver 5\n    End If\nEnd Sub\n" \
		+ "Sub EnableBallSaver(secs)\n    SaveTimer.Interval = 1000 * secs\n    SaveTimer.Enabled = True\nEnd Sub\n"
	var sl1 := LuciScriptVPX.analizza_testo(s1)
	var e1 := {"id": "i_l5", "luce_cotta": true}
	LuciScriptVPX.applica(e1, "Light5", sl1, {"bersagli": [], "inserti": []})
	_prova("R10A luci: una LETTURA dentro un If non dà nessun modo (letta in sw1_hit, scritta da nessuna parte)",
		str(e1.get("luce_modo", "")) == "" and (sl1["scritte"] as Dictionary).is_empty()
		and (sl1["lette"] as Dictionary).get("light5", []).has("sw1_hit") and (sl1["routine"] as Dictionary).is_empty())
	# ---- 2) SCRITTURA dentro «NomePezzo_Hit»: «colpito»; una lettura nello stesso Sub non basta
	var s2 := "Sub TargetA_Hit\n    LightA.State = 1\n    If LightB.State = 1 Then AddScore 5000\nEnd Sub\n"
	var sl2 := LuciScriptVPX.analizza_testo(s2)
	var e2a := {"id": "i_la", "luce_cotta": true}
	var e2b := {"id": "i_lb", "luce_cotta": true}
	var d2 := {"bersagli": [{"id": "ta", "vpx": "TargetA"}], "inserti": []}
	LuciScriptVPX.applica(e2a, "LightA", sl2, d2)
	LuciScriptVPX.applica(e2b, "LightB", sl2, d2)
	_prova("R10A luci: la SCRITTURA in TargetA_Hit dà «colpito» (bersaglio ta)", str(e2a.get("luce_modo", "")) == "colpito"
		and str(e2a.get("luce_rif", "")) == "ta")
	_prova("R10A luci: la LETTURA in TargetA_Hit NON dà «colpito» a LightB", str(e2b.get("luce_modo", "")) == "")
	# ---- 3) SCRITTURA nella Sub di un banco con la condizione «solo se le luci sono spente» → missione_fatta
	var s3 := """Sub TargetA_Hit
    LightA.State = 1
    Check3Bank
End Sub
Sub TargetB_Hit
    LightB.State = 1
    Check3Bank
End Sub
Sub TargetC_Hit
    LightC.State = 1
    Check3Bank
End Sub
Sub Check3Bank
    If LightA.State + LightB.State + LightC.State = 3 Then
        LightA.State = 0
        LightB.State = 0
        LightC.State = 0
        AddScore 50000
        If Light5.State = 0 AND Light9.State = 0 Then
            Light5.State = 1
        Else
            AddScore 20000
        End If
    End If
End Sub
"""
	var r3 := RegoleScriptVPX.analizza_testo(s3, {}, pezzi, luci)
	var banchi3: Array = r3["banchi"]
	var scritte3: Array = (banchi3[0].get("luci_scritte", []) as Array) if not banchi3.is_empty() else []
	_prova("R10A banco → luce: la scrittura dentro il banco si salva con la condizione «light5 e light9 spente»",
		scritte3.size() == 1 and str(scritte3[0].get("luce", "")) == "i_l5"
		and (scritte3[0].get("cond", {}) as Dictionary).get("luci", []) == ["i_l5", "i_l9"])
	var mis3 := RegoleScriptVPX.missioni_dai_banchi(banchi3, {})
	var d3 := {"bersagli": [{"id": "ta", "vpx": "TargetA"}, {"id": "tb", "vpx": "TargetB"}, {"id": "tc", "vpx": "TargetC"}],
		"inserti": [], "banchi_tavolo": banchi3, "missioni": mis3}
	var e3 := {"id": "i_l5", "luce_cotta": true}
	var sl3 := LuciScriptVPX.analizza_testo(s3)
	LuciScriptVPX.applica(e3, "Light5", sl3, d3)
	_prova("R10A banco → luce: la luce prende «missione_fatta» con l'id della missione del banco (%s) e la condizione"
		% str(mis3[0].get("id", "") if not mis3.is_empty() else "?"),
		str(e3.get("luce_modo", "")) == "missione_fatta" and not mis3.is_empty()
		and str(e3.get("luce_rif", "")) == str(mis3[0].get("id", "")) and e3.get("luce_cond") is Dictionary
		and (e3["luce_cond"] as Dictionary).get("luci", []) == ["i_l5", "i_l9"])
	# ---- 3b) la scrittura dentro una condizione che NON è «luci spente» (una variabile) non si aggancia
	var s3b := "Sub TargetA_Hit\n    LightA.State = 1\n    Check2\nEnd Sub\nSub TargetB_Hit\n    LightB.State = 1\n    Check2\nEnd Sub\n" \
		+ "Sub Check2\n    If LightA.State + LightB.State = 2 Then\n        If tmp = 3 Then\n            Light5.State = 1\n        End If\n    End If\nEnd Sub\n"
	var r3b := RegoleScriptVPX.analizza_testo(s3b, {}, pezzi, luci)
	var b3b: Array = r3b["banchi"]
	_prova("R10A banco → luce: scritta sotto una condizione non leggibile (una variabile) NON si aggancia",
		not b3b.is_empty() and (b3b[0].get("luci_scritte", []) as Array).is_empty())
	# ---- 4) SCAMBIO fra due luci chiamato dalle fionde → agganciato all'evento «fionda»
	var s4 := """Sub AddScore(p)
    Score(CurrentPlayer) = Score(CurrentPlayer) + p
End Sub
Sub LeftSlingShot_Slingshot
    AddScore 210
    ChangeOutlanes
End Sub
Sub RightSlingShot_Slingshot
    AddScore 210
    ChangeOutlanes
End Sub
Sub ChangeOutlanes
    Dim tmp
    tmp = Light5.State
    Light5.State = Light9.State
    Light9.State = tmp
End Sub
"""
	var r4 := RegoleScriptVPX.analizza_testo(s4, {}, pezzi, luci)
	var sc4: Array = (r4.get("regole_vpx", {}) as Dictionary).get("scambi", [])
	_prova("R10A scambio: due luci si scambiano e l'azione si aggancia all'evento delle due fionde",
		sc4.size() == 1 and str(sc4[0].get("a", "")) == "i_l5" and str(sc4[0].get("b", "")) == "i_l9"
		and bool(sc4[0].get("agganciata", false)) and (sc4[0].get("pezzi", []) as Array).size() == 2)
	var luci_l5 := {"id": "i_l5", "luce_cotta": true}
	var luci_l9 := {"id": "i_l9", "luce_cotta": true}
	var sl4 := LuciScriptVPX.analizza_testo(s4)
	LuciScriptVPX.applica(luci_l5, "Light5", sl4, {"inserti": [], "regole_vpx": r4.get("regole_vpx", {})})
	LuciScriptVPX.applica(luci_l9, "Light9", sl4, {"inserti": [], "regole_vpx": r4.get("regole_vpx", {})})
	_prova("R10A scambio: le due luci dello scambio non prendono un modo (lo stato lo dà lo scambio)",
		str(luci_l5.get("luce_modo", "")) == "" and str(luci_l9.get("luce_modo", "")) == "")
	# ---- 5) scrittura non agganciabile: nessun modo, la luce resta com'era (fuori da stato_luci, stato del tavolo)
	var s5 := "Sub UpdateBonus(n)\n    LightX.State = n\nEnd Sub\n"
	var sl5 := LuciScriptVPX.analizza_testo(s5)
	var e5 := {"id": "i_lx", "luce_cotta": true}
	LuciScriptVPX.applica(e5, "LightX", sl5, {"inserti": []})
	_prova("R10A luci: una scrittura non agganciabile non dà un modo (nessun «colpito» per ripiego)",
		str(e5.get("luce_modo", "")) == "" and (sl5["scritte"] as Dictionary).has("lightx"))
	# ---- 6) IL GIOCO (tavoli/base/regole_tavolo.gd): scambio all'evento e accensione a missione completata
	var dg: Dictionary = load("res://tests/test_motore.gd").descrizione()
	dg["classifica"] = false
	dg["inserti"] = [{"id": "i_l5", "luce_modo": "missione_fatta", "luce_rif": str(mis3[0].get("id", "")),
			"luce_cond": {"luci": ["i_l5", "i_l9"], "modo": "spente"}},
		{"id": "i_l9"}, {"id": "i_lx"}]
	dg["banchi_tavolo"] = banchi3
	dg["missioni"] = mis3
	dg["regole_vpx"] = {"scambi": [{"a": "i_l5", "b": "i_l9", "nome_a": "light5", "nome_b": "light9",
		"sub": "changeoutlanes", "agganciata": true,
		"pezzi": [{"id": "fionda_sx", "evento": "fionda"}, {"id": "fionda_dx", "evento": "fionda"}]}]}
	var rg: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rg.salva_record = false
	rg.collega(TavoloFisico.new(dg))
	add_child(rg)
	rg.stato = RegoleBase.GIOCO
	rg.t = 50.0
	rg._azzera_partita()
	rg._inizio_pallina()
	rg.missioni.tick(rg.t + 2.0)
	var l0 := rg.stato_luci()
	_prova("R10A gioco: all'avvio le due luci dello scambio sono spente e la luce senza regola non entra in stato_luci",
		int(l0.get("i_l5", -1)) == 0 and int(l0.get("i_l9", -1)) == 0 and not l0.has("i_lx"))
	rg._evento_tavolo("bersaglio", "ta", Vector2.ZERO)
	rg._evento_tavolo("bersaglio", "tb", Vector2.ZERO)
	rg._evento_tavolo("bersaglio", "tc", Vector2.ZERO)
	var l1 := rg.stato_luci()
	_prova("R10A gioco: completato il banco con le due luci spente la luce si accende (missione_fatta + condizione)",
		rg.missioni.completate.has(str(mis3[0].get("id", ""))) and int(l1.get("i_l5", -1)) == 1)
	rg._evento_tavolo("fionda", "fionda_sx", Vector2.ZERO)
	var l2 := rg.stato_luci()
	_prova("R10A gioco: alla fionda le due luci si scambiano (prima accesa→spenta, l'altra spenta→accesa)",
		int(l2.get("i_l5", -1)) == 0 and int(l2.get("i_l9", -1)) == 1)
	rg._evento_tavolo("fionda", "fionda_dx", Vector2.ZERO)
	var l3 := rg.stato_luci()
	_prova("R10A gioco: alla fionda dopo tornano come prima", int(l3.get("i_l5", -1)) == 1 and int(l3.get("i_l9", -1)) == 0)
	rg.queue_free()
	# ---- 7) la CONDIZIONE conta: se una delle due luci è accesa il banco si completa ma la luce NON si accende
	var rg2: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rg2.salva_record = false
	rg2.collega(TavoloFisico.new(dg.duplicate(true)))
	add_child(rg2)
	rg2.stato = RegoleBase.GIOCO
	rg2.t = 80.0
	rg2._azzera_partita()
	rg2._inizio_pallina()
	rg2.missioni.tick(rg2.t + 2.0)
	# (i) il banco si completa con light9 ACCESA: prima la accendo con un giro di scambio sul tavolo vero
	rg2._luci_forzate["i_l9"] = 1
	rg2._evento_tavolo("bersaglio", "ta", Vector2.ZERO)
	rg2._evento_tavolo("bersaglio", "tb", Vector2.ZERO)
	rg2._evento_tavolo("bersaglio", "tc", Vector2.ZERO)
	var l4 := rg2.stato_luci()
	_prova("R10A gioco: banco completato con light9 ACCESA → la luce resta spenta (condizione non rispettata)",
		rg2.missioni.completate.has(str(mis3[0].get("id", ""))) and not rg2._luci_scritte.has("i_l5")
		and int(l4.get("i_l5", -1)) == 0)
	rg2.queue_free()

## R10B (07/12/2026): MULTIBALL, BLOCCO CONTATO e JACKPOT letti dallo script (solo il lettore: il gioco lo farà dopo).
## Gli script sono finti e scritti qui: si leggono, non si eseguono.
const SCRIPT_R10B := """Sub AddScore(p)
    Score(CurrentPlayer) = Score(CurrentPlayer) + p
End Sub
Sub AddMultiball(nballs)
    mBalls2Eject = mBalls2Eject + nballs
    CreateMultiballTimer.Enabled = True
End Sub
Sub CreateMultiballTimer_Timer()
    CreateNewBall()
End Sub
Sub CreateNewBall()
    BallRelease.CreateSizedBallWithMass BallSize / 2, BallMass
    BallsOnPlayfield = BallsOnPlayfield + 1
    If BallsOnPlayfield > 1 Then
        bMultiBallMode = True
    End If
End Sub
Sub Game_Init()
    Jackpot(1) = 100000
    BallsInLock(1) = 0
End Sub
Sub CheckTilt
    Tilt = Tilt + TiltSensitivity
    If Tilt > 15 Then
        Tilted = True
        DisableTable True
    End If
End Sub
Sub Drain_Hit
    Drain.DestroyBall
    BallsOnPlayfield = BallsOnPlayfield - 1
    If(BallsOnPlayfield = 1)Then
        If(bMultiBallMode = True)then
            bMultiBallMode = False
            ResetJackpotLights
        End If
    End If
End Sub
Sub Target10_Hit
    Light10.State = 1
    Check2BankTargets
End Sub
Sub Target11_Hit
    Light11.State = 1
    Check2BankTargets
End Sub
Sub Check2BankTargets
    If light11.state + light10.state = 2 Then
        light11.state = 0
        light10.state = 0
        AddScore 20000
        If(Light27.State = 0)AND(bMultiballMode = FALSE)Then
            Light27.State = 1
        ElseIf light52.State = 0 Then
            light52.State = 1
        Else
            Addscore 30000
        End If
    End If
End Sub
Sub lock_Hit
    If light27.State = 1 Then
        BallsInLock(CurrentPlayer) = BallsInLock(CurrentPlayer) + 1
        Select Case BallsInLock(CurrentPlayer)
            Case 1:Lock1.State = 1
            Case 2:Lock2.State = 1
            Case 3:Lock3.State = 1
        End Select
        light27.State = 0
        If BallsInLock(CurrentPlayer) = 3 Then
            vpmtimer.addtimer 2000, "StartMainMultiball '"
        End If
    End If
End Sub
Sub StartMainMultiball
    AddMultiball 3
    Lock1.State = 0 : Lock2.State = 0 : Lock3.State = 0
    StartJackpots
    BallsInLock(CurrentPlayer) = 0
End Sub
Sub StartJackpots
    bJackpot = true
    Select Case Battle(CurrentPlayer, 0)
        Case 15
            light24.State = 2
            light32.State = 2
        Case Else
            If bMultiBallMode Then
                light28.State = 2
                light30.State = 2
            End If
    End Select
End Sub
Sub ResetJackpotLights
    bJackpot = False
    light24.State = 0
    light32.State = 0
    light28.State = 0
    light30.State = 0
    light29.State = 0
    light51.State = 0
End Sub
Sub EnableSuperJackpot
    If bJackpot = True Then
        If light24.State + light32.State + light28.State + light30.State = 0 Then
            light29.State = 2
            light51.State = 2
        End If
    End If
End Sub
Sub PyramidKicker_Hit
    If NOT Tilted Then
        If(bJackpot = True)AND(light24.State = 2)Then
            light24.State = 0
            AwardJackpot
        End If
    End If
End Sub
Sub Target6_Hit
    If Tilted Then Exit Sub
    If(bJackpot = True)AND(light51.State = 2)Then
        AwardSuperJackpot
        light51.State = 0
        light29.State = 0
        StartJackpots
    End If
    If light52.State = 1 Then
        AddJackpot 50000
        light52.State = 0
    End If
End Sub
Sub AddJackpot(points)
    If(Tilted = False)Then
        Jackpot(CurrentPlayer) = Jackpot(CurrentPlayer) + points
    End If
End Sub
Sub AwardJackpot()
    AddScore Jackpot(CurrentPlayer)
    EnableSuperJackpot
End Sub
Sub AwardSuperJackpot()
    SuperJackpot = Jackpot(CurrentPlayer) * 4
    AddScore SuperJackpot
    StartJackpots
End Sub
"""

func _test_multiball_script() -> void:
	var pezzi := [{"id": "t10", "vpx": "Target10", "lista": "bersagli"}, {"id": "t11", "vpx": "Target11", "lista": "bersagli"},
		{"id": "lock", "vpx": "lock", "lista": "buche"}, {"id": "pyr", "vpx": "PyramidKicker", "lista": "buche"},
		{"id": "t6", "vpx": "Target6", "lista": "bersagli"}]
	var luci := [{"id": "i_l10", "vpx": "Light10"}, {"id": "i_l11", "vpx": "Light11"}, {"id": "i_l27", "vpx": "Light27"},
		{"id": "i_lock1", "vpx": "Lock1"}, {"id": "i_lock2", "vpx": "Lock2"}, {"id": "i_lock3", "vpx": "Lock3"},
		{"id": "i_l24", "vpx": "light24"}, {"id": "i_l28", "vpx": "light28"}, {"id": "i_l30", "vpx": "light30"},
		{"id": "i_l32", "vpx": "light32"}, {"id": "i_l29", "vpx": "light29"}, {"id": "i_l51", "vpx": "light51"},
		{"id": "i_l52", "vpx": "light52"}]
	var r := RegoleScriptVPX.analizza_testo(SCRIPT_R10B, {}, pezzi, luci)
	var mb: Dictionary = (r.get("regole_vpx", {}) as Dictionary).get("multiball", {})
	var av: Dictionary = mb.get("avvio", {}) if mb.get("avvio") is Dictionary else {}
	var bl: Dictionary = mb.get("blocco", {}) if mb.get("blocco") is Dictionary else {}
	var jk: Dictionary = mb.get("jackpot", {}) if mb.get("jackpot") is Dictionary else {}
	# ---- 1) l'avvio del multiball con il numero di palline
	_prova("R10B avvio: la Sub del multiball riceve 3 palline («AddMultiball 3»)",
		int(av.get("palline", 0)) == 3 and str(av.get("sub", "")) == "startmainmultiball")
	# ---- 2) il blocco: sub, contatore, soglia, luce, luci del contatore, pezzo
	var cont: Array = bl.get("luci_contatore", []) if bl.get("luci_contatore") is Array else []
	_prova("R10B blocco: «lock_hit» con contatore ballsinlock, soglia 3, luce i_l27 e il pezzo lock/buca",
		str(bl.get("sub", "")) == "lock_hit" and str(bl.get("contatore", "")) == "ballsinlock"
		and int(bl.get("soglia", 0)) == 3 and str(bl.get("luce", "")) == "i_l27"
		and (bl.get("pezzi", []) as Array).size() == 1 and str(((bl.get("pezzi", []) as Array)[0] as Dictionary).get("id", "")) == "lock")
	_prova("R10B blocco: le tre luci del contatore con il valore (1=i_lock1, 2=i_lock2, 3=i_lock3)",
		cont.size() == 3 and str(cont[0].get("luce", "")) == "i_lock1" and int(cont[0].get("valore", 0)) == 1
		and str(cont[2].get("luce", "")) == "i_lock3" and int(cont[2].get("valore", 0)) == 3)
	# ---- 3) il RITARDO letto da `vpmtimer.addtimer 2000, "StartMainMultiball '"`
	_prova("R10B ritardo: il multiball parte 2000 ms dopo l'ultimo blocco (da vpmtimer.addtimer)",
		int(bl.get("ritardo_ms", 0)) == 2000 and int(av.get("ritardo_ms", 0)) == 2000)
	# ---- 4) il flag «in multiball» riconosciuto dal corpo
	_prova("R10B flag: la variabile «in multiball» del tavolo è riconosciuta (bmultiballmode)",
		str(mb.get("flag", "")) == "bmultiballmode")
	# ---- 5) il jackpot: valore, variabile, incremento con la sua luce, premi dai pezzi
	var inc: Array = jk.get("incrementi", []) if jk.get("incrementi") is Array else []
	var premi: Array = jk.get("premi", []) if jk.get("premi") is Array else []
	_prova("R10B jackpot: valore iniziale 100000 dalla variabile jackpot",
		int(jk.get("valore", 0)) == 100000 and str(jk.get("variabile", "")) == "jackpot")
	_prova("R10B jackpot: 1 incremento di 50000 da Target6 con la luce i_l52 accesa, dentro la guardia del tilt",
		inc.size() == 1 and int(inc[0].get("quanto", 0)) == 50000 and str(inc[0].get("luce", "")) == "i_l52"
		and str(inc[0].get("da", "")) == "target6_hit" and bool(inc[0].get("tilt", false)))
	var con_luce := {}
	for p in premi:
		if p is Dictionary and str(p.get("luce", "")) != "":
			for e in (p.get("pezzi", []) as Array):
				con_luce[str(e.get("id", ""))] = str(p["luce"])
	_prova("R10B jackpot: i premi arrivano dai pezzi del tavolo con la loro luce (pyr=i_l24)",
		str(con_luce.get("pyr", "")) == "i_l24" and premi.size() >= 1)
	# ---- 6) le luci accese all'inizio del multiball e i casi delle battaglie ESCLUSI
	var lm: Array = jk.get("luci_multiball", []) if jk.get("luci_multiball") is Array else []
	var lb: Array = jk.get("luci_battaglia", []) if jk.get("luci_battaglia") is Array else []
	_prova("R10B luci: all'inizio del multiball si accendono i_l28 e i_l30 (non quelle dei casi 15)",
		lm.size() == 2 and "i_l28" in lm and "i_l30" in lm and not "i_l24" in lm)
	_prova("R10B luci: le luci delle battaglie (i_l24, i_l32) sono dichiarate a parte, non date per agganciate",
		"i_l24" in lb and "i_l32" in lb and not "i_l28" in lb and not "i_l30" in lb)
	# ---- 7) il super jackpot: ×4 e le due luci che si accendono a jackpot tutti spenti
	var sup: Dictionary = jk.get("super", {}) if jk.get("super") is Dictionary else {}
	var sl: Array = sup.get("luci", []) if sup.get("luci") is Array else []
	_prova("R10B super jackpot: vale 4 volte il jackpot («* 4») e si accende su i_l29 + i_l51",
		int(sup.get("fattore", 0)) == 4 and str(sup.get("sub", "")) == "awardsuperjackpot"
		and sl.size() == 2 and "i_l29" in sl and "i_l51" in sl)
	_prova("R10B super jackpot: si prende dal pezzo t6 con la luce i_l51 accesa",
		(sup.get("premi", []) as Array).size() == 1
		and str(((sup.get("premi", []) as Array)[0] as Dictionary).get("luce", "")) == "i_l51")
	# ---- 8) la fine del multiball: le luci a 0
	var fine: Dictionary = jk.get("fine", {}) if jk.get("fine") is Dictionary else {}
	_prova("R10B fine multiball: «resetjackpotlights» spegne le luci del jackpot (%d)" % (fine.get("luci", []) as Array).size(),
		str(fine.get("da", "")) == "resetjackpotlights" and (fine.get("luci", []) as Array).size() == 6)
	# ---- 9) la riga del diario
	var riga := RegoleScriptVPX.riassunto({"regole_importate": r["riassunto"]})
	_prova("R10B diario: la riga dell'importazione dice il multiball, il blocco e il jackpot",
		riga.contains("Multiball dallo script: 3 palline") and riga.contains("soglia 3") and riga.contains("jackpot 100000")
		and riga.contains("super jackpot ×4"))
	# ---- 10) il banco che accende la luce del blocco: condizione «luce spenta» + «NON in multiball»
	var banchi: Array = r.get("banchi", [])
	var scritte: Array = []
	for b in banchi:
		if b is Dictionary and str(b.get("nome", "")) == "check2banktargets":
			scritte = b.get("luci_scritte", [])
	var cond: Dictionary = (scritte[0].get("cond", {}) if not scritte.is_empty() else {}) as Dictionary
	_prova("R10B banco → luce del blocco: la scrittura di Light27 si salva con la condizione «spenta e NON in multiball»",
		scritte.size() == 1 and str(scritte[0].get("luce", "")) == "i_l27" and bool(cond.get("non_multiball", false))
		and (cond.get("luci", []) as Array) == ["i_l27"])
	# ---- 11) le LUCI: la luce del blocco prende «missione_fatta» del banco con quella condizione, e le luci del
	# contatore/jackpot/super sono governate dalla regola multiball (nessun modo, nessuna riga «non agganciata»)
	var mis := RegoleScriptVPX.missioni_dai_banchi(banchi, {})
	var dm := {"bersagli": [{"id": "t10", "vpx": "Target10"}, {"id": "t11", "vpx": "Target11"}],
		"inserti": [{"id": "i_l27", "vpx": "Light27", "luce_cotta": true}, {"id": "i_lock1", "vpx": "Lock1", "luce_cotta": true},
			{"id": "i_l28", "vpx": "light28", "luce_cotta": true}, {"id": "i_l29", "vpx": "light29", "luce_cotta": true}],
		"banchi_tavolo": banchi, "missioni": mis, "regole_vpx": r.get("regole_vpx", {})}
	var sl_letto := LuciScriptVPX.analizza_testo(SCRIPT_R10B)
	var elenco: Array = dm["inserti"]
	var e_l27: Dictionary = elenco[0]
	LuciScriptVPX.applica(e_l27, "Light27", sl_letto, dm)
	_prova("R10B luce del blocco: prende «missione_fatta» con l'id del banco e la condizione «spenta e NON in multiball»",
		not mis.is_empty() and str(e_l27.get("luce_modo", "")) == "missione_fatta"
		and str(e_l27.get("luce_rif", "")) == str(mis[0].get("id", ""))
		and bool((e_l27.get("luce_cond", {}) as Dictionary).get("non_multiball", false)))
	var e_lock1: Dictionary = elenco[1]
	LuciScriptVPX.applica(e_lock1, "Lock1", sl_letto, dm)
	var e_l28: Dictionary = elenco[2]
	LuciScriptVPX.applica(e_l28, "light28", sl_letto, dm)
	var e_l29: Dictionary = elenco[3]
	LuciScriptVPX.applica(e_l29, "light29", sl_letto, dm)
	_prova("R10B luci: contatore, jackpot e super restano SENZA modo e con governata_da=multiball",
		str(e_lock1.get("luce_modo", "")) == "" and str(e_lock1.get("governata_da", "")) == "multiball"
		and str(e_l28.get("luce_modo", "")) == "" and str(e_l28.get("governata_da", "")) == "multiball"
		and str(e_l29.get("governata_da", "")) == "multiball")
	var conta := LuciScriptVPX.conta(dm)
	_prova("R10B luci: il conteggio mette le luci governate a parte (1 missione_fatta, 3 governate, 0 da rifare)",
		int(conta.get("con_regola", 0)) == 1 and int(conta.get("governate", 0)) == 3 and int(conta.get("senza", 0)) == 0)

## R10B3 (07/12/2026): IL GIOCO della regola multiball (blocco contato, jackpot, super jackpot, fine, tilt) con il lettore
## vero sullo script finto qui sopra: gli eventi si mandano alle regole vere (`_evento_tavolo`), come chiede il compito.
func _test_multiball_gioco() -> void:
	var pezzi := [{"id": "t10", "vpx": "Target10", "lista": "bersagli"}, {"id": "t11", "vpx": "Target11", "lista": "bersagli"},
		{"id": "lock", "vpx": "lock", "lista": "buche"}, {"id": "pyr", "vpx": "PyramidKicker", "lista": "buche"},
		{"id": "t6", "vpx": "Target6", "lista": "bersagli"}]
	var luci := [{"id": "i_l10", "vpx": "Light10"}, {"id": "i_l11", "vpx": "Light11"}, {"id": "i_l27", "vpx": "Light27"},
		{"id": "i_lock1", "vpx": "Lock1"}, {"id": "i_lock2", "vpx": "Lock2"}, {"id": "i_lock3", "vpx": "Lock3"},
		{"id": "i_l24", "vpx": "light24"}, {"id": "i_l28", "vpx": "light28"}, {"id": "i_l30", "vpx": "light30"},
		{"id": "i_l32", "vpx": "light32"}, {"id": "i_l29", "vpx": "light29"}, {"id": "i_l51", "vpx": "light51"},
		{"id": "i_l52", "vpx": "light52"}]
	var r := RegoleScriptVPX.analizza_testo(SCRIPT_R10B, {}, pezzi, luci)
	var mb: Dictionary = (r.get("regole_vpx", {}) as Dictionary).get("multiball", {})
	# per la prova: un premio del jackpot sulla luce DEL MULTIBALL (i_l28, quella accesa davvero) e uno sulla luce delle
	# battaglie (i_l24, che nel nostro gioco non si accende), così si vede la differenza
	var mb2: Dictionary = mb.duplicate(true)
	var jk: Dictionary = mb2.get("jackpot", {})
	(jk["premi"] as Array).append({"da": "target11_hit", "luce": "i_l28", "luce_vpx": "light28", "tilt": true,
		"pezzi": [{"id": "t11", "evento": "bersaglio"}]})
	(jk["premi"] as Array).append({"da": "target10_hit", "luce": "i_l30", "luce_vpx": "light30", "tilt": true,
		"pezzi": [{"id": "t10", "evento": "bersaglio"}]})
	var d: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d["classifica"] = false
	d["puntatori"] = 1
	d["inserti"] = [{"id": "i_l27", "luce_cotta": true, "luce_modo": "missione_fatta", "luce_rif": "banco_1", "luce_cond": {"luci": ["i_l27"], "modo": "spente", "non_multiball": true}}, {"id": "i_lock1", "luce_cotta": true},
		{"id": "i_lock2", "luce_cotta": true}, {"id": "i_lock3", "luce_cotta": true}, {"id": "i_l28", "luce_cotta": true},
		{"id": "i_l30", "luce_cotta": true}, {"id": "i_l24", "luce_cotta": true}, {"id": "i_l29", "luce_cotta": true},
		{"id": "i_l51", "luce_cotta": true}, {"id": "i_l52", "luce_cotta": true}]
	d["regole_vpx"] = {"multiball": mb2}
	var rg: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rg.salva_record = false
	rg.collega(TavoloFisico.new(d))
	add_child(rg)
	rg.stato = RegoleBase.GIOCO
	rg.t = 10.0
	rg._azzera_partita()
	rg._inizio_pallina()
	# ---- 1) la luce del blocco è spenta: il colpo della buca del blocco NON conta
	_prova("R10B3 avvio: il multiball è riconosciuto e il jackpot vale 100000, le luci della regola sono spente",
		not rg._mb.is_empty() and int(rg._jackpot_valore) == 100000 and int(rg.stato_luci().get("i_l28", -1)) == 0
		and int(rg.stato_luci().get("i_lock1", -1)) == 0)
	rg._evento_tavolo("buca", "lock", Vector2.ZERO)
	_prova("R10B3 blocco: con la luce del blocco SPENTA il blocco non conta (0)", int(rg._mb_bloccate) == 0)
	# ---- 2) luce del blocco accesa (come quando il banco si completa) → 3 blocchi contati, luci del contatore accese
	rg.missioni.completate["banco_1"] = 1
	rg._luci_scritte["i_l27"] = true
	var l27 := int(rg.stato_luci().get("i_l27", -1))
	rg._evento_tavolo("buca", "lock", Vector2.ZERO)
	var l1 := rg.stato_luci()
	_prova("R10B3 blocco: con la luce accesa il blocco conta e si spegne (luce del blocco 1 prima → 0 dopo)",
		l27 == 1 and int(rg._mb_bloccate) == 1 and int(l1.get("i_l27", -1)) == 0 and int(l1.get("i_lock1", -1)) == 1)
	rg._luci_scritte["i_l27"] = 1
	rg._evento_tavolo("buca", "lock", Vector2.ZERO)
	var l2 := rg.stato_luci()
	_prova("R10B3 blocco: secondo blocco → contatore 2 e seconda luce del contatore accesa",
		int(rg._mb_bloccate) == 2 and int(l2.get("i_lock2", -1)) == 1 and int(l2.get("i_lock1", -1)) == 1)
	rg._luci_scritte["i_l27"] = 1
	rg._evento_tavolo("buca", "lock", Vector2.ZERO)
	var l3 := rg.stato_luci()
	_prova("R10B3 blocco: terzo blocco → contatore 3, terza luce accesa e multiball PRENOTATO (non ancora partito)",
		int(rg._mb_bloccate) == 3 and int(l3.get("i_lock3", -1)) == 1 and bool(rg._mb_atteso) and not rg.multiball)
	# ---- 3) il multiball parte DOPO IL RITARDO LETTO (2000 ms) con 3 palline in più
	var prima := rg.tavolo.palline_totali()
	rg.t = rg._mb_attesa_fino - 0.1
	rg._process_multiball()
	_prova("R10B3 multiball: prima dei 2000 ms non parte", not rg.multiball and rg.tavolo.palline_totali() == prima)
	rg.t = rg._mb_attesa_fino + 0.01
	rg._process_multiball()
	var l4 := rg.stato_luci()
	_prova("R10B3 multiball: dopo 2000 ms parte con 3 palline in più (avvia_multiball del gioco)",
		rg.multiball and rg.tavolo.palline_totali() == prima + 3 and int(rg._mb_bloccate) == 0)
	_prova("R10B3 multiball: le luci del contatore tornano a 0 e quelle del jackpot LAMPEGGIANO (stato 2)",
		int(l4.get("i_lock1", -1)) == 0 and int(l4.get("i_lock2", -1)) == 0 and int(l4.get("i_lock3", -1)) == 0
		and int(l4.get("i_l28", -1)) == 2 and int(l4.get("i_l30", -1)) == 2 and int(l4.get("i_l24", -1)) == 0)
	# ---- 4) la luce del blocco in multiball NON si accende (condizione «non in multiball» dello script)
	rg._luci_forzate.erase("i_l27")
	rg._luci_scritte.erase("i_l27")
	rg.missioni.completate["banco_1"] = 1
	rg.multiball = true
	rg._luci_scritte_dal_banco({"banco_1": 0})
	var in_mb: bool = rg._luci_scritte.has("i_l27")
	var accesa_in_mb: bool = rg._condizione_spente({"luci": ["i_l27"], "modo": "spente", "non_multiball": true})
	rg.multiball = false
	rg._luci_scritte.erase("i_l27")
	rg._luci_scritte_dal_banco({"banco_1": 0})
	_prova("R10B3 condizione: in multiball la luce del blocco NON si accende (il banco si completa ma la condizione non vale)",
		not in_mb and not accesa_in_mb and rg._luci_scritte.has("i_l27")
		and int(rg.stato_luci().get("i_l27", -1)) == 1)
	var d2 := {"luci": ["i_lock1"], "modo": "spente", "non_multiball": true}
	_prova("R10B3 condizione: fuori dal multiball la stessa condizione vale (luce spenta e non in multiball)",
		rg._condizione_spente(d2) and not rg._condizione_spente({"luci": ["i_l28"], "modo": "spente"}))
	rg.multiball = true
	# ---- 5) PREMIO del jackpot: pezzo con la luce lampeggiante → punti = jackpot corrente e luce a 0
	var p0 := rg.punti
	rg._evento_tavolo("bersaglio", "t11", Vector2.ZERO)
	# 500 sono i punti del bersaglio stesso (PUNTI del gioco): il jackpot aggiunge il suo valore corrente
	_prova("R10B3 jackpot: il premio dà i punti del jackpot corrente (100000 + 500 del bersaglio) e spegne la sua luce",
		rg.punti == p0 + 100000 + 500 and int(rg.stato_luci().get("i_l28", -1)) == 0)
	# la luce delle battaglie non si accende: quel premio non si prende (e resta dichiarato)
	var p1 := rg.punti
	rg._evento_tavolo("buca", "pyr", Vector2.ZERO)
	_prova("R10B3 jackpot: il premio su una luce di battaglia (spenta nel nostro gioco) non si prende (solo i 1000 della buca)",
		rg.punti == p1 + 1000)
	# ---- 6) SUPER JACKPOT: basta l'altra luce del jackpot per arrivare a «tutte spente»
	rg._evento_tavolo("bersaglio", "t10", Vector2.ZERO)
	var l5 := rg.stato_luci()
	_prova("R10B3 super: spente tutte le luci del jackpot si accendono quelle del super (i_l29, i_l51)",
		int(l5.get("i_l29", -1)) == 2 and int(l5.get("i_l51", -1)) == 2)
	# ---- 7) INCREMENTO del jackpot: nello script sta nella STESSA Sub del super jackpot (`Target6_Hit`), quindi quel
	# colpo alza il valore E prende il super se è acceso (come fa lo script: prima il super, poi l'incremento)
	var p2 := rg.punti
	rg._luci_forzate["i_l52"] = 1
	rg._evento_tavolo("bersaglio", "t6", Vector2.ZERO)
	rg._luci_forzate["i_l52"] = 0
	_prova("R10B3 jackpot: il colpo su Target6 prende il super (100000 ×4) e alza il valore a 150000",
		int(rg._jackpot_valore) == 150000 and rg.punti == p2 + 400000 + 500
		and int(rg.stato_luci().get("i_l29", -1)) == 0 and int(rg.stato_luci().get("i_l28", -1)) == 2)
	# ---- 8) con il valore a 150000: i due premi normali spengono le due luci, poi il super vale 150000 ×4
	rg._evento_tavolo("bersaglio", "t11", Vector2.ZERO)
	rg._evento_tavolo("bersaglio", "t10", Vector2.ZERO)
	var l5b := rg.stato_luci()
	_prova("R10B3 super: spenti i due jackpot (150000 a testa) si accendono le luci del super (i_l29, i_l51)",
		int(l5b.get("i_l29", -1)) == 2 and int(l5b.get("i_l51", -1)) == 2)
	var p4 := rg.punti
	rg._evento_tavolo("bersaglio", "t6", Vector2.ZERO)
	_prova("R10B3 super jackpot: il colpo con la luce del super accesa dà jackpot ×4 (600000 + 500 del bersaglio)",
		rg.punti == p4 + 600000 + 500 and int(rg.stato_luci().get("i_l29", -1)) == 0
		and int(rg.stato_luci().get("i_l28", -1)) == 2)
	# ---- 9) FINE MULTIBALL: luci del jackpot a 0, valore NON azzerato (si azzera solo a partita nuova)
	rg._fine_multiball()
	var l6 := rg.stato_luci()
	_prova("R10B3 fine multiball: le luci del jackpot e del super sono a 0 e il valore resta 150000",
		int(l6.get("i_l28", -1)) == 0 and int(l6.get("i_l30", -1)) == 0 and int(l6.get("i_l29", -1)) == 0
		and int(rg._jackpot_valore) == 150000 and not rg._jackpot_attivo)
	# ---- 10) TILT: con la guardia del tilt nello script il premio non si dà
	rg.multiball = true
	rg._avvia_multiball_vpx()
	rg.tavolo.tilt = true
	var p3 := rg.punti
	rg._evento_tavolo("bersaglio", "t11", Vector2.ZERO)
	_prova("R10B3 tilt: in tilt il premio del jackpot non si dà (0 punti)", rg.punti == p3)
	rg.tavolo.tilt = false
	# ---- 11) partita nuova: il jackpot torna al valore letto e le luci sono spente
	rg._azzera_partita()
	_prova("R10B3 partita nuova: jackpot di nuovo 100000 e luci del jackpot spente",
		int(rg._jackpot_valore) == 100000 and int(rg.stato_luci().get("i_l28", -1)) == 0 and int(rg._mb_bloccate) == 0)
	rg.queue_free()

# ============================================================ R10E (07/12/2026) EFFETTI DI LUCE DELLE REGOLE
## Script finto per R10E (niente nomi del tavolo pilota: D-029). Ha una routine d'aiuto con `Select Case n`
## (con `Case 1:` e l'istruzione sulla stessa riga, `Case 2, 3` e `Case Else`), due eventi di pezzo (uno con DUE
## effetti in fila sulla stessa sequenza), un banco, il modo attesa, un premio jackpot, una pallina extra e una
## chiamata con un caso che nella tabella NON c'è (deve essere dichiarata).
const SCRIPT_R10E := """Sub LightEffect(n)
    Select Case n
        Case 0
            LightSeqIns.Play SeqAlloff
        Case 1: LightSeqIns.UpdateInterval = 10
            LightSeqIns.Play SeqBlinking, , 15, 10
        Case 2, 3
            LightSeqIns.Play SeqRandom, 50, , 1000
        Case Else
            LightSeqIns.Play SeqUpOn, 50
    End Select
End Sub

Sub StartAttract
    LightEffect 1
End Sub

Sub B1_Hit
    LightEffect 1
End Sub

Sub Check2BankTargets
    If l0.State = 1 AND l1.State = 1 Then
        LightEffect(2)
    End If
End Sub

Sub K1_Hit
    LightEffect 1
    LightEffect 2
End Sub

Sub AwardJackpot()
    AddScore Jackpot(CurrentPlayer)
    LightEffect 3
End Sub

Sub AwardExtraBall()
    LightEffect 0
End Sub

Sub AwardSpecial()
    LightEffect 9
End Sub
"""

## Un tavolo finto con il pack delle sequenze scritto in user:// (parts/ LightSeqIns, collections/aLights, script.vbs).
func _pack_effetti() -> String:
	var base := ProjectSettings.globalize_path("user://prova_effetti_luci")
	DirAccess.make_dir_recursive_absolute(base.path_join("parts"))
	DirAccess.make_dir_recursive_absolute(base.path_join("collections"))
	var f := FileAccess.open(base.path_join("parts/LightSeqIns.json"), FileAccess.WRITE)
	f.store_string('{"$type":"lightseq","collection":"aLights","update_interval":10,"center_x":50.0,"center_y":50.0}')
	f.close()
	f = FileAccess.open(base.path_join("collections/aLights.json"), FileAccess.WRITE)
	f.store_string('{"parts":["L0","L1","L2","L3"]}')
	f.close()
	f = FileAccess.open(base.path_join("script.vbs"), FileAccess.WRITE)
	f.store_string(SCRIPT_R10E)
	f.close()
	return base

## Il tavolo dell'editor che descrive questo pack: 4 luci, un bumper «B1», una buca «K1», la missione del banco e le
## voci delle regole che danno i momenti di gioco (jackpot, pallina extra). Niente punti: qui si provano le LUCI.
func _desc_effetti(pack: String) -> Dictionary:
	var d := {"inserti": [], "luci_grandi": [], "vpx_tavolo": Vector2(100, 100),
		"bumper": [{"id": "b1", "vpx": "B1"}], "buche": [{"id": "k1", "vpx": "K1"}],
		"missioni": [{"id": "banco_1", "nome": "Banco di 2", "origine_sub": "Check2BankTargets",
			"banco": {"sub": "Check2BankTargets"}, "fasi": [{"quando": {"tipo": "bumper"}, "volte": 1}],
			"premio": {"punti": 1000}}],
		"regole_vpx": {"multiball": {"jackpot": {"premio_sub": "AwardJackpot", "super": {}}},
			"extra_ball": {"premi": ["AwardExtraBall"]}}}
	# le 4 luci del gruppo della sequenza (nomi VPX come nel pack): senza di loro la sequenza non tocca niente
	for i in 4:
		(d["inserti"] as Array).append({"id": "L%d" % i, "vpx": "L%d" % i,
			"pos": Vector2(10 + 20 * i, 10) * ImportaVPX.MM})
	# le sequenze si leggono con il tavolo COMPLETO: gli eventi delle regole stanno nei dati del tavolo
	var r := SequenzeScriptVPX.analizza(pack, d)
	d["sequenze_luci"] = r["sequenze"]
	d["_lettura"] = r
	return d

func _test_effetti_luci() -> void:
	# ---------------------------------------------------------------- 1) la tabella `Select Case` letta dal corpo
	var lett := SuoniScriptVPX._script(SCRIPT_R10E)
	var aiuti := SequenzeScriptVPX._aiuti_select_case(lett, ["LightSeqIns"])
	_prova("R10E tabella: «LightEffect» è una routine d'aiuto (un parametro + `Select Case` sul parametro)", aiuti.has("lighteffect"))
	var casi: Dictionary = {}
	var a0 = aiuti.get("lighteffect", null)
	if a0 is Dictionary:
		casi = a0.get("casi", {})
	_prova("R10E tabella: i casi 0, 1, 2, 3 («Case 2, 3» vale per tutti e due) e il Case Else sono letti",
		casi.has(0) and casi.has(1) and casi.has(2) and casi.has(3) and casi.has(-1))
	var c1: Dictionary = {}
	if not (casi.get(1, []) as Array).is_empty():
		c1 = (casi[1] as Array)[0]
	_prova("R10E tabella: il caso 1 è «SeqBlinking, , 15, 10» con l'intervallo 10 scritto sulla riga del Case",
		str(c1.get("nome", "")) == "SeqBlinking" and int(c1.get("coda", -1)) == 0 and int(c1.get("ripeti", 0)) == 15
		and int(c1.get("pausa", 0)) == 10 and int(c1.get("intervallo", 0)) == 10)
	var c2: Dictionary = {}
	if not (casi.get(2, []) as Array).is_empty():
		c2 = (casi[2] as Array)[0]
	_prova("R10E tabella: l'intervallo 10 del caso 1 vale anche nel caso 2 (in VPX la proprietà resta sul pezzo)",
		str(c2.get("nome", "")) == "SeqRandom" and int(c2.get("intervallo", 0)) == 10 and int(c2.get("pausa", 0)) == 1000)
	var ce: Dictionary = {}
	if not (casi.get(-1, []) as Array).is_empty():
		ce = (casi[-1] as Array)[0]
	_prova("R10E tabella: il Case Else è «SeqUpOn, 50»", str(ce.get("nome", "")) == "SeqUpOn" and int(ce.get("coda", 0)) == 50)

	# ---------------------------------------------------------------- 2) le chiamate agganciate ai momenti di gioco
	var pack := _pack_effetti()
	var d := _desc_effetti(pack)
	var r: Dictionary = d["_lettura"]
	var sq: Dictionary = (r["sequenze"] as Array)[0] if not (r["sequenze"] as Array).is_empty() else {}
	var per_evento := {}
	var attesa := 0
	for c in (sq.get("chiamate", []) as Array):
		if str(c.get("momento", "")) == "attesa":
			attesa += 1
		for e in (c.get("eventi", []) as Array):
			per_evento[str(e)] = int(per_evento.get(str(e), 0)) + 1
	_prova("R10E eventi: il colpo sul bumper («B1_Hit») è agganciato a «pezzo:b1|bumper»", int(per_evento.get("pezzo:b1|bumper", 0)) == 1)
	_prova("R10E eventi: il banco («Check2BankTargets», chiamata `LightEffect(2)`) è agganciato a «banco:Check2BankTargets»",
		int(per_evento.get("banco:Check2BankTargets", 0)) == 1)
	_prova("R10E eventi: il jackpot («AwardJackpot») è agganciato a «jackpot»", int(per_evento.get("jackpot", 0)) == 1)
	_prova("R10E eventi: la pallina extra («AwardExtraBall») è agganciata a «extra_ball»", int(per_evento.get("extra_ball", 0)) == 1)
	_prova("R10E coda: «K1_Hit» chiama DUE effetti (casi 2 e 3) e sono agganciati tutti e due allo stesso evento",
		int(per_evento.get("pezzo:k1|buca", 0)) == 2)
	_prova("R10E attesa: la chiamata del modo attesa resta «attesa» e NON è un effetto delle regole",
		attesa == 1 and not per_evento.has("attesa"))
	var dich: Array = r.get("dichiarati", []) if r.get("dichiarati") is Array else []
	_prova("R10E dichiarato: la chiamata con un caso che non c'è (`LightEffect 9`) è dichiarata, non persa in silenzio",
		dich.size() == 1 and str(dich[0]).contains("non agganciato") and str(dich[0]).contains("caso=9") and str(dich[0]).contains("awardspecial"))
	_prova("R10E: il Case Else non si usa per un caso che non c'è (meglio dichiarare che suonare a caso)",
		not per_evento.has("AwardSpecial"))
	_prova("R10E conteggio: 6 effetti agganciati su 7 chiamate vere (le 3 righe-modello dentro «LightEffect» non si contano)",
		int(r.get("effetti", 0)) == 6 and int(r.get("chiamate", 0)) == 7)

	# ---------------------------------------------------------------- 2b) quello che vede l'editor (scheda luci, sola lettura)
	var eti: Array = []
	for c in SequenzeScriptVPX.effetti_di(sq):
		eti.append_array(SequenzeScriptVPX.etichette_eventi(c))
	_prova("R10E editor: ogni effetto dice A QUALE EVENTO parte (etichette in italiano, es. «banco completato «…»»)",
		eti.has("banco completato «Check2BankTargets»") and eti.has("jackpot preso")
		and eti.has("inizio multiball") == false and eti.has("colpo su «b1» (bumper)"))
	var cc := SequenzeScriptVPX.conta(d)
	_prova("R10E editor: il conteggio della scheda luci dice 6 effetti agganciati su 5 eventi diversi",
		int(cc["effetti"]) == 6 and int(cc["eventi"]) == 5)
	_prova("R10E editor: le etichette delle chiavi d'evento del gioco",
		SequenzeScriptVPX.etichetta_evento("multiball") == "inizio multiball"
		and SequenzeScriptVPX.etichetta_evento("super") == "super jackpot preso"
		and SequenzeScriptVPX.etichetta_evento("bonus") == "bonus di fine pallina")

	# ---------------------------------------------------------------- 3) il motore: a quell'evento parte la sequenza
	var motore := SequenzeLuci.new()
	motore.prepara(r["sequenze"])
	var ef := EffettiLuci.new()
	add_child(ef)
	var n_ev := ef.prepara(d, motore)
	_prova("R10E gioco: il gioco conosce i 5 eventi agganciati (6 chiamate: sulla buca ne arrivano due)",
		n_ev == 5 and ef.chiamate_agganciate == 6)
	_prova("R10E gioco: un evento senza effetti agganciati non fa partire niente", ef.evento("pezzo:nessuno|bumper") == 0)
	var avv := ef.evento("pezzo:b1|bumper")
	_prova("R10E gioco: l'effetto del colpo sul bumper parte (1 chiamata in coda) e finisce nell'elenco degli avvii",
		avv == 1 and int(ef.partiti.get("pezzo:b1|bumper", 0)) == 1 and motore.rapporto_effetti().size() == 1)
	# l'animazione gira davvero e poi le luci tornano allo stato delle regole (StopPlay)
	var toccate := false
	for i in 40:
		motore.avanza(10.0)
		for i2 in 4:
			if motore.stato("L%d" % i2) >= 0:
				toccate = true
	_prova("R10E motore: la sequenza dell'effetto accende davvero le luci del gruppo", toccate)
	for i in 2000:
		motore.avanza(10.0)
	_prova("R10E motore: finita la coda le luci tornano alle regole (nessuna luce più comandata dalla sequenza)",
		motore.stato("L0") == -1 and motore.in_corso() == 0)
	# coda di DUE effetti sulla stessa sequenza (come VPX: il secondo aspetta il primo)
	var avv2 := ef.evento("pezzo:k1|buca")
	var righe_ef := motore.rapporto_effetti().filter(func(v): return str(v["evento"]) == "pezzo:k1|buca")
	_prova("R10E coda: due chiamate per lo stesso evento entrano in coda tutte e due (2 avvii, 2 animazioni diverse)",
		avv2 == 2 and righe_ef.size() == 2 and str(righe_ef[0]["anim"]) != str(righe_ef[1]["anim"]))
	# il modo attesa: la sua sequenza parte lo stesso, come prima di R10E
	motore.passo(10.0, true, false)
	var righe_att := motore.rapporto().filter(func(v): return str(v["momento"]) == "attesa")
	_prova("R10E attesa invariata: fuori partita parte la sequenza del modo attesa (momento=attesa)",
		righe_att.size() == 1)
	motore.passo(10.0, false, false)

	# ---------------------------------------------------------------- 4) il BANCO completato: il segnale del gioco
	var dg: Dictionary = load("res://tests/test_motore.gd").descrizione()
	dg["classifica"] = false
	dg["bumper"] = [{"id": "b1", "vpx": "B1", "pos": Vector2(200, 330), "raggio": 25.0, "livello": 1}]
	dg["buche"] = [{"id": "k1", "vpx": "K1", "pos": Vector2(300, 600), "raggio": 20.0, "tipo": "buca", "tempo": 0.5}]
	dg["missioni"] = (d["missioni"] as Array).duplicate(true)
	dg["sequenze_luci"] = r["sequenze"]
	var rg: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rg.salva_record = false
	rg.collega(TavoloFisico.new(dg))
	add_child(rg)
	rg.stato = RegoleBase.GIOCO
	rg.t = 10.0
	rg._azzera_partita()
	rg._inizio_pallina()
	rg.missioni.tick(20.0)
	var motore2 := SequenzeLuci.new()
	motore2.prepara(dg["sequenze_luci"])
	var ef2 := EffettiLuci.new()
	add_child(ef2)
	ef2.prepara(dg, motore2)
	ef2.collega(rg.tavolo, rg)
	_prova("R10E banco: la missione del banco è in corso prima del colpo", rg.missioni.corrente >= 0)
	rg.tavolo.evento.emit("bumper", "b1", Vector2.ZERO)          # il colpo che completa il banco
	_prova("R10E banco: completata la missione parte l'effetto agganciato al banco (segnale `completata`)",
		rg.missioni.completate.has("banco_1") and int(ef2.partiti.get("banco:Check2BankTargets", 0)) == 1)
	_prova("R10E pezzo: con i segnali collegati il colpo su un pezzo fa partire il suo effetto (1 avvio)",
		int(ef2.partiti.get("pezzo:b1|bumper", 0)) == 1)
	rg.tavolo.evento.emit("buca", "k1", Vector2.ZERO)
	_prova("R10E coda: il colpo sulla buca mette in coda DUE effetti (2 avvii)", int(ef2.partiti.get("pezzo:k1|buca", 0)) == 2)
	rg.queue_free()
	ef.queue_free()
	ef2.queue_free()

## R10G: la MODALITA (le «battaglie») letta dallo script: macchina a stati, contatore/soglia, luci obiettivo, wizard,
## avvio da una buca con ritardo, salva-pallina, scelta a caso e una cosa non riconoscibile DICHIARATA (mai silenzio).
func _test_modalita_script() -> void:
	var script := """Sub lock_Hit
    If(Battle(CurrentPlayer, NewBattle) = 2)AND(Battle(CurrentPlayer, 0) = 0)Then
        vpmtimer.addtimer 1500, "StartBattle '"
    End If
End Sub

Sub SelectBattle
    Dim i
    If Battle(CurrentPlayer, 0) = 0 Then
        For i = 1 to 3
            If Battle(CurrentPlayer, i) = 2 Then Battle(CurrentPlayer, i) = 0
        Next
        Select Case BattlesWon(CurrentPlayer)
            Case 2:NewBattle = 3:Battle(CurrentPlayer, NewBattle) = 2:UpdateBattleLights:StartBattle
            Case Else
                NewBattle = INT(RND * 2 + 1)
                do while Battle(CurrentPlayer, NewBattle) <> 0
                    NewBattle = INT(RND * 2 + 1)
                loop
                Battle(CurrentPlayer, NewBattle) = 2
                Light9.State = 2
                UpdateBattleLights
        End Select
    End If
End Sub

Sub UpdateBattleLights
    Light10.State = Battle(CurrentPlayer, 1)
    Light11.State = Battle(CurrentPlayer, 2)
    Light12.State = Battle(CurrentPlayer, 3)
End Sub

Sub StartBattle
    Battle(CurrentPlayer, 0) = NewBattle
    EnableBallSaver 12
    Select Case NewBattle
        Case 1
            DMD CL("SPIN"), CL("SHOOT THE SPINNER"), "", eNone, eNone, eNone, 1500, True, ""
            Light20.State = 2
            SpinCount = 0
            pupevent 800
        Case 2
            DMD CL("LAMPS"), CL("SHOOT THE LIGHTS"), "", eNone, eNone, eNone, 1500, True, ""
            Light21.State = 2
            Light22.State = 2
        Case 3
            DMD CL("FINAL"), CL("SHOOT ANYTHING"), "", eNone, eNone, eNone, 1500, True, ""
            AddMultiball 2
    End Select
End Sub

Sub CheckWinBattle
    Select Case NewBattle
        Case 1
            If SpinCount = 4 Then WinBattle : End If
        Case 2
            If Light21.State + Light22.State = 0 Then WinBattle : End If
    End Select
End Sub

Sub WinBattle
    BattlesWon(CurrentPlayer) = BattlesWon(CurrentPlayer) + 1
    Battle(CurrentPlayer, 0) = 0
    Battle(CurrentPlayer, NewBattle) = 1
    UpdateBattleLights
    StopBattle2
    SelectBattle
End Sub

Sub StopBattle
    Dim i
    Battle(CurrentPlayer, 0) = 0
    For i = 0 to 3
        If Battle(CurrentPlayer, i) = 2 Then Battle(CurrentPlayer, i) = 0
    Next
    UpdateBattleLights
End Sub

Sub StopBattle2
    Light20.State = 0
    Light21.State = 0
    Light22.State = 0
End Sub

Sub EnableBallSaver(seconds)
    bBallSaverActive = True
    BallSaverTimer.Interval = 1000 * seconds
    BallSaverTimer.Enabled = True
End Sub

Sub BallSaverTimer_Timer
    BallSaverTimer.Enabled = False
    bBallSaverActive = False
End Sub

Sub AddMultiball(n)
    BallsToEject = BallsToEject + n
    CreateBall
End Sub

Sub spinner1_Spin
    Addscore spinnervalue(CurrentPlayer)
    Select Case Battle(CurrentPlayer, 0)
        Case 1
            SpinCount = SpinCount + 1
            CheckWinBattle
    End Select
End Sub

Sub TargetA_Hit
    AddScore 1000
    Select Case Battle(CurrentPlayer, 0)
        Case 2
            If Light21.State = 2 Then
                Light21.State = 0
                CheckWinBattle
            End If
    End Select
End Sub

Sub AddScore(points)
    Score(CurrentPlayer) = Score(CurrentPlayer) + points
End Sub
"""
	var pezzi := [{"id": "buca_lock", "vpx": "lock", "lista": "buche"}, {"id": "sp1", "vpx": "spinner1", "lista": "spinner"},
		{"id": "ta", "vpx": "TargetA", "lista": "bersagli"}]
	var luci := [{"id": "luce9", "vpx": "Light9"}, {"id": "luce10", "vpx": "Light10"}, {"id": "luce11", "vpx": "Light11"},
		{"id": "luce12", "vpx": "Light12"}, {"id": "luce20", "vpx": "Light20"}, {"id": "luce21", "vpx": "Light21"},
		{"id": "luce22", "vpx": "Light22"}]
	var r := RegoleScriptVPX.analizza_testo(script, {}, pezzi, luci)
	var m: Dictionary = r.get("modalita_tavolo", {}) if r.get("modalita_tavolo") is Dictionary else {}
	_prova("modalità script: la macchina a stati è letta dal corpo (stato in Battle, pronta 2, vinta 1, vinte in BattlesWon, scelta in NewBattle)",
		str((m.get("stato", {}) as Dictionary).get("variabile", "")) == "Battle"
		and int(((m.get("stato", {}) as Dictionary).get("valori", {}) as Dictionary).get("pronta", 0)) == 2
		and int(((m.get("stato", {}) as Dictionary).get("valori", {}) as Dictionary).get("vinta", 0)) == 1
		and str((m.get("stato", {}) as Dictionary).get("vittorie", "")) == "BattlesWon"
		and str((m.get("stato", {}) as Dictionary).get("scelta", "")) == "NewBattle")
	_prova("modalità script: le Sub si riconoscono dal corpo, non dal nome (avvio/controllo/vittoria/fine pallina)",
		str((((m.get("stato", {}) as Dictionary).get("sub", {}) as Dictionary)).get("avvio", "")) == "startbattle"
		and str((((m.get("stato", {}) as Dictionary).get("sub", {}) as Dictionary)).get("controllo", "")) == "checkwinbattle"
		and str((((m.get("stato", {}) as Dictionary).get("sub", {}) as Dictionary)).get("vittoria", "")) == "winbattle")
	var bat: Array = m.get("battaglie", [])
	_prova("modalità script: 3 battaglie di cui 2 normali e 1 wizard (dopo 2 vinte, avvio immediato)",
		bat.size() == 3 and int(m.get("battaglie_normali", 0)) == 2
		and (m.get("wizard", []) as Array).size() == 1
		and int(((m.get("wizard", []) as Array)[0] as Dictionary).get("dopo_vittorie", 0)) == 2
		and str(((m.get("wizard", []) as Array)[0] as Dictionary).get("avvio", "")) == "immediato")
	var b1: Dictionary = bat[0] if bat.size() > 0 else {}
	_prova("modalità script: battaglia 1 a contatore (SpinCount fino a 4) con la sua luce obiettivo e la luce di stato",
		str(b1.get("tipo", "")) == "contatore" and str(b1.get("contatore", "")) == "SpinCount" and int(b1.get("soglia", 0)) == 4
		and (b1.get("luci_obiettivo", []) as Array) == ["luce20"] and (b1.get("luci_stato", []) as Array) == ["luce10"])
	_prova("modalità script: i pezzi che fanno avanzare la battaglia 1 sono quelli dentro il suo caso (spinner1/spinner)",
		(b1.get("pezzi", []) as Array).size() == 1 and str(((b1.get("pezzi", []) as Array)[0] as Dictionary).get("id", "")) == "sp1"
		and str(((b1.get("pezzi", []) as Array)[0] as Dictionary).get("evento", "")) == "spinner")
	_prova("modalità script: battaglia 2 a luci obiettivo (tutte spente) col pezzo che le spegne dentro il suo caso",
		str((bat[1] as Dictionary).get("tipo", "")) == "luci" and int((bat[1] as Dictionary).get("soglia", -1)) == 0
		and (bat[1].get("luci_obiettivo", []) as Array) == ["luce21", "luce22"]
		and (bat[1].get("pezzi", []) as Array).any(func(x): return str(x["id"]) == "ta" and str(x["evento"]) == "bersaglio"))
	_prova("modalità script: la wizard accende il multiball da 2 palline (azione letta dal corpo della Sub che crea palline)",
		int(((bat[2] as Dictionary).get("azioni", {}) as Dictionary).get("multiball", 0)) == 2)
	var av: Dictionary = m.get("avvio", {})
	_prova("modalità script: si avvia dalla buca «lock» con 1500 ms e la condizione «pronta e nessuna in corso»",
		(av.get("pezzi", []) as Array).size() == 1 and str(((av.get("pezzi", []) as Array)[0] as Dictionary).get("id", "")) == "buca_lock"
		and int(av.get("ritardo_ms", 0)) == 1500 and str(av.get("condizione", "")).contains("pronta"))
	_prova("modalità script: salva-pallina di 12 s dall'avvio e luce «pronta» della scelta",
		int((m.get("ball_save", {}) as Dictionary).get("secondi", 0)) == 12
		and (m.get("luci_pronta", []) as Array) == ["luce9"] and bool(m.get("scelta_caso", false)))
	_prova("modalità script: le 3 luci di stato sono quelle scritte dalla Sub che riporta lo stato (Light10/11/12)",
		(m.get("luci_stato", []) as Array).size() == 3
		and (m.get("luci_stato", []) as Array).all(func(x): return str(x["luce"]) != ""))
	_prova("modalità script: la cosa non riconoscibile è DICHIARATA in una riga (pupevent della battaglia 1)",
		(b1.get("non_agganciate", []) as Array).any(func(x): return str(x).contains("pupevent 800")))
	_prova("modalità script: il diario dice le battaglie trovate e la scelta a caso",
		RegoleScriptVPX.riassunto({"regole_importate": r["riassunto"]}).contains("Modalità dallo script")
		and RegoleScriptVPX.riassunto({"regole_importate": r["riassunto"]}).contains("a caso"))
	_prova("modalità script: la tabella del tavolo ha una riga per battaglia e le righe «MODALITA non agganciata»",
		RegoleScriptVPX.tabella_modalita(r).contains("LAMPS")
		and RegoleScriptVPX.tabella_modalita(r).contains("MODALITA non agganciata"))
	# ---- uno script SENZA modalità: nessuna chiave, nessuna riga nel diario (identico a prima)
	var senza := RegoleScriptVPX.analizza_testo("Sub B1_Hit\n    AddScore 500\nEnd Sub\n\nSub AddScore(p)\n    Score(CurrentPlayer) = Score(CurrentPlayer) + p\nEnd Sub\n",
		{}, [{"id": "b1", "vpx": "B1", "lista": "bumper"}], [])
	_prova("modalità: un tavolo senza modalità non ha la chiave e non aggiunge righe",
		not senza.has("modalita_tavolo") and not RegoleScriptVPX.riassunto({"regole_importate": senza["riassunto"]}).contains("Modalità"))
	# ---- una forma di modalità che NON si chiude: si dichiara (mai silenzio), senza inventare battaglie
	var mezzo := RegoleScriptVPX.analizza_testo("Sub ChangeSong\n    Select Case Mode(CurrentPlayer, 0)\n        Case 1:PlaySound \"a\"\n        Case 2:PlaySound \"b\"\n    End Select\nEnd Sub\n\nSub AddScore(p)\n    Score(CurrentPlayer) = Score(CurrentPlayer) + p\nEnd Sub\n\nSub B1_Hit\n    AddScore 100\nEnd Sub\n",
		{}, [{"id": "b1", "vpx": "B1", "lista": "bumper"}], [])
	_prova("modalità: un indice di modalità senza macchina a stati è dichiarato «MODALITA non riconosciuta forma=… sub=…»",
		not mezzo.has("modalita_tavolo")
		and RegoleScriptVPX.riassunto({"regole_importate": mezzo["riassunto"]}).contains("MODALITA non riconosciuta forma=")
		and RegoleScriptVPX.riassunto({"regole_importate": mezzo["riassunto"]}).contains("sub=changesong"))

# ============================================================ R10H2 (07/12/2026) LE BATTAGLIE GIOCATE
## I dati di una modalità a battaglie: 3 battaglie normali (una a contatore, una a LUCI con la luce che spegne OGNI pezzo,
## una a contatore corto) e 2 «maggiori» (la seconda azzera tutto alla fine, come la routine del reset dello script).
## Struttura identica a quella che scrive il lettore (vedi `_test_modalita_script`): qui si prova il GIOCO, non la lettura.
func _dati_battaglie_gioco() -> Dictionary:
	return {
		"stato": {"variabile": "Battle", "attiva": "Battle(CurrentPlayer, 0)", "giocatore": "CurrentPlayer",
			"scelta": "NewBattle", "vittorie": "BattlesWon", "valori": {"da_fare": 0, "pronta": 2, "vinta": 1},
			"sub": {"scelta": "selectbattle", "avvio": "startbattle", "controllo": "checkwinbattle", "vittoria": "winbattle",
				"fine_pallina": "stopbattle"}},
		"battaglie": [
			{"n": 1, "nome": "SPIN", "obiettivo": "SHOOT THE SPINNER", "tipo": "contatore", "contatore": "SpinCount", "soglia": 4,
				"pezzi": [{"id": "sp1", "evento": "spinner"}], "luci_obiettivo": ["luce20"], "luci_stato": ["luce10"],
				"wizard": false, "avvio": "da pezzo"},
			{"n": 2, "nome": "LAMPS", "obiettivo": "SHOOT THE LIGHTS", "tipo": "luci", "soglia": 0,
				"pezzi": [{"id": "ta", "evento": "bersaglio", "luci": ["luce21"], "punti": 50000},
					{"id": "tb", "evento": "bersaglio", "luci": ["luce22"], "punti": 50000}],
				"luci_obiettivo": ["luce21", "luce22"], "luci_stato": ["luce11"], "wizard": false, "avvio": "da pezzo"},
			{"n": 3, "nome": "SIDE", "obiettivo": "SHOOT THE LANE", "tipo": "contatore", "contatore": "LaneHits", "soglia": 2,
				"pezzi": [{"id": "sb", "evento": "sensore"}], "luci_obiettivo": ["luce30"], "luci_stato": ["luce13"],
				"wizard": false, "avvio": "da pezzo"},
			{"n": 4, "nome": "WIZ1", "tipo": "nessuna", "soglia": 0, "pezzi": [], "luci_obiettivo": [], "luci_stato": ["luce31"],
				"wizard": true, "avvio": "immediato", "dopo_vittorie": 2, "azioni": {"multiball": 2}},
			{"n": 5, "nome": "WFINAL", "tipo": "nessuna", "soglia": 0, "pezzi": [], "luci_obiettivo": [], "luci_stato": ["luce32"],
				"wizard": true, "avvio": "immediato", "dopo_vittorie": 3, "azzera_vittorie": true,
				"azioni": {"multiball": 3, "jackpot": true}}],
		"wizard": [{"n": 4, "dopo_vittorie": 2, "avvio": "immediato", "azzera": false},
			{"n": 5, "dopo_vittorie": 3, "avvio": "immediato", "azzera": true}],
		"scelta_caso": true, "battaglie_normali": 3,
		"luci_pronta": ["luce9"], "luci_pronta_vpx": ["light9"],
		"luci_stato": [{"battaglia": 1, "luce": "luce10", "vpx": "light10"}, {"battaglia": 2, "luce": "luce11", "vpx": "light11"},
			{"battaglia": 3, "luce": "luce13", "vpx": "light13"}, {"battaglia": 4, "luce": "luce31", "vpx": "light31"},
			{"battaglia": 5, "luce": "luce32", "vpx": "light32"}],
		"luci_senza_id": [],
		"avvio": {"pezzi": [{"id": "buca_lock", "evento": "buca"}], "sub": "startbattle", "ritardo_ms": 1500,
			"condizione": "la battaglia scelta è pronta e nessuna battaglia è in corso"},
		"ball_save": {"secondi": 12, "sub": "enableballsaver", "certo": true}}

## Un tavolo di prova con le regole vere dei tavoli nuovi, la modalità delle battaglie e ANCHE il blocco del multiball sulla
## stessa buca (per provare che le due regole convivono, come nello script).
func _gioco_battaglie(mo: Dictionary) -> RegoleBase:
	var d: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d["classifica"] = false
	d["buche"] = [{"id": "buca_lock", "pos": Vector2(300, 600), "raggio": 20.0, "tipo": "buca", "tempo": 0.5}]
	d["spinner"] = [{"id": "sp1", "pos": Vector2(200, 300), "raggio": 20.0}]
	d["sensori"] = [{"id": "sb", "pos": Vector2(250, 300), "raggio": 15.0}]
	d["bersagli"] = [{"id": "ta", "pos": Vector2(250, 350), "gruppo": ""}, {"id": "tb", "pos": Vector2(280, 350), "gruppo": ""}]
	d["inserti"] = [{"id": "luce9", "luce_cotta": true}, {"id": "luce10", "luce_cotta": true}, {"id": "luce11", "luce_cotta": true},
		{"id": "luce13", "luce_cotta": true}, {"id": "luce20", "luce_cotta": true}, {"id": "luce21", "luce_cotta": true},
		{"id": "luce22", "luce_cotta": true}, {"id": "luce30", "luce_cotta": true}, {"id": "luce31", "luce_cotta": true},
		{"id": "luce32", "luce_cotta": true},
		{"id": "i_blocco", "luce_cotta": true, "luce_modo": "missione_fatta", "luce_rif": "banco_x", "luce_cond": {"luci": [], "modo": "spente"}},
		{"id": "i_jp", "luce_cotta": true}]
	d["modalita_tavolo"] = mo
	d["regole_vpx"] = {"multiball": {"avvio": {"palline": 2, "sub": "startmainmultiball"},
		"blocco": {"luce": "i_blocco", "soglia": 2, "ritardo_ms": 1000, "pezzi": [{"id": "buca_lock", "evento": "buca"}]},
		"jackpot": {"valore": 100000, "luci_multiball": ["i_jp"], "premi": [], "incrementi": [], "fine": {}}}}
	var rg: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rg.salva_record = false
	rg.collega(TavoloFisico.new(d))
	add_child(rg)
	rg.stato = RegoleBase.GIOCO
	rg.t = 10.0
	rg._azzera_partita()
	rg._inizio_pallina()
	return rg

## I colpi che vincono la battaglia `n` (contatore alla soglia, oppure le sue luci tutte spente).
func _vinci_battaglia_gioco(rg: RegoleBase, n: int) -> void:
	match n:
		1:
			for i in 4:
				rg._evento_tavolo("spinner", "sp1", Vector2.ZERO)
		2:
			rg._evento_tavolo("bersaglio", "ta", Vector2.ZERO)
			rg._evento_tavolo("bersaglio", "tb", Vector2.ZERO)
		3:
			for i in 2:
				rg._evento_tavolo("sensore", "sb", Vector2.ZERO)
		_:
			pass

func _test_modalita_gioco() -> void:
	var stato_luce := {1: "luce10", 2: "luce11", 3: "luce13", 4: "luce31", 5: "luce32"}
	var obiettivi := {1: ["luce20"], 2: ["luce21", "luce22"], 3: ["luce30"]}
	var rg := _gioco_battaglie(_dati_battaglie_gioco())
	var mo_r: ModalitaBattaglie = rg.modalita
	_prova("R10H2 gioco: la modalità è preparata e UNA sola battaglia non vinta è «pronta» (a caso fra le 3)",
		mo_r != null and mo_r.pronta in [1, 2, 3] and mo_r.attiva == 0 and mo_r.vinte == 0
		and int(mo_r.stato[mo_r.pronta]) == 2)
	var pr: int = mo_r.pronta
	var altre: Array = [1, 2, 3].filter(func(x): return x != pr)
	var l0 := rg.stato_luci()
	_prova("R10H2 luci: la luce «pronta» lampeggia (2), la luce di stato della pronta è 2 e quelle «da fare» sono 0",
		int(l0.get("luce9", -1)) == 2 and int(l0.get(str(stato_luce[pr]), -1)) == 2
		and altre.all(func(x): return int(l0.get(str(stato_luce[int(x)]), -1)) == 0))
	# ---- il colpo della buca: conta il blocco del multiball E prenota la battaglia (le due regole sulla stessa buca)
	rg.missioni.completate["banco_x"] = 1
	rg._luci_scritte["i_blocco"] = true
	rg._evento_tavolo("buca", "buca_lock", Vector2.ZERO)
	_prova("R10H2 blocco+avvio: lo stesso colpo della buca conta il blocco del multiball (1) e PRENOTA la battaglia",
		int(rg._mb_bloccate) == 1 and mo_r.attesa and mo_r.attiva == 0)
	mo_r.tick(rg.t + 1.4)
	_prova("R10H2 avvio: prima dei 1500 ms letti la battaglia NON è partita", mo_r.attiva == 0)
	rg.t = 11.6
	mo_r.tick(rg.t)
	_prova("R10H2 avvio: dopo il ritardo letto la battaglia è partita con il contatore a 0",
		mo_r.attiva == pr and int(mo_r.contatori.get(pr, -1)) == 0)
	var l1 := rg.stato_luci()
	_prova("R10H2 avvio: luci obiettivo della battaglia a 2, luce «pronta» spenta, luce di stato 2",
		(obiettivi[pr] as Array).all(func(x): return int(l1.get(str(x), -1)) == 2)
		and int(l1.get("luce9", -1)) == 0 and int(l1.get(str(stato_luce[pr]), -1)) == 2)
	_prova("R10H2 avvio: il salva-pallina è armato per i secondi letti (12 s)",
		rg.salva_fino >= 23.5 and rg.salva_fino <= 23.7)
	# ---- un pezzo che non è della battaglia in corso non fa avanzare niente
	if pr != 3:
		rg._evento_tavolo("sensore", "sb", Vector2.ZERO)
	else:
		rg._evento_tavolo("bersaglio", "tb", Vector2.ZERO)
	_prova("R10H2 contatore: un pezzo che non è della battaglia in corso non fa avanzare niente",
		int(mo_r.contatori.get(pr, 0)) == 0
		and (pr != 2 or (mo_r._luci_lit.get(2, {}) as Dictionary).size() == 2))
	# ---- la vittoria della battaglia in corso (contatore alla soglia, oppure le sue luci tutte spente)
	if pr == 2:
		rg._evento_tavolo("bersaglio", "ta", Vector2.ZERO)
		rg._evento_tavolo("bersaglio", "tb", Vector2.ZERO)
	else:
		_vinci_battaglia_gioco(rg, pr)
	var l3 := rg.stato_luci()
	_prova("R10H2 vittoria: alla soglia letta la battaglia è vinta (stato 1, vinte 1, nessuna in corso)",
		int(mo_r.stato[pr]) == 1 and mo_r.vinte == 1 and mo_r.attiva == 0)
	_prova("R10H2 vittoria: la luce di stato passa a 1 e le luci obiettivo sono spente",
		int(l3.get(str(stato_luce[pr]), -1)) == 1
		and (obiettivi[pr] as Array).all(func(x): return int(l3.get(str(x), -1)) == 0))
	_prova("R10H2 scelta: dopo la vittoria si sceglie di nuovo SOLO fra le non vinte",
		mo_r.pronta != 0 and mo_r.pronta != pr and int(mo_r.stato[mo_r.pronta]) == 2)
	# ---- fine pallina: la battaglia in corso non vinta torna «da fare» e le luci obiettivo si spengono
	var pr2: int = mo_r.pronta
	rg.t = 20.0
	rg._evento_tavolo("buca", "buca_lock", Vector2.ZERO)
	rg.t = 21.6
	mo_r.tick(rg.t)
	var avviata: int = mo_r.attiva
	rg._inizio_pallina()
	var l4 := rg.stato_luci()
	_prova("R10H2 fine pallina: la battaglia in corso non vinta torna «da fare» e le sue luci obiettivo si spengono",
		avviata == pr2 and mo_r.attiva == 0 and int(mo_r.stato[pr2]) != 1
		and (obiettivi[pr2] as Array).all(func(x): return int(l4.get(str(x), -1)) == 0))
	_prova("R10H2 fine pallina: si sceglie di nuovo e c'è UNA sola battaglia pronta",
		mo_r.pronta in [1, 2, 3] and int(mo_r.stato[mo_r.pronta]) == 2
		and (mo_r.stato.values() as Array).count(2) == 1)
	# ---- le battaglie «maggiori»: dopo 2 vinte parte da sola la wizard col multiball letto
	mo_r.vinte = 1
	mo_r.stato[pr] = 1
	mo_r.stato[pr2] = 2
	mo_r.pronta = pr2
	var palline := rg.tavolo.palline_totali()
	rg.t = 30.0
	rg._evento_tavolo("buca", "buca_lock", Vector2.ZERO)
	rg.t = 31.6
	mo_r.tick(rg.t)
	_vinci_battaglia_gioco(rg, pr2)
	_prova("R10H2 wizard: dopo 2 vinte parte da sola la battaglia «maggiore» col multiball letto (2 palline in più)",
		mo_r.attiva == 4 and mo_r.vinte == 2 and rg.multiball and rg.tavolo.palline_totali() == palline + 2
		and int(mo_r.stato[4]) == 2)
	for i in 6:
		rg._evento_tavolo("spinner", "sp1", Vector2.ZERO)
		rg._evento_tavolo("bersaglio", "ta", Vector2.ZERO)
	_prova("R10H2 wizard: non ha una soglia letta, quindi non si vince (resta in corso e le vinte non salgono)",
		mo_r.attiva == 4 and mo_r.vinte == 2)
	# ---- l'ULTIMA wizard azzera tutto (la routine del reset dello script)
	var palline2 := rg.tavolo.palline_totali()
	mo_r.vinte = 3
	mo_r.attiva = 0
	mo_r.scegli(rg.t)
	_prova("R10H2 wizard finale: parte da sola con le sue azioni lette (multiball 3 palline, jackpot acceso)",
		mo_r.attiva == 5 and rg.tavolo.palline_totali() == palline2 + 3 and bool(rg._jackpot_attivo))
	rg._inizio_pallina()
	_prova("R10H2 reset: finita l'ultima wizard TUTTE le battaglie e le vinte tornano a 0 (come lo script) e si riparte",
		mo_r.vinte == 0 and int(mo_r.stato[4]) == 0 and int(mo_r.stato[5]) == 0 and mo_r.pronta in [1, 2, 3]
		and int(mo_r.stato[1]) + int(mo_r.stato[2]) + int(mo_r.stato[3]) == 2
		and (mo_r.stato.values() as Array).count(2) == 1)
	# ---- il blocco del multiball continua a funzionare, e con una battaglia in corso lo stesso colpo non ne prenota un'altra
	rg.t = 60.0
	rg._evento_tavolo("buca", "buca_lock", Vector2.ZERO)
	rg.t = 61.6
	mo_r.tick(rg.t)
	var in_corso: int = mo_r.attiva
	rg.missioni.completate["banco_x"] = 1
	rg._luci_scritte["i_blocco"] = true
	rg._evento_tavolo("buca", "buca_lock", Vector2.ZERO)
	_prova("R10H2 blocco: con una battaglia in corso lo stesso colpo conta il blocco del multiball (2, soglia) e NON prenota un'altra battaglia",
		in_corso != 0 and int(rg._mb_bloccate) == 2 and not mo_r.attesa and bool(rg._mb_atteso))
	rg.queue_free()
	# ---- la battaglia A LUCI: ogni pezzo spegne LA SUA luce (partita dedicata: la scelta a caso non è prevedibile)
	var rg2 := _gioco_battaglie(_dati_battaglie_gioco())
	var mo2: ModalitaBattaglie = rg2.modalita
	mo2.scegli(rg2.t)
	mo2.stato[2] = 2
	mo2.pronta = 2
	rg2.t = 10.0
	rg2._evento_tavolo("buca", "buca_lock", Vector2.ZERO)
	rg2.t = 11.6
	mo2.tick(rg2.t)
	var punti_l := rg2.punti
	rg2._evento_tavolo("bersaglio", "ta", Vector2.ZERO)
	var ll := rg2.stato_luci()
	_prova("R10H2 tipo luci: il colpo su un pezzo spegne LA SUA luce (ta → luce21 spenta, luce22 ancora accesa) e dà i punti del caso",
		mo2.attiva == 2 and int(ll.get("luce21", -1)) == 0 and int(ll.get("luce22", -1)) == 2
		and rg2.punti - punti_l == 50000 + 500)
	rg2._evento_tavolo("bersaglio", "tb", Vector2.ZERO)
	_prova("R10H2 tipo luci: con tutte le luci obiettivo spente la battaglia è vinta (stato 1, vinte 1)",
		mo2.vinte == 1 and int(mo2.stato[2]) == 1 and mo2.attiva == 0)
	rg2.queue_free()

# ============================================================ R10I (07/12/2026) LE MUSICHE E LE SEQUENZE DELLE BATTAGLIE
## I dati delle musiche delle battaglie così come li scrive il lettore (`editor/suoni_script_vpx.gd`): DUE insiemi, uno per
## le battaglie normali (un brano diverso per ognuna) e uno per le «maggiori» (scelto a caso fra due). La battaglia 3 ha DUE
## insiemi diversi: per quella non si sceglie niente e lo si dichiara (non si indovina).
func _dati_musiche_battaglie() -> Dictionary:
	var brani: Array = []
	for f in ["mu_main.ogg", "mu_end.ogg", "mu_b1.ogg", "mu_b2.ogg", "mu_b3.ogg", "mu_w1.ogg", "mu_w2.ogg", "mu_x.ogg"]:
		brani.append({"file": f, "gain": 0.8, "da": "changesong", "momento": "partita" if f == "mu_main.ogg"
			else ("fine" if f == "mu_end.ogg" else "modalita"), "caso": f != "mu_main.ogg" and f != "mu_end.ogg"})
	return {"brani": brani, "volume": 1.0, "modalita": {"selettore": "Battle(CurrentPlayer, 0)", "non_agganciate": [],
		"scelte": [
			{"numeri": [1], "brani": ["mu_b1.ogg"], "caso": false, "da": "playbattlesong", "selettore": "Battle(CurrentPlayer, 0)"},
			{"numeri": [2], "brani": ["mu_b2.ogg"], "caso": false, "da": "playbattlesong", "selettore": "Battle(CurrentPlayer, 0)"},
			{"numeri": [3], "brani": ["mu_b3.ogg"], "caso": true, "da": "playbattlesong", "selettore": "Battle(CurrentPlayer, 0)"},
			{"numeri": [3], "brani": ["mu_x.ogg"], "caso": true, "da": "altrosong", "selettore": "Battle(CurrentPlayer, 0)"},
			{"numeri": [4, 5], "brani": ["mu_w1.ogg", "mu_w2.ogg"], "caso": true, "da": "playmultiballsong",
				"selettore": "Battle(CurrentPlayer, 0)"}]}}

## Un tavolo di prova con la modalità delle battaglie (R10H2) E le musiche delle battaglie (R10I) e la sequenza della
## battaglia 1 all'avvio, agganciata all'evento «battaglia:1» (come la scrive il lettore delle sequenze).
func _gioco_battaglie_musiche(mo: Dictionary, mus: Dictionary) -> RegoleBase:
	var rg := _gioco_battaglie(mo)
	rg.tavolo.d["musiche"] = mus
	return rg

## R10I: le musiche e le sequenze delle battaglie, lette dai dati e portate fino al motore delle sequenze.
func _test_modalita_musiche() -> void:
	var mus := _dati_musiche_battaglie()
	var desc := {"musiche": mus}
	# ---- 1) un brano per battaglia: la battaglia 1 ha un brano solo, la 2 un altro
	var b1 := MusichePezzi.scegli_battaglia(desc, 1)
	var b2 := MusichePezzi.scegli_battaglia(desc, 2)
	_prova("R10I musiche: ogni battaglia ha il SUO brano (1 → mu_b1.ogg, 2 → mu_b2.ogg) col guadagno del tavolo",
		str(b1.get("file", "")) == "mu_b1.ogg" and str(b2.get("file", "")) == "mu_b2.ogg"
		and is_equal_approx(float(b1.get("gain", 0.0)), 0.8) and str(b1.get("momento", "")) == "modalita")
	# ---- 2) l'insieme scelto A CASO: la 4 e la 5 hanno DUE brani, e in 60 scelte devono uscire entrambi
	var visti := {}
	for i in 60:
		var v := MusichePezzi.scegli_battaglia(desc, int(4 + i % 2))
		visti[str(v.get("file", ""))] = true
	_prova("R10I musiche: per le battaglie «maggiori» il brano si scegle A CASO fra i due dell'insieme (in 60 scelte escono entrambi)",
		visti.has("mu_w1.ogg") and visti.has("mu_w2.ogg") and visti.size() == 2)
	var int4 := MusichePezzi.scegli_battaglia(desc, 4, "mu_w1.ogg")
	_prova("R10I musiche: il brano appena suonato non si ripete se l'insieme ne ha un altro (%s)" % str(int4.get("file", "")),
		str(int4.get("file", "")) == "mu_w2.ogg")
	# ---- 2b) DUE insiemi per la stessa battaglia: nessuna scelta e una riga dichiarata
	_prova("R10I musiche: con DUE insiemi per la battaglia 3 non si sceglie niente (non si indovina)",
		MusichePezzi.scegli_battaglia(desc, 3).is_empty() and MusichePezzi.scelte_battaglia(desc, 3).size() == 2)
	var dich := MusichePezzi.dichiarazioni_battaglie(desc)
	_prova("R10I musiche: la battaglia con due insiemi è DICHIARATA in una riga «MODALITA musica non agganciata …»",
		dich.size() == 1 and str(dich[0]).begins_with("MODALITA musica non agganciata") and str(dich[0]).contains("battaglia 3"))
	_prova("R10I musiche: una battaglia senza musica letta non ha nessun brano e nessuna etichetta per l'editor",
		MusichePezzi.scegli_battaglia(desc, 9).is_empty() and MusichePezzi.etichetta_battaglia(desc, 9) == "")
	_prova("R10I musiche: l'etichetta dell'editor dice «uno a caso» quando l'insieme ne ha più di uno",
		MusichePezzi.etichetta_battaglia(desc, 1) == "mu_b1" and MusichePezzi.etichetta_battaglia(desc, 4) == "mu_w1, mu_w2 (uno a caso)")
	_prova("R10I musiche: il riassunto del tavolo conta gli insiemi e i brani (5 insiemi, 6 brani di modalità)",
		MusichePezzi.insiemi_battaglie(desc) == 5 and MusichePezzi.riassunto_battaglie(desc).contains("5 insiemi (6 brani)"))
	# ---- 3) IL GIOCO: brano all'avvio, ritorno al brano «partita» alla vittoria (con quello che annuncia la modalità)
	var rg := _gioco_battaglie_musiche(_dati_battaglie_gioco(), mus)
	var mo: ModalitaBattaglie = rg.modalita
	var eventi: Array = []
	rg.effetto.connect(func(nome, _p): eventi.append(str(nome)))
	mo.scegli(rg.t)
	mo.stato[1] = 2
	mo.pronta = 1                                   # la battaglia 1 è quella pronta: la sua musica è mu_b1.ogg
	rg.t = 10.0
	rg._evento_tavolo("buca", "buca_lock", Vector2.ZERO)
	rg.t = 11.6
	mo.tick(rg.t)
	_prova("R10I gioco: all'avvio della battaglia il gioco annuncia «battaglia_inizio» e la modalità in corso è la 1",
		eventi.has("battaglia_inizio") and mo.attiva == 1)
	var scelto := MusichePezzi.scegli_battaglia(rg.tavolo.d, int(mo.attiva))
	_prova("R10I gioco: la battaglia in corso ha il SUO brano da far partire (%s)" % str(scelto.get("file", "")),
		str(scelto.get("file", "")) == "mu_b1.ogg")
	# la vittoria: il gioco emette «battaglia_vinta» PRIMA di «battaglia_fine» (è l'ordine che fa tornare la musica)
	eventi.clear()
	_vinci_battaglia_gioco(rg, 1)
	var i_vinta := eventi.find("battaglia_vinta")
	var i_fine := eventi.find("battaglia_fine")
	_prova("R10I gioco: alla vittoria il gioco annuncia «battaglia_vinta» e poi «battaglia_fine» (musica della partita)",
		mo.vinte == 1 and i_vinta >= 0 and i_fine > i_vinta)
	_prova("R10I gioco: vinta la battaglia non c'è più una battaglia in corso, quindi la musica torna al brano «partita»",
		mo.attiva == 0 and not MusichePezzi.per_momento({"musiche": mus}, "partita").is_empty())
	# a fine pallina con una battaglia in corso NON vinta, il gioco annuncia lo stesso «battaglia_fine»
	rg.t = 20.0
	mo.stato[2] = 2
	mo.pronta = 2
	rg._evento_tavolo("buca", "buca_lock", Vector2.ZERO)
	rg.t = 21.6
	mo.tick(rg.t)
	var in_corso: int = mo.attiva
	eventi.clear()
	rg._inizio_pallina()
	_prova("R10I gioco: a fine pallina la battaglia in corso (la %d) finisce e il gioco annuncia «battaglia_fine»" % in_corso,
		in_corso == 2 and mo.attiva == 0 and eventi.has("battaglia_fine") and not eventi.has("battaglia_vinta"))
	# ---- 4) LA SEQUENZA DELL'AVVIO: la battaglia 1 ha la sua sequenza, agganciata all'evento «battaglia:1»
	var seq := SequenzeLuci.new()
	seq.prepara([{"nome": "SeqProva", "collection": "aLights", "intervallo": 25, "griglia": [10, 10],
		"centro_griglia": [5, 5], "luci": [{"id": "luce20", "cella": [2, 2]}], "chiamate": [
			{"sub": "startbattle", "anim": 3, "nome": "SeqRandom", "coda": 10, "ripeti": 0, "pausa": 1000,
				"intervallo": 0, "momento": "effetto", "eventi": ["battaglia:1"]}]}])
	var el := EffettiLuci.new()
	add_child(el)
	el.prepara({"sequenze_luci": [{"nome": "SeqProva", "chiamate": [
		{"sub": "startbattle", "anim": 3, "nome": "SeqRandom", "eventi": ["battaglia:1"]}]}]}, seq)
	el.collega(rg.tavolo, rg)
	# la battaglia 1 è pronta: la facciamo partire e la sequenza deve partire con lei (una chiamata)
	rg.t = 40.0
	mo.stato[1] = 2
	mo.pronta = 1
	rg._evento_tavolo("buca", "buca_lock", Vector2.ZERO)
	rg.t = 41.6
	mo.tick(rg.t)
	_prova("R10I sequenze: all'avvio della battaglia 1 parte la SUA sequenza con i parametri letti (attiva=%d partiti=%s in_corso=%d)" % [
		mo.attiva, str(el.partiti), seq.in_corso()],
		mo.attiva == 1 and int(el.partiti.get("battaglia:1", 0)) == 1 and not (seq.rapporto_effetti() as Array).is_empty())
	_prova("R10I sequenze: la riga di prova dice l'evento della battaglia e i passi fatti (%s)" % [
		str(seq.riga_rapporto((seq.rapporto() as Array)[0]) if not (seq.rapporto() as Array).is_empty() else "-")],
		not (seq.rapporto_effetti() as Array).is_empty()
		and str((seq.rapporto_effetti() as Array)[0].get("evento", "")) == "battaglia:1")
	# una battaglia che non ha quella sequenza (la 2) non la fa partire (prima si chiude la partita della 1: fine pallina)
	seq.avanza(2000.0)
	var prima := int(el.partiti.get("battaglia:1", 0))
	rg._inizio_pallina()
	rg.t = 60.0
	mo.scegli(rg.t)
	mo.stato[2] = 2
	mo.pronta = 2
	rg._evento_tavolo("buca", "buca_lock", Vector2.ZERO)
	rg.t = 61.6
	mo.tick(rg.t)
	_prova("R10I sequenze: la battaglia 2 (che nello script non ha sequenze) non fa partire quella della battaglia 1 (attiva=%d partiti=%s prima=%d)" % [
		mo.attiva, str(el.partiti), prima],
		mo.attiva == 2 and int(el.partiti.get("battaglia:1", 0)) == prima)
	el.queue_free()
	seq.free()
	rg.queue_free()

## R11A (08/12/2026): TIMER E BUCHE COMANDATI DALLO SCRIPT, con uno script finto scritto qui (si legge soltanto, non si
## esegue). Cosa si controlla:
##  - il timer che ruota il disco è SPENTO all'avvio perché il CODICE DI CARICAMENTO lo spegne (il pack lo dava acceso) e
##    lo accende il colpo di un bersaglio (Sub chiamata da due `_Hit`), lo spegne il colpo di un sensore;
##  - l'immagine che ruota in quel timer gira SOLO col timer acceso (campo «gira_con») e la luce scritta nel corpo
##    (`LuceLo.State = 1`) lo segue (campo «luce_timer»);
##  - la buca del disco è SPENTA all'avvio (campo «enabled» del pack) e si abilita quando i DUE bersagli della condizione
##    (`If VarA + VarB = 2 Then`) sono stati colpiti;
##  - la buca che distrugge la pallina e la fa riapparire altrove porta con sé il tempo del timer (4000 ms) e le palline
##    in più chieste dal corpo (`AddMultiball 1`).
func _prove_timer_script() -> void:
	var base := ProjectSettings.globalize_path("user://prova_timer_script")
	DirAccess.make_dir_recursive_absolute(base.path_join("parts"))
	var scrivi := func(rel: String, testo: String):
		var f := FileAccess.open(base.path_join(rel), FileAccess.WRITE)
		if f == null:
			return
		f.store_string(testo)
		f.close()
	scrivi.call("parts/targa.json", JSON.stringify({"$type": "hittarget"}))
	scrivi.call("parts/targb.json", JSON.stringify({"$type": "hittarget"}))
	scrivi.call("parts/fermo.json", JSON.stringify({"$type": "trigger"}))
	scrivi.call("parts/rotella.json", JSON.stringify({"$type": "timer", "timer_interval": 3, "timer_enabled": true}))
	scrivi.call("parts/attesa.json", JSON.stringify({"$type": "timer", "timer_interval": 4000, "timer_enabled": false}))
	scrivi.call("parts/bucadis.json", JSON.stringify({"$type": "kicker", "enabled": false}))
	scrivi.call("parts/bucauscita.json", JSON.stringify({"$type": "kicker", "enabled": true}))
	scrivi.call("parts/lucelo.json", JSON.stringify({"$type": "light", "state": 0}))
	scrivi.call("parts/disco.json", JSON.stringify({"$type": "flasher"}))
	var testo := "\n".join(PackedStringArray([
		"' script finto per la prova R11A: non si copia, si legge soltanto",
		"rotella.enabled = 0",
		"Sub targa_Hit",
		"\tVarA = 1 : Controlla",
		"End Sub",
		"Sub targb_Hit",
		"\tVarB = 1 : Controlla",
		"End Sub",
		"Sub fermo_Hit",
		"\trotella.enabled = 0",
		"\tbucadis.Enabled = 0",
		"End Sub",
		"Sub Controlla",
		"\tIf VarA + VarB = 2 Then",
		"\t\tbucadis.Enabled = 1",
		"\tEnd If",
		"\trotella.enabled = 1",
		"End Sub",
		"Sub rotella_Timer",
		"\tDisco.RotZ = Disco.RotZ + 1",
		"\tLuceLo.State = 1",
		"End Sub",
		"Sub bucadis_Hit",
		"\tbucadis.destroyball : attesa.enabled = 1",
		"End Sub",
		"Sub attesa_Timer",
		"\tbucauscita.createball : bucauscita.kick 180, 5",
		"\tAddMultiball 1",
		"End Sub",
		""]))
	scrivi.call("script.vbs", testo)
	var desc := {"vpx_pack": base,
		"bersagli": [{"id": "targa", "vpx": "targa"}, {"id": "targb", "vpx": "targb"}],
		"sensori": [{"id": "fermo", "vpx": "fermo"}],
		"buche": [{"id": "bucadis", "vpx": "bucadis"}, {"id": "bucauscita", "vpx": "bucauscita"}],
		"inserti": [{"id": "lucelo", "vpx": "lucelo"}],
		"decorazioni": [{"id": "vpx_disco", "vpx_script": "disco", "sempre": "gira", "gira_vel": 1.0,
			"immagine": {"nome": "x"}}]}
	var letto := TimerScriptVPX.analizza(desc)
	var rot: Dictionary = letto["timer"].get("rotella", {})
	_prova("R11A timer: spento all'avvio dal codice di caricamento, non dal pack (iniziale=%s)" % str(rot.get("iniziale", "?")) ,
		not rot.is_empty() and not bool(rot.get("iniziale", true)))
	var acc: Array = rot.get("accende", [])
	_prova("R11A timer: acceso dai due colpi (Sub «Controlla» chiamata da targa_Hit e targb_Hit): %s" % str(acc),
		acc.size() == 2 and str(acc[0].get("evento", "")) == "bersaglio" and str(acc[1].get("evento", "")) == "bersaglio")
	var spe: Array = rot.get("spegne", [])
	_prova("R11A timer: spento dal colpo del sensore: %s" % str(spe),
		spe.size() == 1 and str(spe[0].get("id", "")) == "fermo" and str(spe[0].get("evento", "")) == "sensore")
	_prova("R11A timer: nel corpo gira «disco» e si accende «lucelo» (gira=%s luci=%s)" % [str(rot.get("gira", [])), str(rot.get("luci", []))],
		rot.get("gira", []) == ["disco"] and rot.get("luci", []) == ["lucelo"])
	var bd := {}
	for b in (letto["buche"] as Array):
		if str(b.get("vpx", "")) == "bucadis":
			bd = b
	_prova("R11A buca: spenta all'avvio (enabled del pack) e abilitata dalla condizione di 2 bersagli (%s)" % str(bd.get("accende_da", "")),
		not bd.is_empty() and not bool(bd.get("iniziale", true)) and (bd.get("accende", []) as Array).size() == 2
		and "= 2" in str(bd.get("accende_da", "")))
	TimerScriptVPX.aggancia(desc, letto, false)
	_prova("R11A aggancio: l'immagine che gira col timer ha «gira_con» e non più «sempre» (%s)" % str(desc["decorazioni"][0].get("gira_con", "")),
		str(desc["decorazioni"][0].get("gira_con", "")) == "rotella" and not desc["decorazioni"][0].has("sempre"))
	_prova("R11A aggancio: la luce scritta nel corpo del timer lo segue («luce_timer»=%s)" % str(desc["inserti"][0].get("luce_timer", "")),
		str(desc["inserti"][0].get("luce_timer", "")) == "rotella")
	_prova("R11A aggancio: la buca comandata dallo script è nel tavolo (%s)" % str(desc.get("buche_abilitate", [])),
		desc.get("buche_abilitate") is Array and (desc["buche_abilitate"] as Array).size() == 1
		and str((desc["buche_abilitate"] as Array)[0].get("vpx", "")) == "bucadis")
	var rit := ScriptVPX.ritorni(testo, {"attesa": 4000})
	var rb: Dictionary = rit.get("bucadis", {})
	_prova("R11A ritorno: la pallina riappare in «%s» dopo %d ms con %d pallina in più" % [str(rb.get("a", "")), int(rb.get("tempo_ms", 0)), int(rb.get("multiball", 0))],
		str(rb.get("a", "")) == "bucauscita" and int(rb.get("tempo_ms", 0)) == 4000 and int(rb.get("multiball", 0)) == 1)
	DirAccess.remove_absolute(base.path_join("script.vbs"))

## R11C (09/12/2026): MECCANISMO A DUE STATI comandato dallo script (la rampa che si alza e si abbassa) e buca che
## trattiene la pallina per il tempo del suo timer. Script finto scritto qui (si legge soltanto, non si esegue):
##  - `AlzaRampa` / `AbbassaRampa` scrivono `RampaP.Collidable = 1/0` → un meccanismo solo, con due lati;
##  - `AbbassaRampa` la chiama «Controlla» dentro `If VarA + VarB + VarC = 3` → gli eventi del lato «giù» valgono TUTTI
##    INSIEME (i tre bersagli), e la condizione si legge;
##  - `AlzaRampa` la chiamano il timer della buca (`bucacroco_Timer`, dopo 5000 ms), il drain e la Sub che crea la pallina;
##  - la buca `bucacroco` trattiene la pallina 5000 ms, la ricalcia a 170° con forza 10 e chiede 1 pallina in più;
##  - una porta che lo script apre e chiude con due sensori HA GIÀ la sua regola (G6-F): il meccanismo non la comanda.
## In gioco: rampa su all'avvio (anche se il pack la dà spenta), giù col terzo bersaglio, su dopo il tempo della buca, al
## drain e a inizio pallina.
func _prove_meccanismo_script() -> void:
	var base := ProjectSettings.globalize_path("user://prova_meccanismo_script")
	DirAccess.make_dir_recursive_absolute(base.path_join("parts"))
	var scrivi := func(rel: String, testo: String):
		var f := FileAccess.open(base.path_join(rel), FileAccess.WRITE)
		if f == null:
			return
		f.store_string(testo)
		f.close()
	# il pack: la rampa parte SPENTA nel pack (il codice di caricamento la riaccende: stato «su»)
	scrivi.call("parts/rampap.json", JSON.stringify({"$type": "ramp", "collidable": false}))
	scrivi.call("parts/portap.json", JSON.stringify({"$type": "surface", "collidable": true}))
	scrivi.call("parts/bucacroco.json", JSON.stringify({"$type": "kicker", "enabled": true}))
	scrivi.call("parts/attesa.json", JSON.stringify({"$type": "timer", "timer_interval": 5000, "timer_enabled": false}))
	scrivi.call("parts/sensapre.json", JSON.stringify({"$type": "trigger"}))
	scrivi.call("parts/senschiu.json", JSON.stringify({"$type": "trigger"}))
	for n in ["targa", "targb", "targc"]:
		scrivi.call("parts/%s.json" % n, JSON.stringify({"$type": "hittarget"}))
	scrivi.call("parts/drenaggio.json", JSON.stringify({"$type": "kicker"}))
	scrivi.call("parts/lancio.json", JSON.stringify({"$type": "kicker"}))
	var testo := "\n".join(PackedStringArray([
		"' script finto per la prova R11C: non si copia, si legge soltanto",
		"rampap.Collidable = 1",
		"Sub AlzaRampa",
		"\tRampaP.Collidable = 1",
		"End Sub",
		"Sub AbbassaRampa",
		"\tRampaP.Collidable = 0",
		"End Sub",
		"Sub Controlla",
		"\tIf VarA + VarB + VarC = 3 Then",
		"\t\tAbbassaRampa",
		"\tEnd If",
		"End Sub",
		"Sub targa_Hit",
		"\tVarA = 1 : Controlla",
		"End Sub",
		"Sub targb_Hit",
		"\tVarB = 1 : Controlla",
		"End Sub",
		"Sub targc_Hit",
		"\tVarC = 1 : Controlla",
		"End Sub",
		"Sub bucacroco_Hit",
		"\tattesa.enabled = 1",
		"End Sub",
		"Sub attesa_Timer",
		"\tattesa.enabled = 0",
		"\tbucacroco.kick 170, 10",
		"\tAddMultiball 1",
		"\tAlzaRampa",
		"End Sub",
		"Sub drenaggio_Hit",
		"\tAlzaRampa",
		"End Sub",
		"Sub NuovaPallina",
		"\tlancio.createball : lancio.kick 90, 4",
		"\tAlzaRampa",
		"End Sub",
		"Sub sensapre_Hit",
		"\tPortaP.Collidable = 0",
		"End Sub",
		"Sub senschiu_Hit",
		"\tPortaP.Collidable = 1",
		"End Sub",
		""]))
	scrivi.call("script.vbs", testo)
	var desc := {"vpx_pack": base,
		"rampe": [{"id": "rampap", "vpx": "rampap", "solida": true, "solido_iniziale": true}],
		"muri": [{"id": "portap", "vpx": "portap", "solido_iniziale": true}],
		"porte": [{"id": "portap", "vpx": "portap", "apre_con": "colpo", "chiude_con": ["senschiu"]}],
		"bersagli": [{"id": "targa", "vpx": "targa", "abbattibile": false},
			{"id": "targb", "vpx": "targb", "abbattibile": false}, {"id": "targc", "vpx": "targc", "abbattibile": false}],
		"buche": [{"id": "bucacroco", "vpx": "bucacroco", "tipo": "tiene", "tempo": 1.0},
			{"id": "drenaggio", "vpx": "drenaggio", "tipo": "scarico", "tempo": 1.0},
			{"id": "lancio", "vpx": "lancio", "tipo": "tiene", "tempo": 1.0}],
		"sensori": [{"id": "sensapre", "vpx": "sensapre"}, {"id": "senschiu", "vpx": "senschiu"}]}
	var letto := TimerScriptVPX.analizza(desc)
	var mecc: Array = letto.get("meccanismi", [])
	var voce := {}
	for v in mecc:
		if str(v.get("nome", "")) == "rampap":
			voce = v
	_prova("R11C meccanismo: due Sub che scrivono la collisione dello stesso pezzo danno UN meccanismo (trovati %d: %s)" % [
		mecc.size(), str(mecc.map(func(x): return str(x.get("nome", ""))))],
		mecc.size() == 1 and not voce.is_empty())
	var giu: Dictionary = (voce.get("stati", {}) as Dictionary).get("giu", {})
	var su: Dictionary = (voce.get("stati", {}) as Dictionary).get("su", {})
	_prova("R11C meccanismo: all'inizio SU (il codice di caricamento riaccende la rampa che il pack dà spenta): %s" % str(voce.get("iniziale", "?")),
		str(voce.get("iniziale", "")) == "su")
	var ev_giu: Array = giu.get("eventi", [])
	_prova("R11C meccanismo: giù con i TRE bersagli tutti insieme (%s; condizione «%s»)" % [str(ev_giu.map(func(e): return str(e.get("id", "")))), str(giu.get("cond", ""))],
		bool(giu.get("tutte", false)) and ev_giu.size() == 3 and str(giu.get("cond", "")).contains("= 3"))
	var ev_su: Array = su.get("eventi", [])
	var dopo_buca := 0
	var inizio := false
	var drain := false
	for e in ev_su:
		if str(e.get("id", "")) == "bucacroco":
			dopo_buca = int(e.get("dopo_ms", 0))
		if e.has("inizio_pallina"):
			inizio = true
		if str(e.get("id", "")) == "drenaggio":
			drain = true
	_prova("R11C meccanismo: su a inizio pallina (%s), al drain (%s) e dopo il timer della buca (%d ms)" % [str(inizio), str(drain), dopo_buca],
		inizio and drain and dopo_buca == 5000)
	_prova("R11C doppio comando: la porta che ha già la sua regola (G6-F) NON diventa un meccanismo",
		not mecc.any(func(x): return str(x.get("nome", "")) == "portap"))
	var regi := ""
	for r in (letto.get("non_agganciate", []) as Array):
		if str(r).contains("portap"):
			regi = str(r)
	_prova("R11C doppio comando: e lo dice in una riga (%s)" % regi, regi.contains("ha già la sua regola"))
	var att: Array = letto.get("attese", [])
	var ba := {}
	for a in att:
		if str(a.get("vpx", "")) == "bucacroco":
			ba = a
	_prova("R11C buca: trattiene la pallina %d ms e ricalcia a %.0f° con forza %.0f, %d pallina in più" % [
		int(ba.get("tempo_ms", 0)), float(ba.get("angolo", -1)), float(ba.get("forza", -1)), int(ba.get("multiball", 0))],
		att.size() == 1 and int(ba.get("tempo_ms", 0)) == 5000 and absf(float(ba.get("angolo", 0)) - 170.0) < 0.1
		and float(ba.get("forza", 0)) == 10.0 and int(ba.get("multiball", 0)) == 1)
	TimerScriptVPX.aggancia(desc, letto, false)
	var buca_agganciata := {}
	for b in (desc.get("buche", []) as Array):
		if str(b.get("id", "")) == "bucacroco":
			buca_agganciata = b
	_prova("R11C aggancio: la buca ha tempo %.1f s, %d pallina in più e il calcio dello script (%s)" % [
		float(buca_agganciata.get("tempo", 0)), int(buca_agganciata.get("multiball_al_ritorno", 0)), str(buca_agganciata.get("calcio_script", []))],
		absf(float(buca_agganciata.get("tempo", 0)) - 5.0) < 0.001 and int(buca_agganciata.get("multiball_al_ritorno", 0)) == 1
		and buca_agganciata.get("calcio_script") is Array and (buca_agganciata["calcio_script"] as Array).size() == 3)
	# ---------------- in gioco: lo stato del meccanismo comanda la collisione del pezzo (motore dell'editor, senza fisica)
	var d: Dictionary = load("res://tests/test_motore.gd").descrizione()
	d["rampe"] = [{"id": "rampap", "punti": PackedVector3Array([Vector3(100, 400, 0), Vector3(100, 200, 30)]),
		"solida": true, "solido_iniziale": false}]
	d["buche"] = [{"id": "bucacroco", "pos": Vector2(278, 238), "raggio": 21.6, "tipo": "tiene", "tempo": 5.0,
		"uscita_dir": Vector2(0, 1), "uscita_vel": 570.0, "uscita": Vector2(278, 238)}]
	d["meccanismi_script"] = desc.get("meccanismi_script", [])
	var rt: RegoleBase = load(FileTavolo.REGOLE_BASE).new()
	rt.salva_record = false
	rt.stato = RegoleBase.GIOCO
	var tav := TavoloFisico.new(d)
	add_child(tav)                      # nell'albero: `_ready` registra i pezzi comandabili (solidi)
	rt.tavolo = tav
	add_child(rt)
	rt.t = 0.0
	rt._prepara_timer_script()
	_prova("R11C gioco: la rampa è SU all'avvio (il meccanismo la riaccende: %s)" % str(rt.tavolo.solido_acceso("rampap")),
		rt.tavolo.solido_acceso("rampap"))
	for n in ["targa", "targb"]:
		rt._evento_tavolo("bersaglio", n, Vector2.ZERO)
	_prova("R11C gioco: con due bersagli la rampa resta SU (%s)" % str(rt.tavolo.solido_acceso("rampap")),
		rt.tavolo.solido_acceso("rampap"))
	rt._evento_tavolo("bersaglio", "targc", Vector2.ZERO)
	_prova("R11C gioco: col terzo bersaglio la rampa va GIÙ (collisione spenta: %s)" % str(not rt.tavolo.solido_acceso("rampap")),
		not rt.tavolo.solido_acceso("rampap"))
	rt._evento_tavolo("buca", "bucacroco", Vector2.ZERO)
	_prova("R11C gioco: la pallina nella buca NON rialza subito la rampa (%s)" % str(rt.tavolo.solido_acceso("rampap")),
		not rt.tavolo.solido_acceso("rampap"))
	rt.t = 5.05
	rt._mecc_passo()
	_prova("R11C gioco: dopo 5000 ms la rampa torna SU (%s)" % str(rt.tavolo.solido_acceso("rampap")),
		rt.tavolo.solido_acceso("rampap"))
	# di nuovo giù e poi il drain
	for n in ["targa", "targb", "targc"]:
		rt._evento_tavolo("bersaglio", n, Vector2.ZERO)
	var giu_drain := not rt.tavolo.solido_acceso("rampap")
	rt._evento_tavolo("buca", "drenaggio", Vector2.ZERO)
	_prova("R11C gioco: al drain la rampa torna SU (era giù: %s)" % str(giu_drain),
		giu_drain and rt.tavolo.solido_acceso("rampap"))
	for n in ["targa", "targb", "targc"]:
		rt._evento_tavolo("bersaglio", n, Vector2.ZERO)
	var giu_pallina := not rt.tavolo.solido_acceso("rampap")
	rt._inizio_pallina()
	_prova("R11C gioco: a inizio pallina la rampa torna SU (era giù: %s)" % str(giu_pallina),
		giu_pallina and rt.tavolo.solido_acceso("rampap"))
	rt.queue_free()
	tav.queue_free()
	DirAccess.remove_absolute(base.path_join("script.vbs"))
