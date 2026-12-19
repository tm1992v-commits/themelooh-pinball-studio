# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## (decisione 3 del README). Disegna il tavolo dagli STESSI numeri della fisica, per ora a forme semplici: le
## Legge solo posizioni ed eventi: non tocca mai la fisica né le regole (architettura a tre livelli, doc. 03 §3.5).
##
##   _statico  piano, muri, fionde, bumper, buche, Palco: disegnato UNA volta
##   _inserti  luci del piano: un Polygon2D per luce, si cambia solo il colore, un terzo per aggiornamento, 12 al secondo
##   _dinamico bersagli, pezzi mobili, palette, molla, palline sul piano: ogni fotogramma
##   _rampe    rampe (plastica bassa e fili alti) semitrasparenti: disegnate una volta, SOPRA le palline del piano
##   _sopra    palline sulle rampe e spinner: ogni fotogramma
##   _lampi    bagliori additivi degli eventi
class_name Vista2D
extends Node

const VISUALI := ["fissa"]
const NOMI_VISUALI := {"fissa": "Tavolo intero"}
const ALTEZZA_HUD := 150.0             # px (schermo 720 di larghezza) in alto per il tabellone
const MARGINE := 8.0                   # mm di bordo intorno al tavolo
const RAMPA_SOLIDA := 32.0             # mm: sotto questa quota la rampa è un tratto solido (plastica), sopra filo
## facce di spinner e bersagli) sono IMMAGINI PRONTE in <cartella_grafica>/pronte/, fatte una volta con
## `godot --path . -- --prerendi` (stesso disegno di questo file). Il gioco le mostra e basta: 1 disegno per pezzo.
const PX_STRATI := 2.0                 # pixel per mm degli strati grandi (come la tavola)
const PX_PEZZI := 6.0                  # pixel per mm dei pezzi piccoli
const PEZZI_PRONTI := ["spinner_rosso", "spinner_azzurro", "bersaglio", "bersaglio_giu", "paletta",
	"paletta_mini", "fionda_sx", "fionda_dx"]
## G7 (18/12/2026): il disegno tradotto da VUPIICS Play2D.cpp per i tavoli cotti giocati con lo script vero.
const Play2DDati := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_dati.gd")
const Play2DFonteTPS := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte_tps.gd")
const Play2DVista := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_vista.gd")

const C_FONDO := Color(0.05, 0.05, 0.07)
const C_LEGNO := Color(0.45, 0.3, 0.17)
const C_METALLO := Color(0.72, 0.74, 0.78)
const C_GOMMA := Color(0.1, 0.1, 0.1)
const C_CREMA := Color(0.93, 0.86, 0.7)

var visuale := "fissa"
# colori e cartella grafica del tavolo (desc["colori"], desc["cartella_grafica"])
var C_ROSSO := Color(0.86, 0.0, 0.1)
var C_AZZURRO := Color(0.12, 0.6, 0.92)
var C_PIANO := Color(0.19, 0.18, 0.2)
var C_PIANO_2 := Color(0.23, 0.22, 0.24)
var C_PALCO := Color(0.42, 0.18, 0.2)
var CARTELLA := "res://addons/themelooh_pinball_studio/grafica/"
var PRONTE := "res://addons/themelooh_pinball_studio/grafica/pronte/"
var regia: RegiaLuci2D
var desc: Dictionary
var tavolo: TavoloFisico
var regole: RegoleBase

var _mondo: Node2D
var _cam: Camera2D
var _statico: Node2D
var _inserti: Node2D
var _luci_alte: Node2D
var _dinamico: Node2D
var _rampe: Node2D
var _giochi_sotto: Node2D             # v0.18.1: giocattoli (immagini che si muovono) sotto e sopra i pezzi
var _giochi_sopra: Node2D
var _giochi: Array = []               # [Sprite2D, decorazione, tempo che resta della reazione]
var _vivi: Array = []                  # F1a: pezzi dello script disegnati dallo stato vivo
var _fla_vivi: Array = []               # F1b: flasher vivi (script vero) — vedi _crea_flasher_vivi
var _fla_img := {}                      # F1b: cache nome immagine del pack -> Texture2D (null se manca)
var _fla_nodo: Node2D = null            # F1b: contenitore dei Polygon2D dei flasher vivi
var _dmd_vista = null                    # D1c7: texture del DMD (ImageTexture + frame_id), una sola
var _script_parti := {}                # nome minuscolo -> voce di desc["pezzi_script"]
var _sopra: Node2D
var _lampi_n: Node2D
var _font: Font
var _ins := {}                         # id inserto -> [Polygon2D, colore base] (v0.34: [Sprite2D, colore, true] se cotta)
var _cotta := false                    # v0.34: tavolo con grafica cotta da VPX (vista piatta dall'alto)
var _tex_pallina: Texture2D            # v0.34: immagine della pallina (desc["pallina_img"])
var _cappelli := {}                    # id bumper -> Polygon2D del cappello (si accende con la regia)
var _flash := {}                       # id pezzo colpito -> secondi di lampo rimasti (bumper, fionde, bersagli)
var guida: GuidaTiro2D
var _scritta_anim: Sprite2D
var _ambiente_k := 1.0
var elementi := {}                     # <cartella_grafica>/elementi.json: immagini del tavolo per id (in mm)
var _immagini := {}                    # id -> Sprite2D
var _posti_prigione: Array = []        # posti disegnati nell'immagine del castello (mm)
var _t := 0.0
var _scossa := Vector2.ZERO
var _spinner_ang := {}
var _trigger_f := {}                  # id rollover -> 1 = alzato, 0 = abbassato (come la cottura: Trigger.CurrentAnimOffset / limite)
var _forme_palette := {}
var _lampi: Array = []                 # [posizione, colore, raggio, tempo rimasto, durata]
var _sfumata: Texture2D
var _colore_rampa := {}                # id rampa -> colore
var _mobili_x := {}                    # id bersaglio mobile -> x del fotogramma prima (per sapere dove va)
var _mobili_verso := {}
var _pronte := {}                      # nome -> Texture2D dei pezzi pronti
var _accesi: Node2D                    # palette e fionde: mai scurite dalla luce d'ambiente
var _cotte := {}                       # id fionda -> [immagine cotta all'avvio, riquadro in mm] (v0.5)
var conquista: Conquista2D             # v0.31: grafica della conquista (null se il tavolo non la usa)
## G7 (18/12/2026): quando il tavolo è cotto e gioca con lo script vero, il disegno del tavolo è quello di Play2D
## (Play2DVista + Play2DFonteTPS); gli strati vecchi del tavolo NON si creano. Fuori da questo caso tutto come prima.
var _play2d = null                     # Play2DVista (null = disegno di sempre)
var _play2d_dati = null                # Play2DDati della cottura
var _play2d_dati_cartella := ""
var _fonte_play2d = null               # Play2DFonteTPS
var _play2d_strato: CanvasLayer = null

func prepara(d: Dictionary, t: TavoloFisico, r: RegoleBase) -> void:
	desc = d
	tavolo = t
	regole = r
	_cotta = bool(desc.get("grafica_cotta", false))
	_tex_pallina = PittorePezzi.texture(desc, str(desc.get("pallina_img", ""))) if desc.has("pallina_img") else null
	var cc: Dictionary = desc.get("colori", {})
	C_ROSSO = cc.get("primario", C_ROSSO)
	C_AZZURRO = cc.get("secondario", C_AZZURRO)
	C_PIANO = cc.get("piano", C_PIANO)
	C_PIANO_2 = cc.get("piano_2", C_PIANO_2)
	C_PALCO = cc.get("livello", C_PALCO)
	CARTELLA = str(desc.get("cartella_grafica", CARTELLA))
	PRONTE = CARTELLA + "pronte/"
	_font = load("res://addons/themelooh_pinball_studio/interfaccia/font/NotoSansDisplay-Bold.ttf")
	RenderingServer.set_default_clear_color(C_FONDO)
	var colori: Dictionary = desc.get("colori", {}).get("rampe", {}) if desc.get("colori", {}) is Dictionary else {}
	for ra in desc["rampe"]:
		_colore_rampa[ra["id"]] = ra.get("colore", colori.get(ra["id"], C_AZZURRO))
	_mondo = Node2D.new()
	add_child(_mondo)
	# G7: tavolo cotto + motore VPX + script vero + cottura con play2d.json -> si disegna con Play2DVista
	if _play2d_acceso():
		_prepara_play2d()
		return
	_carica_elementi()
	if not Parametri.argomenti.has("prerendi"):
		for nome in PEZZI_PRONTI:
			if ResourceLoader.exists(PRONTE + nome + ".png"):
				_pronte[nome] = load(PRONTE + nome + ".png")
	_crea_fondo()
	_statico = _strato("statico", _disegna_statico)
	_giochi_sotto = Node2D.new()
	_mondo.add_child(_giochi_sotto)
	_crea_immagini()
	_crea_pezzi_script()
	# v0.31: conquista (vernice e territori sotto i pezzi; torrette, cannoni, proiettili sopra)
	if Conquista2D.serve(desc):
		conquista = Conquista2D.new()
		conquista.prepara_sotto(self, _mondo)
	var buche_n := _nodo(_disegna_buche)
	_crea_scritte()
	_inserti = Node2D.new()
	_mondo.add_child(_inserti)
	_crea_inserti()
	_crea_cappelli()
	var cfg_luci: Script = load(desc["luci"])
	regia = RegiaLuci2D.new()
	_mondo.add_child(regia)
	guida = GuidaTiro2D.new()
	_mondo.add_child(guida)
	# strato che la luce d'ambiente NON scurisce (Notte in città, spettacoli): restano sempre accese
	_accesi = _nodo(_disegna_accesi)
	_dinamico = _nodo(_disegna_dinamico)
	if conquista:
		conquista.prepara_sopra(_mondo)
	_rampe = _strato("rampe", _disegna_rampe)
	_giochi_sopra = Node2D.new()
	_mondo.add_child(_giochi_sopra)
	_crea_giocattoli()
	_crea_palline_vpx()
	_sopra = _nodo(_disegna_sopra)
	_lampi_n = _nodo(_disegna_lampi)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lampi_n.material = add
	# 01/12: luci grandi ALTE (cartelli luminosi sospesi sopra il tavolo, es. «start mission»): sopra tutto
	_luci_alte = Node2D.new()
	_mondo.add_child(_luci_alte)
	for g in desc.get("luci_grandi", []):
		if bool(g.get("alta", false)) and _ins.has(str(g["id"])):
			var sa: Node = _ins[str(g["id"])][0]
			sa.reparent(_luci_alte, false)
	_cam = Camera2D.new()
	_mondo.add_child(_cam)
	_cam.make_current()
	var gt := GradientTexture2D.new()
	gt.width = 64
	gt.height = 64
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	_sfumata = gt
	regia.prepara(self, cfg_luci)
	guida.prepara(self, cfg_luci)
	tavolo.evento.connect(_evento)
	regole.effetto.connect(_effetto)
	_aggiorna_camera()
	if Parametri.argomenti.has("prerendi"):
		_prerendi.call_deferred()
	else:
		# v0.5 (24/11): il disegno 3D dei pezzi è ricco (migliaia di forme). Le parti FISSE si «cuociono» in immagini
		# all'avvio (bake, regola della grafica prerenderizzata): dopo costano come una sola immagine per strato.
		_cuoci.call_deferred([_statico, buche_n, _rampe], [_disegna_statico, _disegna_buche, _disegna_rampe])

# ================================================================ G7 (18/12/2026): disegno Play2D nel gioco
## Vero se il tavolo si disegna col disegno tradotto da VUPIICS Play2D.cpp: grafica cotta + una cottura Play2D
## leggibile (play2d.json + Play2DDati.pronto) + un tavolo che dia le palline. Non serve più il TavoloVPX né lo script
## vero (E3, 19/12/2026): vale per ogni motore/script del tavolo cotto. Negli altri casi (tavoli non cotti, cotture
## senza play2d) falso: disegno di sempre.
func _play2d_acceso() -> bool:
	if not bool(desc.get("grafica_cotta", false)):
		return false
	if tavolo == null:
		return false                        # senza tavolo non ci sono le palline (e la regia non ha da chi leggerle)
	var cartella := _cartella_play2d()
	if cartella == "":
		return false
	if _play2d_dati != null and _play2d_dati_cartella == cartella:
		return true
	var p_json := cartella.path_join("play2d.json")
	if not FileAccess.file_exists(p_json):
		return false
	var js = JSON.parse_string(FileAccess.get_file_as_string(p_json))
	if not (js is Dictionary):
		return false
	var d = Play2DDati.carica(cartella)
	if d == null or not d.pronto:
		return false
	_play2d_dati = d
	_play2d_dati_cartella = cartella
	return true


## E3: la cartella della cottura Play2D del tavolo. Col TavoloVPX è quella di _cartella_cottura() (se ha play2d.json);
## con qualunque altro motore (TavoloFisico) o tavolo senza metodo si risolve la chiave vpx_cottura del tavolo con
## PercorsiVPX (argomento --vpx_cottura=, percorso assoluto o relativo alla cartella del .tavolo). "" se non c'è.
func _cartella_play2d() -> String:
	var cart_tav := ""
	if tavolo != null and tavolo.get("cartella_tavolo") != null:
		cart_tav = str(tavolo.get("cartella_tavolo"))
	if tavolo != null and tavolo.has_method("_cartella_cottura"):
		var c := str(tavolo._cartella_cottura())
		if c != "" and FileAccess.file_exists(c.path_join("play2d.json")):
			return c
	if desc is Dictionary:
		var c2 := PercorsiVPX.percorso_vpx(desc, "vpx_cottura", cart_tav)
		if c2 != "" and FileAccess.file_exists(c2.path_join("play2d.json")):
			return c2
	return ""


## Il Play2DVista in uso (null se si disegna col disegno vecchio): per le prove e la diagnosi.
func play2d_vista():
	return _play2d


## G8 (19/12/2026): la fonte dello stato vivo di Play2D (Play2DFonteTPS, null col disegno vecchio): per la prova
## --foto_tavolo (play2d_foto_tavolo.gd) e le prove.
func play2d_fonte():
	return _fonte_play2d


## G7: prepara il disegno del tavolo con Play2DVista. Regia e guida restano (la regia tiene le LuciVPX che ricevono lo
## stato dallo script, L1, e che Play2DFonteTPS legge; la regia NON disegna: le luci le disegna Play2D). Gli strati
## vecchi del tavolo (statico, inserti, dinamico, rampe, sopra, giocattoli, pezzi vivi, flasher vivi, palline) NON si
## creano. HUD, menu e regole non cambiano.
func _prepara_play2d() -> void:
	var cfg_luci: Script = load(desc["luci"])
	regia = RegiaLuci2D.new()
	_mondo.add_child(regia)
	guida = GuidaTiro2D.new()
	_mondo.add_child(guida)
	regia.prepara(self, cfg_luci)
	guida.prepara(self, cfg_luci)
	regia.visible = false                # G7: le luci (inserti e aloni) le disegna Play2D, non la regia
	var motore := tavolo.descrizione_motore() if tavolo != null and tavolo.has_method("descrizione_motore") else "tavolo"
	print("Play2D acceso: grafica cotta + cottura %s | motore %s" % [_play2d_dati_cartella, motore])
	_cam = Camera2D.new()
	_mondo.add_child(_cam)
	_cam.make_current()
	# la fonte vera legge lo stato vivo del tavolo/script e usa la LuciVPX della regia (con la sua mappa nome -> id)
	_fonte_play2d = Play2DFonteTPS.new(tavolo, _play2d_dati)
	if regia.luci_vpx != null:
		var mappa := {}
		var id_di: Dictionary = regia._id_vpx
		var di_script: Dictionary = regia._vpx_di_script
		for nome_vpx in di_script:
			var ins := str(di_script[nome_vpx])
			if id_di.has(ins):
				mappa[str(nome_vpx).to_lower()] = int((id_di[ins] as Array)[0])
		_fonte_play2d.usa_luci_vpx(regia.luci_vpx, mappa)
	# Play2DVista in uno strato a sé (sotto il tabellone, fuori dalla camera in mm del tavolo)
	_play2d_strato = CanvasLayer.new()
	_play2d_strato.layer = -1
	add_child(_play2d_strato)
	_play2d = Play2DVista.new(_play2d_dati, _fonte_play2d)
	_play2d.adatta_da_sola = false
	_play2d.ridisegna_ogni_fotogramma = true
	var cart := PercorsiVPX.percorso_vpx(desc, "vpx_immagini", str(tavolo.cartella_tavolo) if tavolo != null else "")
	if cart == "" and tavolo.has_method("_pack_dello_script"):
		var pk := str(tavolo._pack_dello_script())
		if pk != "" and DirAccess.dir_exists_absolute(pk.path_join("images")):
			cart = pk.path_join("images")
	_play2d.cartella_immagini = cart
	_play2d_strato.add_child(_play2d)
	tavolo.evento.connect(_evento)
	regole.effetto.connect(_effetto)
	_aggiorna_camera()
	_adatta_play2d()
	_play2d.queue_redraw()


## G7/Q1 (18/12/2026): posizione sullo schermo come Play2D Render 4048-4061 (adatta_a di Play2DVista, bande comprese)
## su TUTTA la finestra: la fascia per backglass e punteggio è già dentro la cottura (schermo.fascia/backglass/
## punteggio in play2d.json). Niente più zona sotto il tabellone di TPS (in play2d il tabellone non si disegna).
func _adatta_play2d() -> void:
	if _play2d == null:
		return
	var schermo := Vector2(720.0, 1600.0)
	if is_inside_tree():
		schermo = get_viewport().get_visible_rect().size
	_play2d.adatta_a(Vector2(maxf(1.0, schermo.x), maxf(1.0, schermo.y)))
	_play2d.position = _play2d.position + _scossa * _play2d.scale

