# SPDX-License-Identifier: GPL-3.0-or-later
## Caratteri a punti del tabellone: disegni 3x5 (piccoli) e 7x13 (grandi), misura e disegno su Image.
extends RefCounted

const SEGNI := {
	"!": "#../#../#../.../#..",
	"\"": "#.#/#.#/.../.../...",
	"#": ".#./###/.#./###/.#.",
	"$": ".##/#../.#./..#/##.",
	"%": "#.#/..#/.#./#../#.#",
	"&": ".#./#.#/.#./#.#/.##",
	"'": "#../#../.../.../...",
	"(": ".#./#../#../#../.#.",
	")": ".#./..#/..#/..#/.#.",
	"*": "#.#/.#./#.#/.../...",
	"+": ".../.#./###/.#./...",
	",": ".../.../.../#../#..",
	"-": ".../.../###/.../...",
	".": ".../.../.../.../#..",
	"/": "..#/..#/.#./#../#..",
	"0": "###/#.#/#.#/#.#/###",
	"1": ".#./##./.#./.#./###",
	"2": "###/..#/###/#../###",
	"3": "###/..#/.##/..#/###",
	"4": "#.#/#.#/###/..#/..#",
	"5": "###/#../###/..#/###",
	"6": "###/#../###/#.#/###",
	"7": "###/..#/.#./.#./.#.",
	"8": "###/#.#/###/#.#/###",
	"9": "###/#.#/###/..#/###",
	":": ".../#../.../#../...",
	";": ".../#../.../#../#..",
	"<": "..#/.#./#../.#./..#",
	"=": ".../###/.../###/...",
	">": "#../.#./..#/.#./#..",
	"?": "###/..#/.#./.../.#.",
	"@": "###/#.#/###/#../###",
	"A": ".#./#.#/###/#.#/#.#",
	"B": "##./#.#/##./#.#/##.",
	"C": "###/#../#../#../###",
	"D": "##./#.#/#.#/#.#/##.",
	"E": "###/#../##./#../###",
	"F": "###/#../##./#../#..",
	"G": "###/#../#.#/#.#/###",
	"H": "#.#/#.#/###/#.#/#.#",
	"I": "###/.#./.#./.#./###",
	"J": "..#/..#/..#/#.#/.#.",
	"K": "#.#/#.#/##./#.#/#.#",
	"L": "#../#../#../#../###",
	"M": "#.#/###/###/#.#/#.#",
	"N": "##./#.#/#.#/#.#/#.#",
	"O": "###/#.#/#.#/#.#/###",
	"P": "###/#.#/###/#../#..",
	"Q": "###/#.#/#.#/###/..#",
	"R": "##./#.#/##./#.#/#.#",
	"S": ".##/#../.#./..#/##.",
	"T": "###/.#./.#./.#./.#.",
	"U": "#.#/#.#/#.#/#.#/###",
	"V": "#.#/#.#/#.#/#.#/.#.",
	"W": "#.#/#.#/###/###/#.#",
	"X": "#.#/#.#/.#./#.#/#.#",
	"Y": "#.#/#.#/.#./.#./.#.",
	"Z": "###/..#/.#./#../###",
	"[": "##./#../#../#../##.",
	"\\": "#../#../.#./..#/..#",
	"]": ".##/..#/..#/..#/.##",
	"^": ".#./#.#/.../.../...",
	"_": ".../.../.../.../###",
	"`": "#../.#./.../.../...",
	"a": ".../.##/#.#/#.#/.##",
	"b": "#../#../##./#.#/##.",
	"c": ".../.##/#../#../.##",
	"d": "..#/..#/.##/#.#/.##",
	"e": ".##/#.#/###/#../.##",
	"f": ".##/#../##./#../#..",
	"g": ".##/#.#/.##/..#/.#.",
	"h": "#../#../##./#.#/#.#",
	"i": ".#./.../.#./.#./.#.",
	"j": "..#/.../..#/..#/##.",
	"k": "#../#../#.#/##./#.#",
	"l": "#../#../#../#../.#.",
	"m": ".../.../###/###/#.#",
	"n": ".../.../##./#.#/#.#",
	"o": ".../.../.#./#.#/.#.",
	"p": ".../##./#.#/##./#..",
	"q": ".../.##/#.#/.##/..#",
	"r": ".../.../#.#/##./#..",
	"s": ".../.##/##./..#/##.",
	"t": ".#./###/.#./.#./.#.",
	"u": ".../.../#.#/#.#/###",
	"v": ".../.../#.#/#.#/.#.",
	"w": ".../.../#.#/###/#.#",
	"x": ".../.../#.#/.#./#.#",
	"y": ".../#.#/#.#/.##/..#",
	"z": ".../###/..#/.#./###",
	"{": ".##/.#./#../.#./.##",
	"|": "#../#../#../#../#..",
	"}": "##./.#./..#/.#./##.",
	"~": ".../##./.##/.../...",
}

