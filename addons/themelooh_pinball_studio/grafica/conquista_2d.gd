# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## GRAFICA DELLA CONQUISTA (Pinball Editor 2D v0.31, 25/11/2026 – Color Domination Pinball, generica).
## Disegna, SENZA toccare fisica e regole:
##   sotto i pezzi:  strato della vernice (StratoVernice2D), contorno e luci dei TERRITORI (colore del proprietario,
##                   lampeggio del preavviso di un attacco rivale)
##   sopra i pezzi:  TORRETTE (piede + canna che ruota) e canne dei CANNONI, proiettili di vernice in volo (con ombra),
##                   gocce che schizzano, spruzzi che si allargano all'impatto, anelli, lampi della bocca
## Costi (regola del Pi): la vernice è un'immagine cotta; le luci dei territori si ridisegnano solo quando cambiano;
## canne = Sprite2D con un'immagine fatta UNA volta (si ruotano e basta); particelle con un tetto (MAX_PARTICELLE).
class_name Conquista2D
extends RefCounted

const MAX_PARTICELLE := 260
const ALTEZZA_TORRETTA := 22.0          # mm (effetto 3D: la canna sta in alto, sopra il piede)

var vista: Vista2D
var desc: Dictionary
var tavolo: TavoloFisico
var regole: RegoleBase
var strato: StratoVernice2D
var _territori_n: Node2D
var _fisso_n: Node2D
var _sopra_n: Node2D
var _canne := {}                        # id -> Sprite2D (torrette e cannoni)
var _tiri: Array = []                   # proiettili: [da, a, t, durata, colore, scala, rot]
var _gocce: Array = []                  # [pos, vel, vita, colore, raggio]
var _pop: Array = []                    # spruzzi d'impatto: [pos, raggio, vita, durata, colore, indice, rot]
var _anelli: Array = []                 # [pos, raggio, vita, durata, colore]
var _preavviso := {}                    # id territorio -> [colore, fine]
var _firma := ""                        # stato dei territori già disegnato (si ridisegna solo se cambia)
var _t := 0.0
var _flash := {}                        # id torretta/cannone -> secondi di lampo
var _navette := {}                      # id torretta «navetta» -> Sprite2D (corpo intero che ruota verso la mira)
var _giro := {}                         # id navetta -> angolo in più durante la RAFFICA (gira veloce)
var _aloni_n: Node2D                    # anelli del colore sotto le navette (si ridisegna solo se c'è una navetta)

static func serve(d: Dictionary) -> bool:
	if not d.get("territori", []).is_empty() or not d.get("torrette", []).is_empty() or d.get("vernice") is Dictionary:
		return true
	for b in d.get("buche", []):
		if str(b.get("tipo", "")) == "cannone":
			return true
	return false

## Parte bassa: va chiamata dopo il piano e le immagini, prima dei pezzi.
func prepara_sotto(v: Vista2D, mondo: Node2D) -> void:
	vista = v
	desc = v.desc
	tavolo = v.tavolo
	regole = v.regole
	strato = StratoVernice2D.new()
	mondo.add_child(strato)
	strato.prepara(desc)
	_territori_n = Node2D.new()
	_territori_n.draw.connect(_disegna_territori)
	mondo.add_child(_territori_n)
	if regole.has_signal("pittura"):
		regole.pittura.connect(_pittura)
	regole.effetto.connect(_effetto)
	tavolo.evento.connect(_evento)

