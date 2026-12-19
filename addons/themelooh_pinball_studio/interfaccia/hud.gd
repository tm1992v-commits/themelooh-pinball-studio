# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Tabellone semplice e neutro: punti, pallina, record, messaggi, missioni. (La grafica a tema arriva nella Fase 7.)
##
## R12A (09/12/2026): se il tavolo sceglie uno STILE (`desc["tabellone"]["stile"]`, vedi `TabelloneStili`) il tabellone
## si veste con i dati di quello stile (colori, font, posizioni, cornice) e con le modifiche del tavolo sopra lo stile.
## Senza `stile` non cambia NIENTE: resta esattamente il tabellone di sempre. Gli effetti delle cifre (punti, segmenti,
## alone) sono un'immagine preparata solo quando cambia il punteggio: mai disegnata o calcolata a ogni fotogramma.
##
## R13A (10/12/2026): le scritte del tabellone si impaginano con UNA regola per tutti gli stili (`TabelloneImpagina`):
## una riga sotto l'altra con la loro altezza vera più uno spazio minimo, rimpicciolendo il testo piccolo e i messaggi
## quando la fascia non basta, e con le cifre del punteggio che si stringono per non entrare nella zona dei due
## pulsanti rotondi in alto a destra. L'impaginazione si rifà solo quando cambia un testo o la misura dello schermo.
class_name Hud
extends CanvasLayer

## D1c7b (18/12/2026): il DMD del plugin nel tabellone in alto. VUPIICS lo mostra nella finestra DMD a parte con
## `Renderer::RenderBuiltInDisplay` (renderer/Renderer.cpp 1668-1699): `ResURIResolver::GetDisplayState(DefaultDmdUri)`,
## il quad tiene le proporzioni del DMD ed è centrato nella fascia (1678-1685), stile `VPXDMDStyle_Plasma` con
## dispTint=(1,1,1), brightness=1, alpha=1 (1694). Qui si usa la stessa `DmdVista` (texture rifatta solo se cambia
## frame_id) e lo stesso `dmd_vivo.gdshader` dei flasher.
## Valori di stile di VPXDMDStyle_Plasma (= 1, VPXPlugin.h:75-76): il profilo 1 e' «Classic Neon plasma DMD»
## (Settings_properties.inl:783-790): DotTint 0x2D52FF (COLORREF -> R=FF,G=52,B=2D), UnlitDotColor 0x404040,
## DotBrightness 25, DotSize 0.6, DotSharpness 0.90, DiffuseGlow 0.1.
const DMD_SHADER := preload("res://addons/themelooh_pinball_studio/grafica/dmd_vivo.gdshader")
const DmdVista := preload("res://addons/themelooh_pinball_studio/grafica/dmd_vista.gd")
const DMD_PLASMA_TINTA := 0x2D52FF   # Settings_properties.inl:785 (Profile2DotTint, VPXDMDStyle_Plasma)
var _dmd_nodo: TextureRect = null
var _dmd_vista = null
var _dmd_base_pos := Vector2.ZERO
var _dmd_base_dim := Vector2(720.0, 150.0)
## H1 (19/12/2026): chiave delle uniformi già messe nel materiale del DMD (profilo, bw, misure): si rimette solo
## quando cambia (prima si ricreavano dizionario e uniformi a ogni fotogramma).
var _dmd_uniformi := ""
## H1: dati del tavolo che non cambiano in partita, letti una volta sola per tavolo (prima si scorrevano i flasher
var _dmd_tav = null
var _dmd_flasher_dmd := false
var _dmd_st = null
var _dmd_motore = null
const TABELLONE_LARGO := 720.0
const TABELLONE_ALTO := 150.0

## R12A: cornice dello stile, disegnata una volta sola (quando il controllo entra nell'albero).
class Cornice extends Control:
	var colore := Color.WHITE
	var spessore := 4
	var interno := 0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), colore, false, float(spessore))
		if interno > 0:
			var dentro := Vector2.ONE * float(spessore)
			draw_rect(Rect2(dentro, size - dentro * 2.0), Color(colore.r, colore.g, colore.b, 0.6), false, float(interno))

var regole: RegoleBase
## Q1 (18/12/2026): la Vista2D del gioco (main.gd la collega con `collega_vista` dopo `prepara`). Serve a sapere se il
## tavolo si disegna con Play2D (`vista.play2d_vista() != null`): in quel caso la striscia del tabellone non si disegna
## e il DMD del plugin va nel riquadro «schermo.punteggio» della cottura, con la formula «place» di Play2D.cpp 4146-4160.
var vista = null
var _play2d := false
var _punti: Label
var _info: Label
var _titolo: Label
var _sotto: Label
var _missioni: Label
var _obiettivo: Label                 # cosa fare adesso (riga sotto le missioni)
var _msg_fino := 0.0
var _font_titolo: FontFile
var _font_testo: FontFile
var _fps: Label
var _t := 0.0
## H1 (19/12/2026): cronometro per pezzo del fotogramma dell'HUD, acceso SOLO da `--misura_hud` (a misura spenta
## resta un controllo booleano per pezzo). Media su 600 fotogrammi, poi stampa e ricomincia.
const MISURA_FOTOGRAMMI := 600
var _misura := false
var _mis_fotogrammi := 0
var _mis_us := {}
var _mis_max := {}
var _mis_cont := {}
var _mis_rendi := 0
var _mis_retro_cambi := 0
var _mis_dmd_visibile := 0
## v0.21: tabellone regolabile dall'editor (desc["tabellone"]["altezza"], px su 720 di larghezza) e sempre
## CENTRATO sopra il tavolo, anche in una finestra larga del PC. _barra = [nodo, posizione voluta, è_della_barra_alta].
var _barra: Array = []
var _alto := 150.0
var _scritte_in_alto := true
## R12A: stile del tabellone già sommato alle modifiche del tavolo ({} = tabellone di sempre) e i pezzi in più che
## lo stile aggiunge: la riga del record (separata dalla riga della pallina), la cornice e l'immagine delle cifre.
var _stile: Dictionary = {}
var _record: Label = null
var _cornice: Cornice = null
var _punti_img: TextureRect = null
var _effetto_testo := ""
var _effetto_corpo := 0
var _effetti_fatti := 0
var _velo: ColorRect = null
## R13A: come lo stile vuole i pezzi (posizione, misura, font, grandezza, contorno) e dove l'impaginazione li ha
## messi (in px della fascia 720×150). `_impronta_fatta` dice con quali testi è stata fatta l'ultima impaginazione.
var _autore: Dictionary = {}
var _pos_impaginate: Dictionary = {}
var _impronta_fatta := ""
## R13A: quante volte è stata rifatta davvero l'impaginazione (per le prove: non deve crescere a ogni fotogramma).
var impaginazioni := 0
var _corpo_titolo := 40
var _corpo_sotto := 22
var _corpo_punti := 54

## Altezza del tabellone scelta nel tavolo (px, schermo largo 720): 100 piccolo, 150 normale, 190 grande.
static func altezza_di(desc: Dictionary) -> float:
	var tb = desc.get("tabellone", {})
	return clampf(float(tb.get("altezza", 150.0)), 90.0, 220.0) if tb is Dictionary else 150.0

## R8A (03/12): quanto scuro è il velo fra l'immagine di sfondo del tabellone e le scritte (0 = nessun velo,
## 0,9 = quasi nero). Il tavolo può sceglierlo (desc["tabellone"]["velo"]); senza, vale quello di sempre (0,35).
## Serve a garantire la leggibilità di punti e messaggi su una foto di sfondo: le scritte stanno SOPRA il velo.
static func velo_di(desc: Dictionary) -> float:
	var tb = desc.get("tabellone", {})
	return clampf(float(tb.get("velo", 0.35)), 0.0, 0.9) if tb is Dictionary else 0.35

