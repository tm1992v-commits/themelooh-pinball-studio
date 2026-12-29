# SPDX-License-Identifier: GPL-3.0-or-later
## Collaudo CP7: ogni voce di menu, scorciatoia, finestra, spunta, coppia contraria e resistenza della PRO.
extends Node

const AmbScr := preload("res://addons/themelooh_pinball_studio/editor_pro/ambiente_pro.gd")
const TOL := 0.001

var amb = null
var superati := 0
var falliti := 0
var note := 0


func _ready() -> void:
	amb = AmbScr.new()
	add_child(amb)
	amb.size = Vector2(1280, 720)
	await _attendi(3)
	amb.ponte.a_vuoto = true
	await _corpo()
	print("==== COLLAUDO MENU: %d SUPERATI, %d FALLITI, %d NOTE ====" % [superati, falliti, note])
	get_tree().quit(0)


func _corpo() -> void:
	await _prova_voci()
	_prova_tasti()
	await _prova_finestre()
	await _prova_spunte()
	await _prova_contrari()
	await _prova_resistenza()
	await _chiudi_finestre()


# ------------------------------------------------------------------ utilita'
func _attendi(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame


func _riga(tipo: String, campo: String, op: String, esito: String, atteso: String, ottenuto: String) -> void:
	match esito:
		"SUPERATO":
			superati += 1
		"FALLITO":
			falliti += 1
		"NOTA":
			note += 1
	print("RIGA|M|", tipo, "|", campo, ".", op, "|", esito, "|", atteso, "|", ottenuto.replace("\n", " ").substr(0, 120))


func _finestre_visibili(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is Window and (c as Window).visible:
			out.append(c)
		out.append_array(_finestre_visibili(c))
	return out


func _chiudi_finestre() -> void:
	if amb.gestori != null and is_instance_valid(amb.gestori):
		amb.gestori.chiudi()
	for w in _finestre_visibili(amb):
		if amb.gestori != null and is_instance_valid(amb.gestori) and is_same(w, amb.gestori):
			continue
		(w as Window).hide()
		w.queue_free()
	await _attendi(1)


func _diff(a, b, tol: float) -> String:
	if a == null and b == null:
		return ""
	if a == null or b == null:
		return "%s != %s" % [str(a), str(b)]
	if a is Dictionary and b is Dictionary:
		for k in a:
			if not b.has(k):
				return "%s mancante in B" % str(k)
			var d := _diff(a[k], b[k], tol)
			if d != "":
				return "%s.%s" % [str(k), d]
		for k in b:
			if not a.has(k):
				return "%s in piu' in B" % str(k)
		return ""
	if a is Array and b is Array:
		if a.size() != b.size():
			return "lunghezza %d != %d" % [a.size(), b.size()]
		for i in a.size():
			var d2 := _diff(a[i], b[i], tol)
			if d2 != "":
				return "[%d].%s" % [i, d2]
		return ""
	if a is bool or b is bool:
		return "" if a == b else "%s != %s" % [str(a), str(b)]
	if (a is int or a is float) and (b is int or b is float):
		if absf(float(a) - float(b)) <= tol:
			return ""
		return "%s != %s" % [str(a), str(b)]
	if a is Vector2 and b is Vector2:
		if (a as Vector2).distance_to(b as Vector2) <= tol:
			return ""
		return "%s != %s" % [str(a), str(b)]
	if a == b:
		return ""
	return "%s != %s" % [str(a), str(b)]


func _snap_doc(sel := true) -> Dictionary:
	var d := {
		"tavola": amb.documento.tavola.duplicate(true),
		"pezzi": amb.documento.pezzi.duplicate(true),
		"ordine": amb.documento.ordine.duplicate(),
		"materiali": amb.documento.materiali.duplicate(true),
		"ordine_materiali": amb.documento.ordine_materiali.duplicate(),
		"collezioni": amb.documento.collezioni.duplicate(true),
		"ordine_collezioni": amb.documento.ordine_collezioni.duplicate(),
		"immagini": amb.documento.immagini.duplicate(true),
		"suoni": amb.documento.suoni.duplicate(true),
		"script_vbs": amb.documento.script_vbs,
		"script_gd": amb.documento.script_gd,
		"lingua_script": amb.documento.lingua_script,
	}
	if sel:
		d["selezione"] = amb.documento.selezione.duplicate()
	return d


func _snap_foglio() -> Dictionary:
	return {
		"solido": amb.foglio.solido,
		"griglia": amb.foglio.griglia,
		"aggancia": amb.foglio.aggancia_griglia,
		"fondale": amb.foglio.fondale,
		"passo": amb.foglio.passo_griglia,
		"zoom": amb.foglio._zoom,
		"spost": amb.foglio._spost,
	}


func _pos_pezzo(nome: String) -> Vector2:
	var pz: Dictionary = amb.documento.pezzi.get(nome, {})
	var punti: Array = amb.documento._punti_pezzo(pz)
	if punti.is_empty():
		return Vector2.ZERO
	var c := Vector2.ZERO
	for pt in punti:
		c += Vector2(float(pt["x"]), float(pt["y"]))
	return c / float(punti.size())


func _norm_ang(a: float) -> float:
	return fposmod(a + 180.0, 360.0) - 180.0


func _prepara() -> Array:
	await _chiudi_finestre()
	amb.ponte.a_vuoto = true
	# Documento piccolo (modello: 16 pezzi) e non AmbScr.MODELLO (367 pezzi): le 300 voci a caso durano troppo.
	amb.documento.nuovo("res://addons/themelooh_pinball_studio/editor_pro/modello")
	var nomi: Array = []
	nomi.append(amb.documento.aggiungi("bumper", Vector2(300, 900)))
	nomi.append(amb.documento.aggiungi("bumper", Vector2(500, 900)))
	amb.documento.seleziona(nomi)
	amb.foglio.solido = true
	amb.foglio.griglia = true
	amb.foglio.aggancia_griglia = false
	amb.foglio.fondale = false
	amb.foglio.passo_griglia = 100.0
	amb._aggiorna_spunte()
	amb.appunti.clear()
	amb.ponte.chiamate.clear()
	amb._messaggio("")
	amb._dopo_carica("")
	amb.foglio.solido = true
	amb.foglio.griglia = true
	amb.foglio.aggancia_griglia = false
	amb.foglio.fondale = false
	amb.foglio.passo_griglia = 100.0
	amb._aggiorna_spunte()
	amb.appunti.clear()
	amb.ponte.chiamate.clear()
	amb.documento.seleziona(nomi)
	amb._messaggio("")
	amb.documento._passi.clear()
	amb.documento._pos = 0
	await _attendi(1)
	return nomi


func _finestra_conferma() -> ConfirmationDialog:
	for w in _finestre_visibili(amb):
		if w is ConfirmationDialog:
			return w as ConfirmationDialog
	return null


func _apri_voce(nome: String) -> ConfirmationDialog:
	amb.voce(nome)
	await _attendi(1)
	return _finestra_conferma()


func _conferma(w) -> void:
	if w != null and is_instance_valid(w):
		var d := w as ConfirmationDialog
		if d != null:
			d.get_ok_button().pressed.emit()
	await _attendi(1)


func _annulla_finestra(w) -> void:
	if w != null and is_instance_valid(w):
		var d := w as ConfirmationDialog
		if d != null:
			var b: Button = d.get_cancel_button()
			if b != null:
				b.pressed.emit()
			else:
				d.canceled.emit()
	await _attendi(1)


func _spunta_menu(testo: String) -> bool:
	for titolo in amb._menu:
		var pm: PopupMenu = amb._menu[titolo]
		for i in pm.item_count:
			if pm.get_item_text(i) == testo:
				return pm.is_item_checked(i)
	return false


# ------------------------------------------------------------------ 1. voci
func _prepara_voce(nome: String) -> Array:
	var nomi: Array = await _prepara()
	match nome:
		"Pieno":
			amb.foglio.solido = false
			amb._aggiorna_spunte()
		"Inquadra tutto":
			amb.foglio._zoom = 0.5
			amb.foglio._spost = Vector2(123.0, 456.0)
		"Incolla":
			amb.documento.seleziona(nomi)
			amb._copia()
		"Annulla":
			amb.documento.imposta([nomi[0]], "ui_locked", true)
		"Ripeti":
			amb.documento.imposta([nomi[0]], "ui_locked", true)
			amb.documento.annulla()
		"Porta davanti":
			amb.documento.seleziona([nomi[0]])
		"Porta dietro":
			amb.documento.seleziona([nomi[1]])
	amb._messaggio("")
	amb.ponte.chiamate.clear()
	await _attendi(1)
	return nomi


func _prova_voci() -> void:
	var prova_torna := [0]
	amb.torna_semplice.connect(func(): prova_torna[0] += 1)
	for nome in amb.voci_menu():
		var nomi: Array = await _prepara_voce(str(nome))
		if str(nomi[0]) == "" or str(nomi[1]) == "":
			_riga("voce", str(nome), "ESEGUI", "FALLITO", "due bumper nel tavolo", "aggiungi ha risposto vuoto")
			continue
		var doc0 := _snap_doc(true)
		var n0: int = amb.documento.pezzi.size()
		var fog0 := _snap_foglio()
		var msg0: String = amb.riga_messaggi.text
		var app0: Array = amb.appunti.duplicate(true)
		var chiam0: int = amb.ponte.chiamate.size()
		var fin0: Array = _finestre_visibili(amb)
		var torna0: int = prova_torna[0]
		amb.voce(str(nome))
		await _attendi(1)
		var effetti: Array = []
		var diff_doc := _diff(doc0, _snap_doc(true), TOL)
		if diff_doc != "":
			effetti.append("documento(" + diff_doc.substr(0, 40) + ")")
		if _diff(fog0, _snap_foglio(), TOL) != "":
			effetti.append("foglio")
		if amb.riga_messaggi.text != msg0:
			effetti.append("messaggio")
		if amb.ponte.chiamate.size() > chiam0:
			effetti.append("ponte")
		if amb.appunti != app0:
			effetti.append("appunti")
		if prova_torna[0] > torna0:
			effetti.append("segnale")
		var nuove: Array = []
		for w in _finestre_visibili(amb):
			if not fin0.has(w) and is_instance_valid(w):
				nuove.append(w)
		if not nuove.is_empty():
			effetti.append("finestra")
		var ha_conf := false
		var ha_file := false
		for w in nuove:
			if w is FileDialog:
				ha_file = true
			elif w is ConfirmationDialog:
				ha_conf = true
		var ok_spec := true
		var spec := ""
		match str(nome):
			"Nuovo", "Apri…":
				ok_spec = ha_conf and not ha_file
				spec = "finestra ConfirmationDialog (modifiche non salvate)"
			"Salva", "Salva come…":
				ok_spec = ha_file
				spec = "finestra FileDialog"
			"Torna a Semplice":
				ok_spec = prova_torna[0] > torna0
				spec = "segnale torna_semplice"
			"Annulla":
				ok_spec = diff_doc != "" and amb.riga_messaggi.text.contains("Annullato")
				spec = "documento annullato e messaggio «Annullato»"
			"Ripeti":
				ok_spec = diff_doc != "" and amb.riga_messaggi.text.contains("Ripetuto")
				spec = "documento ripetuto e messaggio «Ripetuto»"
			"Copia":
				ok_spec = amb.appunti.size() == 2 and amb.riga_messaggi.text.contains("Copiati 2")
				spec = "appunti con 2 pezzi"
			"Incolla":
				ok_spec = amb.documento.pezzi.size() == n0 + 2 and amb.riga_messaggi.text.contains("Incollati 2")
				spec = "%d pezzi nel documento (+2)" % (n0 + 2)
			"Duplica":
				ok_spec = amb.documento.pezzi.size() == n0 + 2
				spec = "%d pezzi nel documento (+2)" % (n0 + 2)
			"Cancella":
				ok_spec = amb.documento.pezzi.size() == n0 - 2 and not amb.documento.pezzi.has(str(nomi[0])) and not amb.documento.pezzi.has(str(nomi[1]))
				spec = "%d pezzi nel documento (-2)" % (n0 - 2)
			"Blocca":
				var lk := true
				for n in nomi:
					lk = lk and bool((amb.documento.pezzi.get(str(n), {}) as Dictionary).get("ui_locked", false))
				ok_spec = lk
				spec = "entrambi i bumper bloccati"
			"Seleziona tutto":
				ok_spec = amb.documento.selezione.size() == amb.documento.ordine.size()
				spec = "tutti i pezzi scelti"
			"Specchia orizzontale", "Specchia verticale":
				ok_spec = diff_doc != ""
				spec = "geometria dei pezzi cambiata"
			"Porta davanti":
				ok_spec = str(amb.documento.ordine[amb.documento.ordine.size() - 1]) == str(nomi[0])
				spec = "pezzo scelto in fondo all'ordine"
			"Porta dietro":
				ok_spec = str(amb.documento.ordine[0]) == str(nomi[1])
				spec = "pezzo scelto in testa all'ordine"
			"Importa modello 3D…":
				ok_spec = amb.riga_messaggi.text.contains("Primitiva")
				spec = "messaggio «Scegli prima una Primitiva»"
			"Trova…", "Ruota…", "Scala…", "Passo della griglia…", "Proprietà del tavolo":
				ok_spec = ha_conf and not ha_file
				spec = "finestra ConfirmationDialog"
			"Pieno":
				ok_spec = amb.foglio.solido
				spec = "foglio.solido = true"
			"Contorni":
				ok_spec = not amb.foglio.solido
				spec = "foglio.solido = false"
			"Griglia":
				ok_spec = not amb.foglio.griglia and not _spunta_menu("Griglia")
				spec = "foglio.griglia invertito e spunta coerente"
			"Aggancia alla griglia":
				ok_spec = amb.foglio.aggancia_griglia and _spunta_menu("Aggancia alla griglia")
				spec = "foglio.aggancia_griglia invertito e spunta coerente"
			"Fondale":
				ok_spec = amb.foglio.fondale and _spunta_menu("Fondale")
				spec = "foglio.fondale invertito e spunta coerente"
			"Inquadra tutto":
				ok_spec = absf(amb.foglio._zoom - 0.5) > 0.0001 and (amb.foglio._spost as Vector2).distance_to(Vector2(123.0, 456.0)) > 0.001
				spec = "vista reinquadrata"
			"Cuoci":
				ok_spec = not amb.ponte.chiamate.is_empty() and str(amb.ponte.chiamate[0][0]) == "prepara"
				spec = "ponte.prepara"
			"Gioca":
				ok_spec = not amb.ponte.chiamate.is_empty() and str(amb.ponte.chiamate[0][0]) == "gioca" and not bool(amb.ponte.chiamate[0][1])
				spec = "ponte.gioca(false)"
			"Gioca con debug":
				ok_spec = not amb.ponte.chiamate.is_empty() and str(amb.ponte.chiamate[0][0]) == "gioca" and bool(amb.ponte.chiamate[0][1])
				spec = "ponte.gioca(true)"
			"Esporta per Linux…":
				ok_spec = not amb.ponte.chiamate.is_empty() and str(amb.ponte.chiamate[0][0]) == "esporta" and str(amb.ponte.chiamate[0][1]) == "linux"
				spec = "ponte.esporta(linux)"
			"Esporta progetto Godot…":
				ok_spec = not amb.ponte.chiamate.is_empty() and str(amb.ponte.chiamate[0][0]) == "esporta" and str(amb.ponte.chiamate[0][1]) == "godot"
				spec = "ponte.esporta(godot)"
			"Suoni", "Immagini", "Materiali", "Collezioni", "Script":
				ok_spec = amb.gestori != null and is_instance_valid(amb.gestori) and amb.gestori.visible
				spec = "finestra GestoriPro visibile"
		var esito := "SUPERATO" if (not effetti.is_empty() and ok_spec) else "FALLITO"
		var atteso := spec if spec != "" else "almeno un effetto"
		var ottenuto := "effetti: " + ", ".join(effetti)
		if not ok_spec:
			ottenuto = "atteso specifico mancante; " + ottenuto
		if effetti.is_empty():
			ottenuto = "nessun effetto"
		_riga("voce", str(nome), "ESEGUI", esito, atteso, ottenuto)
	await _chiudi_finestre()


# ------------------------------------------------------------------ 2. tasti
func _prova_tasti() -> void:
	var visti := {}
	for m in AmbScr.MENU:
		var titolo := str(m[0])
		var pm: PopupMenu = amb._menu.get(titolo, null)
		var elenco: Array = m[1]
		if pm == null:
			_riga("tasto", titolo, "TASTI", "FALLITO", "PopupMenu presente", "mancante")
			continue
		var problemi: Array = []
		if pm.item_count != elenco.size():
			problemi.append("voci %d != %d" % [pm.item_count, elenco.size()])
		for i in mini(pm.item_count, elenco.size()):
			var v: Array = elenco[i]
			var nome := str(v[0])
			if pm.get_item_text(i) != nome:
				problemi.append("%d testo «%s» != «%s»" % [i, pm.get_item_text(i), nome])
			var breve := str(v[1])
			var atteso: int = amb._tasto_breve(breve) if breve != "" else 0
			var avuto := pm.get_item_accelerator(i)
			if avuto != atteso:
				problemi.append("%s tasto %d != %d" % [nome, avuto, atteso])
			if breve != "" and atteso == 0:
				problemi.append("%s scorciatoia «%s» senza tasto" % [nome, breve])
			if avuto != 0:
				if visti.has(avuto):
					problemi.append("%s tasto doppio con %s" % [nome, visti[avuto]])
				else:
					visti[avuto] = nome
		_riga("tasto", titolo, "TASTI", "SUPERATO" if problemi.is_empty() else "FALLITO",
			"testi e tasti di MENU, nessun doppione",
			"; ".join(problemi) if not problemi.is_empty() else "%d voci, %d tasti" % [elenco.size(), visti.size()])


# ------------------------------------------------------------------ 3. finestre
func _prova_finestre() -> void:
	# --- Ruota: valore normale e limiti
	for caso in [["45", 45.0], ["0", 0.0], ["360", 360.0], ["-360", -360.0]]:
		var etichetta := "Ruota.gradi=" + str(caso[0])
		var nomi: Array = await _prepara()
		var doc0 := _snap_doc(false)
		var p0 := _pos_pezzo(str(nomi[0]))
		var p1 := _pos_pezzo(str(nomi[1]))
		var ang0 := rad_to_deg((p1 - p0).angle())
		var dist0 := p0.distance_to(p1)
		var d := await _apri_voce("Ruota…")
		if d == null:
			_riga("finestra", etichetta, "APRI", "FALLITO", "finestra Ruota", "nessuna")
			continue
		var spins: Array = d.find_children("*", "SpinBox", true, false)
		if spins.size() != 1:
			_riga("finestra", etichetta, "SPIN", "FALLITO", "1 SpinBox", str(spins.size()))
			await _chiudi_finestre()
			continue
		var sp: SpinBox = spins[0]
		sp.value = float(caso[1])
		var eff: float = sp.value
		await _conferma(d)
		var q0 := _pos_pezzo(str(nomi[0]))
		var q1 := _pos_pezzo(str(nomi[1]))
		var ang1 := rad_to_deg((q1 - q0).angle())
		var dist1 := q0.distance_to(q1)
		var delta := _norm_ang(ang1 - ang0 - eff)
		var ok_ang := absf(delta) <= 0.01
		var ok_dist := absf(dist1 - dist0) <= TOL
		var diff_dopo := _diff(doc0, _snap_doc(false), TOL)
		var multiplo := absf(_norm_ang(eff)) <= 0.0001
		var spost := maxf(p0.distance_to(q0), p1.distance_to(q1))
		var ok_tipo := (spost <= TOL) if multiplo else (spost > TOL)
		var ok_msg: bool = amb.riga_messaggi.text.contains("Ruotati")
		_riga("finestra", etichetta, "GRADI", "SUPERATO" if (ok_ang and ok_dist and ok_tipo and ok_msg) else "FALLITO",
			"rotazione di %s gradi (atteso %s)" % [str(caso[0]), "centri identici" if multiplo else "centri spostati"],
			"delta=%s dist=%s centri=%s doc=%s msg=«%s»" % [str(delta), str(dist1 - dist0), str(spost), "cambiato" if diff_dopo != "" else "identico", amb.riga_messaggi.text])
		amb.documento.annulla()
		var diff_ann := _diff(doc0, _snap_doc(false), TOL)
		_riga("finestra", etichetta, "ANNULLA", "SUPERATO" if diff_ann == "" else "FALLITO",
			"un Annulla riporta il documento identico", "identico" if diff_ann == "" else diff_ann)

	# --- Ruota: Annulla non cambia niente
	var nomi: Array = await _prepara()
	var doc0 := _snap_doc(false)
	var pos0: int = amb.documento._pos
	var d := await _apri_voce("Ruota…")
	var ok_cancel := false
	var det_cancel := "finestra assente"
	if d != null:
		var spins: Array = d.find_children("*", "SpinBox", true, false)
		if spins.size() == 1:
			(spins[0] as SpinBox).value = 123.0
			await _annulla_finestra(d)
			var dc := _diff(doc0, _snap_doc(false), TOL)
			ok_cancel = dc == "" and amb.documento._pos == pos0
			det_cancel = "documento identico, passi uguali" if ok_cancel else ("diff=" + dc + " pos=" + str(amb.documento._pos))
	_riga("finestra", "Ruota", "ANNULLA_FINESTRA", "SUPERATO" if ok_cancel else "FALLITO", "documento e passi uguali", det_cancel)

	# --- Ruota: conferma senza pezzi scelti
	nomi = await _prepara()
	doc0 = _snap_doc(false)
	amb.documento.seleziona([])
	d = await _apri_voce("Ruota…")
	await _conferma(d)
	var msg_ok: bool = amb.riga_messaggi.text == "Nessun pezzo scelto"
	var dd := _diff(doc0, _snap_doc(false), TOL)
	_riga("finestra", "Ruota", "SENZA_PEZZI", "SUPERATO" if (msg_ok and dd == "") else "FALLITO",
		"messaggio «Nessun pezzo scelto» e documento identico", "«%s» diff=%s" % [amb.riga_messaggi.text, "nessuno" if dd == "" else dd])

	# --- Scala: valore normale e limiti
	for caso in [["2", 2.0], ["0.01", 0.01], ["100", 100.0]]:
		var etichetta := "Scala.fattore=" + str(caso[0])
		var nomi_s: Array = await _prepara()
		var ds0 := _snap_doc(false)
		var base0 := _pos_pezzo(str(nomi_s[0])).distance_to(_pos_pezzo(str(nomi_s[1])))
		var dw := await _apri_voce("Scala…")
		if dw == null:
			_riga("finestra", etichetta, "APRI", "FALLITO", "finestra Scala", "nessuna")
			continue
		var sps: Array = dw.find_children("*", "SpinBox", true, false)
		if sps.size() != 2:
			_riga("finestra", etichetta, "SPIN", "FALLITO", "2 SpinBox", str(sps.size()))
			await _chiudi_finestre()
			continue
		(sps[0] as SpinBox).value = float(caso[1])
		(sps[1] as SpinBox).value = float(caso[1])
		var ex: float = (sps[0] as SpinBox).value
		var ey: float = (sps[1] as SpinBox).value
		if absf(ex - float(caso[1])) > 0.0001:
			_riga("finestra", etichetta, "SPIN", "NOTA", "SpinBox accetta %s esatto" % str(caso[0]),
				"lo SpinBox (min 0,01, passo 0,05) lo arrotonda a %s" % str(ex))
		await _conferma(dw)
		var base1 := _pos_pezzo(str(nomi_s[0])).distance_to(_pos_pezzo(str(nomi_s[1])))
		var rapporto := base1 / base0 if base0 > 0.0 else 0.0
		var ok_ratio := absf(rapporto - ex) <= ex * TOL and absf(ex - ey) <= 0.0001
		var ok_tipo_s := (rapporto > 1.0) if float(caso[1]) > 1.0 else (rapporto < 1.0)
		var ok_msg_s: bool = amb.riga_messaggi.text.contains("Scalati")
		var dif_s := _diff(ds0, _snap_doc(false), TOL)
		_riga("finestra", etichetta, "SCALA", "SUPERATO" if (ok_ratio and ok_tipo_s and ok_msg_s and dif_s != "") else "FALLITO",
			"distanza scalata di %s" % str(ex),
			"rapporto=%s doc=%s msg=«%s»" % [str(rapporto), "cambiato" if dif_s != "" else "identico", amb.riga_messaggi.text])
		amb.documento.annulla()
		var diff_sa := _diff(ds0, _snap_doc(false), TOL)
		_riga("finestra", etichetta, "ANNULLA", "SUPERATO" if diff_sa == "" else "FALLITO",
			"un Annulla riporta il documento identico", "identico" if diff_sa == "" else diff_sa)

	# --- Scala: Annulla non cambia niente
	nomi = await _prepara()
	doc0 = _snap_doc(false)
	pos0 = amb.documento._pos
	d = await _apri_voce("Scala…")
	ok_cancel = false
	det_cancel = "finestra assente"
	if d != null:
		var sps: Array = d.find_children("*", "SpinBox", true, false)
		if sps.size() == 2:
			(sps[0] as SpinBox).value = 3.0
			(sps[1] as SpinBox).value = 4.0
			await _annulla_finestra(d)
			var dc := _diff(doc0, _snap_doc(false), TOL)
			ok_cancel = dc == "" and amb.documento._pos == pos0
			det_cancel = "documento identico, passi uguali" if ok_cancel else ("diff=" + dc + " pos=" + str(amb.documento._pos))
	_riga("finestra", "Scala", "ANNULLA_FINESTRA", "SUPERATO" if ok_cancel else "FALLITO", "documento e passi uguali", det_cancel)

	# --- Scala: conferma senza pezzi scelti
	nomi = await _prepara()
	doc0 = _snap_doc(false)
	amb.documento.seleziona([])
	d = await _apri_voce("Scala…")
	await _conferma(d)
	msg_ok = amb.riga_messaggi.text == "Nessun pezzo scelto"
	dd = _diff(doc0, _snap_doc(false), TOL)
	_riga("finestra", "Scala", "SENZA_PEZZI", "SUPERATO" if (msg_ok and dd == "") else "FALLITO",
		"messaggio «Nessun pezzo scelto» e documento identico", "«%s» diff=%s" % [amb.riga_messaggi.text, "nessuno" if dd == "" else dd])

	# --- Passo della griglia
	for caso in [["250", 250.0], ["1", 1.0], ["1000", 1000.0]]:
		var etichetta := "Passo.valore=" + str(caso[0])
		var nomi_p: Array = await _prepara()
		var dp0 := _snap_doc(false)
		var dwp := await _apri_voce("Passo della griglia…")
		if dwp == null:
			_riga("finestra", etichetta, "APRI", "FALLITO", "finestra Passo", "nessuna")
			continue
		var spp: Array = dwp.find_children("*", "SpinBox", true, false)
		if spp.size() != 1:
			_riga("finestra", etichetta, "SPIN", "FALLITO", "1 SpinBox", str(spp.size()))
			await _chiudi_finestre()
			continue
		(spp[0] as SpinBox).value = float(caso[1])
		var eff_p: float = (spp[0] as SpinBox).value
		await _conferma(dwp)
		var ok_p: bool = absf(amb.foglio.passo_griglia - eff_p) <= 0.0001 and amb.riga_messaggi.text.contains("Passo della griglia")
		amb.documento.annulla()
		var diff_p := _diff(dp0, _snap_doc(false), TOL)
		_riga("finestra", etichetta, "PASSO", "SUPERATO" if (ok_p and diff_p == "") else "FALLITO",
			"foglio.passo_griglia = %s, documento identico" % str(eff_p),
			"passo=%s msg=«%s» diff=%s" % [str(amb.foglio.passo_griglia), amb.riga_messaggi.text, "nessuno" if diff_p == "" else diff_p])

	var nomi_p2: Array = await _prepara()
	var passo0: float = amb.foglio.passo_griglia
	var dwp2 := await _apri_voce("Passo della griglia…")
	var ok_pc := false
	var det_pc := "finestra assente"
	if dwp2 != null:
		var spp2: Array = dwp2.find_children("*", "SpinBox", true, false)
		if spp2.size() == 1:
			(spp2[0] as SpinBox).value = 500.0
			await _annulla_finestra(dwp2)
			ok_pc = absf(amb.foglio.passo_griglia - passo0) <= 0.0001
			det_pc = "passo resta %s" % str(amb.foglio.passo_griglia)
	_riga("finestra", "Passo", "ANNULLA_FINESTRA", "SUPERATO" if ok_pc else "FALLITO", "passo invariato", det_pc)

	# --- Trova
	var nomi_t: Array = await _prepara()
	var a := str(nomi_t[0])
	var b := str(nomi_t[1])
	var casi_t := [
		["intero", b, b],
		["parte", b.substr(1), b],
		["maiuscole", b.to_upper(), b],
		["vuoto", "   ", ""],
		["inesistente", "zzz_nonesiste", ""],
	]
	for caso in casi_t:
		var etichetta := "Trova." + str(caso[0])
		var dt0 := _snap_doc(false)
		amb.documento.seleziona([])
		amb._messaggio("")
		var dwt := await _apri_voce("Trova…")
		if dwt == null:
			_riga("finestra", etichetta, "APRI", "FALLITO", "finestra Trova", "nessuna")
			continue
		var les: Array = dwt.find_children("*", "LineEdit", true, false)
		if les.is_empty():
			_riga("finestra", etichetta, "LINEEDIT", "FALLITO", "LineEdit presente", "mancante")
			await _chiudi_finestre()
			continue
		(les[0] as LineEdit).text = str(caso[1])
		await _conferma(dwt)
		var atteso_nome := str(caso[2])
		var ok_t := false
		var det_t := ""
		if atteso_nome != "":
			ok_t = amb.documento.selezione == [atteso_nome] and amb.riga_messaggi.text.contains("Trovato")
			det_t = "selezione=%s msg=«%s»" % [str(amb.documento.selezione), amb.riga_messaggi.text]
		elif str(caso[0]) == "vuoto":
			ok_t = amb.documento.selezione.is_empty() and amb.riga_messaggi.text == ""
			det_t = "selezione=%s msg=«%s»" % [str(amb.documento.selezione), amb.riga_messaggi.text]
		else:
			ok_t = amb.documento.selezione.is_empty() and amb.riga_messaggi.text.begins_with("Nessun pezzo chiamato")
			det_t = "selezione=%s msg=«%s»" % [str(amb.documento.selezione), amb.riga_messaggi.text]
		amb.documento.annulla()
		var ddt := _diff(dt0, _snap_doc(false), TOL)
		_riga("finestra", etichetta, "TROVA", "SUPERATO" if (ok_t and ddt == "") else "FALLITO",
			"cercato «%s» su %s" % [str(caso[1]), a + "/" + b], det_t + (" diff=" + ddt if ddt != "" else ""))
	await _chiudi_finestre()


# ------------------------------------------------------------------ 4. spunte
func _prova_spunte() -> void:
	await _prepara()
	await _attendi(1)
	# Pieno e Contorni si escludono
	amb.voce("Contorni")
	await _attendi(1)
	var ok1: bool = (not amb.foglio.solido) and _spunta_menu("Contorni") and not _spunta_menu("Pieno")
	_riga("spunta", "Contorni", "CLIC", "SUPERATO" if ok1 else "FALLITO",
		"solido=false, Contorni spuntato, Pieno no",
		"solido=%s Contorni=%s Pieno=%s" % [str(amb.foglio.solido), str(_spunta_menu("Contorni")), str(_spunta_menu("Pieno"))])
	amb.voce("Pieno")
	await _attendi(1)
	var ok2: bool = amb.foglio.solido and _spunta_menu("Pieno") and not _spunta_menu("Contorni")
	_riga("spunta", "Pieno", "CLIC", "SUPERATO" if ok2 else "FALLITO",
		"solido=true, Pieno spuntato, Contorni no",
		"solido=%s Pieno=%s Contorni=%s" % [str(amb.foglio.solido), str(_spunta_menu("Pieno")), str(_spunta_menu("Contorni"))])
	# Griglia, Aggancia, Fondale: tre clic
	for voce_sp in ["Griglia", "Aggancia alla griglia", "Fondale"]:
		var problemi: Array = []
		for i in 3:
			var prima := false
			match voce_sp:
				"Griglia": prima = amb.foglio.griglia
				"Aggancia alla griglia": prima = amb.foglio.aggancia_griglia
				"Fondale": prima = amb.foglio.fondale
			amb.voce(voce_sp)
			await _attendi(1)
			var dopo := false
			match voce_sp:
				"Griglia": dopo = amb.foglio.griglia
				"Aggancia alla griglia": dopo = amb.foglio.aggancia_griglia
				"Fondale": dopo = amb.foglio.fondale
			var spunta := _spunta_menu(voce_sp)
			if dopo == prima or spunta != dopo:
				problemi.append("clic %d: %s -> %s, spunta %s" % [i + 1, str(prima), str(dopo), str(spunta)])
		_riga("spunta", voce_sp, "TRE_CLIC", "SUPERATO" if problemi.is_empty() else "FALLITO",
			"cambia a ogni clic e la spunta del menu coincide",
			"coerente per 3 clic" if problemi.is_empty() else "; ".join(problemi))


# ------------------------------------------------------------------ 5. contrari
func _prova_contrari() -> void:
	# Blocca due volte
	var nomi: Array = await _prepara()
	var doc0 := _snap_doc(false)
	amb.voce("Blocca")
	await _attendi(1)
	var bloccato := true
	for n in nomi:
		bloccato = bloccato and bool((amb.documento.pezzi.get(str(n), {}) as Dictionary).get("ui_locked", false))
	amb.voce("Blocca")
	await _attendi(1)
	var d1 := _diff(doc0, _snap_doc(false), TOL)
	_riga("contrari", "Blocca", "DUE_VOLTE", "SUPERATO" if (bloccato and d1 == "") else "FALLITO",
		"bloccati al primo clic, identici al secondo",
		"bloccato=%s secondo=%s" % [str(bloccato), "identico" if d1 == "" else d1])

	# Specchia due volte
	for nome_sp in ["Specchia orizzontale", "Specchia verticale"]:
		var nomi_s: Array = await _prepara()
		var ds0 := _snap_doc(false)
		amb.voce(nome_sp)
		await _attendi(1)
		var dopo1 := _diff(ds0, _snap_doc(false), TOL)
		amb.voce(nome_sp)
		await _attendi(1)
		var dopo2 := _diff(ds0, _snap_doc(false), TOL)
		_riga("contrari", nome_sp, "DUE_VOLTE", "SUPERATO" if (dopo1 != "" and dopo2 == "") else "FALLITO",
			"specchiato al primo clic, identico al secondo",
			"primo=%s secondo=%s" % ["cambiato" if dopo1 != "" else "invariato", "identico" if dopo2 == "" else dopo2])

	# Porta davanti e poi dietro
	var nomi_p: Array = await _prepara()
	var ord0: Array = amb.documento.ordine.duplicate()
	var primo := str(ord0[0])
	amb.documento.seleziona([primo])
	amb.voce("Porta davanti")
	await _attendi(1)
	var davanti_ok: bool = str(amb.documento.ordine[amb.documento.ordine.size() - 1]) == primo and amb.documento.ordine != ord0
	amb.voce("Porta dietro")
	await _attendi(1)
	var dietro_ok: bool = amb.documento.ordine == ord0
	_riga("contrari", "Porta", "DAVANTI_POI_DIETRO", "SUPERATO" if (davanti_ok and dietro_ok) else "FALLITO",
		"davanti cambia l'ordine, dietro lo riporta",
		"davanti=%s dietro=%s ordine=%s" % [str(davanti_ok), str(dietro_ok), str(amb.documento.ordine)])

	# Copia/Incolla e Annulla
	var nomi_c: Array = await _prepara()
	var dc0 := _snap_doc(false)
	var n_c0: int = amb.documento.pezzi.size()
	amb.documento.seleziona(nomi_c)
	amb.voce("Copia")
	await _attendi(1)
	amb.voce("Incolla")
	await _attendi(1)
	var n_dopo: int = amb.documento.pezzi.size()
	amb.documento.annulla()
	var dc1 := _diff(dc0, _snap_doc(false), TOL)
	_riga("contrari", "Copia/Incolla", "ANNULLA", "SUPERATO" if (n_dopo == n_c0 + 2 and dc1 == "") else "FALLITO",
		"%d pezzi dopo l'incolla, identico dopo un Annulla" % (n_c0 + 2),
		"pezzi=%d dopo annulla=%s" % [n_dopo, "identico" if dc1 == "" else dc1])
	await _chiudi_finestre()


# ------------------------------------------------------------------ 6. resistenza
func _gestisci_finestre_resistenza(rng: RandomNumberGenerator) -> void:
	for giro in 4:
		var fin := _finestre_visibili(amb)
		if fin.is_empty():
			return
		for w in fin:
			if not is_instance_valid(w):
				continue
			if amb.gestori != null and is_instance_valid(amb.gestori) and is_same(w, amb.gestori):
				amb.gestori.chiudi()
			elif w is FileDialog:
				(w as FileDialog).canceled.emit()
			elif w is ConfirmationDialog:
				var d := w as ConfirmationDialog
				if rng.randi_range(0, 1) == 0:
					d.get_ok_button().pressed.emit()
				else:
					var b: Button = d.get_cancel_button()
					if b != null:
						b.pressed.emit()
					else:
						d.canceled.emit()
			else:
				(w as Window).hide()
				w.queue_free()
		await _attendi(1)
	await _chiudi_finestre()


func _prova_resistenza() -> void:
	var nomi: Array = await _prepara()
	var iniziale := _snap_doc(false)
	var n_iniziali: int = amb.documento.pezzi.size()
	var eleggibili: Array = []
	for m in AmbScr.MENU:
		if str(m[0]) == "File":
			continue
		for v in (m[1] as Array):
			var nm := str(v[0])
			if nm.contains("Esporta"):
				continue
			eleggibili.append(nm)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var conta := {}
	for i in 300:
		var nome := str(eleggibili[rng.randi_range(0, eleggibili.size() - 1)])
		conta[nome] = int(conta.get(nome, 0)) + 1
		amb.voce(nome)
		await _attendi(1)
		await _gestisci_finestre_resistenza(rng)
	var rimaste := _finestre_visibili(amb)
	_riga("resistenza", "300", "FINESTRE", "SUPERATO" if rimaste.is_empty() else "FALLITO",
		"nessuna finestra aperta", "%d finestre visibili" % rimaste.size())
	var n_passi := 0
	while amb.documento.annulla():
		n_passi += 1
		if n_passi > 1000:
			break
	var dfin := _diff(iniziale, _snap_doc(false), TOL)
	_riga("resistenza", "300", "ANNULLA_TUTTO", "SUPERATO" if dfin == "" else "FALLITO",
		"documento iniziale con %d pezzi" % n_iniziali,
		"identico dopo %d Annulla, %d pezzi" % [n_passi, amb.documento.pezzi.size()] if dfin == "" else dfin)
	_riga("resistenza", "300", "VOCI", "SUPERATO" if conta.size() > 0 and amb.ponte.a_vuoto else "FALLITO",
		"300 voci a caso col seme 7", "%d voci diverse, %d pezzi finali" % [conta.size(), amb.documento.pezzi.size()])
	await _chiudi_finestre()
