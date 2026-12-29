# SPDX-License-Identifier: GPL-3.0-or-later
## Foglio di lavoro PRO (MP12a): il tavolo dall'alto col mouse. Disegna i tratti di GeometriaVPX in quattro
## strati (sfondo, riempimenti, contorni, sopra); zoom e spostamento muovono solo la trasformazione dei Node2D.
@tool
class_name FoglioPro
extends Control

signal posizione(p: Vector2)
signal menu_richiesto(nomi: Array, dove: Vector2)
signal creato(nome: String)
## Emesso quando Esc chiude lo strumento attivo.
signal strumento_finito

const COL_SFONDO := Color(0.80, 0.82, 0.85)
const COL_GRIGLIA := Color8(190, 220, 240)
const COL_BORDO_TAVOLA := Color(0.25, 0.27, 0.30)
const COL_SELEZIONE := Color(1.0, 0.52, 0.0)
const COL_MANIGLIA := Color(0.15, 0.35, 1.0)
const COL_MANIGLIA_ALTRA := Color(0.90, 0.15, 0.15)
const COL_MANIGLIA_PRESA := Color(0.10, 0.85, 0.20)
const RAGGIO_MANIGLIA := 4.0
const DASH := 8.0
const PASSO_DASH := 14.0
const ANTEPRIMA := 4.0
const ZOOM_MIN := 0.05
const ZOOM_MAX := 20.0
const FATTORE_ZOOM := 1.25

# Oggetti
var documento = null
var disegni: int = 0
var letture_mesh: int = 0
var passo_griglia: float = 100.0
var strumento: String = ""
var aggancia_griglia: bool = false

var solido: bool = true:
	set(v):
		if solido == v:
			return
		solido = v
		_ridisegna_riempi()
## CP11: colora i pezzi secondo il contatto con la pallina (vista Collisioni).
var collisioni := false:
	set(v):
		if collisioni == v:
			return
		collisioni = v
		if _nodi == null:
			return
		for nm in _nodi:
			for chiave in ["r", "c"]:
				(_nodi[nm][chiave] as Node2D).queue_redraw()
var griglia: bool = true:
	set(v):
		if griglia == v:
			return
		griglia = v
		if _n_sfondo != null:
			_n_sfondo.queue_redraw()
var fondale: bool = false:
	set(v):
		if fondale == v:
			return
		fondale = v
		_sincronizza_nodi(true)

# Stato interno
var _geo = null
var _zoom: float = 1.0
var _spost: Vector2 = Vector2.ZERO
var _tavola_vista: Dictionary = {}
var _cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _ordine_nodi: Array = []
var _nodi: Dictionary = {}
var _n_sfondo: Node2D
var _n_riempi: Node2D
var _n_contorni: Node2D
var _n_sopra: Node2D
var _scorri_x: HScrollBar
var _scorri_y: VScrollBar
var _pan: bool = false
var _spazio: bool = false
var _riquadro: Rect2 = Rect2()
var _trascina: bool = false
var _gruppo_aperto: bool = false
var _inizio: Vector2 = Vector2.ZERO
var _ultimo_trasco: Vector2 = Vector2.ZERO
var _riquadro_attivo: bool = false
var _riquadro_da: Vector2 = Vector2.ZERO
var _riquadro_shift: bool = false
var _maniglia: int = -1
var _maniglia_pezzo: String = ""
var _maniglia_off: Vector2 = Vector2.ZERO
var _ultimo_clic: Vector2 = Vector2.ZERO
var _ha_clic: bool = false
var _menu_pezzo: String = ""
var _menu_indice: int = -1
var _menu_maniglia: bool = false
var _menu_nomi: Array = []
var _premi_px: Vector2 = Vector2.ZERO
var _mosso: bool = false
var _clic_cambia: bool = false
var _clic_giro: bool = false
var _clic_cand: Array = []
var _rimanda_geo: bool = false
var _sup_rimandate: Array = []


class Disegno extends Node2D:
	var foglio = null
	var ruolo: int = 0
	var pezzo: String = ""

	func _draw() -> void:
		if foglio != null:
			foglio._disegna_nodo(self, ruolo, pezzo)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_CLICK
	clip_contents = true
	_n_sfondo = Disegno.new()
	_n_sfondo.ruolo = 0
	_n_sfondo.foglio = self
	add_child(_n_sfondo)
	_n_riempi = Disegno.new()
	_n_riempi.ruolo = 1
	_n_riempi.foglio = self
	add_child(_n_riempi)
	_n_contorni = Disegno.new()
	_n_contorni.ruolo = 2
	_n_contorni.foglio = self
	add_child(_n_contorni)
	_n_sopra = Disegno.new()
	_n_sopra.ruolo = 3
	_n_sopra.foglio = self
	add_child(_n_sopra)


func _ready() -> void:
	# Barre di scorrimento come nella modalità Semplice (vista_tavolo.gd): figlie per ultime, così il mouse
	# le trova prima del foglio. CP9b: spesse 18, angolo in basso a destra libero (18 px per lato).
	_scorri_x = HScrollBar.new()
	_scorri_x.name = "ScorriX"
	_scorri_y = VScrollBar.new()
	_scorri_y.name = "ScorriY"
	for sb in [_scorri_x, _scorri_y]:
		sb.step = 0.0
		sb.mouse_default_cursor_shape = Control.CURSOR_ARROW
		_stile_barra(sb)
		sb.gui_input.connect(_rotella_barra.bind(sb))
		add_child(sb)
	_scorri_x.anchor_left = 0.0
	_scorri_x.anchor_right = 1.0
	_scorri_x.anchor_top = 1.0
	_scorri_x.anchor_bottom = 1.0
	_scorri_x.offset_left = 0.0
	_scorri_x.offset_top = -18.0
	_scorri_x.offset_right = -18.0
	_scorri_x.offset_bottom = 0.0
	_scorri_y.anchor_left = 1.0
	_scorri_y.anchor_right = 1.0
	_scorri_y.anchor_top = 0.0
	_scorri_y.anchor_bottom = 1.0
	_scorri_y.offset_left = -18.0
	_scorri_y.offset_top = 0.0
	_scorri_y.offset_right = 0.0
	_scorri_y.offset_bottom = -18.0
	_scorri_x.value_changed.connect(_su_scorri_x)
	_scorri_y.value_changed.connect(_su_scorri_y)
	resized.connect(_aggiorna_scorrimento)
	_aggiorna_scorrimento()


