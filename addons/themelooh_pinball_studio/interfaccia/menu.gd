# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Qui solo colori, visuali, voci proprie del tavolo e testi (regole, missioni, crediti).
## Voci conservate dal menu precedente: visuale (tavolo intero / ravvicinata), telecamera sul lancio, forza delle luci,
## musica, effetti, 3/5 palline, qualità grafica, segnaposto grafica, mostra FPS, pubblicità personalizzata.
class_name MenuGioco
extends MenuComune

var vista: Vista2D
var regole: RegoleBase

const VIOLA := Color(0.58, 0.32, 1.0)
const ORO := Color(1.0, 0.8, 0.28)

## v0.14 (Pinball Editor 2D): MENU PERSONALIZZATO dal tavolo (desc["menu"]): titolo, colori, testi di REGOLE,
## MISSIONI e CREDITI, pagine in più. Quello che non è scelto resta COME PRIMA (predefinito = menu di oggi).
var _m: Dictionary = {}

## menu3: NUOVA PARTITA dal menu (tavoli con lo script vero): il tavolo si riapre da capo
signal ricomincia
## la classe GuidaComandi si carica per percorso: nel registro delle classi (.godot) può non esserci
const SCRIPT_GUIDA := preload("res://addons/themelooh_pinball_studio/interfaccia/guida_comandi.gd")

var _dati := {}
var _dati_da := "?"

func prepara(v: Vista2D, r: RegoleBase) -> void:
	vista = v
	regole = r
	if v != null and v.desc.get("menu") is Dictionary:
		_m = v.desc["menu"]
	prepara_menu()
	_icone_visibili(true)

## true per i tavoli importati da VUPIICS che girano con lo script vero: per loro il menu mostra solo le voci che servono.
func _con_script() -> bool:
	return regole != null and regole.tavolo != null and regole.tavolo.has_method("script_vero_acceso") and regole.tavolo.script_vero_acceso()

func _cartella_cottura() -> String:
	if vista == null:
		return ""
	return str(vista.get("_play2d_dati_cartella"))

## Scritto dal tavolo cotto: <cottura>/menu.json. Letto una volta per cartella.
## I colori scelti dal tavolo (desc["menu"]) vincono su quelli del menu.json.
func _dati_menu() -> Dictionary:
	var cart := _cartella_cottura()
	if cart != _dati_da:
		_dati_da = cart
		_dati = {}
		if cart != "" and FileAccess.file_exists(cart.path_join("menu.json")):
			var js = JSON.parse_string(FileAccess.get_file_as_string(cart.path_join("menu.json")))
			if js is Dictionary:
				var d: Dictionary = js
				_dati = {
					"col_a": str(d.get("col_a", "")),
					"col_b": str(d.get("col_b", "")),
					"come_si_gioca": str(d.get("come_si_gioca", "")),
					"missioni": str(d.get("missioni", "")),
				}
				if not (_m.get("col_a") is Color) and Color.html_is_valid(str(_dati["col_a"])):
					col_a = Color.html(str(_dati["col_a"]))
				if not (_m.get("col_b") is Color) and Color.html_is_valid(str(_dati["col_b"])):
					col_b = Color.html(str(_dati["col_b"]))
	return _dati

func _icone_visibili(v: bool) -> void:
	if _icone != null:
		_icone.visible = v
	if _icona_menu != null:
		_icona_menu.visible = v
	if _icona_camera != null:
		_icona_camera.visible = v and _visuali().size() >= 2

func chiudi() -> void:
	super.chiudi()
	_icone_visibili(true)

func _scelto(k: String) -> bool:
	return _m.has(k) and not (_m[k] is String and str(_m[k]) == "")

