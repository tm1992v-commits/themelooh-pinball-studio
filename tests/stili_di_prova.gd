# SPDX-License-Identifier: GPL-3.0-or-later
## CE3: stili di prova creati al volo per provare la scelta «stile del tavolo» senza stili di tavoli esistenti.
## Tutto nostro: PNG disegnate con Image (tinte e forme semplici) e stile.json con lo schema della libreria.
extends RefCounted

const CARTELLA := "stili_prova_tmp"

## Crea in stili_prova_tmp/ due stili (prova_a, prova_b) e li fa leggere alla libreria.
static func crea(Libreria) -> void:
	togli(Libreria)
	var radice := ProjectSettings.globalize_path(str(Libreria.BASE) + CARTELLA)
	for cart in ["prova_a/rampe", "prova_a/muri", "prova_a/palette", "prova_a/sensori", "prova_a/molla", "prova_a/bumper", "prova_a/luci",
			"prova_b/rampe", "prova_b/muri", "prova_b/palette"]:
		DirAccess.make_dir_recursive_absolute(radice + "/" + cart)
	# ---- prova_a: PNG
	_png(radice + "/prova_a/rampe/plastica_blu_prova.png", _png_striscia(527, 310, Color(0.22, 0.52, 0.95), Color(0.10, 0.28, 0.62)))
	_png(radice + "/prova_a/rampe/fili_metal.png", _png_striscia(527, 310, Color(0.62, 0.64, 0.68), Color(0.34, 0.36, 0.40)))
	_png(radice + "/prova_a/muri/muro_metal.png", _png_striscia(660, 47, Color(0.30, 0.31, 0.34), Color(0.22, 0.23, 0.26)))
	_png(radice + "/prova_a/muri/gomma_rubber_red.png", _png_striscia(660, 47, Color(0.78, 0.16, 0.14), Color(0.45, 0.09, 0.08)))
	_png(radice + "/prova_a/muri/gomma_rubber_black.png", _png_striscia(660, 47, Color(0.20, 0.20, 0.22), Color(0.10, 0.10, 0.12)))
	_png(radice + "/prova_a/palette/flipper_metal.png", _png_ellisse(910, 361, Color(0.64, 0.66, 0.70), Color(0.40, 0.42, 0.46)))
	_png(radice + "/prova_a/sensori/sensore_metal_riposo.png", _png_barra(119, 527, 0.24, Color(0.70, 0.72, 0.76)))
	_png(radice + "/prova_a/sensori/sensore_metal_premuto.png", _png_barra(63, 166, 0.42, Color(0.52, 0.54, 0.58)))
	for posa_m in [["0", 114, 307, 0.0, 240.0], ["25", 106, 256, 0.25, 250.156], ["50", 108, 205, 0.5, 259.846],
			["75", 110, 154, 0.75, 269.923], ["100", 110, 103, 1.0, 280.0]]:
		_png(radice + "/prova_a/molla/molla_plastic_%s.png" % str(posa_m[0]), _png_molla(int(posa_m[1]), int(posa_m[2]), Color(0.80, 0.81, 0.84)))
	_png(radice + "/prova_a/bumper/bumper_metal_red_spento.png", _png_bumper(704, 704, 130.0, 300.0, Color(0.60, 0.62, 0.66), Color(0.84, 0.86, 0.90)))
	_png(radice + "/prova_a/bumper/bumper_metal_red_acceso.png", _png_bumper(704, 704, 130.0, 300.0, Color(0.78, 0.42, 0.36), Color(0.95, 0.80, 0.72)))
	for col_l in [["ff4d33", Color(1.0, 0.302, 0.2)], ["4dccff", Color(0.302, 0.8, 1.0)]]:
		var hex_l := str(col_l[0])
		var clr: Color = col_l[1]
		_png(radice + "/prova_a/luci/inserto_%s_spento.png" % hex_l, _png_inserto(133, 131, clr.darkened(0.45)))
		_png(radice + "/prova_a/luci/inserto_%s_acceso.png" % hex_l, _png_inserto(298, 297, clr))
		_png(radice + "/prova_a/luci/lampadina_%s_spento.png" % hex_l, _png_inserto(133, 131, clr.darkened(0.45)))
		_png(radice + "/prova_a/luci/lampadina_%s_acceso.png" % hex_l, _png_inserto(298, 297, clr))
	# ---- prova_b: PNG
	_png(radice + "/prova_b/rampe/plastica_b.png", _png_striscia(527, 310, Color(0.30, 0.68, 0.38), Color(0.14, 0.38, 0.20)))
	_png(radice + "/prova_b/rampe/fili_b.png", _png_striscia(527, 310, Color(0.68, 0.70, 0.74), Color(0.38, 0.40, 0.44)))
	_png(radice + "/prova_b/muri/muro_metal.png", _png_striscia(660, 47, Color(0.30, 0.31, 0.34), Color(0.22, 0.23, 0.26)))
	_png(radice + "/prova_b/muri/gomma_rubber_black.png", _png_striscia(660, 47, Color(0.20, 0.20, 0.22), Color(0.10, 0.10, 0.12)))
	_png(radice + "/prova_b/palette/flipper_b.png", _png_ellisse(910, 361, Color(0.42, 0.74, 0.52), Color(0.24, 0.48, 0.32)))
	# ---- stile.json
	_scrivi_json(radice + "/prova_a/stile.json", _stile(_voci_prova_a()))
	_scrivi_json(radice + "/prova_b/stile.json", _stile(_voci_prova_b()))
	Libreria.cartella_stili = CARTELLA
	Libreria.ricarica_stili()
	Libreria.svuota_cache()

