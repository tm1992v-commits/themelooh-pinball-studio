# SPDX-License-Identifier: GPL-3.0-or-later
## DOVE SONO LE FIONDE di un tavolo (R14E, 11/12/2026): una sola logica per tutti gli strumenti di prova.
## Serve a due cose che prima erano scritte due volte:
##   - tools/prova_fionde.gd (la prova della grafica dei colpi, dalla partita automatica) sceglie i bersagli e il lato;
##   - motore/prova_fionde_gioco.gd (--prova_fionde, la prova DENTRO il gioco con le foto) usa gli stessi bersagli e
##     soprattutto la stessa ZONA da fotografare.
## Niente nomi di tavolo o di pezzo scritti qui: si leggono i tratti-fionda dei muri e le immagini che reagiscono a quel
## muro (le «molle» disegnate dallo script di VPX), così vale per ogni tavolo importato o disegnato nell'editor (D-029).
class_name FiondeProva
extends RefCounted

## Margine (mm) intorno alla fionda nei ritagli delle foto: la gomma, l'ombra e la punta delle palette vicine.
const MARGINE_ZONA := 12.0
## Quanto lontano (mm) può stare un'immagine che reagisce ai colpi della fionda per far parte del suo ritaglio.
const VICINO := 25.0

## I lati-fionda del tavolo, nell'ordine dei muri della descrizione:
## [{p: centro del lato (mm), n: normale verso il campo, id: id del muro, zona: riquadro (mm)}].
## `zona` comprende il muro e le immagini che reagiscono ai suoi colpi (la molla disegnata dallo script): è il ritaglio
## che la prova dentro il gioco salva come foto.
static func bersagli(t: Node) -> Array:
	var out: Array = []
	if t == null:
		return out
	var d: Dictionary = t.d if t.get("d") is Dictionary else {}
	var decorazioni: Array = d.get("decorazioni", []) if d.get("decorazioni") is Array else []
	for m in d.get("muri", []):
		if not (m is Dictionary):
			continue
		var id := str(m.get("id", ""))
		var tratti: Array = m.get("fionde_tratti", [])
		for tr in tratti:
			if not (tr is Array) or (tr as Array).size() < 2:
				continue
			var a: Vector2 = Vector2(tr[0])
			var b: Vector2 = Vector2(tr[1])
			if a.distance_to(b) < 20.0:
				continue
			var pts: PackedVector2Array = m.get("punti", PackedVector2Array(m.get("controllo", [])))
			if pts.size() < 2:
				continue
			var centro := Vector2.ZERO
			for q in pts:
				centro += q
			centro /= maxf(1.0, float(pts.size()))
			var n := (b - a).orthogonal().normalized()
			if n.dot((a + b) * 0.5 - centro) < 0.0:
				n = -n
			out.append({"p": (a + b) * 0.5, "n": n, "id": id, "zona": _zona(pts, id, decorazioni)})
	return out

## Il lato del colpo: metà sinistra o metà destra del tavolo (larghezza dai dati del tavolo). Vale per ogni tavolo.
static func lato(dim: Vector2, pos: Vector2) -> String:
	return "sinistra" if dim.x <= 0.0 or pos.x < dim.x * 0.5 else "destra"

## Il lato sinistro e il lato destro del tavolo: la fionda più a sinistra e quella più a destra (per x). Con una fionda
## sola i due lati sono la stessa: la prova la colpisce a turno e lo dichiara.
static func per_lato(bersagli: Array) -> Dictionary:
	var sx = null
	var dx = null
	for f in bersagli:
		var x := Vector2(f["p"]).x
		if sx == null or x < Vector2(sx["p"]).x:
			sx = f
		if dx == null or x > Vector2(dx["p"]).x:
			dx = f
	return {"sinistra": sx, "destra": dx}

## Riquadro (mm) della fionda: i punti del muro più le immagini che reagiscono al suo id (o a un suo tratto «id#k») e che
## stanno VICINE al muro (entro VICINO mm): una molla disegnata dallo script sta sul muro, un'altra immagine lontana che
## reagisce agli stessi colpi non fa parte della fionda e allargherebbe il ritaglio (e i conti dei pixel).
static func _zona(pts: PackedVector2Array, id: String, decorazioni: Array) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		r = r.expand(q)
	var vicino := r.grow(VICINO)
	for de in decorazioni:
		if not (de is Dictionary):
			continue
		if str(de.get("reagisce", "")) != "fionda":
			continue
		# «reagisce_id» è un elenco «a,b»; un'immagine può aspettare anche il tratto («id#0»): si guarda il pezzo
		var suo := false
		for i in str(de.get("reagisce_id", "")).split(","):
			if str(i).get_slice("#", 0) == id:
				suo = true
				break
		if not suo:
			continue
		var dim := _v2(de.get("dim", Vector2.ZERO))
		if dim == Vector2.ZERO:
			continue
		var rett := Rect2(_v2(de.get("pos", Vector2.ZERO)) - dim * 0.5, dim)
		if not vicino.intersects(rett):
			continue
		r = r.merge(rett)
	return r.grow(MARGINE_ZONA)

## Un vettore scritto nel tavolo (Vector2 o [x, y]); altro = zero.
static func _v2(v) -> Vector2:
	if v is Vector2:
		return v
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return Vector2.ZERO
