# SPDX-License-Identifier: GPL-3.0-or-later
## Finestra «scrivi il tuo nome» per la classifica (CL2): uguale per tutti i tavoli.
## Si apre col segnale RegoleBase.nome_da_scrivere, sta sopra gioco e menu (layer 90) e prende TUTTI i tasti:
## nulla arriva al tavolo o al menu finché è aperta. Si disegna una volta sola e poi si aggiornano i testi.
class_name ScriviNome
extends CanvasLayer

signal chiusa

const AZIONI_ATTESA := ["paletta_sx", "paletta_dx", "start", "lancio", "pausa"]
const RIPETI_ATTESA := 0.40           # tenendo premuta una paletta: dopo 0,40 s
const RIPETI_OGNI := 0.09             # ... si ripete ogni 0,09 s
const ATTESA_RILASCIO := 2.0          # al massimo 2 s di attesa che i tasti siano lasciati
const ATTESA_CHIUSURA_ELENCO := 0.6   # nell'elenco un tasto chiude solo dopo 0,6 s
const GUARDIA := 0.7                  # nei primi 0,7 s START, lancio e pausa si ignorano

var regole: RegoleBase
var stile: Dictionary = {}            # facoltativo: col_a, col_b, col_testo, col_pannello, font, font_titolo
var aperta := false
var secondi_attesa := 60.0            # nessun tasto per 60 s: il nome si registra com'e'
var secondi_elenco := 6.0             # quanto resta l'elenco dopo la conferma

var fase := ""                        # "nome" | "elenco" | "chiusura"

var _scrittura: ScritturaNome
var _pausa_prima := false
var _t := 0.0                         # tempo reale nella fase
var _t_attesa := 0.0                  # tempo senza tasti (fase nome)
var _t_rilascio := 0.0
var _tenuta := 0                      # -1 paletta_sx, +1 paletta_dx, 0 nessuna
var _ripeti := 0.0
var _posto := -1
var _punti := 0
var _casella_corrente := -1
var _nome_disegnato := ""             # ultimo nome disegnato (per accorgersi di cambi da fuori)

var col_a := Color(0.12, 0.6, 0.92)
var col_b := Color(0.86, 0.0, 0.1)
var col_testo := Color(0.92, 0.94, 1.0)
var col_pannello := Color(0.05, 0.06, 0.1, 0.97)
var _font: Font
var _font_titolo: Font
var _frecce := true

var _radice: Control
var _pannello: PanelContainer
var _vista_nome: VBoxContainer
var _vista_elenco: VBoxContainer
var _titolo: Label
var _posto_lbl: Label
var _punti_lbl: Label
var _caselle: Array = []              # [{panel, label, sb}]
var _ruota: Array = []                # 7 Label
var _aiuto: Label
var _aiuto2: Label
var _bottoni: Array = []
var _elenco_titolo: Label
var _righe: Array = []                # 11 Label


func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func apri(s: ScritturaNome) -> void:
	if aperta or regole == null or s == null:
		return
	_scrittura = s
	_posto = s.posto
	_punti = s.punti
	_pausa_prima = get_tree().paused
	get_tree().paused = true
	if _radice == null:
		_leggi_stile()
		_costruisci()
	_impagina()
	_radice.visible = true
	fase = "nome"
	aperta = true
	_t = 0.0
	_t_attesa = 0.0
	_tenuta = 0
	_ripeti = 0.0
	_vista_nome.visible = true
	_vista_elenco.visible = false
	_aggiorna_nome()


func _leggi_stile() -> void:
	col_a = stile["col_a"] if stile.get("col_a") is Color else col_a
	col_b = stile["col_b"] if stile.get("col_b") is Color else col_b
	col_testo = stile["col_testo"] if stile.get("col_testo") is Color else col_testo
	col_pannello = stile["col_pannello"] if stile.get("col_pannello") is Color else col_pannello
	_font = stile["font"] if stile.get("font") is Font else ThemeDB.fallback_font
	_font_titolo = stile["font_titolo"] if stile.get("font_titolo") is Font else _font
	if _font == null:
		_font = ThemeDB.fallback_font
	if _font_titolo == null:
		_font_titolo = _font
	_frecce = _font.has_char("◀".unicode_at(0)) and _font.has_char("▶".unicode_at(0))


