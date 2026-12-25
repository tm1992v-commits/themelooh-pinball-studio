# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA (22/12/2026): comandi del cabinato.
##   1) Magna sinistro e destro: due azioni distinte (CTRL sinistro / CTRL destro), nessun pulsante joystick;
##   2) pressione e rilascio arrivano allo script del tavolo col codice giusto (0x10000 | 4 sinistro, 0x10000 | 5 destro);
##   3) F12 (tasto Menu del cabinato) è un tasto dell'azione «pausa» e chiude il menu aperto;
##   4) un comandi.cfg vecchio senza Magna: le azioni che non ha prendono i predefiniti;
##   5) menu principale: voce ESCI raggiungibile coi pulsanti, con conferma («Vuoi uscire dal gioco?» SÌ, ESCI / INDIETRO).
##      Il test NON chiude mai il gioco: la chiusura vera è sostituita da un contatore.
## Avvio: godot --headless --path . res://tests/test_comandi_cabinato.tscn
extends Node

var ok := 0
var falliti := 0


## Finto script del tavolo: registra i tasti che gli arrivano (stessa firma di ScriptTavoloVPX.tasto).
class FintoScript:
	var chiamate: Array = []
	func tasto(k: int, premuto: bool) -> void:
		chiamate.append([k, premuto])


## Menu di prova: al posto della chiusura vera del gioco conta le richieste.
class MenuProva:
	extends MenuGioco
	var uscite := 0
	func _esci_dal_gioco() -> void:
		uscite += 1


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