## CP9b: stile proprio delle due barre del foglio (binario scuro, cursore arancione, 3 px di margine).
func _stile_barra(sb: ScrollBar) -> void:
	var binario := StyleBoxFlat.new()
	binario.bg_color = Color(0.13, 0.14, 0.16)
	binario.set_corner_radius_all(5)
	binario.set_content_margin_all(3.0)
	var cursore := StyleBoxFlat.new()
	cursore.bg_color = Color(0.95, 0.62, 0.15)
	cursore.set_corner_radius_all(5)
	# CP9c: a zoom alto la corsa è di migliaia di pixel e il cursore si ridurrebbe a pochi pixel. I margini interni
	# del StyleBox del cursore gli danno una misura minima di 40 px nel verso della barra (20 per lato); nell'altro
	# verso restano come sono, così lo spessore della barra resta 18. I due duplicati li ereditano.
	if sb is HScrollBar:
		cursore.content_margin_left = 20.0
		cursore.content_margin_right = 20.0
	else:
		cursore.content_margin_top = 20.0
		cursore.content_margin_bottom = 20.0
	var sopra := cursore.duplicate() as StyleBoxFlat
	sopra.bg_color = cursore.bg_color.lightened(0.35)
	var premuto := cursore.duplicate() as StyleBoxFlat
	premuto.bg_color = cursore.bg_color.darkened(0.35)
	sb.add_theme_stylebox_override("scroll", binario)
	sb.add_theme_stylebox_override("scroll_focus", binario)
	sb.add_theme_stylebox_override("grabber", cursore)
	sb.add_theme_stylebox_override("grabber_highlight", sopra)
	sb.add_theme_stylebox_override("grabber_pressed", premuto)


## CP9b: la rotella sopra una barra scorre quel solo asse e non tocca lo zoom.
func _rotella_barra(event: InputEvent, sb: ScrollBar) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return
	if mb.button_index != MOUSE_BUTTON_WHEEL_UP and mb.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return
	var verso := -1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
	sb.value = sb.value + verso * maxf(float(sb.page) * 0.1, 1.0)
	sb.accept_event()


func _su_scorri_x(v: float) -> void:
	_spost.x = -v * _zoom
	_applica_vista(false)


func _su_scorri_y(v: float) -> void:
	_spost.y = -v * _zoom
	_applica_vista(false)


## Limiti, pagina e posizione delle barre: campo = tavolo allargato per lato di 0.9 * vista su ogni asse
## (CP9c: niente più 500 unità fisse, che a zoom alto lasciavano il tavolo fuori dallo schermo), poi unito alla
## parte che si vede.
func _aggiorna_scorrimento() -> void:
	if _scorri_x == null:
		return
	var vis := documento != null
	_scorri_x.visible = vis
	_scorri_y.visible = vis
	if not vis:
		return
	var t: Dictionary = documento.tavola if documento.tavola is Dictionary else {}
	var l := float(t.get("left", 0.0))
	var tp := float(t.get("top", 0.0))
	var r := float(t.get("right", 952.0))
	var b := float(t.get("bottom", 2162.0))
	var vista := Rect2(-_spost / _zoom, _dimensione() / _zoom)
	var mx := 0.9 * vista.size.x
	var my := 0.9 * vista.size.y
	var campo := Rect2(l - mx, tp - my, maxf(r - l, 0.0) + 2.0 * mx, maxf(b - tp, 0.0) + 2.0 * my)
	campo = campo.merge(vista)
	for coppia in [[_scorri_x, 0], [_scorri_y, 1]]:
		var sb: ScrollBar = coppia[0]
		var a: int = coppia[1]
		# Cambiare page (e i limiti) fa emettere value_changed da Godot col valore VECCHIO, che qui rimetterebbe
		# _spost indietro: si aggiornano i valori coi segnali spenti (come in vista_tavolo.gd).
		sb.set_block_signals(true)
		sb.min_value = campo.position[a]
		sb.max_value = campo.end[a]
		sb.page = vista.size[a]
		sb.set_value_no_signal(vista.position[a])
		sb.set_block_signals(false)


# ---------------------------------------------------------------- documento

func imposta_documento(d) -> void:
	if documento != null:
		if documento.cambiato.is_connected(_su_cambiato):
			documento.cambiato.disconnect(_su_cambiato)
		if documento.selezione_cambiata.is_connected(_su_selezione):
			documento.selezione_cambiata.disconnect(_su_selezione)
	documento = d
	_cache.clear()
	_mesh_cache.clear()
	if _geo == null and ClassDB.class_exists("GeometriaVPX"):
		_geo = ClassDB.instantiate("GeometriaVPX")
	if documento != null:
		documento.cambiato.connect(_su_cambiato)
		documento.selezione_cambiata.connect(_su_selezione)
		var t = documento.tavola
		_tavola_vista = (t as Dictionary).duplicate(true) if t is Dictionary else {}
		if _geo != null:
			_geo.tavolo(documento.per_geometria())
	else:
		_tavola_vista = {}
	_sincronizza_nodi(true)
	_n_sfondo.queue_redraw()
	_n_sopra.queue_redraw()
	_aggiorna_scorrimento()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.55, 0.57, 0.60), true)


func _su_selezione() -> void:
	_n_sopra.queue_redraw()


func _su_cambiato(nomi: Array) -> void:
	if documento == null:
		return
	var t = documento.tavola
	var tavola_cambiata: bool = t is Dictionary and t != _tavola_vista
	var sup: Array = []
	for n in nomi:
		var nm := str(n)
		if not documento.pezzi.has(nm):
			sup.append(nm)
			continue
		var ty := str((documento.pezzi[nm] as Dictionary).get("$type", ""))
		if ty == "surface" or ty == "ramp":
			sup.append(nm)
	var tutto: bool = tavola_cambiata or nomi.is_empty()
	if tavola_cambiata and t is Dictionary:
		_tavola_vista = (t as Dictionary).duplicate(true)
		if _geo != null:
			_geo.tavolo(documento.per_geometria())
	if tutto:
		_invalida_tutto()
	else:
		for n in nomi:
			_invalida(str(n))
		if not sup.is_empty():
			if _trascina or _maniglia >= 0:
				_rimanda_geo = true
				for s in sup:
					if not _sup_rimandate.has(str(s)):
						_sup_rimandate.append(str(s))
			else:
				if _geo != null:
					_geo.tavolo(documento.per_geometria())
				for n in documento.ordine:
					var nm2 := str(n)
					if not documento.pezzi.has(nm2):
						continue
					if sup.has(str((documento.pezzi[nm2] as Dictionary).get("surface", ""))):
						_invalida(nm2)
	_sincronizza_nodi(false)