## v0.21: font del menu e del tabellone scelti nell'editor. Valore: "" = predefinito, "sans", "serif",
## oppure il nome di un font importato (desc["font_file"][nome] = file TTF/OTF in base64).
static func font_di(desc: Dictionary, valore: String, predefinito: String) -> Font:
	return TabelloneStili.fonte(desc, valore, predefinito)

func _ready() -> void:
	_misura = Parametri.argomenti.has("misura_hud")

func prepara(r: RegoleBase) -> void:
	_misura = Parametri.argomenti.has("misura_hud")
	regole = r
	# R12A: stile del tabellone scelto dal tavolo ({} = tabellone di sempre, nessuna differenza)
	_stile = TabelloneStili.per_tavolo(regole.tavolo.d)
	var dm = regole.tavolo.d.get("menu", {})
	if not dm is Dictionary:
		dm = {}
	_font_titolo = Hud.font_di(regole.tavolo.d, str(dm.get("font_titolo", "")), "serif")
	_font_testo = Hud.font_di(regole.tavolo.d, str(dm.get("font", "")), "sans")
	_alto = Hud.altezza_di(regole.tavolo.d)
	var cc: Dictionary = regole.tavolo.d.get("colori", {})
	var c1: Color = cc.get("primario", Color(0.86, 0.0, 0.1))
	var c2: Color = cc.get("secondario", Color(0.12, 0.6, 0.92))
	# R8A (03/12): scelte del tavolo per il tabellone, lette una volta sola
	var tb0 = regole.tavolo.d.get("tabellone", {})
	if not tb0 is Dictionary:
		tb0 = {}
	var velo_immagine := Hud.velo_di(regole.tavolo.d)
	# tabellone sottile e trasparente: il tavolo resta a tutto schermo
	var fondo := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var gr := Gradient.new()
	# R8A: colore di sfondo del tabellone di un tavolo VPX senza immagine di backdrop ma con un colore suo
	# (color_backdrop): si tinge la stessa sfumatura di sempre, la forma del tabellone non cambia.
	var cs = tb0.get("colore_fondo")
	# R12A: senza colore scelto dal tavolo, un tabellone con stile usa il colore di sfondo del suo stile
	var csf: Color = cs if cs is Color else (_stile["colori"]["fondo"] if not _stile.is_empty() else Color(0, 0, 0))
	gr.set_color(0, Color(csf.r, csf.g, csf.b, 0.78))
	gr.set_color(1, Color(csf.r, csf.g, csf.b, 0.0))
	gt.gradient = gr
	fondo.texture = gt
	fondo.stretch_mode = TextureRect.STRETCH_SCALE
	fondo.position = Vector2(0, 0)
	fondo.size = Vector2(720, 150)
	var pannello := str(regole.tavolo.d.get("cartella_grafica", "res://addons/themelooh_pinball_studio/grafica/")) + "pannello.png"
	var con_pannello := ResourceLoader.exists(pannello) and not Parametri.senza("grafica")
	if con_pannello:
		fondo.texture = load(pannello)
		fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE      # 1440x300 disegnato a 720x150
		fondo.size = Vector2(720, 150)
	# v0.34 (28/11): immagine propria del tavolo (es. lo schienale .directb2s di VPX): riempie la striscia del tabellone,
	# si vede la fascia scelta («taglio»); un velo scuro tiene leggibili punti e messaggi. Senza: tabellone predefinito.
	var velo: ColorRect = null
	var tex_tb: Texture2D = null
	if str(tb0.get("immagine", "")) != "" and not con_pannello:
		tex_tb = PittorePezzi.texture(regole.tavolo.d, str(tb0["immagine"]))
	if tex_tb:
		var iw := float(tex_tb.get_width())
		var ih := float(tex_tb.get_height())
		var reg := Rect2(0, 0, iw, iw * 150.0 / 720.0)
		if reg.size.y > ih:
			reg.size = Vector2(ih * 720.0 / 150.0, ih)
			reg.position.x = (iw - reg.size.x) * 0.5
		reg.position.y = (ih - reg.size.y) * clampf(float(tb0.get("taglio", 0.5)), 0.0, 1.0)
		var at := AtlasTexture.new()
		at.atlas = tex_tb
		at.region = reg
		fondo.texture = at
		fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fondo.size = Vector2(720, 150)
		# R8A: il velo scuro sta FRA l'immagine e le scritte (che sono aggiunte dopo, quindi sempre sopra) e la sua
		# densità si sceglie per tavolo: con una foto di sfondo serve più velo che con un colore piatto.
		velo = ColorRect.new()
		velo.color = Color(0, 0, 0, velo_immagine)
		velo.size = Vector2(720, 150)
	add_child(fondo)
	prepara_dmd()
	prepara_retro()
	_velo = velo
	if velo:
		add_child(velo)
		_barra.append([velo, velo.position, true])
	if con_pannello:
		_punti = _label(Vector2(57, 19), Vector2(606, 46), 40, c2, _font_testo)
		_info = _label(Vector2(57, 62), Vector2(606, 21), 16, Color(0.92, 0.92, 0.95), _font_testo)
		_missioni = _label(Vector2(57, 82), Vector2(606, 20), 13, Color(0.8, 0.85, 0.95), _font_testo)
		_obiettivo = _label(Vector2(57, 101), Vector2(606, 22), 15, c2.lightened(0.25), _font_testo)
	else:
		_punti = _label(Vector2(0, 4), Vector2(720, 62), 54, c2, _font_testo)
		_info = _label(Vector2(0, 62), Vector2(720, 26), 20, Color(0.92, 0.92, 0.95), _font_testo)
		_missioni = _label(Vector2(0, 88), Vector2(720, 24), 16, Color(0.8, 0.85, 0.95), _font_testo)
		_obiettivo = _label(Vector2(0, 110), Vector2(720, 24), 17, c2.lightened(0.25), _font_testo)
	_titolo = _label(Vector2(0, 420), Vector2(720, 80), 56, c1, _font_titolo)
	_sotto = _label(Vector2(0, 500), Vector2(720, 44), 28, c2, _font_testo)
	for l in [_punti, _info, _missioni, _obiettivo]:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 6)
	_punti.add_theme_color_override("font_outline_color", c1.darkened(0.2))
	_punti.add_theme_constant_override("outline_size", 8)
	_punti.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_punti.add_theme_constant_override("shadow_offset_y", 3)
	for l in [_titolo, _sotto]:
		l.add_theme_color_override("font_outline_color", Color(1, 1, 1))
		l.add_theme_constant_override("outline_size", 10)
	_sotto.add_theme_color_override("font_color", c1.lightened(0.3))
	_titolo.add_theme_color_override("font_shadow_color", c2)
	_titolo.add_theme_constant_override("shadow_offset_x", 3)
	_titolo.add_theme_constant_override("shadow_offset_y", 4)
	# il tabellone, al posto delle righe piccole, come le scritte di un flipper vero. «centro» = come prima.
	var tb = regole.tavolo.d.get("tabellone", {})
	_scritte_in_alto = not (tb is Dictionary and str(tb.get("scritte", "alto")) == "centro")
	if _scritte_in_alto:
		_titolo.position = Vector2(0, 60)
		_titolo.size = Vector2(720, 50)
		_titolo.set_meta("dim_voluta", Vector2(720, 50))
		_sotto.position = Vector2(0, 106)
		_sotto.size = Vector2(720, 30)
		_sotto.set_meta("dim_voluta", Vector2(720, 30))
		_sotto.add_theme_font_size_override("font_size", 22)
		for l in [_titolo, _sotto]:
			l.add_theme_constant_override("outline_size", 6)
		_titolo.add_theme_constant_override("shadow_offset_x", 2)
		_titolo.add_theme_constant_override("shadow_offset_y", 2)
	# R12A: uno stile scelto dal tavolo veste i pezzi qui sopra (posizioni, colori, font, cornice, effetto delle cifre)
	if not _stile.is_empty():
		_applica_stile()
	# R13A: come lo stile vuole i pezzi (prima che l'impaginazione li sposti)
	for l in [_punti, _info, _record, _missioni, _obiettivo, _titolo, _sotto]:
		if l != null:
			_autore[l] = {"pos": l.position, "dim": Vector2(l.get_meta("dim_voluta", l.size)),
				"corpo": l.get_theme_font_size("font_size"),
				"contorno": l.get_theme_constant("outline_size"), "font": l.get_theme_font("font")}
	_corpo_titolo = _autore[_titolo]["corpo"]
	_corpo_sotto = _autore[_sotto]["corpo"]
	_corpo_punti = _autore[_punti]["corpo"]
	var della_barra: Array = [fondo, _punti, _info, _missioni, _obiettivo]
	for n in [_cornice, _punti_img, _record]:
		if n != null:
			della_barra.append(n)
	for n in della_barra:
		_barra.append([n, n.position, true])
	for n in [_titolo, _sotto]:
		_barra.append([n, n.position, _scritte_in_alto])
	get_viewport().size_changed.connect(_sistema)
	_sistema()
	_fps = _label(Vector2(8, 1240), Vector2(200, 30), 20, Color(0.6, 1.0, 0.6), _font_testo)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# H1: la scritta degli FPS si vede solo se accesa nelle impostazioni: da spenta è un nodo nascosto (niente
	# assegnazione di testo a ogni fotogramma)
	_fps.visible = bool(Parametri.valore("sistema", "mostra_fps", false))
	regole.messaggio.connect(_messaggio)
	_impronta_fatta = _impronta()
	# Q1: se la vista è già collegata (collega_vista chiamata prima di prepara) la striscia appena creata si nasconde
	if _play2d:
		_applica_play2d()

