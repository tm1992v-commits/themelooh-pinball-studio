# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## IMPORTA IL TABELLONE (Pinball Editor 2D v0.34, 28/11/2026).
## Il tabellone in alto (punti, pallina, messaggi) può avere come sfondo un'immagine propria:
##  - un file immagine (png, jpg, webp);
##  - lo schienale di un tavolo di Visual Pinball X (file .directb2s: XML con l'immagine dello schienale in base64).
## Se il tavolo non ha un'immagine sua, il gioco usa il tabellone predefinito dell'editor (nessun cambio).
## Formato nel tavolo: desc["tabellone"]["immagine"] = nome in desc["immagini"]; ["taglio"] = 0..1 quale fascia
## dell'immagine si vede (0 = in alto, 0,5 = in mezzo, 1 = in basso), perché il tabellone è una striscia larga.
## Nessun codice di B2S o VPX: si legge solo il file (formato XML pubblico).
class_name ImportaTabellone

const LATO := 2048                       # limite del Raspberry: 2048 px per lato
## R8D (05/12, decisione del proprietario): lo sfondo del tabellone che arriva da un tavolo VPX sta a 1024 px di lato
## lungo. L'obiettivo finale è il Raspberry 4: nel tabellone si vedono i numeri, un'immagine più grande non si nota e
## pesa (viaggia in base64 dentro il file del tavolo). Gli altri tabelloni (immagine scelta a mano, schienale
## .directb2s) restano a LATO: qui cambia solo quello importato da VPX.
const LATO_VPX := 1024

## Immagine dello schienale da un file .directb2s (null se non c'è).
static func da_directb2s(file: String) -> Image:
	var x := XMLParser.new()
	if x.open(file) != OK:
		return null
	while x.read() == OK:
		if x.get_node_type() == XMLParser.NODE_ELEMENT and x.get_node_name() == "BackglassImage" and x.has_attribute("Value"):
			var b64 := x.get_named_attribute_value("Value").strip_escapes().replace(" ", "")
			var dati := Marshalls.base64_to_raw(b64)
			if dati.is_empty():
				return null
			var img := Image.new()
			for carica in [img.load_png_from_buffer, img.load_jpg_from_buffer, img.load_webp_from_buffer, img.load_bmp_from_buffer]:
				if carica.call(dati) == OK and not img.is_empty():
					return img
			return null
	return null

## Immagine del tabellone da un file (.directb2s o immagine). null se non si legge.
static func leggi(file: String) -> Image:
	if not FileAccess.file_exists(file):
		return null
	if file.get_extension().to_lower() == "directb2s":
		return da_directb2s(file)
	return Image.load_from_file(file)

## Mette l'immagine come sfondo del tabellone del tavolo. Restituisce il risultato per l'editor.
## R8A (03/12): `nome` = chiave in desc["immagini"] (lo sfondo preso da un tavolo VPX usa «tabellone_vpx», così non
## cancella un tabellone scelto a mano) e `velo` = quanto scuro il velo sotto le scritte (0..0,9; -1 = quello di sempre).
## R8D (05/12): `lato` = lato lungo massimo dell'immagine (default LATO; lo sfondo preso da un tavolo VPX passa LATO_VPX).
static func metti(desc: Dictionary, img: Image, origine: String, nome := "tabellone_img", velo := -1.0, lato := LATO) -> Dictionary:
	if img == null or img.is_empty():
		return {"ok": false, "messaggio": "Nel file non c'è un'immagine del tabellone leggibile"}
	var m := maxi(img.get_width(), img.get_height())
	if m > lato:
		var k := float(lato) / float(m)
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if not desc.get("immagini") is Dictionary:
		desc["immagini"] = {}
	desc["immagini"][nome] = Marshalls.raw_to_base64(img.save_png_to_buffer())
	if not desc.get("tabellone") is Dictionary:
		desc["tabellone"] = {}
	desc["tabellone"]["immagine"] = nome
	if not desc["tabellone"].has("taglio"):
		desc["tabellone"]["taglio"] = 0.5
	if velo >= 0.0:
		desc["tabellone"]["velo"] = clampf(velo, 0.0, 0.9)
	return {"ok": true, "nome": nome, "messaggio": "Tabellone importato da %s (%d×%d): si vede la fascia in mezzo (si cambia nel pannello TABELLONE)." % [origine, img.get_width(), img.get_height()]}

## Toglie l'immagine: torna il tabellone predefinito dell'editor.
## R8A: si toglie la chiave che il tabellone usa davvero (può essere «tabellone_img» o «tabellone_vpx»), più quella
## vecchia: nessuna immagine orfana lasciata dentro il file del tavolo.
static func togli(desc: Dictionary) -> void:
	if desc.get("tabellone") is Dictionary:
		var usata := str(desc["tabellone"].get("immagine", ""))
		desc["tabellone"].erase("immagine")
		desc["tabellone"].erase("taglio")
		desc["tabellone"].erase("velo")
		if usata != "" and usata != "tabellone_img" and desc.get("immagini") is Dictionary:
			desc["immagini"].erase(usata)
	if desc.get("immagini") is Dictionary:
		desc["immagini"].erase("tabellone_img")

## Cerca lo schienale (.directb2s) di un tavolo VPX vicino alle sue cartelle: stesso nome del tavolo (senza «_pack» o
## «_2d»), nella cartella stessa o in quella sopra. Mai un file di un altro tavolo: il nome deve corrispondere.
static func cerca(cartelle: Array) -> String:
	var nomi: Array = []
	var dove: Array = []
	for c0 in cartelle:
		var c := str(c0).trim_suffix("/")
		if c == "" or not DirAccess.dir_exists_absolute(c):
			continue
		var n := _semplice(c.get_file())
		for coda in ["pack", "2d", "lavoro"]:
			n = n.trim_suffix(coda)
		if n != "":
			nomi.append(n)
		for d in [c, c.get_base_dir()]:
			if not d in dove:
				dove.append(d)
	for d in dove:
		for f in DirAccess.get_files_at(d):
			if f.get_extension().to_lower() != "directb2s":
				continue
			var b := _semplice(f.get_basename())
			for n in nomi:
				if b == n or (n.length() >= 3 and b.begins_with(n)) or (b.length() >= 3 and n.begins_with(b)):
					return d.path_join(f)
	return ""

static func _semplice(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out