func _configura() -> void:
	titolo = "PINBALL"
	if vista != null and str(vista.desc.get("titolo", "")) != "":
		titolo = str(vista.desc["titolo"])     # v0.22: nei tavoli dell'editor il menu porta il nome del tavolo
	col_a = ORO
	col_b = VIOLA
	col_fondo = Color(0.03, 0.03, 0.09, 0.9)
	col_pannello = Color(0.05, 0.05, 0.13, 0.97)
	font_titolo = load("res://addons/themelooh_pinball_studio/interfaccia/font/NotoSerifDisplay-Bold.ttf")
	font = load("res://addons/themelooh_pinball_studio/interfaccia/font/NotoSansDisplay-Bold.ttf")
	# v0.21: font scelti nell'editor (vale anche per il tabellone)
	if vista != null:
		font_titolo = Hud.font_di(vista.desc, str(_m.get("font_titolo", "")), "serif")
		font = Hud.font_di(vista.desc, str(_m.get("font", "")), "sans")
	if _scelto("titolo"):
		titolo = str(_m["titolo"])
	for k in ["col_a", "col_b", "col_fondo", "col_pannello", "col_testo"]:
		if _m.get(k) is Color:
			set(k, _m[k])

## Q3 (19/12/2026): «schermo.fascia» della cottura (parti 0..1 dello schermo) letto una volta per cartella da
## play2d.json: le cotture di VUPIICS ci mettono il backglass e il DMD che riempiono la fascia in alto. Play2DDati non
## porta la fascia e la cottura non si tocca, quindi la si legge qui. 0 = nessuna fascia (o Play2D spento, o cottura
## senza schermo.backglass/punteggio).
var _fascia_cartella := ""
var _fascia_valore := 0.0

func _fascia_play2d() -> float:
	if vista == null:
		return 0.0
	var pv = vista.play2d_vista()
	if pv == null or pv.dati == null:
		return 0.0
	if not (bool(pv.dati.ha_schermo_punteggio) or bool(pv.dati.ha_schermo_retro)):
		return 0.0
	var cartella := str(pv.dati.cartella)
	if cartella == "":
		return 0.0
	if cartella != _fascia_cartella:
		_fascia_cartella = cartella
		_fascia_valore = 0.0
		var p_json := cartella.path_join("play2d.json")
		if FileAccess.file_exists(p_json):
			var js = JSON.parse_string(FileAccess.get_file_as_string(p_json))
			if js is Dictionary and (js as Dictionary).get("schermo", null) is Dictionary:
				_fascia_valore = maxf(0.0, float(((js as Dictionary)["schermo"] as Dictionary).get("fascia", 0.0)))
	return _fascia_valore

## Q3: in Play2D con una fascia in alto (cottura con schermo.fascia e almeno uno dei riquadri backglass/punteggio)
## i pulsanti rotondi stanno SOTTO la fascia, sul bordo destro: il fondo si calcola con la stessa formula «place» di
## Hud.riquadro_play2d (hud.gd 705-710, Play2D.cpp 4146-4160) e la misura del canvas di questi pulsanti (`s`), la
## stessa che usa l'HUD. Senza Play2D o senza fascia: posizione di sempre.
func _posizione_icone(s: Vector2) -> Vector2:
	var x := s.x - MenuComune.ICONE_DISTANZA
	var fascia := _fascia_play2d()
	if fascia > 0.0:
		var pv = vista.play2d_vista()
		var r := Hud.riquadro_play2d([0.0, 0.0, 1.0, fascia], float(pv.fit_x), float(pv.fit_y), s)
		return Vector2(x, r.position.y + r.size.y + 8.0)
	return Vector2(x, 8)

## Q3: Play2D può accendersi (o cambiare misura) dopo la prima disposizione dei pulsanti: appena la posizione
## calcolata cambia si chiama _disponi_icone(), come fa già il cambio di misura del viewport.
func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _icona_camera == null:
		return
	var p := _posizione_icone(get_viewport().get_visible_rect().size)
	if p.distance_to(_icona_camera.position) > 0.01:
		_disponi_icone()

func _visuali() -> Array:
	return [["fissa", "Tavolo intero"]]     # 2D: una sola visuale (decisione 3); il pulsante telecamera resta (menu comune)

func _visuale_attuale():
	return vista.visuale if vista else "fissa"

func _imposta_visuale(id) -> void:
	if vista:
		vista.imposta_visuale(id)
	Parametri.imposta("grafica", "visuale", id)

func _opzioni_visuale() -> Array:
	return []

func _riga_luci() -> HBoxContainer:
	return _regolatore("LUCI", "grafica", "luci_intensita", 1.0, 0.3, 1.8, 0.1, func(n):
		if vista and vista.regia:
			vista.regia.intensita = n)

