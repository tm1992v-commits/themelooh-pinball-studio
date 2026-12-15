# SPDX-License-Identifier: GPL-3.0-or-later
## R12A (09/12/2026): gli STILI (bozze) DEL TABELLONE come DATI, non come codice per ogni stile.
##
## Un tavolo sceglie uno stile con `desc["tabellone"]["stile"] = nome` e può cambiare solo alcuni valori con
## `desc["tabellone"]["modifiche"]` (un dizionario «percorso → valore»: es. `{"colori.punti": Color(...),
## "pezzi.punti.corpo": 60}`). I due livelli si sommano qui (`per_tavolo`) e `interfaccia/hud.gd` disegna il
## tabellone leggendo i dati: nessun tavolo senza `stile` passa di qui, quindi il suo tabellone resta quello di
## sempre (qualunque cosa faccia questo file).
##
## Ogni stile è un dizionario con:
##   colori  fondo, punti, testo, messaggi, cornice
##   font    punti, testo, messaggi: "sans", "serif" oppure il nome di un font importato nel tavolo
##   pezzi   per ognuno (punti, pallina, record, missioni, obiettivo, messaggi, sotto): pos, dim, corpo (px su 720×150)
##   cornice spessore e interno (px, 0 = nessuna)
##   effetto nessuno | punti | segmenti | alone — come si vedono le CIFRE del punteggio
##
## LEGGEREZZA (regola R12A): gli effetti «punti», «segmenti» e «alone» si disegnano UNA volta in un'immagine
## (`immagine_punti`) quando cambia il testo del punteggio e mai a ogni fotogramma. I dischetti dei punti sono
## timbri già pronti (immagini piccole in cache) messi con `Image.blend_rect`, quindi il costo di una
## rigenerazione è di poche centinaia di chiamate, non un ciclo sui pixel.
class_name TabelloneStili
extends RefCounted

const EFFETTI := ["nessuno", "punti", "segmenti", "alone"]

## Pezzi del tabellone che lo stile può vestire (nome interno, nome per l'editor).
const PEZZI_DESCRITTI := [
	["punti", "Punti (le cifre)"],
	["pallina", "Pallina (riga «PALLINA 2 / 3 · BONUS»)"],
	["record", "Record"],
	["missioni", "Missioni (riga dei nomi)"],
	["obiettivo", "Che cosa fare adesso"],
	["messaggi", "Messaggi (titolo grande)"],
	["sotto", "Messaggi (riga sotto)"],
]

## Valori di partenza di OGNI stile: uno stile vero ne cambia solo una parte (vedi `STILI`).
const BASE := {
	"nome": "",
	"testo": "",
	"effetto": "nessuno",
	"colori": {
		"fondo": Color(0.0, 0.0, 0.0),
		"punti": Color(0.93, 0.95, 1.0),
		"testo": Color(0.9, 0.91, 0.95),
		"messaggi": Color(1.0, 0.95, 0.8),
		"cornice": Color(0.0, 0.0, 0.0, 0.0),
	},
	"font": {"punti": "sans", "testo": "sans", "messaggi": "serif"},
	"cornice": {"spessore": 0, "interno": 0},
	"pezzi": {
		"punti": {"pos": Vector2(0, 4), "dim": Vector2(720, 62), "corpo": 54},
		"pallina": {"pos": Vector2(0, 62), "dim": Vector2(720, 26), "corpo": 20},
		"record": {"pos": Vector2(0, 62), "dim": Vector2(720, 26), "corpo": 20},
		"missioni": {"pos": Vector2(0, 88), "dim": Vector2(720, 24), "corpo": 16},
		"obiettivo": {"pos": Vector2(0, 110), "dim": Vector2(720, 24), "corpo": 17},
		"messaggi": {"pos": Vector2(0, 60), "dim": Vector2(720, 50), "corpo": 40},
		"sotto": {"pos": Vector2(0, 106), "dim": Vector2(720, 30), "corpo": 22},
	},
}