## Parte alta: va chiamata dopo i pezzi del piano (prima delle rampe).
func prepara_sopra(mondo: Node2D) -> void:
	_fisso_n = Node2D.new()
	_fisso_n.draw.connect(_disegna_fisso)
	mondo.add_child(_fisso_n)
	var tex_canna := _immagine_canna()
	for to in desc.get("torrette", []):
		if str(to.get("aspetto_torretta", "torretta")) == "navetta":
			if _aloni_n == null:
				_aloni_n = Node2D.new()
				_aloni_n.draw.connect(_disegna_aloni)
				mondo.add_child(_aloni_n)
			_navette[str(to["id"])] = _crea_navetta(mondo, to)
			continue
		_canne[str(to["id"])] = _crea_canna(mondo, tex_canna, Vector2(to["pos"]), float(to.get("canna", 34.0)), 0.55)
	for b in desc.get("buche", []):
		if str(b.get("tipo", "")) == "cannone":
			_canne[str(b["id"])] = _crea_canna(mondo, tex_canna, Vector2(b["pos"]), float(b.get("canna", 46.0)), 0.85)
	_sopra_n = Node2D.new()
	_sopra_n.draw.connect(_disegna_sopra)
	mondo.add_child(_sopra_n)

func _crea_canna(mondo: Node2D, tex: Texture2D, pos: Vector2, lung: float, spessore: float) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = false
	sp.offset = Vector2(-6.0, -tex.get_height() * 0.5)
	sp.position = pos + VistaCamera.vettore(desc) * ALTEZZA_TORRETTA     # I: la camera di VUPIICS, non un K fisso
	sp.scale = Vector2(lung / tex.get_width(), spessore * 18.0 / tex.get_height())
	mondo.add_child(sp)
	return sp

## di Color Domination. Con un'immagine sul pezzo (comando «immagine») si usa quella (la canna deve guardare a DESTRA);
## senza immagine si usa una navetta disegnata UNA volta (corpo tondo ombreggiato, visiera, canna).
## Misura: «dimensione» mm (se manca: 3,4 × raggio del piede). Sta in alto (ALTEZZA_TORRETTA) come le canne.
func _crea_navetta(mondo: Node2D, to: Dictionary) -> Sprite2D:
	var tex: Texture2D = null
	if PittorePezzi.ha_immagine(to):
		tex = PittorePezzi.texture(desc, str(to["immagine"]["nome"]))
	if tex == null:
		tex = _immagine_navetta()
	var sp := Sprite2D.new()
	sp.texture = tex
	var lato := float(to.get("dimensione", float(to.get("raggio", 13.0)) * 3.4))
	sp.scale = Vector2.ONE * lato / maxf(tex.get_width(), tex.get_height())
	sp.position = Vector2(to["pos"]) + VistaCamera.vettore(desc) * ALTEZZA_TORRETTA
	mondo.add_child(sp)
	return sp

## Navetta di riserva (128 px): sfera ombreggiata grigio-azzurra, fascia scura, visiera chiara verso destra, canna.
static func _immagine_navetta() -> Texture2D:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n * 0.44, n * 0.5)
	var r := n * 0.36
	var luce := Vector2(-0.45, -0.55).normalized()
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var col := Color(0, 0, 0, 0)
			# canna (verso destra)
			if p.x > c.x and p.x < n - 4 and absf(p.y - c.y) < n * 0.075:
				var v := 1.0 - absf(p.y - c.y) / (n * 0.075)
				col = Color(0.25, 0.27, 0.33).lerp(Color(0.8, 0.85, 0.95), v * 0.8)
				if p.x > n - 16:
					col = Color(0.45, 0.95, 1.0).lerp(col, 0.3)
				if absf(p.y - c.y) > n * 0.06 or p.x > n - 6:
					col = Color(0.03, 0.03, 0.05)
			var d := p.distance_to(c)
			if d < r:
				var z := sqrt(maxf(0.0, 1.0 - (d / r) * (d / r)))
				var nrm := Vector3((p.x - c.x) / r, (p.y - c.y) / r, z)
				var lam := clampf(nrm.dot(Vector3(luce.x, luce.y, 0.7).normalized()), 0.0, 1.0)
				col = Color(0.22, 0.25, 0.34).lerp(Color(0.78, 0.82, 0.92), lam)
				# fascia scura a metà e visiera chiara verso la mira
				if absf(p.y - c.y) < r * 0.16:
					col = col.darkened(0.45)
				var a := (p - c).angle()
				if absf(a) < 0.55 and d > r * 0.45 and d < r * 0.9:
					col = Color(0.4, 0.9, 1.0).lerp(Color(1, 1, 1), lam * 0.6)
				if d > r - 3.0:
					col = Color(0.03, 0.03, 0.05)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