func _riga_palline() -> HBoxContainer:
	return _scelta(["3 palline", "5 palline"], [3, 5], int(Parametri.valore("regole", "palline", 3)), func(v):
		Parametri.imposta("regole", "palline", v))

func _righe_partita() -> Array:
	return [_riga_luci(), _riga_palline()] + _righe_musica()

func _righe_musica() -> Array:
	var lista: Array = Audio.brani()
	if lista.size() < 2:
		return []
	var nomi: Array = ["Musica casuale"]
	var valori: Array = ["casuale"]
	for x in lista:
		nomi.append(str(x[1]))
		valori.append(str(x[0]))
	var attuale := str(Parametri.valore("musica", "scelta", "casuale"))
	var righe: Array = []
	for i in range(0, nomi.size(), 2):
		var controlli: Array = []
		for k in range(i, mini(i + 2, nomi.size())):
			var v: String = valori[k]
			controlli.append(_pulsante(nomi[k], col_a if k % 2 == 0 else col_b, func():
				Parametri.imposta("musica", "scelta", v)
				Audio.applica_scelta()
				_ricostruisci(), v == attuale))
		righe.append(controlli)
	return righe

func _interruttori_grafica() -> Array:
	return [_interruttore("Segnaposto grafica", "grafica", "segnaposto", true)]

func _nuova_partita() -> void:
	regole.nuova_partita()

## NUOVA PARTITA dal menu: con lo script vero chiede conferma e lo dice a main.gd (ricomincia); senza, come sempre.
func _nuova_partita_dal_menu() -> void:
	if _con_script():
		apri_pagina("ricomincia", "NUOVA PARTITA", "La partita di adesso finisce e se ne comincia un'altra.",
			[["SÌ, NUOVA PARTITA", func(): ricomincia.emit()]], false, 22)
	else:
		chiudi()
		_nuova_partita()

## ME1: UNA struttura per tutti i tavoli (come la versione browser): titolo, RIPRENDI · NUOVA PARTITA, AUDIO,
## SCHERMO, GIOCO, CREDITI E LICENZE, ESCI. Le voci che servono solo senza lo script vero stanno nelle loro sezioni.
## M1 (02/01/2027): sceglie il limite di FPS dal menu (60/55/50); vale subito e resta salvato.
## Per tornare a prima rimettere 60 FPS. Prova: tests/test_fps_menu.gd.
## Problema: sugli schermi a 60 Hz 50 e 55 FPS possono sembrare meno fluidi; rimedio: rimettere 60 FPS.
static func imposta_fps(v: int) -> void:
	if v in [50, 55, 60]:
		Parametri.imposta("grafica", "fps_massimi", v)
		Engine.max_fps = v