## Le otto bozze. Colori, forme e caratteri sono NOSTRI: nessun tabellone di un altro flipper è stato copiato.
const STILI := {
	"classico": {
		"nome": "Classico pulito",
		"testo": "colori freddi, cifre dritte del font, nessun effetto",
		"colori": {"fondo": Color(0.03, 0.04, 0.07), "punti": Color(0.93, 0.95, 1.0), "testo": Color(0.85, 0.88, 0.93),
			"messaggi": Color(1.0, 0.94, 0.78)},
	},
	"matrice": {
		"nome": "Matrice a punti (arancione)",
		"testo": "cifre fatte di dischetti arancioni su fondo bruno, cornice calda",
		"effetto": "punti",
		"colori": {"fondo": Color(0.07, 0.04, 0.01), "punti": Color(1.0, 0.55, 0.12), "testo": Color(0.95, 0.72, 0.4),
			"messaggi": Color(1.0, 0.8, 0.3), "cornice": Color(0.45, 0.24, 0.06)},
		"cornice": {"spessore": 3},
		"pezzi": {"punti": {"pos": Vector2(20, 2), "dim": Vector2(680, 66), "corpo": 58}},
	},
	"segmenti": {
		"nome": "Cifre a segmenti",
		"testo": "numeri a barre come i vecchi tabelloni, azzurro ghiaccio su fondo notte",
		"effetto": "segmenti",
		"colori": {"fondo": Color(0.02, 0.05, 0.07), "punti": Color(0.4, 0.9, 1.0), "testo": Color(0.75, 0.88, 0.95),
			"messaggi": Color(0.95, 0.99, 1.0), "cornice": Color(0.12, 0.34, 0.45)},
		"cornice": {"spessore": 2},
		"pezzi": {"punti": {"pos": Vector2(10, 4), "dim": Vector2(700, 60), "corpo": 54}},
	},
	"neon": {
		"nome": "Neon",
		"testo": "alone di luce intorno ai dischetti, fucsia e verde acido, doppia cornice",
		"effetto": "alone",
		"colori": {"fondo": Color(0.03, 0.01, 0.06), "punti": Color(1.0, 0.25, 0.75), "testo": Color(0.75, 1.0, 0.35),
			"messaggi": Color(0.75, 1.0, 0.35), "cornice": Color(0.6, 0.15, 0.9)},
		"cornice": {"spessore": 2, "interno": 1},
		"pezzi": {"punti": {"pos": Vector2(16, 2), "dim": Vector2(688, 64), "corpo": 56}},
	},
	"retro": {
		"nome": "Retrò",
		"testo": "fondo crema e verde bottiglia, cifre con le grazie, doppia cornice",
		"colori": {"fondo": Color(0.91, 0.87, 0.74), "punti": Color(0.12, 0.3, 0.18), "testo": Color(0.16, 0.32, 0.22),
			"messaggi": Color(0.48, 0.09, 0.06), "cornice": Color(0.2, 0.33, 0.22)},
		"font": {"punti": "serif"},
		"cornice": {"spessore": 6, "interno": 2},
		"pezzi": {
			"punti": {"pos": Vector2(24, 8), "dim": Vector2(672, 56), "corpo": 48},
			"pallina": {"pos": Vector2(24, 64), "dim": Vector2(672, 24), "corpo": 18},
			"record": {"pos": Vector2(24, 64), "dim": Vector2(672, 24), "corpo": 18},
			"missioni": {"pos": Vector2(24, 90), "dim": Vector2(672, 22), "corpo": 15},
			"obiettivo": {"pos": Vector2(24, 112), "dim": Vector2(672, 22), "corpo": 16},
			"messaggi": {"pos": Vector2(24, 62), "dim": Vector2(672, 46), "corpo": 36},
			"sotto": {"pos": Vector2(24, 108), "dim": Vector2(672, 28), "corpo": 20},
		},
	},
	"minimale": {
		"nome": "Minimale",
		"testo": "poche cifre piccole, bianco e grigio, nessuna cornice",
		"colori": {"fondo": Color(0.02, 0.02, 0.02), "punti": Color(0.98, 0.98, 0.98), "testo": Color(0.72, 0.72, 0.72),
			"messaggi": Color(0.98, 0.98, 0.98)},
		"pezzi": {
			"punti": {"pos": Vector2(24, 16), "dim": Vector2(672, 44), "corpo": 40},
			"pallina": {"pos": Vector2(24, 62), "dim": Vector2(672, 22), "corpo": 17},
			"record": {"pos": Vector2(24, 62), "dim": Vector2(672, 22), "corpo": 17},
			"missioni": {"pos": Vector2(24, 88), "dim": Vector2(672, 22), "corpo": 14},
			"obiettivo": {"pos": Vector2(24, 110), "dim": Vector2(672, 22), "corpo": 15},
			"messaggi": {"pos": Vector2(24, 64), "dim": Vector2(672, 42), "corpo": 34},
			"sotto": {"pos": Vector2(24, 108), "dim": Vector2(672, 26), "corpo": 19},
		},
	},
	"cornice": {
		"nome": "Scuro con cornice",
		"testo": "fondo scuro, doppia cornice dorata grande, cifre con le grazie",
		"colori": {"fondo": Color(0.09, 0.07, 0.03), "punti": Color(1.0, 0.86, 0.47), "testo": Color(0.93, 0.89, 0.8),
			"messaggi": Color(1.0, 0.92, 0.65), "cornice": Color(0.86, 0.67, 0.28)},
		"font": {"punti": "serif"},
		"cornice": {"spessore": 8, "interno": 2},
		"pezzi": {
			"punti": {"pos": Vector2(18, 8), "dim": Vector2(684, 58), "corpo": 50},
			"pallina": {"pos": Vector2(24, 66), "dim": Vector2(672, 24), "corpo": 18},
			"record": {"pos": Vector2(24, 66), "dim": Vector2(672, 24), "corpo": 18},
			"missioni": {"pos": Vector2(24, 92), "dim": Vector2(672, 22), "corpo": 15},
			"obiettivo": {"pos": Vector2(24, 112), "dim": Vector2(672, 22), "corpo": 16},
			"messaggi": {"pos": Vector2(24, 60), "dim": Vector2(672, 48), "corpo": 38},
			"sotto": {"pos": Vector2(24, 108), "dim": Vector2(672, 28), "corpo": 20},
		},
	},
	"chiaro": {
		"nome": "Chiaro",
		"testo": "fondo carta, cifre a segmenti blu notte, cornice sottile",
		"effetto": "segmenti",
		"colori": {"fondo": Color(0.94, 0.95, 0.97), "punti": Color(0.08, 0.12, 0.26), "testo": Color(0.18, 0.22, 0.32),
			"messaggi": Color(0.5, 0.1, 0.24), "cornice": Color(0.25, 0.3, 0.45)},
		"cornice": {"spessore": 2},
		"pezzi": {"punti": {"pos": Vector2(10, 4), "dim": Vector2(700, 60), "corpo": 54}},
	},
}

