# SPDX-License-Identifier: GPL-3.0-or-later
# CP10c - «Controlla»: analisi del documento PRO. Solo calcolo: non modifica niente.
class_name ControllaPro
extends RefCounted

# Controlli attivi nell'ordine di esecuzione. Per spegnere un controllo: togliere la sua riga.
const CONTROLLI := ["mancanti", "indispensabili", "fuori", "fondale", "eventi", "collezioni", "varchi", "piatti", "difficolta"]
const CAMPI_IMMAGINE := ["image", "side_image", "image_a", "image_b"]
const TIPI_SENZA_POSIZIONE := ["timer", "lightseq", "textbox", "dispreel", "partgroup", "ball"]
const TIPI_FONDALE := ["textbox", "dispreel"]
const REGEX_EVENTI := "(?mi)^\\s*(?:func|sub)\\s+([A-Za-z0-9_]+)_(Hit|Unhit|Timer|Spin|Slingshot|Init|Dropped|Raised|Collide|LimitEOS|LimitBOS|Animate|PlayDone)\\b"

# sotto 40 la pallina (50) non entra; fra 40 e 53 si incastra o passa a fatica; sopra e' una corsia
const VARCHI_MIN := 40.0
const VARCHI_MAX := 53.0
const PIATTI_LUNGH := 40.0
const PIATTI_GRADI := 2.0
const PIATTI_ALTEZZA := 25.0

# ------------------------------------------------------------------ ingresso

static func problemi(doc) -> Array:
	var tutte: Array = []
	for nome in CONTROLLI:
		var voci: Array = _esegui(nome, doc)
		for v in voci:
			var d: Dictionary = v
			if not d.has("pezzi"):
				d["pezzi"] = []
			if not d.has("pos"):
				d["pos"] = Vector2.ZERO
			tutte.append(d)
	# prima gli errori, poi i potenziali, poi le info
	var peso := {"errore": 0, "potenziale": 1, "info": 2}
	tutte.sort_custom(func(a, b):
		return int(peso.get(a.get("livello", ""), 3)) < int(peso.get(b.get("livello", ""), 3)))
	return tutte

static func _esegui(nome: String, doc) -> Array:
	match nome:
		"mancanti":
			return _c_mancanti(doc)
		"indispensabili":
			return _c_indispensabili(doc)
		"fuori":
			return _c_fuori(doc)
		"fondale":
			return _c_fondale(doc)
		"difficolta":
			return _c_difficolta(doc)
		"eventi":
			return _c_eventi(doc)
		"collezioni":
			return _c_collezioni(doc)
		"varchi":
			return _c_varchi(doc)
		"piatti":
			return _c_piatti(doc)
	return []

static func _voce(livello: String, tipo: String, pezzi: Array, pos: Vector2, testo: String) -> Dictionary:
	return {"livello": livello, "tipo": tipo, "pezzi": pezzi, "pos": pos, "testo": testo}

# ------------------------------------------------------------------ 1. mancanti

static func _c_mancanti(doc) -> Array:
	var out: Array = []
	var immagini := _nomi_minuscoli(doc.immagini)
	var materiali := _nomi_minuscoli(doc.materiali)
	var nomi_bassi := _nomi_minuscoli(doc.pezzi)
	for nome in _nomi_pezzi(doc):
		var p = doc.pezzi[nome]
		if not (p is Dictionary):
			continue
		var pos := _pos_pezzo(p)
		for campo in CAMPI_IMMAGINE:
			var v: String = _testo_campo(p, campo)
			if v != "" and not immagini.has(v.to_lower()):
				out.append(_voce("errore", "mancanti", [nome], pos, "%s: manca l'immagine «%s»" % [nome, v]))
		for campo in p:
			var cs := str(campo)
			if cs == "material" or cs.ends_with("_material"):
				var v: String = _testo_campo(p, campo)
				if v != "" and not materiali.has(v.to_lower()):
					out.append(_voce("errore", "mancanti", [nome], pos, "%s: manca il materiale «%s»" % [nome, v]))
		# il campo surface esiste su molti tipi (buche, luci, sensori, paletti...); vuoto va bene
		var s: String = _testo_campo(p, "surface")
		if s != "" and not nomi_bassi.has(s.to_lower()):
			out.append(_voce("errore", "mancanti", [nome], pos, "%s: manca il pezzo «%s»" % [nome, s]))
	return out