## Aggiorna la geometria rimandata durante un trascinamento (solo in _lascia).
func _aggiorna_geo_rimandata() -> void:
	if not _rimanda_geo:
		return
	_rimanda_geo = false
	var sup: Array = _sup_rimandate.duplicate()
	_sup_rimandate.clear()
	if documento == null:
		return
	if _geo != null:
		_geo.tavolo(documento.per_geometria())
	for s in sup:
		_invalida(str(s))
	for n in documento.ordine:
		var nm2 := str(n)
		if not documento.pezzi.has(nm2):
			continue
		if sup.has(str((documento.pezzi[nm2] as Dictionary).get("surface", ""))):
			_invalida(nm2)


func _invalida(nm: String) -> void:
	_cache.erase(nm)
	if documento == null or not documento.pezzi.has(nm):
		_mesh_cache.erase(nm)
	if _nodi.has(nm):
		var d: Dictionary = _nodi[nm]
		(d["r"] as Node2D).queue_redraw()
		(d["c"] as Node2D).queue_redraw()
	if documento != null and documento.selezione is Array and (documento.selezione as Array).has(nm):
		_n_sopra.queue_redraw()


func _invalida_tutto() -> void:
	_cache.clear()
	for nm in _mesh_cache.keys():
		if documento == null or not documento.pezzi.has(str(nm)):
			_mesh_cache.erase(nm)
	for nm in _nodi:
		var d: Dictionary = _nodi[nm]
		(d["r"] as Node2D).queue_redraw()
		(d["c"] as Node2D).queue_redraw()


func _sul_fondale(pz: Dictionary) -> bool:
	var t := str(pz.get("$type", ""))
	if t == "dispreel" or t == "textbox":
		return true
	return bool(pz.get("desktop_backdrop", false))


func _visibile(nm: String) -> bool:
	if documento == null or not documento.pezzi.has(nm):
		return false
	var cur := nm
	var visti: Array = []
	while cur != "" and documento.pezzi.has(cur) and not visti.has(cur):
		visti.append(cur)
		var pz: Dictionary = documento.pezzi[cur]
		if not bool(pz.get("ui_visible", true)):
			return false
		cur = str(pz.get("part_group", ""))
	return true


func _in_lista(nm: String) -> bool:
	if documento == null or not documento.pezzi.has(nm):
		return false
	var pz: Dictionary = documento.pezzi[nm]
	if _sul_fondale(pz) != fondale:
		return false
	return _visibile(nm)


func _sincronizza_nodi(forza: bool = false) -> void:
	var lista: Array = []
	if documento != null:
		for n in documento.ordine:
			var nm := str(n)
			if documento.pezzi.has(nm) and _in_lista(nm):
				lista.append(nm)
	if not forza and lista == _ordine_nodi and _nodi.size() == lista.size():
		return
	for nm in _nodi:
		var d: Dictionary = _nodi[nm]
		var r: Node2D = d["r"]
		var c: Node2D = d["c"]
		if r.get_parent() != null:
			r.get_parent().remove_child(r)
		if c.get_parent() != null:
			c.get_parent().remove_child(c)
		r.queue_free()
		c.queue_free()
	_nodi.clear()
	_ordine_nodi = lista
	for nm in lista:
		var r2 := Disegno.new()
		r2.ruolo = 1
		r2.pezzo = nm
		r2.foglio = self
		var c2 := Disegno.new()
		c2.ruolo = 2
		c2.pezzo = nm
		c2.foglio = self
		_n_riempi.add_child(r2)
		_n_contorni.add_child(c2)
		_nodi[nm] = {"r": r2, "c": c2}
	_applica_vista(false)


# ---------------------------------------------------------------- tratti

func _tratti_per(nm: String) -> Dictionary:
	if _cache.has(nm):
		return _cache[nm]
	var p1: Array = []
	var p2: Array = []
	if _geo != null and documento != null and documento.pezzi.has(nm):
		var pz: Dictionary = documento.pezzi[nm]
		var copia: Dictionary = (pz as Dictionary).duplicate(true)
		copia["name"] = nm
		if str(pz.get("$type", "")) == "primitive" and bool(pz.get("use_mesh", false)):
			var chiave: Array = [str(documento.cartella_mesh(pz)), str(pz.get("mesh", "")), str(pz.get("mesh_file", ""))]
			var md = null
			if _mesh_cache.has(nm):
				var mez = _mesh_cache[nm]
				if mez is Dictionary and mez.get("chiave") == chiave:
					md = mez.get("dati", false)
			if md == null:
				letture_mesh += 1
				var q: Dictionary = MeshPro.con_mesh(documento.cartella_mesh(pz), copia)
				md = q["mesh_dati"] if q.get("mesh_dati") is Dictionary else false
				_mesh_cache[nm] = {"chiave": chiave, "dati": md}
			if md is Dictionary:
				copia["mesh_dati"] = md
		p1 = _geo.disegno(copia, 1)
		p2 = _geo.disegno(copia, 2)
	var sp := false
	var px := false
	for lista in [p1, p2]:
		for tr0 in lista:
			var tr: Dictionary = tr0
			if int(tr.get("spessore", 0)) > 0 and (int(tr.get("t", 0)) != 5 or bool(tr.get("tratteggio", false))):
				sp = true
			if int(tr.get("t", 0)) == 3:
				px = true
	var e := {"p1": p1, "p2": p2, "sp": sp, "px": px}
	_cache[nm] = e
	return e


func tratti(nm: String) -> Array:
	if not _in_lista(nm):
		return []
	var e := _tratti_per(nm)
	return [e["p1"], e["p2"]]


# ---------------------------------------------------------------- vista

func a_tavolo(pixel: Vector2) -> Vector2:
	return (pixel - _spost) / _zoom


func a_pixel(vpu: Vector2) -> Vector2:
	return vpu * _zoom + _spost


func _applica_vista(ridisegna: bool) -> void:
	var s := Vector2(_zoom, _zoom)
	for n in [_n_sfondo, _n_riempi, _n_contorni, _n_sopra]:
		(n as Node2D).scale = s
		(n as Node2D).position = _spost
	_aggiorna_scorrimento()
	if not ridisegna:
		return
	for nm in _nodi:
		var e = _cache.get(nm, null)
		if e != null and (bool(e.get("sp", false)) or bool(e.get("px", false))):
			var d: Dictionary = _nodi[nm]
			(d["r"] as Node2D).queue_redraw()
			(d["c"] as Node2D).queue_redraw()
	if documento != null and not (documento.selezione as Array).is_empty():
		_n_sopra.queue_redraw()