# ================================================================ leggere la scelta del tavolo
static func nomi() -> Array:
	return STILI.keys()

static func esiste(nome: String) -> bool:
	return STILI.has(nome)

static func nome_esteso(nome: String) -> String:
	if not STILI.has(nome):
		return "Il tabellone di oggi"
	return str((STILI[nome] as Dictionary).get("nome", nome))

static func testo_stile(nome: String) -> String:
	if not STILI.has(nome):
		return ""
	return str((STILI[nome] as Dictionary).get("testo", ""))

## Lo stile completo (con i valori di partenza riempiti) come lo disegna il gioco. {} se il nome non esiste.
static func originale(nome: String) -> Dictionary:
	if not STILI.has(nome):
		return {}
	return _mescola(BASE, STILI[nome])

## Nome dello stile scelto dal tavolo ("" = tabellone di sempre).
static func stile_di(desc: Dictionary) -> String:
	var tb = desc.get("tabellone", {})
	return str(tb.get("stile", "")) if tb is Dictionary else ""

## Solo i valori cambiati dall'utente sopra lo stile.
static func modifiche_di(desc: Dictionary) -> Dictionary:
	var tb = desc.get("tabellone", {})
	if not tb is Dictionary:
		return {}
	var m = tb.get("modifiche", {})
	return m if m is Dictionary else {}

## Lo stile da disegnare per questo tavolo: {} = il tabellone di sempre (nessuno stile scelto o nome sconosciuto).
static func per_tavolo(desc: Dictionary) -> Dictionary:
	var nome := stile_di(desc)
	if nome == "" or not STILI.has(nome):
		return {}
	return applica(originale(nome), modifiche_di(desc))

## Lo stile con le modifiche dell'utente sopra (le voci non valide si saltano: un tavolo vecchio non rompe il gioco).
static func applica(stile: Dictionary, modifiche: Dictionary) -> Dictionary:
	var out := stile.duplicate(true)
	for campo in modifiche:
		_applica_uno(out, str(campo), modifiche[campo])
	return out

static func _applica_uno(stile: Dictionary, campo: String, valore) -> void:
	var p := campo.split(".")
	if p.is_empty():
		return
	match p[0]:
		"colori":
			if p.size() == 2 and stile["colori"].has(p[1]) and valore is Color:
				stile["colori"][p[1]] = valore
		"font":
			if p.size() == 2 and stile["font"].has(p[1]) and str(valore) != "":
				stile["font"][p[1]] = str(valore)
		"effetto":
			if str(valore) in EFFETTI:
				stile["effetto"] = str(valore)
		"cornice":
			if p.size() == 2 and stile["cornice"].has(p[1]):
				stile["cornice"][p[1]] = int(valore)
		"pezzi":
			if p.size() == 3 and stile["pezzi"].has(p[1]):
				var pz: Dictionary = stile["pezzi"][p[1]]
				match p[2]:
					"x":
						pz["pos"] = Vector2(float(valore), Vector2(pz["pos"]).y)
					"y":
						pz["pos"] = Vector2(Vector2(pz["pos"]).x, float(valore))
					"corpo":
						pz["corpo"] = int(valore)

