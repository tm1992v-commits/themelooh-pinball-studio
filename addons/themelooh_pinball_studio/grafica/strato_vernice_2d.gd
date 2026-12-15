# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## STRATO DI VERNICE (Pinball Editor 2D v0.31, 25/11/2026 – nato per COLOR DOMINATION PINBALL, generico per ogni tavolo).
## Macchie di vernice «timbrate» sul piano del tavolo con gli SPRUZZI (immagini del tavolo, tinte col colore di chi
##   - i timbri si ACCUMULANO in uno strato persistente (SubViewport che non si pulisce): una macchia costa un disegno
##     solo, una volta, quando nasce; poi lo strato è un'immagine e basta (regola della grafica prerenderizzata);
##   - il timbro nuovo SOSTITUISCE il colore sotto (i colori non si mescolano), colore trasparente = cancella;
##   - ombra, contorno nero e rilievo si calcolano in un secondo strato «cotto», SOLO quando cambia qualcosa.
## È SOLO GRAFICA: nessuna collisione, nessun effetto sulla pallina (brief §5: la vernice non crea ostacoli invisibili).
## Dati del tavolo: desc["vernice"] = {"spruzzi": [nomi delle immagini in desc["immagini"]], "px_mm": 1.5,
##   "contorno": 2.5, "rilievo": 0.6, "opacita": 0.92}. Senza spruzzi usa macchie tonde generate.
## Uso: strato.macchia(pos_mm, raggio_mm, colore) · strato.pennellata(a, b, raggio, colore) · strato.cancella(pos, r)
##      strato.pulisci()  · strato.timbri_fatti (contatore, per le prove)
class_name StratoVernice2D
extends Node2D

const SHADER_TIMBRO := preload("res://addons/themelooh_pinball_studio/grafica/shader/timbro.gdshader")
const SHADER_ASPETTO := preload("res://addons/themelooh_pinball_studio/grafica/shader/aspetto_vernice.gdshader")
const MARGINE := 8.0
const LATO_MAX := 2048                 # limite delle texture (Raspberry Pi 4): lo strato non lo supera mai

var k := 1.5                           # pixel dello strato per mm
var spruzzi: Array[Texture2D] = []
var timbri_fatti := 0
var _coda: Array = []                  # [texture|null, pos px, rot, scala, colore] oppure [null, a, b, r, colore]
var _vp_timbri: SubViewport
var _vp_aspetto: SubViewport
var _disegno: Node2D
var _vista: Sprite2D
var _aggiorna_aspetto := 0             # fotogrammi in cui rifare lo strato cotto
var _disco: Texture2D

## Prepara lo strato per il tavolo `desc` (dimensioni in mm).
func prepara(desc: Dictionary) -> void:
	var cfg: Dictionary = desc.get("vernice", {}) if desc.get("vernice") is Dictionary else {}
	var dim: Vector2 = desc.get("dimensioni", Vector2(635, 1240))
	k = clampf(float(cfg.get("px_mm", 1.5)), 0.5, 3.0)
	var lato := maxf(dim.x, dim.y) + 2.0 * MARGINE
	k = minf(k, float(LATO_MAX) / lato)
	var px := Vector2i(ceili((dim.x + 2.0 * MARGINE) * k), ceili((dim.y + 2.0 * MARGINE) * k))
	spruzzi.clear()
	for nome in cfg.get("spruzzi", []):
		var t := PittorePezzi.texture(desc, str(nome))
		if t != null:
			spruzzi.append(t)
	_disco = _crea_disco()
	_vp_timbri = SubViewport.new()
	_vp_timbri.size = px
	_vp_timbri.transparent_bg = true
	_vp_timbri.disable_3d = true
	_vp_timbri.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_vp_timbri.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vp_timbri.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	add_child(_vp_timbri)
	_disegno = Node2D.new()
	var mt := ShaderMaterial.new()
	mt.shader = SHADER_TIMBRO
	_disegno.material = mt
	_disegno.draw.connect(_disegna_timbri)
	_vp_timbri.add_child(_disegno)
	_vp_aspetto = SubViewport.new()
	_vp_aspetto.size = px
	_vp_aspetto.transparent_bg = true
	_vp_aspetto.disable_3d = true
	_vp_aspetto.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp_aspetto)
	var sp := Sprite2D.new()
	sp.centered = false
	sp.texture = _vp_timbri.get_texture()
	var ma := ShaderMaterial.new()
	ma.shader = SHADER_ASPETTO
	ma.set_shader_parameter("outline_px", float(cfg.get("contorno", 2.5)))
	ma.set_shader_parameter("relief", float(cfg.get("rilievo", 0.6)))
	ma.set_shader_parameter("opacita", float(cfg.get("opacita", 0.92)))
	# v0.31: la vernice resta DENTRO i territori (di base sì, se il tavolo ha territori; "solo_territori": false = ovunque)
	if not desc.get("territori", []).is_empty() and bool(cfg.get("solo_territori", true)):
		ma.set_shader_parameter("maschera", _crea_maschera(desc, px))
		ma.set_shader_parameter("usa_maschera", true)
	sp.material = ma
	_vp_aspetto.add_child(sp)
	_vista = Sprite2D.new()
	_vista.centered = false
	_vista.texture = _vp_aspetto.get_texture()
	_vista.position = -Vector2.ONE * MARGINE
	_vista.scale = Vector2.ONE / k
	_vista.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_vista)

