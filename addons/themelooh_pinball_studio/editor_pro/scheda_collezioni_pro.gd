# SPDX-License-Identifier: GPL-3.0-or-later
## MP18b: la scheda Collezioni della finestra dei gestori.
## A sinistra le collezioni, in mezzo i membri nell'ordine vero, a destra i pezzi fuori.
@tool
class_name SchedaCollezioniPro
extends HBoxContainer

const CASI := [
	["fire_events", "Avvisa lo script"],
	["stop_single_events", "Ferma i singoli avvisi"],
	["group_elements", "Seleziona insieme"],
]

var doc = null
var collezione := ""                  # nome vero della collezione scelta
var elenco: ItemList = null
var dentro: ItemList = null
var fuori: ItemList = null
var cerca: LineEdit = null
var nome_nuovo: LineEdit = null
var caselle: Dictionary = {}          # chiave → CheckBox
var azioni: Dictionary = {}           # nome → Button
var rinnovi: int = 0

var _dentro: Array = []               # nomi dei membri, nell'ordine vero
var _fuori: Array = []                # nomi dei pezzi che non sono membri

func _ready() -> void:
	if elenco == null:
		costruisci()

func costruisci() -> void:
	add_theme_constant_override("separation", 4)
	var radice := VBoxContainer.new()
	radice.name = "Radice"
	radice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	radice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	radice.add_theme_constant_override("separation", 6)
	add_child(radice)
	var righe := HBoxContainer.new()
	righe.name = "Colonne"
	righe.size_flags_vertical = Control.SIZE_EXPAND_FILL
	righe.add_theme_constant_override("separation", 6)
	radice.add_child(righe)

	# --- colonna 1: elenco delle collezioni
	var col1 := VBoxContainer.new()
	col1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col1.size_flags_vertical = Control.SIZE_EXPAND_FILL
	righe.add_child(col1)
	col1.add_child(_etichetta("Collezioni"))
	elenco = ItemList.new()
	elenco.name = "Elenco"
	elenco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	elenco.item_selected.connect(_su_elenco)
	col1.add_child(elenco)
	nome_nuovo = LineEdit.new()
	nome_nuovo.name = "Nome"
	nome_nuovo.placeholder_text = "Nome della collezione"
	col1.add_child(nome_nuovo)
	var bottoni1 := HBoxContainer.new()
	col1.add_child(bottoni1)
	bottoni1.add_child(_bottone("Aggiungi", _su_aggiungi))
	bottoni1.add_child(_bottone("Rinomina", _su_rinomina))
	bottoni1.add_child(_bottone("Togli", _su_togli))

	# --- colonna 2: i membri, nell'ordine vero
	var col2 := VBoxContainer.new()
	col2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	righe.add_child(col2)
	col2.add_child(_etichetta("Dentro"))
	dentro = ItemList.new()
	dentro.name = "Dentro"
	dentro.select_mode = ItemList.SELECT_MULTI
	dentro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col2.add_child(dentro)
	var bottoni2 := HBoxContainer.new()
	col2.add_child(bottoni2)
	bottoni2.add_child(_bottone("↑", _su_su))
	bottoni2.add_child(_bottone("↓", _su_giu))

	# --- passaggio fra le due liste
	var mezzi := VBoxContainer.new()
	mezzi.alignment = BoxContainer.ALIGNMENT_CENTER
	righe.add_child(mezzi)
	mezzi.add_child(_bottone("← Metti", _su_metti))
	mezzi.add_child(_bottone("Togli →", _su_togli_dentro))

	# --- colonna 3: i pezzi fuori
	var col3 := VBoxContainer.new()
	col3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col3.size_flags_vertical = Control.SIZE_EXPAND_FILL
	righe.add_child(col3)
	col3.add_child(_etichetta("Fuori"))
	cerca = LineEdit.new()
	cerca.name = "Cerca"
	cerca.placeholder_text = "Cerca"
	cerca.text_changed.connect(func(_t: String) -> void: _riempi_liste())
	col3.add_child(cerca)
	fuori = ItemList.new()
	fuori.name = "Fuori"
	fuori.select_mode = ItemList.SELECT_MULTI
	fuori.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col3.add_child(fuori)

	# --- sotto: le tre caselle della collezione
	var basso := HBoxContainer.new()
	basso.name = "Caselle"
	basso.add_theme_constant_override("separation", 12)
	radice.add_child(basso)
	for c in CASI:
		var chiave := str(c[0])
		var cb := CheckBox.new()
		cb.name = chiave
		cb.text = str(c[1])
		var ic := ProprietaPro._icona_unchecked()
		cb.add_theme_icon_override("unchecked", ic)
		cb.add_theme_icon_override("unchecked_disabled", ic)
		cb.toggled.connect(func(acceso: bool) -> void: _su_casella(chiave, acceso))
		caselle[chiave] = cb
		basso.add_child(cb)