# ================================================================ dove va ogni cosa
## Tabellone centrato sullo schermo e grande quanto scelto nell'editor (la vista lascia lo stesso spazio libero).
## R13A: prima si impagina (solo se qualcosa è cambiato), poi si mettono i pezzi al loro posto.
func _sistema() -> void:
	_impagina()
	var largo := get_viewport().get_visible_rect().size.x
	var k := _alto / 150.0
	for b in _barra:
		var n: Control = b[0]
		var voluta: Vector2 = _pos_impaginate.get(n, b[1])
		if b[2]:
			n.scale = Vector2(k, k)
			n.position = voluta * k + Vector2((largo - 720.0 * k) * 0.5, 0)
		else:
			n.position = voluta + Vector2((largo - 720.0) * 0.5, 0)
	if _dmd_nodo != null:
		if _play2d:
			_metti_dmd_play2d()
		else:
			_dmd_nodo.scale = Vector2(k, k)
			_dmd_nodo.position = _dmd_base_pos * k + Vector2((largo - 720.0 * k) * 0.5, 0)
			_dmd_nodo.size = _dmd_base_dim

## R13A: dove comincia la zona dei due pulsanti rotondi (in px della fascia da 720), con le stesse distanze del menu
## (`MenuComune.riserva_pulsanti`). Se i pulsanti cadono fuori dalla fascia, la fascia è tutta libera (720).
func _limite_pulsanti(largo: float, k: float) -> float:
	if k <= 0.0:
		return 720.0
	var fuori := (largo - 720.0 * k) * 0.5
	return clampf((largo - MenuComune.riserva_pulsanti() - fuori) / k, 0.0, 720.0)

## R13A: impagina le scritte del tabellone con la regola generale (`TabelloneImpagina`). Si rifà solo quando cambiano
## i testi, le visibilità o la misura dello schermo: mai a ogni fotogramma.
func _impagina() -> void:
	if _punti == null or _titolo == null:
		return
	var largo := get_viewport().get_visible_rect().size.x
	var k := _alto / 150.0
	# il tabellone di sempre, in partita (senza una scritta grande), non si tocca: resta identico al pixel
	var scritta := _scritte_in_alto and (_titolo.text != "" or _sotto.text != "")
	if _stile.is_empty() and not scritta:
		_pos_impaginate.clear()
		for l in _autore:
			var a: Dictionary = _autore[l]
			l.add_theme_font_size_override("font_size", int(a["corpo"]))
			l.size = Vector2(a["dim"])
		return
	var sp := 0.0 if _stile.is_empty() else float(_stile["cornice"].get("spessore", 0))
	var bordo := maxf(TabelloneImpagina.MARGINE, sp + 2.0)
	var limiti := {
		"sx": TabelloneImpagina.MARGINE,
		"dx": minf(720.0 - TabelloneImpagina.MARGINE, _limite_pulsanti(largo, k) - 2.0),
		"alto": bordo, "basso": 150.0 - bordo,
	}
	var righe: Array = []
	# 1. le cifre del punteggio: il font, oppure il disegno dell'effetto (che sa dire quanto è largo)
	if _punti_img != null:
		var testo_p := RegoleBase.formatta(regole.punti)
		var p_punti: Dictionary = _stile["pezzi"]["punti"]
		var dim_p := Vector2(p_punti["dim"])
		var misura_p := func(c: int) -> Dictionary:
			var d := TabelloneStili.misura_punti(testo_p, _stile, float(c))
			return {"largo": d.x, "sopra": d.y * 0.5, "sotto": d.y * 0.5}
		var m0: Dictionary = misura_p.call(int(p_punti["corpo"]))
		righe.append({"chiave": "punti", "misura": misura_p, "corpo": int(p_punti["corpo"]),
			"corpo_min": TabelloneImpagina.CORPO_MINIMO, "riducibile": false,
			"centro_x": Vector2(p_punti["pos"]).x + dim_p.x * 0.5,
			"y": Vector2(p_punti["pos"]).y + (dim_p.y - float(m0["sopra"]) - float(m0["sotto"])) * 0.5})
	elif _punti.visible:
		righe.append(_riga(_punti, false))
	# 2. le righe piccole (pallina/record, missioni, obiettivo): possono calare se la fascia è piena
	for l in [_info, _record, _missioni, _obiettivo]:
		if l == null or not l.visible or l.text == "":
			continue
		righe.append(_riga(l, true))
	# 3. il messaggio grande e la sua riga sotto (solo quando stanno nella fascia alta)
	if _scritte_in_alto:
		if _titolo.text != "":
			righe.append(_riga(_titolo, true, _corpo_titolo, 2))
		if _sotto.text != "":
			righe.append(_riga(_sotto, true, _corpo_sotto, 2))
	var posto := TabelloneImpagina.sistema(righe, limiti)
	impaginazioni += 1
	_pos_impaginate.clear()
	# le cifre dell'effetto sono un'immagine: si sposta l'immagine, non si tocca il testo
	var e_p: Dictionary = posto.get("punti", {})
	if not e_p.is_empty():
		_corpo_punti = int(e_p["corpo"])
		if _punti_img != null:
			var dim_p2 := Vector2(_stile["pezzi"]["punti"]["dim"])
			_pos_impaginate[_punti_img] = Vector2(float(e_p["centro_x"]),
				float(e_p["inchiostro"].get_center().y)) - dim_p2 * 0.5
	for l in [_punti, _info, _record, _missioni, _obiettivo, _titolo, _sotto]:
		if l == null:
			continue
		var e: Dictionary = posto.get(str(l.get_instance_id()), {})
		if not e.is_empty():
			_metti(l, e)
	# la riga della pallina e quella del record sono lo stesso posto (una delle due è sempre vuota)
	if _record != null:
		if _pos_impaginate.has(_info) and not _pos_impaginate.has(_record):
			_pos_impaginate[_record] = _pos_impaginate[_info]
		elif _pos_impaginate.has(_record) and not _pos_impaginate.has(_info):
			_pos_impaginate[_info] = _pos_impaginate[_record]