func _dimensione() -> Vector2:
	var dim := size
	if dim.x <= 1.0 or dim.y <= 1.0:
		dim = get_viewport_rect().size if is_inside_tree() else Vector2(1024.0, 768.0)
	if dim.x <= 1.0 or dim.y <= 1.0:
		dim = Vector2(1024.0, 768.0)
	return dim


func _inquadra_box(box: Rect2) -> void:
	if box.size.x <= 0.0 or box.size.y <= 0.0:
		return
	var dim := _dimensione()
	var z := minf(dim.x / box.size.x, dim.y / box.size.y) * 0.97
	_zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	_spost = dim * 0.5 - box.get_center() * _zoom
	_applica_vista(true)


func inquadra_tutto() -> void:
	if documento == null:
		return
	var t: Dictionary = documento.tavola if documento.tavola is Dictionary else {}
	var l := float(t.get("left", 0.0))
	var tp := float(t.get("top", 0.0))
	var r := float(t.get("right", 952.0))
	var b := float(t.get("bottom", 2162.0))
	if r <= l or b <= tp:
		return
	_inquadra_box(Rect2(l, tp, r - l, b - tp))


func _acc(box: Array, pt: Vector2) -> void:
	if not box[0]:
		box[0] = true
		box[1] = pt
		box[2] = pt
	else:
		box[1] = Vector2(minf(box[1].x, pt.x), minf(box[1].y, pt.y))
		box[2] = Vector2(maxf(box[2].x, pt.x), maxf(box[2].y, pt.y))


func _acc_limiti(box: Array, nm: String) -> void:
	if documento == null or not documento.pezzi.has(nm):
		return
	var e := _tratti_per(nm)
	for k in ["p1", "p2"]:
		for tr0 in e[k]:
			var tr: Dictionary = tr0
			var t := int(tr.get("t", 0))
			var q: PackedVector2Array = tr.get("p", PackedVector2Array())
			if t == 2 or t == 3:
				if q.size() < 1:
					continue
				var rr := float(tr.get("r", 0.0))
				if t == 3:
					rr /= maxf(_zoom, 0.0001)
				_acc(box, q[0] - Vector2(rr, rr))
				_acc(box, q[0] + Vector2(rr, rr))
			else:
				for pt in q:
					_acc(box, pt)


func _limiti(nm: String) -> Array:
	var box := [false, Vector2.ZERO, Vector2.ZERO]
	_acc_limiti(box, nm)
	if not box[0]:
		return [false, Rect2()]
	return [true, Rect2(box[1], box[2] - box[1])]


func inquadra(nomi: Array) -> void:
	if documento == null:
		return
	var box := [false, Vector2.ZERO, Vector2.ZERO]
	for n in nomi:
		_acc_limiti(box, str(n))
	if not box[0]:
		return
	_inquadra_box(Rect2(box[1], box[2] - box[1]))


func _zoom_a(pixel: Vector2, fattore: float) -> void:
	var z2 := clampf(_zoom * fattore, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(z2, _zoom):
		return
	var w := a_tavolo(pixel)
	_zoom = z2
	_spost = pixel - w * _zoom
	_applica_vista(true)
	posizione.emit(w)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_a(mb.position, FATTORE_ZOOM)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_a(mb.position, 1.0 / FATTORE_ZOOM)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_pan = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _spazio or Input.is_key_pressed(KEY_SPACE):
					_pan = true
				else:
					_premi(mb.position, mb.shift_pressed, mb.double_click)
			elif _pan:
				_pan = false
			else:
				_lascia()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_menu(mb.position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _pan:
			_spost += mm.relative
			_applica_vista(false)
		else:
			_trascina_a(mm.position)
		posizione.emit(a_tavolo(mm.position))
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.keycode == KEY_SPACE:
			_spazio = k.pressed
		elif k.pressed:
			if _tasto(k):
				accept_event()


# ---------------------------------------------------------------- scegliere, trascinare, creare

func _ridisegna_sopra() -> void:
	if _n_sopra != null:
		_n_sopra.queue_redraw()


func _apri_gruppo() -> void:
	if documento == null:
		return
	if _gruppo_aperto:
		documento.fine_gruppo()
	documento.inizia_gruppo()
	_gruppo_aperto = true


func _chiudi_gruppo() -> void:
	if _gruppo_aperto and documento != null:
		documento.fine_gruppo()
	_gruppo_aperto = false


func _sel() -> Array:
	if documento == null or not (documento.selezione is Array):
		return []
	return (documento.selezione as Array).duplicate()


## Pezzi da scegliere cliccando nm: solo nm, oppure tutta la collezione se la collezione ha group_elements.
func _con_collezione(nm: String) -> Array:
	var out: Array = [nm]
	if documento == null:
		return out
	for cn in documento.collezioni:
		var col = documento.collezioni[cn]
		if not (col is Dictionary) or not bool((col as Dictionary).get("group_elements", false)):
			continue
		var parti = (col as Dictionary).get("parts", [])
		if not (parti is Array) or not (parti as Array).has(nm):
			continue
		for x in parti:
			var n2 := str(x)
			if documento.pezzi.has(n2) and not out.has(n2):
				out.append(n2)
	return out


func _dp_xy(dp) -> Vector2:
	if dp is Dictionary and (dp as Dictionary).get("center") is Dictionary:
		var c: Dictionary = (dp as Dictionary)["center"]
		return Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0)))
	return Vector2.ZERO


## Maniglia sotto p: [trovata, pezzo, indice, centro].
func _maniglia_sotto(p: Vector2) -> Array:
	if documento == null:
		return [false, "", -1, Vector2.ZERO]
	var raggio := (RAGGIO_MANIGLIA + 2.0) / maxf(_zoom, 0.0001)
	for s in _sel():
		var nm := str(s)
		if not documento.pezzi.has(nm):
			continue
		if bool((documento.pezzi[nm] as Dictionary).get("ui_locked", false)):
			continue
		var dps = (documento.pezzi[nm] as Dictionary).get("dragpoints", [])
		if not (dps is Array):
			continue
		for j in (dps as Array).size():
			var c := _dp_xy((dps as Array)[j])
			if c.distance_to(p) <= raggio:
				return [true, nm, j, c]
	return [false, "", -1, Vector2.ZERO]


