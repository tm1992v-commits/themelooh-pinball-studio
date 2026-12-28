# SPDX-License-Identifier: GPL-3.0-or-later
## MP18a: anteprima 2D dei gestori — quadrato piatto del materiale o immagine scelta.
## Ridisegna solo quando cambia un valore: `scatti` conta i ridisegni chiesti.
@tool
class_name AnteprimaPro
extends Control

var scatti: int = 0
var tipo: String = ""                # "", "materiale", "immagine"
var materiale: Dictionary = {}
var texture: Texture2D = null
var _chiave: String = ""

func _ready() -> void:
	custom_minimum_size = Vector2(160, 160)
	clip_contents = true

func mostra_materiale(m: Dictionary) -> void:
	var k := _chiave_materiale(m)
	if tipo == "materiale" and k == _chiave:
		return
	tipo = "materiale"
	materiale = m.duplicate(true)
	texture = null
	_chiave = k
	scatti += 1
	queue_redraw()

func mostra_immagine(t: Texture2D) -> void:
	if t == null:
		svuota()
		return
	if tipo == "immagine" and t == texture:
		return
	tipo = "immagine"
	texture = t
	materiale = {}
	_chiave = str(t.get_size())
	scatti += 1
	queue_redraw()

func svuota() -> void:
	if tipo == "" and materiale.is_empty() and texture == null:
		return
	tipo = ""
	materiale = {}
	texture = null
	_chiave = ""
	scatti += 1
	queue_redraw()

func occupata() -> bool:
	return tipo != "" or not materiale.is_empty() or texture != null

static func _chiave_materiale(m: Dictionary) -> String:
	var chiavi: Array = m.keys()
	chiavi.sort()
	var parti: Array = []
	for k in chiavi:
		parti.append("%s=%s" % [str(k), str(m[k])])
	return "m|" + "|".join(parti)

static func _colore(v: int) -> Color:
	return ProprietaPro._da_bbggrr(v)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# fondo a scacchi
	var passo := 12.0
	var i := 0
	var y := 0.0
	while y < r.size.y:
		var x := 0.0
		var j := i
		while x < r.size.x:
			var c := Color(0.30, 0.30, 0.33) if (j % 2) == 0 else Color(0.22, 0.22, 0.25)
			draw_rect(Rect2(Vector2(x, y), Vector2(passo, passo)), c, true)
			x += passo
			j += 1
		y += passo
		i += 1
	if tipo == "materiale" and not materiale.is_empty():
		_disegna_materiale(r)
	elif tipo == "immagine" and texture != null:
		draw_texture_rect(texture, r, false)

func _disegna_materiale(r: Rect2) -> void:
	var q := r.grow(-6.0)
	if q.size.x <= 0.0 or q.size.y <= 0.0:
		return
	var op := 1.0
	if bool(materiale.get("is_opacity_active", false)):
		op = clampf(float(materiale.get("opacity", 1.0)), 0.0, 1.0)
	var base := _colore(int(materiale.get("base_color", 0xFFFFFF)))
	base.a = op
	draw_rect(q, base, true)
	var lucidita := clampf(1.0 - float(materiale.get("roughness", 0.5)), 0.0, 1.0)
	if lucidita > 0.0:
		var riflesso := _colore(int(materiale.get("glossy_color", 0xFFFFFF)))
		var fascia := Rect2(q.position, Vector2(q.size.x * lucidita, q.size.y))
		draw_rect(fascia, riflesso, true)
