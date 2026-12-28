# SPDX-License-Identifier: GPL-3.0-or-later
## Tabellone alfanumerico 128x32: 32 caselle 8x16 con 15 barrette (disegno 8x11 in coordinate casella).
extends RefCounted

const LARGHEZZA := 128
const ALTEZZA := 32
const CAS_LARG := 8
const ALTE := 16
const PER_RIGA := 16
const Y_DISEGNO := [2, 19]
const ALTEZZA_DISEGNO := 11

# Per ogni bit 0-14: elenco di rettangoli [x1, y1, x2, y2] con estremi compresi.
const BARRETTE := [
	[[1, 0, 5, 0]],                                            # bit 0: alto
	[[6, 0, 6, 4]],                                            # bit 1: destra alta
	[[6, 6, 6, 10]],                                           # bit 2: destra bassa
	[[1, 10, 5, 10]],                                          # bit 3: basso
	[[0, 6, 0, 10]],                                           # bit 4: sinistra bassa
	[[0, 0, 0, 4]],                                            # bit 5: sinistra alta
	[[1, 5, 2, 5]],                                            # bit 6: mezzo a sinistra
	[[7, 9, 7, 10]],                                           # bit 7: punto
	[[1, 1, 1, 1], [1, 2, 1, 2], [2, 3, 2, 3], [2, 4, 2, 4]],  # bit 8: diagonale alta sinistra
	[[3, 1, 3, 4]],                                            # bit 9: verticale alta
	[[5, 1, 5, 1], [5, 2, 5, 2], [4, 3, 4, 3], [4, 4, 4, 4]],  # bit 10: diagonale alta destra
	[[4, 5, 5, 5]],                                            # bit 11: mezzo a destra
	[[4, 6, 4, 6], [4, 7, 4, 7], [5, 8, 5, 8], [5, 9, 5, 9]],  # bit 12: diagonale bassa destra
	[[3, 6, 3, 9]],                                            # bit 13: verticale bassa
	[[2, 6, 2, 6], [2, 7, 2, 7], [1, 8, 1, 8], [1, 9, 1, 9]],  # bit 14: diagonale bassa sinistra
]

static var _memoria: Dictionary = {}

static func _colore_spento(colore: Color) -> Color:
	# 2/255 del colore acceso per ogni componente non nulla (max 2); componente 0 resta 0.
	var r := 0 if colore.r8 == 0 else maxi(2, int(round(float(colore.r8) * 2.0 / 255.0)))
	var g := 0 if colore.g8 == 0 else maxi(2, int(round(float(colore.g8) * 2.0 / 255.0)))
	var b := 0 if colore.b8 == 0 else maxi(2, int(round(float(colore.b8) * 2.0 / 255.0)))
	return Color8(r, g, b)

static func _cella(valore: int, colore: Color) -> Image:
	var v := valore & 0x7fff
	var chiave := "%d|%s" % [v, colore.to_html()]
	if _memoria.has(chiave):
		return _memoria[chiave]
	if _memoria.size() > 2000:
		_memoria.clear()
	var img := Image.create(CAS_LARG, ALTEZZA_DISEGNO, false, Image.FORMAT_RGB8)
	img.fill(Color(0, 0, 0))
	var spento := _colore_spento(colore)
	for b in 15:
		for barra in BARRETTE[b]:
			for y in range(int(barra[1]), int(barra[3]) + 1):
				for x in range(int(barra[0]), int(barra[2]) + 1):
					img.set_pixel(x, y, spento)
	for b in 15:
		if (v & (1 << b)) == 0:
			continue
		for barra in BARRETTE[b]:
			for y in range(int(barra[1]), int(barra[3]) + 1):
				for x in range(int(barra[0]), int(barra[2]) + 1):
					img.set_pixel(x, y, colore)
	_memoria[chiave] = img
	return img

static func disegna(valori: Array, colore: Color) -> Image:
	var img := Image.create(LARGHEZZA, ALTEZZA, false, Image.FORMAT_RGB8)
	img.fill(Color(0, 0, 0))
	for i in 32:
		var v := 0
		if i < valori.size():
			var e = valori[i]
			if typeof(e) == TYPE_INT or typeof(e) == TYPE_FLOAT:
				v = int(e)
		var cella := _cella(v, colore)
		var cx := (i % PER_RIGA) * CAS_LARG
		var cy: int = Y_DISEGNO[0 if i < PER_RIGA else 1]
		img.blit_rect(cella, Rect2i(0, 0, CAS_LARG, ALTEZZA_DISEGNO), Vector2i(cx, cy))
	return img
