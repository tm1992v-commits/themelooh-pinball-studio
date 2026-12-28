# SPDX-License-Identifier: GPL-3.0-or-later
## MP18d: la scheda Script della finestra dei gestori.
## A sinistra lo script (numeri di riga, colori, Trova), a destra i pezzi da inserire col doppio clic.
@tool
class_name SchedaScriptPro
extends VBoxContainer

const PAROLE := [
	"and", "as", "byref", "byval", "call", "case", "class", "const", "dim", "do", "each", "else",
	"elseif", "end", "enum", "eqv", "erase", "error", "event", "exit", "false", "for", "function",
	"get", "if", "imp", "implements", "in", "is", "let", "loop", "mod", "new", "next", "not",
	"nothing", "null", "on", "option", "optional", "or", "preserve", "private", "property", "public",
	"raiseevent", "redim", "rem", "resume", "select", "set", "stop", "sub", "then", "to", "true",
	"until", "wend", "while", "with", "xor",
]

var doc = null
var codice: CodeEdit = null
var pezzi: ItemList = null
var trova: LineEdit = null

var _toccato := false                 # l'utente ha scritto: c'è da consegnare
var _letto := ""                      # l'ultimo doc.script_vbs letto o consegnato
var _crlf := false                    # il documento usa \r\n
var _mostrati: Array = []             # pezzi già messi nell'elenco

func _ready() -> void:
	if codice == null:
		costruisci()

func costruisci() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	var riga_trova := HBoxContainer.new()
	riga_trova.add_theme_constant_override("separation", 6)
	add_child(riga_trova)
	var et := Label.new()
	et.text = "Trova"
	riga_trova.add_child(et)
	trova = LineEdit.new()
	trova.name = "Trova"
	trova.placeholder_text = "Trova nel testo (Invio = prossimo)"
	trova.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trova.text_submitted.connect(func(_t: String): trova_prossimo())
	riga_trova.add_child(trova)
	var colonne := HBoxContainer.new()
	colonne.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_theme_constant_override("separation", 6)
	add_child(colonne)
	codice = CodeEdit.new()
	codice.name = "Codice"
	codice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codice.set_draw_line_numbers(true)
	codice.syntax_highlighter = _crea_colori()
	codice.text_changed.connect(func(): _toccato = true)
	colonne.add_child(codice)
	pezzi = ItemList.new()
	pezzi.name = "Pezzi"
	pezzi.custom_minimum_size = Vector2(200, 0)
	pezzi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pezzi.item_activated.connect(_su_pezzo)
	colonne.add_child(pezzi)

## Colori di VBScript: parole chiave, testi tra virgolette, commenti con l'apostrofo.
func _crea_colori() -> CodeHighlighter:
	var c := CodeHighlighter.new()
	var col_parola := Color(0.35, 0.6, 0.95)
	for w in PAROLE:
		c.add_keyword_color(w, col_parola)
		c.add_keyword_color(w.capitalize(), col_parola)
		c.add_keyword_color(w.to_upper(), col_parola)
	c.add_color_region("\"", "\"", Color(0.85, 0.65, 0.35), false)
	c.add_color_region("'", "", Color(0.45, 0.7, 0.45), true)
	c.symbol_color = Color(0.75, 0.78, 0.82)
	c.function_color = Color(0.86, 0.86, 0.70)
	c.member_variable_color = Color(0.70, 0.82, 0.90)
	c.number_color = Color(0.71, 0.81, 0.66)
	return c

## Mostra il documento dato e si rilegge ai suoi cambi (Annulla, Apri).
func imposta_documento(d) -> void:
	if codice == null:
		costruisci()
	if doc != null and doc != d:
		consegna()
	if doc != null and doc != d and (doc as Object).cambiato.is_connected(_su_cambiato):
		doc.cambiato.disconnect(_su_cambiato)
	doc = d
	if doc != null and not (doc as Object).cambiato.is_connected(_su_cambiato):
		doc.cambiato.connect(_su_cambiato)
	aggiorna_pezzi()
	_rileggi()

func _su_cambiato(_nomi: Array) -> void:
	aggiorna_pezzi()
	if doc == null:
		return
	if str(doc.script_vbs) != _letto:
		_rileggi()

## Riporta nel testo ciò che dice il documento, solo se è diverso.
func _rileggi() -> void:
	if doc == null or codice == null:
		return
	var t := str(doc.script_vbs)
	_letto = t
	_crlf = t.contains("\r\n")
	var n := t.replace("\r\n", "\n")
	if codice.text == n:
		return
	codice.text = n
	_toccato = false

func aggiorna_pezzi() -> void:
	if pezzi == null:
		return
	var nomi: Array = doc.ordine if doc != null else []
	if nomi == _mostrati:
		return
	_mostrati = nomi.duplicate()
	pezzi.clear()
	for n in nomi:
		pezzi.add_item(str(n))

## Scrive nel documento lo script scritto dall'utente (rimettendo i \r\n di prima).
func consegna() -> void:
	if doc == null or codice == null or not _toccato:
		return
	_toccato = false
	var t := codice.text
	if _crlf:
		t = t.replace("\n", "\r\n")
	_letto = t           # prima di imposta_script, che manda subito «cambiato»
	doc.imposta_script(t)

func _su_pezzo(i: int) -> void:
	if doc == null or codice == null or i < 0 or i >= doc.ordine.size():
		return
	var nome := str(doc.ordine[i])
	if nome == "":
		return
	codice.insert_text_at_caret(nome)
	_toccato = true
	codice.grab_focus()

## Invio nella casella Trova: va al prossimo pezzo di testo uguale.
func trova_prossimo() -> void:
	if trova == null or codice == null:
		return
	var t := trova.text
	if t == "":
		return
	var p := codice.search(t, 0, codice.get_caret_line(), codice.get_caret_column())
	if p.x < 0:
		p = codice.search(t, 0, 0, 0)
	if p.x < 0:
		return
	codice.select(p.x, p.y, p.x, p.y + t.length())
	codice.set_caret_line(p.x)
	codice.set_caret_column(p.y + t.length())
	codice.center_viewport_to_caret()
