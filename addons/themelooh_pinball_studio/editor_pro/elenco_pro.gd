# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## MP13b: l'elenco dei pezzi della modalità PRO — gruppi (`partgroup`) coi pezzi dentro (`part_group`),
## casella visibile (`ui_visible`), lucchetto (`ui_locked`), ricerca, scelta in due versi, trascinamento su un gruppo.
class_name ElencoPro
extends VBoxContainer

var documento: DocumentoPro = null
var ricerca: LineEdit = null
var albero: Tree = null

var _radice: TreeItem = null
var _righe: Dictionary = {}     # nome pezzo → TreeItem (anche i gruppi)
var _gruppi: Dictionary = {}    # nome gruppo → TreeItem
var _aggiornando := false

const _TIPO_TRASCINA := "pezzo_elenco"

func _ready() -> void:
	_assicura_controlli()

func _assicura_controlli() -> void:
	if albero != null:
		return
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	ricerca = LineEdit.new()
	ricerca.placeholder_text = "Cerca…"
	ricerca.clear_button_enabled = true
	ricerca.text_changed.connect(_su_ricerca)
	add_child(ricerca)
	albero = Tree.new()
	albero.columns = 3
	albero.hide_root = true
	albero.select_mode = Tree.SELECT_ROW
	albero.column_titles_visible = true
	albero.set_column_title(0, "Nome")
	albero.set_column_title(1, "V")
	albero.set_column_title_tooltip_text(1, "Visibile")
	albero.set_column_title(2, "B")
	albero.set_column_title_tooltip_text(2, "Bloccato")
	albero.set_column_expand(0, true)
	albero.set_column_expand(1, false)
	albero.set_column_custom_minimum_width(1, 28)
	albero.set_column_expand(2, false)
	albero.set_column_custom_minimum_width(2, 28)
	albero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(albero)
	albero.item_selected.connect(_su_riga_scelta)
	albero.item_edited.connect(_su_casella)
	albero.nothing_selected.connect(_su_niente_scelto)
	albero.set_drag_forwarding(_trascina_dati, _puo_ricevere, _ricevi)

## Mostra il documento dato e si aggiorna ai suoi segnali `cambiato` e `selezione_cambiata`.
func imposta_documento(d: DocumentoPro) -> void:
	_assicura_controlli()
	if documento != null:
		if documento.cambiato.is_connected(_su_cambiato):
			documento.cambiato.disconnect(_su_cambiato)
		if documento.selezione_cambiata.is_connected(_su_selezione):
			documento.selezione_cambiata.disconnect(_su_selezione)
	documento = d
	if documento != null:
		documento.cambiato.connect(_su_cambiato)
		documento.selezione_cambiata.connect(_su_selezione)
	_ricostruisci()
	_su_selezione()

## La riga (TreeItem) del pezzo o gruppo col nome dato, o null.
func riga(nome: String) -> TreeItem:
	var it = _righe.get(nome)
	if it != null and is_instance_valid(it):
		return it
	return null

# ---------------------------------------------------------------- costruzione

func _nuova_riga(nome: String, pz: Dictionary, padre: TreeItem) -> TreeItem:
	var it := albero.create_item(padre)
	it.set_text(0, nome)
	it.set_tooltip_text(0, nome)
	it.set_metadata(0, nome)
	it.set_selectable(0, true)
	it.set_cell_mode(1, TreeItem.CELL_MODE_CHECK)
	it.set_editable(1, true)
	it.set_checked(1, bool(pz.get("ui_visible", true)))
	it.set_text_alignment(1, HORIZONTAL_ALIGNMENT_CENTER)
	it.set_cell_mode(2, TreeItem.CELL_MODE_CHECK)
	it.set_editable(2, true)
	it.set_checked(2, bool(pz.get("ui_locked", false)))
	it.set_text_alignment(2, HORIZONTAL_ALIGNMENT_CENTER)
	return it

func _e_gruppo(nome: String) -> bool:
	if documento == null or not documento.pezzi.has(nome):
		return false
	var pz: Dictionary = documento.pezzi[nome] as Dictionary
	return str(pz.get("$type", "")) == "partgroup"

func _crea_riga(nome: String) -> TreeItem:
	if documento == null or not documento.pezzi.has(nome):
		return null
	var pz: Dictionary = documento.pezzi[nome] as Dictionary
	var e_gr := str(pz.get("$type", "")) == "partgroup"
	var padre: TreeItem = _radice
	if not e_gr:
		var pg := str(pz.get("part_group", ""))
		if pg != "" and _gruppi.has(pg):
			var g: TreeItem = _gruppi[pg]
			if g != null and is_instance_valid(g):
				padre = g
	var it := _nuova_riga(nome, pz, padre)
	_righe[nome] = it
	if e_gr:
		_gruppi[nome] = it
	return it

