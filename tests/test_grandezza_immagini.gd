# SPDX-License-Identifier: GPL-3.0-or-later
## Prova del modulo «grandezza delle immagini» (grandezza_immagini.gd).
extends Node

const Grandezza := preload("res://addons/themelooh_pinball_studio/editor/grandezza_immagini.gd")
const BASE := "user://prova_grandezza"
const SINISTRA := Color(200.0 / 255.0, 100.0 / 255.0, 50.0 / 255.0, 0.0)
const DESTRA := Color(10.0 / 255.0, 20.0 / 255.0, 30.0 / 255.0, 1.0)
const TINTA := Color(90.0 / 255.0, 80.0 / 255.0, 70.0 / 255.0, 1.0)

var ok := 0
var falliti := 0


func _ready() -> void:
	_svuota(BASE)
	DirAccess.make_dir_recursive_absolute(BASE)
	_prova_meta()
	_prova_dimensioni()
	_prova_intatte()
	_prova_intera()
	_prova_preferenze()
	_prova_rovinata()
	_prova_altezza()
	_svuota(BASE)
	print("GRANDEZZA %d ok, %d falliti" % [ok, falliti])
	get_tree().quit(1 if falliti else 0)


func _prova_meta() -> void:
	var cartella := _cartella("meta")
	var im := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	im.fill(DESTRA)
	im.fill_rect(Rect2i(0, 0, 512, 1024), SINISTRA)
	_salva(cartella.path_join("atlas_10.png"), im)
	var r := Grandezza.riduci(cartella, "meta")
	_prova("meta: ok e una immagine ridotta", bool(r.get("ok", false)) and int(r.get("immagini", 0)) == 1, str(r))
	var dopo := _carica(cartella.path_join("atlas_10.png"))
	_prova("meta: 1024x1024 -> 512x512", _misura(dopo) == "512x512", _misura(dopo))
	var sx := Color(1, 0, 0, 0)
	var dx := Color(0, 1, 0, 0)
	if dopo != null and dopo.get_width() == 512 and dopo.get_height() == 512:
		sx = dopo.get_pixel(10, 10)
		dx = dopo.get_pixel(400, 10)
	_prova("meta: sinistra conserva colore con alfa 0", sx.r8 == 200 and sx.a8 == 0, "rgba %d,%d,%d,%d" % [sx.r8, sx.g8, sx.b8, sx.a8])
	_prova("meta: destra conserva colore con alfa 255", dx.r8 == 10 and dx.a8 == 255, "rgba %d,%d,%d,%d" % [dx.r8, dx.g8, dx.b8, dx.a8])
	_prova("meta: riga del riepilogo", Grandezza.riga(r) == " · immagini ridotte: 1 (4 -> 1 MB)", "riga «%s»" % Grandezza.riga(r))


func _prova_dimensioni() -> void:
	var cartella := _cartella("dimensioni")
	var percorso := cartella.path_join("fondo.png")
	for caso in [["due_terzi", 648, 1440], ["tre_quarti", 729, 1620]]:
		var profilo: String = caso[0]
		_salva(percorso, _immagine(972, 2160, TINTA))
		var r := Grandezza.riduci(cartella, profilo)
		var dopo := _carica(percorso)
		var atteso := "%dx%d" % [int(caso[1]), int(caso[2])]
		_prova("fondo.png con %s -> %s" % [profilo, atteso], bool(r.get("ok", false)) and _misura(dopo) == atteso, "%s %s" % [str(r), _misura(dopo)])