# ------------------------------------------------------------------ 2. indispensabili

static func _c_indispensabili(doc) -> Array:
	var out: Array = []
	var conta := {"flipper": 0, "plunger": 0, "kicker": 0}
	for nome in _nomi_pezzi(doc):
		var p = doc.pezzi[nome]
		if not (p is Dictionary):
			continue
		var t := _tipo(p)
		if conta.has(t):
			conta[t] = int(conta[t]) + 1
	var pos := _rect_tavola(doc).get_center()
	for t in ["flipper", "plunger", "kicker"]:
		if int(conta[t]) == 0:
			out.append(_voce("potenziale", "indispensabili", [], pos, "manca un pezzo di tipo «%s»" % t))
	return out

# ------------------------------------------------------------------ 3. fuori

static func _c_fuori(doc) -> Array:
	var out: Array = []
	var fuori: Array = []
	var r := _rect_tavola(doc)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return out
	for nome in _nomi_pezzi(doc):
		var p = doc.pezzi[nome]
		if not (p is Dictionary):
			continue
		if TIPI_SENZA_POSIZIONE.has(_tipo(p)):
			continue
		if _vero(p.get("desktop_backdrop")):
			continue
		var punti: Array = []
		if p.has("dragpoints"):
			var poly := _poligono(p)
			for q in poly:
				punti.append(q)
		else:
			punti.append(_pos_pezzo(p))
		if punti.is_empty():
			continue
		var tutte_fuori := true
		for q in punti:
			if r.has_point(q):
				tutte_fuori = false
				break
		if tutte_fuori:
			fuori.append(nome)
	if fuori.is_empty():
		return out
	if fuori.size() == 1:
		out.append(_voce("info", "fuori", fuori, _pos_pezzo(doc.pezzi[fuori[0]]),
			"%s: fuori dalla tavola: nel gioco non si usa" % fuori[0]))
	else:
		out.append(_voce("info", "fuori", fuori, r.get_center(),
			"%d pezzi fuori dalla tavola: nel gioco non si usano" % fuori.size()))
	return out

# ------------------------------------------------------------------ 4. fondale

## D37: la difficoltà fuori da 0-1 (per esempio 60 al posto di 0,6) cambia pendenza e dispersione.
static func _c_difficolta(doc) -> Array:
	var t = doc.get("tavola")
	if not (t is Dictionary) or not (t as Dictionary).has("difficulty"):
		return []
	var v := float((t as Dictionary)["difficulty"])
	if v >= 0.0 and v <= 1.0:
		return []
	return [_voce("potenziale", "difficolta", [], Vector2.ZERO, "la difficoltà del tavolo è %s: deve stare fra 0 e 1" % str(v))]

static func _c_fondale(doc) -> Array:
	var out: Array = []
	for nome in _nomi_pezzi(doc):
		var p = doc.pezzi[nome]
		if not (p is Dictionary):
			continue
		if TIPI_FONDALE.has(_tipo(p)) or _vero(p.get("desktop_backdrop")):
			out.append(_voce("info", "fondale", [nome], _pos_pezzo(p), "%s: sta nel fondale: sul piano non si vede" % nome))
	return out

# ------------------------------------------------------------------ 5. eventi

static func _c_eventi(doc) -> Array:
	var out: Array = []
	var testo := _script_testo(doc)
	var re := RegEx.new()
	if re.compile(REGEX_EVENTI) != OK:
		return out
	var tav := ""
	if doc.tavola is Dictionary:
		tav = str(doc.tavola.get("name", ""))
	var visti := {}
	for m in re.search_all(testo):
		var n := m.get_string(1)
		if visti.has(n):
			continue
		visti[n] = true
		if _esiste_nome(doc, n) or n.to_lower() == "table1" or (tav != "" and n.to_lower() == tav.to_lower()):
			continue
		out.append(_voce("potenziale", "eventi", [n], Vector2.ZERO,
			"evento per «%s»: non è un pezzo, una collezione né la tavola" % n))
	return out

