# SPDX-License-Identifier: GPL-3.0-or-later
## Scena del tabellone: elenco piatto di pezzi con padre/figli, mosse nel tempo e composizione in immagine RGB8.
## Idea: i pezzi stanno in un Dictionary id -> Dictionary; le mosse sono dizionari runtime copiati a muovi() e
## avanzano col tempo residuo dentro fila/ripeti; componi() scende l'albero con ritaglio e blend_rect/fill_rect.

extends RefCounted

const Caratteri = preload("res://addons/themelooh_pinball_studio/grafica/tabellone/caratteri.gd")

var pezzi: Dictionary = {}
var pulisci := true
var sporca := true

var _prossimo := 1
## F3: aumenta quando cambiano figli, padre, nome o l'elenco dei pezzi (per la ricerca ricordata)
var struttura := 0
var _tela: Image = null
var _immagine: Image = null
var _con_mosse: Dictionary = {}
var _figure_scalate: Dictionary = {}

func nuovo(genere: String, nome: String) -> int:
	var id := _prossimo
	_prossimo += 1
	var p := {
		"genere": genere,
		"nome": nome,
		"pos": Vector2.ZERO,
		"dim": Vector2.ZERO,
		"visibile": true,
		"padre": 0,
		"figli": [],
		"_mosse": [],
	}
	match genere:
		"gruppo":
			p["taglio"] = false
		"testo":
			p["testo"] = ""
			p["carattere"] = {"grande": false, "colore": Color.WHITE, "bordo": 0, "colore_bordo": Color.BLACK}
			p["_immagine_testo"] = null
			p["_chiave_testo"] = ""
		"immagine":
			p["figura"] = null
		"cornice":
			p["spessore"] = 2
			p["colore"] = Color.WHITE
			p["piena"] = false
			p["colore_dentro"] = Color.BLACK
	pezzi[id] = p
	struttura += 1
	sporca = true
	return id

func aggiungi(padre: int, figlio: int) -> void:
	if padre == figlio or padre == 0 or not pezzi.has(padre) or not pezzi.has(figlio):
		return
	var fp: Array = pezzi[padre]["figli"]
	if fp.has(figlio):
		return
	var vecchio: int = pezzi[figlio]["padre"]
	if vecchio != 0 and pezzi.has(vecchio):
		pezzi[vecchio]["figli"].erase(figlio)
	pezzi[figlio]["padre"] = padre
	fp.append(figlio)
	struttura += 1
	sporca = true

func togli(padre: int, figlio: int) -> void:
	if not pezzi.has(padre) or not pezzi.has(figlio):
		return
	var fp: Array = pezzi[padre]["figli"]
	if not fp.has(figlio):
		return
	fp.erase(figlio)
	pezzi[figlio]["padre"] = 0
	struttura += 1
	sporca = true

func svuota(padre: int) -> void:
	if not pezzi.has(padre):
		return
	var fp: Array = pezzi[padre]["figli"]
	if fp.is_empty():
		return
	for f in fp:
		pezzi[f]["padre"] = 0
	fp.clear()
	struttura += 1
	sporca = true

func trova(da: int, nome: String, genere := "") -> int:
	if not pezzi.has(da):
		return 0
	for f in pezzi[da]["figli"]:
		var p: Dictionary = pezzi[f]
		if p["nome"] == nome and (genere == "" or p["genere"] == genere):
			return f
		var r := trova(f, nome, genere)
		if r != 0:
			return r
	return 0

func leggi(id: int, campo: String) -> Variant:
	if not pezzi.has(id):
		return null
	return pezzi[id][campo]

func metti(id: int, campo: String, valore: Variant) -> void:
	if not pezzi.has(id):
		return
	var p: Dictionary = pezzi[id]
	if p.get(campo) == valore:
		return
	p[campo] = valore
	if campo == "nome":
		struttura += 1
	sporca = true

