# SPDX-License-Identifier: GPL-3.0-or-later
## CP21a: la scheda «Licenze» (solo il pannello).
## Mostra le risorse del documento, prima le non libere, e permette di dichiararne autore, fonte,
## modifiche e licenza. Tutta la scrittura passa da LicenzePro.imposta.

class_name SchedaLicenzePro
extends ScrollContainer

const CreditiTavolo := preload("res://addons/themelooh_pinball_studio/editor/crediti_tavolo.gd")
const COLORE_NON_LIBERA := Color(0.95, 0.62, 0.10)
const CAMPI_TESTO := ["autore", "fonte", "modifiche"]
const AVVISI := {"autore": "Autore", "fonte": "Fonte", "modifiche": "Modifiche"}
const TESTO_CREDITI := "Crediti: scrivi quello che vuoi, cambialo o cancellalo tutto. Nel gioco esportato diventano il file CREDITI.txt, nella cartella CREDITI_E_LICENZE."
const TESTO_OBBLIGATORI := "Attribuzioni obbligatorie: TPS le aggiunge da solo"

var doc = null
var _radice: VBoxContainer = null
var crediti: TextEdit
var rimetti: Button
var obbligatori: TextEdit
var conto: Label
var elenco: ItemList
var autore: LineEdit
var fonte: LineEdit
var modifiche: LineEdit
var licenza: OptionButton
var applica: Button
var mia: Button
var errore: Label

var _costruito := false
var _riempiendo := false
var _carico := false
var _per_chiave: Dictionary = {}
var _sigle: Array = []


func imposta_documento(d) -> void:
	doc = d
	if not _costruito:
		_costruisci()
	aggiorna()


func _costruisci() -> void:
	_costruito = true
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_radice = VBoxContainer.new()
	_radice.name = "Radice"
	_radice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_radice.add_theme_constant_override("separation", 6)
	add_child(_radice)
	var et_cred := Label.new()
	et_cred.text = TESTO_CREDITI
	et_cred.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radice.add_child(et_cred)
	crediti = TextEdit.new()
	crediti.name = "crediti"
	crediti.custom_minimum_size = Vector2(0, 200)
	crediti.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	crediti.focus_exited.connect(_su_crediti)
	_radice.add_child(crediti)
	rimetti = Button.new()
	rimetti.text = "Rimetti il testo pronto"
	rimetti.pressed.connect(_su_rimetti)
	_radice.add_child(rimetti)
	var et_ob := Label.new()
	et_ob.text = TESTO_OBBLIGATORI
	et_ob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radice.add_child(et_ob)
	obbligatori = TextEdit.new()
	obbligatori.name = "Obbligatori"
	obbligatori.custom_minimum_size = Vector2(0, 120)
	obbligatori.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	obbligatori.editable = false
	_radice.add_child(obbligatori)
	conto = Label.new()
	_radice.add_child(conto)
	elenco = ItemList.new()
	elenco.select_mode = ItemList.SELECT_MULTI
	elenco.custom_minimum_size = Vector2(420, 180)
	elenco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	elenco.multi_selected.connect(_su_scelta)
	_radice.add_child(elenco)
	for campo in CAMPI_TESTO:
		var le := LineEdit.new()
		le.placeholder_text = str(AVVISI[campo])
		_radice.add_child(le)
		set(campo, le)
	autore = get("autore")
	fonte = get("fonte")
	modifiche = get("modifiche")
	licenza = OptionButton.new()
	_radice.add_child(licenza)
	for sigla in LicenzeProgetto.LICENZE.keys():
		var info: Dictionary = LicenzeProgetto.LICENZE[sigla]
		licenza.add_item(str(info.get("nome", sigla)))
		licenza.set_item_metadata(licenza.item_count - 1, str(sigla))
		_sigle.append(str(sigla))
	licenza.select(-1)
	applica = Button.new()
	applica.text = "Applica alle scelte"
	applica.pressed.connect(_su_applica)
	_radice.add_child(applica)
	mia = Button.new()
	mia.text = "È mia"
	mia.pressed.connect(_su_mia)
	_radice.add_child(mia)
	errore = Label.new()
	errore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radice.add_child(errore)


func aggiorna(forza := false) -> void:
	if doc == null or not _costruito:
		return
	_carico = true
	if crediti != null and (forza or not crediti.has_focus()):
		crediti.text = _testo_credito_attuale()
	if obbligatori != null:
		obbligatori.text = LicenzePro.testo_crediti(doc)
	_carico = false
	var scelte := _chiavi_scelte()
	elenco.clear()
	_per_chiave.clear()
	var righe: Array = LicenzePro.risorse(doc)
	var non: Array = LicenzePro.non_libere(doc)
	for r in righe:
		_per_chiave[str(r.get("chiave", ""))] = r
	var ordinate: Array = []
	for k in non:
		if _per_chiave.has(str(k)):
			ordinate.append(_per_chiave[str(k)])
	for r in righe:
		if not non.has(str(r.get("chiave", ""))):
			ordinate.append(r)
	for r in ordinate:
		var chiave := str(r.get("chiave", ""))
		var testo := "%s  %s  —  %s" % [str(r.get("tipo", "")), str(r.get("nome", "")), str(r.get("licenza", ""))]
		var i := elenco.add_item(testo)
		elenco.set_item_metadata(i, chiave)
		if non.has(chiave):
			elenco.set_item_custom_fg_color(i, COLORE_NON_LIBERA)
	for k in scelte:
		var idx := _indice_chiave(str(k))
		if idx >= 0:
			elenco.select(idx, false)
	if non.size() > 0:
		conto.text = "%d senza licenza libera su %d" % [non.size(), ordinate.size()]
	else:
		conto.text = "Tutte a posto (%d)" % ordinate.size()
	_riempi_campi()