static func _esiste_nome(doc, n: String) -> bool:
	# il motore confronta i nomi senza guardare le maiuscole
	var b := n.to_lower()
	if _nomi_minuscoli(doc.pezzi).has(b):
		return true
	if doc.collezioni is Dictionary and _nomi_minuscoli(doc.collezioni).has(b):
		return true
	return false

# ------------------------------------------------------------------ 6. collezioni

static func _c_collezioni(doc) -> Array:
	var out: Array = []
	if not (doc.collezioni is Dictionary):
		return out
	var pezzi_bassi := _nomi_minuscoli(doc.pezzi)
	for nome in doc.collezioni:
		var c = doc.collezioni[nome]
		if not (c is Dictionary):
			continue
		var parts = c.get("parts", [])
		if not (parts is Array):
			continue
		for membro in parts:
			if not pezzi_bassi.has(str(membro).to_lower()):
				out.append(_voce("errore", "collezioni", [str(membro)], Vector2.ZERO,
					"Collezione %s: manca il pezzo «%s»" % [nome, membro]))
	return out

# ------------------------------------------------------------------ 7. varchi

# Forme che la pallina tocca sul piano: surface collidable basse, rubber collidable bassi, bumper.
static func _forme_piano(doc) -> Array:
	var out: Array = []
	for nome in _nomi_pezzi(doc):
		var p = doc.pezzi[nome]
		if not (p is Dictionary):
			continue
		var t := _tipo(p)
		if t == "surface":
			if not _vero(p.get("collidable")):
				continue
			var hb := float(p.get("height_bottom", 0.0))
			var ht := float(p.get("height_top", 0.0))
			if not (hb < 25.0 and ht > 10.0):
				continue
			var poly := _poligono(p)
			if poly.size() < 3:
				continue
			out.append({"nome": nome, "tipo": t, "poly": poly, "raggio": 0.0})
		elif t == "rubber":
			if not _vero(p.get("collidable")):
				continue
			if not (float(p.get("hit_height", 0.0)) < 60.0):
				continue
			var poly := _poligono(p)
			if poly.size() < 3:
				continue
			# il rubber si allarga di thickness/2: lo teniamo come raggio da sottrarre alla distanza
			out.append({"nome": nome, "tipo": t, "poly": poly, "raggio": float(p.get("thickness", 0.0)) * 0.5})
		elif t == "bumper":
			var c := _punto(p.get("center", null))
			out.append({"nome": nome, "tipo": t, "poly": PackedVector2Array([c]), "raggio": float(p.get("radius", 0.0))})
	return out

static func _c_varchi(doc) -> Array:
	var out: Array = []
	var forme := _forme_piano(doc)
	var per_nome := {}
	var nomi: Array = []
	for f in forme:
		var n: String = f["nome"]
		if not per_nome.has(n):
			per_nome[n] = []
			nomi.append(n)
		per_nome[n].append(f)
	# prefiltro: rettangoli allargati di VARCHI_MAX (conservativo)
	var rett := {}
	for n in nomi:
		var r := Rect2()
		var primo := true
		for f in per_nome[n]:
			var rr := _bbox_poly(f["poly"])
			rr = rr.grow(float(f["raggio"]))
			if primo:
				r = rr
				primo = false
			else:
				r = r.merge(rr)
		rett[n] = r.grow(VARCHI_MAX)
	for i in nomi.size():
		for j in range(i + 1, nomi.size()):
			var na: String = nomi[i]
			var nb: String = nomi[j]
			if not (rett[na] as Rect2).intersects(rett[nb] as Rect2):
				continue
			var migl := INF
			var pa := Vector2.ZERO
			var pb := Vector2.ZERO
			for fa in per_nome[na]:
				for fb in per_nome[nb]:
					var res := _dist_pol_pol(fa["poly"], fb["poly"])
					var d: float = maxf(0.0, float(res[0]) - float(fa["raggio"]) - float(fb["raggio"]))
					if d < migl:
						migl = d
						pa = res[1]
						pb = res[2]
			if migl < 1.0:
				continue
			if migl >= VARCHI_MIN and migl <= VARCHI_MAX:
				out.append({
					"livello": "potenziale",
					"tipo": "varchi",
					"pezzi": [na, nb],
					"pos": (pa + pb) * 0.5,
					"misura": migl,
					"testo": "Varco di %d fra %s e %s: la pallina (50) può incastrarsi" % [int(round(migl)), na, nb],
				})
	return out