func _prova_intatte() -> void:
	var cartella := _cartella("intatte")
	var nomi := {"atlas.png": Vector2i(8, 8), "palla.png": Vector2i(512, 512), "plastica_piu.png": Vector2i(972, 2160)}
	var prima := {}
	for nome in nomi:
		var percorso := cartella.path_join(nome)
		_salva(percorso, _immagine(nomi[nome].x, nomi[nome].y, TINTA))
		prima[nome] = FileAccess.get_file_as_bytes(percorso)
	var r := Grandezza.riduci(cartella, "meta")
	_prova("intatte: nessuna ridotta", bool(r.get("ok", false)) and int(r.get("immagini", 0)) == 0, str(r))
	for nome in nomi:
		var dopo := FileAccess.get_file_as_bytes(cartella.path_join(nome))
		_prova("intatte: %s identica byte per byte" % nome, dopo == prima[nome], "byte diversi")


func _prova_intera() -> void:
	var cartella := _cartella("intera")
	var percorso := cartella.path_join("atlas_3.png")
	_salva(percorso, _immagine(512, 512, TINTA))
	var prima := FileAccess.get_file_as_bytes(percorso)
	var r := Grandezza.riduci(cartella, "intera")
	_prova("intera: nessun byte cambiato", bool(r.get("ok", false)) and int(r.get("immagini", 0)) == 0 and FileAccess.get_file_as_bytes(percorso) == prima, str(r))
	var altra := _cartella("originale")
	var png := altra.path_join("fondo.png")
	var webp := altra.path_join("altro.webp")
	_salva(png, _immagine(600, 800, TINTA))
	var f := FileAccess.open(webp, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0x52, 0x49, 0x46, 0x46, 1, 2, 3, 250, 0, 99]))
	f.close()
	var md5_png_prima := FileAccess.get_md5(png)
	var md5_webp_prima := FileAccess.get_md5(webp)
	var ro := Grandezza.riduci(altra, "intera")
	_prova("originale: ok e nessuna immagine toccata", bool(ro.get("ok", false)) and int(ro.get("immagini", 0)) == 0, str(ro))
	_prova("originale: fondo.png identico (md5)", FileAccess.get_md5(png) == md5_png_prima, "%s -> %s" % [md5_png_prima, FileAccess.get_md5(png)])
	_prova("originale: altro.webp identico (md5)", FileAccess.get_md5(webp) == md5_webp_prima, "%s -> %s" % [md5_webp_prima, FileAccess.get_md5(webp)])


func _prova_preferenze() -> void:
	var cartella := _cartella("preferenze")
	var file := cartella.path_join(Grandezza.FILE)
	_prova("leggi: file assente -> intera", Grandezza.leggi(cartella) == "intera", Grandezza.leggi(cartella))
	_scrivi_testo(file, "questo non e' json {{{")
	_prova("leggi: file rotto -> intera", Grandezza.leggi(cartella) == "intera", Grandezza.leggi(cartella))
	var rotto_prima := FileAccess.get_file_as_bytes(file)
	_prova("scrivi: file rotto -> false", Grandezza.scrivi(cartella, "meta") == false, "ha risposto vero")
	_prova("scrivi: file rotto non toccato", FileAccess.get_file_as_bytes(file) == rotto_prima, "byte cambiati")
	_scrivi_testo(file, JSON.stringify({"grandezza_immagini": "gigante"}, "  ", false))
	_prova("leggi: chiave sconosciuta -> intera", Grandezza.leggi(cartella) == "intera", Grandezza.leggi(cartella))
	_scrivi_testo(file, JSON.stringify({"titolo": "Tavolo di prova"}, "  ", false))
	var scritto := Grandezza.scrivi(cartella, "tre_quarti")
	var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	var conserva := letto is Dictionary and str(letto.get("titolo", "")) == "Tavolo di prova" and str(letto.get("grandezza_immagini", "")) == "tre_quarti"
	_prova("scrivi: conserva titolo", scritto and conserva, "contenuto %s" % FileAccess.get_file_as_string(file))
	_prova("leggi: legge il profilo scritto", Grandezza.leggi(cartella) == "tre_quarti", Grandezza.leggi(cartella))
	_prova("scrivi: profilo sconosciuto -> false", Grandezza.scrivi(cartella, "gigante") == false, "ha risposto vero")
	_prova("scrivi: cartella vuota -> false", Grandezza.scrivi("", "meta") == false, "ha risposto vero")