## Una riga da impaginare, presa da un'etichetta del tabellone: la sua misura vera (l'inchiostro) e il posto dove
## lo stile la vuole, cioè l'inchiostro centrato nella scatola che lo stile le dà.
func _riga(l: Label, riducibile: bool, corpo_voluto := -1, prima := 0) -> Dictionary:
	var a: Dictionary = _autore.get(l, {})
	if a.is_empty():
		return {}
	var f: Font = a["font"]
	var contorno := int(a["contorno"])
	var corpo := int(a["corpo"]) if corpo_voluto <= 0 else int(corpo_voluto)
	var testo := l.text
	var misura := func(c: int) -> Dictionary:
		return TabelloneImpagina.misura_testo(f, testo, c, contorno)
	var m: Dictionary = misura.call(corpo)
	var pos := Vector2(a["pos"])
	var dim := Vector2(a["dim"])
	# dove lo stile vuole la scritta: la sua scatola, con l'inchiostro centrato dentro
	return {"chiave": str(l.get_instance_id()), "misura": misura, "corpo": corpo,
		"corpo_min": maxi(TabelloneImpagina.CORPO_MINIMO, int(corpo * 0.6)), "riducibile": riducibile,
		"prima": prima if riducibile else 99, "centro_x": pos.x + dim.x * 0.5,
		"y": pos.y + (dim.y - float(m["sopra"]) - float(m["sotto"])) * 0.5}

## Mette un'etichetta dove l'impaginazione ha deciso. La scatola resta quella dello stile (cresce solo se il font non
## ci sta dentro) e si sposta per far cadere l'inchiostro nel posto giusto.
func _metti(l: Label, e: Dictionary) -> void:
	var a: Dictionary = _autore.get(l, {})
	if a.is_empty():
		return
	var f: Font = a["font"]
	var contorno := int(a["contorno"])
	var corpo := int(e["corpo"])
	l.add_theme_font_size_override("font_size", corpo)
	var m := TabelloneImpagina.misura_testo(f, l.text, corpo, contorno)
	var mini := l.get_combined_minimum_size()
	var dim := Vector2(a["dim"])
	var scatola := Vector2(maxf(dim.x, mini.x), maxf(dim.y, mini.y))
	l.size = scatola
	var linea := f.get_height(corpo)
	var ofs := floorf((scatola.y - linea) * 0.5)
	_pos_impaginate[l] = Vector2(float(e["centro_x"]) - scatola.x * 0.5,
		float(e["inchiostro"].position.y) - (ofs + f.get_ascent(corpo) - float(m["sopra"])))

## R13A (per le prove): i riquadri delle scritte come li vede l'occhio — l'inchiostro delle lettere, contorno
## compreso, in px della fascia 720×150 — con la chiave di ogni scritta.
func rettangoli_scritte() -> Dictionary:
	var fuori := _scostamento()
	var k := _alto / 150.0
	var out := {}
	if _punti_img != null:
		var d := TabelloneStili.misura_punti(RegoleBase.formatta(regole.punti), _stile, float(_corpo_punti))
		var dim := Vector2(_stile["pezzi"]["punti"]["dim"])
		out["punti"] = Rect2((Vector2(_punti_img.position) - Vector2(fuori, 0.0)) / k + (dim - d) * 0.5, d)
	elif _punti != null and _punti.visible:
		out["punti"] = _riquadro(_punti, fuori, k)
	var nomi := {_info: "pallina", _record: "record", _missioni: "missioni", _obiettivo: "obiettivo",
		_titolo: "titolo", _sotto: "sotto"}
	for l in nomi:
		if l == null or not l.visible or l.text == "":
			continue
		out[str(nomi[l])] = _riquadro(l, fuori, k)
	return out

## R13A: dov'è (in px della fascia) la zona dei due pulsanti rotondi.
func zona_pulsanti() -> float:
	return _limite_pulsanti(get_viewport().get_visible_rect().size.x, _alto / 150.0)

func _scostamento() -> float:
	return (get_viewport().get_visible_rect().size.x - 720.0 * (_alto / 150.0)) * 0.5

func _riquadro(l: Label, fuori: float, k: float) -> Rect2:
	var a: Dictionary = _autore.get(l, {})
	if a.is_empty():
		return Rect2()
	var f: Font = a["font"]
	var corpo := l.get_theme_font_size("font_size")
	# le LETTERE, senza il contorno: il contorno è un alone, non una scritta
	var m := TabelloneImpagina.misura_testo(f, l.text, corpo, 0)
	var ink := TabelloneImpagina.inchiostro(f, l.text, corpo)
	var pos_loc := (Vector2(l.position) - Vector2(fuori, 0.0)) / k
	var ofs := floorf((l.size.y - f.get_height(corpo)) * 0.5)
	var base := pos_loc.y + ofs + f.get_ascent(corpo)
	var sopra := maxf(0.0, -ink.position.y)
	var sotto := maxf(0.0, ink.end.y)
	return Rect2(Vector2(pos_loc.x + l.size.x * 0.5 - float(m["largo"]) * 0.5, base - sopra),
		Vector2(float(m["largo"]), sopra + sotto))

## R13A: con quali testi è stata fatta l'ultima impaginazione (per non rifarla a ogni fotogramma).
func _impronta() -> String:
	var p := PackedStringArray()
	for l in [_punti, _info, _record, _missioni, _obiettivo, _titolo, _sotto]:
		if l == null:
			p.append("-")
		else:
			p.append("%s|%s" % [l.text, str(l.visible)])
	# il punteggio cambia spesso: con un effetto le cifre sono un'immagine, ma la loro larghezza cambia con le cifre
	p.append(RegoleBase.formatta(regole.punti) if regole != null else "")
	p.append(str(_corpo_titolo))
	p.append(str(_scritte_in_alto))
	p.append(str(get_viewport().get_visible_rect().size.x))
	p.append(str(_alto))
	return "§".join(p)

