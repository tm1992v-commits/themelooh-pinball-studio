# SPDX-License-Identifier: GPL-3.0-or-later
## Prova del tabellone: caratteri a punti (caratteri.gd) e cifre a segmenti (segmenti.gd).
extends Node

const Car := preload("res://addons/themelooh_pinball_studio/grafica/tabellone/caratteri.gd")
const Seg := preload("res://addons/themelooh_pinball_studio/grafica/tabellone/segmenti.gd")

# Tabella attesa delle barrette (stessi dati del compito, scritta qui per confronto indipendente).
const BARRE := [
	[Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)],
	[Vector2i(6, 0), Vector2i(6, 1), Vector2i(6, 2), Vector2i(6, 3), Vector2i(6, 4)],
	[Vector2i(6, 6), Vector2i(6, 7), Vector2i(6, 8), Vector2i(6, 9), Vector2i(6, 10)],
	[Vector2i(1, 10), Vector2i(2, 10), Vector2i(3, 10), Vector2i(4, 10), Vector2i(5, 10)],
	[Vector2i(0, 6), Vector2i(0, 7), Vector2i(0, 8), Vector2i(0, 9), Vector2i(0, 10)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4)],
	[Vector2i(1, 5), Vector2i(2, 5)],
	[Vector2i(7, 9), Vector2i(7, 10)],
	[Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(2, 4)],
	[Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4)],
	[Vector2i(5, 1), Vector2i(5, 2), Vector2i(4, 3), Vector2i(4, 4)],
	[Vector2i(4, 5), Vector2i(5, 5)],
	[Vector2i(4, 6), Vector2i(4, 7), Vector2i(5, 8), Vector2i(5, 9)],
	[Vector2i(3, 6), Vector2i(3, 7), Vector2i(3, 8), Vector2i(3, 9)],
	[Vector2i(2, 6), Vector2i(2, 7), Vector2i(1, 8), Vector2i(1, 9)],
]

var _ok := 0
var _ko := 0

func _verifica(cond: bool, nome: String) -> void:
	if cond:
		_ok += 1
	else:
		_ko += 1
		print("FALLITO: ", nome)

func _ready() -> void:
	_prova_segni()
	_prova_coppie()
	_prova_misure()
	_prova_grande_da_piccolo()
	_prova_colore_bordo()
	_prova_segmenti()
	print("==== TABELLONE CARATTERI: %d OK, %d FALLITI ====" % [_ok, _ko])
	get_tree().quit(1 if _ko > 0 else 0)

func _prova_segni() -> void:
	var conta := 0
	for codice in range(33, 127):
		var c := String.chr(codice)
		if not Car.SEGNI.has(c):
			_verifica(false, "segno mancante: " + c)
			continue
		conta += 1
		var righe: PackedStringArray = String(Car.SEGNI[c]).split("/")
		var buono := righe.size() == 5
		if buono:
			for r in righe:
				if r.length() != 3:
					buono = false
				for k in r.length():
					var ch := r.substr(k, 1)
					if ch != "#" and ch != ".":
						buono = false
		_verifica(buono, "forma sbagliata per: " + c)
	_verifica(conta == 94, "94 segni presenti (trovati %d)" % conta)
	_verifica(Car.SEGNI.size() == 94, "SEGNI ha 94 voci")
	for c in [",", ":", ".", ";", "'", "!"]:
		var righe: PackedStringArray = String(Car.SEGNI[c]).split("/")
		var solo_prima := true
		for r in righe:
			if r.substr(1, 1) == "#" or r.substr(2, 1) == "#":
				solo_prima = false
		_verifica(solo_prima, "solo prima colonna per: " + c)

func _prova_coppie() -> void:
	# Unica coppia con lo stesso disegno, dichiarata: O/0 (lettera O e cifra zero sono lo stesso ovale).
	var ammesse := {"O|0": true, "0|O": true}
	var caratteri := ""
	for c in range(48, 58):
		caratteri += String.chr(c)
	for c in range(65, 91):
		caratteri += String.chr(c)
	for c in range(97, 123):
		caratteri += String.chr(c)
	var uguali := 0
	for i in caratteri.length():
		for j in range(i + 1, caratteri.length()):
			var a := caratteri.substr(i, 1)
			var b := caratteri.substr(j, 1)
			if Car.SEGNI[a] == Car.SEGNI[b]:
				if not ammesse.has(a + "|" + b):
					uguali += 1
					_verifica(false, "disegno uguale per %s e %s" % [a, b])
	_verifica(uguali == 0, "nessuna coppia uguale non dichiarata")