## 0.37 (02/12, PERF-006): cronometro dei lavori a ogni fotogramma, acceso solo dalla misura (--misura): ms totali per nome.
static var cronometro := false
static var tempi := {}
static func conta(nome: String, t0: int) -> void:
	tempi[nome] = float(tempi.get(nome, 0.0)) + (Time.get_ticks_usec() - t0) / 1000.0

func _nodo(f: Callable) -> Node2D:
	var n := Node2D.new()
	var nome := "disegno " + f.get_method().trim_prefix("_disegna_")
	n.draw.connect(func():
		var t0 := Time.get_ticks_usec() if cronometro else 0
		f.call(n)
		if cronometro:
			conta(nome, t0))
	_mondo.add_child(n)
	return n

## Strato fisso: le 2 metà dell'immagine pronta (limite del Pi: 2048 px per lato); senza immagini, disegnato dal codice.
func _strato(nome: String, f: Callable) -> Node2D:
	if Parametri.argomenti.has("prerendi") or not ResourceLoader.exists(PRONTE + nome + "_alto.png"):
		return _nodo(f)
	var n := Node2D.new()
	_mondo.add_child(n)
	var y := -MARGINE
	for parte in ["alto", "basso"]:
		var tex: Texture2D = load(PRONTE + nome + "_" + parte + ".png")
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		sp.position = Vector2(-MARGINE, y)
		sp.scale = Vector2.ONE / PX_STRATI
		n.add_child(sp)
		y += tex.get_height() / PX_STRATI
	return n

## --prerendi: disegna strati e pezzi in una SubViewport e li salva in <cartella_grafica>/pronte/ (poi si chiude).
func _prerendi() -> void:
	await get_tree().process_frame
	# v0.6 (RENDERIZZA dell'editor): --rendi_in=CARTELLA salva gli strati lì e anche il tavolo intero in una immagine
	var rendi_in := Parametri.arg("rendi_in")
	var cartella := ProjectSettings.globalize_path(PRONTE) if rendi_in == "" else rendi_in.path_join("")
	DirAccess.make_dir_recursive_absolute(cartella)
	var dim: Vector2 = desc["dimensioni"] + Vector2(2, 2) * MARGINE
	var intero: Image = null
	var strati := [["statico", _disegna_statico], ["rampe", _disegna_rampe]]
	if rendi_in != "":
		# tavolo intero: anche i pezzi che si muovono, nella posizione di partenza
		strati = [["statico", _disegna_statico], ["buche", _disegna_buche], ["accesi", _disegna_accesi],
			["dinamico", _disegna_dinamico], ["rampe", _disegna_rampe], ["sopra", _disegna_sopra]]
	for s in strati:
		var img: Image = await _rendi(s[1], dim, PX_STRATI, Vector2(-MARGINE, -MARGINE))
		if rendi_in != "":
			if intero == null:
				intero = img
			else:
				intero.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
			continue
		var meta := img.get_height() / 2
		img.get_region(Rect2i(0, 0, img.get_width(), meta)).save_png(cartella + s[0] + "_alto.png")
		img.get_region(Rect2i(0, meta, img.get_width(), img.get_height() - meta)).save_png(cartella + s[0] + "_basso.png")
		print("PRONTA ", s[0], " ", img.get_size())
	if rendi_in != "":
		intero.save_png(cartella + "tavolo_intero.png")
		print("PRONTO tavolo_intero ", intero.get_size())
		get_tree().quit()
		return
	var pezzi := {
		"spinner_rosso": [func(n): _faccia_spinner(n, C_ROSSO), Vector2(36, 12)],
		"spinner_azzurro": [func(n): _faccia_spinner(n, C_AZZURRO), Vector2(36, 12)],
		"bersaglio": [func(n): _faccia_bersaglio(n, false), Vector2(24, 10)],
		"bersaglio_giu": [func(n): _faccia_bersaglio(n, true), Vector2(24, 10)],
	}
	var angoli := {}
	for pa in desc["palette"]:
		var nome := "paletta" if float(pa["lunghezza"]) > 50.0 else "paletta_mini"
		var sp := float(pa.get("spessore", 11.6))
		var lung := float(pa["lunghezza"])
		var r := _riquadro_paletta(lung, sp)
		pezzi[nome] = [func(n): _disegna_paletta(n, lung, sp), r.size]
		angoli[nome] = r.position
	for f in desc["fionde"]:
		var r := _riquadro_fionda(f)
		pezzi[f["id"]] = [func(n): _disegna_fionda(n, f), r.size]
		angoli[f["id"]] = r.position
	for nome in pezzi:
		var mm: Vector2 = pezzi[nome][1]
		var img: Image = await _rendi(pezzi[nome][0], mm, PX_PEZZI, angoli.get(nome, -mm * 0.5))
		img.save_png(cartella + nome + ".png")
		print("PRONTO ", nome, " ", img.get_size())
	get_tree().quit()

## Bake all'avvio: ogni strato fisso ancora disegnato dal codice diventa 2 immagini (metà alta e bassa, ≤ 2048 px per
## il Raspberry Pi) e smette di ridisegnarsi. Gli strati che hanno già le immagini pronte restano come sono.
## includere negli strati cotti: il margine più la parte della parete 3D che sale sopra il tavolo.
func _bordo_su() -> float:
	if _sporge < 0.0:
		_sporge = _quanto_sporge()
	return MARGINE + ceilf(_sporge) + 2.0

func _cuoci(nodi: Array, funzioni: Array) -> void:
	var su := _bordo_su()
	var dim: Vector2 = desc["dimensioni"] + Vector2(2.0 * MARGINE, MARGINE + su)
	for i in nodi.size():
		var n: Node2D = nodi[i]
		if n == null or not n.draw.is_connected(funzioni[i].bind(n)):
			continue
		var img: Image = await _rendi(funzioni[i], dim, PX_STRATI, Vector2(-MARGINE, -su))
		var meta := img.get_height() / 2
		var y := -su
		for parte in [Rect2i(0, 0, img.get_width(), meta), Rect2i(0, meta, img.get_width(), img.get_height() - meta)]:
			var sp := Sprite2D.new()
			sp.texture = ImageTexture.create_from_image(img.get_region(parte))
			sp.centered = false
			sp.position = Vector2(-MARGINE, y)
			sp.scale = Vector2.ONE / PX_STRATI
			n.add_child(sp)
			y += parte.size.y / PX_STRATI
		n.draw.disconnect(funzioni[i].bind(n))
		n.queue_redraw()
	# fionde a prisma: un'immagine per fionda (si disegna 1 volta per fotogramma invece di centinaia di forme)
	for f in desc["fionde"]:
		if _pronte.has(f["id"]):
			continue
		var r := _riquadro_fionda_3d(f)
		var img2: Image = await _rendi(func(nn): PittorePezzi.disegna(nn, "fionde", f, desc, Transform2D.IDENTITY), r.size, PX_PEZZI, r.position)
		_cotte[f["id"]] = [ImageTexture.create_from_image(img2), r]

## Riquadro della fionda 3D: anche la cima (più in alto) e l'ombra (in basso a destra).
func _riquadro_fionda_3d(f: Dictionary) -> Rect2:
	var r := Rect2(f["punti"][0], Vector2.ZERO)
	for q in f["punti"]:
		r = r.expand(q)
	r = Rect2(r.position - Vector2(18, 22), r.size + Vector2(44, 46))      # margine anche per l'alone del neon
	if PittorePezzi.ha_immagine(f):
		# l'immagine propria può uscire dal triangolo: il riquadro la comprende
		var im: Dictionary = f["immagine"]
		var dim: Vector2 = im.get("dim", Vector2(40, 40))
		var c: Vector2 = PittorePezzi.ancora("fionde", f, desc) + Vector2(im.get("pos", Vector2.ZERO))
		var mezza := Vector2.ONE * dim.length() * 0.5
		r = r.merge(Rect2(c - mezza, mezza * 2.0))
	return r

func _rendi(f: Callable, mm: Vector2, k: float, origine: Vector2) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(ceili(mm.x * k), ceili(mm.y * k))
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var n := Node2D.new()
	n.scale = Vector2(k, k)
	n.position = -origine * k
	n.draw.connect(f.bind(n))
	vp.add_child(n)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img

# ================================================================ visuale (una sola, fissa)
func imposta_visuale(_nome: String) -> void:
	visuale = "fissa"
	_aggiorna_camera()

func cambia_visuale() -> void:
	imposta_visuale("fissa")

## Scossa (nudge): la tavola sobbalza un attimo.
func scossa(dir: Vector2) -> void:
	_scossa = dir.normalized() * 6.0

## Tutto il tavolo sullo schermo, sotto il tabellone. Sul telefono 20:9 lo schermo logico è 720×1600: ~1,35 px/mm
## (pallina ~36 px logici, ~54 px veri su 1080×2400).
func _aggiorna_camera() -> void:
	var schermo := get_viewport().get_visible_rect().size
	var dim: Vector2 = desc["dimensioni"]
	var hud := Hud.altezza_di(desc)        # v0.21: altezza del tabellone scelta nell'editor
	var area_h := schermo.y - hud
	# schermo; la parte che sporge sopra il tavolo si inquadra anche lei, così non finisce sotto il tabellone.
	if _sporge < 0.0:
		_sporge = _quanto_sporge()
	var alto_tot := dim.y + _sporge + 2.0 * MARGINE
	var z := minf(schermo.x / (dim.x + 2.0 * MARGINE), area_h / alto_tot)
	_cam.zoom = Vector2(z, z)
	if Parametri.argomenti.has("debug_cam"):
		print("CAM schermo ", schermo, " zoom ", z, " sporge ", _sporge)
	_cam.position = Vector2(dim.x * 0.5, (dim.y - _sporge) * 0.5 - hud * 0.5 / z) + _scossa

var _sporge := -1.0
## Quanti mm la cima dei muri (e dei piani) sale sopra il bordo alto del tavolo nel disegno 3D.
func _quanto_sporge() -> float:
	return Vista2D.sporge_di(desc)

## (v0.25: anche per l'anteprima telefono dell'editor)
static func sporge_di(desc: Dictionary) -> float:
	var minimo := 0.0
	for k in ["muri", "piani"]:
		for e in desc.get(k, []):
			if not e is Dictionary or PittorePezzi.piatto(e, desc):
				continue
			var h := PittorePezzi.altezza(k, e) * PittorePezzi.K
			for q in e.get("punti", []):
				minimo = minf(minimo, float(q.y) - h)
	return -minimo