func _ricostruisci() -> void:
	_aggiornando = true
	albero.clear()
	_righe.clear()
	_gruppi.clear()
	_radice = albero.create_item()
	if documento != null:
		# prima i gruppi (stanno in cima all'albero)
		for k in documento.ordine:
			var nome := str(k)
			if _e_gruppo(nome) and not _righe.has(nome):
				_crea_riga(nome)
		# poi i pezzi, ognuno sotto il suo gruppo
		for k in documento.ordine:
			var nome := str(k)
			if not documento.pezzi.has(nome) or _righe.has(nome):
				continue
			_crea_riga(nome)
	_applica_filtro()
	_aggiornando = false

func _aggiorna_riga(nome: String) -> void:
	var it = _righe.get(nome)
	if it == null or not is_instance_valid(it):
		return
	var pz: Dictionary = documento.pezzi.get(nome, {}) as Dictionary
	if it.get_text(0) != nome:
		it.set_text(0, nome)
		it.set_tooltip_text(0, nome)
	var vis := bool(pz.get("ui_visible", true))
	if it.is_checked(1) != vis:
		it.set_checked(1, vis)
	var blocc := bool(pz.get("ui_locked", false))
	if it.is_checked(2) != blocc:
		it.set_checked(2, blocc)

func _sistema_padre(nome: String) -> void:
	var it = _righe.get(nome)
	if it == null or not is_instance_valid(it) or documento == null:
		return
	if not documento.pezzi.has(nome):
		return
	var pz: Dictionary = documento.pezzi[nome] as Dictionary
	var atteso: TreeItem = _radice
	if str(pz.get("$type", "")) != "partgroup":
		var pg := str(pz.get("part_group", ""))
		if pg != "" and _gruppi.has(pg):
			var g: TreeItem = _gruppi[pg]
			if g != null and is_instance_valid(g) and g != it:
				atteso = g
	if atteso != null and it.get_parent() != atteso:
		var vecchio: TreeItem = it.get_parent()
		if vecchio != null:
			vecchio.remove_child(it)
		atteso.add_child(it)

# ---------------------------------------------------------------- cambiato / selezione

func _su_cambiato(nomi: Array) -> void:
	if documento == null or albero == null or _aggiornando:
		return
	_aggiornando = true
	var gruppo_toccato := false
	# 1. righe di pezzi che non ci sono più
	var da_ricreare := false
	for k in _righe.keys():
		if documento.pezzi.has(k):
			continue
		var it = _righe[k]
		if _gruppi.has(k):
			gruppo_toccato = true
			da_ricreare = true
		if is_instance_valid(it):
			it.free()
		_righe.erase(k)
		_gruppi.erase(k)
	# 2. righe rimaste senza oggetto (figli di un gruppo cancellato)
	if da_ricreare:
		for k in _righe.keys():
			var it = _righe[k]
			if is_instance_valid(it):
				continue
			if _gruppi.has(k):
				gruppo_toccato = true
			_righe.erase(k)
			_gruppi.erase(k)
	if da_ricreare:
		for k in documento.pezzi.keys():
			var nome := str(k)
			if _righe.has(nome) or not _e_gruppo(nome):
				continue
			_crea_riga(nome)
			gruppo_toccato = true
		for k in documento.pezzi.keys():
			var nome := str(k)
			if not _righe.has(nome):
				_crea_riga(nome)
	# 3. nomi toccati
	for n in nomi:
		var nome := str(n)
		if not documento.pezzi.has(nome):
			continue
		if not _righe.has(nome):
			_crea_riga(nome)
			if _gruppi.has(nome):
				gruppo_toccato = true
		else:
			_aggiorna_riga(nome)
			if _gruppi.has(nome):
				gruppo_toccato = true
	# 4. padri (tutti se è cambiato un gruppo, sennò solo i nomi toccati)
	if gruppo_toccato:
		for k in _righe.keys():
			_sistema_padre(str(k))
	else:
		for n in nomi:
			var nome := str(n)
			if _righe.has(nome):
				_sistema_padre(nome)
	if _filtro_attivo():
		_applica_filtro()
	_aggiornando = false
	_su_selezione()

