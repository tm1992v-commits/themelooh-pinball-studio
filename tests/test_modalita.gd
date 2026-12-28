# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA MP1: l'editor di sempre è la modalità SEMPLICE, con la casella «Avanzate» (tutti i pezzi e tutte le proprietà
## dietro «pro»); il pulsante «Modalità» passa a una schermata PRO per ora vuota (AmbientePro) e da lì si torna indietro
## ritrovando tutto com'era (tavolo, selezione, «Avanzate»), e in PRO i tasti della SEMPLICE non toccano il tavolo.
## Avvio: godot --headless --path . res://tests/test_modalita.tscn
extends Node

const EditorScena := preload("res://addons/themelooh_pinball_studio/editor/editor.tscn")
const SchedeEditor := preload("res://addons/themelooh_pinball_studio/motore/schede.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


## Le chiavi dei pezzi della libreria (i BottoniIcona hanno il campo `tipo`).
func _chiavi_libreria(ed: Node) -> Array:
	var out: Array = []
	for n in ed._libreria.find_children("*", "Button", true, false):
		var t = n.get("tipo")
		if t != null:
			out.append(str(t))
	return out


## Quanti nodi della schermata PRO ci sono appesi all'editor.
func _quanti_pro(ed: Node) -> int:
	var q := 0
	for n in ed.find_children("*", "", true, false):
		if n is AmbientePro:
			q += 1
	return q


func _ready() -> void:
	await get_tree().process_frame
	var ed: Node = EditorScena.instantiate()
	add_child(ed)
	await get_tree().process_frame
	await get_tree().process_frame
	# un tavolo noto, così le prove non dipendono da quale progetto era aperto prima
	ed.progetto.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova modalità"})
	ed._ricostruisci_pannello = true
	ed._aggiorna_pannello()
	await get_tree().process_frame

	# 1) all'avvio: la SEMPLICE, «Avanzate» spento, nessuna schermata PRO
	_prova("1) all'avvio: SEMPLICE visibile, in_pro() falso, nessun _ambiente_pro, avanzate falso, casella spenta",
		ed._schermata_semplice != null and ed._schermata_semplice.visible and not ed.in_pro()
		and (ed._ambiente_pro == null or not is_instance_valid(ed._ambiente_pro))
		and not ed.avanzate and not ed._cb_avanzate.button_pressed,
		"visibile=%s in_pro=%s ambiente=%s avanzate=%s casella=%s" % [str(ed._schermata_semplice != null and ed._schermata_semplice.visible),
			str(ed.in_pro()), str(ed._ambiente_pro), str(ed.avanzate), str(ed._cb_avanzate.button_pressed)])
	_prova("1b) la casella «Avanzate» si chiama «Avanzate» e sta nella barra dopo «Modalità: SEMPLICE»",
		ed._cb_avanzate.text == "Avanzate" and ed._b_modalita.text == "Modalità: SEMPLICE"
		and ed._cb_avanzate.get_parent() == ed._b_modalita.get_parent()
		and ed._cb_avanzate.get_index() == ed._b_modalita.get_index() + 1,
		"casella=%s pulsante=%s" % [ed._cb_avanzate.text, ed._b_modalita.text])

	# 2) la libreria: i tre pezzi in SOLO_AVANZATE compaiono solo con «Avanzate» acceso
	var solo: Array = ed.SOLO_AVANZATE
	var spenti: Array = []
	for k in solo:
		if not (k in _chiavi_libreria(ed)):
			spenti.append(k)
	_prova("2a) con «Avanzate» spento la libreria non ha i pezzi in SOLO_AVANZATE (%s): ne mancano %d su %d" % [", ".join(PackedStringArray(solo)), spenti.size(), solo.size()],
		spenti.size() == solo.size(), "presenti per sbaglio: " + str(_chiavi_libreria(ed)))
	ed._cb_avanzate.button_pressed = true
	await get_tree().process_frame
	var accesi: Array = []
	for k in solo:
		if k in _chiavi_libreria(ed):
			accesi.append(k)
	_prova("2b) con «Avanzate» acceso la libreria ha tutti e tre i pezzi (%s)" % str(accesi),
		accesi.size() == solo.size(), "trovati %d su %d" % [accesi.size(), solo.size()])
	ed._cb_avanzate.button_pressed = false
	await get_tree().process_frame
	var rimasti: Array = []
	for k in solo:
		if k in _chiavi_libreria(ed):
			rimasti.append(k)
	_prova("2c) rispento «Avanzate», i tre pezzi spariscono dalla libreria", rimasti.is_empty(), str(rimasti))

	# 3) nessun campo perso: i campi con «pro» in tutte le schede di ORDINE
	var somma := 0
	var per_scheda: Array = []
	for k in SchedeEditor.ORDINE:
		var n := 0
		for f in SchedeEditor.campi(k):
			if bool(f.get("pro", false)):
				n += 1
		if n > 0:
			per_scheda.append("%s=%d" % [k, n])
		somma += n
	_prova("3) i campi con \"pro\": true delle %d schede sono %d (maggiore di 100: nessun campo perso)" % [SchedeEditor.ORDINE.size(), somma],
		somma > 100, str(per_scheda))

	# 4) cinque andate e ritorni in PRO: tavolo, selezione e «Avanzate» come prima, una sola schermata PRO
	ed._cb_avanzate.button_pressed = true
	await get_tree().process_frame
	var elenco: Array = ed.progetto.elenco()
	var sid := str(elenco[0]["id"]) if not elenco.is_empty() else ""
	ed.vista.seleziona(sid)
	await get_tree().process_frame
	var prima := var_to_str(ed.progetto.desc)
	var sel_prima: Array = ed.vista.selezionati.duplicate()
	var av_prima: bool = ed.avanzate
	var problemi: Array = []
	for giro in 5:
		ed._cambia_modalita()
		await get_tree().process_frame
		if not ed.in_pro() or ed._schermata_semplice.visible:
			problemi.append("giro %d: in PRO non si vede la PRO" % giro)
		ed._cambia_modalita()
		await get_tree().process_frame
		if ed.in_pro() or not ed._schermata_semplice.visible:
			problemi.append("giro %d: tornando non si vede la SEMPLICE" % giro)
		if var_to_str(ed.progetto.desc) != prima:
			problemi.append("giro %d: il tavolo è cambiato" % giro)
		if ed.vista.selezionati != sel_prima:
			problemi.append("giro %d: la selezione è cambiata (%s)" % [giro, str(ed.vista.selezionati)])
		if ed.avanzate != av_prima:
			problemi.append("giro %d: avanzate è cambiato" % giro)
		if _quanti_pro(ed) != 1:
			problemi.append("giro %d: %d nodi AmbientePro" % [giro, _quanti_pro(ed)])
	_prova("4) 5 andate e ritorni in PRO: tavolo identico, stessa selezione (%s), avanzate %s, un solo AmbientePro" % [str(sel_prima), str(av_prima)],
		problemi.is_empty(), str(problemi))

	# 5) in PRO i tasti della SEMPLICE non toccano il tavolo: Canc non toglie il pezzo scelto, in SEMPLICE sì
	var tasto := InputEventKey.new()
	tasto.keycode = KEY_DELETE
	tasto.pressed = true
	ed.vista.seleziona(sid)
	var quanti_prima: int = ed.progetto.elenco().size()
	ed._cambia_modalita()
	await get_tree().process_frame
	if not ed.in_pro():
		problemi.append("non si è entrati in PRO")
	ed._unhandled_key_input(tasto)
	await get_tree().process_frame
	var quanti_in_pro: int = ed.progetto.elenco().size()
	_prova("5a) in PRO il tasto Canc non toglie il pezzo scelto (%d pezzi prima, %d in PRO)" % [quanti_prima, quanti_in_pro],
		quanti_in_pro == quanti_prima, "in PRO sono rimasti %d pezzi su %d" % [quanti_in_pro, quanti_prima])
	ed._cambia_modalita()
	await get_tree().process_frame
	ed.vista.seleziona(sid)
	ed._unhandled_key_input(tasto)
	await get_tree().process_frame
	var quanti_dopo: int = ed.progetto.elenco().size()
	_prova("5b) in SEMPLICE il tasto Canc toglie il pezzo scelto (%d pezzi prima, %d dopo)" % [quanti_prima, quanti_dopo],
		quanti_dopo == quanti_prima - 1, "in SEMPLICE sono rimasti %d pezzi su %d" % [quanti_dopo, quanti_prima])

	# 6) il segnale `torna_semplice` della schermata PRO riporta in SEMPLICE
	ed._cambia_modalita()
	await get_tree().process_frame
	var in_pro_adesso: bool = ed.in_pro()
	if in_pro_adesso and ed._ambiente_pro != null and is_instance_valid(ed._ambiente_pro):
		ed._ambiente_pro.torna_semplice.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_prova("6) il segnale `torna_semplice` di AmbientePro riporta in SEMPLICE",
		in_pro_adesso and not ed.in_pro() and ed._schermata_semplice.visible,
		"era_in_pro=%s ora_in_pro=%s semplice_visibile=%s" % [str(in_pro_adesso), str(ed.in_pro()), str(ed._schermata_semplice.visible)])

	# 7) MP14: con l'editor nell'albero la modalità di risparmio di Godot è accesa, tolto l'editor torna spenta
	_prova("7a) con l'editor nell'albero OS.low_processor_usage_mode è vero",
		OS.low_processor_usage_mode, "low_processor_usage_mode=%s" % str(OS.low_processor_usage_mode))

	ed.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_prova("7b) tolto l'editor OS.low_processor_usage_mode è falso",
		not OS.low_processor_usage_mode, "low_processor_usage_mode=%s" % str(OS.low_processor_usage_mode))
	print("==== MODALITÀ: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