func _process(delta: float) -> void:
	# G5c (18/12/2026): MISURA PER FOTOGRAMMA con --misura_play2d (Play2DVista.misura): qui si misurano il tempo di
	# questo processo e i contatori di Godot della fisica (con lo script) e del processo; Play2DVista misura comandi(),
	# il disegno e l'alfa. A misura spenta il costo e' un solo controllo booleano.
	var misura_p2d: bool = Play2DVista.misura
	var t0 := Time.get_ticks_usec() if (cronometro or misura_p2d) else 0
	_processo(delta)
	if cronometro:
		conta("vista (processo)", t0)
	if misura_p2d:
		Play2DVista.misura_aggiungi("fotogramma (delta)", delta * 1000.0)
		Play2DVista.misura_aggiungi("vista._process", float(Time.get_ticks_usec() - t0) / 1000.0)
		Play2DVista.misura_aggiungi("motore fisica", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		Play2DVista.misura_aggiungi("motore processo", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		if _play2d != null and is_inside_tree():
			var vp_rid := get_viewport().get_viewport_rid()
			Play2DVista.misura_aggiungi("disegno cpu (Godot)", RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
				+ RenderingServer.get_frame_setup_time_cpu())
			Play2DVista.misura_aggiungi("disegno gpu (Godot)", RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))

func _processo(delta: float) -> void:
	_t += delta
	if _play2d != null:
		_processo_play2d(delta)
		return
	_scossa = _scossa.lerp(Vector2.ZERO, minf(1.0, delta * 12.0))
	_aggiorna_camera()
	for sp in desc["spinner"]:
		var id: String = sp["id"]
		if tavolo.spinner_angolo.has(id):
			_spinner_ang[id] = float(tavolo.spinner_angolo[id])
			continue
		var v: float = float(tavolo.spinner_vel.get(id, 0.0)) * float(tavolo.spinner_verso.get(id, 1))
		_spinner_ang[id] = fmod(float(_spinner_ang.get(id, 0.0)) + v * TAU * delta, TAU)
	# rollover (trigger) con le immagini cotte: scendono alla velocità di VPX quando c'è una pallina, risalgono quando va via
	for sn in desc.get("sensori", []):
		if Cotto.ha(sn) and (sn["cotto"] as Dictionary).has("limite"):
			var sid: String = sn["id"]
			var c: Dictionary = sn["cotto"]
			var f := float(_trigger_f.get(sid, 1.0))
			var verso := 0.0 if int(tavolo.sensori_dentro.get(sid, 0)) > 0 else 1.0
			_trigger_f[sid] = move_toward(f, verso, float(c["velocita"]) * 1000.0 / float(c["limite"]) * delta)
	for l in _lampi:
		l[3] -= delta
	_lampi = _lampi.filter(func(l): return l[3] > 0.0)
	for id in _flash.keys():
		_flash[id] -= delta
		if _flash[id] <= 0.0:
			_flash.erase(id)
	if _scritta_anim:
		_scritta_anim.frame = int(_t * 12.0) % 24
	_muovi_giocattoli(delta)
	_aggiorna_pezzi_vivi()
	_aggiorna_flasher_vivi()
	if conquista:
		conquista.processa(delta)
	_dinamico.queue_redraw()
	_accesi.queue_redraw()
	_sopra.queue_redraw()
	if _palline_vpx != null:
		_palline_vpx.queue_redraw()
	if not _lampi.is_empty() or _lampi_n.get_meta("pieno", false):
		_lampi_n.set_meta("pieno", not _lampi.is_empty())
		_lampi_n.queue_redraw()

## G7: ogni fotogramma del disegno Play2D. Il ridisegno (comandi() + _draw) lo fa Play2DVista dopo la fisica
## (ridisegna_ogni_fotogramma): qui si tengono la camera della guida e la scossa, e si consumano i lampi dei pezzi
## (vista.lampo, letto dalla regia come sempre).
func _processo_play2d(delta: float) -> void:
	_scossa = _scossa.lerp(Vector2.ZERO, minf(1.0, delta * 12.0))
	_aggiorna_camera()
	_adatta_play2d()
	for id in _flash.keys():
		_flash[id] -= delta
		if _flash[id] <= 0.0:
			_flash.erase(id)

# ================================================================ PEZZI DELLO SCRIPT (29/11, punto C)
## Pezzi che lo script del tavolo mostra/nasconde (anche quelli invisibili all'avvio): l'immagine «mostrato» cotta da VPX
## (desc["pezzi_script"][i]["cotto"], f = 1) è UNA Sprite2D che si accende e si spegne: niente disegni a ogni fotogramma.
var _sprite_script := {}             # nome minuscolo -> Array[Sprite2D]

func _crea_pezzi_script() -> void:
	_script_parti = {}
	for e in desc.get("pezzi_script", []):
		if e is Dictionary:
			_script_parti[str(e.get("nome", "")).to_lower()] = e
	# F1a: con lo script vero i pezzi dello script si disegnano dallo STATO VIVO (vedi _crea_pezzi_vivi)
	if _vivo_script():
		return
	for e in desc.get("pezzi_script", []):
		# 0.37: i pezzi diventati immagini sul piano (AzioniScriptVPX) li disegnano i giocattoli; le immagini del giro no
		if not Cotto.ha(e) or bool(e.get("giri", false)) or str(e.get("come_immagine", "")) != "":
			continue
		var c: Dictionary = e["cotto"]
		var lista: Array = []
		for i in (c["img"] as Array).size():
			if float(c["f"][i]) < 0.5:
				continue
			var tex := PittorePezzi.texture(desc, str(c["img"][i]))
			if tex == null:
				continue
			var r: Rect2 = c["rect"][i]
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.centered = false
			sp.position = r.position
			sp.scale = r.size / Vector2(tex.get_size())
			_giochi_sotto.add_child(sp)
			lista.append(sp)
		var k := str(e.get("nome", "")).to_lower()
		_sprite_script[k] = lista
		_mostra_script(k, tavolo.pezzo_mostrato(k) if tavolo else bool(e.get("visibile", true)))
	if tavolo and not tavolo.pezzo_script.is_connected(_mostra_script):
		tavolo.pezzo_script.connect(_mostra_script)

func _mostra_script(nome: String, v: bool) -> void:
	for sp in _sprite_script.get(nome, []):
		sp.visible = v

# ---- F1a (18/12/2026): PESI DELLO SCRIPT VIVO, regole di VUPIICS Play2D.cpp ScriptPartFrame 2530-2630 ----
## Visibilità di un pezzo «script»: !mostra_nascondi || (Visible && !IsDropped).
static func _come_bool_script(v, def: bool) -> bool:
	if v is bool:
		return v
	if v == null:
		return def
	if v is String:
		var s := (v as String).strip_edges().to_lower()
		if s == "true" or s == "1" or s == "-1":
			return true
		if s == "false" or s == "0" or s == "":
			return false
		return def
	return int(v) != 0

static func visibile_script(mostra_nascondi: bool, visible, isdropped) -> bool:
	return not mostra_nascondi or (_come_bool_script(visible, true) and not _come_bool_script(isdropped, false))

## Indice del fotogramma di un pezzo «script_rot» più vicino all'angolo vivo (mod 360; a parità resta il primo).
static func indice_frame_giro(angoli: Array, angolo: float) -> int:
	if angoli.is_empty():
		return -1
	var best := 0
	var migliore := 1e30
	for i in angoli.size():
		var x := fmod(absf(float(angoli[i]) - angolo), 360.0)
		var d := minf(x, 360.0 - x)
		if d < migliore:
			migliore = d
			best = i
	return best

## Nome dell'immagine scelta per un pezzo «script_rot» ("" se non c'è).
static func immagine_giro(immagini: Array, angoli: Array, angolo: float) -> String:
	var i := indice_frame_giro(angoli, angolo)
	if i < 0 or i >= immagini.size():
		return ""
	return str(immagini[i])

## Nome del pezzo dello script che una decorazione rappresenta (campo «vpx_script» o nome uguale a una parte).
func _nome_parte_script(de: Dictionary) -> String:
	var vps := str(de.get("vpx_script", "")).to_lower()
	if vps != "":
		return vps if _script_parti.has(vps) else ""
	var nm := str(de.get("nome", "")).to_lower()
	if nm != "" and _script_parti.has(nm):
		return nm
	return ""

## Un'immagine per ogni pezzo dello script (script: l'ultima; script_rot: tutte quelle del giro): il fotogramma si
## sceglie a ogni lettura con le regole di VUPIICS. Con_paletta (disegnato dentro la paletta) e il tipo «script» di una
## parte che ha anche «script_rot» restano fuori, come ScriptPartFrame.
func _crea_pezzi_vivi() -> void:
	_vivi = []
	var con_giri := {}
	for e in desc.get("pezzi_script", []):
		if e is Dictionary and bool(e.get("giri", false)):
			con_giri[str(e.get("nome", "")).to_lower()] = true
	var sopra_soglia := float(desc.get("soglia_sopra", 50.0))
	for e in desc.get("pezzi_script", []):
		if not e is Dictionary or not Cotto.ha(e):
			continue
		if bool(e.get("con_paletta", false)):
			continue
		var nm := str(e.get("nome", ""))
		var nl := nm.to_lower()
		var giri := bool(e.get("giri", false))
		if not giri and con_giri.has(nl):
			continue
		var c: Dictionary = e["cotto"]
		var imgs: Array = c.get("img", [])
		var rects: Array = c.get("rect", [])
		if imgs.is_empty():
			continue
		var frames: Array = []
		var angoli: Array = []
		if giri:
			var ang: Array = e.get("angoli", []) if e.get("angoli") is Array else []
			for i in imgs.size():
				if i >= rects.size():
					break
				var an := float(ang[i]) if i < ang.size() else float(c["f"][i]) * 360.0
				angoli.append(an)
				frames.append({"img": str(imgs[i]), "rect": rects[i],
					"tex": PittorePezzi.texture(desc, str(imgs[i])) if str(imgs[i]) != "" else null})
			if frames.is_empty():
				continue
		else:
			var i2 := imgs.size() - 1
			if i2 >= rects.size():
				continue
			frames.append({"img": str(imgs[i2]), "rect": rects[i2],
				"tex": PittorePezzi.texture(desc, str(imgs[i2])) if str(imgs[i2]) != "" else null})
		var sp := Sprite2D.new()
		sp.centered = false
		sp.visible = false
		var sopra := float(e.get("altezza_vpx", 0.0)) >= sopra_soglia
		(_giochi_sopra if sopra else _giochi_sotto).add_child(sp)
		var giro := str(e.get("giro", ""))
		_vivi.append({"nome": nm, "tipo": ("script_rot" if giri else "script"),
			"mostra_nascondi": bool(e.get("mostra_nascondi", true)),
			"prop": giro if giro != "" else "rotx", "frames": frames, "angoli": angoli, "sp": sp})
	_aggiorna_pezzi_vivi()

## Ogni fotogramma: immagine e visibilità SOLO dallo stato vero dello script (valore_pezzo).
func _aggiorna_pezzi_vivi() -> void:
	if _vivi.is_empty() or not _vivo_script():
		return
	var st = tavolo.script_tavolo()
	if st == null or not st.has_method("valore_pezzo"):
		return
	for v in _vivi:
		var nm: String = v["nome"]
		var sp: Sprite2D = v["sp"]
		if not visibile_script(bool(v["mostra_nascondi"]), st.valore_pezzo(nm, "Visible", true),
				st.valore_pezzo(nm, "IsDropped", false)):
			sp.visible = false
			continue
		var idx := 0
		if str(v["tipo"]) == "script_rot":
			idx = indice_frame_giro(v["angoli"], float(st.valore_pezzo(nm, str(v["prop"]), 0.0)))
		var frames: Array = v["frames"]
		if idx < 0 or idx >= frames.size():
			sp.visible = false
			continue
		var fr: Dictionary = frames[idx]
		var tex = fr.get("tex")
		if tex == null:
			sp.visible = false
			continue
		sp.texture = tex
		var r: Rect2 = fr["rect"]
		sp.position = r.position
		sp.scale = r.size / Vector2(tex.get_size())
		sp.visible = true

# ---- F1b (18/12/2026): FLASHER VIVI come VUPIICS (renderer/Play2D.cpp DrawFlashers 3165-3320) ----
## Con lo script vero acceso, ogni flasher del tavolo che NON è un pezzo dello script (quelli li fa F1a) si disegna
## dal vivo: un Polygon2D con i 4 angoli in mm proiettati dalla cottura (importa_cottura.flasher_quad, con la z come
## VUPIICS) e le uv del flasher, con lo shader flasher_vivo.gdshader (immagine, colore, alfa e fusione attuali).
## I dati vengono da desc["flasher_vivi"]; l'immagine (ImageA) si carica la prima volta dalla cartella del pack
## desc["vpx_immagini"] e resta in cache.
const SHADER_FLASHER := preload("res://addons/themelooh_pinball_studio/grafica/flasher_vivo.gdshader")
## D1c7 (18/12/2026): flasher che mostra il DMD (proprietà VPX DMD = FlasherData::RenderMode::DMD, flasher.cpp 607-616):
## shader DMD copiato da DMDShader.hlsl ps_main_DMD e texture del DMD rifatta solo se cambia frame_id.
const SHADER_DMD := preload("res://addons/themelooh_pinball_studio/grafica/dmd_vivo.gdshader")
const DmdVista := preload("res://addons/themelooh_pinball_studio/grafica/dmd_vista.gd")
const EST_IMMAGINI := ["png", "webp", "jpg", "jpeg", "bmp"]

## F1b: vero se i flasher si disegnano dal vivo (script vero acceso e elenco flasher_vivi salvato nel tavolo). Allora le
## decorazioni ferme dei flasher (da_flasher) non si disegnano più, come F1a fa per i pezzi dello script.
func _flasher_vivi_attivi() -> bool:
	return _vivo_script() and desc.get("flasher_vivi") is Array \
		and not (desc["flasher_vivi"] as Array).is_empty()

func _crea_flasher_vivi() -> void:
	_fla_vivi = []
	_fla_img = {}
	if not _vivo_script():
		return
	var lista: Array = desc.get("flasher_vivi", []) if desc.get("flasher_vivi") is Array else []
	if lista.is_empty():
		return
	if _fla_nodo == null:
		_fla_nodo = Node2D.new()
		(_mondo if _mondo != null else self).add_child(_fla_nodo)
	for f in lista:
		if not f is Dictionary or bool(f.get("script", false)):
			continue                      # pezzo dello script: lo disegna F1a (come s_scriptCotti di VUPIICS)
		var ang: PackedVector2Array = f.get("angoli", PackedVector2Array())
		var uvs: PackedVector2Array = f.get("uv", PackedVector2Array())
		if ang.size() != 4 or uvs.size() != 4:
			continue
		var poly := Polygon2D.new()
		poly.polygon = ang
		poly.visible = false
		poly.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var mat := ShaderMaterial.new()
		mat.shader = SHADER_FLASHER
		poly.material = mat
		_fla_nodo.add_child(poly)
		var prop_f: Dictionary = f.get("proprieta", {}) if f.get("proprieta") is Dictionary else {}
		_fla_vivi.append({"nome": str(f.get("nome", "")), "prop": prop_f,
			"uv": uvs, "altezza": float(f.get("altezza", 0.0)), "poly": poly, "mat": mat, "img": "", "tex": null,
			"dmd": bool(prop_f.get("DMD", false))})
	_aggiorna_flasher_vivi()

## Immagine del pack per nome (cache): prima volta si legge da desc["vpx_immagini"], null se manca.
func _fla_texture(nome: String) -> Texture2D:
	if nome == "":
		return null
	if _fla_img.has(nome):
		return _fla_img[nome]
	var tex: Texture2D = null
	var dir := PercorsiVPX.percorso_vpx(desc, "vpx_immagini", str(tavolo.cartella_tavolo) if tavolo != null else "")
	if dir != "":
		for est in EST_IMMAGINI:
			var fp := dir.path_join(nome + "." + est)
			if FileAccess.file_exists(fp):
				var im := Image.load_from_file(fp)
				if im != null:
					tex = ImageTexture.create_from_image(im)
				break
	_fla_img[nome] = tex
	return tex

## Ogni fotogramma: Visible, ImageA, Opacity, IntensityScale, Color, AddBlendMode, ModulateVsAdd dallo stato VERO dello
## script (valore_pezzo, con il valore della cottura come predefinito). Niente segnali: si legge ogni fotogramma.
func _aggiorna_flasher_vivi() -> void:
	if _fla_vivi.is_empty() or not _vivo_script():
		return
	var st = tavolo.script_tavolo()
	if st == null or not st.has_method("valore_pezzo"):
		return
	# quota della pallina più alta: i flasher più bassi si disegnano SOTTO le palline, gli altri SOPRA (DrawFlashers 3170)
	var cima := -1e30
	for b in tavolo.palline:
		if is_instance_valid(b) and not b.nascosta and b.quota_vpx >= 0.0:
			cima = maxf(cima, float(b.quota_vpx) + float(b.raggio_vpx))
	var sopra_soglia := float(desc.get("soglia_sopra", 50.0))
	for f in _fla_vivi:
		var nm: String = f["nome"]
		var prop: Dictionary = f["prop"]
		var poly: Polygon2D = f["poly"]
		var vis = st.valore_pezzo(nm, "Visible", prop.get("Visible", true))
		var img = st.valore_pezzo(nm, "ImageA", prop.get("ImageA", ""))
		var col = st.valore_pezzo(nm, "Color", prop.get("Color", 0xFFFFFF))
		var al := ImportaCottura.flasher_alfa({
			"Opacity": st.valore_pezzo(nm, "Opacity", prop.get("Opacity", 100.0)),
			"IntensityScale": st.valore_pezzo(nm, "IntensityScale", prop.get("IntensityScale", 1.0)),
			"Visible": vis,
			"Color": col,
		})
		var alfa_piena := float(al[0])
		var opacita := float(al[1])
		if bool(f.get("dmd", false)):
			if _mostra_dmd_flasher(f, st, nm, prop, al):
				continue
			poly.visible = false
			continue
		var nome_img := str(img) if img != null else ""
		var tex := _fla_texture(nome_img)
		if opacita <= 0.0 or tex == null:
			poly.visible = false
			continue
		if str(f["img"]) != nome_img:
			f["img"] = nome_img
			f["tex"] = tex
			poly.texture = tex
			# Polygon2D vuole le uv in PIXEL dell'immagine
			var dim := Vector2(tex.get_size())
			var out := PackedVector2Array()
			for u in (f["uv"] as PackedVector2Array):
				out.append(u * dim)
			poly.uv = out
		var ci := int(col) if col != null else 0xFFFFFF
		var mva = st.valore_pezzo(nm, "ModulateVsAdd", prop.get("ModulateVsAdd", 0.8999999761581421))
		var mat: ShaderMaterial = f["mat"]
		mat.set_shader_parameter("colore", Color8(ci & 255, (ci >> 8) & 255, (ci >> 16) & 255))
		mat.set_shader_parameter("alfa_piena", alfa_piena)
		mat.set_shader_parameter("m", clampf(float(mva) if mva != null else 0.9, 0.0001, 0.9999))
		var modo = st.valore_pezzo(nm, "AddBlendMode", prop.get("AddBlendMode", 0))
		mat.set_shader_parameter("modo", int(modo) if modo != null else 0)
		# sopra le palline se più alto della pallina più alta; senza palline (o senza quota) vale la soglia «sopra»
		var sopra := float(f["altezza"]) >= (cima if cima > -1e29 else sopra_soglia)
		poly.z_index = 1 if sopra else 0
		poly.visible = true

# ================================================================ GIOCATTOLI (v0.18.1, Fase 9)
## Un'immagine sul piano con «sempre» (gira, ondeggia, pulsa) o «reagisce» (evento) + «anim» (gira, salta, trema,
## pulsa, lampeggia). È UNA immagine pronta (Sprite2D) che si sposta/ruota: niente disegni a ogni fotogramma.
const DURATA_REAZIONE := 0.8

## 0.37 (01/12, catalogo B2/B3): anche «mostra_modo» (si vede solo quando la regola lo dice, come una luce:
## RegiaDati.MODI_LUCE) e le reazioni «ruota» / «sposta» (va in una posizione e ci resta o torna indietro).
static func giocattolo(de: Dictionary) -> bool:
	return PittorePezzi.ha_immagine(de) and (str(de.get("sempre", "")) != "" or str(de.get("reagisce", "")) != ""
		or str(de.get("mostra_modo", "")) != "" or str(de.get("segue_paletta", "")) != ""
		or str(de.get("gira_con", "")) != "")

## Stato «si vede» di un'immagine con una regola (0 nascosta, 1 visibile, 2 lampeggia), con le stesse regole delle
## luci del piano. Senza regola o senza partita (anteprima dell'editor): visibile.
static func stato_mostra(de: Dictionary, r) -> int:
	if str(de.get("mostra_modo", "")) == "" or r == null:
		return 1
	return RegiaDati.stato_luce({"luce_modo": de["mostra_modo"], "luce_rif": de.get("mostra_rif", ""),
		"luce_parte": de.get("mostra_parte", 1), "luce_su": de.get("mostra_su", 3)}, r)

## 18/12 (regressione F1a/F1b trovata dal collaudo su GitHub): VERO se il tavolo è di VPX con lo script vero acceso.
## Il tavolo dell'editor (TavoloFisico) non ha script_vero_acceso(): chiamarla fermava _crea_giocattoli.
func _vivo_script() -> bool:
	return tavolo != null and tavolo.has_method("script_vero_acceso") and tavolo.script_vero_acceso()

func _crea_giocattoli() -> void:
	var vivo_script: bool = _vivo_script()
	for de in desc.get("decorazioni", []):
		if vivo_script and _nome_parte_script(de) != "":
			continue                      # F1a: dallo stato vero, non dalle azioni indovinate
		if not giocattolo(de):
			continue
		var tex := PittorePezzi.texture(desc, str(de["immagine"]["nome"]))
		if tex == null:
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.modulate.a = clampf(float(de.get("opacita", 1.0)), 0.0, 1.0)
		# 0.37: fotogrammi (es. un globo che gira «in profondità», cotto da VPX una immagine ogni 30°)
		var fot: Array = []
		for nf in de.get("fotogrammi", []):
			var tf := PittorePezzi.texture(desc, str(nf))
			if tf:
				fot.append(tf)
		if fot.size() > 1:
			sp.set_meta("fotogrammi", fot)
		(_giochi_sopra if bool(de.get("sopra", false)) else _giochi_sotto).add_child(sp)
		# [Sprite2D, decorazione, tempo della reazione, posizione del movimento 0..1, dove deve andare 0/1, ritorno (s),
		#  giro accumulato (rad) per le immagini che girano SOLO col timer dello script acceso (R11A),
		#  fotogrammi DISEGNATI passati dall'inizio della posa «appare» (R14E2)]
		_giochi.append([sp, de, 0.0, 0.0, 0.0, 0.0, 0.0, 0])
	if vivo_script:
		_crea_pezzi_vivi()
		_crea_flasher_vivi()
	_muovi_giocattoli(0.0)

## R14E2 (12/12/2026): i fotogrammi DISEGNATI da quando è cominciata la posa «appare» (0 = il primo valutato).
## Non è il tempo: se il telefono salta un fotogramma (o ne disegna uno da 80 ms) la posa non deve sparire.
var _disegnato := -1
func _muovi_giocattoli(delta: float) -> void:
	var ora_disegnato := Engine.get_frames_drawn()
	var nuovo_disegno := ora_disegnato != _disegnato
	_disegnato = ora_disegnato
	for g in _giochi:
		var sp: Sprite2D = g[0]
		var de: Dictionary = g[1]
		g[2] = maxf(0.0, float(g[2]) - delta)
		# 0.37: mostra/nascondi secondo la regola (come una luce)
		var st := stato_mostra(de, regole)
		sp.visible = st == 1 or (st == 2 and fmod(_t * 2.0, 1.0) < 0.5)
		if str(de.get("anim", "")) == "appare":
			# 0.37: si vede solo dopo «muovi_ritardo» s dal colpo, per «muovi_tempo» s (lampi, pose della fionda)
			# R14E2: la posa si conta in FOTOGRAMMI DISEGNATI (almeno FOTOGRAMMI_POSA), non in secondi: a 30 fps una
			# posa da 20 ms cadeva fra due fotogrammi e la molla non si vedeva mai (misurato: 2-3 fotogrammi a 60 fps)
			var f := int(g[7])
			sp.visible = sp.visible and posa_visibile(de, f) and float(g[2]) > 0.0
			if nuovo_disegno:
				g[7] = f + 1
		# 0.37: ruota/sposta: va verso la posizione voluta in «muovi_tempo» secondi; «muovi_resta» > 0 = poi torna
		if float(g[5]) > 0.0:
			g[5] = maxf(0.0, float(g[5]) - delta)
			if float(g[5]) == 0.0:
				g[4] = 0.0
		g[3] = move_toward(float(g[3]), float(g[4]), delta / maxf(0.05, float(de.get("muovi_tempo", 0.3))))
		var dim: Vector2 = de.get("dim", Vector2(100, 100))
		var sc := dim / sp.texture.get_size()
		if bool(de.get("specchiata", false)):
			sc.x = -sc.x
		var rot := float(de.get("angolo", 0.0))
		var pos: Vector2 = de["pos"]
		var luce := 1.0
		# R11A: un'immagine che lo script ruota DENTRO un timer comandato gira solo mentre il timer è acceso (in anteprima,
		# senza partita, gira sempre: si vede com'è). Il giro si ACCUMULA: da fermo resta dove era, non salta al tempo.
		var col_timer := str(de.get("gira_con", ""))
		if col_timer != "":
			if regole == null or not regole.has_method("timer_acceso") or regole.timer_acceso(col_timer):
				g[6] = float(g[6]) + float(de.get("gira_vel", 1.2)) * delta
			if sp.has_meta("fotogrammi"):
				var fl2: Array = sp.get_meta("fotogrammi")
				sp.texture = fl2[int(floor(fposmod(float(g[6]), TAU) / TAU * fl2.size())) % fl2.size()]
			else:
				rot += float(g[6])
		match str(de.get("sempre", "")):
			"gira":
				# 0.37: velocità propria (rad/s, es. dal timer dello script VPX); con i fotogrammi cambia immagine invece di ruotare
				var vel := float(de.get("gira_vel", 1.2))
				if sp.has_meta("fotogrammi"):
					var fl: Array = sp.get_meta("fotogrammi")
					sp.texture = fl[int(floor(fposmod(_t * vel, TAU) / TAU * fl.size())) % fl.size()]
				else:
					rot += _t * vel
			"ondeggia":
				rot += sin(_t * 2.0) * 0.15
			"pulsa":
				sc *= 1.0 + 0.05 * sin(_t * 4.0)
		if float(g[2]) > 0.0:
			var k := 1.0 - float(g[2]) / DURATA_REAZIONE      # 0 → 1 durante la reazione
			match str(de.get("anim", "salta")):
				"gira":
					rot += k * TAU
				"salta":
					pos += Vector2(0, -sin(k * PI) * 14.0)
					sc *= 1.0 + 0.12 * sin(k * PI)
				"trema":
					pos += Vector2(sin(_t * 70.0), cos(_t * 53.0)) * 3.5 * (1.0 - k)
				"pulsa":
					sc *= 1.0 + 0.3 * sin(k * PI)
				"lampeggia":
					luce = 1.0 + 0.9 * (1.0 if fmod(k * 6.0, 1.0) < 0.5 else 0.0)
		# 0.37: segue una paletta (es. la sua copertura): gira con lei attorno al suo perno
		var pid := str(de.get("segue_paletta", ""))
		if pid != "" and tavolo != null and tavolo.palette.has(pid):
			var pa: Node2D = tavolo.palette[pid]
			var inf: Dictionary = pa.get_meta("info")
			var da := pa.rotation - Cotto.rot_riposo(desc, float(inf["verso"]), inf)
			pos = pa.position + (pos - pa.position).rotated(da)
			rot += da
		var km := float(g[3])
		if km > 0.0:
			var a := float(de.get("muovi_angolo", 0.0)) * km
			var perno: Vector2 = _v2(de.get("muovi_perno"))
			pos += perno - perno.rotated(a) + _v2(de.get("muovi_spost")) * km
			rot += a
		sp.position = pos
		sp.rotation = rot
		sp.scale = sc
		sp.modulate = Color(luce, luce, luce, sp.modulate.a)

## Un vettore scritto nel tavolo (Vector2 o [x, y]); altro = zero.
static func _v2(v) -> Vector2:
	if v is Vector2:
		return v
	if v is Array and v.size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return Vector2.ZERO

## Il PEZZO di un evento: l'id può portare il tratto dopo un «#» (le fionde dei muri, che il motore segnala come
## «<id muro>#<n>»: un muro può avere più tratti-fionda). Per la grafica il pezzo è sempre la parte prima del «#»:
## senza questo, un giocattolo che aspetta il muro «leftslingshot» non riconosceva l'evento «leftslingshot#0» e le
## gomme delle fionde restavano ferme (misurato il 03/12: motore dell'editor 3 colpi animati su 14 con VPX).
static func pezzo_evento(id: String) -> String:
	return id.get_slice("#", 0)

## R13D (08/12/2026): quanto è TESA la gomma di un tratto-fionda (0 a riposo … 1 tirata). Nei tavoli importati il motore
## VPX manda l'evento con l'id del PEZZO (es. il muro che ha il lato-fionda, senza «#n»), il motore dell'editor con l'id del
## TRATTO («<pezzo>#<n>», un muro può avere più tratti). Prima si guardava solo la chiave del tratto: con il motore VPX la
## gomma non si tendeva MAI. Qui si accettano tutte e due le chiavi per ogni tratto del pezzo (regola generale, nessun nome
## di tavolo scritto nel codice).
static func tira_tratto(flash: Dictionary, id: String, k: int) -> float:
	return clampf(maxf(float(flash.get("%s#%d" % [id, k], 0.0)), float(flash.get(id, 0.0))) / 0.12, 0.0, 1.0)

## R13D (08/12/2026): quanto dura una posa «appare» (secondi). Le pose delle fionde importate arrivano dallo script con 20 ms: a 60
## fotogrammi al secondo sono UN fotogramma, a 30 (telefono) nemmeno uno, e la posa cade fra due fotogrammi senza vedersi
## mai. Il minimo è DUE fotogrammi a 60 FPS, uguale per tutte le pose di tutti i tavoli.
const FOTOGRAMMI_MIN_POSA := 2.0
## R14E2 (12/12/2026): una posa «appare» resta visibile almeno FOTOGRAMMI_POSA FOTOGRAMMI DISEGNATI (60 ms a 60 fps,
## 100 ms a 30): con 2 fotogrammi bastava un fotogramma lento o saltato sul telefono perché la molla non si vedesse mai.
## Vale per tutte le pose di tutti i tavoli; una posa più lunga (dichiarata dallo script in secondi) resta com'è.
const FOTOGRAMMI_POSA := 3
## R14E2: un fotogramma in più oltre il minimo: fra il colpo (che arriva dalla fisica) e il disegno successivo se ne può
## perdere uno, e chi guarda (o fotografa) parte dal primo fotogramma DOPO il colpo: così i fotogrammi VISTI sono 3.
const MARGINE_POSA := 1
## R14E2: durata di una posa «appare» in FOTOGRAMMI DISEGNATI (mai meno di FOTOGRAMMI_POSA + MARGINE_POSA; «muovi_tempo»
## è in secondi).
static func fotogrammi_posa(de: Dictionary) -> int:
	return maxi(FOTOGRAMMI_POSA + MARGINE_POSA, int(round(float(de.get("muovi_tempo", 0.3)) * 60.0)))

## R14E2: la posa si vede al fotogramma disegnato `f` dopo il colpo? `f` è 0 al primo fotogramma VALUTATO dopo la
## reazione, che può essere già stato disegnato prima del colpo (l'evento arriva dalla fisica): la posa comincia quindi
## dal fotogramma SUCCESSIVO (1), così i fotogrammi DISEGNATI con la posa a schermo sono davvero fotogrammi_posa().
## Il ritardo dello script è in secondi e si arrotonda ai fotogrammi (60 al secondo): con i ritardi 0 / 0,02 / 0,04 s di
## una fionda le tre pose partono ai fotogrammi 1 / 2 / 3, nello stesso ordine dello script.
static func posa_visibile(de: Dictionary, f: int) -> bool:
	var da := 1 + int(round(float(de.get("muovi_ritardo", 0.0)) * 60.0))
	return f >= da and f < da + fotogrammi_posa(de)

static func durata_posa(de: Dictionary) -> float:
	return maxf(float(de.get("muovi_tempo", 0.3)), FOTOGRAMMI_MIN_POSA / 60.0)

## Fa partire la reazione dei giocattoli che aspettano questo evento.
func _reagisci(tipo: String, id: String) -> void:
	for g in _giochi:
		var de: Dictionary = g[1]
		# 0.37: «reagisce_id» può essere un elenco «a,b» (un lampo acceso da più pezzi)
		if str(de.get("reagisce", "")) == tipo and (str(de.get("reagisce_id", "")) == "" or id in str(de["reagisce_id"]).split(",") or pezzo_evento(id) in str(de["reagisce_id"]).split(",")):
			if str(de.get("anim", "")) == "appare":
				# R14E2: la posa riparte da capo (contatore a zero) se arriva un nuovo colpo mentre è in corso; il tempo
				# (g[2]) resta per «giocattoli_in_moto» e per le prove e copre tutta la finestra in fotogrammi anche a 30 fps
				g[7] = 0
				g[2] = maxf(float(de.get("muovi_ritardo", 0.0)) + durata_posa(de),
					float(int(round(float(de.get("muovi_ritardo", 0.0)) * 60.0)) + fotogrammi_posa(de) + 2) / 30.0)
			elif str(de.get("anim", "")) in ["ruota", "sposta"]:
				var resta := float(de.get("muovi_resta", 0.0))
				g[4] = 1.0 if resta > 0.0 else 1.0 - float(g[4])    # resta = 0: un colpo va, il colpo dopo torna
				g[5] = resta + float(de.get("muovi_tempo", 0.3)) if resta > 0.0 else 0.0
				g[2] = float(de.get("muovi_tempo", 0.3))
			else:
				g[2] = DURATA_REAZIONE

## Quanti giocattoli stanno reagendo adesso (per le prove).
func giocattoli_in_moto() -> int:
	return _giochi.filter(func(g): return float(g[2]) > 0.0).size()

# ================================================================ eventi (solo grafica)
func _evento(tipo: String, id: String, pos: Vector2) -> void:
	_reagisci(tipo, id)
	# v0.11: effetto di luce scelto nell'editor per i colpi sui pezzi (solo se scelto: i tavoli finiti non cambiano)
	if regia != null and RegiaDati.effetto_luce(desc, tipo) != null:
		regia.evento(tipo, pos)
	if tipo in ["bumper", "fionda", "bersaglio"]:
		_flash[id] = 0.12
		# 03/12: l'evento di un tratto («<pezzo>#<n>») fa lampeggiare ANCHE il pezzo intero, che è quello che si disegna
		# (il disegno del muro legge il lampo del suo tratto, le luci agganciate al pezzo leggono il suo id)
		var pz := pezzo_evento(id)
		if pz != id:
			_flash[pz] = 0.12
	match tipo:
		"bumper": _lampo(pos, Color(0.6, 0.85, 1.0), 55.0, 0.25)
		"fionda": _lampo(pos, Color(1.0, 1.0, 0.9), 45.0, 0.18)
		"bersaglio": _lampo(pos, Color(1.0, 0.72, 0.42), 40.0, 0.3)
		"kickback": _lampo(pos, Color(1.0, 0.45, 0.15), 60.0, 0.4)
		"rampa_entrata": _lampo(pos, Color(1.0, 0.78, 0.25), 45.0, 0.35)
		"captive": _lampo(pos, Color(1.0, 0.85, 0.4), 50.0, 0.35)
		"elastico": _lampo(pos, Color(1.0, 1.0, 0.9), 30.0, 0.15)
		"portale", "portale_uscita": _lampo(pos, Color(0.35, 1.0, 0.6), 70.0, 0.5)

func _effetto(nome: String, pos: Vector2) -> void:
	_reagisci(nome, "")
	if pos != Vector2.ZERO and nome in ["buco_nero", "kicker", "multiball", "extra", "jackpot"]:
		_lampo(pos, Color(1.0, 0.78, 0.25), 80.0, 0.6)

func _lampo(pos: Vector2, col: Color, raggio: float, durata: float) -> void:
	if _play2d != null:
		return
	_lampi.append([pos, col, raggio, durata, durata])
	_lampi_n.set_meta("pieno", true)

# ================================================================ luci del piano (inserti)
## Ogni luce = un pezzo dell'atlante delle maschere (MaschereLuci, calcolato all'importazione) con UN materiale
## condiviso: la luce schiarisce e colora il FONDO del tavolo dentro la maschera (i disegni degli inserti restano quelli
## originali, solo illuminati), col colore di VPX e l'accensione della regia (modulate). Una texture + un materiale
## per tutte = il motore le disegna in pochi passaggi; le luci spente non si disegnano.
const SHADER_LUCI := """
shader_type canvas_item;
render_mode blend_add;
uniform sampler2D fondo : filter_linear;
uniform vec2 dim_mm = vec2(514.0, 1142.0);
uniform float forza = 1.6;
uniform float base = 0.18;
varying vec2 pos_mm;
void vertex() {
	pos_mm = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	float m = texture(TEXTURE, UV).r;
	vec3 f = texture(fondo, pos_mm / dim_mm).rgb;
	COLOR = vec4(m * COLOR.rgb * (base + f) * forza, 1.0);
}
"""
var _mat_luci: ShaderMaterial = null
const GI_FORZA := 0.3          # illuminazione generale: quanto illumina rispetto alle altre luci
const GI_BIANCO := 0.5         # e quanto è meno satura del suo colore
var _tex_maschere: Texture2D = null

## Sprite di una luce disegnata da Godot (null se il tavolo non ha la sua maschera)
func _luce_godot(id: String) -> Sprite2D:
	if Parametri.argomenti.has("luci_cotte"):
		return null
	var mr = (desc.get("maschere_luci", {}) as Dictionary).get(id)
	if not mr is Dictionary:
		return null
	if _mat_luci == null:
		_tex_maschere = PittorePezzi.texture(desc, "maschere_luci")
		var tf := PittorePezzi.texture(desc, str(desc.get("fondo", "")))
		if _tex_maschere == null or tf == null:
			return null
		var sh := Shader.new()
		sh.code = SHADER_LUCI
		_mat_luci = ShaderMaterial.new()
		_mat_luci.shader = sh
		_mat_luci.set_shader_parameter("fondo", tf)
		_mat_luci.set_shader_parameter("dim_mm", Vector2(desc["dimensioni"]))
		if Parametri.arg("luci_forza") != "":
			_mat_luci.set_shader_parameter("forza", float(Parametri.arg("luci_forza")))
	var rpx: Rect2 = mr["px"]
	var rmm: Rect2 = mr["mm"]
	var s := Sprite2D.new()
	s.texture = _tex_maschere
	s.region_enabled = true
	s.region_rect = rpx
	s.centered = false
	s.position = rmm.position
	s.scale = rmm.size / rpx.size
	s.material = _mat_luci
	s.modulate = Color.BLACK
	s.visible = false
	return s

func _crea_inserti() -> void:
	for i in desc["inserti"]:
		var sgo := _luce_godot(str(i["id"]))
		if sgo:
			_inserti.add_child(sgo)
			_ins[i["id"]] = [sgo, _tinta_vpx(i), true]
			continue
		if Cotto.ha(i):
			# v0.34: luce cotta (immagine della luce accesa): si SOMMA al fondo, più o meno forte secondo la regia
			var tx := PittorePezzi.texture(desc, str(i["cotto"]["img"][0]))
			if tx:
				var rr: Rect2 = i["cotto"]["rect"][0]
				var sl := Sprite2D.new()
				sl.texture = tx
				sl.centered = false
				sl.position = rr.position
				sl.scale = rr.size / Vector2(tx.get_size())
				sl.modulate = Color.BLACK
				var somma_l := CanvasItemMaterial.new()
				somma_l.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
				sl.material = somma_l
				_inserti.add_child(sl)
				_ins[i["id"]] = [sl, _tinta_vpx(i), true]
				continue
		# v0.8: la sagoma viene dal PittorePezzi (stessa dell'editor; 7 forme)
		var forma := PittorePezzi.forma_luce(i)
		var p := Polygon2D.new()
		p.polygon = forma
		var c: Color = i.get("colore", Color(1, 0.8, 0.3))
		p.color = c.darkened(0.8)
		_inserti.add_child(p)
		_ins[i["id"]] = [p, c]
	# 01/12: luci grandi dei tavoli VPX (parete, lampi, luci delle situazioni): immagine cotta rimpicciolita, allargata
	# sulla sua zona e SOMMATA al disegno come gli inserti cotti; la regia le accende con vista.accendi()
	for g in desc.get("luci_grandi", []):
		var sgg := _luce_godot(str(g["id"]))
		if sgg:
			_inserti.add_child(sgg)
			_ins[str(g["id"])] = [sgg, _tinta_vpx(g), true]
			continue
		var tg := PittorePezzi.texture(desc, str(g.get("img", "")))
		if tg == null:
			continue
		var rg: Rect2 = g["rect"]
		var sg := Sprite2D.new()
		sg.texture = tg
		sg.centered = false
		sg.position = rg.position
		sg.scale = rg.size / Vector2(tg.get_size())
		sg.modulate = Color.BLACK
		var somma_g := CanvasItemMaterial.new()
		somma_g.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		sg.material = somma_g
		_inserti.add_child(sg)
		_ins[str(g["id"])] = [sg, _tinta_vpx(g), true]

## Lampo del pezzo appena colpito (0..1), per la regia delle luci.
## Pezzi che hanno un lampo in corso (la regia delle luci salta il ricalcolo solo se nessuna sua luce lampeggia così).
func pezzi_con_lampo() -> Array:
	return _flash.keys()

func lampo(id: String) -> float:
	return clampf(_flash.get(id, 0.0) / 0.12, 0.0, 1.0)

## 01/12: TINTA di una luce cotta = il suo colore in VPX (le immagini cotte delle luci accese escono quasi grigie: il
## colore si perde nella cottura). Bianco se il tavolo non ha i dati delle luci di VPX (come prima).
func _tinta_vpx(info: Dictionary) -> Color:
	var lv = info.get("luce_vpx")
	if lv is Dictionary and lv.has("colore") and not Parametri.argomenti.has("luci_senza_tinta"):
		var c := CaricaVPX.colore_vpx(int(lv["colore"]))
		if bool(info.get("gi", false)):
			# illuminazione generale: tarata sulla luce che aggiunge la cottura di VPX (foto misurate il 01/12)
			c = c.lerp(Color.WHITE, float(Parametri.valore("grafica", "gi_bianco", GI_BIANCO))) * float(Parametri.valore("grafica", "gi_forza", GI_FORZA))
		return c
	return Color.WHITE

## La regia delle luci accende il pezzo vero: inserto del piano o cappello del bumper.
func accendi(id: String, acc: float, col: Color) -> void:
	if _ins.has(id):
		var e: Array = _ins[id]
		if e.size() > 2:
			var al := clampf(acc, 0.0, 1.0)
			var ti: Color = e[1]
			(e[0] as Sprite2D).modulate = Color(ti.r * al, ti.g * al, ti.b * al)
			(e[0] as Sprite2D).visible = al > 0.004
			return
		var c := (e[1] as Color).darkened(0.8).lerp(col.lightened(0.15), clampf(acc, 0.0, 1.0))
		c.a = 1.0
		(e[0] as Polygon2D).color = c
	elif _cappelli.has(id):
		var a := clampf(acc, 0.0, 1.0)
		if _cappelli[id] is Sprite2D:
			(_cappelli[id] as Sprite2D).modulate = Color.WHITE.lerp(col.lightened(0.2), a * 0.3) * (0.85 + 0.3 * a)
		else:
			var lc := col.lightened(0.3) * (a * 0.75)
			lc.a = 1.0
			(_cappelli[id] as Polygon2D).color = lc

## Luce d'ambiente (1 = normale): si abbassa negli spettacoli e di Notte. Scurisce piano, pezzi e rampe; luci, aloni e
## guida al tiro restano accesi (come nel 3D, dove gli aloni non sentono il sole).
func ambiente(k: float) -> void:
	if Parametri.arg("ambiente") != "":
		k = float(Parametri.arg("ambiente"))      # prova (sviluppo): --ambiente=0.35 come di Notte
	if absf(k - _ambiente_k) < 0.01:
		return
	_ambiente_k = k
	var c := Color(k, k, k)
	for n in [_statico, _dinamico, _rampe, _scritta_anim]:
		if n:
			n.modulate = c

## Immagine sfumata unica per tutti gli aloni (regia e guida al tiro).
func tex_alone() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = g
	return tex

## Cappelli dei bumper: un pezzo che la regia illumina (il resto del bumper è nella parte fissa).
func _crea_cappelli() -> void:
	var cap: Dictionary = elementi.get("cappelli_bumper", {})
	var tex: Texture2D = load(cap["file"]) if cap.has("file") and ResourceLoader.exists(cap["file"]) else null
	for b in desc["bumper"]:
		if tex and b.get("zona", "") == str(cap.get("zona", "")):
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.position = b["pos"]
			sp.rotation = float(cap.get("rot", {}).get(b["id"], 0.0))
			sp.scale = Vector2.ONE * float(cap.get("dim", 46.0)) / float(tex.get_width())
			_mondo.add_child(sp)
			_cappelli[b["id"]] = sp
			continue
		# v0.5: luce della regia sulla CUPOLA del bumper (dove la disegna il PittorePezzi), sommata al disegno:
		# spenta = invisibile, accesa = la cupola si illumina del colore della regia
		var forma := PackedVector2Array()
		var cima := PittorePezzi.cima_bumper(b, desc)
		for k in 20:
			var a := TAU * k / 20.0
			forma.append(cima + Vector2(cos(a), sin(a)) * float(b["raggio"]) * 0.5)
		var p := Polygon2D.new()
		p.polygon = forma
		p.color = Color.BLACK
		var somma := CanvasItemMaterial.new()
		somma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = somma
		_mondo.add_child(p)
		_cappelli[b["id"]] = p

## Elenco delle immagini del tavolo 2D (<cartella_grafica>/elementi.json). Senza il file: tavolo a forme semplici.
func _carica_elementi() -> void:
	var p := CARTELLA + "elementi.json"
	if FileAccess.file_exists(p) and not Parametri.senza("grafica"):
		var j = JSON.parse_string(FileAccess.get_file_as_string(p))
		if j is Dictionary:
			elementi = j
	for q in elementi.get("posti_prigione", {}).get("posti", []):
		_posti_prigione.append(Vector2(q[0], q[1]))

## Sotto tutto il resto: muri, guide e fionde si disegnano sopra.
func _crea_fondo() -> void:
	for e in elementi.get("fondo", []):
		if not ResourceLoader.exists(e["file"]):
			continue
		var tex: Texture2D = load(e["file"])
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.position = Vector2(e["pos"][0], e["pos"][1])
		sp.scale = Vector2(float(e["dim"][0]) / tex.get_width(), float(e["dim"][1]) / tex.get_height())
		_mondo.add_child(sp)
		_immagini[e["id"]] = sp

## dalla scheda video (1 disegno per immagine). Sopra ci vanno buche, luci, pezzi mobili e rampe.
func _crea_immagini() -> void:
	for e in elementi.get("piano", []):
		if not ResourceLoader.exists(e["file"]):
			continue
		var tex: Texture2D = load(e["file"])
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.position = Vector2(e["pos"][0], e["pos"][1])
		sp.rotation = float(e.get("rot", 0.0))
		sp.scale = Vector2(float(e["dim"][0]) / tex.get_width(), float(e["dim"][1]) / tex.get_height())
		_mondo.add_child(sp)
		_immagini[e["id"]] = sp

## Buche: sopra le immagini (il buco vero è quello della fisica). Nel castello i posti sono già nell'immagine.
## Qui anche i pezzi fissi del Palco (sopra il suo dipinto): bordo e corsie delle mini palette, bumper piccolo.
func _disegna_buche(n: Node2D) -> void:
	var palco := not desc.has("piani")       # vecchio «Palco» dei tavoli di partenza (i piani dell'editor si disegnano a parte)
	for m in desc["muri"]:
		if palco and int(m.get("livello", 0)) == 1:
			var pts: PackedVector2Array = m["punti"]
			n.draw_polyline(pts, Color(0.12, 0.07, 0.03), 4.0, true)
			n.draw_polyline(pts, Color(0.9, 0.72, 0.38), 2.4, true)
			n.draw_polyline(pts, Color(1, 0.95, 0.8, 0.7), 0.8, true)
	for b in desc["bumper"]:
		if not palco or int(b.get("livello", 0)) != 1:
			continue
		var p: Vector2 = b["pos"]
		var r := float(b["raggio"])
		n.draw_circle(p + Vector2(2, 4), r + 3.5, Color(0, 0, 0, 0.45))
		n.draw_circle(p, r + 3.5, Color(0.95, 0.95, 0.95))
		n.draw_circle(p, r + 1.0, C_AZZURRO)
		n.draw_circle(p, r * 0.8, C_ROSSO)
	for b in desc["buche"]:
		PittorePezzi.disegna(n, "buche", b, desc)
		if b.get("tipo", "") == "prigione" and not _immagini.has("castello"):
			for q in b.get("posti", []):
				n.draw_arc(q, 14.0, 0, TAU, 20, Color(0.5, 0.5, 0.55), 1.5, true)

## lampo, cuore che batte) e CUORE DI LAVA, negli stessi posti del 3D (y 670 e 768), libere da luci e frecce.
## Costo: 2 disegni per fotogramma; il foglio è 1620x992 px (limite del Pi 4: 4096, meglio 2048).
func _crea_scritte() -> void:
	if not ResourceLoader.exists(CARTELLA + "scritta_anim.png"):
		return
	var tex_a: Texture2D = load(CARTELLA + "scritta_anim.png")
	if tex_a:
		_scritta_anim = Sprite2D.new()
		_scritta_anim.texture = tex_a
		_scritta_anim.hframes = 3
		_scritta_anim.vframes = 8
		_scritta_anim.position = Vector2(240, 670)
		_scritta_anim.scale = Vector2(250.0 / 540.0, 57.0 / 124.0)
		_mondo.add_child(_scritta_anim)
	if not ResourceLoader.exists(CARTELLA + "scritta_sotto.png"):
		return
	var tex_c: Texture2D = load(CARTELLA + "scritta_sotto.png")
	if tex_c:
		var sc := Sprite2D.new()
		sc.texture = tex_c
		sc.position = Vector2(240, 768)
		sc.scale = Vector2(166.0, 23.0) / Vector2(tex_c.get_size())
		_mondo.add_child(sc)

# ================================================================ disegno: parte fissa
func _disegna_statico(n: Node2D) -> void:
	var dim: Vector2 = desc["dimensioni"]
	var campo := float(desc["campo"])
	# piano: la sponda (primo muro) chiude il campo; si riempie con il suo contorno
	var sponda: PackedVector2Array = desc["muri"][0]["punti"]
	var contorno := PackedVector2Array(sponda)
	var con_piano := _immagini.has("piano_alto")
	if not con_piano:
		n.draw_rect(Rect2(Vector2(-MARGINE, -_bordo_su()), dim + Vector2(2.0 * MARGINE, MARGINE + _bordo_su())), Color(0.1, 0.07, 0.05))
	if con_piano:
		pass
	elif Geometry2D.triangulate_polygon(contorno).size() > 0:
		n.draw_colored_polygon(contorno, C_PIANO)
	else:
		n.draw_rect(Rect2(Vector2.ZERO, dim), C_PIANO)
	# v0.6: fondo dipinto dell'editor (copre tutto il tavolo) e immagini sul piano
	var con_fondo := PittorePezzi.fondo(n, desc)
	for de in desc.get("decorazioni", []):
		if bool(de.get("da_flasher", false)) and _flasher_vivi_attivi():
			continue                      # F1b: con lo script vero il flasher si disegna dal vivo (flasher_vivi)
		if not bool(de.get("sopra", false)) and not giocattolo(de):
			PittorePezzi.decorazione(n, de, desc)
	# v0.8: luce ambientale colorata sul piano
	PittorePezzi.ambiente_sul_piano(n, desc)
	# piastrelle di pietra lavica (leggere, solo per dare misura al piano)
	if not con_piano and not con_fondo:
		for y in range(40, int(dim.y), 80):
			n.draw_line(Vector2(0, y), Vector2(campo, y), C_PIANO_2, 1.0)
	# corsia di lancio
	var lx := float(desc["lancio"]["corsia_x"])
	if not _cotta:                        # v0.34: con la grafica cotta la corsia è già nel fondo
		n.draw_rect(Rect2(lx, 300, dim.x - lx, dim.y - 300), Color(0.12, 0.12, 0.14))
	# zona dei livelli rialzati (Palco): ombra + piano
	for k in desc.get("livelli", {}):
		var z: Dictionary = desc["livelli"][k]
		if z.has("da_piano"):
			continue                      # piano rialzato dell'editor: disegnato dal PittorePezzi (sotto)
		var zona := PackedVector2Array(z["zona"])
		var ombra := PackedVector2Array()
		for p in zona:
			ombra.append(p + Vector2(6, 9))
		n.draw_colored_polygon(ombra, Color(0, 0, 0, 0.45))
		if not elementi.get("piano", []).any(func(e): return e["id"] == "livello_%d" % k or e["id"] == "palco"):
			n.draw_colored_polygon(zona, C_PALCO)
			n.draw_polyline(_chiudi(zona), C_PALCO.lightened(0.5), 2.0, true)
			_scritta(n, str(z.get("nome", "")), _centro(zona) + Vector2(0, 40), 11, Color(1, 1, 1, 0.45))
	# kickback e sensori delle corsie (solo un segno chiaro)
	var kbs = desc.get("kickback", [])
	for kb in (kbs if kbs is Array else [kbs]):
		PittorePezzi.disegna(n, "kickback", kb, desc)
	# campi del tavolo v2 (23/11): pozzo di gravità (anelli che si stringono) e magnete (disco con bobina)
	for cp in desc.get("campi", []):
		if bool(cp.get("solo_fisica", false)):
			continue                      # v0.35: magnete di un tavolo VPX: si vede già nella grafica cotta
		var c: Vector2 = cp["pos"]
		var r: float = cp["raggio"]
		if cp["tipo"] == "pozzo":
			for k in 4:
				var rr := r * (1.0 - k * 0.22)
				n.draw_arc(c, rr, 0, TAU, 48, Color(0.3, 0.55, 1.0, 0.18 + k * 0.1), 2.0, true)
			n.draw_circle(c, r * 0.3, Color(0.05, 0.1, 0.3, 0.8))
		else:
			n.draw_circle(c, r * 0.55, Color(0.25, 0.08, 0.3))
			for k in 3:
				n.draw_arc(c, r * (0.25 + k * 0.12), 0, TAU, 32, Color(1.0, 0.45, 1.0, 0.5), 1.5, true)
	# Pinball Editor 2D: NASTRI a terra (corsie larghe semi-3D: fondo, pareti in luce e in ombra)
	for nn in desc.get("nastri", []):
		if not CurveEditor.nastro_alto(nn):
			CurveEditor.disegna_nastro(n, nn, func(q): return q, 1.0)
	# muri (sponda, guide, orbite): legno, metallo, gomma
	for m in desc["muri"]:
		if m.has("da_nastro") or m.has("da_piano"):
			continue                      # pareti dei nastri e bordi dei piani: già disegnati in semi-3D
		if int(m.get("livello", 0)) == 1 and not desc.has("piani"):
			var st: Dictionary = m.duplicate()
			st["colore"] = m.get("colore", Color(0.95, 0.75, 0.5))
			PittorePezzi.disegna(n, "muri", st, desc)
		else:
			PittorePezzi.disegna(n, "muri", m, desc)
	# v0.9: piani rialzati dell'editor (sopra il tavolo, sotto i pezzi che ci stanno sopra)
	for pr in desc.get("piani", []):
		PittorePezzi.disegna(n, "piani", pr, desc)
	# (fionde: strato sempre acceso, vedi _disegna_accesi)
	for b in desc["bumper"]:
		if int(b.get("livello", 0)) == 1 and not desc.has("piani"):
			continue                      # (Palco: disegnato sopra il dipinto del Palco, in _disegna_buche)
		# (il centro lo disegna la regia luci: cappello che si accende, vedi _crea_cappelli)
		PittorePezzi.disegna(n, "bumper", b, desc, Transform2D.IDENTITY, {"senza_centro": true})
	# Bilancia (pallina prigioniera): canale e fermo
	for c in desc.get("captive", []):
		var fe: Array = c["fermo"]
		n.draw_line(fe[0], fe[1], C_METALLO, 4.0, true)
		_scritta(n, str(c.get("nome", "")), Vector2(c["casa"]) + Vector2(0, 30), 9, Color(C_CREMA, 0.7))
	# elastici: paletti di gomma (anello chiaro sul perno cromato)
	for e in desc.get("elastici", []):
		PittorePezzi.disegna(n, "elastici", e, desc)
	# fermo palette (gomma alla base) e perni
	for pa in desc["palette"]:
		if not Cotto.ha(pa):
			n.draw_circle(pa["perno"], 6.0, Color(0.3, 0.3, 0.33))

# ================================================================ strato sempre acceso: fionde e palette
## Ogni fotogramma (le palette si muovono): immagini pronte, 1 disegno per fionda, 2 per paletta (ombra + immagine).
func _disegna_accesi(n: Node2D) -> void:
	# Pinball Editor 2D: gomme dei tratti-fionda dei muri. Quando scatta, la gomma si TENDE verso il muro e torna
	# (la «gomma che si muove», come la fionda di VPE: due pose, 70-120 ms)
	for m in desc["muri"]:
		var tratti: Array = m.get("fionde_tratti", [])
		if tratti.is_empty() or PittorePezzi.solo_fisica(m):
			continue
		var tira: Array = []
		for k in tratti.size():
			tira.append(tira_tratto(_flash, str(m.get("id", "muro")), k))
		PittorePezzi.gomme_tratti(n, m, PittorePezzi.piatto(m, desc), tira)
	for f in desc["fionde"]:
		if PittorePezzi.solo_fisica(f):
			continue
		var tex: Texture2D = _pronte.get(f["id"])
		if tex:
			var r := _riquadro_fionda(f)
			n.draw_texture_rect(tex, r, false)
		elif _cotte.has(f["id"]):
			var fl := clampf(float(_flash.get(f["id"], 0.0)) / 0.12, 0.0, 1.0)
			n.draw_texture_rect(_cotte[f["id"]][0], _cotte[f["id"]][1], false, Color(1, 1, 1).lerp(Color(1.3, 1.3, 1.3), fl))
		else:
			PittorePezzi.disegna(n, "fionde", f, desc, Transform2D.IDENTITY, {"flash": clampf(float(_flash.get(f["id"], 0.0)) / 0.12, 0.0, 1.0) * 0.7})
	for id in tavolo.palette:
		var pa: Node2D = tavolo.palette[id]
		var info: Dictionary = pa.get_meta("info")
		var lung := float(info["lunghezza"])
		var verso := float(info["verso"])
		var sp := float(info.get("spessore", 11.6))
		if not _forme_palette.has(id):
			_forme_palette[id] = _forma_paletta(lung * verso, sp)
		var dati := _dati_pezzo("palette", id)
		if Cotto.mossa(dati):
			# v0.35 (D-030): una sola immagine della paletta a riposo, girata sul perno vero
			Cotto.disegna_mossa(n, desc, dati, pa.rotation - Cotto.rot_riposo(desc, verso, info))
			n.draw_set_transform_matrix(Transform2D.IDENTITY)
			continue
		if Cotto.ha(dati):
			# v0.34: paletta cotta: l'immagine della posizione giusta (0 = a riposo, 1 = alzata)
			Cotto.disegna(n, desc, dati, Cotto.f_paletta(desc, verso, pa.rotation, info))
			n.draw_set_transform_matrix(Transform2D.IDENTITY)
			continue
		var piatta := PittorePezzi.piatto(dati, desc)
		if not piatta:
			PittorePezzi.ombra_paletta(n, pa.transform, lung * verso, sp, pa.transform.get_rotation(), PittorePezzi.altezza("palette", dati))
		var tex: Texture2D = _pronte.get("paletta" if lung > 50.0 else "paletta_mini")
		if tex:
			n.draw_set_transform_matrix(pa.transform * Transform2D(0.0, Vector2(verso, 1.0), 0.0, Vector2.ZERO))
			n.draw_texture_rect(tex, _riquadro_paletta(lung, sp), false)
		else:
			n.draw_set_transform_matrix(pa.transform)
			PittorePezzi.bordo_paletta(n, dati, desc, lung * verso, sp, "sotto")
			if not PittorePezzi.sostituisce(dati):
				PittorePezzi.paletta(n, lung * verso, sp, PittorePezzi.colore("palette", dati, desc), piatta, pa.transform.get_rotation(), PittorePezzi.altezza("palette", dati))
			PittorePezzi.bordo_paletta(n, dati, desc, lung * verso, sp, "sopra")
			PittorePezzi.immagine_paletta(n, dati, desc, pa.transform, lung * verso, pa.transform.get_rotation(), piatta, PittorePezzi.altezza("palette", dati))
		n.draw_set_transform_matrix(Transform2D.IDENTITY)

## Dati del pezzo con quell'id nella descrizione del tavolo ({} se non c'è).
func _dati_pezzo(chiave: String, id: String) -> Dictionary:
	for e in desc.get(chiave, []):
		if str(e.get("id", "")) == id:
			return e
	return {}

func _forma_paletta(L: float, sp: float) -> PackedVector2Array:
	var punta := sp * 0.6
	return Geometry2D.convex_hull(PackedVector2Array([Vector2(0, -sp), Vector2(0, sp), Vector2(-sp * signf(L), 0),
		Vector2(L, -punta), Vector2(L, punta), Vector2(L + punta * signf(L), 0)]))

func _riquadro_paletta(lung: float, sp: float) -> Rect2:
	return Rect2(Vector2(-sp - 1.0, -sp - 1.0), Vector2(lung + sp * 1.6 + 2.0, sp * 2.0 + 2.0))

## Paletta (per l'immagine pronta, verso destra): corpo rosso, contorno bianco, striscia chiara, perno.
func _disegna_paletta(n: Node2D, L: float, sp: float) -> void:
	var forma := _forma_paletta(L, sp)
	n.draw_colored_polygon(forma, C_ROSSO)
	n.draw_polyline(_chiudi(forma), Color(1, 1, 1, 0.95), 2.2 if sp > 9.0 else 1.6, true)
	n.draw_line(Vector2(sp * 0.3 * signf(L), -sp * 0.3), Vector2(L * 0.82, -sp * 0.16), Color(1, 0.75, 0.75, 0.7), 1.6, true)
	n.draw_circle(Vector2.ZERO, sp * 0.4, Color(0.95, 0.95, 0.95))
	n.draw_circle(Vector2.ZERO, sp * 0.18, Color(0.55, 0.56, 0.6))

func _riquadro_fionda(f: Dictionary) -> Rect2:
	var r := Rect2(f["punti"][0], Vector2.ZERO)
	for q in f["punti"]:
		r = r.expand(q)
	return Rect2(r.position - Vector2(6, 6), r.size + Vector2(14, 16))

	# azzurra tutto intorno e sulla faccia che spara (la «molla»), 3 paletti cromati agli angoli
func _disegna_fionda(n: Node2D, f: Dictionary) -> void:
	if true:
		var pts := PackedVector2Array(f["punti"])
		var ombra := PackedVector2Array()
		for q in pts:
			ombra.append(q + Vector2(3, 5))
		n.draw_colored_polygon(ombra, Color(0, 0, 0, 0.35))
		n.draw_polyline(_chiudi(pts), C_AZZURRO.darkened(0.3), 7.0, true)
		n.draw_polyline(_chiudi(pts), C_AZZURRO, 5.0, true)
		var dentro := PackedVector2Array()
		var cen := _centro(pts)
		for q in pts:
			dentro.append(cen + (q - cen) * 0.72)
		n.draw_colored_polygon(dentro, C_ROSSO)
		n.draw_polyline(_chiudi(dentro), Color(1, 1, 1, 0.9), 1.5, true)
		n.draw_line(pts[0], pts[pts.size() - 1], C_AZZURRO.lightened(0.35), 6.5, true)
		n.draw_line(pts[0], pts[pts.size() - 1], Color(1, 1, 1, 0.55), 1.4, true)
		for q in pts:
			n.draw_circle(q, 3.6, Color(0.08, 0.08, 0.1))
			n.draw_circle(q, 2.6, C_METALLO)
			n.draw_circle(q + Vector2(-0.7, -0.7), 1.0, Color(1, 1, 1, 0.9))

# ================================================================ disegno: parti che cambiano
## v0.32 BARRA MOBILE: barra di metallo che ruota sulla cerniera (si apre in ~0,12 s, si chiude in ~0,2 s).
var _ang_porte := {}                    # id -> frazione d'apertura disegnata (0 chiusa … 1 aperta)
func _barra_mobile(n: Node2D, p: Dictionary) -> void:
	var pts: Array = p["punti"]
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[pts.size() - 1]
	if str(p.get("cerniera", "inizio")) == "fine":
		var tmp := a
		a = b
		b = tmp
	var aperta: bool = tavolo.porte_aperte.get(p["id"], false)
	var f := move_toward(float(_ang_porte.get(p["id"], 1.0 if aperta else 0.0)), 1.0 if aperta else 0.0, 0.14 if aperta else 0.08)
	_ang_porte[p["id"]] = f
	# verso d'apertura: «sinistra»/«destra» guardando da inizio a fine (la cerniera scambiata non lo cambia)
	var inizio_fine: Vector2 = Vector2(pts[pts.size() - 1]) - Vector2(pts[0])
	var sx := inizio_fine.normalized().orthogonal()
	var giro := deg_to_rad(float(p.get("angolo_apertura", 75.0))) * f
	var dir := b - a
	var s1 := dir.rotated(giro)
	var s2 := dir.rotated(-giro)
	var punta := a + (s1 if (s1 - dir).dot(sx) * (1.0 if str(p.get("verso_apertura", "sinistra")) == "sinistra" else -1.0) >= 0.0 else s2)
	var col: Color = p.get("colore", C_METALLO) if p.get("colore") is Color else C_METALLO
	n.draw_line(a + Vector2(1.5, 2.5), punta + Vector2(1.5, 2.5), Color(0, 0, 0, 0.35), 6.0, true)
	n.draw_line(a, punta, Color(0.2, 0.21, 0.24), 6.0, true)
	n.draw_line(a, punta, col, 4.0, true)
	n.draw_line(a + Vector2(-0.6, -0.9), punta + Vector2(-0.6, -0.9), Color(1, 1, 1, 0.55), 1.2, true)
	n.draw_circle(a, 5.0, Color(0.12, 0.12, 0.14))
	n.draw_circle(a, 3.0, Color(0.95, 0.8, 0.35))
	n.draw_circle(punta, 2.5, Color(0.2, 0.21, 0.24))

func _disegna_dinamico(n: Node2D) -> void:

	# bersagli (abbattibili: giù = solo un segno sul piano)
	for b in desc["bersagli"]:
		# R10C: bersaglio INVISIBILE (in VPX `visible: false` con `collidable`): la pallina lo sente e manda l'evento,
		# ma in partita non si vede (prima si sarebbe disegnato lo stesso).
		if PittorePezzi.invisibile(b):
			continue
		var giu: bool = tavolo.bersagli_giu.get(b["id"], false)
		if Cotto.ha(b) and not PittorePezzi.solo_fisica(b) and not _pronte.has("bersaglio"):
			# 0.37 (PERF-006): bersaglio con le immagini cotte: niente colori da calcolare, solo l'immagine giusta
			var lb := 1.0 + 0.35 * clampf(lampo(b["id"]), 0.0, 1.0)
			if Cotto.disegna(n, desc, b, 1.0 if giu else 0.0, Transform2D.IDENTITY, Color(lb, lb, lb)):
				n.draw_set_transform_matrix(Transform2D.IDENTITY)
				continue
		var col: Color = PittorePezzi.colore("bersagli", b, desc)
		# bersaglio da colpire secondo le regole (come nel 3D): 1 = acceso, 2 = lampeggia forte
		match int(regia.luci_regole.get(b["id"], 0)):
			1:
				col = col.lightened(0.45)
			2:
				col = col.lightened(0.6) if fmod(_t * 4.0, 1.0) < 0.55 else col.darkened(0.3)
		if _pronte.has("bersaglio"):
			_bersaglio(n, b["pos"], b["dim"], float(b.get("angolo", 0.0)), col, giu, lampo(b["id"]))
		else:
			PittorePezzi.disegna(n, "bersagli", b, desc, Transform2D.IDENTITY, {"col": col, "giu": giu, "flash": lampo(b["id"])})
	# v0.7: cancelletti (la lamina si alza per 0,4 s quando la pallina passa)
	for cg in desc.get("cancelli", []):
		# 02/12: col motore VPX l'apertura è quella vera del cancelletto (angolo), non un tempo dall'ultimo passaggio
		var ap: float = float(tavolo.cancello_apertura[cg["id"]]) if tavolo.cancello_apertura.has(cg["id"]) \
			else clampf(1.0 - (tavolo.t_gioco - float(tavolo.cancelli_t.get(cg["id"], -9.0))) / 0.4, 0.0, 1.0)
		PittorePezzi.disegna(n, "cancelli", cg, desc, Transform2D.IDENTITY, {"apertura": ap})
	# rollover con le immagini cotte (il filo che si abbassa quando passa la pallina)
	for sn in desc.get("sensori", []):
		if Cotto.ha(sn) and (sn["cotto"] as Dictionary).has("limite"):
			Cotto.disegna(n, desc, sn, float(_trigger_f.get(sn["id"], 1.0)))
			n.draw_set_transform_matrix(Transform2D.IDENTITY)
	for id in tavolo.mobili:
		var corpo: Node2D = tavolo.mobili[id]
		var info: Dictionary = corpo.get_meta("info")
		var px := corpo.position.x
		var verso := signf(px - float(_mobili_x.get(id, px))) if absf(px - float(_mobili_x.get(id, px))) > 0.01 else float(_mobili_verso.get(id, 1.0))
		_mobili_verso[id] = verso
		_mobili_x[id] = px
		if not tavolo.mobile_visibile(id):
			continue
		_rett(n, corpo.position, Vector2(info["dim"]), corpo.rotation, C_CREMA)
	# porte (saracinesca del castello, sipario del Palco): chiuse = barra piena
	for p in desc["porte"]:
		if not PittorePezzi.porta_visibile(p, desc):
			continue                  # G6-F: porta di un tavolo cotto: la sua forma è già nel fondo
		var pts: Array = p["punti"]
		if p["id"] == "perno":
			# perno centrale retrattile: alzato = paletto acceso, abbassato = solo il foro
			var cp: Vector2 = (Vector2(pts[0]) + Vector2(pts[1])) * 0.5
			if tavolo.porte_aperte.get("perno", true):
				n.draw_circle(cp, 5.0, Color(0.1, 0.1, 0.12))
			else:
				n.draw_circle(cp + Vector2(2, 3), 8.0, Color(0, 0, 0, 0.4))
				n.draw_circle(cp, 8.0, C_AZZURRO)
				n.draw_circle(cp, 4.0, Color(1, 1, 1))
			continue
		if str(p.get("stile", "porta")) == "barra":
			_barra_mobile(n, p)
			continue
		if tavolo.porte_aperte.get(p["id"], false):
			n.draw_line(pts[0], pts[1], Color(1, 0.3, 0.3, 0.25), 2.0)
		else:
			n.draw_line(pts[0], pts[1], Color(0.85, 0.1, 0.1), 6.0, true)
	# v0.15: deviatori sul piano (lama di metallo cromato sul suo perno)
	for la in desc.get("lame", []):
		var pp: Vector2 = la["perno"]
		var ang := float(la.get("angolo_b" if tavolo.lame_in_b.get(la["id"], false) else "angolo_a", 0.0))
		var punta := pp + Vector2(float(la.get("lunghezza", 55.0)), 0).rotated(ang)
		n.draw_line(pp + Vector2(1.5, 2.5), punta + Vector2(1.5, 2.5), Color(0, 0, 0, 0.35), 5.0, true)
		n.draw_line(pp, punta, Color(0.25, 0.27, 0.3), 5.0, true)
		n.draw_line(pp, punta, C_METALLO, 3.2, true)
		n.draw_line(pp + Vector2(-0.6, -0.8), punta + Vector2(-0.6, -0.8), Color(1, 1, 1, 0.6), 1.0, true)
		n.draw_circle(pp, 4.5, Color(0.15, 0.15, 0.17))
		n.draw_circle(pp, 2.6, Color(0.95, 0.8, 0.35))
	# Bilancia: la pallina prigioniera
	for cid in tavolo.captive:
		var cb: Node2D = tavolo.captive[cid]
		_pallina_in(n, cb.position, 13.5, Color(0.85, 0.72, 0.4))
	# (palette: strato sempre acceso, vedi _disegna_accesi)
	# molla di lancio
	var lp: Vector2 = desc["lancio"]["pos"]
	if Cotto.ha(desc["lancio"]):
		Cotto.disegna(n, desc, desc["lancio"], tavolo.carica)     # v0.34: molla cotta
		n.draw_set_transform_matrix(Transform2D.IDENTITY)
	if not Cotto.ha(desc["lancio"]):
		var y0 := lp.y + 15.0 + tavolo.carica * 25.0
		var fondo_m := float(desc["dimensioni"].y) - 2.0
		n.draw_line(Vector2(lp.x, y0 + 7), Vector2(lp.x, fondo_m), C_METALLO, 3.0)
		var spire := 7
		var a0 := y0 + 9.0
		var passo := (fondo_m - a0) / float(spire * 2)
		var molla := PackedVector2Array()
		for i in spire * 2 + 1:
			molla.append(Vector2(lp.x + (7.0 if i % 2 == 0 else -7.0), a0 + passo * i))
		n.draw_polyline(molla, C_AZZURRO, 2.5, true)
		n.draw_rect(Rect2(lp.x - 10, y0, 20, 8), C_ROSSO)
		n.draw_rect(Rect2(lp.x - 10, y0, 20, 2.5), Color(1, 0.6, 0.6))
	# palline sul piano (sotto le rampe). Quelle chiuse nella prigione si vedono nei posti dell'immagine del castello,
	var chiuse := {}
	if not _posti_prigione.is_empty():
		for pid in tavolo.prigionieri:
			var lista: Array = tavolo.prigionieri[pid]
			for i in lista.size():
				if is_instance_valid(lista[i]) and i < _posti_prigione.size():
					chiuse[lista[i]] = _posti_prigione[i]
	var r_chiusa := float(elementi.get("posti_prigione", {}).get("raggio_pallina", 4.6))
	for b in chiuse:
		_pallina_in(n, chiuse[b], r_chiusa, Color(0.85, 0.86, 0.9))
	for b in tavolo.palline:
		if is_instance_valid(b) and not b.nascosta and not b.sul_binario() and not chiuse.has(b):
			if _palline_vpx != null and b.quota_vpx >= 0.0:
				# solo l'ombra: la pallina è nel suo livello. R1a: l'ombra segue la visibilità della pallina (stessa formula dello
				# shader): sotto l'apron, dove la pallina è nascosta, non resta il cerchio scuro a tradirla. R7: sotto una plastica
				# trasparente l'ombra si vede come la pallina (alfa = trasparenza/254), sotto la parte solida sparisce.
				var vis := 1.0
				if _quota_img != null:
					var q3 := quote_mappa_in(b.global_position)
					vis = visibilita_pallina_vpx(q3.x, b.quota_vpx + b.raggio_vpx, q3.y, q3.z)
				if vis > 0.02:
					n.draw_circle(b.global_position + Vector2(1.5, 2.5), 13.5, Color(0, 0, 0, 0.3 * vis))
			else:
				_pallina_in(n, b.global_position + _su(maxf(0.0, b.altezza - b.quota)), 13.5 * (1.0 + b.quota / 300.0), Color(0.85, 0.86, 0.9))

## sponde rialzate, staffe cromate con le viti, lamiera d'imbocco e ombra sul piano (più lontana dove la rampa è alta:
## Disegnate UNA volta (nodo fisso): costo zero a ogni fotogramma.
func _disegna_rampe(n: Node2D) -> void:
	# v0.6: immagini «sopra i pezzi»
	for de in desc.get("decorazioni", []):
		if bool(de.get("da_flasher", false)) and _flasher_vivi_attivi():
			continue                      # F1b: con lo script vero il flasher si disegna dal vivo (flasher_vivi)
		if bool(de.get("sopra", false)) and not giocattolo(de):
			PittorePezzi.decorazione(n, de, desc)
	# Pinball Editor 2D: i nastri SOLLEVATI si disegnano qui (sopra le palline del piano), con ombra e fianchi
	for nn in desc.get("nastri", []):
		if CurveEditor.nastro_alto(nn):
			CurveEditor.disegna_nastro(n, nn, func(q): return q, 1.0)
	# v0.30: con gli incroci la rampa che passa sopra si disegna dopo quella che passa sotto
	var rampe_in_ordine: Array = desc["rampe"]
	if desc.get("ordine_rampe") is Array:
		var per_id := {}
		for ra0 in desc["rampe"]:
			per_id[str(ra0.get("id", ""))] = ra0
		rampe_in_ordine = []
		for id0 in desc["ordine_rampe"]:
			if per_id.has(str(id0)):
				rampe_in_ordine.append(per_id[str(id0)])
				per_id.erase(str(id0))
		rampe_in_ordine.append_array(per_id.values())
	for ra in rampe_in_ordine:
		if ra.has("da_nastro") or PittorePezzi.solo_fisica(ra):
			continue
		if PittorePezzi.ha_immagine(ra):
			PittorePezzi.disegna_immagine(n, ra, desc, PittorePezzi.ancora("rampe", ra, desc))
			if PittorePezzi.sostituisce(ra):
				continue
		var col: Color = _colore_rampa.get(ra["id"], C_AZZURRO)
		var grezzi: Array = []
		for p in (ra["punti_gioco"] if ra.get("punti_gioco") is Array and not ra["punti_gioco"].is_empty() else ra["punti"]):
			grezzi.append(_v3(p))
		var pts: Array = Binario.levigato(grezzi)
		var c := PackedVector2Array()
		var nor := PackedVector2Array()
		var z := PackedFloat32Array()
		for i in pts.size():
			var prima: Vector3 = pts[maxi(i - 1, 0)]
			var dopo: Vector3 = pts[mini(i + 1, pts.size() - 1)]
			var d := Vector2(dopo.x - prima.x, dopo.y - prima.y).normalized()
			# v0.5: vista inclinata come i pezzi: la rampa alta si vede più su (l'ombra resta sul piano, sotto)
			c.append(Vector2(pts[i].x, pts[i].y) + PittorePezzi.su(maxf(float(pts[i].z), 0.0)))
			nor.append(Vector2(-d.y, d.x))
			z.append(maxf(float(pts[i].z), 0.0))
		var filo: bool = ra.get("stile", "") == "filo"
		var m := 19.0
		# ombra sul piano
		var om_sx := PackedVector2Array()
		var om_dx := PackedVector2Array()
		for i in c.size():
			var off := Vector2(2.0 + z[i] * 0.09, 3.0 + z[i] * 0.14) - PittorePezzi.su(z[i])
			om_sx.append(c[i] + nor[i] * m + off)
			om_dx.append(c[i] - nor[i] * m + off)
		if filo:
			# ombra morbida dei fili sul piano (due passate: larga e chiara, stretta e più scura)
			for o in [om_sx, om_dx]:
				n.draw_polyline(o, Color(0, 0, 0, 0.10), 6.0, true)
				n.draw_polyline(o, Color(0, 0, 0, 0.20), 2.4, true)
			_binario_cromato(n, c, nor, m, col)
			continue
		_striscia(n, om_sx, om_dx, Color(0, 0, 0, 0.22))
		var sx := PackedVector2Array()
		var dx := PackedVector2Array()
		var sx_in := PackedVector2Array()
		var dx_in := PackedVector2Array()
		for i in c.size():
			sx.append(c[i] + nor[i] * m)
			dx.append(c[i] - nor[i] * m)
			sx_in.append(c[i] + nor[i] * (m - 4.0))
			dx_in.append(c[i] - nor[i] * (m - 4.0))
		# fondo di plastica trasparente (le palline sotto si vedono) e riflesso lungo il centro
		_striscia(n, sx, dx, Color(col, 0.34))
		var rifl := PackedVector2Array()
		for i in c.size():
			rifl.append(c[i] + nor[i] * m * 0.35 * signf(nor[i].dot(Vector2(-0.6, -0.8)) + 0.001))
		n.draw_polyline(rifl, Color(1, 1, 1, 0.1), 6.0, true)
		# 24/11: frecce sul fondo (opzione della rampa, come il nastro)
		if bool(ra.get("frecce", false)):
			var accf := 0.0
			for i in range(1, c.size()):
				accf += c[i].distance_to(c[i - 1])
				if accf >= 70.0:
					accf = 0.0
					var dz := (c[i] - c[i - 1]).normalized()
					var lat := Vector2(-dz.y, dz.x) * 7.0
					n.draw_colored_polygon(PackedVector2Array([c[i] + dz * 8.0, c[i] - dz * 5.0 + lat, c[i] - dz * 5.0 - lat]), Color(1, 1, 1, 0.8))
		# sponde rialzate: plastica piena, bordo scuro fuori, filo di luce dentro
		_striscia(n, sx, sx_in, Color(col.darkened(0.05), 0.88))
		_striscia(n, dx_in, dx, Color(col.darkened(0.25), 0.88))
		n.draw_polyline(sx, Color(col.darkened(0.6), 0.9), 1.2, true)
		n.draw_polyline(dx, Color(col.darkened(0.6), 0.9), 1.2, true)
		n.draw_polyline(sx_in, Color(1, 1, 1, 0.55), 0.9, true)
		n.draw_polyline(dx_in, Color(1, 1, 1, 0.3), 0.9, true)
		# staffe cromate a traverso con 2 viti, ogni ~70 mm dove la rampa è sollevata
		var lung := 0.0
		var prossima := 45.0
		for i in range(1, c.size()):
			lung += c[i].distance_to(c[i - 1])
			if lung >= prossima and z[i] > 12.0:
				prossima = lung + 70.0
				var a: Vector2 = c[i] + nor[i] * (m + 2.5)
				var b: Vector2 = c[i] - nor[i] * (m + 2.5)
				n.draw_line(a, b, Color(0.05, 0.05, 0.07, 0.9), 3.6, true)
				n.draw_line(a, b, C_METALLO, 2.2, true)
				n.draw_line(a + Vector2(-0.4, -0.4), b + Vector2(-0.4, -0.4), Color(1, 1, 1, 0.6), 0.7, true)
				for v in [a.lerp(b, 0.06), a.lerp(b, 0.94)]:
					n.draw_circle(v, 1.6, Color(0.15, 0.15, 0.17))
					n.draw_circle(v + Vector2(-0.3, -0.3), 0.8, Color(0.95, 0.95, 1.0))
		# 24/11: imbocco più largo (opzione della rampa): due lamiere a invito che si stringono in 30 mm, come nel motore
		if ra.has("invito") and z[0] < 2.0 and c.size() > 1:
			var inv := float(ra["invito"])
			var acc_i := 0.0
			var k_i := 1
			while k_i < c.size() - 1 and acc_i + c[k_i].distance_to(c[k_i - 1]) < 30.0:
				acc_i += c[k_i].distance_to(c[k_i - 1])
				k_i += 1
			for lato in [1.0, -1.0]:
				var a_i: Vector2 = c[0] + nor[0] * inv * lato
				var b_i: Vector2 = c[k_i] + nor[k_i] * m * lato
				n.draw_line(a_i, b_i, Color(0.05, 0.05, 0.07, 0.9), 3.4, true)
				n.draw_line(a_i, b_i, C_METALLO, 2.0, true)
		# lamiera d'imbocco cromata dove la rampa parte dal piano
		if z[0] < 2.0 and c.size() > 1:
			var d0 := (c[1] - c[0]).normalized()
			var q := PackedVector2Array([c[0] + nor[0] * m - d0 * 9.0, c[0] - nor[0] * m - d0 * 9.0,
				c[0] - nor[0] * (m - 2.0) + d0 * 7.0, c[0] + nor[0] * (m - 2.0) + d0 * 7.0])
			n.draw_colored_polygon(q, Color(0.36, 0.38, 0.42))
			n.draw_line(q[0], q[1], Color(0.92, 0.93, 0.96), 1.6, true)
			n.draw_polyline(_chiudi(q), Color(0.05, 0.05, 0.07, 0.9), 1.0, true)
		_scritta(n, str(ra.get("nome", "")).to_upper(), c[0] + Vector2(0, 26), 8, Color(1, 1, 1, 0.75))
	# staffe cromate e perno degli spinner (fissi: nello strato delle rampe; la piastra che gira è a parte)
	for sp in desc["spinner"]:
		if Cotto.ha(sp):
			continue                      # v0.34: spinner cotto: tutto nell'immagine che gira (strato sopra)
		if not PittorePezzi.sostituisce(sp):
			PittorePezzi.spinner(n, sp, PittorePezzi.colore("spinner", sp, desc), PittorePezzi.piatto(sp, desc), Transform2D.IDENTITY, false, PittorePezzi.altezza("spinner", sp))
		PittorePezzi.disegna_immagine(n, sp, desc, PittorePezzi.ancora("spinner", sp, desc))

## sottili e lucidi, niente contorni neri, poche
## staffe trasversali ben distanziate (ogni 64 mm, più una all'inizio e una alla fine) con le viti alle punte.
## Il colore della rampa tinge appena le staffe. Disegnato una volta sola (strato fisso).
func _binario_cromato(n: Node2D, c: PackedVector2Array, nor: PackedVector2Array, m: float, col: Color) -> void:
	if c.size() < 2:
		return
	var luce_dir := Vector2(-0.6, -0.8)
	var acciaio := Color(0.66, 0.68, 0.72)
	var bordo := Color(0.18, 0.19, 0.22, 0.55)
	# staffe: dove cadono lungo il binario (prima e ultima comprese)
	var lung_tot := 0.0
	for i in range(1, c.size()):
		lung_tot += c[i].distance_to(c[i - 1])
	var passi := maxi(1, int(round(lung_tot / 64.0)))
	var passo := lung_tot / float(passi)
	var dove: Array = [0]
	var acc := 0.0
	var prossima := passo
	for i in range(1, c.size()):
		acc += c[i].distance_to(c[i - 1])
		if acc >= prossima - 0.5 and i < c.size() - 1:
			dove.append(i)
			prossima += passo
	dove.append(c.size() - 1)
	# 1) fili sotto la pallina (più bassi: più scuri e sottili), poi staffe, poi sponde sopra
	_filo_acciaio(n, c, nor, 0.0, 1.9, acciaio.darkened(0.22), bordo, luce_dir)
	var staffa := acciaio.lerp(col, 0.18).darkened(0.08)
	for i in dove:
		var a: Vector2 = c[i] + nor[i] * m * 1.16
		var b: Vector2 = c[i] - nor[i] * m * 1.16
		n.draw_line(a, b, bordo, 3.6, true)
		n.draw_line(a, b, staffa, 2.6, true)
		n.draw_line(a + Vector2(0, -0.5), b + Vector2(0, -0.5), Color(1, 1, 1, 0.45), 0.8, true)
		for v in [a, b]:
			n.draw_circle(v, 2.1, bordo)
			n.draw_circle(v, 1.6, staffa.lightened(0.15))
			n.draw_circle(v + Vector2(-0.4, -0.4), 0.6, Color(1, 1, 1, 0.8))
	_filo_acciaio(n, c, nor, m, 2.3, acciaio, bordo, luce_dir)
	_filo_acciaio(n, c, nor, -m, 2.3, acciaio, bordo, luce_dir)

## Un filo d'acciaio a distanza `off` dal centro: bordo leggero, corpo, riflesso dal lato della luce.
func _filo_acciaio(n: Node2D, c: PackedVector2Array, nor: PackedVector2Array, off: float, sp: float, corpo: Color, bordo: Color, luce_dir: Vector2) -> void:
	var f := PackedVector2Array()
	var luce := PackedVector2Array()
	for i in c.size():
		f.append(c[i] + nor[i] * off)
		var verso := signf(nor[i].dot(luce_dir) + 0.001)
		luce.append(c[i] + nor[i] * (off + verso * sp * 0.22))
	n.draw_polyline(f, bordo, sp + 1.0, true)
	n.draw_polyline(f, corpo, sp, true)
	n.draw_polyline(luce, Color(1, 1, 1, 0.85), sp * 0.38, true)

## Striscia piena tra due bordi (un poligono; se si incrocia nei tornanti, un quadrilatero per tratto).
func _striscia(n: Node2D, a: PackedVector2Array, b: PackedVector2Array, col: Color) -> void:
	var poli := PackedVector2Array(a)
	var r := b.duplicate()
	r.reverse()
	poli.append_array(r)
	if Geometry2D.triangulate_polygon(poli).size() > 0:
		n.draw_colored_polygon(poli, col)
	else:
		# quadrilateri disegnati senza triangolazione (nei tornanti stretti un quadrilatero può essere storto)
		var cc := PackedColorArray([col, col, col, col])
		for k in a.size() - 1:
			n.draw_primitive(PackedVector2Array([a[k], a[k + 1], b[k + 1], b[k]]), cc, PackedVector2Array())

## 02/12 — PALLINA DEL MOTORE VPX CON LA QUOTA. Livello sopra tutti i pezzi «sopra» (cotto_sopra, rampe, immagini alte): la pallina si vede
## SEMPRE, tranne nei punti dove la mappa delle quote (importata dalla cottura) dice che il pezzo visibile sta più in alto della sua cima:
## sotto un disco, una rampa, una plastica.
## più MARGINE_PALLINA, e oltre quella il pezzo la nasconde DEL TUTTO — prima c'era una sfumatura di 6 unità attorno a «cima + 10»,
## così l'apron del fondo (quota 60, standard di VPX) contro la pallina sul piano (cima 50) dava alpha 0,41: una pallina
## semitrasparente su tutta la fascia dell'apron. La sfumatura ora è larga FASCIA_PALLINA (1 unità = mezzo passo della mappa):
## serve solo a non avere il bordo seghettato, non a decidere.
const SHADER_PALLINA := """
shader_type canvas_item;
uniform sampler2D quota : filter_linear;
uniform vec2 dim_mm = vec2(514.0, 1142.0);
uniform float unita = 2.0;
uniform float margine = 2.0;
uniform float fascia = 1.0;
varying vec2 pos_mm;
varying float cima;
void vertex() {
	pos_mm = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	cima = COLOR.r * 512.0;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float h = texture(quota, pos_mm / dim_mm).r * 255.0 * unita;
	float soglia = cima + margine;
	COLOR = vec4(c.rgb, c.a * (1.0 - smoothstep(soglia - fascia * 0.5, soglia + fascia * 0.5, h)));
}
"""
## R7 (05/12/2026) — PALLINA SOTTO LE PLASTICHE TRASPARENTI. Con la cottura nuova la mappa delle quote ha TRE dati per punto:
## R = quota del primo pezzo visibile (come prima), G = quota della parte SOLIDA sotto (distanza_opaca.bin), B = trasparenza
## (255 = sopra la parte solida non c'è niente; 1..254 = plastiche trasparenti, valore = (1 − opacità) × 254, es. 76 = 30 %;
## 0 = coperto da qualcosa che non è una plastica nota). Regola, la stessa di VPX e la stessa ombra:
##  - pallina sotto la parte solida (cima + margine < G) → nascosta (come oggi);
##  - pallina fra la parte solida e la plastica (G ≤ cima + margine < R) → alfa = B/254 (si vede ATTRAVERSO la plastica);
##  - pallina sopra tutto → visibile.
## Dove B = 255 le due quote coincidono e la formula ridà esattamente la regola di oggi (un solo termine): i tavoli senza la
## chiave «trasparenza» usano lo shader di sopra, identico a prima.
const SHADER_PALLINA_PLASTICHE := """
shader_type canvas_item;
uniform sampler2D quota : filter_linear;
uniform vec2 dim_mm = vec2(514.0, 1142.0);
uniform float unita = 2.0;
uniform float margine = 2.0;
uniform float fascia = 1.0;
varying vec2 pos_mm;
varying float cima;
void vertex() {
	pos_mm = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	cima = COLOR.r * 512.0;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 m = texture(quota, pos_mm / dim_mm).rgb;
	float h = m.r * 255.0 * unita;        // primo pezzo visibile (plastica compresa)
	float ho = m.g * 255.0 * unita;       // parte solida sotto
	float visto = clamp(m.b * 255.0 / 254.0, 0.0, 1.0);   // 1 = niente sopra la parte solida
	float soglia = cima + margine;
	float s_op = smoothstep(soglia - fascia * 0.5, soglia + fascia * 0.5, ho);
	float s_tr = smoothstep(soglia - fascia * 0.5, soglia + fascia * 0.5, h);
	COLOR = vec4(c.rgb, c.a * (1.0 - s_op) * (1.0 - s_tr * (1.0 - visto)));
}
"""
## R1a: di quanto la quota del pezzo visibile deve superare la cima della pallina per nasconderla (unità VPX). La mappa è
## quantizzata a 2 unità (un byte = 2 unità VPX): 2 unità di tolleranza bastano a non nascondere la pallina per arrotondamento
## quando il pezzo arriva giusto alla sua cima (un muro alto quanto la pallina).
const MARGINE_PALLINA := 2.0
## R1a: larghezza della sfumatura del bordo (unità VPX). Serve solo a non avere un bordo seghettato: 1 unità = mezzo passo
## della mappa, cioè il minimo che il filtro lineare della mappa può distinguere.
const FASCIA_PALLINA := 1.0
var _palline_vpx: Node2D = null
var _quota_img: Image = null          # R1a: la mappa delle quote come immagine, per l'ombra e per le prove (stessa formula dello shader)

## R1a/R7: quanto si vede una pallina del motore VPX che sta a cima `cima` (unità VPX) dove il pezzo visibile ha quota
## `quota_pezzo`. È la STESSA formula dello shader («soglia = cima + margine», sfumatura FASCIA_PALLINA): 0 = nascosta del tutto,
## 1 = visibile. Una superficie più alta della cima oltre il margine la nasconde del tutto, mai a metà.
## R7: se si danno anche `quota_opaca` (parte solida sotto) e `trasparenza` (byte 0..255 della cottura), vale la regola delle
## plastiche: sotto la parte solida nascosta, fra parte solida e plastica alfa = trasparenza/254, sopra tutto visibile.
## Senza i due dati (quota_opaca < 0 = tavolo di oggi) la formula è esattamente quella di prima.
static func visibilita_pallina_vpx(quota_pezzo: float, cima: float, quota_opaca := -1.0, trasparenza := 255.0) -> float:
	var soglia := cima + MARGINE_PALLINA
	var s_tr := smoothstep(soglia - FASCIA_PALLINA * 0.5, soglia + FASCIA_PALLINA * 0.5, quota_pezzo)
	if quota_opaca < 0.0:
		return 1.0 - s_tr
	var s_op := smoothstep(soglia - FASCIA_PALLINA * 0.5, soglia + FASCIA_PALLINA * 0.5, quota_opaca)
	return (1.0 - s_op) * (1.0 - s_tr * (1.0 - clampf(trasparenza / 254.0, 0.0, 1.0)))

## R1a: la quota del pezzo visibile in un punto del tavolo (mm), letta dalla mappa cotto_quota come fa lo shader; -1 se non c'è.
func quota_mappa_in(p: Vector2) -> float:
	if _quota_img == null:
		return -1.0
	var dim: Vector2 = desc.get("dimensioni", Vector2(514, 1142))
	var x := clampi(int(p.x / dim.x * _quota_img.get_width()), 0, _quota_img.get_width() - 1)
	var y := clampi(int(p.y / dim.y * _quota_img.get_height()), 0, _quota_img.get_height() - 1)
	return _quota_img.get_pixel(x, y).r * 255.0 * float(desc["quota_mappa"].get("unita", 2.0))

## R7: le tre quote di un punto del tavolo, lette dalla stessa mappa come fa lo shader: x = primo pezzo visibile (unità VPX),
## y = parte solida sotto, z = trasparenza (byte 0..255; 255 = niente sopra la parte solida). Sui tavoli di oggi, senza le
## mappe delle plastiche, y = x e z = 255 (regola identica a prima). Zero se la mappa non c'è.
func quote_mappa_in(p: Vector2) -> Vector3:
	if _quota_img == null:
		return Vector3.ZERO
	var dim: Vector2 = desc.get("dimensioni", Vector2(514, 1142))
	var x := clampi(int(p.x / dim.x * _quota_img.get_width()), 0, _quota_img.get_width() - 1)
	var y := clampi(int(p.y / dim.y * _quota_img.get_height()), 0, _quota_img.get_height() - 1)
	var c := _quota_img.get_pixel(x, y)
	var u := float(desc["quota_mappa"].get("unita", 2.0))
	var q := c.r * 255.0 * u
	if desc.get("trasparenza_mappa") is Dictionary:
		return Vector3(q, c.g * 255.0 * u, c.b * 255.0)
	return Vector3(q, q, 255.0)

func _crea_palline_vpx() -> void:
	if not tavolo is TavoloVPX or (tavolo as TavoloVPX).fisica == null or _tex_pallina == null or not desc.get("quota_mappa") is Dictionary:
		return
	var tq := PittorePezzi.texture(desc, "cotto_quota")
	if tq == null:
		return
	_quota_img = tq.get_image()
	var sh := Shader.new()
	# R7: con le mappe delle plastiche la stessa immagine ha tre dati per punto (R quota, G parte solida, B trasparenza) e lo
	# shader legge tutti e tre; senza, resta lo shader di sempre (stesse prestazioni, stesso risultato)
	sh.code = SHADER_PALLINA_PLASTICHE if desc.get("trasparenza_mappa") is Dictionary else SHADER_PALLINA
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("quota", tq)
	mat.set_shader_parameter("dim_mm", Vector2(desc["dimensioni"]))
	mat.set_shader_parameter("unita", float(desc["quota_mappa"].get("unita", 2.0)))
	# R1a: il margine non viene più dal dato cotto (era 10 unità: con la sfumatura di 6 rendeva la pallina fantasma sotto l'apron)
	mat.set_shader_parameter("margine", MARGINE_PALLINA)
	mat.set_shader_parameter("fascia", FASCIA_PALLINA)
	_palline_vpx = _nodo(_disegna_palline_vpx)
	_palline_vpx.material = mat

func _disegna_palline_vpx(n: Node2D) -> void:
	for b in tavolo.palline:
		if not is_instance_valid(b) or b.nascosta or b.quota_vpx < 0.0:
			continue
		var r := 13.5
		# la cima della pallina (quota del centro + raggio) viaggia nel colore, 0..512 unità in 0..1
		n.draw_texture_rect(_tex_pallina, Rect2(b.global_position - Vector2(r, r), Vector2(r, r) * 2.0), false,
			Color(clampf((b.quota_vpx + b.raggio_vpx) / 512.0, 0.0, 1.0), 0.0, 0.0, 1.0))

func _disegna_sopra(n: Node2D) -> void:
	# palline sulle rampe: più grandi quanto più sono in alto (si vede che passano sopra)
	for b in tavolo.palline:
		if is_instance_valid(b) and not b.nascosta and b.sul_binario():
			# v0.5: la pallina in alto si vede più su (stessa vista inclinata dei pezzi e delle rampe)
			_pallina_in(n, b.global_position + _su(b.altezza), 13.5 * (1.0 + b.altezza * 0.004 + b.quota / 300.0), Color(0.92, 0.93, 0.96))
	# spinner (22/11 sera): la piastra che gira è un'immagine pronta (faccia rossa davanti, azzurra dietro),
	# schiacciata quando è di taglio: 1 disegno per spinner. Staffe e perno sono nello strato delle rampe.
	for sp in desc["spinner"]:
		if Cotto.mossa(sp):
			# v0.35 (D-030): la piastra piatta, schiacciata di traverso all'asse mentre gira
			Cotto.disegna_mossa(n, desc, sp, float(_spinner_ang.get(sp["id"], 0.0)))
			n.draw_set_transform_matrix(Transform2D.IDENTITY)
			continue
		if Cotto.ha(sp):
			# v0.34: spinner cotto: l'immagine del suo angolo (24 per giro)
			Cotto.disegna(n, desc, sp, float(_spinner_ang.get(sp["id"], 0.0)) / TAU)
			n.draw_set_transform_matrix(Transform2D.IDENTITY)
			continue
		if PittorePezzi.sostituisce(sp):
			continue                      # spinner con la sua immagine al posto del disegno (strato delle rampe)
		var a: float = _spinner_ang.get(sp["id"], 0.0)
		var lw: float = float(sp["larghezza"]) * 0.5
		var ca := cos(a)
		var spess := 1.2 + 9.0 * absf(ca)
		var tex: Texture2D = _pronte.get("spinner_rosso" if ca >= 0.0 else "spinner_azzurro")
		n.draw_set_transform(PittorePezzi.cima_spinner(sp, desc), float(sp.get("angolo", 0.0)))
		var r := Rect2(Vector2(-lw - 1.0, -spess * 0.5 - 1.0), Vector2(lw * 2.0 + 2.0, spess + 2.0))
		var luce := Color.WHITE.darkened(0.25 * (1.0 - absf(ca)))
		if tex:
			n.draw_texture_rect(tex, r, false, luce)
		else:
			var cs := PittorePezzi.colore("spinner", sp, desc)
			PittorePezzi.piastra_spinner(n, r, cs if ca >= 0.0 else cs.darkened(0.35), PittorePezzi.piatto(sp, desc))
		n.draw_set_transform(Vector2.ZERO)

func _disegna_lampi(n: Node2D) -> void:
	for l in _lampi:
		var k: float = l[3] / l[4]
		var r: float = l[2] * (1.2 - 0.2 * k)
		var c: Color = l[1]
		c.a = k * 0.8 * regia.intensita
		n.draw_texture_rect(_sfumata, Rect2(l[0] - Vector2(r, r), Vector2(r, r) * 2.0), false, c)

# ================================================================ pezzi disegnati (22/11 sera: niente più rettangoli)
## (giù) resta solo la fessura nel piano. Colpito: un lampo bianco.
## A ogni fotogramma: la faccia pronta (bianca) colorata col colore del gruppo; 1 disegno (2 con l'ombra).
func _bersaglio(n: Node2D, c: Vector2, dim: Vector2, ang: float, col: Color, giu: bool, flash: float) -> void:
	n.draw_set_transform(c, ang)
	var r := Rect2(-dim * 0.5 - Vector2(1, 1), dim + Vector2(2, 2))
	var tex: Texture2D = _pronte.get("bersaglio_giu" if giu else "bersaglio")
	if tex:
		if not giu:
			n.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.4))
		n.draw_texture_rect(tex, r, false, col.lerp(Color.WHITE, flash * 0.7))
	else:
		_faccia_bersaglio(n, giu, r, col)
	n.draw_set_transform(Vector2.ZERO)

