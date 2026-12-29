# SPDX-License-Identifier: GPL-3.0-or-later
## Guida ai comandi disegnata sopra il tavolo, come il «touch overlay» di VUPIICS (LiveUI::UpdateTouchUI).
## Un velo trasparente a schermo intero mostra le zone da toccare, le stesse che legge il tocco (motore/main.gd
## _tocco_script(), in frazioni dello schermo) con i tasti veri presi dall'autoload Comandi.
## Non prende il tocco: mouse_filter = MOUSE_FILTER_IGNORE.
class_name GuidaComandi
extends Control

## Zone toccabili del tavolo, in frazioni dello schermo: quelle di VUPIICS (InputManager.cpp 70-84), togliendo quelle
## che i nostri tavoli non usano (Extra Ball, Magna, Lockbar) e allargando le vicine. Usate sia dalla guida sia dal tocco.
const ZONE := [
	{"rett": Rect2(0.0, 0.0, 0.5, 0.1), "titolo": "GETTONE", "azione": "credito"},
	{"rett": Rect2(0.5, 0.0, 0.5, 0.1), "titolo": "MENU", "azione": "pausa"},
	{"rett": Rect2(0.0, 0.1, 0.5, 0.4), "titolo": "SCOSSA SINISTRA", "azione": "spinta_sx"},
	{"rett": Rect2(0.5, 0.1, 0.5, 0.4), "titolo": "SCOSSA DESTRA", "azione": "spinta_dx"},
	{"rett": Rect2(0.0, 0.5, 0.3, 0.4), "titolo": "PALETTA SINISTRA", "azione": "paletta_sx"},
	{"rett": Rect2(0.3, 0.5, 0.4, 0.5), "titolo": "SCOSSA CENTRALE", "azione": "spinta"},
	{"rett": Rect2(0.7, 0.5, 0.3, 0.4), "titolo": "PALETTA DESTRA", "azione": "paletta_dx"},
	{"rett": Rect2(0.0, 0.9, 0.3, 0.1), "titolo": "START", "azione": "start"},
	{"rett": Rect2(0.7, 0.9, 0.3, 0.1), "titolo": "LANCIO", "azione": "lancio"},
]

## Nomi dei tasti tradotti in italiano; quelli che non sono qui restano com'erano (Shift, Ctrl, lettere, numeri).
const NOMI_TASTI := {
	"Left": "freccia sinistra",
	"Right": "freccia destra",
	"Up": "freccia su",
	"Down": "freccia giù",
	"Space": "Spazio",
	"Enter": "Invio",
	"Escape": "Esc",
}

var font: Font
var colore := Color(1.0, 0.8, 0.28)
var solo_tocco := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	resized.connect(queue_redraw)


## Tasti di un'azione in forma breve: senza i pulsanti del joystick, al massimo i primi due, uniti con «o».
func tasti(azione: String) -> String:
	var scelti := PackedStringArray()
	for voce in Comandi.descrivi(azione).split(", ", false):
		if voce.begins_with("Pulsante") or voce == "Kp Enter":
			continue
		scelti.append(NOMI_TASTI.get(voce, voce))
		if scelti.size() == 2:
			break
	return " o ".join(scelti)


## Azione della zona toccata, "" se fuori. p e dim in pixel.
static func azione_in(p: Vector2, dim: Vector2) -> String:
	if dim.x <= 0.0 or dim.y <= 0.0:
		return ""
	var f := Vector2(p.x / dim.x, p.y / dim.y)
	for zona in ZONE:
		var r: Rect2 = zona["rett"]
		if r.has_point(f):
			return zona["azione"]
	return ""


func _font() -> Font:
	if font == null:
		return ThemeDB.fallback_font
	return font


## Stile del riquadro di una zona, come LiveUI::UpdateTouchUI di VUPIICS: fondo nero alpha 0.35, bordo bianco alpha 0.5
## spesso max(1.5, inset*0.6), angoli arrotondati = lato corto * 0.08.
func _stile(inset: float, lati: Vector2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.5)
	var spessore := int(round(maxf(1.5, inset * 0.6)))
	sb.border_width_left = spessore
	sb.border_width_right = spessore
	sb.border_width_top = spessore
	sb.border_width_bottom = spessore
	sb.set_corner_radius_all(int(round(minf(lati.x, lati.y) * 0.08)))
	sb.anti_aliasing = true
	return sb