func _premi(pixel: Vector2, shift: bool, doppio: bool) -> void:
	if documento == null:
		return
	var p := a_tavolo(pixel)
	_premi_px = pixel
	_mosso = false
	_clic_cambia = false
	_clic_cand = []
	_clic_giro = false
	if strumento != "":
		var nuovo: String = documento.aggiungi(strumento, p)
		strumento = ""
		if nuovo != "":
			documento.seleziona([nuovo])
			creato.emit(nuovo)
		return
	var m := _maniglia_sotto(p)
	if m[0]:
		_maniglia_pezzo = str(m[1])
		_maniglia = int(m[2])
		_maniglia_off = (m[3] as Vector2) - p
		_ridisegna_sopra()
		return
	if doppio and _aggiungi_punto(p):
		return
	var cand: Array = colpiti(pixel)
	if cand.is_empty():
		_ha_clic = true
		_ultimo_clic = p
		if not shift:
			documento.seleziona([])
		_riquadro_attivo = true
		_riquadro_da = p
		_riquadro_shift = shift
		_riquadro = Rect2(p, Vector2.ZERO)
		_ridisegna_sopra()
		return
	var sel := _sel()
	var scelto := str(cand[0])
	var vicino := _ha_clic and p.distance_to(_ultimo_clic) <= ANTEPRIMA / maxf(_zoom, 0.0001)
	if shift:
		if vicino and sel.size() == 1:
			var i := cand.find(str(sel[0]))
			if i >= 0:
				scelto = str(cand[(i + 1) % cand.size()])
		_ha_clic = true
		_ultimo_clic = p
		var nomi := _con_collezione(scelto)
		var nuova := sel
		if sel.has(scelto):
			for n in nomi:
				nuova.erase(n)
		else:
			for n in nomi:
				if not nuova.has(n):
					nuova.append(n)
		documento.seleziona(nuova)
		_trascina = true
		_inizio = p
		_ultimo_trasco = Vector2.ZERO
		return
	_ha_clic = true
	_ultimo_clic = p
	var gia_scelto := false
	for c in cand:
		if sel.has(str(c)):
			gia_scelto = true
			break
	if gia_scelto:
		# la scelta non cambia: si prepara il trascinamento, il cambio si fa in _lascia se non ci si muove
		_clic_cambia = true
		_clic_cand = cand.duplicate()
		_clic_giro = vicino and sel.size() == 1
	else:
		documento.seleziona(_con_collezione(scelto))
	_trascina = true
	_inizio = p
	_ultimo_trasco = Vector2.ZERO


func _lascia() -> void:
	if documento == null:
		return
	if _maniglia >= 0:
		_maniglia = -1
		_maniglia_pezzo = ""
		_mosso = false
		_chiudi_gruppo()
		_aggiorna_geo_rimandata()
		_ridisegna_sopra()
		return
	if _riquadro_attivo:
		_riquadro_attivo = false
		_mosso = false
		var r := _riquadro
		_riquadro = Rect2()
		var dentro: Array = []
		if r.size.x > 0.0 and r.size.y > 0.0:
			for nm in _ordine_nodi:
				var lim := _limiti(nm)
				if lim[0] and _dentro(lim[1], r):
					dentro.append(nm)
		documento.seleziona(dentro, _riquadro_shift)
		_ridisegna_sopra()
		return
	var mosso := _mosso
	_trascina = false
	_mosso = false
	if not mosso and _clic_cambia:
		var sel := _sel()
		var cand := _clic_cand
		if not cand.is_empty():
			if sel.size() > 1:
				documento.seleziona(_con_collezione(str(cand[0])))
			elif sel.size() == 1 and _clic_giro:
				var i := cand.find(str(sel[0]))
				if i >= 0:
					documento.seleziona(_con_collezione(str(cand[(i + 1) % cand.size()])))
	_clic_cambia = false
	_clic_cand = []
	_clic_giro = false
	_chiudi_gruppo()
	_aggiorna_geo_rimandata()


static func _dentro(lim: Rect2, r: Rect2) -> bool:
	var e := 0.0001
	return lim.position.x >= r.position.x - e and lim.position.y >= r.position.y - e \
		and lim.end.x <= r.end.x + e and lim.end.y <= r.end.y + e


func _trascina_a(pixel: Vector2) -> void:
	if documento == null:
		return
	var p := a_tavolo(pixel)
	if _maniglia >= 0:
		if not _mosso:
			if pixel.distance_to(_premi_px) <= 3.0:
				return
			_mosso = true
			_apri_gruppo()
		var c := p + _maniglia_off
		if aggancia_griglia and passo_griglia > 0.0:
			c = Vector2(roundf(c.x / passo_griglia) * passo_griglia, roundf(c.y / passo_griglia) * passo_griglia)
		documento.imposta([_maniglia_pezzo], "dragpoints.%d.center.x" % _maniglia, c.x)
		documento.imposta([_maniglia_pezzo], "dragpoints.%d.center.y" % _maniglia, c.y)
		return
	if _riquadro_attivo:
		_riquadro = Rect2(Vector2(minf(_riquadro_da.x, p.x), minf(_riquadro_da.y, p.y)),
			Vector2(absf(p.x - _riquadro_da.x), absf(p.y - _riquadro_da.y)))
		_ridisegna_sopra()
		return
	if not _trascina:
		return
	if not _mosso:
		if pixel.distance_to(_premi_px) <= 3.0:
			return
		_mosso = true
		_apri_gruppo()
	var d := p - _inizio
	if aggancia_griglia and passo_griglia > 0.0:
		d = Vector2(roundf(d.x / passo_griglia) * passo_griglia, roundf(d.y / passo_griglia) * passo_griglia)
	var passi := d - _ultimo_trasco
	if passi == Vector2.ZERO:
		return
	_ultimo_trasco = d
	documento.sposta(_sel(), passi)