## Faccia di un bersaglio (per l'immagine pronta: bianca, il colore lo dà il gioco): plastica con riflesso in alto,
## bordo scuro, bollino. Abbattuto: la fessura nel piano.
func _faccia_bersaglio(n: Node2D, giu: bool, r := Rect2(-12, -5, 24, 10), col := Color.WHITE) -> void:
	if giu:
		n.draw_rect(r, Color(0.02, 0.02, 0.03, 0.9))
		n.draw_rect(r, Color(col, 0.6), false, 1.0)
		return
	n.draw_rect(r, col)
	n.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.35)), Color(1, 1, 1, 0.45))
	n.draw_rect(r, col.darkened(0.6), false, 1.0)
	n.draw_circle(r.get_center() + Vector2(0, r.size.y * 0.1), minf(r.size.y * 0.25, 3.0), Color(1, 1, 1, 0.85))

## Piastra di uno spinner (per le immagini pronte): faccia colorata, striscia bianca, bordo scuro e filo di luce.
func _faccia_spinner(n: Node2D, col: Color, r := Rect2(-18, -6, 36, 12)) -> void:
	n.draw_rect(r, col)
	n.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.38), Vector2(r.size.x, r.size.y * 0.24)), Color(1, 1, 1, 0.85))
	n.draw_rect(r, Color(0.05, 0.05, 0.07, 0.9), false, 1.0)
	n.draw_line(r.position + Vector2(1, 1), r.position + Vector2(r.size.x - 1, 1), Color(1, 1, 1, 0.5), 0.8)