## Macchia di vernice a spruzzo: `raggio` in mm, `rot` < -9 = a caso, `indice` < 0 = spruzzo a caso.
func macchia(pos: Vector2, raggio: float, colore: Color, rot := -99.0, indice := -1) -> void:
	var tex: Texture2D = _disco
	if not spruzzi.is_empty():
		tex = spruzzi[indice % spruzzi.size()] if indice >= 0 else spruzzi[randi() % spruzzi.size()]
	var r := rot if rot > -9.0 else randf() * TAU
	# lo spruzzo occupa circa il 70% della sua immagine: la scala porta quel 70% al diametro voluto
	var scala := (raggio * 2.0 * k) / (maxf(tex.get_width(), 1.0) * (0.7 if tex != _disco else 1.0))
	colore.a = 1.0
	_coda.append([tex, (pos + Vector2.ONE * MARGINE) * k, r, scala, colore])
	_segna()

## Striscia di vernice (arma «Raggio», scie): da `a` a `b`, larga 2×raggio mm.
func pennellata(a: Vector2, b: Vector2, raggio: float, colore: Color) -> void:
	colore.a = 1.0
	_coda.append([null, (a + Vector2.ONE * MARGINE) * k, (b + Vector2.ONE * MARGINE) * k, raggio * k, colore])
	_segna()

## Cancella la vernice in un cerchio (robot pulitori, solvente).
func cancella(pos: Vector2, raggio: float) -> void:
	_coda.append([_disco, (pos + Vector2.ONE * MARGINE) * k, 0.0, (raggio * 2.0 * k) / _disco.get_width(), Color(0, 0, 0, 0)])
	_segna()

## Toglie tutta la vernice (nuova partita).
func pulisci() -> void:
	_coda.clear()
	if _vp_timbri == null:
		return
	_vp_timbri.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_disegno.queue_redraw()
	_vp_timbri.render_target_update_mode = SubViewport.UPDATE_ONCE
	_aggiorna_aspetto = 2

func in_attesa() -> int:
	return _coda.size()

func _segna() -> void:
	if _disegno == null:
		return
	_disegno.queue_redraw()
	_vp_timbri.render_target_update_mode = SubViewport.UPDATE_ONCE
	_aggiorna_aspetto = 2

func _process(_delta: float) -> void:
	# lo strato cotto si rifà nel fotogramma del timbro e in quello dopo (l'ordine dei viewport non è garantito)
	if _aggiorna_aspetto > 0 and _vp_aspetto != null:
		_aggiorna_aspetto -= 1
		_vp_aspetto.render_target_update_mode = SubViewport.UPDATE_ONCE

func _disegna_timbri() -> void:
	for st in _coda:
		if st[0] == null:
			var a: Vector2 = st[1]
			var b: Vector2 = st[2]
			var r: float = st[3]
			_disegno.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var dd := b - a
			if dd.length() > 0.01:
				var nrm := dd.normalized().orthogonal() * r
				_disegno.draw_colored_polygon(PackedVector2Array([a + nrm, b + nrm, b - nrm, a - nrm]), st[4])
			var passi := maxi(int(dd.length() / maxf(r * 0.5, 1.0)), 1)
			for i in passi + 1:
				_disegno.draw_circle(a.lerp(b, float(i) / passi), r, st[4])
			timbri_fatti += 1
			continue
		var tex: Texture2D = st[0]
		_disegno.draw_set_transform(st[1], st[2], Vector2.ONE * st[3])
		_disegno.draw_texture(tex, -tex.get_size() * 0.5, st[4])
		timbri_fatti += 1
	_disegno.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_coda.clear()

## Maschera delle zone (bianco dentro i territori, ovali ruotati), stessa misura dello strato. Si calcola UNA volta,
## solo nei riquadri dei territori (pochi pixel), all'avvio.
func _crea_maschera(desc: Dictionary, px: Vector2i) -> Texture2D:
	var img := Image.create(px.x, px.y, false, Image.FORMAT_L8)
	for te in desc.get("territori", []):
		if not te is Dictionary:
			continue
		var c: Vector2 = (Vector2(te["pos"]) + Vector2.ONE * MARGINE) * k
		var dim: Vector2 = Vector2(te.get("dim", Vector2(130, 90))) * k * 0.5
		var ang := float(te.get("angolo", 0.0))
		var rr := maxf(dim.x, dim.y)
		for y in range(maxi(0, int(c.y - rr) - 1), mini(px.y, int(c.y + rr) + 2)):
			for x in range(maxi(0, int(c.x - rr) - 1), mini(px.x, int(c.x + rr) + 2)):
				var q := (Vector2(x + 0.5, y + 0.5) - c).rotated(-ang)
				if (q.x * q.x) / (dim.x * dim.x) + (q.y * q.y) / (dim.y * dim.y) <= 1.0:
					img.set_pixel(x, y, Color(1, 1, 1))
	return ImageTexture.create_from_image(img)

## Macchia tonda di riserva (64 px, bordo un po' irregolare) quando il tavolo non ha spruzzi.
static func _crea_disco() -> Texture2D:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var v := Vector2(x + 0.5, y + 0.5) - c
			var bordo := n * 0.5 * (0.92 + 0.08 * sin(v.angle() * 7.0))
			img.set_pixel(x, y, Color(1, 1, 1, 1) if v.length() < bordo else Color(1, 1, 1, 0))
	return ImageTexture.create_from_image(img)
