# SPDX-License-Identifier: GPL-3.0-or-later
## Decalcomanie della cottura PRO: validità, testo in immagine, misura (EnsureSize) e forma 3D.
@tool
class_name DecalPro
extends RefCounted

const GRANDEZZA := 96


## La decalcomania si cuoce? ($type decal, visibile, non sfondo, misure positive, testo non vuoto)
static func buona(p: Dictionary) -> bool:
	if str(p.get("$type", "")) != "decal":
		return false
	if not bool(p.get("visible", true)):
		return false
	if bool(p.get("desktop_backdrop", false)):
		return false
	if float(p.get("width", 0.0)) <= 0.0 or float(p.get("height", 0.0)) <= 0.0:
		return false
	if int(p.get("type", 0)) == 0 and parole(str(p.get("text", ""))).is_empty():
		return false
	return true


## Divide il testo su spazi, tab e a capo (ogni parola sta su una riga sua, come VPX).
static func parole(t: String) -> PackedStringArray:
	var fuori := PackedStringArray()
	var attuale := ""
	for i in t.length():
		var c := t[i]
		if c == " " or c == "\t" or c == "\n" or c == "\r":
			if attuale != "":
				fuori.append(attuale)
				attuale = ""
		else:
			attuale += c
	if attuale != "":
		fuori.append(attuale)
	return fuori


## Disegna il testo su fondo bianco in un SubViewport figlio di `nodo` e ne legge l'immagine.
static func scrivi(nodo: Node, p: Dictionary) -> Dictionary:
	if DisplayServer.get_name() == "headless":
		return {}
	var f: Dictionary = p.get("font", {})
	var font := SystemFont.new()
	font.font_names = PackedStringArray([str(f.get("name", "Arial"))])
	font.font_weight = int(f.get("weight", 400))
	font.font_italic = bool(f.get("italic", false))
	var asc := font.get_ascent(GRANDEZZA)
	var disc := font.get_descent(GRANDEZZA)
	var riga := font.get_height(GRANDEZZA)
	var verticale := bool(p.get("vertical_text", false))
	var righe := PackedStringArray()
	if verticale:
		var tt := str(p.get("text", ""))
		for i in tt.length():
			righe.append(tt[i])
	else:
		righe = parole(str(p.get("text", "")))
	var colore := int(p.get("color", 0))
	var col := Color8(colore & 0xff, (colore >> 8) & 0xff, (colore >> 16) & 0xff)
	var larghezze: Array[float] = []
	var larga := 0.0
	for r in righe:
		var larg: float = font.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, GRANDEZZA).x
		larghezze.append(larg)
		if larg > larga:
			larga = larg
	var n := righe.size()
	var alta_img := (asc * float(maxi(n - 1, 0)) + asc + disc) if verticale else (riga * float(n))
	var w_img := maxi(int(ceil(larga)), 1)
	var h_img := maxi(int(ceil(alta_img)), 1)
	var vp := SubViewport.new()
	vp.size = Vector2i(w_img, h_img)
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	nodo.add_child(vp)
	var ci := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(ci, vp.find_world_2d().canvas)
	RenderingServer.canvas_item_add_rect(ci, Rect2(0, 0, w_img, h_img), Color.WHITE)
	for i in n:
		var y := (asc * float(i)) if verticale else (riga * float(i))
		font.draw_string(ci, Vector2((float(w_img) - larghezze[i]) * 0.5, y + asc), righe[i], HORIZONTAL_ALIGNMENT_LEFT, -1, GRANDEZZA, col)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	var img: Image = vp.get_texture().get_image()
	RenderingServer.free_rid(ci)
	vp.free()
	if img == null:
		return {}
	img.convert(Image.FORMAT_RGBA8)
	return {"immagine": img, "asc": asc, "disc": disc, "larga": larga,
		"alta": (asc * float(n)) if verticale else asc}


## EnsureSize di VPX: misura della decalcomania in unità di tavolo.
static func misura(p: Dictionary, t: Dictionary, img_w: int, img_h: int) -> Vector2:
	var f: Dictionary = p.get("font", {})
	var rh := float(f.get("size", 0.0)) / 2545.0
	var verticale := bool(p.get("vertical_text", false))
	if verticale:
		rh *= float(str(p.get("text", "")).length())
	var st := int(p.get("sizing_type", 0))
	var w := float(p.get("width", 0.0))
	var h := float(p.get("height", 0.0))
	var testo := int(p.get("type", 0)) == 0
	if st == 2:
		return Vector2(w, h)
	if not testo:
		if st == 0:
			return Vector2(w, h)
		if img_h == 0:
			return Vector2(h, h)
		return Vector2(h * float(img_w) / float(img_h), h)
	var larga := float(t.get("larga", 0.0))
	var alta := float(t.get("alta", 0.0))
	var rapporto := (larga / alta) if alta > 0.0 else 0.0
	if st == 0:
		return Vector2(rh * rapporto, rh)
	if verticale:
		return Vector2(w, rh)
	return Vector2(rh * rapporto, h)


## Rettangolo della decalcomania a quota + 0.2, con uv e indici.
static func forma(p: Dictionary, quota: float, mis: Vector2, disc := 0.0) -> Dictionary:
	var c: Dictionary = p.get("center", {})
	var cx := float(c.get("x", 0.0))
	var cy := float(c.get("y", 0.0))
	var rad := deg_to_rad(float(p.get("rotation", 0.0)))
	var sn := sin(rad)
	var cs := cos(rad)
	var hw := mis.x * 0.5
	var hh := mis.y * 0.5
	var hb := hh + disc
	var z := quota + 0.2
	var a := Vector3(cx + sn * hh - cs * hw, cy - cs * hh - sn * hw, z)
	var b := Vector3(cx + sn * hh + cs * hw, cy - cs * hh + sn * hw, z)
	var cc := Vector3(cx - sn * hb + cs * hw, cy + cs * hb + sn * hw, z)
	var d := Vector3(cx - sn * hb - cs * hw, cy + cs * hb - sn * hw, z)
	var immagine := str(p.get("image", "")) if int(p.get("type", 0)) == 1 else ("::testo::" + str(p.get("name", "")))
	return {
		"nome": str(p.get("name", "")),
		"materiale": str(p.get("material", "")),
		"immagine": immagine,
		"vertici": PackedVector3Array([a, b, cc, d]),
		"normali": PackedVector3Array([Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1)]),
		"uv": PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]),
		"indici": PackedInt32Array([0, 1, 2, 0, 2, 3]),
	}


## Mette insieme testo, misura e forma. Rende {"forma": ..., "testo": Image o null}.
static func fai(nodo: Node, p: Dictionary, quota: float, img_w: int, img_h: int) -> Dictionary:
	var testo := int(p.get("type", 0)) == 0
	var t := {}
	var img: Image = null
	if testo:
		t = scrivi(nodo, p)
		if not t.is_empty():
			img = t["immagine"]
	var mis := misura(p, t, img_w, img_h)
	var disc := 0.0
	if testo and not t.is_empty():
		var asc_px := float(t.get("asc", 0.0))
		var verticale := bool(p.get("vertical_text", false))
		var n := 1
		if verticale:
			n = maxi(str(p.get("text", "")).length(), 1)
		var alta_riga := (mis.y / float(n)) if verticale else mis.y
		if asc_px > 0.0:
			disc = float(t.get("disc", 0.0)) * (alta_riga / asc_px)
	return {"forma": forma(p, quota, mis, disc), "testo": img}