## Controlla una modifica prima di scriverla nel tavolo: dice se è una voce vera e ne limita il valore.
static func controlla_modifica(campo: String, valore) -> Dictionary:
	var p := campo.split(".")
	if p.is_empty():
		return _no("Modifica del tabellone sconosciuta")
	match p[0]:
		"colori":
			if p.size() != 2 or not BASE["colori"].has(p[1]):
				return _no("Colore del tabellone sconosciuto: " + campo)
			if not valore is Color:
				return _no("Per «%s» serve un colore" % campo)
			return _si(valore, "Colore «%s» del tabellone cambiato" % p[1])
		"font":
			if p.size() != 2 or not BASE["font"].has(p[1]):
				return _no("Font del tabellone sconosciuto: " + campo)
			if str(valore) == "":
				return _no("Scegli un font (o torna allo stile originale)")
			return _si(str(valore), "Font «%s» del tabellone cambiato" % p[1])
		"effetto":
			if not str(valore) in EFFETTI:
				return _no("Effetto del tabellone sconosciuto: " + str(valore))
			return _si(str(valore), "Effetto delle cifre: " + str(valore))
		"cornice":
			if p.size() != 2 or not BASE["cornice"].has(p[1]):
				return _no("Voce della cornice sconosciuta: " + campo)
			return _si(clampi(int(valore), 0, 20), "Cornice: %d px" % clampi(int(valore), 0, 20))
		"pezzi":
			if p.size() != 3 or not BASE["pezzi"].has(p[1]) or not str(p[2]) in ["x", "y", "corpo"]:
				return _no("Posizione del tabellone sconosciuta: " + campo)
			match str(p[2]):
				"x":
					return _si(clampi(int(valore), -80, 760), "Posizione orizzontale di «%s»: %d" % [p[1], clampi(int(valore), -80, 760)])
				"y":
					return _si(clampi(int(valore), -40, 200), "Posizione verticale di «%s»: %d" % [p[1], clampi(int(valore), -40, 200)])
				"corpo":
					return _si(clampi(int(valore), 10, 110), "Grandezza di «%s»: %d" % [p[1], clampi(int(valore), 10, 110)])
	return _no("Modifica del tabellone sconosciuta: " + campo)

static func _si(valore, messaggio: String) -> Dictionary:
	return {"ok": true, "valore": valore, "messaggio": messaggio}

static func _no(messaggio: String) -> Dictionary:
	return {"ok": false, "messaggio": messaggio}