func _tasto(k: InputEventKey) -> bool:
	if k.keycode == KEY_ESCAPE:
		var fatto := false
		if strumento != "":
			strumento = ""
			strumento_finito.emit()
			fatto = true
		if documento != null and not _sel().is_empty():
			documento.seleziona([])
			fatto = true
		return fatto
	if documento == null:
		return false
	var sel := _sel()
	if k.keycode == KEY_DELETE:
		if not sel.is_empty():
			documento.cancella(sel)
			return true
		return false
	if sel.is_empty():
		return false
	var u := (10.0 if k.shift_pressed else 1.0) / maxf(_zoom, 0.0001)
	var d := Vector2.ZERO
	match k.keycode:
		KEY_LEFT:
			d = Vector2(-u, 0.0)
		KEY_RIGHT:
			d = Vector2(u, 0.0)
		KEY_UP:
			d = Vector2(0.0, -u)
		KEY_DOWN:
			d = Vector2(0.0, u)
		_:
			return false
	documento.sposta(sel, d)
	return true


## Doppio clic sul lato di un pezzo scelto con dragpoints: aggiunge un punto del mouse.
func _aggiungi_punto(p: Vector2) -> bool:
	if documento == null:
		return false
	var tol := ANTEPRIMA / maxf(_zoom, 0.0001)
	for s in _sel():
		var nm := str(s)
		if not documento.pezzi.has(nm):
			continue
		var pz: Dictionary = documento.pezzi[nm]
		if bool(pz.get("ui_locked", false)):
			continue
		var dps = pz.get("dragpoints", [])
		if not (dps is Array) or (dps as Array).size() < 2:
			continue
		var n := (dps as Array).size()
		var chiusa := str(pz.get("$type", "")) != "ramp"
		var conti := n if chiusa else n - 1
		var migliore := -1
		var dmin := INF
		for j in conti:
			var a := _dp_xy((dps as Array)[j])
			var b := _dp_xy((dps as Array)[(j + 1) % n])
			var dd := _dist_seg(p, a, b)
			if dd < dmin:
				dmin = dd
				migliore = j
		var sul_lato := migliore >= 0 and dmin <= tol
		if not sul_lato:
			var tratti := _tratti_per(nm)
			for tr0 in tratti["p2"]:
				var tr: Dictionary = tr0
				if not bool(tr.get("colpibile", false)):
					continue
				if _colpisce(tr, p, tol, true):
					sul_lato = true
					break
		if not sul_lato or migliore < 0:
			continue
		var nuovi: Array = []
		for j in n:
			nuovi.append(((dps as Array)[j] as Dictionary).duplicate(true))
		var np: Dictionary = (nuovi[migliore] as Dictionary).duplicate(true)
		np["center"] = {"x": p.x, "y": p.y}
		np["slingshot"] = bool(((dps as Array)[migliore] as Dictionary).get("slingshot", false))
		nuovi.insert(migliore + 1, np)
		documento.imposta([nm], "dragpoints", nuovi)
		return true
	return false


func _minimo_punti(tipo: String) -> int:
	if tipo == "surface" or tipo == "rubber":
		return 3
	return 2


func _menu(pixel: Vector2) -> void:
	if documento == null:
		return
	var p := a_tavolo(pixel)
	var m := _maniglia_sotto(p)
	if m[0]:
		var nm := str(m[1])
		var i := int(m[2])
		var pz: Dictionary = documento.pezzi[nm]
		var tipo := str(pz.get("$type", ""))
		var dps = pz.get("dragpoints", [])
		var nomi: Array = ["Liscio"]
		if tipo == "surface":
			nomi.append("Fionda")
		if dps is Array and (dps as Array).size() > _minimo_punti(tipo):
			nomi.append("Togli punto")
		_menu_maniglia = true
		_menu_pezzo = nm
		_menu_indice = i
		menu_richiesto.emit(nomi, pixel)
		return
	var cand: Array = colpiti(pixel)
	if cand.is_empty():
		return
	var lista: Array = []
	for c in cand:
		if lista.size() >= 20:
			break
		lista.append(str(c))
	_menu_maniglia = false
	_menu_pezzo = ""
	_menu_indice = -1
	_menu_nomi = lista
	menu_richiesto.emit(lista, pixel)


## Applica la voce scelta nel menu (dopo menu_richiesto).
func menu_scegli(voce: String) -> void:
	if documento == null:
		return
	if not _menu_maniglia:
		if _menu_nomi.has(voce) and documento.pezzi.has(voce):
			documento.seleziona(_con_collezione(voce))
		return
	if _menu_pezzo == "" or not documento.pezzi.has(_menu_pezzo):
		return
	var nm := _menu_pezzo
	var pz: Dictionary = documento.pezzi[nm]
	var tipo := str(pz.get("$type", ""))
	var dps = pz.get("dragpoints", [])
	if not (dps is Array) or _menu_indice < 0 or _menu_indice >= (dps as Array).size():
		return
	var dp: Dictionary = (dps as Array)[_menu_indice]
	match voce:
		"Liscio":
			documento.imposta([nm], "dragpoints.%d.smooth" % _menu_indice, not bool(dp.get("smooth", false)))
		"Fionda":
			if tipo == "surface":
				documento.imposta([nm], "dragpoints.%d.slingshot" % _menu_indice, not bool(dp.get("slingshot", false)))
		"Togli punto":
			if (dps as Array).size() > _minimo_punti(tipo):
				var nuovi: Array = []
				for j in (dps as Array).size():
					if j != _menu_indice:
						nuovi.append(((dps as Array)[j] as Dictionary).duplicate(true))
				documento.imposta([nm], "dragpoints", nuovi)
				_menu_indice = -1
				_menu_pezzo = ""


# ---------------------------------------------------------------- colpiti

static func _dist_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 <= 1e-12:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _colpisce(tr: Dictionary, p: Vector2, tol: float, contorno: bool = false) -> bool:
	var t := int(tr.get("t", 0))
	var q: PackedVector2Array = tr.get("p", PackedVector2Array())
	match t:
		0:
			return q.size() >= 2 and _dist_seg(p, q[0], q[1]) <= tol
		1, 7:
			if q.size() < 3:
				return false
			if contorno:
				for i in q.size():
					if _dist_seg(p, q[i], q[(i + 1) % q.size()]) <= tol:
						return true
				return false
			return Geometry2D.is_point_in_polygon(p, q)
		2:
			return q.size() >= 1 and p.distance_to(q[0]) <= float(tr.get("r", 0.0))
		3:
			return q.size() >= 1 and p.distance_to(q[0]) <= float(tr.get("r", 0.0)) / maxf(_zoom, 0.0001)
		4:
			if q.size() < 2:
				return false
			for i in q.size() - 1:
				if _dist_seg(p, q[i], q[i + 1]) <= tol:
					return true
			return false
		5:
			if q.size() < 2:
				return false
			for i in range(0, q.size() - 1, 2):
				if _dist_seg(p, q[i], q[i + 1]) <= tol:
					return true
			return false
		6:
			if q.size() < 3:
				return false
			var a := _punti_arco(q, float(tr.get("r", 0.0)))
			for i in a.size() - 1:
				if _dist_seg(p, a[i], a[i + 1]) <= tol:
					return true
			return false
		8:
			if q.size() < 2:
				return false
			return _rett(q).has_point(p)
	return false


