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

const PAROLE_GD := [
	"and", "as", "await", "break", "const", "continue", "elif", "else", "enum", "false", "for",
	"func", "if", "in", "is", "match", "not", "null", "or", "pass", "return", "self", "static",
	"true", "var", "while",
]
const AIUTI_GD := ["pezzo", "suona", "ferma_suono", "palline", "tempo", "caso", "scrivi"]
const MotoreGD := preload("res://addons/themelooh_pinball_studio/motore_vpx/motore_script_gd.gd")
const PezzoGD := preload("res://addons/themelooh_pinball_studio/motore_vpx/pezzo_gd.gd")

var doc = null
var codice: CodeEdit = null
var pezzi: ItemList = null
var trova: LineEdit = null
var lingua: OptionButton = null
var errore: Label = null

var _toccato := false                 # l'utente ha scritto: c'è da consegnare
var _letto := ""                      # l'ultimo doc.script() letto o consegnato
var _crlf := false                    # il documento usa \r\n
var _mostrati: Array = []             # pezzi già messi nell'elenco
var _lingua := ""                     # lingua mostrata: "vbs" o "gd"
var _timer_errore: Timer = null
var _motore_controllo = null
var _metodi_pezzo: Array = []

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
	lingua = OptionButton.new()
	lingua.name = "Lingua"
	lingua.add_item("VBScript")
	lingua.add_item("GDScript")
	lingua.item_selected.connect(_su_lingua)
	riga_trova.add_child(lingua)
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
	codice.indent_use_spaces = false
	codice.text_changed.connect(_su_testo)
	codice.code_completion_requested.connect(_su_completamento)
	colonne.add_child(codice)
	pezzi = ItemList.new()
	pezzi.name = "Pezzi"
	pezzi.custom_minimum_size = Vector2(200, 0)
	pezzi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pezzi.item_activated.connect(_su_pezzo)
	colonne.add_child(pezzi)
	errore = Label.new()
	errore.name = "Errore"
	errore.text = ""
	add_child(errore)
	_timer_errore = Timer.new()
	_timer_errore.one_shot = true
	_timer_errore.wait_time = 0.8
	_timer_errore.timeout.connect(_aggiorna_errore)
	add_child(_timer_errore)
	_imposta_lingua("vbs")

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

## Colori di GDScript: parole chiave, testi fra virgolette, commenti con #.
func _crea_colori_gd() -> CodeHighlighter:
	var c := CodeHighlighter.new()
	var col_parola := Color(0.35, 0.6, 0.95)
	for w in PAROLE_GD:
		c.add_keyword_color(w, col_parola)
	c.add_color_region("\"", "\"", Color(0.85, 0.65, 0.35), false)
	c.add_color_region("#", "", Color(0.45, 0.7, 0.45), true)
	c.symbol_color = Color(0.75, 0.78, 0.82)
	c.function_color = Color(0.86, 0.86, 0.70)
	c.member_variable_color = Color(0.70, 0.82, 0.90)
	c.number_color = Color(0.71, 0.81, 0.66)
	return c

func _lingua_doc() -> String:
	if doc == null:
		return "vbs"
	return "gd" if str(doc.lingua_script) == "gd" else "vbs"

## Mostra la lingua scelta: colori, completamento, rientro con TAB.
func _imposta_lingua(l: String) -> void:
	var lin := "gd" if l == "gd" else "vbs"
	if lin == _lingua:
		return
	_lingua = lin
	if lingua != null:
		lingua.select(1 if lin == "gd" else 0)
	if codice != null:
		codice.syntax_highlighter = _crea_colori_gd() if lin == "gd" else _crea_colori()
		codice.code_completion_enabled = lin == "gd"
		codice.indent_use_spaces = false
	_aggiorna_errore()

func _su_lingua(idx: int) -> void:
	if doc == null:
		return
	consegna()
	doc.imposta_lingua_script("gd" if idx == 1 else "vbs")

func _su_testo() -> void:
	_toccato = true
	if _lingua == "gd":
		if _timer_errore != null:
			_timer_errore.start()
	elif errore != null:
		errore.text = ""

## Dopo 0,8 secondi senza battute controlla il GDScript e mostra il primo errore.
func _aggiorna_errore() -> void:
	if errore == null:
		return
	if _lingua != "gd" or doc == null or codice == null:
		errore.text = ""
		return
	if _motore_controllo == null:
		_motore_controllo = MotoreGD.new()
	var e: String = str(_motore_controllo.controlla(codice.text, doc.ordine + doc.ordine_collezioni))
	if e != "":
		e = e.split(" | ")[0]
	errore.text = e

func _metodi_di_pezzo() -> Array:
	if _metodi_pezzo.is_empty():
		var pz = PezzoGD.new(Callable(), 0)
		for m in pz.get_method_list():
			var n := str(m.get("name", ""))
			if n != "":
				var c := n.unicode_at(0)
				if c >= 65 and c <= 90:
					_metodi_pezzo.append(n)
	return _metodi_pezzo

## Completamento GDScript: pezzi e aiuti, oppure dopo un punto i metodi dei pezzi.
func _su_completamento() -> void:
	if codice == null or _lingua != "gd":
		return
	var riga := codice.get_line(codice.get_caret_line())
	var fine := mini(codice.get_caret_column(), riga.length())
	var inizio := fine
	while inizio > 0 and _e_ident(riga[inizio - 1]):
		inizio -= 1
	var prefisso := riga.substr(inizio, fine - inizio).to_lower()
	var dopo_punto := inizio > 0 and riga[inizio - 1] == "."
	var nomi: Array = []
	if dopo_punto:
		nomi = _metodi_di_pezzo()
	else:
		if doc != null:
			nomi = doc.ordine.duplicate()
		nomi.append_array(AIUTI_GD)
	for n in nomi:
		var sn := str(n)
		if sn == "" or not sn.to_lower().begins_with(prefisso):
			continue
		var tipo := CodeEdit.KIND_FUNCTION if (dopo_punto or AIUTI_GD.has(sn)) else CodeEdit.KIND_VARIABLE
		codice.add_code_completion_option(tipo, sn, sn)
	codice.update_code_completion_options(true)

func _e_ident(ch: String) -> bool:
	if ch == "_":
		return true
	var c := ch.unicode_at(0)
	return c >= 48 and c <= 57 or c >= 65 and c <= 90 or c >= 97 and c <= 122 or c == 95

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
	if str(doc.script()) != _letto or _lingua_doc() != _lingua:
		_rileggi()

## Riporta nel testo ciò che dice il documento, solo se è diverso.
func _rileggi() -> void:
	if doc == null or codice == null:
		return
	var t := str(doc.script())
	_letto = t
	_crlf = t.contains("\r\n")
	var n := t.replace("\r\n", "\n")
	if codice.text != n:
		codice.text = n
		_toccato = false
	_imposta_lingua(_lingua_doc())
	_aggiorna_errore()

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
