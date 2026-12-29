# SPDX-License-Identifier: GPL-3.0-or-later
## ME2b: la scheda Gioco della finestra dei gestori (titolo, colori, regole, missioni, crediti, pagine).
## I campi si scrivono nel documento quando perdono il fuoco (i colori alla chiusura della tavolozza).
@tool
class_name SchedaGiocoPro
extends ScrollContainer

## [campo, nome, trasparenza ammessa]
const COLORI := [
	["col_a", "Principale", false],
	["col_b", "Secondario", false],
	["col_testo", "Testo", false],
	["col_fondo", "Fondo", true],
	["col_pannello", "Pannello", true],
]
## ME2c: colori che il gioco usa quando il campo non è scelto (MenuGioco.ORO / VIOLA, iniziali di MenuComune).
const COLORI_INIZIALI := {
	"col_a": Color(1.0, 0.8, 0.28),
	"col_b": Color(0.58, 0.32, 1.0),
	"col_testo": Color(0.92, 0.94, 1.0),
	"col_fondo": Color(0.02, 0.03, 0.06, 0.9),
	"col_pannello": Color(0.05, 0.06, 0.1, 0.97),
}
const CAMPI_TAB := ["tab_immagine", "tab_x", "tab_y", "tab_largo", "tab_alto"]
## [campo, nome]
const TESTI := [
	["come_si_gioca", "Come si gioca"],
	["missioni", "Missioni"],
	["crediti", "Crediti"],
]
const TESTO_LICENZE := "Le licenze del motore e di Visual Pinball restano sempre nel gioco."
## ME2d: sfondo dietro al tavolo.
const TESTO_NOTA_SFONDO := "Meglio un'immagine larga (16:9): riempie i lati sugli schermi orizzontali."
const TESTO_SENZA_IMMAGINI := "Importa prima un'immagine: Tavolo → Immagini"

var doc = null
var errore: Label = null
var titolo: LineEdit = null
var colori: Dictionary = {}           # campo → ColorPickerButton
var come_prima: Dictionary = {}       # campo → Button
var stato_colori: Dictionary = {}     # campo → Label («come prima» / «scelto»)
var testi: Dictionary = {}            # campo → TextEdit
var pagine: Array = []                # [{nodo, titolo, testo, togli}]
var aggiungi: Button = null           # «Aggiungi una pagina»
var tab_immagine: OptionButton = null
var tab_numeri: Dictionary = {}       # campo → SpinBox
var tab_prima: Button = null
var tab_anteprima: Control = null
var _tab_voci: Array = []
var _anteprima_file := ""
var _anteprima_tex: Texture2D = null
var sfondo_immagine: OptionButton = null
var sfondo_riga: HBoxContainer = null
var sfondo_avviso: Label = null
var sfondo_anteprima: Control = null
var sfondo_nota: Label = null
var _sfondo_voci: Array = []
var _sfondo_file := ""
var _sfondo_tex: Texture2D = null

var _radice: VBoxContainer = null
var _pagine_box: VBoxContainer = null
var _carico := false                  # sto riempiendo i campi: non scrivere

func _ready() -> void:
	if _radice == null:
		costruisci()