func _prova_rovinata() -> void:
	var cartella := _cartella("rovinata")
	_scrivi_testo(cartella.path_join("atlas_11.png"), "questo non e' un png")
	var r := Grandezza.riduci(cartella, "meta")
	_prova("immagine rovinata: ok false", r.get("ok", true) == false and str(r.get("errore", "")).contains("atlas_11.png"), str(r))


func _prova_altezza() -> void:
	var cartella := _cartella("altezza")
	_salva(cartella.path_join("fondo.png"), _immagine(972, 2160, TINTA))
	_prova("altezza_cottura: PNG 972x2160 -> 2160", Grandezza.altezza_cottura(cartella) == 2160, str(Grandezza.altezza_cottura(cartella)))
	var vuota := _cartella("altezza_vuota")
	_prova("altezza_cottura: cartella senza fondo.png -> 0", Grandezza.altezza_cottura(vuota) == 0, str(Grandezza.altezza_cottura(vuota)))
	var testo := _cartella("altezza_testo")
	_scrivi_testo(testo.path_join("fondo.png"), "questo non e' un png, solo testo qualunque")
	_prova("altezza_cottura: testo chiamato fondo.png -> 0", Grandezza.altezza_cottura(testo) == 0, str(Grandezza.altezza_cottura(testo)))
	_prova("etichetta meta 2160", Grandezza.etichetta("meta", 2160) == "Metà · alta 1080 punti", Grandezza.etichetta("meta", 2160))
	_prova("etichetta due_terzi 2160", Grandezza.etichetta("due_terzi", 2160).contains("1440"), Grandezza.etichetta("due_terzi", 2160))
	_prova("etichetta tre_quarti 2160", Grandezza.etichetta("tre_quarti", 2160).contains("1620"), Grandezza.etichetta("tre_quarti", 2160))
	_prova("etichetta intera 2160", Grandezza.etichetta("intera", 2160) == "Originale · alta 2160 punti · immagini intatte", Grandezza.etichetta("intera", 2160))
	_prova("etichetta intera 0", Grandezza.etichetta("intera", 0) == "Originale · immagini intatte", Grandezza.etichetta("intera", 0))
	_prova("etichetta meta 0", Grandezza.etichetta("meta", 0) == "Metà", Grandezza.etichetta("meta", 0))


func _prova(nome: String, vero: bool, dettaglio: String = "") -> void:
	if vero:
		ok += 1
		print("OK       %s" % nome)
	else:
		falliti += 1
		print("FALLITO  %s  %s" % [nome, dettaglio])


func _svuota(percorso: String) -> void:
	if not DirAccess.dir_exists_absolute(percorso):
		return
	for f in DirAccess.get_files_at(percorso):
		DirAccess.remove_absolute(percorso.path_join(f))
	for sub in DirAccess.get_directories_at(percorso):
		var p := percorso.path_join(sub)
		_svuota(p)
		DirAccess.remove_absolute(p)


func _cartella(nome: String) -> String:
	var p := BASE.path_join(nome)
	DirAccess.make_dir_recursive_absolute(p)
	return p


func _immagine(larghezza: int, altezza: int, colore: Color) -> Image:
	var im := Image.create(larghezza, altezza, false, Image.FORMAT_RGBA8)
	im.fill(colore)
	return im


func _salva(percorso: String, im: Image) -> void:
	var err := im.save_png(percorso)
	if err != OK:
		push_error("salvataggio di prova fallito: %s" % percorso)


func _carica(percorso: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(percorso))


func _misura(im: Image) -> String:
	if im == null:
		return "immagine nulla"
	return "%dx%d" % [im.get_width(), im.get_height()]


func _scrivi_testo(percorso: String, testo: String) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	f.store_string(testo)
	f.close()