func colpiti(pixel: Vector2) -> Array:
	var out: Array = []
	if documento == null:
		return out
	var p := a_tavolo(pixel)
	var tol := ANTEPRIMA / _zoom
	for passata in [2, 1]:
		for i in range(_ordine_nodi.size() - 1, -1, -1):
			var nm: String = _ordine_nodi[i]
			if out.has(nm):
				continue
			var e := _tratti_per(nm)
			var lista: Array = e["p1"] if passata == 1 else e["p2"]
			for tr0 in lista:
				var tr: Dictionary = tr0
				if not bool(tr.get("colpibile", false)):
					continue
				if _colpisce(tr, p, tol):
					out.append(nm)
					break
	return out


# ---------------------------------------------------------------- disegno

func _disegna_nodo(nodo: Node2D, ruolo: int, nm: String) -> void:
	disegni += 1
	match ruolo:
		0:
			_disegna_sfondo(nodo)
		1:
			_disegna_passata(nodo, nm, 1)
		2:
			_disegna_passata(nodo, nm, 2)
		_:
			_disegna_sopra(nodo)


func _ridisegna_riempi() -> void:
	if _nodi == null:
		return
	for nm in _nodi:
		var d: Dictionary = _nodi[nm]
		(d["r"] as Node2D).queue_redraw()


func _col(c: int, a: float) -> Color:
	return Color(float(c & 255) / 255.0, float((c >> 8) & 255) / 255.0, float((c >> 16) & 255) / 255.0, a)


func _larghezza(spessore: int) -> float:
	if spessore <= 0:
		return -1.0
	return float(spessore) / maxf(_zoom, 0.0001)


func _segmenti(r: float) -> int:
	return clampi(int(r * 6.0), 16, 256)


func _rett(q: PackedVector2Array) -> Rect2:
	var a := q[0]
	var b := q[1]
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(b.x - a.x), absf(b.y - a.y)))


