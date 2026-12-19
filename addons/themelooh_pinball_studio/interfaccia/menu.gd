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

func prepara(v: Vista2D, r: RegoleBase) -> void:
	vista = v
	regole = r
	if v != null and v.desc.get("menu") is Dictionary:
		_m = v.desc["menu"]
	prepara_menu()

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

func _righe_partita() -> Array:
	return [
		[_regolatore("LUCI", "grafica", "luci_intensita", 1.0, 0.3, 1.8, 0.1, func(n):
			if vista and vista.regia:
				vista.regia.intensita = n)],
		_scelta(["3 palline", "5 palline"], [3, 5], int(Parametri.valore("regole", "palline", 3)), func(v):
			Parametri.imposta("regole", "palline", v)),
	] + _righe_musica()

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

func _nota_comandi() -> String:
	return "Tocca a sinistra / a destra per le palette. Pallina nella corsia: tieni premuto a destra e lascia per lanciare. Strisciata veloce = scossa."

func _testo_regole() -> String:
	if _scelto("regole"):
		return str(_m["regole"])
	var proprio := _testi_del_tavolo()
	if proprio.has("regole"):
		return str(proprio["regole"])
	return """LANCIO: tieni premuto a destra (o LANCIO) e lascia: più tieni, più forte.
PALETTE: tocca a sinistra e a destra (o i tasti delle palette). Strisciata veloce o colpo al telefono = scossa; troppe = TILT.
PUNTI: ogni pezzo colpito dà punti; le corsie e le file di bersagli accese danno premi.
MISSIONI: le scrive il tabellone in alto; completarle dà punti, bonus e palline extra.
SALVA-PALLINA: all'inizio di ogni pallina, per pochi secondi."""

func _testo_missioni() -> String:
	if _scelto("missioni"):
		return str(_m["missioni"])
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

func _pagine_crediti() -> Array:
	# R8A: la pagina d'attribuzione (se il tavolo è importato) va PRIMA delle altre: chi apre i crediti la vede subito
	# R8G: subito dopo, i testi dell'autore (descrizione e regole del tavolo originale)
	var attr: Array = [_pagina_attribuzione()] if _pagina_attribuzione() != "" else []
	attr.append_array(_pagine_testi_autore())
	if _scelto("crediti"):
		return attr + [str(_m["crediti"])] + _crediti_rilascio() + [CREDITI_VPX] + crediti_godot()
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