static func _mescola(base: Dictionary, sopra: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k in sopra:
		if out.get(k) is Dictionary and sopra[k] is Dictionary:
			out[k] = _mescola(out[k], sopra[k])
		else:
			out[k] = sopra[k]
	return out

# ================================================================ font (gli stessi due del progetto + quelli del tavolo)
## Carica un font dello stile: "sans", "serif" oppure il nome di un font importato nel tavolo (desc["font_file"]).
static func fonte(desc: Dictionary, valore: String, predefinito: String) -> Font:
	var v := valore if valore != "" else predefinito
	match v:
		"sans":
			return load("res://addons/themelooh_pinball_studio/interfaccia/font/NotoSansDisplay-Bold.ttf")
		"serif":
			return load("res://addons/themelooh_pinball_studio/interfaccia/font/NotoSerifDisplay-Bold.ttf")
	var lib = desc.get("font_file", {})
	if lib is Dictionary and lib.has(v):
		var f := FontFile.new()
		# R14B: nel file binario del gioco i font arrivano già in byte (PackedByteArray); nel testo sono in base64
		var dati = lib[v]
		f.data = dati if dati is PackedByteArray else Marshalls.base64_to_raw(str(dati))
		return f
	return fonte(desc, "", predefinito) if v != "" else null

# ================================================================ sfondo del tabellone (anteprima dell'editor)
## La stessa sfumatura del gioco (colore di sfondo dello stile, pieno in alto e trasparente in basso).
static func sfondo(stile: Dictionary) -> Texture2D:
	var c: Color = stile["colori"]["fondo"] if stile.has("colori") else Color(0, 0, 0)
	var gt := GradientTexture2D.new()
	gt.width = 720
	gt.height = 150
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var gr := Gradient.new()
	gr.set_color(0, Color(c.r, c.g, c.b, 0.78))
	gr.set_color(1, Color(c.r, c.g, c.b, 0.0))
	gt.gradient = gr
	return gt

# ================================================================ effetti delle cifre (UNA immagine, mai a ogni fotogramma)
## I dischetti della matrice: 5 colonne × 7 righe per ogni cifra (colori e forma nostri).
const MATRICE := {
	"0": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
	"2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
	"3": ["11111", "00010", "00100", "00010", "00001", "10001", "01110"],
	"4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
	"5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
	"6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
	"7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
	"8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
	"9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
}

## I sette segmenti di ogni cifra: a alto, b alto-destra, c basso-destra, d basso, e basso-sinistra, f alto-sinistra, g mezzo.
const SEGMENTI := {
	"0": [true, true, true, true, true, true, false],
	"1": [false, true, true, false, false, false, false],
	"2": [true, true, false, true, true, false, true],
	"3": [true, true, true, true, false, false, true],
	"4": [false, true, true, false, false, true, true],
	"5": [true, false, true, true, false, true, true],
	"6": [true, false, true, true, true, true, true],
	"7": [true, true, true, false, false, false, false],
	"8": [true, true, true, true, true, true, true],
	"9": [true, true, true, true, false, true, true],
}

## Timbri dei dischetti (uno per raggio/colore/alone): immagini piccole riusate, mai ricalcolate a ogni fotogramma.
static var _timbri := {}

## Quanto è grande il disegno delle cifre (larghezza, altezza) per uno stile con effetto e una grandezza data.
## La usano il disegno (`immagine_punti`) e l'impaginazione (`TabelloneImpagina`), così le cifre sanno quanto spazio
## prendono davvero e possono stringersi quando lo spazio libero è poco.
static func misura_punti(testo: String, stile: Dictionary, corpo: float) -> Vector2:
	if stile.is_empty() or testo == "" or str(stile.get("effetto", "nessuno")) == "nessuno":
		return Vector2.ZERO
	var n := maxi(1, testo.length())
	if str(stile["effetto"]) == "segmenti":
		var alto := maxf(2.0, corpo)
		var largo_cifra := alto * 0.56
		var passo := largo_cifra + alto * 0.22
		return Vector2(maxf(passo * float(n) - (passo - largo_cifra), 1.0), alto)
	var cella := maxf(2.0, corpo / 7.0)
	var passo_p := cella * 6.0
	return Vector2(maxf(passo_p * float(n - 1) + cella * 5.0, 1.0), cella * 7.0)

## L'immagine del punteggio per lo stile: null se lo stile non ha effetto (le cifre restano quelle del font).
## `corpo_voluto` (−1 = quello dello stile) serve a stringere le cifre quando lo spazio libero è poco.
static func immagine_punti(testo: String, stile: Dictionary, corpo_voluto := -1.0) -> ImageTexture:
	if stile.is_empty():
		return null
	var eff := str(stile.get("effetto", "nessuno"))
	if eff == "nessuno":
		return null
	var pz: Dictionary = stile["pezzi"]["punti"]
	var dim: Vector2 = pz["dim"]
	var w := maxi(8, int(dim.x))
	var h := maxi(8, int(dim.y))
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col: Color = stile["colori"]["punti"]
	var corpo := maxf(6.0, float(pz["corpo"])) if corpo_voluto <= 0.0 else maxf(6.0, corpo_voluto)
	if eff == "segmenti":
		_disegna_segmenti(img, testo, corpo, col)
	else:
		_disegna_punti(img, testo, corpo, col, eff == "alone")
	return ImageTexture.create_from_image(img)

static func _disegna_punti(img: Image, testo: String, corpo: float, col: Color, alone: bool) -> void:
	var cella := maxf(2.0, corpo / 7.0)
	var raggio := maxf(0.8, cella * 0.34)
	var passo := cella * 6.0
	var n := testo.length()
	var larga := passo * float(maxi(1, n) - 1) + cella * 5.0
	var x0 := (float(img.get_width()) - larga) * 0.5
	var y0 := (float(img.get_height()) - cella * 7.0) * 0.5
	var timbro := _timbro_punto(raggio, col, alone)
	for i in n:
		var c := testo[i]
		var righe: Array = MATRICE.get(c, [])
		var gx := x0 + passo * float(i)
		if righe.is_empty():
			match c:
				".", ",":
					_timbra(img, timbro, Vector2(gx + cella * 2.5, y0 + cella * 6.5))
				"-":
					for k in 5:
						_timbra(img, timbro, Vector2(gx + cella * (float(k) + 0.5), y0 + cella * 3.5))
				":":
					_timbra(img, timbro, Vector2(gx + cella * 2.5, y0 + cella * 2.0))
					_timbra(img, timbro, Vector2(gx + cella * 2.5, y0 + cella * 5.0))
			continue
		for r in righe.size():
			var fila: String = righe[r]
			for k in fila.length():
				if fila[k] == "1":
					_timbra(img, timbro, Vector2(gx + cella * (float(k) + 0.5), y0 + cella * (float(r) + 0.5)))

static func _timbra(img: Image, timbro: Image, centro: Vector2) -> void:
	var lato := timbro.get_width()
	var x := int(round(centro.x - float(lato) * 0.5))
	var y := int(round(centro.y - float(lato) * 0.5))
	if x >= img.get_width() or y >= img.get_height() or x + lato <= 0 or y + lato <= 0:
		return
	img.blend_rect(timbro, Rect2i(0, 0, lato, lato), Vector2i(x, y))

## Un dischetto (con o senza alone di luce) come immagine già pronta, riusata per tutte le cifre.
static func _timbro_punto(raggio: float, col: Color, alone: bool) -> Image:
	var chiave := "%.2f|%s|%s" % [raggio, col.to_html(), str(alone)]
	if _timbri.has(chiave):
		return _timbri[chiave]
	if _timbri.size() > 48:
		_timbri.clear()
	var fuori := raggio * (4.0 if alone else 0.0)
	var lato := int(ceil((raggio + fuori) * 2.0)) + 2
	var st := Image.create(lato, lato, false, Image.FORMAT_RGBA8)
	st.fill(Color(0, 0, 0, 0))
	var c := float(lato) * 0.5
	for y in lato:
		for x in lato:
			var d := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length()
			var a := clampf(raggio - d + 0.5, 0.0, 1.0)
			if alone and d > raggio - 0.5:
				var t := clampf(1.0 - (d - raggio) / maxf(0.5, fuori), 0.0, 1.0)
				a = maxf(a, 0.34 * t * t)
			if a > 0.0:
				st.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	_timbri[chiave] = st
	return st

static func _disegna_segmenti(img: Image, testo: String, corpo: float, col: Color) -> void:
	var h := corpo
	var w := h * 0.56
	var t := maxf(2.0, h * 0.13)
	var passo := w + h * 0.22
	var n := testo.length()
	var larga := passo * float(maxi(1, n)) - (passo - w)
	var x0 := (float(img.get_width()) - larga) * 0.5
	var y0 := (float(img.get_height()) - h) * 0.5
	for i in n:
		var c := testo[i]
		var x := x0 + passo * float(i)
		if SEGMENTI.has(c):
			var seg: Array = SEGMENTI[c]
			for k in 7:
				if bool(seg[k]):
					_riempi(img, _rett_segmento(k, x, y0, w, h, t), col)
		elif c == "." or c == ",":
			_riempi(img, Rect2i(int(x + w * 0.4), int(y0 + h - t), int(maxf(2.0, t)), int(maxf(2.0, t))), col)

static func _rett_segmento(k: int, x: float, y: float, w: float, h: float, t: float) -> Rect2i:
	var mx := t * 0.6
	match k:
		0:
			return Rect2i(int(x + mx), int(y), int(maxf(1.0, w - mx * 2.0)), int(t))
		1:
			return Rect2i(int(x + w - t), int(y + mx), int(t), int(maxf(1.0, h * 0.5 - mx)))
		2:
			return Rect2i(int(x + w - t), int(y + h * 0.5 + t * 0.1), int(t), int(maxf(1.0, h * 0.5 - mx)))
		3:
			return Rect2i(int(x + mx), int(y + h - t), int(maxf(1.0, w - mx * 2.0)), int(t))
		4:
			return Rect2i(int(x), int(y + h * 0.5 + t * 0.1), int(t), int(maxf(1.0, h * 0.5 - mx)))
		5:
			return Rect2i(int(x), int(y + mx), int(t), int(maxf(1.0, h * 0.5 - mx)))
		_:
			return Rect2i(int(x + mx), int(y + h * 0.5 - t * 0.5), int(maxf(1.0, w - mx * 2.0)), int(t))

static func _riempi(img: Image, r: Rect2i, col: Color) -> void:
	var x := clampi(r.position.x, 0, img.get_width())
	var y := clampi(r.position.y, 0, img.get_height())
	var x2 := clampi(r.position.x + r.size.x, 0, img.get_width())
	var y2 := clampi(r.position.y + r.size.y, 0, img.get_height())
	if x2 > x and y2 > y:
		img.fill_rect(Rect2i(x, y, x2 - x, y2 - y), col)

# ================================================================ anteprima nell'editor (disegno, non gioco)
## Anteprima del tabellone con punti di esempio: si ridisegna solo quando lo stile cambia (mai a ogni fotogramma).
## R13A: le scritte passano dalla stessa impaginazione del gioco (`TabelloneImpagina`), così l'anteprima mostra
## davvero quello che si vedrà in partita (righe in fila, mai sovrapposte).
class Anteprima extends Control:
	## px di contorno attorno alle lettere (lo stesso che usa il gioco per i pezzi dello stile)
	const CONTORNO := 4

	var stile := {}
	var modo := "partita"
	var _fondo: Texture2D = null
	var _effetto: Texture2D = null
	var _desc := {}

	func imposta(s: Dictionary, desc := {}, m := "partita") -> void:
		stile = s
		modo = m
		_desc = desc
		_fondo = TabelloneStili.sfondo(stile) if not stile.is_empty() else null
		_effetto = null
		if not stile.is_empty():
			# le cifre si disegnano con la grandezza che l'impaginazione ha dato loro (possono essere più piccole)
			var posto := TabelloneImpagina.sistema(Anteprima.righe(stile, modo, desc), Anteprima.limiti(stile))
			var corpo_p := -1.0
			if posto.has("punti"):
				corpo_p = float(posto["punti"]["corpo"])
			_effetto = TabelloneStili.immagine_punti("1.234.560", stile, corpo_p)
		queue_redraw()

	func _draw() -> void:
		if stile.is_empty() or size.x <= 0.0 or size.y <= 0.0:
			return
		# il tabellone intero (720×150) entra nel riquadro: si riduce del fattore che ci sta tutto
		var k := minf(size.x / 720.0, size.y / 150.0)
		TabelloneStili.disegna(self, stile, _fondo, _effetto, Vector2(720.0 * k, 150.0 * k), modo, _desc)

	## Lo spazio libero della fascia (px su 720×150): i bordi e la zona dei due pulsanti rotondi a destra.
	static func limiti(s: Dictionary) -> Dictionary:
		var sp := float(s.get("cornice", {}).get("spessore", 0))
		var bordo := maxf(TabelloneImpagina.MARGINE, sp + 2.0)
		return {"sx": TabelloneImpagina.MARGINE, "dx": 720.0 - MenuComune.riserva_pulsanti() - 2.0,
			"alto": bordo, "basso": 150.0 - bordo}

	## Le scritte dell'anteprima: testo, font, posto voluto e grandezza, presi dallo stile come li prende il gioco.
	static func righe(stile: Dictionary, modo: String, desc: Dictionary) -> Array:
		var pz: Dictionary = stile["pezzi"]
		var cor: Dictionary = stile["colori"]
		var out: Array = []
		# le cifre del punteggio si vedono sempre, anche con un messaggio aperto
		out.append(_riga("punti", "1.234.560", stile, desc, "punti", "sans", cor["punti"], true))
		if modo == "messaggio":
			out.append(_riga("messaggi", "MISSIONE IN CORSO", stile, desc, "messaggi", "serif", cor["messaggi"]))
			out.append(_riga("sotto", "colpisci i 3 bumper", stile, desc, "messaggi", "sans",
				Color(cor["messaggi"]).lightened(0.2)))
			return out
		out.append(_riga("pallina", "PALLINA 2 / 3      BONUS x2", stile, desc, "testo", "sans", cor["testo"]))
		# il record sta nella stessa riga della pallina: si disegna solo se lo stile gli dà una riga sua
		if not Vector2(pz["record"]["pos"]).is_equal_approx(Vector2(pz["pallina"]["pos"])):
			out.append(_riga("record", "RECORD  98.760", stile, desc, "testo", "sans", cor["testo"]))
		out.append(_riga("missioni", "● 3 BANCHI    ○ JACKPOT    ○ MISSIONE", stile, desc, "testo", "sans", cor["testo"]))
		out.append(_riga("obiettivo", "Tira nella buca accesa", stile, desc, "testo", "sans",
			Color(cor["testo"]).lightened(0.15)))
		return out

	static func _riga(chiave: String, testo: String, stile: Dictionary, desc: Dictionary, chiave_font: String,
			predefinito: String, colore: Color, come_effetto := false) -> Dictionary:
		var p: Dictionary = stile["pezzi"][chiave]
		var f: Font = TabelloneStili.fonte(desc, str(stile["font"].get(chiave_font, "")), predefinito)
		if f == null:
			f = ThemeDB.fallback_font
		var corpo := maxi(6, int(p.get("corpo", 20)))
		var pos := Vector2(p["pos"])
		var dim := Vector2(p["dim"])
		var effetto := come_effetto and TabelloneStili.misura_punti(testo, stile, float(corpo)) != Vector2.ZERO
		var misura: Callable
		if effetto:
			misura = func(c: int) -> Dictionary:
				var d := TabelloneStili.misura_punti(testo, stile, float(c))
				return {"largo": d.x, "sopra": d.y * 0.5, "sotto": d.y * 0.5}
		else:
			misura = func(c: int) -> Dictionary:
				return TabelloneImpagina.misura_testo(f, testo, c, CONTORNO)
		# dove comincia l'inchiostro con le misure dello stile: centrato nella scatola che lo stile gli dà
		var m: Dictionary = misura.call(corpo)
		var scatola := maxf(dim.y, f.get_height(corpo))
		var y := pos.y + (scatola - f.get_height(corpo)) * 0.5 + f.get_ascent(corpo) - float(m["sopra"])
		return {
			"chiave": chiave, "testo": testo, "font": f, "colore": colore, "effetto": effetto,
			"corpo": corpo, "corpo_min": maxi(TabelloneImpagina.CORPO_MINIMO, int(corpo * 0.6)),
			"centro_x": pos.x + dim.x * 0.5, "y": y, "riducibile": not effetto, "misura": misura,
		}

## Disegna un tabellone intero in un riquadro largo 720 (scala: `schermo.x / 720`).
## R13A: le scritte si mettono in fila con la STESSA regola del gioco (`TabelloneImpagina`), così l'anteprima
## dell'editor mostra quello che si vedrà davvero in partita (niente righe sovrapposte).
static func disegna(ci: CanvasItem, stile: Dictionary, fondo: Texture2D, effetto: Texture2D, schermo: Vector2,
		modo: String, desc: Dictionary) -> void:
	if stile.is_empty() or schermo.x <= 0.0:
		return
	var k := schermo.x / 720.0
	if fondo != null:
		ci.draw_texture_rect(fondo, Rect2(Vector2.ZERO, Vector2(720, 150) * k), false)
	var cor: Dictionary = stile["colori"]
	var sp := float(stile["cornice"]["spessore"])
	if sp > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, Vector2(720, 150) * k), cor["cornice"], false, sp * k)
		var dentro := float(stile["cornice"]["interno"])
		if dentro > 0.0:
			ci.draw_rect(Rect2(Vector2.ONE * sp * k, (Vector2(720, 150) - Vector2.ONE * sp * 2.0) * k),
				Color(cor["cornice"].r, cor["cornice"].g, cor["cornice"].b, 0.6), false, dentro * k)
	var pz: Dictionary = stile["pezzi"]
	# le righe dell'anteprima: testo, font, posto voluto e grandezza presi dallo stile, come li prende il gioco
	var righe := Anteprima.righe(stile, modo, desc)
	var posto := TabelloneImpagina.sistema(righe, Anteprima.limiti(stile))
	for r in righe:
		var e: Dictionary = posto.get(str(r["chiave"]), {})
		if e.is_empty():
			continue
		var f: Font = r["font"]
		if f == null:
			continue
		if bool(r.get("effetto", false)):
			if effetto != null:
				var dim := Vector2(pz["punti"]["dim"])
				var pos_img := Vector2(float(e["centro_x"]), float(e["inchiostro"].get_center().y)) - dim * 0.5
				ci.draw_texture_rect(effetto, Rect2(pos_img * k, dim * k), false)
			else:
				_scrivi_inchiostro(ci, f, str(r["testo"]), int(e["corpo"]), e, cor["punti"], k)
			continue
		_scrivi_inchiostro(ci, f, str(r["testo"]), int(e["corpo"]), e, r["colore"], k)

## Una scritta dell'anteprima: si disegna sulla linea di base che l'impaginazione le ha dato.
static func _scrivi_inchiostro(ci: CanvasItem, f: Font, testo: String, corpo: int, e: Dictionary, col: Color,
		k: float) -> void:
	var ink := TabelloneImpagina.inchiostro(f, testo, corpo)
	var c := float(Anteprima.CONTORNO)
	var base := Vector2(float(e["centro_x"]) - float(e["largo"]) * 0.5,
		float(e["inchiostro"].position.y) + maxf(0.0, -ink.position.y) + c)
	ci.draw_string(f, base * k, testo, HORIZONTAL_ALIGNMENT_CENTER, float(e["largo"]) * k, corpo * k, col)