## Sotto ogni navetta: base scura e anello del colore (pulsa durante la RAFFICA). Si ridisegna a ogni fotogramma
## solo se il tavolo ha navette (al massimo 1-2: costo minimo).
func _disegna_aloni() -> void:
	var c := _conq()
	var alto := VistaCamera.vettore(desc) * ALTEZZA_TORRETTA
	for to in desc.get("torrette", []):
		var id := str(to["id"])
		if not _navette.has(id):
			continue
		var p: Vector2 = Vector2(to["pos"])
		var lato := float(to.get("dimensione", float(to.get("raggio", 13.0)) * 3.4))
		var col := _colore_torretta(id)
		var in_r := c != null and c.in_raffica(id, tavolo.t_gioco)
		if in_r:
			col = c.colore(1)
		_aloni_n.draw_circle(p + Vector2(4, 6), lato * 0.5, Color(0, 0, 0, 0.45))
		_aloni_n.draw_circle(p + alto, lato * 0.56, Color(0.03, 0.04, 0.08, 0.75))
		var pulsa := 0.5 + 0.5 * sin(_t * (14.0 if in_r else 3.0))
		_aloni_n.draw_arc(p + alto, lato * 0.56, 0, TAU, 48, Color(col, 0.55 + 0.45 * pulsa), 3.0 + (3.0 * pulsa if in_r else 0.0), true)
		if in_r:
			_aloni_n.draw_arc(p + alto, lato * (0.65 + 0.25 * pulsa), 0, TAU, 48, Color(col, 0.5 * (1.0 - pulsa)), 2.0, true)

## Canna di metallo con fascia colorata alla bocca: immagine fatta UNA volta (64×16 px).
static func _immagine_canna() -> Texture2D:
	var w := 64
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var v := 1.0 - absf((y + 0.5) / h - 0.38) * 2.2
		for x in w:
			var c := Color(0.32, 0.34, 0.4).lerp(Color(0.85, 0.88, 0.95), clampf(v, 0.0, 1.0))
			if y == 0 or y == h - 1 or x == w - 1:
				c = Color(0.03, 0.03, 0.05)
			elif x > w - 12 and x < w - 4:
				c = Color(1, 1, 1).lerp(c, 0.25)        # fascia della bocca (si tinge col colore di chi spara)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