## Prepara una scritta di una zona: se supera il 90% della larghezza riduce il corpo (minimo 10) e, se non basta,
## la manda a capo sulle parole nella larghezza del 90% della zona.
func _campo(f: Font, testo: String, colore_testo: Color, corpo: int, larghezza: float) -> Dictionary:
	var c := maxi(corpo, 10)
	while c > 10 and f.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, c).x > larghezza * 0.9:
		c -= 1
	var a_capo := f.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, c).x > larghezza * 0.9
	var larg_capo := larghezza * 0.9
	var altezza: float
	if a_capo:
		altezza = f.get_multiline_string_size(testo, HORIZONTAL_ALIGNMENT_CENTER, larg_capo, c).y
	else:
		altezza = f.get_height(c)
	return {"testo": testo, "colore": colore_testo, "corpo": c, "a_capo": a_capo,
		"larghezza": larghezza, "larg_capo": larg_capo, "altezza": altezza}


## Disegna una scritta centrata in orizzontale in [x, x + campo["larghezza"]], centrata in verticale su centro_y,
## con l'ombra nera spostata di maxf(1, corpo * 0.06).
func _disegna_scritta(f: Font, campo: Dictionary, x: float, centro_y: float) -> void:
	var corpo: int = campo["corpo"]
	var off := maxf(1.0, corpo * 0.06)
	var larghezza: float = campo["larghezza"]
	var ombra := Color(0.0, 0.0, 0.0, 0.8)
	var base := centro_y - float(campo["altezza"]) * 0.5 + f.get_ascent(corpo)
	if campo["a_capo"]:
		var w: float = campo["larg_capo"]
		var px := x + (larghezza - w) * 0.5
		draw_multiline_string(f, Vector2(px + off, base + off), campo["testo"], HORIZONTAL_ALIGNMENT_CENTER, w, corpo, -1, ombra)
		draw_multiline_string(f, Vector2(px, base), campo["testo"], HORIZONTAL_ALIGNMENT_CENTER, w, corpo, -1, campo["colore"])
	else:
		draw_string(f, Vector2(x + off, base + off), campo["testo"], HORIZONTAL_ALIGNMENT_CENTER, larghezza, corpo, ombra)
		draw_string(f, Vector2(x, base), campo["testo"], HORIZONTAL_ALIGNMENT_CENTER, larghezza, corpo, campo["colore"])


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var f := _font()
	# Come LiveUI::UpdateTouchUI: i riquadri stanno dentro il bordo di inset = max(2, lato corto * 0.004).
	var inset := maxf(2.0, minf(size.x, size.y) * 0.004)
	var corpo_base := int(round(clampf(size.y * 0.026, 16.0, 40.0)))
	for zona in ZONE:
		var rett: Rect2 = zona["rett"]
		var riquadro := Rect2(rett.position.x * size.x, rett.position.y * size.y, rett.size.x * size.x, rett.size.y * size.y)
		var interno := riquadro.grow(-inset)
		if interno.size.x <= 0.0 or interno.size.y <= 0.0:
			continue
		draw_style_box(_stile(inset, interno.size), interno)
		var titolo: String = zona["titolo"]
		if titolo.is_empty():
			continue
		var tasto := "" if solo_tocco else tasti(zona["azione"])
		# Corpo = min(clamp(alt * 0.026, 16, 40), alt_zona * 0.4); titolo e tasto insieme restano dentro la zona
		# (nelle zone alte il 10% dello schermo si riducono i corpi se serve).
		var corpo := mini(corpo_base, int(round(riquadro.size.y * 0.4)))
		var campo_titolo := {}
		var campo_tasto := {}
		while true:
			var ct := maxi(corpo, 10)
			campo_titolo = _campo(f, titolo, Color.WHITE, ct, interno.size.x)
			campo_tasto = {} if tasto.is_empty() else _campo(f, tasto, colore, int(round(ct * 0.8)), interno.size.x)
			var intero := float(campo_titolo["altezza"])
			if not campo_tasto.is_empty():
				intero += ct * 0.18 + float(campo_tasto["altezza"])
			if intero <= interno.size.y or corpo <= 10:
				break
			corpo -= 1
		var totale := float(campo_titolo["altezza"])
		if not campo_tasto.is_empty():
			totale += maxi(corpo, 10) * 0.18 + float(campo_tasto["altezza"])
		var y := interno.position.y + (interno.size.y - totale) * 0.5
		_disegna_scritta(f, campo_titolo, interno.position.x, y + float(campo_titolo["altezza"]) * 0.5)
		if not campo_tasto.is_empty():
			y += float(campo_titolo["altezza"]) + maxi(corpo, 10) * 0.18
			_disegna_scritta(f, campo_tasto, interno.position.x, y + float(campo_tasto["altezza"]) * 0.5)