func _costruisci_principale() -> void:
	_dati_menu()
	var con_script := _con_script()
	var col := _nuovo_strato(false)
	col.add_child(_titolo(titolo))
	col.add_child(_riga([_pulsante("RIPRENDI", col_a, func(): _riprendi()), _pulsante("NUOVA PARTITA", col_b, func():
		_nuova_partita_dal_menu())]))
	col.add_child(_sezione("AUDIO"))
	col.add_child(_riga([_volume("Musica"), _volume("Effetti")]))
	if not con_script:
		for r in _righe_musica():
			col.add_child(_riga(r))
	col.add_child(_sezione("SCHERMO"))
	var fps := _interruttore("Mostra FPS", chiave_fps[0], chiave_fps[1], false)
	var schermo_voci: Array = []
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		var schermo := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		schermo_voci.append(_pulsante("SCHERMO INTERO: " + ("SÌ" if schermo else "NO"), col_a, func():
			var ora := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if ora else DisplayServer.WINDOW_MODE_FULLSCREEN)
			call_deferred("_ricostruisci"), schermo))
	schermo_voci.append(fps)
	col.add_child(_riga(schermo_voci))
	if not OS.has_feature("web"):
		col.add_child(_scelta(["60 FPS", "55 FPS", "50 FPS"], [60, 55, 50], int(Parametri.valore("grafica", "fps_massimi", 60)), func(v): imposta_fps(v)))
	if not con_script:
		col.add_child(_riga_luci())
		col.add_child(_scelta(["Grafica bassa", "Media", "Alta"], ["bassa", "media", "alta"], Parametri.qualita(), func(v):
			Parametri.imposta("grafica", "qualita", v)))
		var ultime: Array = _interruttori_grafica()
		var u := 0
		while u < ultime.size():
			col.add_child(_riga(ultime.slice(u, u + 2)))
			u += 2
	if pubblicita:
		col.add_child(_riga([_pulsante("Pubblicità personal.: " + ("SÌ" if bool(Parametri.valore("pubblicita", "consenso", false)) else "NO"), col_a, func():
			pubblicita.cambia_consenso(not bool(Parametri.valore("pubblicita", "consenso", false)))
			_ricostruisci(), bool(Parametri.valore("pubblicita", "consenso", false)))]))
	col.add_child(_sezione("GIOCO"))
	col.add_child(_riga([_pulsante("COMANDI", col_a, func(): _vai("comandi")),
		_pulsante("COME SI GIOCA", col_b, func(): _vai("come_si_gioca")),
		_pulsante("MISSIONI", col_a, func(): _vai("missioni"))]))
	if _testo_pulsanti() != "":
		col.add_child(_riga([_pulsante("PULSANTI DEL CABINATO", col_b, func(): _vai("pulsanti"))]))
	var extra := _voci_extra()
	if not extra.is_empty():
		var bottoni: Array = []
		var k := 0
		for x in extra:
			bottoni.append(_pulsante(x[0], col_b if k % 2 == 0 else col_a, x[1]))
			k += 1
		var passo := 3 if bottoni.size() == 3 else 2
		var i := 0
		while i < bottoni.size():
			col.add_child(_riga(bottoni.slice(i, i + passo)))
			i += passo
	if not con_script:
		col.add_child(_riga_palline())
	col.add_child(_riga([_pulsante("CREDITI E LICENZE", col_b, func(): _vai("crediti_1"))]))
	if _puo_uscire():
		col.add_child(_riga([_pulsante("ESCI", col_b, func():
			apri_pagina("uscita", "ESCI", "Vuoi uscire dal gioco?", [["SÌ, ESCI", func(): _esci_dal_gioco()]], false, 22))]))
	_finisci_strato()

func _ricostruisci() -> void:
	_icone_visibili(pagina != "comandi")
	match pagina:
		"comandi":
			_costruisci_guida()
			return
		"come_si_gioca":
			pagina_testo("COME SI GIOCA", _testo_regole(), [])
			return
		"pulsanti":
			pagina_testo("PULSANTI DEL CABINATO", _testo_pulsanti(), [])
			return
	super._ricostruisci()

## Guida ai comandi sopra il tavolo (nessun fondo scuro: si vede il tavolo sotto) e pulsante CHIUDI LA GUIDA.
func _costruisci_guida() -> void:
	if _strato:
		_strato.queue_free()
	_strato = null
	_navigabili = []
	var s := get_viewport().get_visible_rect().size
	_strato = Control.new()
	_strato.size = s
	_strato.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_strato)
	var g := SCRIPT_GUIDA.new()
	g.font = font
	g.colore = col_a
	g.solo_tocco = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	_strato.add_child(g)
	g.position = Vector2.ZERO
	g.size = s
	var b := _pulsante("CHIUDI LA GUIDA", col_b, func(): apri("principale"))
	b.size = Vector2(300, ALTEZZA_PULSANTE)
	_strato.add_child(b)
	b.position = Vector2((s.x - 300.0) * 0.5, clampf(s.y * 0.93 - ALTEZZA_PULSANTE * 0.5, 0.0, maxf(s.y - ALTEZZA_PULSANTE, 0.0)))
	_sel = 0
	_evidenzia()

func _nota_comandi() -> String:
	return "Tocca a sinistra / a destra per le palette. Pallina nella corsia: tieni premuto a destra e lascia per lanciare. Strisciata veloce = scossa."

