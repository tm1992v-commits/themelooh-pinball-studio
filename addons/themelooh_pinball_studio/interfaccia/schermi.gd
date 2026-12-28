# SPDX-License-Identifier: GPL-3.0-or-later
## Tabellone dello script e fondale del tavolo disegnati sopra la vista: in Play2D dentro i riquadri della cottura
## (schermo.punteggio e schermo.retro), fuori da Play2D il tabellone nella striscia in alto. Sono due TextureRect che
## non prendono il mouse e restano invisibili finché non c'è niente da mostrare.
extends RefCounted

const Schermo := preload("res://addons/themelooh_pinball_studio/grafica/tabellone/schermo.gd")
const EST_FONDALE := ["png", "jpg", "webp"]
const STRISCIA := Vector2(720.0, 150.0)

var tabellone: TextureRect = null
var fondale: TextureRect = null
var schermo = null

var _tavolo: Object = null
var _lo_mostra_gia := false
var _fondale_tex: Texture2D = null
var _fondale_cercato := false
var _base := Vector2.ZERO
var _dim := Vector2.ZERO
var _k := 1.0
var _largo_st := 0.0
var _riquadro := Rect2()

## Crea i due nodi dentro `padre`, subito dopo il suo primo figlio: fondale sotto, tabellone sopra.
func prepara(padre: Node) -> void:
	if padre == null or tabellone != null:
		return
	fondale = TextureRect.new()
	fondale.name = "FondaleSchermo"
	tabellone = TextureRect.new()
	tabellone.name = "TabelloneSchermo"
	for n in [fondale, tabellone]:
		var t: TextureRect = n
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.visible = false
		t.position = Vector2.ZERO
	var i := 1 if padre.get_child_count() > 0 else 0
	padre.add_child(fondale)
	padre.move_child(fondale, i)
	padre.add_child(tabellone)
	padre.move_child(tabellone, i + 1)
	schermo = Schermo.new()
	tabellone.material = schermo.materiale

## Ogni fotogramma: tabellone (se lo script vero lo fornisce e nessun pezzo del tavolo lo mostra già) e fondale.
func passo(tavolo, vista) -> void:
	if tabellone == null:
		return
	if tavolo != null and tavolo != _tavolo:
		_tavolo = tavolo
		_lo_mostra_gia = _dmd_mostrato_da_pezzi(tavolo)
		_fondale_cercato = false
		_fondale_tex = null
	var pv = vista.play2d_vista() if vista != null and vista.has_method("play2d_vista") else null
	_passo_tabellone(tavolo, pv)
	_passo_fondale(vista, pv)

## Fuori da Play2D: scala del tabellone e posizione centrata nella striscia larga `largo`.
func scala_striscia(k: float, largo: float) -> void:
	_k = k
	_largo_st = largo
	_applica_striscia()

## Riga di misura: aggiornamenti della texture, quanti sul posto, riquadro e fondale.
func riassunto() -> String:
	var agg := int(schermo.aggiornamenti) if schermo != null else 0
	var posto := int(schermo.aggiornamenti_sul_posto) if schermo != null else 0
	return "dmd_aggiornamenti=%d (sul_posto=%d) dmd_riquadro=%s fondale=%s" % [
		agg, posto, str(_riquadro), str(fondale != null and fondale.visible)]

func _passo_tabellone(tavolo, pv) -> void:
	var fot: Dictionary = {}
	if tavolo != null and not _lo_mostra_gia and tavolo.has_method("script_vero_acceso") \
			and tavolo.script_vero_acceso() and tavolo.has_method("script_tavolo"):
		var st = tavolo.script_tavolo()
		if st != null and st.has_method("dammi_dmd"):
			var d = st.dammi_dmd()
			if d is Dictionary:
				fot = d
	var visibile := false
	if not fot.is_empty():
		schermo.aggiorna(fot)
		if schermo.texture != null and tabellone.texture != schermo.texture:
			tabellone.texture = schermo.texture
		if schermo.larghezza > 0 and schermo.altezza > 0:
			schermo.imposta(Color.WHITE, 1.0, 1, 0.0)
			if pv != null:
				if bool(pv.dati.ha_schermo_punteggio):
					_riquadro = _riquadro_play2d(pv.dati.schermo_punteggio, pv)
					_metti(tabellone, _riquadro, Vector2.ONE)
					visibile = true
			else:
				_dim = _dentro_striscia(Vector2(schermo.larghezza, schermo.altezza))
				_base = (STRISCIA - _dim) * 0.5
				_applica_striscia()
				visibile = true
	_mostra(tabellone, visibile)