func _testo(t: String, misura: int, colore: Color, f: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", f if f != null else _font)
	l.add_theme_font_size_override("font_size", misura)
	l.add_theme_color_override("font_color", colore)
	return l


func _stile_bottoni(colore: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = colore
	sb.border_color = colore
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	return sb


func _costruisci() -> void:
	_radice = Control.new()
	_radice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_radice)
	_radice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sfondo := ColorRect.new()
	sfondo.color = Color(0.0, 0.0, 0.0, 0.72)
	sfondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radice.add_child(sfondo)
	sfondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radice.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pannello = PanelContainer.new()
	centro.add_child(_pannello)
	var sbp := StyleBoxFlat.new()
	sbp.bg_color = col_pannello
	sbp.border_color = col_a
	sbp.set_border_width_all(3)
	sbp.set_corner_radius_all(18)
	sbp.content_margin_left = 14
	sbp.content_margin_right = 14
	sbp.content_margin_top = 12
	sbp.content_margin_bottom = 12
	_pannello.add_theme_stylebox_override("panel", sbp)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_pannello.add_child(col)

	# ---- fase nome
	_vista_nome = VBoxContainer.new()
	_vista_nome.add_theme_constant_override("separation", 10)
	col.add_child(_vista_nome)
	_titolo = _testo("", 38, col_testo, _font_titolo)
	_vista_nome.add_child(_titolo)
	_posto_lbl = _testo("", 34, col_b, _font_titolo)
	_vista_nome.add_child(_posto_lbl)
	_punti_lbl = _testo("", 34, col_testo, _font_titolo)
	_vista_nome.add_child(_punti_lbl)

	var riga_caselle := HBoxContainer.new()
	riga_caselle.alignment = BoxContainer.ALIGNMENT_CENTER
	riga_caselle.add_theme_constant_override("separation", 6)
	_vista_nome.add_child(riga_caselle)
	for i in 10:
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sbc := StyleBoxFlat.new()
		sbc.bg_color = Color(0.08, 0.1, 0.14)
		sbc.border_color = col_a
		sbc.set_border_width_all(2)
		sbc.set_corner_radius_all(8)
		pc.add_theme_stylebox_override("panel", sbc)
		var lbl := _testo("_", 28, col_testo)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.add_child(lbl)
		riga_caselle.add_child(pc)
		_caselle.append({"panel": pc, "label": lbl, "sb": sbc})

	var riga_ruota := HBoxContainer.new()
	riga_ruota.alignment = BoxContainer.ALIGNMENT_CENTER
	riga_ruota.add_theme_constant_override("separation", 4)
	riga_ruota.custom_minimum_size.y = 96
	_vista_nome.add_child(riga_ruota)
	for i in 7:
		var l := _testo("", 30 if i != 3 else 64, col_b if i == 3 else Color(col_testo, 0.55))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_stretch_ratio = 1.6 if i == 3 else 1.0
		l.clip_text = true
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		riga_ruota.add_child(l)
		_ruota.append(l)

	_aiuto = _testo(Testi.t("PALETTE: scegli la lettera     START: conferma"), 24, col_testo)
	_aiuto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vista_nome.add_child(_aiuto)
	_aiuto2 = _testo(Testi.t("Per finire: paletta sinistra su FINE, poi START"), 20, Color(col_testo, 0.7))
	_aiuto2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vista_nome.add_child(_aiuto2)

	var riga_bottoni := HBoxContainer.new()
	riga_bottoni.add_theme_constant_override("separation", 8)
	_vista_nome.add_child(riga_bottoni)
	var testi_bottoni := ["◀" if _frecce else "<", "OK", "▶" if _frecce else ">"]
	var colori_bottoni := [col_a, col_b, col_a]
	for i in 3:
		var b := Button.new()
		b.text = testi_bottoni[i]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 84)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 32)
		var testo_b := Color(0.05, 0.05, 0.08) if colori_bottoni[i].get_luminance() > 0.5 else Color.WHITE
		for cs in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			b.add_theme_color_override(cs, testo_b)
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sfondo_b: Color = colori_bottoni[i].darkened(0.25) if st == "pressed" else colori_bottoni[i]
			b.add_theme_stylebox_override(st, _stile_bottoni(sfondo_b))
		var verso: int = [-1, 0, 1][i]
		b.pressed.connect(func():
			if verso == 0:
				_conferma()
			else:
				_cambia(verso))
		riga_bottoni.add_child(b)
		_bottoni.append(b)

	# ---- fase elenco
	_vista_elenco = VBoxContainer.new()
	_vista_elenco.add_theme_constant_override("separation", 6)
	_vista_elenco.visible = false
	col.add_child(_vista_elenco)
	_elenco_titolo = _testo("", 36, col_a, _font_titolo)
	_vista_elenco.add_child(_elenco_titolo)
	for i in 11:
		var pc_r := PanelContainer.new()
		pc_r.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 16)
		pc_r.add_child(hb)
		var l_posto := _testo("", 26, col_testo)
		l_posto.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l_posto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l_posto.custom_minimum_size.x = 56
		hb.add_child(l_posto)
		var l_nome := _testo("", 26, col_testo)
		l_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l_nome.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l_nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(l_nome)
		var l_punti := _testo("", 26, col_testo)
		l_punti.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l_punti.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(l_punti)
		_vista_elenco.add_child(pc_r)
		_righe.append({"panel": pc_r, "posto": l_posto, "nome": l_nome, "punti": l_punti})