func _testo_regole() -> String:
	if _scelto("regole"):
		return str(_m["regole"])
	var dm := _dati_menu()
	if str(dm.get("come_si_gioca", "")) != "":
		return str(dm["come_si_gioca"])
	var proprio := _testi_del_tavolo()
	if proprio.has("regole"):
		return str(proprio["regole"])
	return """LANCIO: tieni premuto a destra (o LANCIO) e lascia: più tieni, più forte.
PALETTE: tocca a sinistra e a destra (o i tasti delle palette). Strisciata veloce o colpo al telefono = scossa; troppe = TILT.
PUNTI: ogni pezzo colpito dà punti; le corsie e le file di bersagli accese danno premi.
MISSIONI: le scrive il tabellone in alto; completarle dà punti, bonus e palline extra.
SALVA-PALLINA: all'inizio di ogni pallina, per pochi secondi."""

## 01/01/2027: spiegazione dei pulsanti sul cabinato: testo del file indicato dalla variabile d'ambiente
## PINBALL_PULSANTI_FILE. "" se la variabile è vuota, se il file non c'è o nel browser. Se la prima riga è
## già il titolo della pagina non si ripete.
func _testo_pulsanti() -> String:
	if OS.has_feature("web"):
		return ""
	var percorso := OS.get_environment("PINBALL_PULSANTI_FILE")
	if percorso == "":
		return ""
	var righe := _testo_crediti(percorso).split("\n")
	if righe.size() > 0 and righe[0].strip_edges() == "PULSANTI DEL CABINATO":
		righe.remove_at(0)
	return "\n".join(righe).strip_edges()

func _testo_missioni() -> String:
	if _scelto("missioni"):
		return str(_m["missioni"])
	var dm := _dati_menu()
	if str(dm.get("missioni", "")) != "":
		return str(dm["missioni"])
	var proprio := _testi_del_tavolo()
	if proprio.has("missioni"):
		return str(proprio["missioni"])
	# v0.26: le missioni del tavolo (a mattoncini), con il loro nome
	var righe := PackedStringArray()
	if vista != null:
		for m in vista.desc.get("missioni", []):
			if m is Dictionary and bool(m.get("attiva", true)):
				righe.append("%s" % str(m.get("nome", "")).to_upper())
	return "\n".join(righe) if not righe.is_empty() else "Il tabellone in alto dice cosa colpire."

## v0.26: testi di menu propri di un tavolo scritto a mano (file tavoli/<nome>/testi_menu.gd con REGOLE e MISSIONI).
func _testi_del_tavolo() -> Dictionary:
	if vista == null:
		return {}
	var f := "res://addons/themelooh_pinball_studio/tavoli/%s/testi_menu.gd" % str(vista.desc.get("nome", ""))
	if not ResourceLoader.exists(f):
		return {}
	var sc = load(f)
	var out := {"regole": sc.REGOLE, "missioni": sc.MISSIONI}
	if "CREDITI" in sc:
		out["crediti"] = sc.CREDITI
	return out

## Pagine in più scelte nell'editor: [titolo, testo] → un pulsante ciascuna sotto INFORMAZIONI.
func _voci_extra() -> Array:
	var out: Array = []
	# v0.23: CLASSIFICA dei 10 migliori (se il tavolo la usa)
	if regole != null and regole.classifica != null:
		out.append([Testi.t("CLASSIFICA"), func():
			pagina = "extra"
			_sel = 0
			pagina_testo(Testi.t("CLASSIFICA"), regole.classifica.testo(), [])])
	for pg in _m.get("pagine", []):
		if pg is Dictionary and str(pg.get("titolo", "")) != "":
			var tt := str(pg["titolo"]).to_upper()
			var tx := str(pg.get("testo", ""))
			out.append([tt, func():
				pagina = "extra"
				_sel = 0
				pagina_testo(tt, tx, [])])
	return out

## v0.35 (28/11): avviso obbligatorio (GPL): parte della fisica del motore è riscritta dal codice di Visual Pinball X.
const CREDITI_VPX := """FISICA – parti del motore riscritte dal codice di
Visual Pinball X 10.9.0
Copyright (C) 2000-2026 Visual Pinball development team and contributors
Licenza GNU GPL v3 o successiva
https://github.com/vpinball/vpinball"""

