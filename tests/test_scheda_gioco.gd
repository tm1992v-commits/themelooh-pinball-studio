# SPDX-License-Identifier: GPL-3.0-or-later
## Prova ME2b: la scheda Gioco della finestra dei gestori (menu, regole, missioni, crediti, pagine).
extends Node

const Amb := preload("res://addons/themelooh_pinball_studio/editor_pro/ambiente_pro.gd")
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

func _ready() -> void:
	await _corpo()
	print("==== SCHEDA GIOCO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)

func _nuovo_doc() -> DocumentoPro:
	var d := Doc.new()
	d.gioco = {}
	return d

func _corpo() -> void:
	var doc := _nuovo_doc()
	var amb = Amb.new()
	add_child(amb)
	amb.size = Vector2(1280, 720)
	await get_tree().process_frame
	amb.documento = doc

	# 1) la voce del menu apre la scheda
	amb.voce("Menu, regole e crediti")
	await get_tree().process_frame
	var g = amb.gestori
	var sc = g.gioco_scheda if g != null and is_instance_valid(g) else null
	_prova("1) la voce del menu apre la scheda Gioco",
		g != null and g.visible and sc != null and g._tabs.current_tab == sc.get_index(),
		str(sc))
	if sc == null:
		return

	# 2) ogni campo scritto arriva in documento.gioco
	sc.titolo.text = "Tavolo Prova"
	sc.titolo.focus_exited.emit()
	_prova("2a) il titolo arriva nel documento",
		str(doc.gioco.get("titolo", "")) == "Tavolo Prova", str(doc.gioco))
	for campo in ["come_si_gioca", "missioni"]:
		var te: TextEdit = sc.testi[campo]
		te.text = "Testo di " + campo
		te.focus_exited.emit()
	var t_ok := true
	for campo in ["come_si_gioca", "missioni"]:
		if str(doc.gioco.get(campo, "")) != "Testo di " + campo:
			t_ok = false
	_prova("2b) crediti non sono nella scheda Gioco", not sc.testi.has("crediti"), str(sc.testi.keys()))
	_prova("2b) i due testi lunghi arrivano nel documento", t_ok, str(doc.gioco))
	var attesi_col := {"col_a": Color(1, 0.5, 0), "col_b": Color(0.2, 0.4, 0.8),
		"col_testo": Color(1, 1, 1), "col_fondo": Color(0, 0, 0.05, 0.8),
		"col_pannello": Color(0.1, 0.1, 0.2, 0.9)}
	for campo in attesi_col:
		var cb: ColorPickerButton = sc.colori[campo]
		cb.color = attesi_col[campo]
		cb.popup_closed.emit()
	var c_ok := true
	for campo in attesi_col:
		var s := str(doc.gioco.get(campo, ""))
		if s == "" or Color.html(s).to_html() != (attesi_col[campo] as Color).to_html():
			c_ok = false
	_prova("2c) i cinque colori arrivano nel documento", c_ok, str(doc.gioco))

	# 3) un colore = un passo solo; «Come prima» lo toglie
	var passi0: int = doc._passi.size()
	var cb_a: ColorPickerButton = sc.colori["col_a"]
	cb_a.color = Color(0, 1, 0)
	cb_a.color = Color(0, 0, 1)
	_prova("3a) muovere la tavolozza non scrive nel documento",
		doc._passi.size() == passi0, "%d → %d" % [passi0, doc._passi.size()])
	cb_a.popup_closed.emit()
	_prova("3b) un colore = un solo passo di annulla",
		doc._passi.size() == passi0 + 1 \
			and Color.html(str(doc.gioco.get("col_a", ""))).to_html() == Color(0, 0, 1).to_html(),
		"passi %d → %d, col_a=%s" % [passi0, doc._passi.size(), str(doc.gioco.get("col_a"))])
	(sc.come_prima["col_a"] as Button).pressed.emit()
	_prova("3c) «Come prima» toglie il campo", not doc.gioco.has("col_a"), str(doc.gioco))

	# 4) annulla e ripeti aggiornano i campi
	doc.annulla()
	_prova("4a) annulla rimette il colore nella tavolozza",
		doc.gioco.has("col_a") and cb_a.color.to_html() == Color(0, 0, 1).to_html(),
		"col_a=%s tavolozza=%s" % [str(doc.gioco.get("col_a")), cb_a.color.to_html()])
	doc.ripeti()
	_prova("4b) ripeti ritoglie il campo colore",
		not doc.gioco.has("col_a") and not cb_a.has_meta("gioco_pieno"), str(doc.gioco))
	var te_m: TextEdit = sc.testi["missioni"]
	te_m.text = "Prima versione"
	te_m.focus_exited.emit()
	te_m.text = "Seconda versione"
	te_m.focus_exited.emit()
	var ann: bool = doc.annulla()
	_prova("4c) annulla aggiorna il campo aperto",
		ann and te_m.text == "Prima versione", te_m.text)
	var rip: bool = doc.ripeti()
	_prova("4d) ripeti aggiorna il campo aperto",
		rip and te_m.text == "Seconda versione", te_m.text)

	# 5) aggiungi, scrivi e togli una pagina
	sc.aggiungi.pressed.emit()
	await get_tree().process_frame
	var pp: Array = doc.gioco.get("pagine", [])
	_prova("5a) «Aggiungi una pagina» crea la pagina", pp.size() == 1, str(pp))
	var w: Dictionary = sc.pagine[0]
	(w["titolo"] as LineEdit).text = "Storia"
	(w["titolo"] as LineEdit).focus_exited.emit()
	(w["testo"] as TextEdit).text = "C'era una volta"
	(w["testo"] as TextEdit).focus_exited.emit()
	var p1: Array = doc.gioco.get("pagine", [])
	_prova("5b) titolo e testo della pagina arrivano nel documento",
		p1.size() == 1 and str(p1[0].get("titolo")) == "Storia" \
			and str(p1[0].get("testo")) == "C'era una volta", str(p1))
	sc.aggiungi.pressed.emit()
	await get_tree().process_frame
	_prova("5c) la seconda pagina si aggiunge",
		(doc.gioco.get("pagine", []) as Array).size() == 2, str(doc.gioco.get("pagine")))
	var w0: Dictionary = sc.pagine[0]
	(w0["togli"] as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var p2: Array = doc.gioco.get("pagine", [])
	_prova("5d) «Togli» leva la pagina scelta",
		p2.size() == 1 and str(p2[0].get("titolo")) == "", str(p2))

	# 6) cambiando documento si vedono i dati del nuovo
	var doc2 := _nuovo_doc()
	doc2.gioco = {"titolo": "Altro tavolo", "missioni": "Missioni due", "col_a": "#112233",
		"pagine": [{"titolo": "P1", "testo": "T1"}]}
	amb.documento = doc2
	g.apri(doc2, "gioco")
	await get_tree().process_frame
	_prova("6) cambiando documento si vedono i dati del nuovo",
		sc.titolo.text == "Altro tavolo" and sc.testi["missioni"].text == "Missioni due" \
			and not sc.testi.has("crediti") \
			and sc.colori["col_a"].color.to_html() == Color.html("#112233").to_html() \
			and sc.pagine.size() == 1 and (sc.pagine[0]["titolo"] as LineEdit).text == "P1" \
			and (sc.pagine[0]["testo"] as TextEdit).text == "T1",
		"%s | %s | %s" % [sc.titolo.text, sc.testi["missioni"].text, str(sc.pagine.size())])

	# 7) colori mai scelti: si vede il colore che il gioco usa, con «come prima» / «scelto»
	var doc3 := _nuovo_doc()
	amb.documento = doc3
	g.apri(doc3, "gioco")
	await get_tree().process_frame
	_prova("7a) i colori mai scelti non sono bianchi ma quelli del gioco",
		sc.colori["col_a"].color.to_html() == MenuGioco.ORO.to_html() \
			and sc.colori["col_b"].color.to_html() == MenuGioco.VIOLA.to_html() \
			and sc.colori["col_testo"].color.to_html() == Color(0.92, 0.94, 1.0).to_html() \
			and sc.colori["col_fondo"].color.to_html() == Color(0.02, 0.03, 0.06, 0.9).to_html() \
			and sc.colori["col_pannello"].color.to_html() == Color(0.05, 0.06, 0.1, 0.97).to_html(),
		"%s %s" % [sc.colori["col_a"].color.to_html(), sc.colori["col_b"].color.to_html()])
	_prova("7b) stato «come prima» sui colori non scelti",
		(sc.stato_colori["col_a"] as Label).text == "come prima" \
			and (sc.stato_colori["col_b"] as Label).text == "come prima",
		(sc.stato_colori["col_a"] as Label).text)
	var cb3: ColorPickerButton = sc.colori["col_a"]
	cb3.color = Color(0.1, 0.2, 0.3)
	cb3.popup_closed.emit()
	_prova("7c) dopo la scelta lo stato dice «scelto»",
		(sc.stato_colori["col_a"] as Label).text == "scelto" \
			and (sc.stato_colori["col_b"] as Label).text == "come prima",
		(sc.stato_colori["col_a"] as Label).text)
	(sc.come_prima["col_a"] as Button).pressed.emit()
	_prova("7d) «Come prima» rimette stato «come prima» e colore iniziale",
		(sc.stato_colori["col_a"] as Label).text == "come prima" \
			and sc.colori["col_a"].color.to_html() == MenuGioco.ORO.to_html(),
		sc.colori["col_a"].color.to_html())

	# 8) tabellone: elenco immagini, numeri, anteprima
	var doc4 := _nuovo_doc()
	doc4.immagini = {"Fondo": {"json": {"import_path": "Fondo.png"}, "file": "Fondo.png"}}
	amb.documento = doc4
	g.apri(doc4, "gioco")
	await get_tree().process_frame
	_prova("8a) elenco immagini: prima «Nessuna» e poi quelle del tavolo",
		sc.tab_immagine != null and sc.tab_immagine.item_count == 2 \
			and sc.tab_immagine.get_item_text(0) == "Nessuna" \
			and sc.tab_immagine.get_item_text(1) == "Fondo",
		"%s" % str(sc.tab_immagine.item_count if sc.tab_immagine != null else -1))
	# SpinBox con passo 1 arrotonda i valori di partenza (12.5 → 13, 84.375 → 84); il documento resta vuoto
	_prova("8b) i quattro numeri partono dalla posizione di oggi (arrotondata al passo 1)",
		sc.tab_numeri.size() == 4 and float((sc.tab_numeri["tab_x"] as SpinBox).value) == 20.0 \
			and float((sc.tab_numeri["tab_y"] as SpinBox).value) == roundf(12.5) \
			and float((sc.tab_numeri["tab_largo"] as SpinBox).value) == 60.0 \
			and float((sc.tab_numeri["tab_alto"] as SpinBox).value) == roundf(84.375) \
			and doc4.gioco.is_empty(),
		"%.3f %.3f %.3f %.3f" % [float((sc.tab_numeri["tab_x"] as SpinBox).value),
			float((sc.tab_numeri["tab_y"] as SpinBox).value),
			float((sc.tab_numeri["tab_largo"] as SpinBox).value),
			float((sc.tab_numeri["tab_alto"] as SpinBox).value)])
	_prova("8c) anteprima larga 360",
		sc.tab_anteprima != null and absf(sc.tab_anteprima.custom_minimum_size.x - 360.0) <= 0.01,
		str(sc.tab_anteprima.custom_minimum_size if sc.tab_anteprima != null else Vector2.ZERO))
	sc.tab_immagine.select(1)
	sc.tab_immagine.item_selected.emit(1)
	_prova("8d) scegliere l'immagine la scrive nel documento",
		str(doc4.gioco.get("tab_immagine", "")) == "Fondo", str(doc4.gioco))
	(sc.tab_numeri["tab_x"] as SpinBox).value = 25
	_prova("8e) un numero arriva nel documento",
		absf(float(doc4.gioco.get("tab_x", -1)) - 25.0) <= 0.0001, str(doc4.gioco))
	(sc.tab_numeri["tab_largo"] as SpinBox).value = 90
	_prova("8f) riquadro fuori fascia: errore mostrato e valore torna indietro",
		sc.errore.text != "" and not doc4.gioco.has("tab_largo") \
			and float((sc.tab_numeri["tab_largo"] as SpinBox).value) == 60.0,
		sc.errore.text + " | " + str(doc4.gioco))
	(sc.tab_numeri["tab_alto"] as SpinBox).value = 40
	_prova("8g) numero buono dopo l'errore",
		absf(float(doc4.gioco.get("tab_alto", -1)) - 40.0) <= 0.0001, str(doc4.gioco))
	var passi8: int = doc4._passi.size()
	sc.tab_prima.pressed.emit()
	await get_tree().process_frame
	_prova("8h) «Come prima» toglie i campi del tabellone in un passo",
		not doc4.gioco.has("tab_immagine") and not doc4.gioco.has("tab_x") \
			and not doc4.gioco.has("tab_alto") and doc4._passi.size() == passi8 + 1,
		"%s | passi %d→%d" % [str(doc4.gioco), passi8, doc4._passi.size()])
	_prova("8i) dopo «Come prima» i numeri tornano alla posizione di oggi",
		float((sc.tab_numeri["tab_x"] as SpinBox).value) == 20.0 \
			and sc.tab_immagine.selected == 0, str(doc4.gioco))
	# 8s) ME2d: sezione «Sfondo dietro al tavolo»
	_prova("8j) sfondo: elenco immagini, prima «Nessuno» e poi quelle del tavolo",
		sc.sfondo_immagine != null and sc.sfondo_immagine.item_count == 2 \
			and sc.sfondo_immagine.get_item_text(0) == "Nessuno" \
			and sc.sfondo_immagine.get_item_text(1) == "Fondo",
		str(sc.sfondo_immagine.item_count if sc.sfondo_immagine != null else -1))
	_prova("8k) sfondo: anteprima larga 360",
		sc.sfondo_anteprima != null and absf(sc.sfondo_anteprima.custom_minimum_size.x - 360.0) <= 0.01,
		str(sc.sfondo_anteprima.custom_minimum_size if sc.sfondo_anteprima != null else Vector2.ZERO))
	_prova("8l) sfondo: nota 16:9 e avviso nascosto con immagini",
		sc.sfondo_nota != null \
			and sc.sfondo_nota.text == "Meglio un'immagine larga (16:9): riempie i lati sugli schermi orizzontali." \
			and sc.sfondo_avviso != null and not sc.sfondo_avviso.visible,
		str(sc.sfondo_nota.text if sc.sfondo_nota != null else ""))
	sc.sfondo_immagine.select(1)
	sc.sfondo_immagine.item_selected.emit(1)
	_prova("8m) sfondo: sceglierlo lo scrive nel documento",
		str(doc4.gioco.get("sfondo_immagine", "")) == "Fondo", str(doc4.gioco))
	amb.documento = doc2
	g.apri(doc2, "gioco")
	await get_tree().process_frame
	_prova("8n) senza immagini: «Importa prima un'immagine: Tavolo → Immagini»",
		sc.sfondo_avviso != null and sc.sfondo_avviso.visible \
			and sc.sfondo_avviso.text == "Importa prima un'immagine: Tavolo → Immagini" \
			and sc.sfondo_immagine.item_count == 1 and sc.sfondo_immagine.get_item_text(0) == "Nessuno",
		str(sc.sfondo_avviso.text if sc.sfondo_avviso != null else ""))

	# 7) uscire da un campo senza cambiarlo non crea passi
	var passi7: int = doc2._passi.size()
	sc.titolo.text = "Altro tavolo"
	sc.titolo.focus_exited.emit()
	sc.testi["missioni"].focus_exited.emit()
	(sc.pagine[0]["titolo"] as LineEdit).focus_exited.emit()
	_prova("7) uscire da un campo senza cambiarlo non crea passi",
		doc2._passi.size() == passi7, "%d → %d" % [passi7, doc2._passi.size()])

	# 8) passare a un'altra scheda con un testo a metà lo salva
	g.licenze_scheda.crediti.text = "Crediti a metà"
	g._tabs.current_tab = g.schede["materiale"].get_index()
	_prova("8) passando a un'altra scheda il testo a metà si salva",
		str(doc2.gioco.get("crediti", "")) == "Crediti a metà", str(doc2.gioco))

	# 9) a 900x600 tutto si raggiunge scorrendo
	g._tabs.current_tab = sc.get_index()
	await get_tree().process_frame
	sc.aggiungi.pressed.emit()
	await get_tree().process_frame
	g.size = Vector2i(900, 600)
	await get_tree().process_frame
	await get_tree().process_frame
	var barra: VScrollBar = sc.get_v_scroll_bar()
	var alto_tutto: bool = barra.max_value > sc.size.y
	sc.scroll_vertical = int(barra.max_value)
	await get_tree().process_frame
	var r: Rect2 = sc.aggiungi.get_global_rect()
	var sr: Rect2 = sc.get_global_rect()
	_prova("9) a 900x600 tutto si raggiunge scorrendo",
		alto_tutto and r.position.y >= sr.position.y - 1.0 and r.end.y <= sr.end.y + 1.0,
		"alto=%.0f vista=%.0f barra max=%.0f y=%.0f..%.0f vista y=%.0f..%.0f" % [
			alto_tutto as int, sc.size.y, barra.max_value, r.position.y, r.end.y,
			sr.position.y, sr.end.y])