func _etichetta(testo: String) -> Label:
	var l := Label.new()
	l.text = testo
	return l

func _bottone(testo: String, azione: Callable) -> Button:
	var b := Button.new()
	b.text = testo
	b.pressed.connect(azione)
	azioni[testo] = b
	return b

# ---------------------------------------------------------------- dati

## Nome vero della collezione (il documento non distingue le maiuscole).
func _chiave(nome: String) -> String:
	if doc == null or nome == "":
		return ""
	var d: Dictionary = doc.collezioni
	if d.has(nome):
		return nome
	var nl := nome.to_lower()
	for k in d:
		if str(k).to_lower() == nl:
			return str(k)
	return ""

## Rifà elenco, liste e caselle dai dati del documento.
func aggiorna() -> void:
	if doc == null or elenco == null:
		return
	rinnovi += 1
	collezione = _chiave(collezione)
	var nomi: Array = []
	var ord: Array = []
	if doc.get("ordine_collezioni") is Array:
		ord = doc.ordine_collezioni
	for n in ord:
		var kn := _chiave(str(n))
		if kn != "" and not nomi.has(kn):
			nomi.append(kn)
	var resto: Array = []
	for k in doc.collezioni:
		if not nomi.has(str(k)):
			resto.append(str(k))
	resto.sort()
	nomi.append_array(resto)
	elenco.clear()
	for n in nomi:
		elenco.add_item(str(n))
	if collezione == "" and not nomi.is_empty():
		collezione = str(nomi[0])
	if collezione != "":
		var i := nomi.find(collezione)
		if i >= 0:
			elenco.select(i)
	_carica_membri()
	_riempi_liste()
	_carica_caselle()

func _carica_membri() -> void:
	_dentro = []
	_fuori = []
	if doc == null:
		return
	if collezione != "":
		for m in doc.collezione_membri(collezione):
			_dentro.append(str(m))
	var presi := {}
	for m in _dentro:
		presi[str(m).to_lower()] = true
	var ord: Array = []
	if doc.get("ordine") is Array:
		ord = doc.ordine
	for n in ord:
		var s := str(n)
		if not presi.has(s.to_lower()):
			_fuori.append(s)

func _riempi_liste() -> void:
	if dentro != null:
		dentro.clear()
		for n in _dentro:
			dentro.add_item(str(n))
	if fuori != null:
		fuori.clear()
		var filtro := ""
		if cerca != null:
			filtro = cerca.text.strip_edges().to_lower()
		for n in _fuori:
			if filtro == "" or str(n).to_lower().contains(filtro):
				fuori.add_item(str(n))

func _carica_caselle() -> void:
	var d: Dictionary = {}
	if doc != null and collezione != "":
		var tutte: Dictionary = doc.collezioni
		if tutte.has(collezione):
			d = tutte[collezione]
	for c in CASI:
		var cb: CheckBox = caselle.get(str(c[0]))
		if cb == null:
			continue
		cb.set_pressed_no_signal(bool(d.get(str(c[0]), false)))
		cb.disabled = collezione == ""