## R8A (03/12): pagina di attribuzione del tavolo originale (importato da Visual Pinball X): la frase
## «Tavolo originale: <nome> di <autori> (v<versione>)» più i recapiti che l'autore ha scritto, se ci sono.
## "" se il tavolo non ha dati d'autore (tavoli disegnati nell'editor: i crediti restano quelli di sempre).
func _pagina_attribuzione() -> String:
	if vista == null:
		return ""
	var a = vista.desc.get("attribuzione", {})
	if not a is Dictionary:
		return ""
	var s := str(a.get("riga", "")).strip_edges()
	if s == "":
		return ""
	var sotto := PackedStringArray()
	if str(a.get("data", "")).strip_edges() != "":
		sotto.append("Uscito il " + str(a["data"]).strip_edges())
	if str(a.get("email", "")).strip_edges() != "":
		sotto.append("e-mail: " + str(a["email"]).strip_edges())
	if str(a.get("sito", "")).strip_edges() != "":
		sotto.append("sito: " + str(a["sito"]).strip_edges())
	if str(a.get("file", "")).strip_edges() != "":
		sotto.append("File originale: " + str(a["file"]).strip_edges())
	return s + ("\n\n" + "\n".join(sotto) if not sotto.is_empty() else "") + "\n\nTavolo importato e adattato con TheMelooh Pinball Studio."

## R8G (06/12): pagine con i TESTI LUNGHI scritti dall'autore del tavolo (descrizione e regole: desc["attribuzione"]
## «descrizione» e «regole»), accanto alla pagina di attribuzione nei CREDITI. Sono testi suoi, quindi stanno dentro
## l'attribuzione (fonte «tavolo»), e si leggono sul telefono con lo scorrimento e il carattere del menu (nessun font del
## tavolo). Nessuna voce del menu si toglie o si sposta: sono pagine in più dei crediti. [] se il tavolo non li ha.
func _pagine_testi_autore() -> Array:
	var out: Array = []
	if vista == null:
		return out
	var a = vista.desc.get("attribuzione", {})
	if not a is Dictionary:
		return out
	for x in [["descrizione", "DESCRIZIONE DEL TAVOLO (scritta dall'autore)"],
			["regole", "REGOLE DEL TAVOLO (scritte dall'autore)"]]:
		var testo := str(a.get(x[0], "")).strip_edges()
		if testo != "":
			out.append("%s\n\n%s" % [x[1], testo])
	return out

## 01/01/2027: cartella dei file di testo dei crediti. Problema: nei giochi esportati <cottura>/crediti non esiste, il menu
## non trovava CREDITI.txt, CREDITI_E_LICENZE.txt e LICENZE/. Rimedio: si guarda prima --crediti_da=CARTELLA (prova),
## poi la cartella dell'eseguibile, poi <cottura>/crediti. "" se nessuna.
## 01/01/2027: la cartella unica è CREDITI_E_LICENZE/ accanto al programma (si cambiano i file senza riesportare); nelle
## esportazioni vecchie i file stanno accanto al programma. Si prende la prima cartella che contiene CREDITI.txt o
## CREDITI_E_LICENZE.txt. Si legge a ogni apertura della pagina (nessuna memoria): chi cambia i file lo vede subito.
func _cartella_crediti() -> String:
	var da := Parametri.arg("crediti_da").strip_edges()
	if da != "":
		var sotto_da := da.path_join("CREDITI_E_LICENZE")
		if _ha_file_crediti(sotto_da):
			return sotto_da
		return da
	if OS.has_feature("template"):
		var esa := OS.get_executable_path().get_base_dir()
		for d in [esa.path_join("CREDITI_E_LICENZE"), esa]:
			if _ha_file_crediti(d):
				return d
	var cart := _cartella_cottura()
	if cart != "":
		var dir_cred := cart.path_join("crediti")
		if FileAccess.file_exists(dir_cred.path_join("CREDITI_E_LICENZE.txt")):
			return dir_cred
	return ""

## 01/01/2027: true se nella cartella c'è CREDITI.txt o CREDITI_E_LICENZE.txt (cartella vuota o assente: false).
static func _ha_file_crediti(dir: String) -> bool:
	if dir == "":
		return false
	for f in ["CREDITI.txt", "CREDITI_E_LICENZE.txt"]:
		if FileAccess.file_exists(dir.path_join(f)):
			return true
	return false

