# SPDX-License-Identifier: GPL-3.0-or-later
## Telecamera dall'alto della cottura PRO (MP4): vista quasi ortografica sul tavolo VPX (x destra, y giù, z verso
## chi guarda), quota QUOTA, e matrice inversa per il lettore di Play2DPalla.table_height_at.
@tool
class_name CameraPro
extends RefCounted

const QUOTA := 130000.0
const ALTEZZA_PX := 2160
const FASCIA_ALTO := 0.08
const MARGINE_PX := 40
const VICINO := QUOTA - 3000.0
const LONTANO := QUOTA + 3000.0

var w_px: int
var h_px: int
var k: float
var cx: float
var cy: float
var cz: float


## bordi in unità VPX
static func per_tavolo(bordi: Rect2) -> CameraPro:
	var c := CameraPro.new()
	c.h_px = ALTEZZA_PX
	var alto := roundi(c.h_px * FASCIA_ALTO)
	c.k = float(c.h_px - alto) / bordi.size.y
	var w := ceili(bordi.size.x * c.k) + 2 * MARGINE_PX
	if w % 2 != 0:
		w += 1
	c.w_px = w
	c.cx = bordi.position.x + bordi.size.x * 0.5
	c.cy = bordi.position.y + (c.h_px * 0.5 - alto) / c.k
	c.cz = QUOTA
	return c


func pixel(p: Vector3) -> Vector2:
	var f := k * cz / (cz - p.z)
	return Vector2(w_px * 0.5 + (p.x - cx) * f, h_px * 0.5 + (p.y - cy) * f)


## 16 float per righe; il lettore fa a[c] = nx*m[c] + ny*m[4+c] + zn*m[8+c] + m[12+c]
func inv_vp() -> Array:
	var n := VICINO
	var f := LONTANO
	var a := f / (f - n)
	var b := -f * n / (f - n)
	return [
		w_px / (2.0 * k * cz), 0.0, 0.0, 0.0,
		0.0, -h_px / (2.0 * k * cz), 0.0, 0.0,
		cx / b, cy / b, cz / b, 1.0 / b,
		-cx * a / b, -cy * a / b, -cz * a / b - 1.0, -a / b,
	]


func dizionario() -> Dictionary:
	return {"w": w_px, "h": h_px, "k": k, "cx": cx, "cy": cy, "cz": cz}


func per_play2d() -> Dictionary:
	return {
		"larghezza": w_px,
		"altezza": h_px,
		"camera": [cx, cy, cz],
		"inv_vp": inv_vp(),
		"z_vicino": 0.0,
		"fascia_alto": FASCIA_ALTO,
	}