# ================================================================ ogni fotogramma
func processa(delta: float) -> void:
	_t += delta
	var tg := tavolo.t_gioco
	for to in desc.get("torrette", []):
		var id := str(to["id"])
		var nv: Sprite2D = _navette.get(id)
		if nv:
			var c0 := _conq()
			if c0 and c0.in_raffica(id, tg):
				_giro[id] = float(_giro.get(id, 0.0)) + delta * 11.0        # gira veloce mentre colora la sua zona
			elif _giro.has(id):
				_giro[id] = lerpf(fposmod(float(_giro[id]) + PI, TAU) - PI, 0.0, minf(1.0, delta * 6.0))
				if absf(float(_giro[id])) < 0.01:
					_giro.erase(id)
			nv.rotation = TavoloFisico.angolo_oscillante(to, tg) + float(_giro.get(id, 0.0))
			nv.modulate = Color(2, 2, 2) if _flash.has(id) else Color.WHITE
			continue
		var sp: Sprite2D = _canne.get(id)
		if sp:
			sp.rotation = TavoloFisico.angolo_oscillante(to, tg)
			sp.modulate = _colore_torretta(id).lerp(Color.WHITE, 0.55) if not _flash.has(id) else Color(2, 2, 2)
	for b in desc.get("buche", []):
		if str(b.get("tipo", "")) == "cannone":
			var sp2: Sprite2D = _canne.get(str(b["id"]))
			if sp2:
				sp2.rotation = TavoloFisico.angolo_oscillante(b, tg)
				sp2.modulate = Color(2, 2, 2) if _flash.has(str(b["id"])) else (Color(1.25, 1.15, 0.9) if tavolo.cannone_carico() else Color.WHITE)
	for id in _flash.keys():
		_flash[id] -= delta
		if _flash[id] <= 0.0:
			_flash.erase(id)
	# proiettili in volo
	var arrivati: Array = []
	for tr in _tiri:
		tr[2] += delta
		if tr[2] >= tr[3]:
			arrivati.append(tr)
	for tr in arrivati:
		_tiri.erase(tr)
		_impatto(tr[1], tr[4], 22.0)
	for g in _gocce:
		g[0] += g[1] * delta
		g[1] *= exp(-3.5 * delta)
		g[2] -= delta
	_gocce = _gocce.filter(func(g): return g[2] > 0.0)
	for p in _pop:
		p[2] -= delta
	_pop = _pop.filter(func(p): return p[2] > 0.0)
	for a in _anelli:
		a[2] -= delta
	_anelli = _anelli.filter(func(a): return a[2] > 0.0)
	for id in _preavviso.keys():
		if tg > float(_preavviso[id][1]):
			_preavviso.erase(id)
	# territori: si ridisegnano solo se cambia lo stato (o mentre lampeggia un preavviso, 10 volte al secondo)
	var firma := _firma_territori()
	if firma != _firma:
		_firma = firma
		_territori_n.queue_redraw()
	if _aloni_n:
		_aloni_n.queue_redraw()
	if _sopra_n and (not _tiri.is_empty() or not _gocce.is_empty() or not _pop.is_empty() or not _anelli.is_empty() or _sopra_n.get_meta("pieno", false)):
		_sopra_n.set_meta("pieno", not (_tiri.is_empty() and _gocce.is_empty() and _pop.is_empty() and _anelli.is_empty()))
		_sopra_n.queue_redraw()

func _conq() -> Conquista:
	var c = regole.get("conquista")
	return c if c is Conquista else null

func _firma_territori() -> String:
	var c := _conq()
	var s := ""
	if c:
		for te in c.territori:
			s += "%s%d%d" % [te["id"], int(c.proprietario[te["id"]]), int(c.luci[te["id"]])]
	if not _preavviso.is_empty():
		s += "p%d" % (int(_t * 10.0) % 2)
	return s

func _colore_torretta(id: String) -> Color:
	var c := _conq()
	if c and tavolo.t_gioco < float(c.torretta_mia.get(id, -1.0)):
		return c.colore(1)
	return Color(0.75, 0.78, 0.85)

# ================================================================ disegni
func _disegna_territori() -> void:
	var n := _territori_n
	var c := _conq()
	for te in desc.get("territori", []):
		var id := str(te["id"])
		var pos: Vector2 = te["pos"]
		var dim: Vector2 = te.get("dim", Vector2(130, 90))
		var ang := float(te.get("angolo", 0.0))
		var sq := int(c.proprietario.get(id, 0)) if c else 0
		var col := c.colore(sq) if c and sq > 0 else Color(0.75, 0.78, 0.85)
		var pts := PackedVector2Array()
		for i in 40:
			var a := TAU * i / 40.0
			pts.append(pos + Vector2(cos(a) * dim.x * 0.5, sin(a) * dim.y * 0.5).rotated(ang))
		pts.append(pts[0])
		var lampeggia := _preavviso.has(id) and int(_t * 10.0) % 2 == 0
		if lampeggia:
			col = _preavviso[id][0]
		n.draw_polyline(pts, Color(0, 0, 0, 0.55), 4.0, true)
		# contorno a trattini (zona del piano, non un muro: la pallina ci passa sopra)
		for i in range(0, 40, 2):
			n.draw_line(pts[i], pts[i + 1], Color(col, 0.9 if sq > 0 or lampeggia else 0.45), 2.2, true)
		# luci di conquista: tante quante «luci», in fila sotto il centro
		var nl := clampi(int(te.get("luci", 3)), 1, 8)
		var accese := int(c.luci.get(id, 0)) if c else 0
		for i in nl:
			var q := pos + Vector2((i - (nl - 1) * 0.5) * 15.0, dim.y * 0.5 - 12.0).rotated(ang)
			n.draw_circle(q + Vector2(1, 2), 6.0, Color(0, 0, 0, 0.6))
			n.draw_circle(q, 5.5, Color(0.05, 0.05, 0.07))
			var on := i < accese or sq == 1
			n.draw_circle(q, 4.3, (c.colore(1) if c else col) if on else Color(0.22, 0.22, 0.26))
			if on:
				n.draw_circle(q - Vector2(1.3, 1.3), 1.6, Color(1, 1, 1, 0.7))