func _prova_misure() -> void:
	_verifica(Car.misura("AB", true) == Vector2i(16, 14), "misura AB grande")
	_verifica(Car.misura("1,234,567", true) == Vector2i(64, 14), "misura 1,234,567 grande")
	_verifica(Car.misura("Ball 1", false) == Vector2i(24, 7), "misura Ball 1 piccolo")
	_verifica(Car.misura("A\nBC", true) == Vector2i(16, 28), "misura A\\nBC grande")
	_verifica(Car.misura("", true) == Vector2i(0, 0), "misura vuoto grande")
	_verifica(Car.misura("", false) == Vector2i(0, 0), "misura vuoto piccolo")
	_verifica(Car.misura("12,340", true, 1) == Vector2i(56, 14), "misura 12,340 grande bordo 1")
	_verifica(Car.misura("12,340", true, 0) == Vector2i(44, 14), "misura 12,340 grande senza bordo")
	_verifica(Car.misura("\u00e9", false) == Car.misura("?", false), "sconosciuto come ?")
	_verifica(Car.disegna("", true, Color.WHITE) == null, "disegna vuoto = null")

func _prova_grande_da_piccolo() -> void:
	var ps := Car.disegna("A", false, Color.WHITE)
	var pg := Car.disegna("A", true, Color.WHITE)
	_verifica(ps != null and pg != null, "immagini A non nulle")
	if ps == null or pg == null:
		return
	_verifica(ps.get_size() == Vector2i(4, 7), "A piccolo 4x7")
	_verifica(pg.get_size() == Vector2i(8, 14), "A grande 8x14")
	var fuori := false
	for y in ps.get_height():
		for x in ps.get_width():
			if (x >= 3 or y >= 5) and ps.get_pixel(x, y).a > 0.0:
				fuori = true
	_verifica(not fuori, "A piccolo tutto in 3x5")
	var col_base := [0, 2, 5]
	var col_larg := [2, 3, 2]
	var rig_base := [0, 2, 5, 8, 11]
	var rig_alte := [2, 3, 3, 3, 2]
	var attesi := 0
	for y in pg.get_height():
		for x in pg.get_width():
			if pg.get_pixel(x, y).a > 0.0:
				attesi += 1
	var giusti := true
	var atteso := 0
	var coperto := true
	for r in 5:
		for c in 3:
			var acceso := ps.get_pixel(c, r).a > 0.0
			if not acceso:
				continue
			atteso += col_larg[c] * rig_alte[r]
			for dy in rig_alte[r]:
				for dx in col_larg[c]:
					if pg.get_pixel(col_base[c] + dx, rig_base[r] + dy).a <= 0.0:
						giusti = false
	for y in pg.get_height():
		for x in pg.get_width():
			if pg.get_pixel(x, y).a <= 0.0:
				continue
			var trovato := false
			for r in 5:
				for c in 3:
					if x >= col_base[c] and x < col_base[c] + col_larg[c] and y >= rig_base[r] and y < rig_base[r] + rig_alte[r]:
						if ps.get_pixel(c, r).a > 0.0:
							trovato = true
			if not trovato:
				coperto = false
	_verifica(giusti, "A grande copre ogni punto di A piccolo")
	_verifica(attesi == atteso, "A grande: punti %d attesi %d" % [attesi, atteso])
	_verifica(coperto, "A grande senza punti in piu'")

func _prova_colore_bordo() -> void:
	var rosso := Color(1.0, 0.0, 0.0, 1.0)
	var im := Car.disegna("A", false, rosso)
	_verifica(im != null and im.get_format() == Image.FORMAT_RGBA8, "formato RGBA8")
	if im == null:
		return
	var p := im.get_pixel(1, 0)
	_verifica(p.r == 1.0 and p.g == 0.0 and p.b == 0.0 and p.a == 1.0, "colore lettera")
	_verifica(im.get_pixel(0, 0).a == 0.0, "punto spento trasparente")
	var blu := Color(0.0, 0.0, 1.0, 1.0)
	var ib := Car.disegna("A", true, Color.WHITE, 1, blu)
	_verifica(ib != null and ib.get_size() == Vector2i(10, 14), "A grande bordo 1: 10x14")
	if ib == null:
		return
	# A grande riga 0 ".#.": pixel x 2..4, y 0..1; spostato di 1 => x 3..5
	_verifica(ib.get_pixel(3, 0) == Color.WHITE, "lettera spostata di 1 a destra")
	_verifica(ib.get_pixel(2, 0) == blu, "bordo a sinistra della lettera")
	_verifica(ib.get_pixel(6, 0) == blu, "bordo a destra della lettera")
	_verifica(ib.get_pixel(7, 0).a == 0.0, "niente bordo oltre 1 punto")
	_verifica(ib.get_pixel(0, 0).a == 0.0, "bordo fuori immagine perso")