## Manda il tasto all'Input del gioco (non al sistema) e lo fa arrivare subito alle azioni.
func _manda(e: InputEventKey) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tasto(codice: Key, lato: KeyLocation, premuto: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = codice
	e.keycode = codice
	e.location = lato
	e.pressed = premuto
	return e


func _ready() -> void:
	await get_tree().process_frame
	_prova_azioni()
	_prova_script()
	_prova_f12()
	_prova_cfg_vecchio()
	_prova_menu()
	print("\n==== COMANDI CABINATO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


func _prova_azioni() -> void:
	_prova("azioni: magna_sx e magna_dx esistono, con il loro nome",
		Comandi.AZIONI.has("magna_sx") and Comandi.AZIONI.has("magna_dx")
		and str(Comandi.AZIONI.get("magna_sx", {}).get("nome", "")) == "Magna sinistro"
		and str(Comandi.AZIONI.get("magna_dx", {}).get("nome", "")) == "Magna destro")
	_prova("azioni: nessun pulsante joystick predefinito per i Magna",
		Comandi.AZIONI.has("magna_sx") and Comandi.AZIONI.has("magna_dx")
		and (Comandi.AZIONI.get("magna_sx", {}).get("joy", [1]) as Array).is_empty()
		and (Comandi.AZIONI.get("magna_dx", {}).get("joy", [1]) as Array).is_empty())
	_prova("azioni: nell'InputMap ci sono tutte e due", InputMap.has_action("magna_sx") and InputMap.has_action("magna_dx"))
	var ctrl_sx := _tasto(KEY_CTRL, KEY_LOCATION_LEFT, true)
	var ctrl_dx := _tasto(KEY_CTRL, KEY_LOCATION_RIGHT, true)
	_prova("azioni: CTRL sinistro è solo Magna sinistro",
		InputMap.event_is_action(ctrl_sx, "magna_sx") and not InputMap.event_is_action(ctrl_sx, "magna_dx"))
	_prova("azioni: CTRL destro è solo Magna destro",
		InputMap.event_is_action(ctrl_dx, "magna_dx") and not InputMap.event_is_action(ctrl_dx, "magna_sx"))
	# la stessa tecnica di SHIFT resta com'era: sinistro = paletta sinistra, destro = paletta destra
	var sh_sx := _tasto(KEY_SHIFT, KEY_LOCATION_LEFT, true)
	var sh_dx := _tasto(KEY_SHIFT, KEY_LOCATION_RIGHT, true)
	_prova("azioni: SHIFT sinistro/destro restano le palette sinistra/destra",
		InputMap.event_is_action(sh_sx, "paletta_sx") and not InputMap.event_is_action(sh_sx, "paletta_dx")
		and InputMap.event_is_action(sh_dx, "paletta_dx") and not InputMap.event_is_action(sh_dx, "paletta_sx"))
	_prova("azioni: CTRL non muove le palette e SHIFT non muove i Magna",
		not InputMap.event_is_action(ctrl_sx, "paletta_sx") and not InputMap.event_is_action(ctrl_dx, "paletta_dx")
		and not InputMap.event_is_action(sh_sx, "magna_sx") and not InputMap.event_is_action(sh_dx, "magna_dx"))
	_prova("azioni: la descrizione dei tasti dice sx / dx", "sx" in Comandi.descrivi("magna_sx") and "dx" in Comandi.descrivi("magna_dx"),
		Comandi.descrivi("magna_sx") + " | " + Comandi.descrivi("magna_dx"))


func _prova_script() -> void:
	_prova("script: LeftMagna = 0x10000|4 e RightMagna = 0x10000|5 (tabella dello script)",
		TavoloVPX.ScriptGioco.codice_tasto("LeftMagna") == (0x10000 | 4) and TavoloVPX.ScriptGioco.codice_tasto("RightMagna") == (0x10000 | 5))
	_prova("script: la tabella del tavolo manda magna_sx a LeftMagna e magna_dx a RightMagna",
		str(TavoloVPX.TASTI_DEL_GIOCO.get("magna_sx", "")) == "LeftMagna" and str(TavoloVPX.TASTI_DEL_GIOCO.get("magna_dx", "")) == "RightMagna")
	var t := TavoloVPX.new({})
	var finto := FintoScript.new()
	t._script_tavolo = finto
	# CTRL sinistro giù e su, come dal tasto vero (Input aggiorna le azioni): arriva solo LeftMagna, una volta per cambio
	_manda(_tasto(KEY_CTRL, KEY_LOCATION_LEFT, true))
	t._tasti_allo_script(false, false)
	t._tasti_allo_script(false, false)       # nessun cambio: niente di nuovo
	var dopo_sx_giu := finto.chiamate.duplicate()
	_manda(_tasto(KEY_CTRL, KEY_LOCATION_LEFT, false))
	t._tasti_allo_script(false, false)
	_prova("script: Magna sinistro premuto poi rilasciato → solo [0x10000|4 true] e [0x10000|4 false] (%s)" % str(finto.chiamate),
		dopo_sx_giu == [[0x10004, true]] and finto.chiamate == [[0x10004, true], [0x10004, false]])
	finto.chiamate.clear()
	_manda(_tasto(KEY_CTRL, KEY_LOCATION_RIGHT, true))
	t._tasti_allo_script(false, false)
	var dopo_dx_giu := finto.chiamate.duplicate()
	_manda(_tasto(KEY_CTRL, KEY_LOCATION_RIGHT, false))
	t._tasti_allo_script(false, false)
	_prova("script: Magna destro premuto poi rilasciato → solo [0x10000|5 true] e [0x10000|5 false] (%s)" % str(finto.chiamate),
		dopo_dx_giu == [[0x10005, true]] and finto.chiamate == [[0x10005, true], [0x10005, false]])
	# le palette di sempre non sono cambiate: la paletta sinistra manda sempre LeftFlipper (0x10000|0)
	finto.chiamate.clear()
	t._tasti_allo_script(true, false)
	t._tasti_allo_script(false, false)
	_prova("script: la paletta sinistra manda ancora 0x10000|0 (%s)" % str(finto.chiamate),
		finto.chiamate == [[0x10000, true], [0x10000, false]])
	t.free()


func _prova_f12() -> void:
	var f12 := _tasto(KEY_F12, KEY_LOCATION_UNSPECIFIED, true)
	_prova("F12: è un tasto dell'azione «pausa» (la condizione che usa main.gd per aprire il menu)", InputMap.event_is_action(f12, "pausa"))
	_prova("F12: ESCAPE e P restano tasti di «pausa»",
		InputMap.event_is_action(_tasto(KEY_ESCAPE, KEY_LOCATION_UNSPECIFIED, true), "pausa")
		and InputMap.event_is_action(_tasto(KEY_P, KEY_LOCATION_UNSPECIFIED, true), "pausa"))
	_manda(f12)
	var premuto := Comandi.premuto("pausa")
	_manda(_tasto(KEY_F12, KEY_LOCATION_UNSPECIFIED, false))
	_prova("F12: premuto, l'azione «pausa» risulta premuta e poi rilasciata", premuto and not Comandi.premuto("pausa"))


func _prova_cfg_vecchio() -> void:
	# un comandi.cfg di prima dei Magna: solo la paletta sinistra su Q e la pausa su ESC. Non si tocca il file vero.
	var f := "user://prova_comandi_cabinato.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("comandi", "paletta_sx", [_tasto(KEY_Q, KEY_LOCATION_UNSPECIFIED, true)])
	cfg.set_value("comandi", "pausa", [_tasto(KEY_ESCAPE, KEY_LOCATION_UNSPECIFIED, true)])
	cfg.save(f)
	Comandi.carica(f)
	var q := _tasto(KEY_Q, KEY_LOCATION_UNSPECIFIED, true)
	_prova("cfg vecchio: la scelta del giocatore resta (paletta sinistra su Q, niente più Z)",
		InputMap.event_is_action(q, "paletta_sx") and not InputMap.event_is_action(_tasto(KEY_Z, KEY_LOCATION_UNSPECIFIED, true), "paletta_sx"))
	_prova("cfg vecchio: i Magna, che il file non ha, prendono i predefiniti (CTRL sinistro e destro)",
		InputMap.event_is_action(_tasto(KEY_CTRL, KEY_LOCATION_LEFT, true), "magna_sx")
		and InputMap.event_is_action(_tasto(KEY_CTRL, KEY_LOCATION_RIGHT, true), "magna_dx"))
	_prova("cfg vecchio: le altre azioni che il file non ha restano predefinite (lancio su Spazio)",
		InputMap.event_is_action(_tasto(KEY_SPACE, KEY_LOCATION_UNSPECIFIED, true), "lancio"))
	# DICHIARATO, non corretto: la «pausa» salvata dal giocatore vale com'è, quindi F12 non si aggiunge da solo
	print("NOTA     cfg vecchio con «pausa» già salvata: F12 NON si aggiunge (F12 apre il menu con quel file: %s)" % str(
		InputMap.event_is_action(_tasto(KEY_F12, KEY_LOCATION_UNSPECIFIED, true), "pausa")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Comandi.carica()           # rimette i comandi veri del giocatore (o i predefiniti)


func _prova_menu() -> void:
	var m := MenuProva.new()
	add_child(m)
	m.prepara(null, null)
	m.apri()
	var testi := _testi(m)
	_prova("menu: nella pagina principale c'è la voce ESCI (%s)" % str(testi), testi.has("ESCI"))
	# raggiungibile coi pulsanti: tanti «giù» quanto è lontana, poi OK (Invio)
	var idx := testi.find("ESCI")
	for i in range(maxi(idx, 0)):
		m._input(_tasto(KEY_DOWN, KEY_LOCATION_UNSPECIFIED, true))
	_prova("menu: coi pulsanti si arriva a ESCI (voce %d su %d)" % [m._sel, testi.size()], m._sel == idx and idx >= 0)
	m._input(_tasto(KEY_ENTER, KEY_LOCATION_UNSPECIFIED, true))
	var conferma := _testi(m)
	_prova("menu: ESCI apre la conferma con SÌ, ESCI e INDIETRO, e non chiude il gioco (%s, uscite %d)" % [str(conferma), m.uscite],
		m.pagina == "uscita" and conferma.has("SÌ, ESCI") and conferma.has("INDIETRO") and m.uscite == 0)
	_prova("menu: la conferma chiede «Vuoi uscire dal gioco?»", _testo_pagina(m).contains("Vuoi uscire dal gioco?"))
	m.premi("INDIETRO")
	_prova("menu: INDIETRO torna al menu principale senza uscire", m.pagina == "principale" and m.aperto and m.uscite == 0 and _testi(m).has("ESCI"))
	m.premi("ESCI")
	m.premi("SÌ, ESCI")
	_prova("menu: SÌ, ESCI chiede la chiusura del gioco una sola volta (qui contata, non eseguita)", m.uscite == 1)
	# F12 chiude il menu aperto (come ESC)
	m.apri()
	m._input(_tasto(KEY_F12, KEY_LOCATION_UNSPECIFIED, true))
	_prova("menu: F12 chiude il menu aperto", not m.aperto)
	_prova("menu: nelle piattaforme senza uscita (telefono, web) la voce non c'è: _puo_uscire() è vero qui solo perché è un PC",
		m._puo_uscire() == not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web")))
	m.chiudi()
	m.free()
	get_tree().paused = false


func _testi(m: MenuComune) -> Array:
	var r: Array = []
	for b in m.pulsanti_visibili():
		r.append((b as Button).text)
	return r


## Tutto il testo di una pagina (le etichette dello strato aperto).
func _testo_pagina(m: MenuComune) -> String:
	var s := ""
	var coda: Array = [m]
	while not coda.is_empty():
		var n: Node = coda.pop_back()
		if n is Label:
			s += (n as Label).text + "\n"
		coda.append_array(n.get_children())
	return s