func costruisci() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_radice = VBoxContainer.new()
	_radice.name = "Radice"
	_radice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_radice.add_theme_constant_override("separation", 6)
	add_child(_radice)

	errore = Label.new()
	errore.name = "Errore"
	errore.text = ""
	errore.clip_text = true
	errore.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
	_radice.add_child(errore)

	var riga_titolo := HBoxContainer.new()
	riga_titolo.name = "RigaTitolo"
	riga_titolo.add_theme_constant_override("separation", 6)
	_radice.add_child(riga_titolo)
	var et := Label.new()
	et.text = "Titolo"
	riga_titolo.add_child(et)
	titolo = LineEdit.new()
	titolo.name = "Titolo"
	titolo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titolo.placeholder_text = "Vuoto = il titolo di sempre"
	titolo.focus_exited.connect(_su_titolo)
	titolo.text_submitted.connect(func(_t: String) -> void: _su_titolo())
	riga_titolo.add_child(titolo)

	for c in COLORI:
		var campo := str(c[0])
		var riga := HBoxContainer.new()
		riga.name = campo
		riga.add_theme_constant_override("separation", 6)
		_radice.add_child(riga)
		var nome := Label.new()
		nome.text = str(c[1])
		nome.custom_minimum_size = Vector2(110, 0)
		riga.add_child(nome)
		var cb := ColorPickerButton.new()
		cb.name = "Colore"
		cb.custom_minimum_size = Vector2(70, 24)
		cb.edit_alpha = bool(c[2])
		cb.color = COLORI_INIZIALI[campo]
		cb.popup_closed.connect(_su_colore.bind(campo))
		colori[campo] = cb
		riga.add_child(cb)
		var prima := Button.new()
		prima.name = "ComePrima"
		prima.text = "Come prima"
		prima.pressed.connect(_scrivi.bind(campo, ""))
		come_prima[campo] = prima
		riga.add_child(prima)
		var st := Label.new()
		st.name = "Stato"
		st.text = "come prima"
		riga.add_child(st)
		stato_colori[campo] = st

	var et_tab := Label.new()
	et_tab.name = "EtichettaTabellone"
	et_tab.text = "Tabellone"
	_radice.add_child(et_tab)
	var riga_tab_img := HBoxContainer.new()
	riga_tab_img.name = "TabImmagine"
	riga_tab_img.add_theme_constant_override("separation", 6)
	_radice.add_child(riga_tab_img)
	var et_timg := Label.new()
	et_timg.text = "Immagine"
	et_timg.custom_minimum_size = Vector2(110, 0)
	riga_tab_img.add_child(et_timg)
	tab_immagine = OptionButton.new()
	tab_immagine.name = "Immagine"
	tab_immagine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_immagine.add_item("Nessuna")
	tab_immagine.item_selected.connect(_su_tab_immagine)
	riga_tab_img.add_child(tab_immagine)
	var riga_tab_num := HBoxContainer.new()
	riga_tab_num.name = "TabNumeri"
	riga_tab_num.add_theme_constant_override("separation", 6)
	_radice.add_child(riga_tab_num)
	var nomi_tab := {"tab_x": "Sinistra", "tab_y": "Alto", "tab_largo": "Larghezza", "tab_alto": "Altezza"}
	for campo in ["tab_x", "tab_y", "tab_largo", "tab_alto"]:
		var ltab := Label.new()
		ltab.text = str(nomi_tab[campo])
		riga_tab_num.add_child(ltab)
		var sb := SpinBox.new()
		sb.name = campo
		sb.min_value = 0
		sb.max_value = 100
		sb.step = 1
		sb.rounded = false
		sb.value = float(DocumentoPro.TAB_PRECEDENTE[campo])
		sb.custom_minimum_size = Vector2(70, 0)
		sb.value_changed.connect(_su_tab_numero.bind(campo))
		tab_numeri[campo] = sb
		riga_tab_num.add_child(sb)
	tab_prima = Button.new()
	tab_prima.name = "TabComePrima"
	tab_prima.text = "Come prima"
	tab_prima.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tab_prima.pressed.connect(_su_tab_prima)
	_radice.add_child(tab_prima)
	tab_anteprima = Control.new()
	tab_anteprima.name = "AnteprimaTabellone"
	tab_anteprima.custom_minimum_size = Vector2(360, 360.0 * 9.0 / 16.0)
	tab_anteprima.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tab_anteprima.clip_contents = true
	tab_anteprima.draw.connect(_disegna_tabellone)
	_radice.add_child(tab_anteprima)

	var et_sfondo := Label.new()
	et_sfondo.name = "EtichettaSfondo"
	et_sfondo.text = "Sfondo dietro al tavolo"
	_radice.add_child(et_sfondo)
	sfondo_riga = HBoxContainer.new()
	sfondo_riga.name = "SfondoImmagine"
	sfondo_riga.add_theme_constant_override("separation", 6)
	_radice.add_child(sfondo_riga)
	var et_simg := Label.new()
	et_simg.text = "Immagine"
	et_simg.custom_minimum_size = Vector2(110, 0)
	sfondo_riga.add_child(et_simg)
	sfondo_immagine = OptionButton.new()
	sfondo_immagine.name = "Immagine"
	sfondo_immagine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfondo_immagine.add_item("Nessuno")
	sfondo_immagine.item_selected.connect(_su_sfondo_immagine)
	sfondo_riga.add_child(sfondo_immagine)
	sfondo_avviso = Label.new()
	sfondo_avviso.name = "AvvisoSfondo"
	sfondo_avviso.text = TESTO_SENZA_IMMAGINI
	_radice.add_child(sfondo_avviso)
	sfondo_anteprima = Control.new()
	sfondo_anteprima.name = "AnteprimaFondo"
	sfondo_anteprima.custom_minimum_size = Vector2(360, 360.0 * 9.0 / 16.0)
	sfondo_anteprima.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sfondo_anteprima.clip_contents = true
	sfondo_anteprima.draw.connect(_disegna_sfondo)
	_radice.add_child(sfondo_anteprima)
	sfondo_nota = Label.new()
	sfondo_nota.name = "NotaSfondo"
	sfondo_nota.text = TESTO_NOTA_SFONDO
	_radice.add_child(sfondo_nota)

	for c in TESTI:
		var campo := str(c[0])
		var et2 := Label.new()
		et2.text = str(c[1])
		_radice.add_child(et2)
		var te := TextEdit.new()
		te.name = campo
		te.custom_minimum_size = Vector2(0, 110)
		te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		te.placeholder_text = "Vuoto = il testo di sempre"
		te.focus_exited.connect(_su_testo.bind(campo))
		testi[campo] = te
		_radice.add_child(te)
		if campo == "crediti":
			var lic := Label.new()
			lic.name = "Licenze"
			lic.text = TESTO_LICENZE
			_radice.add_child(lic)

	var et_p := Label.new()
	et_p.name = "EtichettaPagine"
	et_p.text = "Pagine in più"
	_radice.add_child(et_p)
	_pagine_box = VBoxContainer.new()
	_pagine_box.name = "Pagine"
	_pagine_box.add_theme_constant_override("separation", 6)
	_radice.add_child(_pagine_box)
	aggiungi = Button.new()
	aggiungi.name = "AggiungiPagina"
	aggiungi.text = "Aggiungi una pagina"
	aggiungi.pressed.connect(_su_aggiungi_pagina)
	_radice.add_child(aggiungi)

