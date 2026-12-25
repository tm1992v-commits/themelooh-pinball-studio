# SPDX-License-Identifier: GPL-3.0-or-later
## Tabellone dello script senza FlexDMD (25/12/2026): legge tabellone.json della cottura e disegna le scritte
## dello script (dLine(0), dLine(1), sfondo) come immagini della cottura, una per casella di carattere.
extends Node2D

var caselle: Array = []          # [[nome immagine, Rect2], ...] in ordine di disegno (sfondo, poi le lettere)

var _valuta: Callable = Callable()
var _immagine: Callable = Callable()
var _area := Rect2()
var _scena := Vector2(256.0, 64.0)
var _casella := Vector2(12.0, 22.0)
var _righe: Array = []
var _colonne := 0
var _segni := {}
var _testo: Array = []
var _sfondo := ""
var _sfondi: Array = []
var _prima: Array = []
var _tempo := 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

## Legge tabellone.json. Restituisce false se manca o non e' valido.
func prepara(percorso: String, valuta: Callable, immagine: Callable) -> bool:
	_valuta = valuta
	_immagine = immagine
	if not FileAccess.file_exists(percorso):
		return false
	var dato = JSON.parse_string(FileAccess.get_file_as_string(percorso))
	if typeof(dato) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = dato
	var area: Array = d.get("area", []) if typeof(d.get("area", [])) == TYPE_ARRAY else []
	var scena: Array = d.get("scena", []) if typeof(d.get("scena", [])) == TYPE_ARRAY else []
	var casella: Array = d.get("casella", []) if typeof(d.get("casella", [])) == TYPE_ARRAY else []
	if area.size() < 4 or scena.size() < 2 or casella.size() < 2:
		return false
	_area = Rect2(float(area[0]), float(area[1]), float(area[2]), float(area[3]))
	_scena = Vector2(float(scena[0]), float(scena[1]))
	_casella = Vector2(float(casella[0]), float(casella[1]))
	_righe = d.get("righe", []) if typeof(d.get("righe", [])) == TYPE_ARRAY else []
	_colonne = int(d.get("colonne", 0))
	_segni = d.get("segni", {}) if typeof(d.get("segni", {})) == TYPE_DICTIONARY else {}
	_testo = d.get("testo", []) if typeof(d.get("testo", [])) == TYPE_ARRAY else []
	_sfondo = str(d.get("sfondo", ""))
	_sfondi = d.get("sfondi", []) if typeof(d.get("sfondi", [])) == TYPE_ARRAY else []
	_prima = []
	caselle = []
	return true

## Rilegge le scritte dallo script: se non sono cambiate non rifa' niente.
func aggiorna() -> void:
	var nuove: Array = []
	for e in _testo:
		nuove.append(_valuta_testo(str(e)))
	nuove.append(_valuta_testo(_sfondo))
	if nuove == _prima:
		return
	_prima = nuove
	var elenco: Array = []
	var fondo := str(nuove[nuove.size() - 1])
	if fondo != "" and _sfondi.has(fondo):
		elenco.append([fondo, Rect2(_area)])
	var scala := Vector2.ONE
	if _scena.x > 0.0 and _scena.y > 0.0:
		scala = Vector2(_area.size.x / _scena.x, _area.size.y / _scena.y)
	for r in _testo.size():
		if r >= _righe.size():
			break
		var riga := str(nuove[r])
		var dove = _righe[r]
		if typeof(dove) != TYPE_ARRAY or (dove as Array).size() < 2:
			continue
		var rig: Array = dove
		var x0 := float(rig[0])
		var y0 := float(rig[1])
		for c in mini(_colonne, riga.length()):
			var codice := str(riga.unicode_at(c))
			if not _segni.has(codice):
				continue
			var nome = _segni[codice]
			if typeof(nome) != TYPE_STRING or str(nome) == "":
				continue
			var pos := _area.position + Vector2(x0 + float(c) * _casella.x, y0) * scala
			elenco.append([str(nome), Rect2(pos, _casella * scala)])
	caselle = elenco
	queue_redraw()

func _process(delta: float) -> void:
	_tempo += delta
	if _tempo < 0.05:
		return
	_tempo = 0.0
	aggiorna()

func _draw() -> void:
	for voce in caselle:
		if typeof(voce) != TYPE_ARRAY or (voce as Array).size() < 2:
			continue
		var tex: Texture2D = _immagine.call(str(voce[0])) if _immagine.is_valid() else null
		if tex == null:
			continue
		draw_texture_rect(tex, voce[1], false)

## Valore della scritta dello script come testo: null diventa "".
func _valuta_testo(e: String) -> String:
	if e == "" or not _valuta.is_valid():
		return ""
	var r = _valuta.call(e)
	if r == null:
		return ""
	return str(r)