const COL_BASE := [0, 2, 5]
const COL_LARG := [2, 3, 2]
const RIG_BASE := [0, 2, 5, 8, 11]
const RIG_ALTE := [2, 3, 3, 3, 2]

static var _memoria: Dictionary = {}

static func _altezza_casella(grande: bool) -> int:
	return 14 if grande else 7

static func _larghezza_casella(c: String, grande: bool) -> int:
	if c == " ":
		return 8 if grande else 4
	var ch := c if SEGNI.has(c) else "?"
	if grande:
		if ch == "," or ch == ";":
			return 4
		if ch == "." or ch == ":":
			return 3
		return 8
	if ch == ",":
		return 2
	return 4

static func misura(testo: String, grande: bool, bordo := 0) -> Vector2i:
	if testo.is_empty():
		return Vector2i(0, 0)
	var righe := testo.split("\n", true)
	var largh_max := 0
	for riga in righe:
		var w := 0
		for i in riga.length():
			w += _larghezza_casella(riga.substr(i, 1), grande) + 2 * bordo
		if w > largh_max:
			largh_max = w
	if largh_max <= 0:
		return Vector2i(0, 0)
	return Vector2i(largh_max, righe.size() * _altezza_casella(grande))

static func _cella(c: String, grande: bool, colore: Color, bordo: int, colore_bordo: Color) -> Image:
	if c == " ":
		return null
	var disegno := c if SEGNI.has(c) else "?"
	var chiave := "%s|%d|%s|%d|%s" % [disegno, 1 if grande else 0, colore.to_html(), bordo, colore_bordo.to_html()]
	if _memoria.has(chiave):
		return _memoria[chiave]
	if _memoria.size() > 2000:
		_memoria.clear()
	var lw := _larghezza_casella(disegno, grande)
	var hc := _altezza_casella(grande)
	var w := lw + 2 * bordo
	var img := Image.create(w, hc, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var accesi := PackedByteArray()
	accesi.resize(w * hc)
	accesi.fill(0)
	var righe: PackedStringArray = String(SEGNI[disegno]).split("/")
	for r in 5:
		var riga: String = righe[r]
		for col in 3:
			if riga.substr(col, 1) != "#":
				continue
			if grande:
				for dy in RIG_ALTE[r]:
					for dx in COL_LARG[col]:
						var px: int = COL_BASE[col] + dx + bordo
						var py: int = RIG_BASE[r] + dy
						if px >= 0 and px < w and py >= 0 and py < hc:
							accesi[py * w + px] = 1
			else:
				var px2: int = col + bordo
				var py2: int = r
				if px2 >= 0 and px2 < w and py2 >= 0 and py2 < hc:
					accesi[py2 * w + px2] = 1
	for y in hc:
		for x in w:
			if accesi[y * w + x] == 1:
				img.set_pixel(x, y, colore)
	if bordo > 0:
		var bordo_px: Array[Vector2i] = []
		for y in hc:
			for x in w:
				if accesi[y * w + x] == 1:
					continue
				var tocca := false
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dy == 0:
							continue
						var nx := x + dx
						var ny := y + dy
						if nx >= 0 and ny >= 0 and nx < w and ny < hc and accesi[ny * w + nx] == 1:
							tocca = true
							break
					if tocca:
						break
				if tocca:
					bordo_px.append(Vector2i(x, y))
		for p in bordo_px:
			img.set_pixel(p.x, p.y, colore_bordo)
	_memoria[chiave] = img
	return img

static func disegna(testo: String, grande: bool, colore: Color, bordo := 0, colore_bordo := Color.BLACK) -> Image:
	var m := misura(testo, grande, bordo)
	if m.x <= 0 or m.y <= 0:
		return null
	var img := Image.create(m.x, m.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hc := _altezza_casella(grande)
	var righe := testo.split("\n", true)
	for ir in righe.size():
		var riga: String = righe[ir]
		var x := 0
		var y := ir * hc
		for i in riga.length():
			var c := riga.substr(i, 1)
			var lw := _larghezza_casella(c, grande)
			var cella := _cella(c, grande, colore, bordo, colore_bordo)
			if cella != null:
				img.blit_rect(cella, Rect2i(0, 0, cella.get_width(), cella.get_height()), Vector2i(x, y))
			x += lw + 2 * bordo
	return img