## R12A: veste il tabellone con lo stile scelto dal tavolo (dati, non codice per stile). Chiamata una volta sola,
## in `prepara`: posizioni, colori, font e cornice si leggono qui, poi cambia solo il testo.
func _applica_stile() -> void:
	var col: Dictionary = _stile["colori"]
	var pz: Dictionary = _stile["pezzi"]
	var fnt: Dictionary = _stile["font"]
	var f_punti := Hud.font_di(regole.tavolo.d, str(fnt.get("punti", "")), "sans")
	var f_testo := Hud.font_di(regole.tavolo.d, str(fnt.get("testo", "")), "sans")
	var f_msg := Hud.font_di(regole.tavolo.d, str(fnt.get("messaggi", "")), "serif")
	if f_testo == null:
		f_testo = Hud.font_di(regole.tavolo.d, "", "sans")
	_font_testo = f_testo
	_font_titolo = f_msg
	_vesti(_punti, pz["punti"], col["punti"], f_punti if f_punti != null else f_testo, col["fondo"])
	_vesti(_info, pz["pallina"], col["testo"], f_testo, col["fondo"])
	_vesti(_missioni, pz["missioni"], col["testo"], f_testo, col["fondo"])
	_vesti(_obiettivo, pz["obiettivo"], col["testo"], f_testo, col["fondo"])
	# il record ha una sua riga (nel tabellone di sempre sta nella stessa riga della pallina)
	_record = _label(Vector2(pz["record"]["pos"]), Vector2(pz["record"]["dim"]), int(pz["record"]["corpo"]),
		col["testo"], f_testo)
	_record.text = ""
	_vesti(_record, pz["record"], col["testo"], f_testo, col["fondo"])
	if _scritte_in_alto:
		_vesti(_titolo, pz["messaggi"], col["messaggi"], f_msg, col["fondo"])
		_vesti(_sotto, pz["sotto"], col["messaggi"].lightened(0.2), f_testo, col["fondo"])
	else:
		# scritte in mezzo al tavolo (come prima): posizione di sempre, colori e font dello stile
		_titolo.add_theme_font_override("font", f_msg)
		_titolo.add_theme_color_override("font_color", col["messaggi"])
		_sotto.add_theme_font_override("font", f_testo)
		_sotto.add_theme_color_override("font_color", col["messaggi"].lightened(0.2))
		_sotto.add_theme_font_size_override("font_size", maxi(6, int(pz["sotto"]["corpo"])))
	var sp := int(_stile["cornice"].get("spessore", 0))
	if sp > 0:
		_cornice = Cornice.new()
		_cornice.colore = col["cornice"]
		_cornice.spessore = sp
		_cornice.interno = int(_stile["cornice"].get("interno", 0))
		_cornice.position = Vector2.ZERO
		_cornice.size = Vector2(720, 150)
		_cornice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_cornice)
		move_child(_cornice, 2 if _velo != null else 1)        # sopra lo sfondo e il velo, sotto le scritte
	if str(_stile["effetto"]) != "nessuno":
		_corpo_punti = int(pz["punti"]["corpo"])
		_punti_img = TextureRect.new()
		_punti_img.position = Vector2(pz["punti"]["pos"])
		_punti_img.size = Vector2(pz["punti"]["dim"])
		_punti_img.stretch_mode = TextureRect.STRETCH_SCALE
		_punti_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_punti_img)
		_punti.visible = false
		_aggiorna_effetto(RegoleBase.formatta(regole.punti))

## Posizione, misura, colore, font e contorno di un pezzo del tabellone: tutto dai dati dello stile.
func _vesti(l: Label, p: Dictionary, col: Color, font: Font, fondo: Color) -> void:
	l.position = Vector2(p.get("pos", Vector2.ZERO))
	l.size = Vector2(p.get("dim", Vector2(720, 24)))
	l.set_meta("dim_voluta", Vector2(p.get("dim", Vector2(720, 24))))
	if font != null:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", maxi(6, int(p.get("corpo", 20))))
	l.add_theme_color_override("font_color", col)
	# contorno e ombra del colore opposto al fondo, così le cifre si leggono su un tabellone scuro e su uno chiaro
	var fuori := Color(1, 1, 1, 0.9) if fondo.get_luminance() > 0.5 else Color(0, 0, 0, 0.85)
	l.add_theme_color_override("font_outline_color", fuori)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_shadow_color", Color(fuori.r, fuori.g, fuori.b, 0.35))
	l.add_theme_constant_override("shadow_offset_y", 2)

## R12A: le cifre del punteggio in un'immagine, rifatta SOLO quando cambia il testo (mai a ogni fotogramma).
## R13A: la grandezza può calare se le cifre non stanno fra il margine sinistro e i pulsanti.
func _aggiorna_effetto(testo: String) -> void:
	if _punti_img == null or (testo == _effetto_testo and _corpo_punti == _effetto_corpo):
		return
	_effetto_testo = testo
	_effetto_corpo = _corpo_punti
	_punti_img.texture = TabelloneStili.immagine_punti(testo, _stile, float(_corpo_punti))
	_effetti_fatti += 1

func _label(pos: Vector2, dim: Vector2, corpo: int, col: Color, font: Font = null) -> Label:
	var l := Label.new()
	if font:
		l.add_theme_font_override("font", font)
	l.position = pos
	l.size = dim
	l.set_meta("dim_voluta", dim)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", corpo)
	l.add_theme_color_override("font_color", col)
	add_child(l)
	return l

## Il titolo si rimpicciolisce se è lungo, così non esce mai dallo schermo. R13A: la grandezza scelta qui è quella
## «voluta»; l'impaginazione può ridurla ancora se la fascia non basta (vedi `_impagina`).
func _imposta_titolo(testo: String) -> void:
	_titolo.text = testo
	var corpo := 40 if _scritte_in_alto else 56
	var limite := 690.0
	if not _stile.is_empty():
		corpo = maxi(10, int(_stile["pezzi"]["messaggi"]["corpo"]))
		limite = float(Vector2(_stile["pezzi"]["messaggi"]["dim"]).x)
	var f: Font = _font_titolo
	if f == null:
		f = _font_testo
	if f == null:
		f = ThemeDB.fallback_font
	while corpo > 26 and f.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x + 2 * 12 > limite:
		corpo -= 2
	if testo != "":
		_corpo_titolo = corpo

func _messaggio(titolo: String, sotto: String, durata: float) -> void:
	_imposta_titolo(titolo)
	_sotto.text = sotto
	_msg_fino = _t + durata

## H1: somma un pezzo del fotogramma (µs) al cronometro di `--misura_hud`.
func _mis_add(nome: String, us: int) -> void:
	_mis_us[nome] = int(_mis_us.get(nome, 0)) + us
	_mis_cont[nome] = int(_mis_cont.get(nome, 0)) + 1
	if us > int(_mis_max.get(nome, 0)):
		_mis_max[nome] = us

## H1: media su 600 fotogrammi di ogni pezzo (ms per fotogramma) e del massimo, più i contatori di lavoro fatto e
## quali nodi dell'HUD sono visibili (per il costo di disegno). Poi ricomincia la finestra di misura.
func _mis_chiudi(us_process: int) -> void:
	_mis_fotogrammi += 1
	_mis_add("TOTALE.process", us_process)
	if _mis_fotogrammi < MISURA_FOTOGRAMMI:
		return
	_mis_fotogrammi = 0
	var n := float(MISURA_FOTOGRAMMI)
	var chiavi: Array = _mis_us.keys()
	chiavi.sort()
	var parti := PackedStringArray()
	for k in chiavi:
		parti.append("%s=%.3f/%.2f" % [str(k), float(_mis_us[k]) / 1000.0 / n, float(_mis_max[k]) / 1000.0])
	var visibili := PackedStringArray()
	var n_vis := 0
	for c in get_children():
		if c is CanvasItem and (c as CanvasItem).visible:
			n_vis += 1
			visibili.append(c.name if c.name != "" else str(c.get_class()))
	var dmd_agg: int = int(_dmd_vista.aggiornamenti) if _dmd_vista != null else 0
	var dmd_sul_posto: int = int(_dmd_vista.aggiornamenti_sul_posto) if _dmd_vista != null else 0
	var rect_dmd := Rect2(_dmd_nodo.position, _dmd_nodo.size) if _dmd_nodo != null else Rect2()
	var finestra := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ZERO
	print("MISURA_HUD fotogrammi=%d [ms/fotogramma media/max] %s | dmd_aggiornamenti=%d (sul_posto=%d) retro_aggiornamenti=%d impaginazioni=%d rendi_backglass=%d retro_cambi=%d dmd_visibile=%d/%d | nodi_visibili=%d/%d [%s] | dmd_riquadro=%s finestra=%s" % [
		MISURA_FOTOGRAMMI, " ".join(parti), dmd_agg, dmd_sul_posto, aggiornamenti_retro, impaginazioni, _mis_rendi, _mis_retro_cambi,
		_mis_dmd_visibile, MISURA_FOTOGRAMMI, n_vis, get_child_count(), ", ".join(visibili), str(rect_dmd), str(finestra)])
	_mis_us.clear()
	_mis_max.clear()
	_mis_cont.clear()
	_mis_rendi = 0
	_mis_retro_cambi = 0
	_mis_dmd_visibile = 0