func metti_testo(id: int, testo: String) -> void:
	if not pezzi.has(id):
		return
	var p: Dictionary = pezzi[id]
	var c: Dictionary = p["carattere"]
	var m := Vector2(Caratteri.misura(testo, c["grande"], c["bordo"]))
	if p["testo"] == testo and p["dim"] == m:
		return
	p["testo"] = testo
	p["dim"] = m
	p["_immagine_testo"] = null
	sporca = true

func metti_carattere(id: int, carattere: Dictionary) -> void:
	if not pezzi.has(id):
		return
	var p: Dictionary = pezzi[id]
	var c: Dictionary = p["carattere"].duplicate()
	for k in carattere:
		c[k] = carattere[k]
	var m := Vector2(Caratteri.misura(p["testo"], c["grande"], c["bordo"]))
	if p["carattere"] == c and p["dim"] == m:
		return
	p["carattere"] = c
	p["dim"] = m
	p["_immagine_testo"] = null
	sporca = true

func metti_figura(id: int, figura: Image, adatta := true) -> void:
	if not pezzi.has(id):
		return
	var p: Dictionary = pezzi[id]
	var nuova_dim: Vector2 = p["dim"]
	if adatta and figura != null:
		nuova_dim = Vector2(figura.get_width(), figura.get_height())
	if p["figura"] == figura and p["dim"] == nuova_dim:
		return
	p["figura"] = figura
	p["dim"] = nuova_dim
	sporca = true

func allinea(id: int, x: float, y: float, come: int) -> void:
	if not pezzi.has(id):
		return
	var d: Vector2 = pezzi[id]["dim"]
	var cx := float(come % 3)
	var ry := float(int(come / 3))
	metti(id, "pos", Vector2(x - d.x * cx * 0.5, y - d.y * ry * 0.5))

func muovi(id: int, mossa: Dictionary) -> void:
	if not pezzi.has(id):
		return
	pezzi[id]["_mosse"].append(_crea_mossa(mossa))
	_con_mosse[id] = true

func ferma(id: int) -> void:
	if not pezzi.has(id):
		return
	pezzi[id]["_mosse"] = []
	_con_mosse.erase(id)

func dimentica(id: int) -> void:
	if id == 1 or not pezzi.has(id):
		return
	if pezzi[id]["padre"] != 0:
		return
	for f in pezzi[id]["figli"]:
		if pezzi.has(f):
			pezzi[f]["padre"] = 0
	pezzi[id]["figli"] = []
	pezzi.erase(id)
	struttura += 1
	_con_mosse.erase(id)
	sporca = true

func _crea_mossa(m: Dictionary) -> Dictionary:
	var c: Dictionary = m.duplicate(true)
	match c.get("tipo", ""):
		"vai":
			c["_iniziata"] = false
			c["_px"] = 0.0
			c["_py"] = 0.0
			c["_t"] = 0.0
		"attesa":
			c["_t"] = 0.0
		"fila":
			var figli: Array = []
			for s in c.get("mosse", []):
				figli.append(_crea_mossa(s))
			c["mosse"] = figli
			c["_i"] = 0
		"ripeti":
			var base := _crea_mossa(c.get("mossa", {}))
			c["_base"] = base
			c["_copia"] = base.duplicate(true)
			c["_fatte"] = 0
	return c

func _metti_pos(id: int, v: Vector2) -> void:
	var p: Dictionary = pezzi[id]
	if p["pos"] != v:
		p["pos"] = v
		sporca = true

func _attaccato(id: int) -> bool:
	var a := id
	var giri := 0
	while a != 0 and giri < 10000:
		if a == 1:
			return true
		if not pezzi.has(a):
			return false
		a = pezzi[a]["padre"]
		giri += 1
	return false

func avanza(secondi: float) -> void:
	for id in _con_mosse.keys():
		if not pezzi.has(id):
			_con_mosse.erase(id)
			continue
		if not _attaccato(id):
			continue
		var p: Dictionary = pezzi[id]
		var mosse: Array = p["_mosse"]
		if mosse.is_empty():
			_con_mosse.erase(id)
			continue
		var guardia := [0]
		var restano: Array = []
		for m in mosse:
			if _passo(id, m, secondi, guardia) < 0.0:
				restano.append(m)
		p["_mosse"] = restano
		if restano.is_empty():
			_con_mosse.erase(id)