func _impagina() -> void:
	var dim := get_viewport().get_visible_rect().size
	_radice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var larghezza := minf(660.0, dim.x - 40.0)
	_pannello.custom_minimum_size.x = larghezza
	var dentro := larghezza - 28.0
	var lato := maxf((dentro - 9.0 * 6.0) / 10.0, 8.0)
	var misura := clampi(int(lato * 0.5), 10, 30)
	for c in _caselle:
		var pc: PanelContainer = c["panel"]
		pc.custom_minimum_size = Vector2(lato, lato)
		var lbl: Label = c["label"]
		lbl.add_theme_font_size_override("font_size", misura)


func _testo_tasto(c: String) -> String:
	if c == ScritturaNome.CANCELLA:
		return Testi.t("CANC")
	if c == ScritturaNome.FINE:
		return Testi.t("FINE")
	return c


func _aggiorna_nome() -> void:
	if _scrittura == null:
		return
	_titolo.text = Testi.t("NUOVO RECORD!") if _posto == 0 else Testi.t("SEI IN CLASSIFICA!")
	_posto_lbl.text = Testi.t("%d° POSTO") % (_posto + 1)
	_punti_lbl.text = RegoleBase.formatta(_punti)
	var nome := _scrittura.nome
	_nome_disegnato = nome
	var scelto := _scrittura.scelto()
	var lettera := scelto != ScritturaNome.CANCELLA and scelto != ScritturaNome.FINE
	_casella_corrente = nome.length() if nome.length() < ClassificaTavolo.LUNGHEZZA else -1
	for i in _caselle.size():
		var c: Dictionary = _caselle[i]
		var lbl: Label = c["label"]
		var sb: StyleBoxFlat = c["sb"]
		var corrente := i == _casella_corrente
		var testo := "_"
		if i < nome.length():
			testo = nome[i]
		elif corrente and lettera:
			testo = scelto
		lbl.text = testo
		sb.border_color = col_b if corrente else col_a
		sb.set_border_width_all(3 if corrente else 2)
		lbl.modulate.a = 1.0
	var vic := _scrittura.vicini(3)
	for k in _ruota.size():
		var l: Label = _ruota[k]
		var car := str(vic[k]) if k < vic.size() else ""
		var centro := k == 3
		var piccolo := car == ScritturaNome.CANCELLA or car == ScritturaNome.FINE
		l.text = _testo_tasto(car)
		if centro:
			l.add_theme_font_size_override("font_size", 34 if piccolo else 64)
		else:
			l.add_theme_font_size_override("font_size", 18 if piccolo else 30)
		l.add_theme_color_override("font_color", col_b if centro else Color(col_testo, 0.55))


func _aggiorna_elenco() -> void:
	_vista_nome.visible = false
	_vista_elenco.visible = true
	_elenco_titolo.text = Testi.t("CLASSIFICA")
	var righe: Array = []
	var numeri: Array = []
	if regole != null and regole.classifica != null:
		righe = regole.classifica.primi(10)
		for i in righe.size():
			numeri.append(i + 1)
		if _posto >= 10 and _posto < regole.classifica.voci.size():
			var v = regole.classifica.voci[_posto]
			righe.append([str(v[0]), int(v[1])])
			numeri.append(_posto + 1)
	for i in _righe.size():
		var rr: Dictionary = _righe[i]
		var pc_r: PanelContainer = rr["panel"]
		var l_posto: Label = rr["posto"]
		var l_nome: Label = rr["nome"]
		var l_punti: Label = rr["punti"]
		var nuova := false
		if i < righe.size():
			var p := int(righe[i][1])
			l_posto.text = "%d." % int(numeri[i])
			l_nome.text = str(righe[i][0]).rpad(ClassificaTavolo.LUNGHEZZA)
			l_punti.text = RegoleBase.formatta(p) if p > 0 else "-"
			nuova = (i < 10 and i == _posto) or (i == 10 and _posto >= 10)
		else:
			l_posto.text = "%d." % (i + 1)
			l_nome.text = "---"
			l_punti.text = "-"
		var colore := col_b if nuova else col_testo
		l_posto.add_theme_color_override("font_color", colore)
		l_nome.add_theme_color_override("font_color", colore)
		l_punti.add_theme_color_override("font_color", colore)
		if nuova:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(col_b, 0.35)
			sb.set_corner_radius_all(8)
			pc_r.add_theme_stylebox_override("panel", sb)
		else:
			pc_r.add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func _process(delta: float) -> void:
	if not aperta:
		return
	_t += delta
	match fase:
		"nome":
			_t_attesa += delta
			if _scrittura == null:
				return
			if _tenuta != 0:
				_ripeti -= delta
				while _ripeti <= 0.0:
					_scrittura.cambia(_tenuta)
					_ripeti += RIPETI_OGNI
					_aggiorna_nome()
			if _scrittura.nome != _nome_disegnato:
				_aggiorna_nome()
			_lampeggia()
			if _t_attesa >= secondi_attesa:
				_finisci()
		"elenco":
			if _t >= secondi_elenco:
				_chiudi_elenco()
		"chiusura":
			_t_rilascio += delta
			if not _azioni_tenute() or _t_rilascio >= ATTESA_RILASCIO:
				_finisci_chiusura()


