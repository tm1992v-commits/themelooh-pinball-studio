# SPDX-License-Identifier: GPL-3.0-or-later
## Conti puri per i pezzi mobili della cottura PRO: pose (scatti, perno, asse)
## e impacchettamento in pagine RGBA8 dell'atlante delle forme animate.
@tool
class_name MobiliPro
extends RefCounted


## pixel del punto (x, y) di VPX alla quota z, come Array [x, y]
static func _pix(camera: CameraPro, x: float, y: float, z: float) -> Array:
	var v: Vector2 = camera.pixel(Vector3(x, y, z))
	return [float(v.x), float(v.y)]


static func _centro(p: Dictionary) -> Array:
	var c: Dictionary = p.get("center", {})
	return [float(c.get("x", 0.0)), float(c.get("y", 0.0))]


## evita -0.0 nei risultati
static func _nz(v: float) -> float:
	return 0.0 if v == 0.0 else v


static func _ordina(scatti: Array) -> Array:
	scatti.sort_custom(func(a, b): return float(a["valore"]) < float(b["valore"]))
	return scatti


## perno e asse (Array [x, y]) per i pezzi che si stringono lungo una direzione
static func _perno_asse(p: Dictionary, quota: float, camera: CameraPro, altezza: float) -> Array:
	var c := _centro(p)
	var rot := deg_to_rad(float(p.get("rotation", 0.0)))
	var z := quota + altezza
	var perno := _pix(camera, c[0], c[1], z)
	var altro := _pix(camera, float(c[0]) + 100.0 * cos(rot), float(c[1]) + 100.0 * sin(rot), z)
	var d := Vector2(float(altro[0]) - float(perno[0]), float(altro[1]) - float(perno[1])).normalized()
	return [perno, [float(d.x), float(d.y)]]


## pose del pezzo p appoggiato alla quota data; {} se fermo o non visibile
static func pose(p: Dictionary, quota: float, camera: CameraPro) -> Dictionary:
	var tipo := str(p.get("$type", ""))
	if tipo != "bumper" and not bool(p.get("visible", true)):
		return {}
	match tipo:
		"flipper":
			var ang := float(p.get("start_angle", 0.0))
			var c := _centro(p)
			return {
				"tipo": "flipper",
				"scatti": [{"posa": ang, "valore": deg_to_rad(ang)}],
				"solo": "",
				"extra": {"modo": "ruota", "perno": _pix(camera, c[0], c[1], quota), "verso": 1.0},
				"parte": {},
			}
		"gate":
			var amin := float(p.get("angle_min", 0.0))
			var amax := float(p.get("angle_max", PI / 2.0))
			var due := bool(p.get("two_way", false))
			var lo := -amax if due else amin
			var hi := amax
			var a := clampf(PI / 2.0, lo, hi)
			var a0 := clampf(0.0, lo, hi)
			var pa := _perno_asse(p, quota, camera, float(p.get("height", 50.0)))
			return {
				"tipo": "cancello",
				"scatti": [{"posa": _nz(rad_to_deg(a)), "valore": _nz(a)}],
				"misura": _nz(rad_to_deg(a0)),
				"solo": "Wire",
				"extra": {"modo": "stringi", "perno": pa[0], "asse": pa[1]},
				"parte": {},
			}
		"spinner":
			var amin := float(p.get("angle_min", 0.0))
			var amax := float(p.get("angle_max", 0.0))
			var diff := amax - amin
			var a := 90.0
			var a0 := 0.0
			if diff >= 0.06 and diff <= 180.0:
				a = clampf(90.0, amin, amax)
				a0 = clampf(0.0, amin, amax)
			var pa := _perno_asse(p, quota, camera, float(p.get("height", 60.0)))
			return {
				"tipo": "spinner",
				"scatti": [{"posa": _nz(a), "valore": _nz(deg_to_rad(a))}],
				"misura": _nz(a0),
				"solo": "Plate",
				"extra": {"modo": "stringi", "perno": pa[0], "asse": pa[1]},
				"parte": {},
			}
		"hittarget":
			var tt := int(float(p.get("target_type", 0)))
			var vals: Array = [0.0, -13.0, -26.0, -39.0, -52.0] \
				if (tt == 1 or tt == 2 or tt == 7) else [0.0, 4.333, 8.667, 13.0]
			var scatti: Array = []
			for v in vals:
				scatti.append({"posa": _nz(v), "valore": _nz(v)})
			return {"tipo": "bersaglio", "scatti": _ordina(scatti), "solo": "", "extra": {}, "parte": {}}
		"trigger":
			var forma := int(float(p.get("shape", 0)))
			if forma == 0:
				return {}
			var nomi := {1: "WireA", 2: "Star", 3: "WireB", 4: "Button", 5: "WireC", 6: "WireD", 7: "Inder"}
			var nome := str(nomi.get(forma, ""))
			var radius := float(p.get("radius", 25.0))
			var l := 32.0
			match nome:
				"Star":
					l = radius / 5.0
				"Button":
					l = radius / 10.0
				"WireC":
					l = 60.0
				"WireD", "Inder":
					l = 25.0
			var scatti := [
				{"posa": 0.0, "valore": 0.0},
				{"posa": _nz(-l / 2.0), "valore": _nz(-l / 2.0)},
				{"posa": _nz(-l), "valore": _nz(-l)},
			]
			var c := _centro(p)
			var parte := {"animazione": {
				"forma": nome,
				"centro": c,   # unità del tavolo, come nelle cotture di VUPIICS
				"raggio": radius,
				"rotazione_gradi": float(p.get("rotation", 0.0)),
				"altezza_urto": float(p.get("hit_height", 50.0)),
				"spessore_filo": float(p.get("wire_thickness", 0.0)),
				"limite": l,
				"velocita": float(p.get("anim_speed", 1.0)),
				"superficie": str(p.get("surface", "")),
			}}
			return {"tipo": "trigger", "scatti": _ordina(scatti), "solo": "", "extra": {}, "parte": parte}
		"plunger":
			var c := _centro(p)
			var y := float(c[1])
			var corsa := float(p.get("stroke", 80.0))
			var avanti := y - corsa
			var tirata := y
			var riposo := clampf(avanti + float(p.get("park_position", 0.1666667)) * corsa, avanti, tirata)
			var passo := 2.0 / camera.k if camera.k > 0.0 else maxf(corsa, 1.0)
			var n := 2
			if tirata > avanti and passo > 0.0:
				n = int(ceil((tirata - avanti) / passo)) + 1
			n = clampi(n, 2, 89)
			var vals: Array = []
			for i in n:
				vals.append(_nz(lerpf(avanti, tirata, float(i) / float(n - 1))))
			var presente := false
			for v in vals:
				if absf(float(v) - riposo) <= 1e-6:
					presente = true
					break
			if not presente:
				vals.append(_nz(riposo))
			vals.sort()
			var scatti: Array = []
			var ultimo := INF
			for v in vals:
				if absf(float(v) - ultimo) <= 1e-9:
					continue
				ultimo = float(v)
				scatti.append({"posa": ultimo, "valore": ultimo})
			return {"tipo": "lanciatore", "scatti": scatti, "solo": "", "extra": {}, "parte": {}}
		"bumper":
			if not (bool(p.get("ring_visible", true)) or bool(p.get("cap_visible", true)) \
					or bool(p.get("base_visible", true)) or bool(p.get("skirt_visible", true))):
				return {}
			var l := float(p.get("ring_drop_offset", 0.0)) + float(p.get("height_scale", 90.0)) * 0.5
			var scatti: Array = []
			for v in [0.0, _nz(-l / 2.0), _nz(-l)]:
				scatti.append({"posa": v, "valore": v, "anello": v})
			return {
				"tipo": "bumper",
				"scatti": _ordina(scatti),
				"solo": "",
				"extra": {"gonna_rotx": 0.0, "gonna_roty": 0.0},
				"parte": {},
			}
	return {}