# ================================================================ aiuti
## v0.34: quanto sale (sullo schermo) una cosa alta h mm: con la grafica cotta la vista è dall'alto vero, non sale.
func _su(h: float) -> Vector2:
	return Vector2.ZERO if _cotta else PittorePezzi.su(h)

func _pallina_in(n: Node2D, p: Vector2, r: float, col: Color) -> void:
	if _tex_pallina:
		# v0.34: pallina con la sua immagine (es. quella cotta da VPX); più chiara o più scura come il colore chiesto
		n.draw_circle(p + Vector2(1.5, 2.5), r, Color(0, 0, 0, 0.3))
		n.draw_texture_rect(_tex_pallina, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color.WHITE.lerp(col, 0.15))
		return
	n.draw_circle(p + Vector2(3, 5), r, Color(0, 0, 0, 0.35))
	n.draw_circle(p, r, col.darkened(0.35))
	n.draw_circle(p - Vector2(r, r) * 0.12, r * 0.8, col)
	n.draw_circle(p - Vector2(r, r) * 0.35, r * 0.28, Color(1, 1, 1, 0.9))

func _rett(n: Node2D, centro: Vector2, dim: Vector2, ang: float, col: Color) -> void:
	n.draw_set_transform(centro, ang)
	n.draw_rect(Rect2(-dim * 0.5, dim), col)
	n.draw_set_transform(Vector2.ZERO)

