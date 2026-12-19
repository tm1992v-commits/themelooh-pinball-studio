# SPDX-License-Identifier: GPL-3.0-or-later
## Tradotto da VUPIICS src/renderer/Play2D.cpp (GPLv3+): il VELO dei flasher vivi (passo G4 del piano
## PIANO_GRAFICA_COME_PLAY2D.md, R16Z_2d). velo.bin ha un byte per pixel cotto: 254 x la trasmissione delle plastiche
## trasparenti davanti al piano, misurata dalla cottura, 255 dove non c'è niente, 0 dove è coperto e non si sa.
## L'immagine di un flasher vivo disegnato nel passo BASSO si disegna con una copia «velata»: per ogni texel la
## trasmissione della plastica nel punto del tavolo dove il quadro lo porta moltiplica l'alfa (e per i flasher additivi
## anche l'rgb, perché lì il contributo è colore x alfa). Le copie già cotte dalla cottura (velati[], s_veloBake) si
## usano così come sono; le altre si calcolano una volta sola (VeloFlasherImage 762-881).
## Qui c'è solo il calcolo puro (dati + Image RGBA8 -> Image RGBA8), nessun disegno: la cache delle copie e le texture
## stanno in Play2DVista.
class_name Play2DVelo
extends RefCounted

const Play2DDati := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_dati.gd")

## Play2D.cpp:87: VELO_MAX_BYTES = 32u << 20 (tetto di memoria delle copie velate calcolate)
const VELO_MAX_BYTES := 32 << 20


## Play2D.cpp:682-688 VeloT: trasmissione della plastica davanti a un pixel cotto. 1 dove non c'è niente (255), dove non
## si sa (0), fuori dalla mappa e senza velo.bin; altrimenti velo / 254.
static func velo_t(dati: Play2DDati, x: int, y: int) -> float:
	# 684-685
	if dati.velo.is_empty() or x < 0 or y < 0 or x >= dati.velo_w or y >= dati.velo_h:
		return 1.0
	# 686-687
	var v: int = dati.velo[y * dati.velo_w + x]
	return 1.0 if (v == 0 or v >= 254) else float(v) / 254.0


## Play2D.cpp:691-711 FlasherCornersBaked: i quattro angoli del flasher in pixel della cottura (camera della cottura, la
## stessa matrice di DrawFlashers) con le loro uv. quadro = i 4 punti del flasher in unità del tavolo
## (fonte.flasher_quadro, GetPlay2DQuad 960-976), uv = le 4 coordinate tu/tv (fonte.flasher_uv, RenderSetup 906-926).
## Restituisce {"px": [4], "py": [4], "tu": [4], "tv": [4]} oppure {} (senza camera della cottura, dimensioni non
## valide, punti mancanti o punto dietro la camera: 693-694, 696-697, 703-704).
static func flasher_corners_baked(dati: Play2DDati, quadro: Array, uv: Array) -> Dictionary:
	# 693-694
	if not dati.ha_vp or not (dati.baked_w > 1.0) or not (dati.baked_h > 1.0):
		return {}
	# 696-697: GetPlay2DQuad falso (non 4 punti)
	if not (quadro is Array) or not (uv is Array) or (quadro as Array).size() != 4 or (uv as Array).size() != 4:
		return {}
	var px: Array = []
	var py: Array = []
	var tu: Array = []
	var tv: Array = []
	var vp := dati.vp
	for k in 4:
		var q: Vector3 = quadro[k]
		# 700-702: c[m] = q.x * s_vp[m] + q.y * s_vp[4 + m] + q.z * s_vp[8 + m] + s_vp[12 + m] (doppia precisione)
		var c0 := q.x * vp[0] + q.y * vp[4] + q.z * vp[8] + vp[12]
		var c1 := q.x * vp[1] + q.y * vp[5] + q.z * vp[9] + vp[13]
		var c3 := q.x * vp[3] + q.y * vp[7] + q.z * vp[11] + vp[15]
		if absf(c3) < 1e-12:
			return {}  # 703-704
		# 705-706: (float)(c[0] / c[3]): Vector2 è a 32 bit, come il float del C++
		var cl := Vector2(c0 / c3, c1 / c3)
		px.append((cl.x + 1.0) * 0.5 * dati.baked_w)
		py.append((1.0 - cl.y) * 0.5 * dati.baked_h)
		# 707-708
		var u: Vector2 = uv[k]
		tu.append(u.x)
		tv.append(u.y)
	return {"px": px, "py": py, "tu": tu, "tv": tv}


## Play2D.cpp:713-716 Det3: determinante di una matrice 3x3 in ordine di riga
static func det3(m: Array) -> float:
	return float(m[0]) * (float(m[4]) * float(m[8]) - float(m[5]) * float(m[7])) \
		- float(m[1]) * (float(m[3]) * float(m[8]) - float(m[5]) * float(m[6])) \
		+ float(m[2]) * (float(m[3]) * float(m[7]) - float(m[4]) * float(m[6]))