func _passo(id: int, m: Dictionary, dt: float, guardia: Array) -> float:
	match m["tipo"]:
		"vai":
			var durata: float = float(m.get("durata", 0.0))
			if not m["_iniziata"]:
				m["_iniziata"] = true
				m["_px"] = pezzi[id]["pos"].x
				m["_py"] = pezzi[id]["pos"].y
				m["_t"] = 0.0
				if durata <= 0.0:
					_metti_pos(id, Vector2(m["x"], m["y"]))
					return dt
			m["_t"] = float(m["_t"]) + dt
			if m["_t"] >= durata:
				_metti_pos(id, Vector2(m["x"], m["y"]))
				return m["_t"] - durata
			var k: float = m["_t"] / durata
			_metti_pos(id, Vector2(m["_px"], m["_py"]).lerp(Vector2(m["x"], m["y"]), k))
			return -1.0
		"attesa":
			var d: float = float(m.get("durata", 0.0))
			m["_t"] = float(m["_t"]) + dt
			if m["_t"] >= d:
				return m["_t"] - d
			return -1.0
		"fila":
			var resto: float = dt
			var figli: Array = m["mosse"]
			while true:
				if m["_i"] >= figli.size():
					return resto
				guardia[0] += 1
				if guardia[0] > 2000:
					return -1.0
				var r: float = _passo(id, figli[m["_i"]], resto, guardia)
				if r < 0.0:
					return -1.0
				resto = r
				m["_i"] += 1
		"ripeti":
			var volte: int = int(m.get("volte", 1))
			if volte == 0:
				return dt
			var infinito := volte < 0
			var resto2: float = dt
			while true:
				guardia[0] += 1
				if guardia[0] > 2000:
					return -1.0
				var prima := resto2
				var r2: float = _passo(id, m["_copia"], resto2, guardia)
				if r2 < 0.0:
					return -1.0
				resto2 = r2
				m["_fatte"] = int(m["_fatte"]) + 1
				if not infinito and int(m["_fatte"]) >= volte:
					return resto2
				m["_copia"] = m["_base"].duplicate(true)
				if infinito and resto2 == prima:
					return -1.0
	return -1.0

func componi() -> Image:
	var fondale: Dictionary = pezzi[1]
	var larga := int(fondale["dim"].x)
	var alta := int(fondale["dim"].y)
	if larga < 0:
		larga = 0
	if alta < 0:
		alta = 0
	if pulisci or _tela == null or _tela.get_width() != larga or _tela.get_height() != alta:
		_tela = Image.create(larga, alta, false, Image.FORMAT_RGBA8)
		_tela.fill(Color(0, 0, 0, 1))
	var clip := Rect2i(0, 0, larga, alta)
	var base: Vector2 = pezzi[1]["pos"]
	for f in pezzi[1]["figli"]:
		_disegna_pezzo(f, base, clip, 0)
	_immagine = _tela.duplicate()
	_immagine.convert(Image.FORMAT_RGB8)
	sporca = false
	return _immagine

func _disegna_pezzo(id: int, base: Vector2, clip: Rect2i, livello: int) -> void:
	if livello > 200 or not pezzi.has(id):
		return
	var p: Dictionary = pezzi[id]
	if not p["visibile"]:
		return
	var abs_pos: Vector2 = base + p["pos"]
	var grezzo := Vector2i(int(abs_pos.x), int(abs_pos.y))
	var dim := Vector2i(int(p["dim"].x), int(p["dim"].y))
	var rett := Rect2i(grezzo, dim)
	match p["genere"]:
		"gruppo":
			var clip2 := clip
			if p["taglio"]:
				clip2 = clip.intersection(rett)
			for f in p["figli"]:
				_disegna_pezzo(f, abs_pos, clip2, livello + 1)
		"testo":
			var img: Image = _immagine_testo(id)
			if img != null:
				_incolla(img, rett, clip)
		"immagine":
			var imgf: Image = _immagine_figura(id)
			if imgf != null:
				_incolla(imgf, rett, clip)
		"cornice":
			_disegna_cornice(id, rett, clip)