# ---------------------------------------------------------------- documento

func imposta_documento(d) -> void:
	if _radice == null:
		costruisci()
	if doc != null and doc != d:
		consegna()
	if doc != null and doc != d and (doc as Object).cambiato.is_connected(_su_cambiato):
		doc.cambiato.disconnect(_su_cambiato)
	doc = d
	if doc != null and not (doc as Object).cambiato.is_connected(_su_cambiato):
		doc.cambiato.connect(_su_cambiato)
	aggiorna()

func _su_cambiato(_nomi: Array) -> void:
	aggiorna()

func _gioco() -> Dictionary:
	if doc == null or not (doc.gioco is Dictionary):
		return {}
	return doc.gioco

## Riporta nei campi ciò che dice il documento. Il campo che si sta scrivendo (col fuoco) non si tocca.
func aggiorna(forza := false) -> void:
	if doc == null or titolo == null:
		return
	_carico = true
	var g := _gioco()
	var vt := str(g.get("titolo", ""))
	if titolo.text != vt and (forza or not titolo.has_focus()):
		titolo.text = vt
	for c in COLORI:
		var campo := str(c[0])
		var cb: ColorPickerButton = colori.get(campo)
		if cb == null:
			continue
		var s := str(g.get(campo, ""))
		var pieno := s != "" and Color.html_is_valid(s)
		if pieno:
			var col := Color.html(s)
			if cb.color.to_html() != col.to_html():
				cb.color = col
			cb.set_meta("gioco_pieno", true)
		else:
			if cb.has_meta("gioco_pieno"):
				cb.remove_meta("gioco_pieno")
			var iniz := COLORI_INIZIALI[campo] as Color
			if cb.color.to_html() != iniz.to_html():
				cb.color = iniz
		var st: Label = stato_colori.get(campo)
		if st != null:
			st.text = "scelto" if pieno else "come prima"
	for c in TESTI:
		var campo := str(c[0])
		var te: TextEdit = testi.get(campo)
		if te == null:
			continue
		var v := str(g.get(campo, ""))
		if te.text != v and (forza or not te.has_focus()):
			te.text = v
	var pp: Array = g.get("pagine", []) if g.get("pagine") is Array else []
	if pagine.size() != pp.size():
		_rifai_pagine(pp)
	else:
		for i in pp.size():
			var e: Dictionary = pp[i] if pp[i] is Dictionary else {}
			var w: Dictionary = pagine[i]
			var le: LineEdit = w["titolo"]
			var te2: TextEdit = w["testo"]
			var vp := str(e.get("titolo", ""))
			var vx := str(e.get("testo", ""))
			if le.text != vp and (forza or not le.has_focus()):
				le.text = vp
			if te2.text != vx and (forza or not te2.has_focus()):
				te2.text = vx
	# tabellone: elenco immagini, numeri, anteprima
	var chiavi: Array = []
	if doc.immagini is Dictionary:
		chiavi = (doc.immagini as Dictionary).keys()
	chiavi.sort()
	var voci: Array = [""]
	voci.append_array(chiavi)
	if voci != _tab_voci and tab_immagine != null:
		_tab_voci = voci
		tab_immagine.clear()
		tab_immagine.add_item("Nessuna")
		for k in chiavi:
			tab_immagine.add_item(str(k))
	var sel := str(g.get("tab_immagine", ""))
	var sel_i := 0
	for i in voci.size():
		if str(voci[i]) == sel:
			sel_i = i
			break
	if tab_immagine != null and tab_immagine.selected != sel_i:
		tab_immagine.select(sel_i)
	for campo in tab_numeri:
		var sb: SpinBox = tab_numeri[campo]
		var vn := float(g.get(campo, DocumentoPro.TAB_PRECEDENTE[campo]))
		if sb.value != vn:
			sb.value = vn
	if tab_anteprima != null:
		tab_anteprima.queue_redraw()
	# ME2d: sfondo dietro al tavolo
	var sel_sf := str(g.get("sfondo_immagine", ""))
	if voci != _sfondo_voci and sfondo_immagine != null:
		_sfondo_voci = voci
		sfondo_immagine.clear()
		sfondo_immagine.add_item("Nessuno")
		for k in chiavi:
			sfondo_immagine.add_item(str(k))
	var sel_sf_i := 0
	for i in voci.size():
		if str(voci[i]) == sel_sf:
			sel_sf_i = i
			break
	if sfondo_immagine != null and sfondo_immagine.selected != sel_sf_i:
		sfondo_immagine.select(sel_sf_i)
	var senza_immagini := chiavi.is_empty()
	if sfondo_avviso != null:
		sfondo_avviso.visible = senza_immagini
	if sfondo_riga != null:
		sfondo_riga.visible = not senza_immagini
	if sfondo_anteprima != null:
		sfondo_anteprima.visible = not senza_immagini
		sfondo_anteprima.queue_redraw()
	if sfondo_nota != null:
		sfondo_nota.visible = not senza_immagini
	_carico = false