func _su_selezione() -> void:
	if _aggiornando or documento == null or albero == null:
		return
	_aggiornando = true
	var scelto: TreeItem = null
	for n in documento.selezione:
		var it = _righe.get(str(n))
		if it != null and is_instance_valid(it):
			scelto = it
			break
	if scelto != null:
		albero.deselect_all()
		scelto.select(0)
		albero.scroll_to_item(scelto)
	else:
		albero.deselect_all()
	_aggiornando = false

func _su_riga_scelta() -> void:
	if _aggiornando or documento == null or albero == null:
		return
	var it := albero.get_selected()
	if it == null or it.get_metadata(0) == null:
		return
	var nome := str(it.get_metadata(0))
	if documento.selezione.size() == 1 and str(documento.selezione[0]) == nome:
		return
	_aggiornando = true
	documento.seleziona([nome])
	_aggiornando = false

func _su_niente_scelto() -> void:
	if _aggiornando or documento == null:
		return
	if documento.selezione.is_empty():
		return
	_aggiornando = true
	documento.seleziona([])
	_aggiornando = false

func _su_casella() -> void:
	if _aggiornando or documento == null or albero == null:
		return
	var it: TreeItem = albero.get_edited()
	if it == null or not is_instance_valid(it):
		return
	if it.get_metadata(0) == null:
		return
	var nome := str(it.get_metadata(0))
	if not documento.pezzi.has(nome):
		return
	var pz: Dictionary = documento.pezzi[nome] as Dictionary
	var vis := it.is_checked(1)
	if vis != bool(pz.get("ui_visible", true)):
		documento.imposta([nome], "ui_visible", vis)
	var blocc := it.is_checked(2)
	if blocc != bool(pz.get("ui_locked", false)):
		documento.imposta([nome], "ui_locked", blocc)

# ---------------------------------------------------------------- ricerca

func _filtro_attivo() -> bool:
	return ricerca != null and ricerca.text.strip_edges() != ""

func _su_ricerca(_testo: String) -> void:
	_applica_filtro()

func _applica_filtro() -> void:
	if albero == null:
		return
	var q := ""
	if ricerca != null:
		q = ricerca.text.strip_edges().to_lower()
	if q == "":
		for k in _righe:
			var it = _righe[k]
			if it != null and is_instance_valid(it):
				it.visible = true
		return
	for k in _righe:
		if _gruppi.has(k):
			continue
		var it = _righe[k]
		if it != null and is_instance_valid(it):
			it.visible = str(k).to_lower().contains(q)
	for g in _gruppi:
		var itg = _gruppi[g]
		if itg == null or not is_instance_valid(itg):
			continue
		var visto := str(g).to_lower().contains(q)
		if not visto:
			var c: TreeItem = itg.get_first_child()
			while c != null:
				if c.visible:
					visto = true
					break
				c = c.get_next()
		itg.visible = visto

# ---------------------------------------------------------------- trascinamento

func _trascina_dati(pos: Vector2) -> Variant:
	if documento == null or albero == null:
		return null
	var it := albero.get_item_at_position(pos)
	if it == null or it.get_metadata(0) == null:
		return null
	var nome := str(it.get_metadata(0))
	var pz: Dictionary = documento.pezzi.get(nome, {}) as Dictionary
	if str(pz.get("$type", "")) == "partgroup":
		return null
	var etichetta := Label.new()
	etichetta.text = nome
	set_drag_preview(etichetta)
	return {"tipo": _TIPO_TRASCINA, "nome": nome}

func _puo_ricevere(pos: Vector2, dati: Variant) -> bool:
	if documento == null or albero == null or not (dati is Dictionary):
		return false
	var d: Dictionary = dati as Dictionary
	if str(d.get("tipo", "")) != _TIPO_TRASCINA:
		return false
	var nome := str(d.get("nome", ""))
	if not documento.pezzi.has(nome):
		return false
	var it := albero.get_item_at_position(pos)
	if it == null or it.get_metadata(0) == null:
		return false
	var g := str(it.get_metadata(0))
	if not _gruppi.has(g) or g == nome:
		return false
	var pz: Dictionary = documento.pezzi[nome] as Dictionary
	if str(pz.get("$type", "")) == "partgroup":
		return false
	return str(pz.get("part_group", "")) != g

func _ricevi(pos: Vector2, dati: Variant) -> void:
	if not _puo_ricevere(pos, dati):
		return
	var it := albero.get_item_at_position(pos)
	var g := str(it.get_metadata(0))
	var nome := str((dati as Dictionary)["nome"])
	documento.imposta([nome], "part_group", g)