## Sceglie una collezione e ne mostra i membri.
func scegli_collezione(nome: String) -> void:
	collezione = _chiave(nome)
	aggiorna()

func membri() -> Array:
	return _dentro.duplicate()

func pezzi_fuori() -> Array:
	return _fuori.duplicate()

func _selezionati(lista: ItemList) -> Array:
	var out: Array = []
	if lista == null:
		return out
	for i in lista.get_selected_items():
		out.append(lista.get_item_text(i))
	return out

# ---------------------------------------------------------------- comandi

## Mette in coda, dentro la collezione, i pezzi indicati (una sola modifica).
func metti(nomi: Array) -> void:
	if doc == null or collezione == "" or nomi.is_empty():
		return
	var nuovi: Array = _dentro.duplicate()
	for n in nomi:
		var s := str(n)
		if s == "" or _dentro.has(s) or not _fuori.has(s):
			continue
		if nuovi.has(s):
			continue
		nuovi.append(s)
	if nuovi.size() == _dentro.size():
		return
	doc.imposta_collezione_membri(collezione, nuovi)

## Toglie dalla collezione i membri indicati (una sola modifica).
func togli(nomi: Array) -> void:
	if doc == null or collezione == "" or nomi.is_empty():
		return
	var nuovi: Array = []
	for n in _dentro:
		if not nomi.has(str(n)):
			nuovi.append(str(n))
	if nuovi.size() == _dentro.size():
		return
	doc.imposta_collezione_membri(collezione, nuovi)

func su(nomi: Array) -> void:
	_sposta(nomi, -1)

func giu(nomi: Array) -> void:
	_sposta(nomi, 1)

func _sposta(nomi: Array, verso: int) -> void:
	if doc == null or collezione == "" or nomi.is_empty():
		return
	var l: Array = _dentro.duplicate()
	var indici: Array = []
	for n in nomi:
		var i := l.find(str(n))
		if i >= 0 and not indici.has(i):
			indici.append(i)
	if indici.is_empty():
		return
	indici.sort()
	if verso > 0:
		indici.reverse()
	var mosso := false
	for i in indici:
		var j: int = i + verso
		if j < 0 or j >= l.size() or indici.has(j):
			continue
		var t = l[i]
		l[i] = l[j]
		l[j] = t
		mosso = true
	if not mosso:
		return
	doc.imposta_collezione_membri(collezione, l)

func _su_casella(chiave: String, acceso: bool) -> void:
	if doc == null or collezione == "":
		return
	doc.imposta_risorsa("collezione", collezione, chiave, acceso)

# ---------------------------------------------------------------- pulsanti

func _su_elenco(i: int) -> void:
	if elenco == null or i < 0 or i >= elenco.item_count:
		return
	scegli_collezione(elenco.get_item_text(i))

func _su_aggiungi() -> void:
	if doc == null:
		return
	var base := ""
	if nome_nuovo != null:
		base = nome_nuovo.text.strip_edges()
	if base == "":
		base = "Nuova collezione"
	var vero: String = doc.aggiungi_risorsa("collezione", base)
	if vero == "":
		return
	collezione = vero
	aggiorna()

func _su_rinomina() -> void:
	if doc == null or collezione == "":
		return
	var nuovo := ""
	if nome_nuovo != null:
		nuovo = nome_nuovo.text.strip_edges()
	var errore: String = doc.rinomina_risorsa("collezione", collezione, nuovo)
	if errore != "":
		return
	collezione = nuovo
	aggiorna()

func _su_togli() -> void:
	if doc == null or collezione == "":
		return
	doc.togli_risorsa("collezione", collezione)
	collezione = ""
	aggiorna()

func _su_metti() -> void:
	metti(_selezionati(fuori))

func _su_togli_dentro() -> void:
	togli(_selezionati(dentro))

func _su_su() -> void:
	su(_selezionati(dentro))

func _su_giu() -> void:
	giu(_selezionati(dentro))