func _disegna_fisso() -> void:
	var n := _fisso_n
	var alto := VistaCamera.vettore(desc) * ALTEZZA_TORRETTA
	for to in desc.get("torrette", []):
		if str(to.get("aspetto_torretta", "torretta")) == "navetta":
			continue
		var p: Vector2 = to["pos"]
		var r := float(to.get("raggio", 13.0))
		# piede: ombra, fianco, cima a cupola, anello scuro (base scura sotto ogni elemento, regola di Color Domination)
		n.draw_circle(p + Vector2(3, 5), r + 3.0, Color(0, 0, 0, 0.45))
		n.draw_rect(Rect2(p.x - r, p.y + alto.y, r * 2.0, -alto.y), Color(0.18, 0.19, 0.23))
		n.draw_circle(p, r, Color(0.14, 0.15, 0.18))
		n.draw_circle(p + alto, r + 1.5, Color(0.03, 0.03, 0.05))
		n.draw_circle(p + alto, r, Color(0.42, 0.44, 0.5))
		n.draw_circle(p + alto - Vector2(r * 0.25, r * 0.25), r * 0.55, Color(0.62, 0.65, 0.72))
	for b in desc.get("buche", []):
		if str(b.get("tipo", "")) != "cannone":
			continue
		var p2: Vector2 = b["pos"]
		var r2 := float(b.get("raggio", 16.0)) + 8.0
		n.draw_arc(p2, r2, 0, TAU, 40, Color(0.03, 0.03, 0.05), 5.0, true)
		n.draw_arc(p2, r2 - 1.5, 0, TAU, 40, Color(0.9, 0.75, 0.25), 2.0, true)
		n.draw_circle(p2 + alto * 0.6, 9.0, Color(0.3, 0.32, 0.38))

func _disegna_sopra() -> void:
	var n := _sopra_n
	for tr in _tiri:
		var f: float = tr[2] / tr[3]
		var p: Vector2 = Vector2(tr[0]).lerp(tr[1], f)
		var alto := VistaCamera.vettore(desc) * (sin(f * PI) * 70.0)
		var tex := _spruzzo(int(tr[5]))
		var s := 0.11
		n.draw_circle(p + Vector2(2, 3), 6.0, Color(0, 0, 0, 0.35))      # ombra sul piano
		if tex:
			n.draw_set_transform(p + alto + VistaCamera.vettore(desc) * (ALTEZZA_TORRETTA * (1.0 - f)), float(tr[6]) + f * 4.0, Vector2.ONE * s)
			n.draw_texture(tex, -tex.get_size() * 0.5, tr[4])
			n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			n.draw_circle(p + alto, 6.0, tr[4])
	for p in _pop:
		var f2: float = 1.0 - p[2] / p[3]
		var tex2 := _spruzzo(int(p[5]))
		if tex2 == null:
			continue
		var sc: float = float(p[1]) * 2.0 / tex2.get_width() * (0.5 + 0.9 * f2)
		var col: Color = p[4]
		col.a = 1.0 - f2
		n.draw_set_transform(p[0], p[6], Vector2.ONE * sc)
		n.draw_texture(tex2, -tex2.get_size() * 0.5, col)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for g in _gocce:
		var cg: Color = g[3]
		cg.a = clampf(g[2] * 2.0, 0.0, 1.0)
		n.draw_circle(g[0], g[4], cg)
	for a in _anelli:
		var f3: float = 1.0 - a[2] / a[3]
		var ca: Color = a[4]
		ca.a = 1.0 - f3
		n.draw_arc(a[0], float(a[1]) * (0.2 + f3), 0, TAU, 48, ca, 4.0 * (1.0 - f3) + 1.0, true)

