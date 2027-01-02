# SPDX-License-Identifier: GPL-3.0-or-later
## Scorrimento col dito per un ScrollContainer.
## A cosa serve: sullo schermo del cabinato il dito arriva (anche) come mouse; Godot fa scorrere un
## ScrollContainer solo con gli eventi tattili (InputEventScreenDrag), e i pulsanti si prendono il
## trascinamento. Questo nodo, aggiunto come figlio del ScrollContainer, legge i movimenti del mouse
## (quelli emulati dal dito), scorre il contenitore con una variabile decimale e aggiunge l'inerzia al
## rilascio; appena parte il trascinamento annulla il pulsante sotto il dito (disabled true e subito false)
## così al rilascio non scatta. Gli eventi tattili dentro il rettangolo vengono consumati, così il
## contenitore non scorre due volte.
## Come si spegne: argomento utente --senza_scorri_dito (il menu non aggiunge il nodo).
## Problemi e rimedi: se il contenuto è corto (massimo di scorrimento 0) il nodo non fa nulla; se ci sono
## contenitori uno dentro l'altro scorre solo il più interno che ha davvero da scorrere. Il nodo lavora
## anche con l'albero in pausa (process_mode ALWAYS).
extends Node

const SOGLIA := 16.0
const ATTRITO := 4.0
const VELOCITA_MIN := 40.0
const FERMO_MS := 80.0

var scorri: ScrollContainer

var _giu := false
var _trascina := false
var _partenza := Vector2.ZERO
var _scroll := 0.0
var _velocita := 0.0
var _inerzia := false
var _ultimo_us := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if scorri == null:
		var p := get_parent()
		if p is ScrollContainer:
			scorri = p
	set_process(false)


func _input(evento: InputEvent) -> void:
	if scorri == null or not is_instance_valid(scorri):
		return
	if evento is InputEventScreenTouch or evento is InputEventScreenDrag:
		if _e_mio(evento.position):
			get_viewport().set_input_as_handled()
		return
	if evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT:
		if evento.pressed:
			_ferma()
			if _e_mio(evento.position) and scorri.is_visible_in_tree():
				_giu = true
				_trascina = false
				_partenza = evento.position
				_scroll = float(scorri.scroll_vertical)
				_velocita = 0.0
				_ultimo_us = Time.get_ticks_usec()
			else:
				_giu = false
		elif _giu:
			_giu = false
			if _trascina and absf(_velocita) >= VELOCITA_MIN and (Time.get_ticks_usec() - _ultimo_us) / 1000.0 <= FERMO_MS:
				_inerzia = true
				set_process(true)
			_trascina = false
		return
	if evento is InputEventMouseMotion and _giu:
		if not _trascina:
			if absf(evento.position.y - _partenza.y) > SOGLIA:
				_comincia_trascinamento()
			else:
				return
		if _trascina:
			_scroll = clampf(_scroll - evento.relative.y, 0.0, _massimo())
			scorri.scroll_vertical = int(round(_scroll))
			var ora := Time.get_ticks_usec()
			var dt := maxf((ora - _ultimo_us) / 1e6, 0.004)
			_ultimo_us = ora
			_velocita = lerpf(_velocita, clampf(-evento.relative.y / dt, -4000.0, 4000.0), 0.5)


func _process(dt: float) -> void:
	if not _inerzia or scorri == null or not is_instance_valid(scorri):
		return
	var m := _massimo()
	var nuovo := _scroll + _velocita * dt
	if nuovo <= 0.0 or nuovo >= m:
		_scroll = clampf(nuovo, 0.0, m)
		scorri.scroll_vertical = int(round(_scroll))
		_ferma()
		return
	_scroll = nuovo
	_velocita *= exp(-ATTRITO * dt)
	if absf(_velocita) < VELOCITA_MIN:
		_ferma()
	scorri.scroll_vertical = int(round(_scroll))


func _ferma() -> void:
	_inerzia = false
	_velocita = 0.0
	set_process(false)


func _comincia_trascinamento() -> void:
	_trascina = true
	_scroll = float(scorri.scroll_vertical)
	for n in scorri.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b == null:
			continue
		if b.button_pressed or b.is_pressed():
			if not b.disabled:
				b.disabled = true
				b.disabled = false


func _massimo() -> float:
	var vb := scorri.get_v_scroll_bar()
	if vb == null:
		return 0.0
	return maxf(vb.max_value - vb.page, 0.0)


func _rettangolo() -> Rect2:
	return scorri.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, scorri.size)


func _dentro(pos: Vector2) -> bool:
	return _rettangolo().has_point(pos)


## Vero se il punto è dentro questo contenitore, se c'è da scorrere e nessun contenitore più interno
## (con il suo scorri_dito) se lo prende a sua volta.
func _e_mio(pos: Vector2) -> bool:
	if not is_inside_tree() or not scorri.is_inside_tree():
		return false
	if not _dentro(pos) or _massimo() <= 0.0:
		return false
	for n in scorri.find_children("*", "ScrollContainer", true, false):
		var s := n as ScrollContainer
		if s == null or s == scorri:
			continue
		for c in s.get_children():
			if c.get_script() == get_script() and c.has_method("_e_mio") and c._e_mio(pos):
				return false
	return true
