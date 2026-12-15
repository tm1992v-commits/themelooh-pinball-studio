# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## GRAFICA COTTA A FOTOGRAMMI (Pinball Editor 2D v0.34, 27/11/2026). Un pezzo può avere, al posto del disegno fatto dal
## codice, una serie di immagini già pronte («cotte»): una per ogni posizione o stato. Il gioco sceglie l'immagine
## giusta in base a quello che fa il pezzo (angolo della paletta, giro dello spinner, apertura del cancelletto,
## bersaglio abbattuto, anello del bumper, carica della molla). Le immagini si disegnano una alla volta, senza calcoli:
## regola della grafica prerenderizzata.
## Formato (dentro il file del tavolo, nessun file esterno):
##   e["cotto"] = {"f": [numeri 0..1, uno per immagine], "img": [nomi in desc["immagini"]], "rect": [Rect2 in mm, sul tavolo],
##                "ciclico": bool (true = 1 torna a 0, es. lo spinner che fa giri interi)}
## Le immagini arrivano dall'importazione della cottura di VPX (editor/importa_cottura.gd), ma qualsiasi progettista
## può prepararle a mano: la funzione non dipende da VPX.
class_name Cotto

static func ha(e) -> bool:
	return e is Dictionary and e.get("cotto") is Dictionary and not (e["cotto"].get("img", []) as Array).is_empty()

## Immagine più vicina al valore f (0..1).
static func indice(e: Dictionary, f: float) -> int:
	var c: Dictionary = e["cotto"]
	var fs: Array = c.get("f", [])
	if fs.size() <= 1:
		return 0
	var ciclico := bool(c.get("ciclico", false))
	if ciclico:
		f = fposmod(f, 1.0)
	var migliore := 0
	var dist := INF
	for i in fs.size():
		var d := absf(float(fs[i]) - f)
		if ciclico:
			d = minf(d, 1.0 - d)
		if d < dist:
			dist = d
			migliore = i
	return migliore

## v0.35 (28/11, D-030): UNA sola immagine mossa dal gioco, come nel gioco 2D di VPX.
##   e["cotto"]["modo"] = "ruota" (palette: girata attorno a "perno", mm) oppure "stringi" (spinner e cancelletti: la piastra
##   piatta vista dall'alto, schiacciata di traverso all'asse "asse" quando gira; "valore" = angolo a cui è cotta,
##   "scala_min" = quanto resta sottile vista dall'alto quando è appesa).
static func mossa(e) -> bool:
	return ha(e) and str(e["cotto"].get("modo", "")) != ""

## Fattore di schiacciamento (con il segno: oltre l'asse si vede dall'altra parte) per l'angolo `ang` (radianti).
static func stringi(e: Dictionary, ang: float) -> float:
	var c: Dictionary = e["cotto"]
	var b := sin(float(c.get("valore", PI * 0.5)))
	var k := sin(ang) / b if absf(b) > 0.001 else 1.0
	var mn := float(c.get("scala_min", 0.02))
	if absf(k) < mn:
		k = -mn if k < 0.0 else mn
	return k

## Disegna l'immagine unica: modo "ruota" → `v` = angolo in più rispetto a riposo (radianti, verso dello schermo);
## modo "stringi" → `v` = angolo del pezzo (0 = appeso).
static func disegna_mossa(ci: CanvasItem, desc: Dictionary, e: Dictionary, v: float, base := Transform2D.IDENTITY, mod := Color.WHITE) -> bool:
	var c: Dictionary = e["cotto"]
	var t := PittorePezzi.texture(desc, str(c["img"][0]))
	if t == null or (c.get("rect", []) as Array).is_empty():
		return false
	var perno: Vector2 = c.get("perno", Vector2.ZERO)
	var m: Transform2D
	if str(c["modo"]) == "ruota":
		m = Transform2D(v, perno) * Transform2D(0.0, -perno)
	else:
		var u: Vector2 = (c.get("asse", Vector2.RIGHT) as Vector2).normalized()
		var n := Vector2(-u.y, u.x)
		var k := stringi(e, v)
		# punto p → perno + u·((p−perno)·u) + n·k·((p−perno)·n)
		var basis := Transform2D(u * u.x + n * (k * n.x), u * u.y + n * (k * n.y), Vector2.ZERO)
		m = Transform2D(0.0, perno) * basis * Transform2D(0.0, -perno)
	ci.draw_set_transform_matrix(base * m)
	ci.draw_texture_rect(t, c["rect"][0], false, mod)
	return true

## Disegna l'immagine del pezzo per il valore f. `base` = trasformazione mm -> schermo. Restituisce false se non può.
static func disegna(ci: CanvasItem, desc: Dictionary, e: Dictionary, f: float, base := Transform2D.IDENTITY, mod := Color.WHITE) -> bool:
	if not ha(e):
		return false
	var c: Dictionary = e["cotto"]
	var i := indice(e, f)
	var t := PittorePezzi.texture(desc, str(c["img"][i]))
	if t == null or i >= (c.get("rect", []) as Array).size():
		return false
	ci.draw_set_transform_matrix(base)
	ci.draw_texture_rect(t, c["rect"][i], false, mod)
	return true

## Riquadro (mm) che contiene tutte le immagini del pezzo (per scegliere e disegnare nell'editor).
static func riquadro(e: Dictionary) -> Rect2:
	var r := Rect2()
	if not ha(e):
		return r
	for q in e["cotto"].get("rect", []):
		r = q if r.size == Vector2.ZERO else r.merge(q)
	return r

## Valore 0..1 della paletta dalla sua rotazione: 0 = a riposo, 1 = alzata del tutto.
static func f_paletta(desc: Dictionary, verso: float, rot: float, info := {}) -> float:
	var ang: Vector2 = desc.get("paletta_angoli", Vector2(0.5, -0.5))
	var riposo := float(info.get("rot_riposo", ang.x if verso > 0 else -ang.x))     # v0.35: angoli propri della paletta
	var su := float(info.get("rot_alto", ang.y if verso > 0 else -ang.y))
	if absf(su - riposo) < 0.001:
		return 0.0
	return clampf((rot - riposo) / (su - riposo), 0.0, 1.0)

## Rotazione della paletta a riposo (quella dell'immagine cotta).
static func rot_riposo(desc: Dictionary, verso: float, info := {}) -> float:
	var ang: Vector2 = desc.get("paletta_angoli", Vector2(0.5, -0.5))
	return float(info.get("rot_riposo", ang.x if verso > 0 else -ang.x))