# ------------------------------------------------------------------ 8. piatti

static func _c_piatti(doc) -> Array:
	var out: Array = []
	var forme := _forme_piano(doc)
	var muri: Array = []
	for f in forme:
		if f["tipo"] == "surface":
			muri.append(f)
	var rect_tavola := _rect_tavola(doc)
	var area_tavola := rect_tavola.get_area()
	for f in muri:
		var poly: PackedVector2Array = f["poly"]
		# il muro di contorno (rettangolo che copre oltre l'80% della tavola) si salta
		if area_tavola > 0.0 and _bbox_poly(poly).get_area() > 0.8 * area_tavola:
			continue
		var nome: String = f["nome"]
		var n := poly.size()
		for i in n:
			var a := poly[i]
			var b := poly[(i + 1) % n]
			if a.distance_to(b) <= PIATTI_LUNGH:
				continue
			var dir := b - a
			var gradi := absf(rad_to_deg(atan2(dir.y, dir.x)))
			gradi = minf(gradi, 180.0 - gradi)
			if gradi >= PIATTI_GRADI:
				continue
			var mid := (a + b) * 0.5
			# y cresce verso il basso: il muro è sotto se appena sotto il lato si è dentro,
			# e appena sopra si è fuori (vuoto)
			var eps := 1.0
			if not _dentro(poly, mid + Vector2(0.0, eps)):
				continue
			if _dentro(poly, mid - Vector2(0.0, eps)):
				continue
			var punto := mid + Vector2(0.0, -PIATTI_ALTEZZA)
			# se il punto 25 sopra il lato sta fuori dalla tavola non e' un piattino interno
			if rect_tavola.size.x > 0.0 and rect_tavola.size.y > 0.0 and not rect_tavola.has_point(punto):
				continue
			var coperto := false
			for altro in muri:
				if altro["nome"] == nome:
					continue
				if _dentro(altro["poly"], punto):
					coperto = true
					break
			if not coperto:
				out.append(_voce("potenziale", "piatti", [nome], mid,
					"%s: la pallina può fermarsi su questo lato piatto (%d)" % [nome, int(round(a.distance_to(b)))]))
	return out

# ------------------------------------------------------------------ aiuti

# chiavi di un dizionario in minuscolo: il motore confronta i nomi senza guardare le maiuscole
static func _nomi_minuscoli(diz) -> Dictionary:
	var out := {}
	if diz is Dictionary:
		for n in diz:
			out[str(n).to_lower()] = diz[n]
	return out

static func _nomi_pezzi(doc) -> Array:
	var out: Array = []
	var visti := {}
	if doc.ordine is Array:
		for n in doc.ordine:
			if doc.pezzi.has(n) and not visti.has(n):
				out.append(n)
				visti[n] = true
	for n in doc.pezzi:
		if not visti.has(n):
			out.append(n)
			visti[n] = true
	return out

static func _tipo(p: Dictionary) -> String:
	return str(p.get("$type", "")).to_lower()

static func _testo_campo(p: Dictionary, campo) -> String:
	var v = p.get(campo, "")
	if v == null:
		return ""
	return str(v)

static func _vero(v) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return float(v) != 0.0
	if v is String:
		return v.to_lower() in ["1", "true", "vero", "si", "yes"]
	return false

static func _script_testo(doc) -> String:
	if doc.has_method("script"):
		var s = doc.script()
		return "" if s == null else str(s)
	var v = doc.get("script")
	return "" if v == null else str(v)