func _rifai_pagine(pp: Array) -> void:
	for w in pagine:
		var n = w.get("nodo")
		if n != null and is_instance_valid(n):
			_pagine_box.remove_child(n)
			n.queue_free()
	pagine = []
	for i in pp.size():
		var e: Dictionary = pp[i] if pp[i] is Dictionary else {}
		pagine.append(_nuova_pagina(i, str(e.get("titolo", "")), str(e.get("testo", ""))))

func _nuova_pagina(i: int, t: String, x: String) -> Dictionary:
	var riga := VBoxContainer.new()
	riga.name = "Pagina%d" % (i + 1)
	riga.add_theme_constant_override("separation", 2)
	var alto := HBoxContainer.new()
	alto.add_theme_constant_override("separation", 6)
	riga.add_child(alto)
	var le := LineEdit.new()
	le.name = "TitoloPagina"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.placeholder_text = "Titolo (vuoto = «Pagina %d»)" % (i + 1)
	le.text = t
	le.focus_exited.connect(_su_pagina.bind(i))
	alto.add_child(le)
	var togli := Button.new()
	togli.name = "Togli"
	togli.text = "Togli"
	togli.pressed.connect(_su_togli_pagina.bind(i))
	alto.add_child(togli)
	var te := TextEdit.new()
	te.name = "TestoPagina"
	te.custom_minimum_size = Vector2(0, 110)
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.placeholder_text = "Vuoto = il testo di sempre"
	te.text = x
	te.focus_exited.connect(_su_pagina.bind(i))
	riga.add_child(te)
	_pagine_box.add_child(riga)
	return {"nodo": riga, "titolo": le, "testo": te, "togli": togli}

func _pagine_doc() -> Array:
	var out: Array = []
	for e in _gioco().get("pagine", []):
		if e is Dictionary:
			out.append({"titolo": str(e.get("titolo", "")), "testo": str(e.get("testo", ""))})
		else:
			out.append({"titolo": "", "testo": ""})
	return out

## Scrive un campo nel documento; un errore si mostra in rosso e i campi tornano ai valori del documento.
func _scrivi(campo: String, valore) -> void:
	if doc == null:
		return
	var e: String = doc.imposta_gioco(campo, valore)
	if errore != null:
		errore.text = e
	if e != "":
		aggiorna(true)