## impacchetta i ritagli (Image RGBA8 o null) in pagine a scaffali; ritorna pagine e posti (u,v)
static func impacchetta(ritagli: Array, lato: int = 2048) -> Dictionary:
	var posti: Array = []
	for i in ritagli.size():
		posti.append({"pagina": 0, "u0": 0.0, "v0": 0.0, "u1": 0.0, "v1": 0.0})
	var elementi: Array = []
	for i in ritagli.size():
		var im = ritagli[i]
		if im == null or not (im is Image):
			continue
		var img: Image = im
		var w := img.get_width()
		var h := img.get_height()
		if w <= 0 or h <= 0:
			continue
		if w > lato or h > lato:
			var scala := float(lato) / float(maxi(w, h))
			var nw := maxi(1, mini(lato, int(floor(float(w) * scala))))
			var nh := maxi(1, mini(lato, int(floor(float(h) * scala))))
			var copia := img.duplicate()
			copia.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
			img = copia
			w = nw
			h = nh
		elementi.append({"i": i, "img": img, "w": w, "h": h})
	elementi.sort_custom(func(a, b):
		if a["h"] != b["h"]:
			return a["h"] > b["h"]
		if a["w"] != b["w"]:
			return a["w"] > b["w"]
		return a["i"] < b["i"])
	if elementi.is_empty():
		var vuota := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		return {"pagine": [vuota], "posti": posti}
	var pagine: Array = []
	var x := 0
	var y := 0
	var alt_scaffale := 0
	for e in elementi:
		var w: int = e["w"]
		var h: int = e["h"]
		if pagine.is_empty():
			pagine.append({"posti": [], "alto": 0})
		if x > 0 and x + w > lato:
			y += alt_scaffale + 2
			x = 0
			alt_scaffale = 0
		if y + h > lato:
			pagine.append({"posti": [], "alto": 0})
			x = 0
			y = 0
			alt_scaffale = 0
		var pag: Dictionary = pagine[pagine.size() - 1]
		pag["posti"].append({"i": e["i"], "x": x, "y": y, "w": w, "h": h, "img": e["img"]})
		pag["alto"] = maxi(int(pag["alto"]), y + h)
		x += w + 2
		alt_scaffale = maxi(alt_scaffale, h)
	var immagini: Array = []
	for pi in pagine.size():
		var pag: Dictionary = pagine[pi]
		var alto := maxi(4, int(pag["alto"]))
		if alto % 4 != 0:
			alto += 4 - alto % 4
		var img_p := Image.create(lato, alto, false, Image.FORMAT_RGBA8)
		var fw := float(lato)
		var fh := float(alto)
		for pl in pag["posti"]:
			var im: Image = pl["img"]
			var px: int = pl["x"]
			var py: int = pl["y"]
			var pw: int = pl["w"]
			var ph: int = pl["h"]
			img_p.blit_rect(im, Rect2i(0, 0, pw, ph), Vector2i(px, py))
			posti[int(pl["i"])] = {
				"pagina": pi,
				"u0": float(px) / fw,
				"v0": float(py) / fh,
				"u1": float(px + pw) / fw,
				"v1": float(py + ph) / fh,
			}
		immagini.append(img_p)
	return {"pagine": immagini, "posti": posti}