func _scritta(n: Node2D, testo: String, centro: Vector2, corpo: int, col: Color) -> void:
	# v0.30: senza il font del tavolo (copia pubblica) si usa quello di base di Godot (prima: errore e niente scritta)
	if _font == null:
		_font = ThemeDB.fallback_font
	var w := _font.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x
	n.draw_string(_font, centro - Vector2(w * 0.5, -corpo * 0.35), testo, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo, col)

func _chiudi(pts: PackedVector2Array) -> PackedVector2Array:
	var c := PackedVector2Array(pts)
	if c.size() > 0:
		c.append(c[0])
	return c

func _centro(pts: PackedVector2Array) -> Vector2:
	var s := Vector2.ZERO
	for p in pts:
		s += p
	return s / maxf(1.0, pts.size())

func _v3(p) -> Vector3:
	if p is Vector3:
		return p
	return Vector3(p[0], p[1], p[2] if p.size() > 2 else 0.0)


## D1c7 (18/12/2026): flasher con DMD = true: mostra il DMD del motore (`MotoreVPX.dammi_dmd()`, lo stesso di
## VUPIICS FlasherData::DMD -> flasher.cpp 1218-1246 che prende DefaultDmdUri se lo script non dà un frame) con la
## formula dello shader DMD di VUPIICS (dmd_vivo.gdshader). Colore/riga: flasher.cpp 1105 e 1236-1240:
##   color = convertColor(Color, alpha * IntensityScale / 100) = (tinta sRGB->lineare, alfa_piena)
##   dotTint = frame BW_FP32 ? color.rgb : (1,1,1);  brightness = color.w
##   Renderer.cpp 1113-1117: vColor_Intensity.xyz = dotTint * brightness, .w = 0 (BW) / 2 (sRGB),
##   vRes_Alpha_time = (larghezza, altezza, alpha, frame % 2048).
func _mostra_dmd_flasher(f: Dictionary, st, nm: String, prop: Dictionary, al: Array) -> bool:
	if tavolo == null or not tavolo.has_method("script_tavolo"):
		return false
	var st_s = tavolo.script_tavolo()
	if st_s == null or st_s.get("_motore") == null:
		return false
	var d = st_s._motore.call("dammi_dmd")
	if d == null or not (d is Dictionary) or (d as Dictionary).is_empty():
		return false
	if _dmd_vista == null:
		_dmd_vista = DmdVista.new()
	_dmd_vista.aggiorna(d)
	var poly: Polygon2D = f["poly"]
	var mat: ShaderMaterial = f["mat"]
	if mat.shader != SHADER_DMD:
		mat.shader = SHADER_DMD
	var w := float(_dmd_vista.larghezza)
	var h := float(_dmd_vista.altezza)
	# Polygon2D vuole le uv in PIXEL della texture: il quad intero del DMD
	poly.uv = PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)])
	poly.texture = _dmd_vista.texture
	# D1c7c: uniformi come VUPIICS Flasher::Render (flasher.cpp:1236-1241) + SetupDMDRender (Renderer.cpp 1125-1149):
	var ci = st.valore_pezzo(nm, "Color", prop.get("Color", 0xFFFFFF))
	if ci == null:
		ci = 0xFFFFFF
	var col := DmdVista.coloref_a_rgb(int(ci))  # convertColor: componente/255 (flasher.cpp:1105)
	var bright := float(al[0])                    # alfa_piena = Opacity * IntensityScale / 100 = color.w
	var bw: bool = int(d.get("formato", 1)) == 1  # LUM32F (BW_FP32) oppure sRGB
	var dot_tint := col if bw else Color(1, 1, 1) # flasher.cpp:1238
	var prof := clampi(int(st.valore_pezzo(nm, "RenderStyle", prop.get("RenderStyle", 0))), 0, 6) # flasher.cpp:1237
	# SetupDisplayBlend (flasher.cpp:1127-1146): ModulateVsAdd >= 1 -> opaco; AddBlendMode 1 = add (positivo),
	# 2 = absorb (negativo), 0 = alpha normale (0)
	var mva = st.valore_pezzo(nm, "ModulateVsAdd", prop.get("ModulateVsAdd", 0.8999999761581421))
	var mva_v := float(mva) if mva != null else 0.9
	var add_mod := 0.0
	if mva_v < 1.0:
		var ab = st.valore_pezzo(nm, "AddBlendMode", prop.get("AddBlendMode", 0))
		var ab_v := int(ab) if ab != null else 0
		if ab_v != 0:
			var m := clampf(mva_v, 0.0001, 0.9999)
			add_mod = -m if ab_v == 2 else m
	# spazio colore d'uscita: 2 = Reinhard sRGB (schermo 2D di Godot e' sRGB; Renderer.h:169-174)
	DmdVista.imposta_material_dmd(mat, DmdVista.uniformi_dmd(prof, bw, dot_tint, bright, _dmd_vista.larghezza,
		_dmd_vista.altezza, add_mod, 2, Color(1, 1, 1), 0.0, false))
	poly.z_index = 1 if float(f["altezza"]) >= 50.0 else 0
	poly.visible = true
	return true