## Cancella SOLO la cartella stili_prova_tmp (file e sottocartelle) e rimette la libreria come prima.
static func togli(Libreria) -> void:
	var radice := ProjectSettings.globalize_path(str(Libreria.BASE) + CARTELLA)
	if DirAccess.dir_exists_absolute(radice):
		_cancella(radice)
	Libreria.cartella_stili = "stili"
	Libreria.ricarica_stili()
	Libreria.svuota_cache()

static func _cancella(percorso: String) -> void:
	var d := DirAccess.open(percorso)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		var figlio := percorso + "/" + n
		if d.current_is_dir():
			_cancella(figlio)
		else:
			DirAccess.remove_absolute(figlio)
		n = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(percorso)

# ================================================================ JSON degli stili di prova
static func _stile(voci: Dictionary) -> Dictionary:
	return {
		"schema": "tps-libreria-pezzi",
		"versione": 1,
		"licenza": "GPL-3.0-or-later",
		"autore": "TheMelooh",
		"vista_inclinazione_gradi": 0.0,
		"voci": voci,
	}

static func _im(px: Array, px_mm: float, larg: float, alt: float, file: String, ancora: Array) -> Dictionary:
	return {"px": px, "px_mm_x": px_mm, "px_mm_y": px_mm, "larghezza_mm": larg, "altezza_mm": alt, "file": file, "ancora": ancora}

static func _striscia(px: Array, px_mm: float, larg: float, alt: float, file: String, tratto: float, ancora: Array) -> Dictionary:
	return {"px": px, "px_mm_x": px_mm, "px_mm_y": px_mm, "larghezza_mm": larg, "altezza_mm": alt, "file": file,
		"ripete": true, "lunghezza_tratto_mm": tratto, "ancora": ancora, "ancora_v": 0.5}

static func _voce_rampa(file: String, visiva: float) -> Dictionary:
	var st := _striscia([527, 310], 5.1158, 103.01, 60.6, file, 103.01, [0.5, 0.5])
	st["larghezza_visiva_mm"] = visiva
	return {"tipo": "rampa", "larghezza_mm": 60.0, "striscia": st, "varianti": {"piano": st.duplicate(true)}}

static func _voce_muro(file: String) -> Dictionary:
	return {"tipo": "muro", "larghezza_mm": 9.24, "striscia": _striscia([660, 47], 5.11, 129.0, 9.24, file, 129.0, [0.5, 0.5])}

static func _voce_palette(file: String) -> Dictionary:
	return {"tipo": "palette", "lunghezza_pezzo_mm": 116.0,
		"immagini": {"riposo": _im([910, 361], 5.1158, 177.88, 70.57, file, [0.2, 0.5])}}

static func _voce_inserto(nome: String, modo: String) -> Dictionary:
	return {"tipo": "inserti", "larghezza_pezzo_mm": 26.0, "modo": modo,
		"immagini": {
			"spento": _im([133, 131], 5.1154, 26.0, 25.61, "luci/%s_spento.png" % nome, [0.5, 0.5]),
			"acceso": _im([298, 297], 5.1154, 58.26, 58.06, "luci/%s_acceso.png" % nome, [0.5, 0.5]),
		}}