func _passo_fondale(vista, pv) -> void:
	if fondale == null:
		return
	if pv == null or not bool(pv.dati.ha_schermo_retro):
		_mostra(fondale, false)
		return
	if not _fondale_cercato:
		_fondale_cercato = true
		_fondale_tex = _carica_fondale(vista)
	if _fondale_tex == null:
		_mostra(fondale, false)
		return
	if fondale.texture != _fondale_tex:
		fondale.texture = _fondale_tex
	_metti(fondale, _riquadro_play2d(pv.dati.schermo_retro, pv), Vector2.ONE)
	_mostra(fondale, true)

func _carica_fondale(vista) -> Texture2D:
	var cartella := str(vista.get("_play2d_dati_cartella")) if vista != null else ""
	if cartella == "":
		return null
	_fondale_cercato = true
	for est in EST_FONDALE:
		var fp := cartella.path_join("fondale." + est)
		if FileAccess.file_exists(fp):
			var im := Image.load_from_file(fp)
			if im != null:
				return ImageTexture.create_from_image(im)
	return null

## Vero se un pezzo del tavolo mostra già il DMD (flasher con la proprietà DMD accesa).
func _dmd_mostrato_da_pezzi(tavolo) -> bool:
	var d = tavolo.get("d")
	if not (d is Dictionary):
		return false
	var lista = (d as Dictionary).get("flasher_vivi", [])
	if not (lista is Array):
		return false
	for f in lista:
		if not (f is Dictionary):
			continue
		var prop = (f as Dictionary).get("proprieta", {})
		if prop is Dictionary and bool((prop as Dictionary).get("DMD", false)):
			return true
	return false

func _riquadro_play2d(parti: Array, pv) -> Rect2:
	return Hud.riquadro_play2d(parti, float(pv.fit_x), float(pv.fit_y), _finestra())

func _finestra() -> Vector2:
	if tabellone != null and tabellone.is_inside_tree():
		return tabellone.get_viewport().get_visible_rect().size
	return Vector2.ZERO

## Misura dentro la striscia 720x150 con le proporzioni dell'immagine, il più grande possibile.
func _dentro_striscia(dim: Vector2) -> Vector2:
	if dim.x <= 0.0 or dim.y <= 0.0:
		return Vector2.ZERO
	var s := minf(STRISCIA.x / dim.x, STRISCIA.y / dim.y)
	return dim * s

func _applica_striscia() -> void:
	if tabellone == null or _dim.x <= 0.0 or _dim.y <= 0.0:
		return
	var scala := Vector2(_k, _k)
	if tabellone.scale != scala:
		tabellone.scale = scala
	if tabellone.size != _dim:
		tabellone.size = _dim
	var largo := _largo_st
	if largo <= 0.0 and tabellone.is_inside_tree():
		largo = tabellone.get_viewport().get_visible_rect().size.x
	var p := _base * _k + Vector2((largo - STRISCIA.x * _k) * 0.5, 0.0)
	if tabellone.position != p:
		tabellone.position = p
	_riquadro = Rect2(p, _dim * _k)

func _metti(n: Control, r: Rect2, scala: Vector2) -> void:
	if n.scale != scala:
		n.scale = scala
	if n.position != r.position:
		n.position = r.position
	if n.size != r.size:
		n.size = r.size

func _mostra(n: Control, v: bool) -> void:
	if n.visible != v:
		n.visible = v