## Play2D.cpp:721-756 FitAffineUV: minimi quadrati della mappa affine texel (u, v) -> pixel cotti (x, y) sui quattro
## angoli del flasher. m = [a, b, c, A, B, C] con x = a u + b v + c e y = A u + B v + C.
## Restituisce [true, m] oppure [false, []] se i quattro angoli non hanno area sullo schermo (|det| < 1e-9, 741-742).
static func fit_affine_uv(px: Array, py: Array, tu: Array, tv: Array) -> Array:
	var suu := 0.0
	var suv := 0.0
	var svv := 0.0
	var su := 0.0
	var sv := 0.0
	var sux := 0.0
	var svx := 0.0
	var sx := 0.0
	var suy := 0.0
	var svy := 0.0
	var sy := 0.0
	# 724-738
	for k in 4:
		var u: float = float(tu[k])
		var v: float = float(tv[k])
		var x: float = float(px[k])
		var y: float = float(py[k])
		suu += u * u
		suv += u * v
		svv += v * v
		su += u
		sv += v
		sux += u * x
		svx += v * x
		sx += x
		suy += u * y
		svy += v * y
		sy += y
	# 739-742
	var mm: Array = [suu, suv, su, suv, svv, sv, su, sv, 4.0]
	var d := det3(mm)
	if absf(d) < 1e-9:
		return [false, []]
	# 743-755
	var cx0: Array = [sux, suv, su, svx, svv, sv, sx, sv, 4.0]
	var cx1: Array = [suu, sux, su, suv, svx, sv, su, sx, 4.0]
	var cx2: Array = [suu, suv, sux, suv, svv, svx, su, sv, sx]
	var cy0: Array = [suy, suv, su, svy, svv, sv, sy, sv, 4.0]
	var cy1: Array = [suu, suy, su, suv, svy, sv, su, sy, 4.0]
	var cy2: Array = [suu, suv, suy, suv, svv, svy, su, sv, sy]
	return [true, [det3(cx0) / d, det3(cx1) / d, det3(cx2) / d, det3(cy0) / d, det3(cy1) / d, det3(cy2) / d]]


## Play2D.cpp:804-881 VeloFlasherImage, la parte che calcola la copia (dopo il ramo delle copie già cotte 773-802): la
## mappa affine dei quattro angoli (FitAffineUV) porta ogni texel sul tavolo, VeloT legge la plastica lì e ne moltiplica
## l'alfa (e l'rgb se add_blend); i texel con alfa 0 non si toccano (835-836). px, py = i 4 angoli in pixel della cottura
## (flasher_corners_baked), tu, tv = le loro uv. Restituisce {} quando la copia non si può fare (angoli senza area 806-809,
## nessun texel velato 850-854); altrimenti {"immagine": Image RGBA8, "velati": numero di texel velati}.
## Il tetto di memoria (VELO_MAX_BYTES, 819-826) e la cache per «flasher|immagine» (765-768, 876-877) sono di chi chiama.
static func vela_immagine(dati: Play2DDati, px: Array, py: Array, tu: Array, tv: Array, img: Image, add_blend: bool) -> Dictionary:
	# 806-810: FlasherCornersBaked + FitAffineUV
	var fit := fit_affine_uv(px, py, tu, tv)
	if not bool(fit[0]):
		return {}
	var m: Array = fit[1]
	# 811-817: immagine leggibile in memoria (in C++ SRGBA/RGBA; TPS la porta a RGBA8 come LoadCpuImage 656-672)
	if img == null or img.get_width() <= 0 or img.get_height() <= 0:
		return {}
	var src := img
	if src.get_format() != Image.FORMAT_RGBA8:
		src = img.duplicate()
		src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width()
	var h := src.get_height()
	# 827-830: copia dei pixel
	var out := src.get_data()
	var velati := 0
	# 831-849
	for j in h:
		for i in w:
			var o := (j * w + i) * 4
			if out[o + 3] == 0:
				continue  # 835-836: niente flasher qui
			# 837-838: u, v del centro del texel; pixel cotto con la mappa affine, poi la trasmissione della plastica
			var u := (float(i) + 0.5) / float(w)
			var v := (float(j) + 0.5) / float(h)
			var tx := int(floor(float(m[0]) * u + float(m[1]) * v + float(m[2])))
			var ty := int(floor(float(m[3]) * u + float(m[4]) * v + float(m[5])))
			var t := velo_t(dati, tx, ty)
			if t >= 0.999:
				continue  # 839-840: nessuna plastica davanti a questo texel
			# 841-847
			out[o + 3] = clampi(int(roundf(float(out[o + 3]) * t)), 0, 255)
			if add_blend:
				out[o] = clampi(int(roundf(float(out[o]) * t)), 0, 255)
				out[o + 1] = clampi(int(roundf(float(out[o + 1]) * t)), 0, 255)
				out[o + 2] = clampi(int(roundf(float(out[o + 2]) * t)), 0, 255)
			velati += 1
	# 850-854: nessun texel velato -> niente copia (si disegna l'originale)
	if velati == 0:
		return {}
	# 855-864: la copia RGBA8
	return {"immagine": Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out), "velati": velati}