func _immagine_testo(id: int) -> Image:
	var p: Dictionary = pezzi[id]
	var c: Dictionary = p["carattere"]
	var chiave := "%s|%s|%s|%s|%s" % [p["testo"], c["grande"], c["colore"], c["bordo"], c["colore_bordo"]]
	if p["_immagine_testo"] == null or p["_chiave_testo"] != chiave:
		p["_immagine_testo"] = Caratteri.disegna(p["testo"], c["grande"], c["colore"], c["bordo"], c["colore_bordo"])
		p["_chiave_testo"] = chiave
	return p["_immagine_testo"]

func _rgba8(fig: Image) -> Image:
	if fig.get_format() == Image.FORMAT_RGBA8:
		return fig
	var chiave := [fig.get_instance_id(), 0, 0]
	if _figure_scalate.has(chiave):
		return _figure_scalate[chiave]["scalata"]
	if _figure_scalate.size() >= 512:
		_figure_scalate.clear()
	var copia := fig.duplicate() as Image
	copia.convert(Image.FORMAT_RGBA8)
	_figure_scalate[chiave] = {"figura": fig, "scalata": copia}
	return copia

func _immagine_figura(id: int) -> Image:
	var p: Dictionary = pezzi[id]
	var fig: Image = p["figura"]
	if fig == null:
		return null
	var dim: Vector2 = p["dim"]
	var nw := int(dim.x)
	var nh := int(dim.y)
	if nw <= 0 or nh <= 0:
		return null
	if nw == fig.get_width() and nh == fig.get_height():
		return _rgba8(fig)
	var chiave := [fig.get_instance_id(), nw, nh]
	if _figure_scalate.has(chiave):
		return _figure_scalate[chiave]["scalata"]
	if _figure_scalate.size() >= 512:
		_figure_scalate.clear()
	var scalata := _scala(fig, nw, nh)
	_figure_scalate[chiave] = {"figura": fig, "scalata": scalata}
	return scalata

func _scala(fig: Image, nw: int, nh: int) -> Image:
	var src := _rgba8(fig)
	var sw := src.get_width()
	var sh := src.get_height()
	var uscita := Image.create(nw, nh, false, Image.FORMAT_RGBA8)
	if sw <= 0 or sh <= 0:
		return uscita
	if nw * nh > 2048:
		# via nativa: il bilineare di Godot legge 4 punti come il giro lento
		# (niente mipmap) ma ha il centro spostato di mezzo punto rispetto a
		# sy = y * sh / nh: accettato. Con trasparenza si passa per il
		# premoltiplicato e poi si divide per l'alfa.
		var nativa: Image = src.duplicate()
		if nativa.detect_alpha() != Image.ALPHA_NONE:
			nativa.premultiply_alpha()
			nativa.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
			# unpemultiplichi a mano: Image non ha unpremultiply_alpha()
			var dati := nativa.get_data()
			var n := dati.size()
			var i := 0
			while i < n:
				var a: int = dati[i + 3]
				if a > 0 and a < 255:
					var meta := a >> 1
					var r: int = (dati[i] * 255 + meta) / a
					var g: int = (dati[i + 1] * 255 + meta) / a
					var b: int = (dati[i + 2] * 255 + meta) / a
					dati[i] = 255 if r > 255 else r
					dati[i + 1] = 255 if g > 255 else g
					dati[i + 2] = 255 if b > 255 else b
				i += 4
			return Image.create_from_data(nw, nh, false, Image.FORMAT_RGBA8, dati)
		else:
			nativa.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
		return nativa
	var dati := src.get_data()
	var passo := sw * 4
	for y in nh:
		var sy := float(y) * float(sh) / float(nh)
		var iy := int(floor(sy))
		var fy := sy - float(iy)
		if iy < 0:
			iy = 0
		if iy > sh - 1:
			iy = sh - 1
		var iy1 := iy + 1
		if iy1 > sh - 1:
			iy1 = sh - 1
		var r0 := iy * passo
		var r1 := iy1 * passo
		for x in nw:
			var sx := float(x) * float(sw) / float(nw)
			var ix := int(floor(sx))
			var fx := sx - float(ix)
			if ix < 0:
				ix = 0
			if ix > sw - 1:
				ix = sw - 1
			var ix1 := ix + 1
			if ix1 > sw - 1:
				ix1 = sw - 1
			var a: Vector4 = _punto(dati, r0 + ix * 4)
			var b: Vector4 = _punto(dati, r0 + ix1 * 4)
			var c2: Vector4 = _punto(dati, r1 + ix * 4)
			var d: Vector4 = _punto(dati, r1 + ix1 * 4)
			var v: Vector4 = (a + (b - a) * fx) + ((c2 + (d - c2) * fx) - (a + (b - a) * fx)) * fy
			var al := v.w
			if al > 0.000001:
				uscita.set_pixel(x, y, Color(v.x / al, v.y / al, v.z / al, al))
			else:
				uscita.set_pixel(x, y, Color(0, 0, 0, 0))
	return uscita