func _spruzzo(i: int) -> Texture2D:
	if strato == null or strato.spruzzi.is_empty():
		return null
	return strato.spruzzi[absi(i) % strato.spruzzi.size()]

# ================================================================ eventi
func _pittura(cosa: String, d: Dictionary) -> void:
	match cosa:
		"macchia":
			strato.macchia(d["pos"], float(d.get("raggio", 20.0)), d["colore"])
			_schizzi(d["pos"], d["colore"], 5, 1.0)
		"cancella":
			strato.cancella(d["pos"], float(d.get("raggio", 20.0)))
		"pulisci":
			strato.pulisci()
		"tiro":
			var tor := str(d.get("torretta", ""))
			_flash[tor] = 0.12
			_tiri.append([d["da"], d["a"], 0.0, clampf(Vector2(d["da"]).distance_to(d["a"]) / 700.0, 0.35, 0.9), d["colore"], randi(), randf() * TAU])
		"preavviso":
			_preavviso[str(d["territorio"])] = [d["colore"], tavolo.t_gioco + float(d.get("durata", 3.0))]
		"anello":
			_anelli.append([d["pos"], float(d.get("raggio", 90.0)), 0.6, 0.6, d["colore"]])
			for i in 10:
				var a := TAU * i / 10.0
				strato.macchia(Vector2(d["pos"]) + Vector2(cos(a), sin(a)) * float(d.get("raggio", 90.0)) * 0.8, 12.0, d["colore"])
		"linea_rampa":
			var id := str(d.get("rampa", ""))
			for ra in desc.get("rampe", []):
				if str(ra["id"]) == id:
					var pts: Array = ra["punti"]
					for i in range(1, pts.size()):
						strato.pennellata(Vector2(pts[i - 1].x, pts[i - 1].y), Vector2(pts[i].x, pts[i].y), 7.0, d["colore"])

func _impatto(pos: Vector2, col: Color, raggio: float) -> void:
	_pop.append([pos, raggio * 1.4, 0.3, 0.3, col, randi(), randf() * TAU])
	_schizzi(pos, col, 9, 1.4)

func _schizzi(pos: Vector2, col: Color, quante: int, forza: float) -> void:
	for i in quante:
		if _gocce.size() >= MAX_PARTICELLE:
			_gocce.pop_front()
		var a := randf() * TAU
		_gocce.append([pos, Vector2(cos(a), sin(a)) * randf_range(80.0, 260.0) * forza, randf_range(0.25, 0.55), col, randf_range(1.6, 3.4)])

func _effetto(nome: String, pos: Vector2) -> void:
	var c := _conq()
	var col := c.colore(1) if c else Color(1, 0.3, 0.6)
	match nome:
		"conquista":
			_anelli.append([pos, 110.0, 0.7, 0.7, col])
			_impatto(pos, col, 40.0)
		"ricarica":
			_anelli.append([pos, 60.0, 0.6, 0.6, col])
		"difeso":
			_anelli.append([pos, 80.0, 0.5, 0.5, Color(1, 1, 1)])
		"perso":
			_schizzi(pos, Color(0.6, 0.6, 0.65), 12, 1.2)
		"dominazione":
			for te in desc.get("territori", []):
				_impatto(Vector2(te["pos"]), col, 50.0)

func _evento(tipo: String, id: String, pos: Vector2) -> void:
	match tipo:
		"torretta":
			_flash[id] = 0.15
			_schizzi(pos, _colore_torretta(id), 6, 0.8)
		"cannone":
			_flash[id] = 0.2
			var c := _conq()
			var dir := Vector2.RIGHT.rotated(tavolo.angolo_cannone(id))
			_schizzi(pos + dir * 40.0, c.colore(1) if c else Color(1, 0.9, 0.5), 10, 1.3)