## Consegna al documento il campo che si sta scrivendo (cambio scheda, chiusura, cambio documento).
func consegna() -> void:
	if doc == null or titolo == null:
		return
	var g := _gioco()
	var t := titolo.text
	var testi_s: Dictionary = {}
	for c in TESTI:
		var te: TextEdit = testi.get(str(c[0]))
		if te != null:
			testi_s[str(c[0])] = te.text
	var pp := _pagine_doc()
	var pp_cambiato := false
	for i in pp.size():
		if i >= pagine.size():
			break
		var w: Dictionary = pagine[i]
		var nt := str((w["titolo"] as LineEdit).text)
		var nx := str((w["testo"] as TextEdit).text)
		if pp[i]["titolo"] != nt or pp[i]["testo"] != nx:
			pp[i] = {"titolo": nt, "testo": nx}
			pp_cambiato = true
	if t != str(g.get("titolo", "")):
		_scrivi("titolo", t)
	for campo in testi_s:
		if str(testi_s[campo]) != str(_gioco().get(campo, "")):
			_scrivi(campo, str(testi_s[campo]))
	if pp_cambiato:
		_scrivi("pagine", pp)

# ---------------------------------------------------------------- campi

func _su_titolo() -> void:
	if _carico or doc == null or titolo == null:
		return
	if titolo.text != str(_gioco().get("titolo", "")):
		_scrivi("titolo", titolo.text)

func _su_testo(campo: String) -> void:
	if _carico or doc == null:
		return
	var te: TextEdit = testi.get(campo)
	if te == null:
		return
	if te.text != str(_gioco().get(campo, "")):
		_scrivi(campo, te.text)

func _su_tab_immagine(idx: int) -> void:
	if _carico or doc == null or tab_immagine == null:
		return
	var nome := "" if idx <= 0 else tab_immagine.get_item_text(idx)
	if nome == str(_gioco().get("tab_immagine", "")):
		return
	_scrivi("tab_immagine", nome)

func _su_tab_numero(valore: float, campo: String) -> void:
	if _carico or doc == null:
		return
	var g := _gioco()
	if g.has(campo) and float(g[campo]) == valore:
		return
	if not g.has(campo) and valore == float(DocumentoPro.TAB_PRECEDENTE[campo]):
		return
	_scrivi(campo, valore)

func _su_tab_prima() -> void:
	if _carico or doc == null:
		return
	var g := _gioco()
	var c_e := false
	for campo in CAMPI_TAB:
		if g.has(campo):
			c_e = true
	if not c_e:
		return
	doc.inizia_gruppo()
	for campo in CAMPI_TAB:
		if g.has(campo):
			_scrivi(campo, "")
	doc.fine_gruppo()

func _tab_immagine_scelta() -> String:
	var g := _gioco()
	var nome := str(g.get("tab_immagine", ""))
	if nome == "" or doc == null or not (doc.immagini is Dictionary) or not (doc.immagini as Dictionary).has(nome):
		return ""
	return str(doc._percorso_file_risorsa("immagine", (doc.immagini as Dictionary)[nome]))

## Anteprima del tabellone: schermo largo 360, fascia in alto con l'immagine e riquadro dei punti.
func _disegna_tabellone() -> void:
	if tab_anteprima == null:
		return
	var r := Rect2(Vector2.ZERO, tab_anteprima.size)
	tab_anteprima.draw_rect(r, Color(0.05, 0.06, 0.1))
	var fascia := CameraPro.FASCIA_ALTO
	var rf := Rect2(0.0, 0.0, r.size.x, r.size.y * fascia)
	tab_anteprima.draw_rect(rf, Color(0.12, 0.14, 0.2))
	var src := _tab_immagine_scelta()
	if src != _anteprima_file:
		_anteprima_file = src
		_anteprima_tex = null
		if src != "" and FileAccess.file_exists(src):
			var im := Image.load_from_file(src)
			if im != null:
				_anteprima_tex = ImageTexture.create_from_image(im)
	if _anteprima_tex != null:
		tab_anteprima.draw_texture_rect(_anteprima_tex, rf, false)
	var g := _gioco()
	var x := float(g.get("tab_x", DocumentoPro.TAB_PRECEDENTE["tab_x"]))
	var y := float(g.get("tab_y", DocumentoPro.TAB_PRECEDENTE["tab_y"]))
	var l := float(g.get("tab_largo", DocumentoPro.TAB_PRECEDENTE["tab_largo"]))
	var a := float(g.get("tab_alto", DocumentoPro.TAB_PRECEDENTE["tab_alto"]))
	var rp := Rect2(r.size.x * x / 100.0, r.size.y * fascia * y / 100.0,
		r.size.x * l / 100.0, r.size.y * fascia * a / 100.0)
	tab_anteprima.draw_rect(rp, Color(1.0, 0.8, 0.28), false, 2.0)