func _lampeggia() -> void:
	if _casella_corrente < 0 or _casella_corrente >= _caselle.size():
		return
	var l: Label = _caselle[_casella_corrente]["label"]
	l.modulate.a = 1.0 if int(_t / 0.5) % 2 == 0 else 0.0


func _azioni_tenute() -> bool:
	for a in AZIONI_ATTESA:
		if Input.is_action_pressed(a):
			return true
	return false


func _su_pulsanti(pos: Vector2) -> bool:
	for b in _bottoni:
		var bt: Button = b
		if bt.visible and bt.get_global_rect().has_point(pos):
			return true
	return false


func _input(e: InputEvent) -> void:
	if not aperta:
		return
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		if fase == "elenco":
			# nell'elenco qualsiasi tocco chiude
			get_viewport().set_input_as_handled()
			_chiudi_elenco()
			return
		if fase == "nome" and _su_pulsanti(e.position):
			return          # il tocco va al pulsante vero: non lo segniamo gestito
		get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		return
	if not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion or e is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if e is InputEventKey and e.echo:
		return
	match fase:
		"nome":
			_azione_nome(e)
		"elenco":
			if _premuto(e) and _t >= ATTESA_CHIUSURA_ELENCO:
				_chiudi_elenco()


func _premuto(e: InputEvent) -> bool:
	if e is InputEventAction:
		return e.pressed
	if e is InputEventKey:
		return e.pressed and not e.echo
	if e is InputEventJoypadButton:
		return e.pressed
	return false


func _azione_nome(e: InputEvent) -> void:
	if _scrittura == null:
		return
	if e.is_action_pressed("paletta_sx"):
		_t_attesa = 0.0
		_scrittura.cambia(-1)
		_tenuta = -1
		_ripeti = RIPETI_ATTESA
		_aggiorna_nome()
	elif e.is_action_pressed("paletta_dx"):
		_t_attesa = 0.0
		_scrittura.cambia(1)
		_tenuta = 1
		_ripeti = RIPETI_ATTESA
		_aggiorna_nome()
	elif _t >= GUARDIA:
		# nella guardia START, lancio e pausa si ignorano: chi stava giocando non scrive per sbaglio
		if e.is_action_pressed("start") or e.is_action_pressed("lancio"):
			_t_attesa = 0.0
			_conferma()
		elif e.is_action_pressed("pausa"):
			_t_attesa = 0.0
			_finisci()
	if e.is_action_released("paletta_sx") and _tenuta == -1:
		_tenuta = 0
	if e.is_action_released("paletta_dx") and _tenuta == 1:
		_tenuta = 0


func _cambia(verso: int) -> void:
	if fase != "nome" or _scrittura == null:
		return
	_t_attesa = 0.0
	_scrittura.cambia(verso)
	_aggiorna_nome()


func _conferma() -> void:
	if fase != "nome" or _scrittura == null:
		return
	_t_attesa = 0.0
	if _scrittura.conferma():
		_finisci()
	else:
		_aggiorna_nome()


func _finisci() -> void:
	if fase != "nome" or _scrittura == null:
		return
	_punti = _scrittura.punti
	var p := -1
	if regole != null:
		p = regole.registra_nome()
	_posto = p
	_scrittura = null
	_tenuta = 0
	_ripeti = 0.0
	fase = "elenco"
	_t = 0.0
	_aggiorna_elenco()


func _chiudi_elenco() -> void:
	if fase != "elenco":
		return
	fase = "chiusura"
	_t = 0.0
	_t_rilascio = 0.0
	_radice.visible = false


func _finisci_chiusura() -> void:
	fase = ""
	_radice.visible = false
	_scrittura = null
	get_tree().paused = _pausa_prima
	aperta = false
	chiusa.emit()