static func _voci_prova_a() -> Dictionary:
	var voci := {}
	voci["rampa"] = {
		"plastica_blu_prova": _voce_rampa("rampe/plastica_blu_prova.png", 60.0),
		"fili_metal": _voce_rampa("rampe/fili_metal.png", 46.0),
	}
	voci["muri"] = {
		"muro_metal": _voce_muro("muri/muro_metal.png"),
		"gomma_rubber_red": _voce_muro("muri/gomma_rubber_red.png"),
		"gomma_rubber_black": _voce_muro("muri/gomma_rubber_black.png"),
	}
	voci["palette"] = {"flipper_metal": _voce_palette("palette/flipper_metal.png")}
	voci["sensori"] = {"sensore_metal": {"tipo": "sensori", "larghezza_pezzo_mm": 82.29,
		"immagini": {
			"riposo": _im([119, 527], 5.1158, 23.26, 103.01, "sensori/sensore_metal_riposo.png", [0.5, 0.5]),
			"premuto": _im([63, 166], 5.1158, 12.31, 32.45, "sensori/sensore_metal_premuto.png", [0.5, 0.5]),
		}}}
	var im_molla := {}
	for posa_m in [["0", 114, 307, 0.0, 240.0], ["25", 106, 256, 0.25, 250.156], ["50", 108, 205, 0.5, 259.846],
			["75", 110, 154, 0.75, 269.923], ["100", 110, 103, 1.0, 280.0]]:
		var k := str(posa_m[0])
		var d := _im([int(posa_m[1]), int(posa_m[2])], 5.1158, float(int(posa_m[1])) / 5.1158, float(int(posa_m[2])) / 5.1158,
			"molla/molla_plastic_%s.png" % k, [0.5, 1.0])
		d["tirata"] = float(posa_m[3])
		d["valore"] = float(posa_m[4])
		im_molla[k] = d
	voci["molla"] = {"molla_plastic": {"tipo": "molla", "altezza_riposo_mm": 60.0, "larghezza_riposo_mm": 22.28,
		"immagini": im_molla}}
	voci["bumper"] = {"bumper_metal_red": {"tipo": "bumper", "raggio_pezzo_mm": 45.0,
		"immagini": {
			"riposo": _im([704, 704], 5.1158, 137.61, 137.61, "bumper/bumper_metal_red_spento.png", [0.5, 0.5]),
			"acceso": _im([704, 704], 5.1158, 137.61, 137.61, "bumper/bumper_metal_red_acceso.png", [0.5, 0.5]),
		},
		"sorgente": {"base": "Plastic", "anello": "Metal", "gonna": "Metal Red"}}}
	voci["inserti"] = {
		"inserto_ff4d33": _voce_inserto("inserto_ff4d33", "inserto"),
		"lampadina_ff4d33": _voce_inserto("lampadina_ff4d33", "lampadina"),
		"inserto_4dccff": _voce_inserto("inserto_4dccff", "inserto"),
		"lampadina_4dccff": _voce_inserto("lampadina_4dccff", "lampadina"),
	}
	return voci

static func _voci_prova_b() -> Dictionary:
	return {
		"rampa": {
			"plastica_b": _voce_rampa("rampe/plastica_b.png", 60.0),
			"fili_b": _voce_rampa("rampe/fili_b.png", 46.0),
		},
		"muri": {
			"muro_metal": _voce_muro("muri/muro_metal.png"),
			"gomma_rubber_black": _voce_muro("muri/gomma_rubber_black.png"),
		},
		"palette": {"flipper_b": _voce_palette("palette/flipper_b.png")},
	}

# ================================================================ scrittura su disco
static func _scrivi_json(percorso: String, d: Dictionary) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "  "))
		f.close()

static func _png(percorso: String, im: Image) -> void:
	if im != null:
		im.save_png(percorso)

# ================================================================ PNG disegnate (forme e tinte semplici, nostre)
static func _img(w: int, h: int) -> Image:
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	return im

## Striscia piena con sfumatura verticale e lieve onda periodica in x (giuntura continua).
static func _png_striscia(w: int, h: int, alto: Color, basso: Color) -> Image:
	var im := _img(w, h)
	for y in h:
		var t := float(y) / float(maxi(h - 1, 1))
		var c := alto.lerp(basso, t)
		for x in w:
			var f := 1.0 + 0.06 * sin(TAU * float(x) / float(w))
			im.set_pixel(x, y, Color(clampf(c.r * f, 0.0, 1.0), clampf(c.g * f, 0.0, 1.0), clampf(c.b * f, 0.0, 1.0), 1.0))
	return im