func _su_sfondo_immagine(idx: int) -> void:
	if _carico or doc == null or sfondo_immagine == null:
		return
	var nome := "" if idx <= 0 else sfondo_immagine.get_item_text(idx)
	if nome == str(_gioco().get("sfondo_immagine", "")):
		return
	_scrivi("sfondo_immagine", nome)

func _sfondo_immagine_scelta() -> String:
	var g := _gioco()
	var nome := str(g.get("sfondo_immagine", ""))
	if nome == "" or doc == null or not (doc.immagini is Dictionary) or not (doc.immagini as Dictionary).has(nome):
		return ""
	return str(doc._percorso_file_risorsa("immagine", (doc.immagini as Dictionary)[nome]))

## Anteprima dello sfondo: schermo largo 360, immagine centrata e alta quanto il tavolo, riquadro del tavolo al centro.
func _disegna_sfondo() -> void:
	if sfondo_anteprima == null:
		return
	var r := Rect2(Vector2.ZERO, sfondo_anteprima.size)
	sfondo_anteprima.draw_rect(r, Color(0.05, 0.06, 0.1))
	var h_tavolo := r.size.y * 0.8
	var w_tavolo := h_tavolo * 0.5
	var rt := Rect2(r.size.x * 0.5 - w_tavolo * 0.5, r.size.y * 0.5 - h_tavolo * 0.5, w_tavolo, h_tavolo)
	var src := _sfondo_immagine_scelta()
	if src != _sfondo_file:
		_sfondo_file = src
		_sfondo_tex = null
		if src != "" and FileAccess.file_exists(src):
			var im := Image.load_from_file(src)
			if im != null:
				_sfondo_tex = ImageTexture.create_from_image(im)
	if _sfondo_tex != null and _sfondo_tex.get_height() > 0:
		var scala := h_tavolo / float(_sfondo_tex.get_height())
		var dim := Vector2(float(_sfondo_tex.get_width()) * scala, h_tavolo)
		sfondo_anteprima.draw_texture_rect(_sfondo_tex,
			Rect2(r.size.x * 0.5 - dim.x * 0.5, r.size.y * 0.5 - dim.y * 0.5, dim.x, dim.y), false)
	sfondo_anteprima.draw_rect(rt, Color(1.0, 0.8, 0.28), false, 2.0)

func _su_colore(campo: String) -> void:
	if _carico or doc == null:
		return
	var cb: ColorPickerButton = colori.get(campo)
	if cb == null:
		return
	var vecchio := str(_gioco().get(campo, ""))
	var uguale := vecchio != "" and Color.html_is_valid(vecchio) \
		and Color.html(vecchio).to_html() == cb.color.to_html()
	if not uguale:
		_scrivi(campo, "#" + cb.color.to_html())

func _su_pagina(i: int) -> void:
	if _carico or doc == null or i < 0 or i >= pagine.size():
		return
	var p := _pagine_doc()
	if i >= p.size():
		return
	var w: Dictionary = pagine[i]
	var nt := str((w["titolo"] as LineEdit).text)
	var nx := str((w["testo"] as TextEdit).text)
	if p[i]["titolo"] == nt and p[i]["testo"] == nx:
		return
	p[i] = {"titolo": nt, "testo": nx}
	_scrivi("pagine", p)

func _su_aggiungi_pagina() -> void:
	call_deferred("_aggiungi_pagina")

func _aggiungi_pagina() -> void:
	if doc == null:
		return
	var p := _pagine_doc()
	p.append({"titolo": "", "testo": ""})
	_scrivi("pagine", p)

func _su_togli_pagina(i: int) -> void:
	call_deferred("_togli_pagina", i)

func _togli_pagina(i: int) -> void:
	if doc == null:
		return
	var p := _pagine_doc()
	if i < 0 or i >= p.size():
		return
	p.remove_at(i)
	_scrivi("pagine", p)