func _attesi_bit(bit: int, casella: int) -> Dictionary:
	var d := {}
	var cx := (casella % 16) * 8
	var cy := 2 if casella < 16 else 19
	for p in BARRE[bit]:
		d[Vector2i(cx + p.x, cy + p.y)] = true
	return d

func _colore_spento(colore: Color) -> Color:
	var r := 0 if colore.r8 == 0 else maxi(2, int(round(float(colore.r8) * 2.0 / 255.0)))
	var g := 0 if colore.g8 == 0 else maxi(2, int(round(float(colore.g8) * 2.0 / 255.0)))
	var b := 0 if colore.b8 == 0 else maxi(2, int(round(float(colore.b8) * 2.0 / 255.0)))
	return Color8(r, g, b)

func _confronta_immagine(img: Image, attesi: Dictionary, nome: String, colore: Color = Color.WHITE) -> void:
	var spento := _colore_spento(colore)
	var barrette := {}
	for i in 32:
		var cx := (i % 16) * 8
		var cy := 2 if i < 16 else 19
		for b in 15:
			for p in BARRE[b]:
				barrette[Vector2i(cx + p.x, cy + p.y)] = true
	var buono := true
	var n_accesi := 0
	for y in img.get_height():
		for x in img.get_width():
			var pos := Vector2i(x, y)
			var pixel := img.get_pixel(x, y)
			if attesi.has(pos):
				n_accesi += 1
				if pixel != colore:
					buono = false
			elif barrette.has(pos):
				if pixel != spento:
					buono = false
			elif pixel != Color(0.0, 0.0, 0.0):
				buono = false
	if not buono:
		print("  ", nome, ": accesi ", n_accesi, " attesi ", attesi.size())
	_verifica(buono, nome)

func _prova_segmenti() -> void:
	var bianco := Color.WHITE
	for b in 15:
		var bit := 1 << b
		var img0 := Seg.disegna([bit], bianco)
		_verifica(img0.get_size() == Vector2i(128, 32) and img0.get_format() == Image.FORMAT_RGB8, "segmenti 128x32 RGB8")
		_confronta_immagine(img0, _attesi_bit(b, 0), "bit %d casella 0" % b)
		var v31: Array = []
		for i in 32:
			v31.append(0)
		v31[31] = bit
		var img31 := Seg.disegna(v31, bianco)
		_confronta_immagine(img31, _attesi_bit(b, 31), "bit %d casella 31" % b)
	# 0x7f7f accende tutte le barrette tranne il punto (bit 7 = 0x80 non e' in 0x7f7f);
	# 0x7fff accende davvero tutte e 15 le barrette, punto compreso.
	for coppia in [[0x7f7f, false], [0x7fff, true]]:
		var valore: int = coppia[0]
		var con_punto: bool = coppia[1]
		var tutti: Array = []
		for i in 32:
			tutti.append(valore)
		var img := Seg.disegna(tutti, bianco)
		var attesi := {}
		for i in 32:
			var cx := (i % 16) * 8
			var cy := 2 if i < 16 else 19
			for b in 15:
				if b == 7 and not con_punto:
					continue
				for p in BARRE[b]:
					attesi[Vector2i(cx + p.x, cy + p.y)] = true
		_confronta_immagine(img, attesi, "valore %d su tutte le caselle" % valore)
	var img15 := Seg.disegna([0x8000], bianco)
	_confronta_immagine(img15, {}, "bit 15 non fa niente")
	var misti: Array = [null, "x", -1, 1.0]
	var img_m := Seg.disegna(misti, bianco)
	var attesi_m := {}
	for b in 15:
		for p in BARRE[b]:
			attesi_m[Vector2i(16 + p.x, 2 + p.y)] = true
	for p in BARRE[0]:
		attesi_m[Vector2i(24 + p.x, 2 + p.y)] = true
	_confronta_immagine(img_m, attesi_m, "mancanti/non numerici/negativi/float")
	var img_c := Seg.disegna([1], Color(1.0, 0.5, 0.0))
	var pc := img_c.get_pixel(1, 2)
	_verifica(pc.r == 1.0 and pc.b == 0.0 and abs(pc.g - 0.5) < 0.01, "colore segmenti")