func _punto(dati: PackedByteArray, k: int) -> Vector4:
	var al := float(dati[k + 3]) / 255.0
	return Vector4(float(dati[k]) / 255.0 * al, float(dati[k + 1]) / 255.0 * al, float(dati[k + 2]) / 255.0 * al, al)

func _incolla(src: Image, rett: Rect2i, clip: Rect2i) -> void:
	if src == null or rett.size.x <= 0 or rett.size.y <= 0:
		return
	var dst := _tela
	var bounds := Rect2i(0, 0, dst.get_width(), dst.get_height())
	var r := rett.intersection(clip).intersection(bounds)
	if r.size.x <= 0 or r.size.y <= 0:
		return
	var sr := Rect2i(r.position - rett.position, r.size)
	var sb := Rect2i(0, 0, src.get_width(), src.get_height())
	var sr_clip := sr.intersection(sb)
	if sr_clip.size.x <= 0 or sr_clip.size.y <= 0:
		return
	var off := sr_clip.position - sr.position
	dst.blend_rect(src, sr_clip, r.position + off)

func _riempi(r: Rect2i, colore: Color, area: Rect2i) -> void:
	var rr := r.intersection(area)
	if rr.size.x <= 0 or rr.size.y <= 0:
		return
	_tela.fill_rect(rr, colore)

func _disegna_cornice(id: int, rett: Rect2i, clip: Rect2i) -> void:
	var p: Dictionary = pezzi[id]
	if rett.size.x <= 0 or rett.size.y <= 0:
		return
	var dst := _tela
	var area := clip.intersection(Rect2i(0, 0, dst.get_width(), dst.get_height()))
	if area.size.x <= 0 or area.size.y <= 0:
		return
	if p["piena"]:
		_riempi(rett, p["colore_dentro"], area)
	var sp := int(p["spessore"])
	if sp <= 0:
		return
	var tx: int = min(sp, (rett.size.x + 1) / 2)
	var ty: int = min(sp, (rett.size.y + 1) / 2)
	_riempi(Rect2i(rett.position.x, rett.position.y, rett.size.x, ty), p["colore"], area)
	_riempi(Rect2i(rett.position.x, rett.position.y + rett.size.y - ty, rett.size.x, ty), p["colore"], area)
	_riempi(Rect2i(rett.position.x, rett.position.y, tx, rett.size.y), p["colore"], area)
	_riempi(Rect2i(rett.position.x + rett.size.x - tx, rett.position.y, tx, rett.size.y), p["colore"], area)