func _punti_arco(q: PackedVector2Array, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if q.size() < 3 or r <= 0.0:
		return out
	var c := q[0]
	var a1 := (q[1] - c).angle()
	var a2 := (q[2] - c).angle()
	var d := a2 - a1
	while d > 0.0:
		d -= TAU
	while d <= -TAU:
		d += TAU
	if absf(d) < 1e-6:
		return out
	var n := clampi(int(absf(d) * r / 2.0) + 1, 8, 360)
	out.resize(n + 1)
	for i in n + 1:
		var a := a1 + d * float(i) / float(n)
		out[i] = c + Vector2(cos(a), sin(a)) * r
	return out


func _disegna_sfondo(nodo: Node2D) -> void:
	if documento == null:
		return
	var t: Dictionary = documento.tavola if documento.tavola is Dictionary else {}
	var l := float(t.get("left", 0.0))
	var tp := float(t.get("top", 0.0))
	var r := float(t.get("right", 952.0))
	var b := float(t.get("bottom", 2162.0))
	if r <= l or b <= tp:
		return
	var ret := Rect2(l, tp, r - l, b - tp)
	nodo.draw_rect(ret, COL_SFONDO, true)
	_bordo_rect(nodo, ret, COL_BORDO_TAVOLA, -1.0)
	if griglia and passo_griglia > 0.0:
		var x := ceilf(l / passo_griglia) * passo_griglia
		while x <= r:
			nodo.draw_line(Vector2(x, tp), Vector2(x, b), COL_GRIGLIA, -1.0)
			x += passo_griglia
		var y := ceilf(tp / passo_griglia) * passo_griglia
		while y <= b:
			nodo.draw_line(Vector2(l, y), Vector2(r, y), COL_GRIGLIA, -1.0)
			y += passo_griglia


const COL_TOCCA := Color(1.0, 0.55, 0.1)
const COL_SENTE := Color(0.3, 0.75, 1.0)

## CP11: 2 = la pallina lo tocca, 1 = si accorge di lei, 0 = niente.
static func contatto(p: Dictionary) -> int:
	var t: String = str(p.get("$type", ""))
	match t:
		"flipper", "plunger":
			return 2
		"surface", "ramp", "rubber", "hittarget", "bumper":
			return 2 if bool(p.get("collidable", true)) else 0
		"primitive":
			return 2 if bool(p.get("collidable", true)) and not bool(p.get("toy", false)) else 0
		"trigger", "kicker", "gate", "spinner":
			return 1
	return 0


func _disegna_passata(nodo: Node2D, nm: String, passata: int) -> void:
	if not _in_lista(nm):
		return
	var e := _tratti_per(nm)
	var lista: Array = e["p1"] if passata == 1 else e["p2"]
	var tocco := contatto(documento.pezzi.get(nm, {})) if collisioni else 0
	var forza := 0.25 if collisioni and tocco == 0 else 1.0
	for tr0 in lista:
		var tr: Dictionary = tr0
		if passata == 1:
			if not solido:
				continue
			var c := int(tr.get("riempi", -1))
			if c == -1:
				continue
			_riempi_tratto(nodo, tr, _col(c, 0.5 * forza))
		else:
			var cb := int(tr.get("bordo", -1))
			if cb == -1:
				continue
			var col_b := _col(cb, forza)
			var largo := _larghezza(int(tr.get("spessore", 0)))
			if tocco > 0:
				col_b = COL_TOCCA if tocco == 2 else COL_SENTE
				largo = _larghezza(3)
			_bordo_tratto(nodo, tr, col_b, largo)


func _riempi_tratto(nodo: Node2D, tr: Dictionary, col: Color) -> void:
	var t := int(tr.get("t", 0))
	var q: PackedVector2Array = tr.get("p", PackedVector2Array())
	match t:
		1, 7:
			if q.size() < 3:
				return
			var idx := Geometry2D.triangulate_polygon(q)
			if idx.is_empty():
				return
			var cs := PackedColorArray()
			cs.resize(q.size())
			cs.fill(col)
			RenderingServer.canvas_item_add_triangle_array(nodo.get_canvas_item(), idx, q, cs)
		2:
			if q.size() >= 1:
				var rr := float(tr.get("r", 0.0))
				if rr > 0.0:
					nodo.draw_circle(q[0], rr, col)
		3:
			if q.size() >= 1:
				var rr2 := float(tr.get("r", 0.0)) / maxf(_zoom, 0.0001)
				if rr2 > 0.0:
					nodo.draw_circle(q[0], rr2, col)
		8:
			if q.size() >= 2:
				nodo.draw_rect(_rett(q), col, true)
		_:
			pass


func _bordo_tratto(nodo: Node2D, tr: Dictionary, col: Color, w: float) -> void:
	var t := int(tr.get("t", 0))
	var q: PackedVector2Array = tr.get("p", PackedVector2Array())
	var trat := bool(tr.get("tratteggio", false))
	match t:
		0:
			if q.size() >= 2:
				_segmento(nodo, q[0], q[1], trat, col, w)
		1, 7:
			_polilinea(nodo, q, true, trat, col, w)
		2:
			if q.size() >= 1:
				var rr := float(tr.get("r", 0.0))
				if rr > 0.0:
					nodo.draw_arc(q[0], rr, 0.0, TAU, _segmenti(rr), col, w)
		3:
			if q.size() >= 1:
				var rr2 := float(tr.get("r", 0.0)) / maxf(_zoom, 0.0001)
				if rr2 > 0.0:
					nodo.draw_arc(q[0], rr2, 0.0, TAU, _segmenti(rr2), col, w)
		4:
			_polilinea(nodo, q, false, trat, col, w)
		5:
			if q.size() >= 2:
				if trat or nodo == _n_sopra:
					for i in range(0, q.size() - 1, 2):
						_segmento(nodo, q[i], q[i + 1], trat, col, w)
				else:
					if not tr.has("mesh"):
						tr["mesh"] = _mesh_linee(q)
					var m = tr["mesh"]
					if m != null:
						nodo.draw_mesh(m, null, Transform2D(), col)
		6:
			if q.size() >= 3:
				_polilinea(nodo, _punti_arco(q, float(tr.get("r", 0.0))), false, trat, col, w)
		8:
			if q.size() >= 2:
				_bordo_rect(nodo, _rett(q), col, w)
		_:
			pass


func _polilinea(nodo: Node2D, q: PackedVector2Array, chiusa: bool, trat: bool, col: Color, w: float) -> void:
	if q.size() < 2:
		return
	for i in q.size() - 1:
		_segmento(nodo, q[i], q[i + 1], trat, col, w)
	if chiusa and q.size() >= 3:
		_segmento(nodo, q[q.size() - 1], q[0], trat, col, w)


func _segmento(nodo: Node2D, a: Vector2, b: Vector2, trat: bool, col: Color, w: float) -> void:
	if not trat:
		nodo.draw_line(a, b, col, w)
		return
	var d := b - a
	var lung := d.length()
	if lung <= 0.0001:
		return
	var dir := d / lung
	var s := 0.0
	while s < lung:
		var e := minf(s + DASH, lung)
		nodo.draw_line(a + dir * s, a + dir * e, col, w)
		s += PASSO_DASH


func _mesh_linee(q: PackedVector2Array) -> ArrayMesh:
	var visti := {}
	var vert := PackedVector2Array()
	for i in range(0, q.size() - 1, 2):
		var a := q[i]
		var b := q[i + 1]
		if a == b:
			continue
		if a.x > b.x or (a.x == b.x and a.y > b.y):
			var t := a
			a = b
			b = t
		var k := Vector4(a.x, a.y, b.x, b.y)
		if visti.has(k):
			continue
		visti[k] = true
		vert.append(a)
		vert.append(b)
	if vert.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vert
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	return m


func _bordo_rect(nodo: Node2D, ret: Rect2, col: Color, w: float) -> void:
	var a := ret.position
	var b := ret.position + Vector2(ret.size.x, 0.0)
	var c := ret.position + ret.size
	var d := ret.position + Vector2(0.0, ret.size.y)
	nodo.draw_line(a, b, col, w)
	nodo.draw_line(b, c, col, w)
	nodo.draw_line(c, d, col, w)
	nodo.draw_line(d, a, col, w)


func _disegna_sopra(nodo: Node2D) -> void:
	if _riquadro.size.x > 0.0 and _riquadro.size.y > 0.0:
		_bordo_rect(nodo, _riquadro, COL_SELEZIONE, -1.0)
	if documento == null:
		return
	var sel: Array = documento.selezione if documento.selezione is Array else []
	for i in sel.size():
		var nm := str(sel[i])
		var lim := _limiti(nm)
		if not lim[0]:
			continue
		var ret: Rect2 = lim[1]
		var w := (3.0 if i == 0 else 1.5) / maxf(_zoom, 0.0001)
		_bordo_rect(nodo, ret, COL_SELEZIONE, -1.0)
		var e_sopra := _tratti_per(nm)
		for tr0 in e_sopra["p2"]:
			var tr_sopra: Dictionary = tr0
			_bordo_tratto(nodo, tr_sopra, COL_SELEZIONE, w)
		var pz_sopra: Dictionary = documento.pezzi.get(nm, {})
		var dps_sopra = pz_sopra.get("dragpoints", [])
		if dps_sopra is Array and not (dps_sopra as Array).is_empty():
			var rm := RAGGIO_MANIGLIA / maxf(_zoom, 0.0001)
			for j in (dps_sopra as Array).size():
				var col_m := COL_MANIGLIA
				if nm == _maniglia_pezzo and j == _maniglia:
					col_m = COL_MANIGLIA_PRESA
				elif j > 0:
					col_m = COL_MANIGLIA_ALTRA
				nodo.draw_circle(_dp_xy((dps_sopra as Array)[j]), rm, col_m)
			continue
		var h := 6.0 / maxf(_zoom, 0.0001)
		var punti := [
			ret.position,
			ret.position + Vector2(ret.size.x * 0.5, 0.0),
			ret.position + Vector2(ret.size.x, 0.0),
			ret.position + Vector2(ret.size.x, ret.size.y * 0.5),
			ret.position + ret.size,
			ret.position + Vector2(0.0, ret.size.y * 0.5),
			ret.position + Vector2(ret.size.x * 0.5, ret.size.y),
			ret.position + Vector2(0.0, ret.size.y),
		]
		for pt in punti:
			nodo.draw_rect(Rect2(pt - Vector2(h, h) * 0.5, Vector2(h, h)), COL_SELEZIONE, true)
