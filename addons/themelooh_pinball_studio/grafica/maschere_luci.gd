# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## leggere per Raspberry Pi 4 da 1 GB). Codice nostro.
## Per ogni luce del tavolo (inserti e luci grandi) si calcola UNA VOLTA una «maschera» in scala di grigi: quanto la
## luce illumina ogni punto. Dentro la forma della luce la luce c'è sempre, più forte verso il centro; fuori, solo le
## lampadine spandono un po' di luce fino al loro raggio. Tutte le maschere stanno in UN'UNICA immagine (atlante,
## lato massimo 2048 px: limite sicuro del Pi), salvata nel tavolo: in gioco non si calcola niente, si accende solo.
## Dati usati, per i tavoli importati: la mappa delle luci di VPX («luce_vpx»: forma, centro, raggio, sfumatura);
## per i tavoli disegnati: la forma della luce nell'editor (PittorePezzi.forma_luce). La legge della sfumatura è
## NOSTRA (tarata confrontando le foto), non quella di VPX.
class_name MaschereLuci

const LATO_MAX := 2048
const PX_MM_PICCOLE := 1.0            # risoluzione delle luci piccole (inserti): 1 px per mm
const LATO_GRANDE := 160              # le luci grandi si fanno al massimo di 160 px per lato (sono sfumate)
const BORDO := 2                      # pixel vuoti attorno a ogni maschera nell'atlante (niente sbavature)
const LUCE_DENTRO_MIN := 0.45         # dentro la forma la luce non scende sotto questo valore (l'inserto si accende tutto)
const ALONE_LAMPADINA := 0.35         # luce sparsa fuori dalla forma dalle lampadine

## Forma, centro, raggio e sfumatura di una luce. {} se non si può fare.
static func dati_luce(info: Dictionary) -> Dictionary:
	var lv = info.get("luce_vpx")
	if lv is Dictionary and (lv.get("forma", PackedVector2Array()) as PackedVector2Array).size() >= 3:
		return {"forma": lv["forma"], "centro": lv.get("centro", Vector2.ZERO), "raggio": maxf(1.0, float(lv.get("raggio", 20.0))),
			"sfumatura": maxf(0.1, float(lv.get("sfumatura", 2.0))), "lampadina": bool(lv.get("lampadina", false))}
	if info.has("pos") and info.has("dim"):
		var forma := PackedVector2Array()
		for p in PittorePezzi.forma_luce(info):
			forma.append(Vector2(p))
		if forma.size() >= 3:
			var d: Vector2 = info["dim"]
			return {"forma": forma, "centro": Vector2(info["pos"]), "raggio": maxf(d.x, d.y) * 0.75, "sfumatura": 1.5, "lampadina": false}
	return {}

## Luce in un punto (0..1): legge nostra. d = distanza dal centro; dentro = il punto è nella forma.
static func valore(d: float, raggio: float, sfumatura: float, dentro: bool, lampadina: bool) -> float:
	var f := pow(clampf(1.0 - d / raggio, 0.0, 1.0), sfumatura * 0.5)
	if dentro:
		return maxf(LUCE_DENTRO_MIN, f)
	return f * ALONE_LAMPADINA if lampadina else 0.0

## Crea l'atlante delle maschere per tutte le luci del tavolo e lo salva nel tavolo:
## desc["immagini"]["maschere_luci"] e desc["maschere_luci"] = {id: {"px": Rect2 nell'atlante, "mm": Rect2 sul tavolo}}.
## Restituisce quante luci ha preso.
static func genera(desc: Dictionary) -> int:
	var voci: Array = []
	for k in ["inserti", "luci_grandi"]:
		for info in desc.get(k, []):
			if not info is Dictionary or not info.has("id"):
				continue
			var dl := dati_luce(info)
			if dl.is_empty():
				continue
			var forma: PackedVector2Array = dl["forma"]
			var box := Rect2(forma[0], Vector2.ZERO)
			for p in forma:
				box = box.expand(p)
			if bool(dl["lampadina"]):
				box = box.merge(Rect2(Vector2(dl["centro"]) - Vector2.ONE * float(dl["raggio"]), Vector2.ONE * float(dl["raggio"]) * 2.0))
			if box.size.x < 1.0 or box.size.y < 1.0:
				continue
			var px_mm := PX_MM_PICCOLE
			if maxf(box.size.x, box.size.y) * px_mm > LATO_GRANDE:
				px_mm = LATO_GRANDE / maxf(box.size.x, box.size.y)
			var w := maxi(1, int(ceilf(box.size.x * px_mm)))
			var h := maxi(1, int(ceilf(box.size.y * px_mm)))
			voci.append({"id": str(info["id"]), "dl": dl, "box": box, "w": w, "h": h})
	if voci.is_empty():
		desc.erase("maschere_luci")
		return 0
	# atlante a scaffali: le più alte prima
	voci.sort_custom(func(a, b): return int(a["h"]) > int(b["h"]))
	var x := 0
	var y := 0
	var alto := 0
	for v in voci:
		if x + int(v["w"]) + BORDO * 2 > LATO_MAX:
			x = 0
			y += alto
			alto = 0
		v["x"] = x + BORDO
		v["y"] = y + BORDO
		x += int(v["w"]) + BORDO * 2
		alto = maxi(alto, int(v["h"]) + BORDO * 2)
	var H := mini(LATO_MAX, nearest_po2(y + alto))
	var W := LATO_MAX if y > 0 else nearest_po2(x)
	var img := Image.create(W, H, false, Image.FORMAT_L8)
	var regioni := {}
	for v in voci:
		if int(v["y"]) + int(v["h"]) > H:
			continue                          # non ci sta (tavolo con troppe luci): resta spenta, il resto funziona
		var dl: Dictionary = v["dl"]
		var box: Rect2 = v["box"]
		var forma: PackedVector2Array = dl["forma"]
		var c: Vector2 = dl["centro"]
		var w := int(v["w"])
		var h := int(v["h"])
		for py in h:
			for px in w:
				var p := box.position + Vector2((px + 0.5) / w * box.size.x, (py + 0.5) / h * box.size.y)
				var lv := valore(p.distance_to(c), float(dl["raggio"]), float(dl["sfumatura"]), Geometry2D.is_point_in_polygon(p, forma), bool(dl["lampadina"]))
				if lv > 0.0:
					img.set_pixel(int(v["x"]) + px, int(v["y"]) + py, Color(lv, lv, lv))
		regioni[v["id"]] = {"px": Rect2(int(v["x"]), int(v["y"]), w, h), "mm": box}
	if not desc.get("immagini") is Dictionary:
		desc["immagini"] = {}
	desc["immagini"]["maschere_luci"] = Marshalls.raw_to_base64(img.save_png_to_buffer())
	desc["maschere_luci"] = regioni
	return regioni.size()