## Bumper: anello pieno con buco tondo trasparente al centro; angoli trasparenti.
static func _png_bumper(w: int, h: int, r_buco: float, r_esterno: float, col: Color, col_luce: Color) -> Image:
	var im := _img(w, h)
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	for y in h:
		var dy := float(y) + 0.5 - cy
		if absf(dy) > r_esterno:
			continue
		var xo := sqrt(maxf(r_esterno * r_esterno - dy * dy, 0.0))
		var x0 := maxi(int(ceil(cx - xo - 0.5)), 0)
		var x1 := mini(int(floor(cx + xo - 0.5)), w - 1)
		var xi := -1.0
		if absf(dy) < r_buco:
			xi = sqrt(maxf(r_buco * r_buco - dy * dy, 0.0))
		for x in range(x0, x1 + 1):
			var dx := float(x) + 0.5 - cx
			if absf(dx) <= xi:
				continue
			var d := sqrt(dx * dx + dy * dy)
			var t := clampf((d - r_buco) / maxf(r_esterno - r_buco, 1.0), 0.0, 1.0)
			im.set_pixel(x, y, col.lerp(col_luce, t * 0.35))
	return im

## Ellisse piena (palette) con sfumatura verticale; angoli trasparenti.
static func _png_ellisse(w: int, h: int, chiaro: Color, scuro: Color) -> Image:
	var im := _img(w, h)
	var rx := float(w) * 0.48
	var ry := float(h) * 0.46
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	for y in h:
		var dy := (float(y) + 0.5 - cy) / ry
		if absf(dy) > 1.0:
			continue
		var half := rx * sqrt(maxf(1.0 - dy * dy, 0.0))
		var x0 := maxi(int(ceil(cx - half - 0.5)), 0)
		var x1 := mini(int(floor(cx + half - 0.5)), w - 1)
		var c := chiaro.lerp(scuro, clampf((float(y) + 0.5) / float(h), 0.0, 1.0))
		for x in range(x0, x1 + 1):
			im.set_pixel(x, y, c)
	return im

## Barra verticale piena centrata (sensore), con bordo tondo chiaro.
static func _png_barra(w: int, h: int, frazione: float, col: Color) -> Image:
	var im := _img(w, h)
	var mezza := float(w) * 0.5 * frazione
	var cx := float(w) * 0.5
	for y in h:
		for x in w:
			if absf(float(x) + 0.5 - cx) <= mezza:
				var t := float(y) / float(maxi(h - 1, 1))
				im.set_pixel(x, y, col.lerp(col.darkened(0.25), t))
	return im

## Molla: corpo verticale con spire (bande chiare/scure).
static func _png_molla(w: int, h: int, col: Color) -> Image:
	var im := _img(w, h)
	var cx := float(w) * 0.5
	var mezza := float(w) * 0.32
	for y in h:
		var t := float(y) / float(maxi(h - 1, 1))
		var banda := 0.82 + 0.18 * sin(t * TAU * 6.0)
		for x in w:
			if absf(float(x) + 0.5 - cx) <= mezza:
				im.set_pixel(x, y, Color(clampf(col.r * banda, 0.0, 1.0), clampf(col.g * banda, 0.0, 1.0), clampf(col.b * banda, 0.0, 1.0), 1.0))
	return im

## Luce: disco pieno colorato con centro più chiaro; angoli trasparenti.
static func _png_inserto(w: int, h: int, col: Color) -> Image:
	var im := _img(w, h)
	var r := float(mini(w, h)) * 0.44
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	for y in h:
		var dy := float(y) + 0.5 - cy
		if absf(dy) > r:
			continue
		var xo := sqrt(maxf(r * r - dy * dy, 0.0))
		var x0 := maxi(int(ceil(cx - xo - 0.5)), 0)
		var x1 := mini(int(floor(cx + xo - 0.5)), w - 1)
		for x in range(x0, x1 + 1):
			var dx := float(x) + 0.5 - cx
			var d := sqrt(dx * dx + dy * dy) / r
			im.set_pixel(x, y, col.lerp(Color.WHITE, clampf(1.0 - d, 0.0, 1.0) * 0.35))
	return im