## 01/01/2027: true se i byte sono UTF-8 valido (controlla i byte di continuazione: un file ANSI di Windows con le lettere
## accentate non passa di qui e viene letto con _testo_crediti come Latin-1).
static func _utf8_valido(b: PackedByteArray) -> bool:
	var i := 0
	var n := b.size()
	while i < n:
		var c := b[i]
		if c < 0x80:
			i += 1
			continue
		var resto := 0
		if c >= 0xC2 and c <= 0xDF:
			resto = 1
		elif c >= 0xE0 and c <= 0xEF:
			resto = 2
		elif c >= 0xF0 and c <= 0xF4:
			resto = 3
		else:
			return false
		if i + resto >= n:
			return false
		for k in range(1, resto + 1):
			if (b[i + k] & 0xC0) != 0x80:
				return false
		i += resto + 1
	return true

## 01/01/2027: testo di un file dei crediti. Lettura a prova di errore (il gioco non si ferma mai per un file scritto a mano):
## file che non si apre o più grande di 1 MB = "". BOM UTF-16 -> UTF-16; UTF-8 valido -> UTF-8; altrimenti ANSI di Windows
## (ogni byte è il carattere con lo stesso codice, così «è à ù» restano giusti). Via i caratteri di controllo tranne a capo
## e tabulazione, poi via il BOM iniziale e i \r. Se togli_commenti (i crediti sì, le licenze no) via le righe che
## cominciano con #. Righe vuote consecutive ridotte a una sola, strip_edges() in testa e in coda.
static func _testo_crediti(percorso: String, togli_commenti: bool = true) -> String:
	if percorso == "" or not FileAccess.file_exists(percorso):
		return ""
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return ""
	if f.get_length() > 1048576:
		f.close()
		return ""
	var b := f.get_buffer(f.get_length())
	f.close()
	var t := ""
	if b.size() >= 2 and ((b[0] == 0xFF and b[1] == 0xFE) or (b[0] == 0xFE and b[1] == 0xFF)):
		t = b.get_string_from_utf16()
	elif _utf8_valido(b):
		t = b.get_string_from_utf8()
	else:
		var pezzi := PackedStringArray()
		for x in b:
			pezzi.append(String.chr(x))
		t = "".join(pezzi)
	var pulito := PackedStringArray()
	for ch in t:
		var c := ch.unicode_at(0)
		if c < 0x20 and c != 0x0A and c != 0x09:
			continue
		pulito.append(ch)
	t = "".join(pulito)
	if t.length() > 0 and t.unicode_at(0) == 0xFEFF:
		t = t.substr(1)
	t = t.replace("\r", "")
	var righe: Array = []
	for riga in t.split("\n"):
		if togli_commenti and riga.begins_with("#"):
			continue
		if riga.strip_edges() == "":
			if righe.is_empty() or righe[-1] == "":
				continue
			righe.append("")
		else:
			righe.append(riga)
	return "\n".join(righe).strip_edges()

## 01/01/2027: i .txt messi dall'utente direttamente in CREDITI_E_LICENZE/ (oltre a CREDITI.txt e CREDITI_E_LICENZE.txt),
## in ordine alfabetico. Solo quando la cartella si chiama CREDITI_E_LICENZE. [] se non ce ne sono.
static func _txt_in_piu(cart: String) -> Array:
	var out: Array = []
	if cart == "" or cart.get_file() != "CREDITI_E_LICENZE" or not DirAccess.dir_exists_absolute(cart):
		return out
	var files: Array = []
	for fn in DirAccess.get_files_at(cart):
		var nome := str(fn)
		if not nome.to_lower().ends_with(".txt"):
			continue
		if nome == "CREDITI.txt" or nome == "CREDITI_E_LICENZE.txt":
			continue
		files.append(nome)
	files.sort()
	for fn in files:
		out.append(fn)
	return out

