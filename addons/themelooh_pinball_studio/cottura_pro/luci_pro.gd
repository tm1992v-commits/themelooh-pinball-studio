# SPDX-License-Identifier: GPL-3.0-or-later
## Luci della cottura PRO (28/12/2026): per ogni lampada due immagini che il gioco somma al tavolo, la luce («luce») e il
## suo bagliore («luce_alone», a un quarto). I conti sono in FotoLuciVPX (motore_cpp/editor_vpx/src/foto_luci_vpx.cpp), dagli
## shader di VPX. Qui si preparano solo il poligono, la quota e l'immagine di ogni luce.
@tool
class_name LuciPro
extends RefCounted


## Una luce che nel gioco si può accendere e che dall'alto si vede.
static func buona(p: Dictionary) -> bool:
	if str(p.get("$type", "")) != "light" or not bool(p.get("visible", true)) or bool(p.get("desktop_backdrop", false)):
		return false
	return int(p.get("color", 0)) != 0 or int(p.get("color2", 0)) != 0


## Intensità con cui si fotografa: quella del tavolo; una luce a zero la decide lo script, si fotografa a 10 (il
## predefinito di VPX) e il gioco la scala da lì.
static func intensita(p: Dictionary) -> float:
	var i := float(p.get("intensity", 10.0))
	return i if i > 0.0 else 10.0


## La luce come la vuole FotoLuciVPX, o {} se il suo contorno non chiude una superficie.
## geo = GeometriaVPX col tavolo dentro; imgs = nome -> Texture2D; larga e alta = misure del tavolo
static func descrivi(geo, p: Dictionary, imgs: Dictionary, larga: float, alta: float) -> Dictionary:
	var c: PackedVector2Array = (geo.contorno(p, 4.0) as Dictionary).get("contorno", PackedVector2Array())
	var indici := Geometry2D.triangulate_polygon(c)
	if indici.is_empty():
		return {}
	var centro: Dictionary = p.get("center", {})
	var cx := float(centro.get("x", 0.0))
	var cy := float(centro.get("y", 0.0))
	var piano := float(geo.altezza_superficie(str(p.get("surface", "")), cx, cy))
	var lampadina := bool(p.get("bulb_light", false))
	var z := piano + 0.1 + (float(p.get("bulb_halo_height", 28.0)) if lampadina else 0.0)
	var v := PackedVector3Array()
	for q in c:
		v.append(Vector3(q.x, q.y, z))
	var out := {
		"vertici": v, "indici": indici, "centro": Vector3(cx, cy, piano + float(p.get("height", 0.0))),
		"raggio": float(p.get("radius", 50.0)), "potenza": float(p.get("falloff_power", 2.0)),
		"colore": int(p.get("color", 0xFFFFFF)), "colore2": int(p.get("color2", 0xFFFFFF)),
		"intensita": intensita(p), "lampadina": lampadina, "modula": float(p.get("modulate_vs_add", 0.9)),
		"trasmissione": float(p.get("transmission_scale", 0.0)), "larghezza": larga, "altezza": alta,
	}
	var tx: Texture2D = imgs.get(str(p.get("image", "")), null)
	if not lampadina and tx != null:
		if not tx.has_meta("rgba"):
			var im := tx.get_image()
			im.clear_mipmaps()
			im.convert(Image.FORMAT_RGBA8)
			tx.set_meta("rgba", im)
		out["immagine"] = tx.get_meta("rgba")
	if bool(p.get("show_bulb_mesh", false)):
		out["bulbo"] = float(p.get("mesh_radius", 20.0)) * 0.5
		out["bulbo_z"] = piano + float(p.get("height", 0.0)) + float(p.get("mesh_radius", 20.0))
	return out


## Parti e ritagli da mettere nell'atlante: {"parti", "ritagli", "fotogrammi"} (stessi indici per gli ultimi due).
## scena = ciò che FotoLuciVPX.prepara vuole (tavolo in lineare, distanze, plastiche, toni, bagliore)
static func fotografa(geo, luci: Array, scena: Dictionary, imgs: Dictionary, larga: float, alta: float) -> Dictionary:
	var out := {"parti": [], "ritagli": [], "fotogrammi": []}
	var conto = ClassDB.instantiate("FotoLuciVPX")
	conto.prepara(scena)
	for p in luci:
		var d := descrivi(geo, p, imgs, larga, alta)
		if d.is_empty():
			continue
		var r: Dictionary = conto.luce(d)
		for quale in [["nucleo", "luce"], ["alone", "luce_alone"]]:
			if not r.has(quale[0]):
				continue
			var f: Dictionary = r[quale[0]]
			var fr := {"x": f["x"], "y": f["y"], "w": f["w"], "h": f["h"], "valore": 1.0, "intensita_cotta": d["intensita"]}
			if quale[0] == "alone":
				fr["scala"] = 4
			out["parti"].append({"nome": str(p.get("name", "")), "tipo": quale[1], "fotogrammi": [fr]})
			out["ritagli"].append(f["immagine"])
			out["fotogrammi"].append(fr)
	return out