## 01/01/2027: il testo dei crediti che vale adesso per il documento (scritto o testo pronto).
func _testo_credito_attuale() -> String:
	if doc == null:
		return ""
	var g: Dictionary = doc.gioco if doc.gioco is Dictionary else {}
	var nome := str(doc.tavola.get("name", "")) if doc.tavola is Dictionary else ""
	var titolo := str(g.get("titolo", nome))
	if titolo == "":
		titolo = nome
	var autore := str(doc.tavola.get("author", "")) if doc.tavola is Dictionary else ""
	return CreditiTavolo.testo(g, titolo, autore)


## Consegna al documento il testo dei crediti in corso (cambio scheda, chiusura).
func consegna() -> void:
	if doc == null or crediti == null:
		return
	if crediti.text != _testo_credito_attuale():
		_scrivi_crediti(crediti.text)


func _su_crediti() -> void:
	if _carico or doc == null or crediti == null:
		return
	if crediti.text != _testo_credito_attuale():
		_scrivi_crediti(crediti.text)


func _su_rimetti() -> void:
	if doc == null:
		return
	_scrivi_crediti(null)
	aggiorna(true)


func _scrivi_crediti(valore) -> void:
	if doc == null:
		return
	var e: String = doc.imposta_gioco("crediti", valore)
	if errore != null:
		errore.text = e
	if e != "":
		aggiorna(true)


func _indice_chiave(chiave: String) -> int:
	for i in elenco.item_count:
		if str(elenco.get_item_metadata(i)) == chiave:
			return i
	return -1


func _indice_licenza(sigla: String) -> int:
	for i in _sigle.size():
		if str(_sigle[i]) == sigla:
			return i
	return -1


func _chiavi_scelte() -> Array:
	var out: Array = []
	for i in elenco.get_selected_items():
		out.append(str(elenco.get_item_metadata(i)))
	return out


func _su_scelta(_index: int, _selected: bool) -> void:
	_riempi_campi()


func _riempi_campi() -> void:
	if _riempiendo or not _costruito:
		return
	_riempiendo = true
	var chiavi := _chiavi_scelte()
	if chiavi.is_empty():
		for campo in CAMPI_TESTO:
			var vuoto: LineEdit = get(campo)
			vuoto.text = ""
			vuoto.placeholder_text = str(AVVISI[campo])
		licenza.select(-1)
		_riempiendo = false
		return
	for campo in CAMPI_TESTO:
		var primi := str((_per_chiave.get(chiavi[0], {}) as Dictionary).get(campo, ""))
		var uguale := true
		for k in chiavi:
			if str((_per_chiave.get(k, {}) as Dictionary).get(campo, "")) != primi:
				uguale = false
				break
		var le: LineEdit = get(campo)
		if uguale:
			le.text = primi
			le.placeholder_text = str(AVVISI[campo])
		else:
			le.text = ""
			le.placeholder_text = "(diversi)"
	var lic := str((_per_chiave.get(chiavi[0], {}) as Dictionary).get("licenza", ""))
	var stessa := true
	for k in chiavi:
		if str((_per_chiave.get(k, {}) as Dictionary).get("licenza", "")) != lic:
			stessa = false
			break
	if stessa:
		licenza.select(_indice_licenza(lic))
	else:
		licenza.select(-1)
	_riempiendo = false


func _sigla_scelta() -> String:
	var idx := licenza.selected
	if idx < 0 or idx >= _sigle.size():
		return ""
	return str(_sigle[idx])


func _su_applica() -> void:
	var chiavi := _chiavi_scelte()
	if chiavi.is_empty():
		errore.text = "Scegli prima una o più righe"
		return
	var campi: Dictionary = {}
	var sigla := _sigla_scelta()
	if sigla != "":
		campi["licenza"] = sigla
	for campo in CAMPI_TESTO:
		var le: LineEdit = get(campo)
		if le.text != "":
			campi[str(campo)] = le.text
	if campi.is_empty():
		errore.text = "Scegli una licenza o scrivi almeno un campo"
		return
	var e := LicenzePro.imposta(doc, chiavi, campi)
	if e != "":
		errore.text = e
		return
	errore.text = ""
	aggiorna()


func _su_mia() -> void:
	var chiavi := _chiavi_scelte()
	if chiavi.is_empty():
		errore.text = "Scegli prima una o più righe"
		return
	var a := str(doc.tavola.get("author", "")) if doc != null and doc.tavola is Dictionary else ""
	if a == "":
		errore.text = "Scrivi prima l'autore nelle proprietà del tavolo"
		return
	var e := LicenzePro.imposta(doc, chiavi, {"autore": a, "fonte": "originale", "licenza": "CC-BY-SA-4.0"})
	if e != "":
		errore.text = e
		return
	errore.text = ""
	aggiorna()
