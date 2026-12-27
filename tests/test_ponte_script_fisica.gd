# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI S2c1a (16/12/2026): gli eventi della fisica diventano le Sub dello script (PonteScriptFisica) e i timer
## scattano come VUPIICS (HitTimer + Player::FireTimers). Pack finti creati in user:// (nessun dato esterno), fisica
## vera senza preparare il mondo: fisica.evento("colpito", "Muro1", null) chiamato a mano.
## Avvio: godot --headless --path . res://tests/test_ponte_script_fisica.tscn
extends Node

const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
const FisicaVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/fisica_vpx.gd")
const Ponte := preload("res://addons/themelooh_pinball_studio/motore_vpx/ponte_script_fisica.gd")
const RADICE := "user://prova_ponte_script_fisica"

const SCRIPT_EVENTI := """Option Explicit
Sub Tavolo1_Init
	Debug.Print Muro1.TimerInterval
	If Muro1.TimerEnabled Then
		Debug.Print "on"
	Else
		Debug.Print "off"
	End If
End Sub
Sub Gruppo_Hit(indice)
	Debug.Print "Gruppo_Hit:" & indice
End Sub
Sub Muta_Hit(indice)
	Debug.Print "Muta_Hit"
End Sub
Sub Muro1_Hit
	Debug.Print "Muro1_Hit"
End Sub
Sub Muro1_Unhit
	Debug.Print "Muro1_Unhit"
End Sub
Sub Bersaglio1_Dropped
	Debug.Print "Bersaglio1_Dropped"
End Sub
Sub Bersaglio1_Raised
	Debug.Print "Bersaglio1_Raised"
End Sub
Sub Bersaglio1_Slingshot
	Debug.Print "Bersaglio1_Slingshot"
End Sub
Sub Spinner1_Spin
	Debug.Print "Spinner1_Spin"
End Sub
Sub Spinner1_Hit
	Debug.Print "Spinner1_Hit"
End Sub
Sub Spinner1_LimitEOS(parm)
	Debug.Print "Spinner1_LimitEOS:" & parm
End Sub
Sub Spinner1_LimitBOS(parm)
	Debug.Print "Spinner1_LimitBOS:" & parm
End Sub
Sub Paletta1_Collide(parm)
	Debug.Print "Paletta1_Collide:" & parm
End Sub
Sub Paletta1_Hit
	Debug.Print "Paletta1_Hit"
End Sub
Sub Solo_Spin(indice)
	Debug.Print "Solo_Spin:" & indice
End Sub
Sub Spinner2_Spin
	Debug.Print "Spinner2_Spin"
End Sub
"""

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _ready() -> void:
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		print("==== PONTE SCRIPT FISICA: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	_cancella(RADICE)
	_prova_eventi()
	_prova_timer_100()
	_prova_timer_fotogramma()
	_prova_timer_zero()
	_prova_timer_spegne()
	_prova_timer_cambia_intervallo()
	_prova_timer_alias()
	_prova_pallina()
	_prova_fisica_comandi()
	_prova_scossa()
	_prova_urto_palline()
	_prova_molla_script()
	_prova_luci_vive()
	_prova_fisica_muro()
	_prova_flipper_current_angle()
	_prova_flipper_proprieta()
	_prova_bumper_proprieta()
	_prova_elenchi_limitati()
	_cancella(RADICE)
	print("==== PONTE SCRIPT FISICA: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


## Prepara pack finto + script + cottura finta (editor2d.json della forma vera) + fisica vera (senza prepara():
## nessun oggetto d'urto) e li collega col ponte. dati_parti: nome pezzo -> contenuto del suo JSON.
## Restituisce [st, fisica, ponte, caricato, avviato].
func _prepara(nome_pack: String, script_vbs: String, dati_parti: Dictionary, raccolte: Dictionary) -> Array:
	var pack := RADICE.path_join(nome_pack)
	var cot := RADICE.path_join(nome_pack + "_cottura")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	DirAccess.make_dir_recursive_absolute(pack.path_join("collections"))
	DirAccess.make_dir_recursive_absolute(cot)
	var parti: Array = []
	for p in dati_parti:
		parti.append(str(p))
	var elenco_r: Array = []
	for nome_r in raccolte:
		elenco_r.append(str(nome_r))
	_scritti(pack.path_join("table.json"), JSON.stringify({
		"name": "Tavolo1", "parts": parti, "collections": elenco_r,
	}))
	# S2c2a2: il JSON del pack tiene SOLO il tipo; i valori (timer compresi) stanno nella cottura, forma vera
	# (tavolo.proprieta + elementi[{nome, tipo, proprieta}]). Per i Timer di VPX si usano gli alias Enabled/Interval
	# del loro oggetto di script (PROPS_Timer di VUPIICS); per gli altri pezzi TimerEnabled/TimerInterval.
	var elementi: Array = []
	for p in dati_parti:
		var dati: Dictionary = dati_parti[p]
		var tipo := str(dati.get("$type", "parte"))
		var prop: Dictionary = {"Name": str(p)}
		if tipo == "timer":
			prop["Enabled"] = false
			prop["Interval"] = 100
		else:
			prop["TimerEnabled"] = false
			prop["TimerInterval"] = 100
		for k in dati:
			var chiave := str(k)
			if chiave == "$type":
				continue
			if chiave == "timer_enabled":
				prop["Enabled" if tipo == "timer" else "TimerEnabled"] = dati[k]
			elif chiave == "timer_interval":
				prop["Interval" if tipo == "timer" else "TimerInterval"] = dati[k]
			else:
				prop[chiave] = dati[k]
		_scritti(pack.path_join("parts").path_join(str(p) + ".json"), JSON.stringify({"$type": tipo}))
		elementi.append({"nome": str(p), "tipo": tipo, "proprieta": prop})
	_scritti(cot.path_join("editor2d.json"), JSON.stringify({
		"tavolo": {"proprieta": {"Name": "Tavolo1", "Width": 952.0, "Height": 2115.0}},
		"elementi": elementi,
	}))
	for nome_r in raccolte:
		var d: Dictionary = {"$type": "collection", "parts": raccolte[nome_r]["parts"],
			"fire_events": bool(raccolte[nome_r].get("fire_events", false)),
			"stop_single_events": bool(raccolte[nome_r].get("stop_single_events", false))}
		_scritti(pack.path_join("collections").path_join(str(nome_r) + ".json"), JSON.stringify(d))
	_scritti(pack.path_join("script.vbs"), script_vbs)
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	var caricato: bool = st.carica(motore, pack, [], cot)
	var avviato: bool = caricato and st.avvia()
	var fisica := FisicaVPX.new()
	var ponte = Ponte.new()
	ponte.collega(st, fisica)
	return [st, fisica, ponte, caricato, avviato]


## S2c1a punto 4: Hit/Unhit/Spin/Dropped arrivano alla Sub giusta; raccolta con fire_events → <Raccolta>_Hit(indice)
## prima di Muro1_Hit; raccolta senza fire_events → niente; stop_single_events → niente Sub del pezzo.
func _prova_eventi() -> void:
	var r := _prepara("pack_eventi", SCRIPT_EVENTI, {
			"Muro1": {"$type": "wall"},
			"Bersaglio1": {"$type": "hittarget"},
			"Spinner1": {"$type": "spinner"},
			"Spinner2": {"$type": "spinner"},
			"Paletta1": {"$type": "flipper"},
		}, {
			"Gruppo": {"parts": ["Bersaglio1", "Muro1"], "fire_events": true},
			"Muta": {"parts": ["Muro1"], "fire_events": false},
			"Solo": {"parts": ["Spinner2"], "fire_events": true, "stop_single_events": true},
		})
	var st = r[0]
	var fisica = r[1]
	_prova("eventi: carica() e avvia() veri", bool(r[3]) and bool(r[4]), str(st.rapporto()["errori"]))
	# Predefiniti del timer: Muro1 non li ha nel JSON → 100 ms e spento.
	_prova("eventi: TimerInterval predefinito 100 e TimerEnabled spento",
		str(st.rapporto()["uscita"]) == str(["100", "off"]), str(st.rapporto()["uscita"]))

	var u0: int = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("colpito", "Muro1", null)
	var u: Array = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: colpito → Gruppo_Hit(1) (indice in raccolta) PRIMA di Muro1_Hit",
		str(u) == str(["Gruppo_Hit:1", "Muro1_Hit"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("esce", "Muro1", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: esce → Unhit (Muro1_Unhit)", str(u) == str(["Muro1_Unhit"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("giro", "Spinner1", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: giro → Spin (Spinner1_Spin)", str(u) == str(["Spinner1_Spin"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("abbattuto", "Bersaglio1", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: abbattuto → Dropped (Bersaglio1_Dropped)",
		str(u) == str(["Bersaglio1_Dropped"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("rialzato", "Bersaglio1", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: rialzato → Raised (Bersaglio1_Raised)",
		str(u) == str(["Bersaglio1_Raised"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("fionda", "Bersaglio1", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: fionda → Slingshot (Bersaglio1_Slingshot)",
		str(u) == str(["Bersaglio1_Slingshot"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("entra", "Spinner1", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: entra → Hit (Spinner1_Hit)", str(u) == str(["Spinner1_Hit"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("fine_corsa", "Spinner1", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: fine_corsa → LimitEOS(0) (solo il pezzo, niente raccolte)",
		str(u) == str(["Spinner1_LimitEOS:0"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("a_riposo", "Spinner1", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: a_riposo → LimitBOS(0)", str(u) == str(["Spinner1_LimitBOS:0"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("paletta", "Paletta1", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: paletta → Collide(0), NON Hit", str(u) == str(["Paletta1_Collide:0"]), str(u))
	# 25/12/2026: la velocità dell'urto arriva dal codice VPX (hitflipper.cpp 1046-1050, dispid 9) fino alla Sub, come in VUPIICS
	u0 = (st.rapporto()["uscita"] as Array).size()
	var info_prima: Array = fisica._info_parte
	fisica._info_parte = [["Paletta1", fisica.G_PALETTA], ["Spinner1", fisica.G_SPINNER]]
	fisica._evento_mondo(0, 9, -1, 12.0)
	fisica._evento_mondo(1, 3, -1, 8.0)
	fisica._evento_mondo(1, 4, -1, 5.0)
	fisica._info_parte = info_prima
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: velocità vera in Collide(12), LimitEOS(8), LimitBOS(5)",
		str(u) == str(["Paletta1_Collide:12", "Spinner1_LimitEOS:8", "Spinner1_LimitBOS:5"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("giro", "Spinner2", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: stop_single_events → Solo_Spin(0) e niente Spinner2_Spin",
		str(u) == str(["Solo_Spin:0"]), str(u))

	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("palline", "", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("eventi: «palline» (parte vuota) ignorato", (u as Array).is_empty(), str(u))

	var rp: Dictionary = st.rapporto()
	var ec: Dictionary = rp["eventi_chiamati"]
	_prova("eventi: nessun errore dallo script", (rp["errori"] as Array).is_empty(), str(rp["errori"]))
	_prova("eventi: eventi_chiamati conta Gruppo_Hit 1, Muro1_Hit 1, Muro1_Unhit 1, Spinner1_Spin 1",
		int(ec.get("Gruppo_Hit", 0)) == 1 and int(ec.get("Muro1_Hit", 0)) == 1
			and int(ec.get("Muro1_Unhit", 0)) == 1 and int(ec.get("Spinner1_Spin", 0)) == 1, str(ec))
	_prova("eventi: Muta_Hit NON chiamata (raccolta senza fire_events)",
		not ec.has("Muta_Hit") and not (rp["uscita"] as Array).has("Muta_Hit"), str(ec))
	_prova("eventi: Paletta1_Hit NON chiamata e Spinner2_Spin NON chiamata",
		not ec.has("Paletta1_Hit") and not ec.has("Spinner2_Spin"), str(ec))
	_prova("eventi: Bersaglio1_Dropped, Raised, Slingshot contati 1, LimitEOS/LimitBOS/Collide 2",
		int(ec.get("Bersaglio1_Dropped", 0)) == 1 and int(ec.get("Bersaglio1_Raised", 0)) == 1
			and int(ec.get("Bersaglio1_Slingshot", 0)) == 1 and int(ec.get("Spinner1_LimitEOS", 0)) == 2
			and int(ec.get("Spinner1_LimitBOS", 0)) == 2 and int(ec.get("Paletta1_Collide", 0)) == 2, str(ec))
	_prova("eventi: timer_scattati 0", int(rp["timer_scattati"]) == 0, str(rp["timer_scattati"]))


## S5 (18/12): timer -1 e -2 (Player::FireTimers(-1/-2), hittimer.h 17-18): non scattano col tempo (scatta_timer),
## -2 solo con scatta_timer_fotogramma(-2), -1 solo con (-1). Prima di S5 non scattavano mai (core.vbs: PinMAMEInterval -2).
func _prova_timer_fotogramma() -> void:
	var script := "Sub TimerA_Timer\n\tDebug.Print \"A\"\nEnd Sub\nSub TimerB_Timer\n\tDebug.Print \"B\"\nEnd Sub\n"
	var r := _prepara("pack_tfot", script, {
		"TimerA": {"$type": "timer", "timer_enabled": true, "timer_interval": -1},
		"TimerB": {"$type": "timer", "timer_enabled": true, "timer_interval": -2}}, {})
	var st = r[0]
	_prova("timer -1/-2: carica() e avvia() veri", bool(r[3]) and bool(r[4]), str(st.rapporto()["errori"]))
	for t in [1, 2, 50, 100]:
		st.scatta_timer(t)
	_prova("timer -1/-2: col tempo non scattano", (st.rapporto()["uscita"] as Array).is_empty(), str(st.rapporto()["uscita"]))
	st.scatta_timer_fotogramma(-2)
	_prova("timer -1/-2: FireTimers(-2) fa scattare solo il -2", str(st.rapporto()["uscita"]) == str(["B"]), str(st.rapporto()["uscita"]))
	st.scatta_timer_fotogramma(-1)
	_prova("timer -1/-2: FireTimers(-1) fa scattare solo il -1", str(st.rapporto()["uscita"]) == str(["B", "A"]), str(st.rapporto()["uscita"]))


## S2c1a punto 4: timer 100 → scatta a 100 e 200 (scatta_timer(50), (100), (150), (200)).
func _prova_timer_100() -> void:
	var script := "Sub Timer1_Timer\n\tDebug.Print \"Timer1_Timer\"\nEnd Sub\n"
	var r := _prepara("pack_t100", script, {
		"Timer1": {"$type": "timer", "timer_enabled": true, "timer_interval": 100}}, {})
	var st = r[0]
	_prova("timer 100: carica() e avvia() veri", bool(r[3]) and bool(r[4]), str(st.rapporto()["errori"]))
	st.scatta_timer(50)
	_prova("timer 100: a 50 ms non scatta", (st.rapporto()["uscita"] as Array).is_empty(),
		str(st.rapporto()["uscita"]))
	st.scatta_timer(100)
	_prova("timer 100: a 100 ms scatta una volta",
		str(st.rapporto()["uscita"]) == str(["Timer1_Timer"]), str(st.rapporto()["uscita"]))
	st.scatta_timer(150)
	_prova("timer 100: a 150 ms non scatta",
		str(st.rapporto()["uscita"]) == str(["Timer1_Timer"]), str(st.rapporto()["uscita"]))
	st.scatta_timer(200)
	var rp: Dictionary = st.rapporto()
	_prova("timer 100: a 200 ms scatta la seconda volta",
		str(rp["uscita"]) == str(["Timer1_Timer", "Timer1_Timer"]), str(rp["uscita"]))
	_prova("timer 100: timer_scattati 2", int(rp["timer_scattati"]) == 2, str(rp["timer_scattati"]))
	_prova("timer 100: eventi_chiamati Timer1_Timer 2",
		int((rp["eventi_chiamati"] as Dictionary).get("Timer1_Timer", 0)) == 2, str(rp["eventi_chiamati"]))
	# Al massimo uno scatto per chiamata: un salto di 350 ms fa scattare una volta sola (nextfire va a 400).
	st.scatta_timer(550)
	rp = st.rapporto()
	_prova("timer 100: un salto di 350 ms fa UNA volta per chiamata (scatti 3)",
		int(rp["timer_scattati"]) == 3, str(rp["timer_scattati"]))
	st.scatta_timer(600)
	rp = st.rapporto()
	_prova("timer 100: a 600 ms scatta ancora (scatti 4)", int(rp["timer_scattati"]) == 4,
		str(rp["timer_scattati"]))


## S2c1a punto 4: intervallo 0 → ogni ms (HitTimer: 0 diventa 1); TimerInterval letto grezzo (0).
func _prova_timer_zero() -> void:
	var script := """Sub Tavolo1_Init
	Debug.Print Timer2.TimerInterval
	If Timer2.TimerEnabled Then
		Debug.Print "on"
	Else
		Debug.Print "off"
	End If
End Sub
Sub Timer2_Timer
	Debug.Print "Timer2_Timer"
End Sub
"""
	var r := _prepara("pack_t0", script, {
		"Timer2": {"$type": "timer", "timer_enabled": true, "timer_interval": 0}}, {})
	var st = r[0]
	_prova("timer 0: carica() e avvia() veri", bool(r[3]) and bool(r[4]), str(st.rapporto()["errori"]))
	_prova("timer 0: TimerInterval letto grezzo 0 e TimerEnabled acceso",
		str(st.rapporto()["uscita"]) == str(["0", "on"]), str(st.rapporto()["uscita"]))
	var u0: int = (st.rapporto()["uscita"] as Array).size()
	st.scatta_timer(1)
	st.scatta_timer(2)
	st.scatta_timer(3)
	var u: Array = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("timer 0: scatta a 1, 2 e 3 ms (intervallo 1 ms)",
		str(u) == str(["Timer2_Timer", "Timer2_Timer", "Timer2_Timer"]), str(u))
	_prova("timer 0: timer_scattati 3", int(st.rapporto()["timer_scattati"]) == 3,
		str(st.rapporto()["timer_scattati"]))


## S2c1a punto 4: TimerEnabled = False nella Sub _Timer → il timer si ferma.
func _prova_timer_spegne() -> void:
	var script := """Sub Timer3_Timer
	Debug.Print "Timer3_Timer"
	Timer3.TimerEnabled = False
End Sub
"""
	var r := _prepara("pack_tspegne", script, {
		"Timer3": {"$type": "timer", "timer_enabled": true, "timer_interval": 100}}, {})
	var st = r[0]
	_prova("timer spegne: carica() e avvia() veri", bool(r[3]) and bool(r[4]), str(st.rapporto()["errori"]))
	st.scatta_timer(100)
	st.scatta_timer(150)
	st.scatta_timer(200)
	st.scatta_timer(300)
	var rp: Dictionary = st.rapporto()
	_prova("timer spegne: scatta una volta sola e poi si ferma",
		str(rp["uscita"]) == str(["Timer3_Timer"]), str(rp["uscita"]))
	_prova("timer spegne: timer_scattati 1", int(rp["timer_scattati"]) == 1, str(rp["timer_scattati"]))


## S2c1a punto 4: intervallo cambiato dallo script → nuovo ritmo da «ora» (SetInterval: m_nextfire = ora + nuovo).
func _prova_timer_cambia_intervallo() -> void:
	var script := """contatore = 0
Sub Timer4_Timer
	Debug.Print "Timer4_Timer"
	If contatore = 0 Then
		Timer4.TimerInterval = 50
		contatore = 1
	End If
End Sub
"""
	var r := _prepara("pack_tritmo", script, {
		"Timer4": {"$type": "timer", "timer_enabled": true, "timer_interval": 100}}, {})
	var st = r[0]
	_prova("timer ritmo: carica() e avvia() veri", bool(r[3]) and bool(r[4]), str(st.rapporto()["errori"]))
	st.scatta_timer(99)
	_prova("timer ritmo: a 99 ms non scatta (prima a 100)", int(st.rapporto()["timer_scattati"]) == 0,
		str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(100)
	_prova("timer ritmo: a 100 ms scatta e cambia intervallo a 50",
		int(st.rapporto()["timer_scattati"]) == 1, str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(120)
	_prova("timer ritmo: a 120 ms NON scatta (nuovo ritmo da ora: 150)",
		int(st.rapporto()["timer_scattati"]) == 1, str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(150)
	_prova("timer ritmo: a 150 ms scatta", int(st.rapporto()["timer_scattati"]) == 2,
		str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(199)
	_prova("timer ritmo: a 199 ms non scatta", int(st.rapporto()["timer_scattati"]) == 2,
		str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(200)
	_prova("timer ritmo: a 200 ms scatta", int(st.rapporto()["timer_scattati"]) == 3,
		str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(250)
	_prova("timer ritmo: a 250 ms scatta", int(st.rapporto()["timer_scattati"]) == 4,
		str(st.rapporto()["timer_scattati"]))
	var rp: Dictionary = st.rapporto()
	_prova("timer ritmo: TimerInterval letto dallo script = 50 (grezzo)",
		int(st._timer[int(st._per_nome["timer4"])]["raw"]) == 50,
		str(st._timer[int(st._per_nome["timer4"])]))
	_prova("timer ritmo: nessun errore", (rp["errori"] as Array).is_empty(), str(rp["errori"]))


## S2c2b2b: i pezzi di tipo Timer si guidano con gli alias Enabled/Interval (timer.h 78-81, vpinball.idl ITimer):
func _prova_timer_alias() -> void:
	var script := """Option Explicit
Dim n
Sub Tavolo1_Init
	Timer5.Enabled = True
	Debug.Print "int=" & Timer5.Interval
End Sub
Sub Timer5_Timer
	n = n + 1
	Debug.Print "Timer5_Timer"
	If n = 1 Then Timer5.Interval = 50
	If n = 3 Then Timer5.Enabled = False
End Sub
"""
	var r := _prepara("pack_talias", script, {
		"Timer5": {"$type": "timer", "timer_enabled": false, "timer_interval": 100}}, {})
	var st = r[0]
	_prova("timer alias: carica() e avvia() veri", bool(r[3]) and bool(r[4]), str(st.rapporto()["errori"]))
	var u0: int = (st.rapporto()["uscita"] as Array).size()
	_prova("timer alias: Interval letto dallo script = 100", (st.rapporto()["uscita"] as Array).has("int=100"),
		str((st.rapporto()["uscita"] as Array).slice(0, 3)))
	st.scatta_timer(99)
	_prova("timer alias: acceso da Enabled = True non scatta a 99 ms",
		int(st.rapporto()["timer_scattati"]) == 0, str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(100)
	_prova("timer alias: a 100 ms scatta una volta",
		int(st.rapporto()["timer_scattati"]) == 1, str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(120)
	st.scatta_timer(149)
	_prova("timer alias: dopo Interval = 50 a 120 e 149 ms non scatta",
		int(st.rapporto()["timer_scattati"]) == 1, str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(150)
	_prova("timer alias: a 150 ms scatta", int(st.rapporto()["timer_scattati"]) == 2,
		str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(199)
	_prova("timer alias: a 199 ms non scatta", int(st.rapporto()["timer_scattati"]) == 2,
		str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(200)
	_prova("timer alias: a 200 ms scatta", int(st.rapporto()["timer_scattati"]) == 3,
		str(st.rapporto()["timer_scattati"]))
	st.scatta_timer(300)
	_prova("timer alias: Enabled = False nella Sub lo ferma",
		int(st.rapporto()["timer_scattati"]) == 3, str(st.rapporto()["timer_scattati"]))
	var u: Array = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("timer alias: la Sub Timer è partita tre volte",
		u.count("Timer5_Timer") == 3, str(u))
	_prova("timer alias: Interval scritto dallo script = 50 (grezzo)",
		int(st._timer[int(st._per_nome["timer5"])]["raw"]) == 50,
		str(st._timer[int(st._per_nome["timer5"])]))


## S2c2a: la pallina vista dallo script (ActiveBall, GetBalls, proprietà fisiche su FisicaVPX vera).
func _prova_pallina() -> void:
	var script := """Option Explicit
Sub Muro1_Hit
	Dim b
	Set b = ActiveBall
	Debug.Print "x=" & b.X
	Debug.Print "vx=" & b.VelX
	b.VelX = 0
End Sub
Sub Muro1_Unhit
	Debug.Print "ax=" & ActiveBall.X
End Sub
Sub TimerP_Timer
	Debug.Print "ub=" & UBound(GetBalls)
End Sub
"""
	var r := _prepara("pack_pallina", script, {
		"Muro1": {"$type": "wall"},
		"TimerP": {"$type": "timer", "timer_enabled": true, "timer_interval": 10}}, {})
	var st = r[0]
	var fisica = r[1]
	_prova("pallina: carica() e avvia() veri", bool(r[3]) and bool(r[4]), str(st.rapporto()["errori"]))
	var b = fisica.nuova_pallina(Vector3(100, 200, 25), Vector3(5, -3, 0))
	var u0: int = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("colpito", "Muro1", b)
	var u: Array = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("pallina: ActiveBall.X = posizione e ActiveBall.VelX = velocità vera",
		str(u) == str(["x=100", "vx=5"]), str(u))
	_prova("pallina: ActiveBall.VelX = 0 arriva alla pallina vera", b.vel.x == 0.0, str(b.vel))
	u0 = (st.rapporto()["uscita"] as Array).size()
	fisica.evento("esce", "Muro1", null)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("pallina: fuori dall'evento ActiveBall resta l'ultima (come VPX)",
		str(u) == str(["ax=100"]), str(u))
	u0 = (st.rapporto()["uscita"] as Array).size()
	st.scatta_timer(10)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("pallina: UBound(GetBalls) = 0 con una pallina", str(u) == str(["ub=0"]), str(u))
	fisica.nuova_pallina(Vector3(10, 20, 25))
	u0 = (st.rapporto()["uscita"] as Array).size()
	st.scatta_timer(20)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("pallina: UBound(GetBalls) = 1 con due palline", str(u) == str(["ub=1"]), str(u))
	fisica.togli_pallina(b)
	for x in fisica.palline.duplicate():
		fisica.togli_pallina(x)
	u0 = (st.rapporto()["uscita"] as Array).size()
	st.scatta_timer(30)
	u = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("pallina: nessuna pallina → UBound(GetBalls) = -1 (array vuoto, come VPX)",
		str(u) == str(["ub=-1"]), str(u))
	_prova("pallina: nessun errore dallo script", (st.rapporto()["errori"] as Array).is_empty(),
		str(st.rapporto()["errori"]))


func _scritti(percorso: String, testo: String) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	f.store_string(testo)
	f.close()


func _cancella(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(dir.path_join(f))
	for sub in d.get_directories():
		_cancella(dir.path_join(sub))
	DirAccess.remove_absolute(dir)


## S2c2b1: lo script comanda la fisica vera (CreateBall/Kick/DestroyBall/IsDropped/RotateToEnd).
func _js_base() -> Dictionary:
	return {
		"formato_editor": 3,
		"pallina": {"raggio": 25.0, "massa": 1.0},
		"tavolo": {"bordi": [0.0, 0.0, 1200.0, 2000.0]},
		"fisica": {
			"profilo_fisico": "10.8", "gravita": [0.0, 0.0, 0.0],
			"gravita_terra": 1.8175100088119507,
			"unita": {"lunghezza": "VPU", "tempo": "VPT=10ms", "vpu_per_mm": 50.0 / 26.9875},
			"molle": [], "bumper": [], "fionde": [], "palette": [],
			"piano": {"attrito": 0.0, "elasticita": 0.0, "caduta_elasticita": 0.0, "dispersione_gradi": 0.0},
			"vetro": [400.0, 400.0], "difficolta": 0.5, "dispersione_dura_gradi": 0.0, "piano_implicito": true,
		},
		"materiali": [], "elementi": [], "urti_tutti": [],
	}


func _prepara_fisica(nome_pack: String, script_vbs: String, pezzi: Dictionary, fisica_js: Dictionary) -> Array:
	var pack := RADICE.path_join(nome_pack)
	var cot := RADICE.path_join(nome_pack + "_cottura")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	DirAccess.make_dir_recursive_absolute(pack.path_join("collections"))
	DirAccess.make_dir_recursive_absolute(cot)
	var js := _js_base()
	for k in fisica_js:
		if k == "fisica":
			for kk in (fisica_js[k] as Dictionary):
				js["fisica"][kk] = fisica_js[k][kk]
		elif k == "formato_editor":
			js[k] = fisica_js[k]
		else:
			js[k] = fisica_js[k]
	var parti: Array = []
	for pnome in pezzi:
		parti.append(str(pnome))
		var pz: Dictionary = pezzi[pnome]
		_scritti(pack.path_join("parts").path_join(str(pnome) + ".json"), JSON.stringify({"$type": str(pz["tipo"])}))
		(js["elementi"] as Array).append({"nome": str(pnome), "tipo": str(pz.get("tipo_cot", pz["tipo"])), "proprieta": pz["prop"]})
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1", "parts": parti, "collections": []}))
	_scritti(pack.path_join("script.vbs"), script_vbs)
	_scritti(cot.path_join("editor2d.json"), JSON.stringify(js))
	var r := CaricaVPX.da_info(js, 0)
	var fisica: FisicaVPX = r["fisica"]
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	var caricato: bool = st.carica(motore, pack, [], cot)
	var ponte = Ponte.new()
	ponte.collega(st, fisica)
	var avviato: bool = caricato and st.avvia()
	return [st, fisica, ponte, caricato, avviato]


func _buca_js() -> Dictionary:
	return {"tipo": "sensore", "ruolo": "kicker", "parte": "Kicker1", "p": [100.0, 200.0, 25.0],
		"box": [75.0, 175.0, 0.0, 125.0, 225.0, 40.0], "attivo": true, "eventi": true}


func _muro_js() -> Dictionary:
	return {"tipo": "linea", "ruolo": "", "parte": "Muro1", "p": [500.0, 100.0, 500.0, 300.0],
		"box": [499.0, 100.0, 0.0, 501.0, 300.0, 50.0], "attivo": true, "elasticita": 0.3, "attrito": 0.0,
		"dispersione_gradi": 0.0, "soglia": 0.0}


func _prova_fisica_comandi() -> void:
	var script := """Option Explicit
Dim b
Sub Tavolo1_Init
	Set b = Kicker1.CreateBall
	Kicker1.Kick 90, 10
	Paletta1.RotateToEnd
End Sub
Sub TPalle_Timer
	TPalle.TimerEnabled = False
	Debug.Print "n=" & (UBound(GetBalls) + 1)
End Sub
Sub TDrop_Timer
	TDrop.TimerEnabled = False
	If Target1.IsDropped = 0 Then Debug.Print "su=0"
	Target1.IsDropped = 1
	If Target1.IsDropped = 1 Then Debug.Print "giu=1"
	If Target1.IsDropped Then Debug.Print "giu vero"
End Sub
Sub TDestroy_Timer
	TDestroy.TimerEnabled = False
	Set b = Kicker1.CreateBall
End Sub
Sub TDestroy2_Timer
	TDestroy2.TimerEnabled = False
	Kicker1.DestroyBall
End Sub
"""
	var pezzi := {
		"Kicker1": {"tipo": "kicker", "prop": {"Name": "Kicker1", "Enabled": true, "Legacy": true, "FallThrough": false, "HitAccuracy": 0.7, "Scatter": 0.0, "TimerEnabled": false, "TimerInterval": 100}},
		"Muro1": {"tipo": "surface", "tipo_cot": "muro", "prop": {"Name": "Muro1", "CanDrop": false, "Collidable": true, "IsDropped": false, "TimerEnabled": false, "TimerInterval": 100}},
		"Target1": {"tipo": "hittarget", "tipo_cot": "bersaglio", "prop": {"Name": "Target1", "DrawStyle": 2, "DropSpeed": 0.5, "RaiseDelay": 100, "HasHitEvent": true, "IsDropped": false, "Visible": true, "TimerEnabled": false, "TimerInterval": 100}},
		"Paletta1": {"tipo": "flipper", "tipo_cot": "paletta", "prop": {"Name": "Paletta1", "TimerEnabled": false, "TimerInterval": 100}},
		"TPalle": {"tipo": "timer", "prop": {"Name": "TPalle", "Enabled": true, "Interval": 10}},
		"TDrop": {"tipo": "timer", "prop": {"Name": "TDrop", "Enabled": true, "Interval": 20}},
		"TDestroy": {"tipo": "timer", "prop": {"Name": "TDestroy", "Enabled": true, "Interval": 30}},
		"TDestroy2": {"tipo": "timer", "prop": {"Name": "TDestroy2", "Enabled": true, "Interval": 40}},
	}
	var fjs := {"fisica": {"palette": [{"parte": "Paletta1", "centro": [150.0, 600.0], "raggio_base": 20.0, "raggio_punta": 10.0, "lunghezza": 100.0, "angolo_inizio": 120.0, "angolo_fine": 60.0, "forza": 3600.0, "ritorno": 0.07, "massa": 1.0, "salita_bobina": 0.0, "smorzamento_fine": 0.75, "angolo_smorzamento": 10.0, "elasticita": 0.7, "caduta_elasticita": 0.5, "attrito": 0.25, "dispersione_gradi": 0.0}]},
		"urti_tutti": [_buca_js(), _muro_js(), {"tipo": "linea", "ruolo": "bersaglio", "parte": "Target1", "p": [800.0, 100.0, 800.0, 200.0],
			"box": [799.0, 100.0, 0.0, 801.0, 200.0, 50.0], "attivo": true, "eventi": true, "elasticita": 0.3, "attrito": 0.1, "dispersione_gradi": 0.0, "soglia": 0.0},
			{"tipo": "paletta", "parte": "Paletta1", "box": [40.0, 500.0, 0.0, 260.0, 700.0, 50.0], "attivo": true, "elasticita": 0.7, "caduta_elasticita": 0.5, "attrito": 0.25, "dispersione_gradi": 0.0, "soglia": 0.0}]}
	var r := _prepara_fisica("pack_fisco", script, pezzi, fjs)
	var st = r[0]
	var fisica: FisicaVPX = r[1]
	_prova("fisica: carica() e avvia() veri", bool(r[3]) and bool(r[4]), str(st.rapporto()["errori"]))
	_prova("fisica: CreateBall in buca -> pallina in FisicaVPX", fisica.palline.size() == 1, str(fisica.palline.size()))
	var b = fisica.palline[0] if fisica.palline.size() > 0 else null
	_prova("fisica: pallina creata con raggio 25 massa 1", b != null and is_equal_approx(b.radius, 25.0) and is_equal_approx(b.mass, 1.0))
	_prova("fisica: Kick 90,10 -> velocita (10,0,0) come kicker.cpp", b != null and absf(b.vel.x - 10.0) < 0.001 and absf(b.vel.y) < 0.001 and absf(b.vel.z) < 0.001, str(b.vel) if b else "no")
	var pt = fisica.palette[0] if fisica.palette.size() > 0 else null
	_prova("fisica: RotateToEnd -> paletta premuta", pt != null and pt.sol_state, str(pt.sol_state) if pt else "no")
	var u0: int = (st.rapporto()["uscita"] as Array).size()
	st.scatta_timer(10)
	var u: Array = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("fisica: pallina creata presente in GetBalls (n=1)", u.has("n=1"), str(u))
	st.scatta_timer(20)
	var bz = fisica.bersaglio("Target1")
	_prova("fisica: Target1.IsDropped = 1 -> bersaglio giu nella fisica", bz != null and bz.is_dropped, str(bz.is_dropped) if bz else "no")
	var u2: Array = (st.rapporto()["uscita"] as Array).slice(u0)
	_prova("fisica: IsDropped letto dallo script vale 1 e 0 come VUPIICS", u2.has("su=0") and u2.has("giu=1") and u2.has("giu vero"), str(u2))
	st.scatta_timer(30)
	_prova("fisica: seconda CreateBall in buca -> seconda pallina (2)", fisica.palline.size() == 2, str(fisica.palline.size()))
	st.scatta_timer(40)
	_prova("fisica: DestroyBall -> pallina tolta (resta 1)", fisica.palline.size() == 1, str(fisica.palline.size()))
	if pt != null:
		fisica.avanza_ms(100)
	_prova("fisica: paletta si alza (angolo verso fine)", pt != null and pt.angle_cur < pt.angle_start - 0.05, str(pt.angle_cur) if pt else "no")
	_prova("fisica: nessun errore dallo script", (st.rapporto()["errori"] as Array).is_empty(), str(st.rapporto()["errori"]))


## 25/12/2026: Nudge angolo, forza dello script -> modello del mobile di VUPIICS (KeyboardNudge.cpp, CabModel). Prima non faceva nulla.
## Urto fra due palline → OnBallBallCollision(ball1, ball2, velocity) una volta sola; palline appoggiate: nessun urto.
func _prova_urto_palline() -> void:
	var vbs := "Dim n, v, r1, r2\nn = 0\nSub OnBallBallCollision(ball1, ball2, velocity)\n\tn = n + 1\n\tv = velocity\n\tr1 = ball1.ID\n\tr2 = ball2.ID\n\tMuro1.TimerInterval = n * 1000 + CInt(velocity)\n\tMuro1.UserValue = (ball1.X < ball2.X) & \" \" & (ball1.ID <> ball2.ID)\nEnd Sub\n"
	var pezzi := {"Muro1": {"tipo": "wall", "tipo_cot": "muro", "prop": {"Name": "Muro1", "TimerEnabled": false, "TimerInterval": 7}}}
	var r := _prepara_fisica("pack_urto_palline", vbs, pezzi, {"urti_tutti": [_muro_js()]})
	var st = r[0]
	var f: FisicaVPX = r[1]
	f.nuova_pallina(Vector3(100, 200, 25), Vector3(20, 0, 0), 25, 1)
	f.nuova_pallina(Vector3(250, 200, 25), Vector3(0, 0, 0), 25, 1)
	f.avanza_ms(100)
	_prova("urto palline: OnBallBallCollision chiamata una volta", int(st._eventi_chiamati.get("OnBallBallCollision", 0)) == 1, str(st._eventi_chiamati))
	var i := int(st.valore_pezzo("Muro1", "TimerInterval", 0))
	_prova("urto palline: velocita' vera (circa 20)", i >= 1017 and i <= 1021, str(i))
	_prova("urto palline: due palline diverse", str(st.valore_pezzo("Muro1", "UserValue", "")).ends_with("True"), str(st.valore_pezzo("Muro1", "UserValue", "")))
	_prova("urto palline: nessun errore dallo script", (st.rapporto()["errori"] as Array).is_empty(), str(st.rapporto()["errori"]))
	var r0 := _prepara_fisica("pack_urto_ferme", vbs, pezzi, {"urti_tutti": [_muro_js()]})
	var f0: FisicaVPX = r0[1]
	f0.nuova_pallina(Vector3(100, 200, 25), Vector3(0, 0, 0), 25, 1)
	f0.nuova_pallina(Vector3(150, 200, 25), Vector3(0, 0, 0), 25, 1)
	f0.avanza_ms(500)
	_prova("urto palline: appoggiate e ferme, nessuna chiamata", int(r0[0]._eventi_chiamati.get("OnBallBallCollision", 0)) == 0, str(r0[0]._eventi_chiamati))


## Plunger.PullBack / Fire / AutoPlunger dallo script (Plunger::PullBack, Fire, put_*, parts/plunger.cpp 938-1376).
func _molla_script(nome: String, corpo: String, ms := 300) -> Array:
	var vbs := "Dim p\nSub Tavolo1_Init\n" + corpo + "End Sub\n"
	var pezzi := {"Molla1": {"tipo": "plunger", "tipo_cot": "molla", "prop": {"Name": "Molla1", "X": 300.0, "Y": 800.0, "Width": 25.0,
		"Height": 20.0, "Stroke": 180.0, "ParkPosition": 0.1667, "FireSpeed": 100.0, "PullSpeed": 0.3, "MechStrength": 85.0, "MomentumXfer": 1.0,
		"ScatterVelocity": 0.0, "AutoPlunger": false, "MechPlunger": true}}}
	var r := _prepara_fisica(nome, vbs, pezzi, {"urti_tutti": [{"tipo": "molla", "parte": "Molla1", "box": [275.0, 620.0, 0.0, 325.0, 820.0, 50.0], "attivo": true,
		"elasticita": 0.3, "attrito": 0.0, "dispersione_gradi": 0.0, "soglia": 0.0}]})
	var f: FisicaVPX = r[1]
	var m = f.molle[0] if f.molle.size() else null
	var su := 0.0
	var b = f.nuova_pallina(Vector3(300, 620, 25), Vector3.ZERO, 25, 1)
	for i in ms:
		f.avanza_ms(1)
		su = minf(su, b.vel.y)
	return [r[0], f, m, su]


func _prova_molla_script() -> void:
	var a := _molla_script("pack_molla_a", "\tMolla1.AutoPlunger = True\n\tMolla1.PullBack\n\tMolla1.Fire\n\tMolla1.AutoPlunger = False\n")
	_prova("molla: nella fisica", a[2] != null)
	_prova("molla: AutoPlunger + PullBack + Fire dallo script lanciano forte la pallina", a[3] < -20.0, str(a[3]))
	var b := _molla_script("pack_molla_b", "\tMolla1.PullBack\n\tMolla1.Fire\n")
	_prova("molla: senza AutoPlunger, tirata e lasciata subito, lancia piano", b[3] > -5.0, str(b[3]))
	var c := _molla_script("pack_molla_c", "\tMolla1.PullBack\n", 1500)
	var st = c[0]
	var parte := int(st._per_nome.get("molla1", -1))
	var pos: Array = st._chiamata(parte, "Position", 2, [])
	_prova("molla: PullBack la tira fino in fondo, Position = 25", pos.size() > 1 and pos[1] != null and absf(float(pos[1]) - 25.0) < 0.1, str(pos))
	st._chiamata(parte, "FireSpeed", 1, [50.0])
	_prova("molla: FireSpeed scritto e riletto", absf(float(st._chiamata(parte, "FireSpeed", 0, [])[1]) - 50.0) < 0.001)
	_prova("molla: AutoPlunger riletto spento", not bool(st._chiamata(int(a[0]._per_nome["molla1"]), "AutoPlunger", 0, [])[1]))
	_prova("molla: lo script che la comanda si riconosce", st.comanda_molla("Molla1") and not st.comanda_molla("Molla2"))
	_prova("molla: nessun errore dallo script", (st.rapporto()["errori"] as Array).is_empty() and (a[0].rapporto()["errori"] as Array).is_empty(), str(st.rapporto()["errori"]) + str(a[0].rapporto()["errori"]))


## Light.GetInPlayState / GetInPlayStateBool / GetInPlayIntensity (light.cpp 1389-1407): lo stato che si vede, sequenze comprese.
func _prova_luci_vive() -> void:
	var luce := {"tipo": "light", "tipo_cot": "luce", "prop": {"Name": "Luce1", "State": 0, "Intensity": 10.0, "IntensityScale": 1.0, "BlinkPattern": "10", "BlinkInterval": 100}}
	var vbs := "Dim a, b, c, d\nSub Tavolo1_Init\n\ta = Luce1.GetInPlayStateBool\n\tLuce1.State = 1\n\tb = Luce1.GetInPlayStateBool\n\tc = Luce1.GetInPlayIntensity\n\tIf a = 0 And b = -1 And c = 10 Then d = 7\nEnd Sub\nSub Esito\n\tLuce1.UserValue = d\nEnd Sub\n"
	var st = _prepara_fisica("pack_luci_vive", vbs, {"Luce1": luce}, {})[0]
	var parte := int(st._per_nome.get("luce1", -1))
	_prova("luce viva: spenta 0, accesa -1, intensità 10 dentro lo script", int(_uscita_luce(st, parte)) == 7, str(_uscita_luce(st, parte)))
	st._chiamata(parte, "State", 1, [2])
	var visti := {}
	for i in 4:
		st._tempo_ms += 100
		visti[st._chiamata(parte, "GetInPlayStateBool", 2, [])[1]] = true
	_prova("luce viva: lampeggiante, segue lo schema acceso/spento", visti.has(true) and visti.has(false), str(visti))
	_prova("luce viva: GetInPlayState = 2 mentre lampeggia", float(st._chiamata(parte, "GetInPlayState", 2, [])[1]) == 2.0)
	st.luci_vive = func(nome: String, cosa: String): return {"getinplaystate": 1.0, "getinplaystatebool": true, "getinplayintensity": 3.5}[cosa] if nome == "luce1" else null
	_prova("luce viva: con la grafica accesa risponde la luce vera", absf(float(st._chiamata(parte, "GetInPlayIntensity", 2, [])[1]) - 3.5) < 0.001)


func _uscita_luce(st, parte: int):
	st._chiama_evento_sub("Esito", [])
	return st._memoria.get("%d:uservalue" % parte, 0)


func _prova_scossa() -> void:
	var pezzi := {"Kicker1": {"tipo": "kicker", "prop": {"Name": "Kicker1", "Enabled": true, "Legacy": true, "FallThrough": false, "HitAccuracy": 0.7, "Scatter": 0.0, "TimerEnabled": false, "TimerInterval": 100}}}
	var arrivi := {}
	for c in [["ferma", ""], ["sinistra", "Nudge 90, 8"], ["destra", "Nudge 270, 8"], ["avanti", "Nudge 0, 9"], ["dopo", ""]]:
		var r := _prepara_fisica("pack_scossa_" + c[0], "Dim b\nSub Tavolo1_Init\n\tSet b = Kicker1.CreateBall\n\tKicker1.Kick 180, 5\n\t%s\nEnd Sub\n" % c[1], pezzi, {"urti_tutti": [_buca_js()]})
		var fisica: FisicaVPX = r[1]
		fisica.avanza_ms(60)
		arrivi[c[0]] = fisica.palline[0].pos if fisica.palline.size() > 0 else Vector3.INF
	print("scossa: ", arrivi)
	var f: Vector3 = arrivi["ferma"]
	_prova("scossa: Nudge 90 sposta la pallina di lato", absf(arrivi["sinistra"].x - f.x) > 1.0, str(arrivi["sinistra"] - f))
	_prova("scossa: Nudge 270 = lato opposto, stessa misura", absf((arrivi["destra"].x - f.x) + (arrivi["sinistra"].x - f.x)) < 0.05)
	_prova("scossa: Nudge 0 la sposta in lungo e non di lato", absf(arrivi["avanti"].y - f.y) > 1.0 and absf(arrivi["avanti"].x - f.x) < 0.01, str(arrivi["avanti"] - f))
	_prova("scossa: tavolo nuovo senza scossa = identico", arrivi["dopo"] == f, str(arrivi["dopo"] - f))


## S2c2b1d: Flipper.CurrentAngle letto dallo script = angolo VIVO in gradi, come Flipper::get_CurrentAngle di VUPIICS
## (src/parts/flipper.cpp 884-891: RADTOANG(m_flipperMover.m_angleCur)), NON il valore della cottura.
func _prova_flipper_current_angle() -> void:
	var script := """Option Explicit
Dim a0
Sub Tavolo1_Init
	a0 = Paletta1.CurrentAngle
	Debug.Print "a0"
	Paletta1.RotateToEnd
End Sub
Sub T1_Timer
	T1.TimerEnabled = False
	If Paletta1.CurrentAngle < a0 - 1 Then
		Debug.Print "vivo"
	Else
		Debug.Print "fermo"
	End If
End Sub
"""
	# Nella cottura CurrentAngle vale 999: se lo script leggesse il valore della cottura (come faceva prima) a0
	# sarebbe 999 e la prova sotto fallirebbe.
	var pezzi := {
		"Paletta1": {"tipo": "flipper", "tipo_cot": "paletta", "prop": {"Name": "Paletta1", "CurrentAngle": 999.0,
			"StartAngle": 120.0, "EndAngle": 60.0, "TimerEnabled": false, "TimerInterval": 100}},
		"T1": {"tipo": "timer", "prop": {"Name": "T1", "Enabled": true, "Interval": 20}},
	}
	var fjs := {"fisica": {"palette": [{"parte": "Paletta1", "centro": [150.0, 600.0], "raggio_base": 20.0,
		"raggio_punta": 10.0, "lunghezza": 100.0, "angolo_inizio": 120.0, "angolo_fine": 60.0, "forza": 3600.0,
		"ritorno": 0.07, "massa": 1.0, "salita_bobina": 0.0, "smorzamento_fine": 0.75, "angolo_smorzamento": 10.0,
		"elasticita": 0.7, "caduta_elasticita": 0.5, "attrito": 0.25, "dispersione_gradi": 0.0}]},
		"urti_tutti": [{"tipo": "paletta", "parte": "Paletta1", "box": [40.0, 500.0, 0.0, 260.0, 700.0, 50.0],
			"attivo": true, "elasticita": 0.7, "caduta_elasticita": 0.5, "attrito": 0.25, "dispersione_gradi": 0.0,
			"soglia": 0.0}]}
	var r := _prepara_fisica("pack_flipper_ang", script, pezzi, fjs)
	var st = r[0]
	var fisica: FisicaVPX = r[1]
	_prova("flipper angolo: carica() e avvia() veri", bool(r[3]) and bool(r[4]), str(st.rapporto()["errori"]))
	var pt = fisica.palette[0] if fisica.palette.size() > 0 else null
	var parte: int = int(st._per_nome.get("paletta1", -1))
	var v0: Array = st._chiamata(parte, "CurrentAngle", 0, [])
	var a0 := float(v0[1]) if v0.size() > 1 and v0[1] != null else -1.0
	_prova("flipper angolo: a riposo CurrentAngle = StartAngle vivo (120°), non il valore della cottura (999)",
		pt != null and absf(a0 - 120.0) < 0.01, str(a0))
	_prova("flipper angolo: a riposo CurrentAngle = RADTOANG(angle_cur) della paletta vera (gradi)",
		pt != null and a0 == ScriptTavoloVPX._radtoang(pt.angle_cur), "%s contro %s" % [str(a0), str(ScriptTavoloVPX._radtoang(pt.angle_cur))])
	# La paletta si alza (RotateToEnd in Init) e si fanno 30 ms di fisica: l'angolo vivo è sceso verso EndAngle.
	if pt != null:
		fisica.avanza_ms(30)
	var v1: Array = st._chiamata(parte, "CurrentAngle", 0, [])
	var a1 := float(v1[1]) if v1.size() > 1 and v1[1] != null else -1.0
	_prova("flipper angolo: dopo 30 ms di paletta alzata CurrentAngle è l'angolo VIVO (sceso di oltre 1°)",
		pt != null and a1 < a0 - 1.0, "%s da %s" % [str(a1), str(a0)])
	_prova("flipper angolo: CurrentAngle dopo 30 ms = RADTOANG(angle_cur) della paletta vera",
		pt != null and a1 == ScriptTavoloVPX._radtoang(pt.angle_cur), "%s contro %s" % [str(a1), str(ScriptTavoloVPX._radtoang(pt.angle_cur))])
	# Dallo script (timer T1 a 20 ms): la lettura attraverso il motore VBScript vede lo stesso angolo vivo.
	st.scatta_timer(20)
	var u: Array = st.rapporto()["uscita"]
	_prova("flipper angolo: lo script legge CurrentAngle vivo (Init, poi «vivo» col timer a 20 ms)",
		str(u) == str(["a0", "vivo"]), str(u))
	# Paletta senza fisica (m_phitflipper nullo in VPX): risponde m_d.m_StartAngle, cioè il valore della cottura.
	var v2: Array = st._chiamata(parte, "CurrentAngle", 0, [])
	_prova("flipper angolo: nessuna scrittura di CurrentAngle in memoria (la lettura non sporca lo stato)",
		not st._memoria.has("%d:currentangle" % parte), str(st._memoria.keys()))
	_prova("flipper angolo: nessun errore dallo script", (st.rapporto()["errori"] as Array).is_empty(),
		str(st.rapporto()["errori"]))


func _prova_fisica_muro() -> void:
	var pezzi := {"Muro1": {"tipo": "surface", "tipo_cot": "muro", "prop": {"Name": "Muro1", "CanDrop": false, "Collidable": true, "IsDropped": false, "TimerEnabled": false, "TimerInterval": 100}}}
	var script0 := "Sub Tavolo1_Init\n\tMuro1.Collidable = 0\nEnd Sub\n"
	var r0 := _prepara_fisica("pack_muro0", script0, pezzi, {"urti_tutti": [_muro_js()]})
	var st0 = r0[0]
	var f0: FisicaVPX = r0[1]
	_prova("muro: carica() e avvia() veri (Collidable=0)", bool(r0[3]) and bool(r0[4]), str(st0.rapporto()["errori"]))
	var b0 = f0.nuova_pallina(Vector3(300, 200, 25), Vector3(20, 0, 0), 25, 1)
	f0.avanza_ms(120)
	_prova("muro: Collidable=False -> il muro NON ferma la pallina", b0.pos.x > 520.0, str(b0.pos))
	var script1 := "Sub Tavolo1_Init\n\tMuro1.Collidable = 1\nEnd Sub\n"
	var r1 := _prepara_fisica("pack_muro1", script1, pezzi, {"urti_tutti": [_muro_js()]})
	var st1 = r1[0]
	var f1: FisicaVPX = r1[1]
	_prova("muro: carica() e avvia() veri (Collidable=1)", bool(r1[3]) and bool(r1[4]), str(st1.rapporto()["errori"]))
	var b1 = f1.nuova_pallina(Vector3(300, 200, 25), Vector3(20, 0, 0), 25, 1)
	f1.avanza_ms(120)
	_prova("muro: con Collidable=True il muro ferma e rimbalza la pallina", b1.pos.x < 480.0 and b1.vel.x < 0.0, str(b1.pos) + " " + str(b1.vel))
	_prova("muro: nessun errore dallo script", (st0.rapporto()["errori"] as Array).is_empty() and (st1.rapporto()["errori"] as Array).is_empty(), str(st0.rapporto()["errori"]) + str(st1.rapporto()["errori"]))

## P1f: lo script che cambia Strength a metà corsa (trucco «Real Time Flipper» di Attack from Mars) arriva alla fisica
## C++ come VPX (Flipper::put_Strength): la paletta accelera di più; put_/get_ delle altre proprietà fisiche seguono
## Flipper::put_*/get_* (Friction clampata a 0, Return saturato a 1, Enabled).
func _flipper_prop(nome: String, script_vbs: String, con_timer: bool) -> Array:
	var pezzi := {
		"Paletta1": {"tipo": "flipper", "tipo_cot": "paletta", "prop": {"Name": "Paletta1",
			"StartAngle": 120.0, "EndAngle": 60.0, "TimerEnabled": false, "TimerInterval": 100}},
	}
	if con_timer:
		pezzi["T1"] = {"tipo": "timer", "prop": {"Name": "T1", "Enabled": true, "Interval": 20}}
	var fjs := {"fisica": {"palette": [{"parte": "Paletta1", "centro": [150.0, 600.0], "raggio_base": 20.0,
		"raggio_punta": 10.0, "lunghezza": 100.0, "angolo_inizio": 120.0, "angolo_fine": 60.0, "forza": 500.0,
		"ritorno": 0.07, "massa": 1.0, "salita_bobina": 0.0, "smorzamento_fine": 0.75, "angolo_smorzamento": 10.0,
		"elasticita": 0.7, "caduta_elasticita": 0.5, "attrito": 0.25, "dispersione_gradi": 0.0}]},
		"urti_tutti": [{"tipo": "paletta", "parte": "Paletta1", "box": [40.0, 500.0, 0.0, 260.0, 700.0, 50.0],
			"attivo": true, "elasticita": 0.7, "caduta_elasticita": 0.5, "attrito": 0.25, "dispersione_gradi": 0.0,
			"soglia": 0.0}]}
	var r := _prepara_fisica(nome, script_vbs, pezzi, fjs)
	var st = r[0]
	var fisica: FisicaVPX = r[1]
	var pt = fisica.palette[0] if fisica.palette.size() > 0 else null
	for _ms in 30:
		st.scatta_timer(fisica.tempo_ms)
		fisica.avanza_ms(1)
	return [st, fisica, pt, r]


func _prova_flipper_proprieta() -> void:
	var init := "Option Explicit\nSub Tavolo1_Init\n\tPaletta1.RotateToEnd\nEnd Sub\n"
	var script_cambia := init + "Sub T1_Timer\n\tT1.TimerEnabled = False\n\tPaletta1.Strength = 5000\n\tPaletta1.Friction = -1\n\tPaletta1.Return = 5\nEnd Sub\n"
	var ra := _flipper_prop("pack_flprop_a", script_cambia, true)
	var sa = ra[0]
	var pa = ra[2]
	_prova("paletta proprieta: carica() e avvia() veri", bool(ra[3][3]) and bool(ra[3][4]), str(sa.rapporto()["errori"]))
	var rb := _flipper_prop("pack_flprop_b", init, false)
	var pb = rb[2]
	_prova("paletta proprieta: senza cambio di Strength la paletta e' piu' lenta",
		pa != null and pb != null and absf(pa.angle_cur - 2.0943951) > 0.05 and absf(pa.angle_cur - pa.angle_start) > 1.2 * absf(pb.angle_cur - pb.angle_start),
		"con cambio %.5f, senza %.5f (partenza %.5f)" % [pa.angle_cur if pa else -1.0, pb.angle_cur if pb else -1.0, pa.angle_start if pa else -1.0])
	var parte: int = int(sa._per_nome.get("paletta1", -1))
	var vs: Array = sa._chiamata(parte, "Strength", 0, [])
	_prova("paletta proprieta: get Strength = valore scritto (5000)", vs.size() > 1 and vs[1] != null and absf(float(vs[1]) - 5000.0) < 0.01, str(vs))
	var vf: Array = sa._chiamata(parte, "Friction", 0, [])
	_prova("paletta proprieta: get Friction = 0 (clampata come put_Friction)", vf.size() > 1 and vf[1] != null and absf(float(vf[1])) < 0.0001, str(vf))
	var vr: Array = sa._chiamata(parte, "Return", 0, [])
	_prova("paletta proprieta: get Return = 1 (saturate come put_Return)", vr.size() > 1 and vr[1] != null and absf(float(vr[1]) - 1.0) < 0.0001, str(vr))
	_prova("paletta proprieta: nessun errore dallo script", (sa.rapporto()["errori"] as Array).is_empty(), str(sa.rapporto()["errori"]))


## 26/12/2026: Force, Threshold e HasHitEvent del bumper scritte dallo script arrivano al motore, come Bumper::put_*
## (VUPIICS parts/bumper.cpp 763-945). Prima si rileggevano giuste ma la spinta restava quella della cottura.
## Rimbalzo contro un bumper di raggio 45 (velocita' 20, elasticita' 0.3, niente attrito): uscita = 6 + forza.
func _prova_bumper_proprieta() -> void:
	for col_mondo in [true, false]:
		var chi := "motore C++" if col_mondo else "motore GDScript"
		var pezzi := {"Bumper1": {"tipo": "bumper", "prop": {"Name": "Bumper1", "Force": 10.0, "Threshold": 1.0, "HasHitEvent": true, "TimerEnabled": false, "TimerInterval": 100}}}
		var fjs := {"fisica": {"bumper": [{"parte": "Bumper1", "forza": 10.0, "soglia": 1.0, "dispersione_gradi": 0.0, "hit_event": true}]},
			"urti_tutti": [{"tipo": "cerchio", "ruolo": "nulla", "parte": "Bumper1", "p": [500.0, 500.0, 45.0], "box": [455.0, 455.0, 0.0, 545.0, 545.0, 60.0],
				"attivo": true, "eventi": true, "elasticita": 0.3, "caduta_elasticita": 0.0, "attrito": 0.0, "dispersione_gradi": 0.0, "soglia": 1.0}]}
		if not col_mondo:
			OS.set_environment("MOTORE_VPX_MONDO", "0")
		var r := _prepara_fisica("pack_bumper_%s" % col_mondo, "Dim colpi\ncolpi = 0\nSub Bumper1_Hit\n\tcolpi = colpi + 1\nEnd Sub\n", pezzi, fjs)
		var st = r[0]
		var f: FisicaVPX = r[1]
		OS.unset_environment("MOTORE_VPX_MONDO")
		_prova("bumper %s: motore giusto" % chi, (f.mondo != null) == col_mondo, f.perche_gdscript)
		# [istruzione, velocita' di uscita attesa, colpi attesi in piu', velocita' di arrivo]
		for c in [["", 16.0, 1, 20.0], ["Bumper1.Force = 3", 9.0, 1, 20.0], ["Bumper1.Force = 0", 6.0, 1, 20.0], ["Bumper1.Force = 10", 16.0, 1, 20.0],
				["Bumper1.Threshold = 30", 6.0, 0, 20.0], ["Bumper1.Threshold = 1", 16.0, 1, 20.0], ["Bumper1.HasHitEvent = False", 6.0, 0, 20.0],
				["Bumper1.HasHitEvent = True", 16.0, 1, 20.0]]:
			if c[0] != "":
				st._motore.script_esegui(c[0])
			var prima := int(st._eventi_chiamati.get("Bumper1_Hit", 0))
			var b = f.nuova_pallina(Vector3(300, 500, 25), Vector3(c[3], 0, 0), 25, 1)
			f.avanza_ms(100)
			f.aggiorna_specchi()
			var colpi := int(st._eventi_chiamati.get("Bumper1_Hit", 0)) - prima
			_prova("bumper %s: «%s» -> uscita %.0f" % [chi, c[0], c[1]], absf(-b.vel.x - float(c[1])) < 0.3 and colpi == int(c[2]), "%.2f, colpi %d, pallina a %s" % [-b.vel.x, colpi, b.pos])
			f.togli_pallina(b)
		_prova("bumper %s: la forza si rilegge" % chi, is_equal_approx(float(st.valore_pezzo("Bumper1", "Force", -1.0)), 10.0))
		_prova("bumper %s: nessun errore dallo script" % chi, (st.rapporto()["errori"] as Array).is_empty(), str(st.rapporto()["errori"]))


## 26/12/2026: in una partita lunga le scritture delle luci e i messaggi dello script non crescono senza fine (prima: 1,3 MB al minuto).
## VUPIICS tiene solo il valore di adesso (Light::put_State, light.cpp 958-967) e 4000 messaggi (DebuggerUI.h MAX_LOG_LINES).
func _prova_elenchi_limitati() -> void:
	var luce := func(n: String) -> Dictionary: return {"tipo": "light", "tipo_cot": "luce", "prop": {"Name": n, "State": 0, "Intensity": 10.0, "IntensityScale": 1.0, "BlinkPattern": "10", "BlinkInterval": 100}}
	var vbs := "Sub Accendi(n)\n\tDim i\n\tFor i = 1 To n\n\t\tLuce1.State = i Mod 2\n\t\tLuce2.State = 1 - (i Mod 2)\n\tNext\nEnd Sub\nSub Parla(n)\n\tDim i\n\tFor i = 1 To n\n\t\tDebug.Print \"riga \" & i\n\tNext\nEnd Sub\n"
	var st = _prepara_fisica("pack_elenchi", vbs, {"Luce1": luce.call("Luce1"), "Luce2": luce.call("Luce2"), "Luce3": luce.call("Luce3")}, {})[0]
	st._motore.script_esegui("Luce3.BlinkPattern = \"110\"")
	st._motore.script_esegui("Luce3.State = 2")
	st._chiama_evento_sub("Accendi", [100])
	var corto: Array = st.scritture_luci()
	_prova("elenchi: poche scritture restano tutte e in ordine", corto.size() == 202 and str(corto[0]) == str(["Luce3", "blinkpattern", "110"]) and str(corto[2]) == str(["Luce1", "state", 1]), "%d %s" % [corto.size(), str(corto.slice(0, 3))])
	var segnali := [0]
	st.luce_scritta.connect(func(_a, _b, _c): segnali[0] += 1)
	var massimo := 0
	for g in 20:
		st._chiama_evento_sub("Accendi", [501])
		massimo = maxi(massimo, st.scritture_luci().size())
	_prova("elenchi: 20040 scritture, mai oltre 4000 righe", massimo <= 4000, str(massimo))
	_prova("elenchi: ogni scrittura arriva ancora alla grafica", segnali[0] == 20040, str(segnali[0]))
	var ultimo := {}
	for s in st.scritture_luci(): ultimo["%s.%s" % [s[0], str(s[1]).to_lower()]] = s[2]
	_prova("elenchi: di ogni luce resta l'ultimo valore, anche di quella ferma da tempo", str(ultimo.get("Luce1.state")) == "1" and str(ultimo.get("Luce2.state")) == "0" and str(ultimo.get("Luce3.state")) == "2" and str(ultimo.get("Luce3.blinkpattern")) == "110", str(ultimo))
	for g in 10: st._chiama_evento_sub("Parla", [1000]); st._raccogli_uscita()
	var u: Array = st.rapporto()["uscita"]
	_prova("elenchi: 10000 messaggi, ne restano al massimo 4000 e l'ultimo c'è", u.size() <= 4000 and u.size() >= 1000 and str(u[-1]) == "riga 1000", "%d, ultimo «%s»" % [u.size(), str(u[-1])])
	_prova("elenchi: nessun errore dallo script", (st.rapporto()["errori"] as Array).is_empty(), str(st.rapporto()["errori"]))