func _process(delta: float) -> void:
	var us_process := Time.get_ticks_usec() if _misura else 0
	var t := Time.get_ticks_usec() if _misura else 0
	_t += delta
	_aggiorna_play2d()
	if _misura:
		_mis_add("hud.play2d", Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
	_process_dmd()
	if _misura:
		_mis_add("hud.dmd", Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
	_process_retro()
	if _misura:
		_mis_add("hud.retro", Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
	var mostra_fps := bool(Parametri.valore("sistema", "mostra_fps", false))
	if _fps.visible != mostra_fps:
		_fps.visible = mostra_fps
	if mostra_fps:
		_fps.text = "FPS %d" % Engine.get_frames_per_second()
	if _misura:
		_mis_add("hud.fps", Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
	# H1: in Play2D la striscia del tabellone è nascosta (fondo, punteggio, info, missioni, obiettivo, titolo, sotto,
	# record, cornice): niente testo, visibilità, impaginazione né impronta per nodi che non si vedono. Quando si esce
	# da Play2D (se mai succede) il primo fotogramma li rimette in pari.
	if not _play2d:
		# R12A: con un effetto, le cifre sono un'immagine rifatta solo quando il punteggio cambia
		if _punti_img == null:
			_punti.text = RegoleBase.formatta(regole.punti)
		else:
			_aggiorna_effetto(RegoleBase.formatta(regole.punti))
		if _misura:
			_mis_add("hud.punti", Time.get_ticks_usec() - t)
			t = Time.get_ticks_usec()
		if regole.scrive_iniziali():
			# v0.23: iniziali per la classifica (la lettera scelta è tra parentesi)
			var lt := ""
			for i in 3:
				lt += ("[%s]" % regole.iniziali[i]) if i == regole.iniziali_pos else (" %s " % regole.iniziali[i])
			_imposta_titolo(Testi.t("CLASSIFICA!"))
			_sotto.text = lt
			_info.text = Testi.t("palette = lettera · lancio o START = conferma")
			_msg_fino = _t
		elif regole.stato == RegoleBase.ATTESA or regole.stato == RegoleBase.GAME_OVER:
			var riga_record := Testi.t("RECORD  %s") % RegoleBase.formatta(regole.record)
			if _record != null:
				_record.text = riga_record
				_info.text = ""
			else:
				_info.text = riga_record
			if _t > _msg_fino:
				if _titolo.text != regole.titolo:
					_imposta_titolo(regole.titolo)
				# v0.17: scritta dell'attesa in sala scelta nell'editor, alternata a «premi START»
				var scritta := str(RegiaDati.attesa(regole.tavolo.d).get("scritta", "")) if regole.tavolo != null else ""
				if scritta != "" and fmod(_t, 7.0) >= 3.5:
					_sotto.text = scritta
				else:
					_sotto.text = "premi START (Invio)" if fmod(_t, 1.2) < 0.8 else ""
		else:
			var info := Testi.t("PALLINA %d / %d      BONUS x%d") % [regole.pallina, regole.palline_max, regole.moltiplicatore]
			if regole.extra_palline > 0:
				info += "      EXTRA %d" % regole.extra_palline     # 20/11: palline extra da giocare (TIRA ANCORA)
			if _info.text != info:
				_info.text = info
			if _record != null:
				_record.text = ""
			if _t > _msg_fino:
				_imposta_titolo("")
				_sotto.text = ""
		if _misura:
			_mis_add("hud.scritte", Time.get_ticks_usec() - t)
			t = Time.get_ticks_usec()
		if regole.has_method("riga_missioni"):
			_missioni.text = regole.riga_missioni()
		elif "missioni_fatte" in regole:
			var r = regole
			var nomi: Array = r.MISSIONI_BREVI if "MISSIONI_BREVI" in r else r.MISSIONI
			var parti := PackedStringArray()
			for i in nomi.size():
				parti.append(("● " if r.missioni_fatte[i] else "○ ") + nomi[i])
			_missioni.text = "   ".join(parti)
		_obiettivo.text = regole.obiettivo() if regole.has_method("obiettivo") else ""
		if _misura:
			_mis_add("hud.missioni", Time.get_ticks_usec() - t)
			t = Time.get_ticks_usec()
		# mentre c'è una scritta grande, le righe piccole del tabellone lasciano il posto
		var scritta := _scritte_in_alto and (_titolo.text != "" or _sotto.text != "")
		if scritta:
			for l in [_info, _missioni, _obiettivo]:
				l.visible = false
		elif _scritte_in_alto:
			for l in [_info, _missioni, _obiettivo]:
				l.visible = true
		if _record != null:
			_record.visible = _record.text != "" and not scritta
		if _misura:
			_mis_add("hud.visibilita", Time.get_ticks_usec() - t)
			t = Time.get_ticks_usec()
		# R13A: se è cambiato un testo (o una visibilità) si rifà l'impaginazione, altrimenti niente
		var imp := _impronta()
		if _misura:
			_mis_add("hud.impronta", Time.get_ticks_usec() - t)
			t = Time.get_ticks_usec()
		if imp != _impronta_fatta:
			_impronta_fatta = imp
			_sistema()
		if _misura:
			_mis_add("hud.sistema", Time.get_ticks_usec() - t)
	if _misura:
		_mis_chiudi(Time.get_ticks_usec() - us_process)


## D1c7b: quando il tabellone mostra il DMD del plugin. Vero se il tavolo ha lo script vero acceso, c'è un fotogramma
## (dammi_dmd() non vuoto) e NESSUN flasher DMD del tavolo lo mostra gia' (in VUPIICS un flasher DMD prende
## DefaultDmdUri, flasher.cpp:1230).
static func mostra_dmd_in_tabellone(fotogramma, flasher_dmd: bool, script_vero: bool) -> bool:
	return script_vero and not flasher_dmd and fotogramma is Dictionary and not (fotogramma as Dictionary).is_empty()

## D1c7b: riquadro del DMD nella fascia, stesse proporzioni e centro di Renderer.cpp:1678-1683.
static func riquadro_dmd(w_dmd: float, h_dmd: float, largo: float, alto: float) -> Rect2:
	var qw := largo
	var qh := qw * h_dmd / w_dmd
	if qh > alto:
		qh = alto
		qw = qh * w_dmd / h_dmd
	return Rect2(0.5 * (largo - qw), 0.5 * (alto - qh), qw, qh)

# ================================================================ Q1 (18/12/2026): Play2D a tutta finestra
## Collega la Vista2D del gioco (main.gd la chiama dopo `prepara`). Da qui l'HUD sa se il tavolo si disegna con Play2D.
func collega_vista(v) -> void:
	vista = v
	_aggiorna_play2d()

## Q1: vero se il tavolo si disegna con Play2D (Vista2D ha creato una Play2DVista).
func in_play2d() -> bool:
	return vista != null and vista.play2d_vista() != null

func _aggiorna_play2d() -> void:
	var ora := in_play2d()
	if ora == _play2d:
		return
	_play2d = ora
	_applica_play2d()

## Q1: in Play2D la striscia del tabellone di TPS (sfondo, velo, punteggio, nome, messaggi, cornice, cifre) non si
## disegna: il disegno occupa tutta la finestra e il DMD sta nel riquadro della cottura. I pulsanti (visuale, menu) e i
## menu stanno fuori dall'HUD e restano. Fuori da Play2D tutto come prima.
func _applica_play2d() -> void:
	for b in _barra:
		var n: Control = b[0]
		n.visible = not _play2d
	if _record != null:
		_record.visible = (not _play2d) and _record.text != ""
	# Q2: fuori da Play2D il backglass del plugin non ha riquadro (in VUPIICS le finestre ancillari esistono solo lì)
	if _retro_nodo != null and not _play2d:
		_retro_nodo.visible = false

## Q1: riquadro del DMD in Play2D, stessa formula «place» di Play2D.cpp 4146-4160:
##   left = (1 - fit_x) * 0,5;  top = (1 - fit_y) * 0,5;
##   pos  = ((left + rc[0] * fit_x) * cw, (top + rc[1] * fit_y) * ch);
##   size = (rc[2] * fit_x * cw, rc[3] * fit_y * ch);
## rc = schermo.punteggio (parti 0..1 dello schermo), cw/ch = finestra, fit_x/fit_y = Play2DVista dopo `adatta_a`.
static func riquadro_play2d(rc: Array, fit_x: float, fit_y: float, finestra: Vector2) -> Rect2:
	var left := (1.0 - fit_x) * 0.5
	var top := (1.0 - fit_y) * 0.5
	return Rect2(Vector2((left + float(rc[0]) * fit_x) * finestra.x,
		(top + float(rc[1]) * fit_y) * finestra.y),
		Vector2(float(rc[2]) * fit_x * finestra.x, float(rc[3]) * fit_y * finestra.y))

## Q1: il riquadro della cottura (vuoto se il tavolo non è in Play2D o la cottura non ha schermo.punteggio).
func riquadro_dmd_play2d() -> Rect2:
	if vista == null or not is_inside_tree():
		return Rect2()
	var pv = vista.play2d_vista()
	if pv == null or pv.dati == null or not bool(pv.dati.ha_schermo_punteggio):
		return Rect2()
	return Hud.riquadro_play2d(pv.dati.schermo_punteggio, float(pv.fit_x), float(pv.fit_y),
		get_viewport().get_visible_rect().size)

func _ha_riquadro_punteggio() -> bool:
	if vista == null:
		return false
	var pv = vista.play2d_vista()
	return pv != null and pv.dati != null and bool(pv.dati.ha_schermo_punteggio)

## Q1: mette il DMD nel riquadro della cottura (posizione e misura in pixel della finestra, nessun k del tabellone).
func _metti_dmd_play2d() -> void:
	if _dmd_nodo == null:
		return
	var r := riquadro_dmd_play2d()
	_dmd_base_pos = r.position
	_dmd_base_dim = r.size
	_dmd_nodo.position = r.position
	_dmd_nodo.size = r.size
	_dmd_nodo.scale = Vector2.ONE

func prepara_dmd() -> void:
	if _dmd_nodo != null:
		return
	_dmd_nodo = TextureRect.new()
	_dmd_nodo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dmd_nodo.stretch_mode = TextureRect.STRETCH_SCALE
	_dmd_nodo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_dmd_nodo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = DMD_SHADER
	_dmd_nodo.material = mat
	_dmd_nodo.visible = false
	add_child(_dmd_nodo)
	move_child(_dmd_nodo, 0)
	if _dmd_nodo.get_parent() == self:
		move_child(_dmd_nodo, 1 if get_child_count() > 1 else 0)
	_dmd_nodo.size = _dmd_base_dim

## D1c7b: mostra (o nasconde) il fotogramma nel tabellone. true se lo sta mostrando.
func aggiorna_dmd(fotogramma: Dictionary, mostra: bool) -> bool:
	if _dmd_nodo == null:
		prepara_dmd()
	if not mostra or fotogramma.is_empty():
		_dmd_nodo.visible = false
		return false
	if _dmd_vista == null:
		_dmd_vista = DmdVista.new()
	var t := Time.get_ticks_usec() if _misura else 0
	var aggiornata: bool = _dmd_vista.aggiorna(fotogramma)
	if _misura:
		_mis_add("dmd.texture", Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
	if not aggiornata and _dmd_vista.texture == null:
		_dmd_nodo.visible = false
		return false
	if _play2d:
		_metti_dmd_play2d()
		if _dmd_base_dim.x <= 0.0 or _dmd_base_dim.y <= 0.0:
			_dmd_nodo.visible = false
			return false
	else:
		var r := riquadro_dmd(float(_dmd_vista.larghezza), float(_dmd_vista.altezza), TABELLONE_LARGO, TABELLONE_ALTO)
		_dmd_base_pos = r.position
		_dmd_base_dim = r.size
		_dmd_nodo.position = r.position
		_dmd_nodo.size = r.size
		_dmd_nodo.scale = Vector2.ONE
	if _misura:
		_mis_add("dmd.riquadro", Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
	if _dmd_nodo.texture != _dmd_vista.texture:
		_dmd_nodo.texture = _dmd_vista.texture
	var mat: ShaderMaterial = _dmd_nodo.material
	var bw: bool = _dmd_vista.formato == 1
	# H1: le uniformi dipendono solo da (profilo, bw, misure): si rimettono solo quando cambia la chiave
	var chiave := "%s|%d|%d" % [str(bw), _dmd_vista.larghezza, _dmd_vista.altezza]
	if chiave != _dmd_uniformi:
		_dmd_uniformi = chiave
		# D1c7c: uniformi come Renderer::RenderBuiltInDisplay (Renderer.cpp:1694: VPXDMDStyle_Plasma = profilo 1,
		# dispTint=(1,1,1), brightness=1, alpha=1, niente vetro) -> SetupDMDRender (Renderer.cpp:1125-1149).
		# Profilo 1 = Profile2 «Classic Neon plasma DMD» (Settings_properties.inl:783-790): vedi DmdVista.PROFILI_DMD.
		DmdVista.imposta_material_dmd(mat, DmdVista.uniformi_dmd(1, bw, Color(1, 1, 1), 1.0,
			_dmd_vista.larghezza, _dmd_vista.altezza, 0.0, 2, Color(1, 1, 1), 0.0, false))
	if _misura:
		_mis_add("dmd.uniformi", Time.get_ticks_usec() - t)
	_dmd_nodo.visible = true
	return true

## D1c7b: ogni fotogramma legge il DMD del motore (se il tavolo ha lo script vero) e decide se il tabellone lo mostra.
func _process_dmd() -> void:
	if Engine.is_editor_hint() or regole == null:
		return
	var tm := Time.get_ticks_usec() if _misura else 0
	var tav = regole.tavolo
	if tav == null:
		aggiorna_dmd({}, false)
		return
	if tav != _dmd_tav:
		# tavolo nuovo (o primo fotogramma): si legge una volta sola quali flasher vivi mostrano il DMD
		_dmd_tav = tav
		_dmd_st = null
		_dmd_motore = null
		_dmd_flasher_dmd = false
		var desc: Dictionary = tav.d if tav.get("d") is Dictionary else {}
		if desc.get("flasher_vivi") is Array:
			for f in desc["flasher_vivi"]:
				if f is Dictionary and (f.get("proprieta", {}) as Dictionary).get("DMD", false):
					_dmd_flasher_dmd = true
					break
	var script_vero: bool = tav.has_method("script_vero_acceso") and tav.script_vero_acceso()
	if _dmd_motore == null and script_vero and tav.has_method("script_tavolo"):
		var st0 = tav.script_tavolo()
		if st0 != null:
			var m0 = st0.get("_motore")
			if m0 != null:
				_dmd_st = st0
				_dmd_motore = m0
	var fot: Dictionary = {}
	if _dmd_motore != null:
		var d = _dmd_motore.call("dammi_dmd")
		if d is Dictionary:
			fot = d
	if _misura:
		_mis_add("dmd.motore", Time.get_ticks_usec() - tm)
		tm = Time.get_ticks_usec()
	var mostra := mostra_dmd_in_tabellone(fot, _dmd_flasher_dmd, script_vero)
	# Q1: in Play2D il DMD va solo nel riquadro schermo.punteggio della cottura (come VUPIICS: senza fascia/riquadro
	# nessun DMD embedded)
	if _play2d and not _ha_riquadro_punteggio():
		mostra = false
	aggiorna_dmd(fot, mostra)
	if _misura:
		_mis_add("dmd.aggiorna", Time.get_ticks_usec() - tm)
		if _dmd_nodo != null and _dmd_nodo.visible:
			_mis_dmd_visibile += 1

# ================================================================ Q2 (18/12/2026): backglass del plugin B2S
## In VUPIICS il backglass è la finestra Backglass, disegnata dal plugin B2S con il suo renderer ancillare
## (VPXPI_MSG_GET_AUX_RENDERER, plugins/b2s/B2SServer.cpp 578-591) e messa in Play2D nel riquadro schermo.backglass
## della cottura (Play2D.cpp 4146-4160, stessa formula «place» del DMD). Qui il motore disegna quella finestra in
## un'immagine RGBA8 (MotoreVPX.rendi_backglass) e questo nodo la mostra nel riquadro; la texture si rifà SOLO quando
## l'immagine cambia (come DmdVista fa con il frame_id del DMD).
var _retro_nodo: TextureRect = null
var _retro_tex: ImageTexture = null
var _retro_img: Image = null
var _retro_dim := Vector2i.ZERO
## Q2: quante volte la texture del backglass è stata rifatta (per le prove: non deve crescere a ogni fotogramma).
var aggiornamenti_retro := 0

## Q2: riquadro del backglass in Play2D (vuoto se non c'è vista, non è Play2D o la cottura non ha schermo.backglass).
func riquadro_retro_play2d() -> Rect2:
	if vista == null or not is_inside_tree():
		return Rect2()
	var pv = vista.play2d_vista()
	if pv == null or pv.dati == null or not bool(pv.dati.ha_schermo_retro):
		return Rect2()
	return Hud.riquadro_play2d(pv.dati.schermo_retro, float(pv.fit_x), float(pv.fit_y),
		get_viewport().get_visible_rect().size)

func _ha_riquadro_retro() -> bool:
	if vista == null:
		return false
	var pv = vista.play2d_vista()
	return pv != null and pv.dati != null and bool(pv.dati.ha_schermo_retro)

func prepara_retro() -> void:
	if _retro_nodo != null:
		return
	_retro_nodo = TextureRect.new()
	_retro_nodo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_retro_nodo.stretch_mode = TextureRect.STRETCH_SCALE
	_retro_nodo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_retro_nodo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_retro_nodo.visible = false
	add_child(_retro_nodo)
	# sotto il DMD (che sta in un altro riquadro della cottura) e sopra lo sfondo della striscia
	if _retro_nodo.get_parent() == self:
		move_child(_retro_nodo, 1 if get_child_count() > 1 else 0)

## Q2: mostra il backglass reso dal motore (d = MotoreVPX.rendi_backglass, con «reso», «cambiato», «larghezza»,
## «altezza», «dati» RGBA8). true se il nodo è visibile con l'immagine. Con mostra falso, d vuoto o «reso» falso il
## nodo si nasconde: in VUPIICS quando nessun renderer disegna la finestra resta vuota (Renderer.cpp 2296-2300).
func aggiorna_retro(d: Dictionary, mostra: bool) -> bool:
	if _retro_nodo == null:
		prepara_retro()
	if not mostra or d.is_empty() or not bool(d.get("reso", false)):
		_retro_nodo.visible = false
		return false
	var w := int(d.get("larghezza", 0))
	var h := int(d.get("altezza", 0))
	if w <= 0 or h <= 0:
		_retro_nodo.visible = false
		return false
	if bool(d.get("cambiato", false)) or _retro_tex == null or _retro_dim != Vector2i(w, h):
		var t := Time.get_ticks_usec() if _misura else 0
		var b = d.get("dati", PackedByteArray())
		if not (b is PackedByteArray) or (b as PackedByteArray).size() < w * h * 4:
			_retro_nodo.visible = false
			return false
		var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, b)
		if img == null:
			_retro_nodo.visible = false
			return false
		_retro_img = img
		_retro_tex = ImageTexture.create_from_image(img)
		_retro_dim = Vector2i(w, h)
		aggiornamenti_retro += 1
		if _misura:
			_mis_add("retro.texture", Time.get_ticks_usec() - t)
	var tr := Time.get_ticks_usec() if _misura else 0
	var r := riquadro_retro_play2d()
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		_retro_nodo.visible = false
		return false
	_retro_nodo.texture = _retro_tex
	_retro_nodo.position = r.position
	_retro_nodo.size = r.size
	_retro_nodo.scale = Vector2.ONE
	_retro_nodo.visible = true
	if _misura:
		_mis_add("retro.riquadro", Time.get_ticks_usec() - tr)
	return true

## Q2: ogni fotogramma, solo in Play2D con il riquadro schermo.backglass e solo se un plugin ha annunciato il renderer
## della finestra Backglass (MotoreVPX.ha_backglass): chiede il fotogramma al motore alla misura del riquadro.
func _process_retro() -> void:
	if Engine.is_editor_hint() or regole == null:
		return
	var tm := Time.get_ticks_usec() if _misura else 0
	if not _play2d or not _ha_riquadro_retro():
		aggiorna_retro({}, false)
		return
	var tav = regole.tavolo
	if tav == null or not (tav.has_method("script_vero_acceso") and tav.script_vero_acceso()):
		aggiorna_retro({}, false)
		return
	var st = tav.script_tavolo() if tav.has_method("script_tavolo") else null
	if st == null or st.get("_motore") == null:
		aggiorna_retro({}, false)
		return
	var motore = st.get("_motore")
	if not bool(motore.call("ha_backglass")):
		aggiorna_retro({}, false)
		return
	if _misura:
		_mis_add("retro.stato", Time.get_ticks_usec() - tm)
		tm = Time.get_ticks_usec()
	var r := riquadro_retro_play2d()
	var w := maxi(1, int(round(r.size.x)))
	var h := maxi(1, int(round(r.size.y)))
	var d = motore.call("rendi_backglass", w, h)
	if _misura:
		_mis_rendi += 1
		_mis_add("retro.rendi", Time.get_ticks_usec() - tm)
		tm = Time.get_ticks_usec()
		if d is Dictionary and bool((d as Dictionary).get("cambiato", false)):
			_mis_retro_cambi += 1
	if d is Dictionary:
		aggiorna_retro(d, true)
	if _misura:
		_mis_add("retro.aggiorna", Time.get_ticks_usec() - tm)