func _pagine_crediti() -> Array:
	# R8A: la pagina d'attribuzione (se il tavolo è importato) va PRIMA delle altre: chi apre i crediti la vede subito
	# R8G: subito dopo, i testi dell'autore (descrizione e regole del tavolo originale)
	var attr: Array = [_pagina_attribuzione()] if _pagina_attribuzione() != "" else []
	attr.append_array(_pagine_testi_autore())
	var cart := _cartella_crediti()
	if cart != "":
		var t_cred := _testo_crediti(cart.path_join("CREDITI.txt"))
		var t_lic := _testo_crediti(cart.path_join("CREDITI_E_LICENZE.txt"))
		if t_cred != "" or t_lic != "":
			var out: Array = []
			if t_cred != "":
				out.append(t_cred)
			if t_lic != "":
				out.append(t_lic)
			# 01/01/2027: anche i .txt messi dall'utente in CREDITI_E_LICENZE/, in ordine alfabetico (letti ogni volta)
			for fn in _txt_in_piu(cart):
				var t_extra := _testo_crediti(cart.path_join(str(fn)))
				if t_extra != "":
					out.append(t_extra)
			out.append_array(attr)
			out.append("Realizzato con TheMelooh Pinball Studio.\nCreated by Carmelo Vadalà – Open Source Community Project.\nCodice: GNU GPL v3 o successiva.\n\nCaratteri: Noto Sans Display e Noto Serif Display (The Noto Project Authors) – SIL Open Font License 1.1.")
			out.append(CREDITI_VPX)
			out.append_array(crediti_godot())
			var dir_lic := cart.path_join("LICENZE")
			if DirAccess.dir_exists_absolute(dir_lic):
				var files: Array = []
				for fn in DirAccess.get_files_at(dir_lic):
					if str(fn).to_lower().ends_with(".txt"):
						files.append(str(fn))
				files.sort()
				for fn in files:
					var t_lic2 := _testo_crediti(dir_lic.path_join(str(fn)), false)
					if t_lic2 != "":
						out.append("TESTO DELLA LICENZA: %s\n\n%s" % [fn.trim_suffix(".txt"), t_lic2])
			return out
	if _m.has("crediti"):
		var testo_cred := str(_m["crediti"])
		return attr + ([testo_cred] if testo_cred != "" else []) + _crediti_rilascio() + [CREDITI_VPX] + crediti_godot()
	var proprio := _testi_del_tavolo()
	if proprio.has("crediti"):
		return attr + proprio["crediti"] + [CREDITI_VPX] + crediti_godot()
	var gi: Dictionary = vista.desc.get("gioco_info", {}) if vista != null and vista.desc.get("gioco_info") is Dictionary else {}
	var autore := str(gi.get("autore", ""))
	return attr + ["%s%s\n\nRealizzato con TheMelooh Pinball Studio.\nCreated by Carmelo Vadalà – Open Source Community Project.\n\nCaratteri: Noto Sans Display e Noto Serif Display (The Noto Project Authors) – SIL Open Font License 1.1." % [titolo, ("\nUn pinball di " + autore) if autore != "" else ""],
	"""SUONI – Freesound.org, licenza CC0 (pubblico dominio). Grazie agli autori!

schafferdavid – palette, bumper, fionde, lancio, bersagli
NeatoEnt – pallina nella buca"""] + _crediti_rilascio() + [CREDITI_VPX] + crediti_godot()

## v0.26: pinball RILASCIATO dall'editor (res://gioco/rilascio.json): licenze e indirizzo del codice sorgente.
func _crediti_rilascio() -> Array:
	if not FileAccess.file_exists("res://gioco/rilascio.json"):
		return []
	var r = JSON.parse_string(FileAccess.get_file_as_string("res://gioco/rilascio.json"))
	if not r is Dictionary:
		return []
	return ["""%s %s – di %s

Codice: GNU GPL v3 o successiva. Contenuti originali: CC BY-SA 4.0.
Puoi usarlo, modificarlo, ridistribuirlo e venderlo, anche modificato, alle stesse condizioni e citando gli autori.

CODICE SORGENTE:
%s

Created by Carmelo Vadalà (TheMelooh Pinball Studio). L'autore dell'editor non approva né sponsorizza i singoli giochi.""" % [str(r.get("nome", "")), str(r.get("versione", "")), str(r.get("autore", "")), str(r.get("repository", ""))]]