static func _punto(v) -> Vector2:
	if v is Vector2:
		return v
	if v is Vector3:
		return Vector2(v.x, v.y)
	if v is Dictionary:
		return Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0)))
	return Vector2.ZERO

static func _poligono(p: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	var dp = p.get("dragpoints", null)
	if not (dp is Array):
		return out
	for d in dp:
		if d is Dictionary and d.has("center"):
			out.append(_punto(d.get("center")))
		else:
			out.append(_punto(d))
	return out

static func _pos_pezzo(p: Dictionary) -> Vector2:
	if p.has("center"):
		return _punto(p.get("center"))
	if p.has("position"):
		return _punto(p.get("position"))
	var poly := _poligono(p)
	if poly.size() > 0:
		var s := Vector2.ZERO
		for q in poly:
			s += q
		return s / float(poly.size())
	return Vector2.ZERO

static func _rect_tavola(doc) -> Rect2:
	var t = doc.tavola
	if not (t is Dictionary):
		return Rect2()
	var l := float(t.get("left", 0.0))
	var tp := float(t.get("top", 0.0))
	var r := float(t.get("right", 0.0))
	var b := float(t.get("bottom", 0.0))
	return Rect2(minf(l, r), minf(tp, b), absf(r - l), absf(b - tp))

static func _bbox_poly(poly: PackedVector2Array) -> Rect2:
	if poly.is_empty():
		return Rect2()
	var r := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		r = r.expand(q)
	return r

static func _dentro(poly: PackedVector2Array, p: Vector2) -> bool:
	var n := poly.size()
	if n < 3:
		return false
	var dentro := false
	var j := n - 1
	for i in n:
		var pi := poly[i]
		var pj := poly[j]
		if ((pi.y > p.y) != (pj.y > p.y)) and (p.x < (pj.x - pi.x) * (p.y - pi.y) / (pj.y - pi.y) + pi.x):
			dentro = not dentro
		j = i
	return dentro

static func _dist_punto_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-12:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

# ritorna [distanza, punto su a, punto su b]
static func _dist_seg_seg(a1: Vector2, a2: Vector2, b1: Vector2, b2: Vector2) -> Array:
	if Geometry2D.segment_intersects_segment(a1, a2, b1, b2) != null:
		return [0.0, a1, b1]
	var migl := INF
	var pa := a1
	var pb := b1
	var coppie := [
		[a1, b1, b2, a1], [a2, b1, b2, a2],
		[b1, a1, a2, b1], [b2, a1, a2, b2],
	]
	for c in coppie:
		var pp: Vector2 = c[0]
		var s1: Vector2 = c[1]
		var s2: Vector2 = c[2]
		var d := _dist_punto_seg(pp, s1, s2)
		if d < migl:
			migl = d
			if c[3] == pp:
				# punto su a, proiettato su b
				pa = pp
				pb = _punto_vicino(pp, s1, s2)
			else:
				pb = pp
				pa = _punto_vicino(pp, s1, s2)
	return [migl, pa, pb]

static func _punto_vicino(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-12:
		return a
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return a + ab * t

# ritorna [distanza, punto su a, punto su b]
static func _dist_pol_pol(a: PackedVector2Array, b: PackedVector2Array) -> Array:
	if a.is_empty() or b.is_empty():
		return [INF, Vector2.ZERO, Vector2.ZERO]
	if _dentro(a, b[0]) or _dentro(b, a[0]):
		return [0.0, a[0], b[0]]
	var migl := INF
	var pa := Vector2.ZERO
	var pb := Vector2.ZERO
	var na := a.size()
	var nb := b.size()
	for i in na:
		var a1 := a[i]
		var a2 := a[(i + 1) % na]
		for j in nb:
			var b1 := b[j]
			var b2 := b[(j + 1) % nb]
			var r := _dist_seg_seg(a1, a2, b1, b2)
			if float(r[0]) < migl:
				migl = float(r[0])
				pa = r[1]
				pb = r[2]
	return [migl, pa, pb]
