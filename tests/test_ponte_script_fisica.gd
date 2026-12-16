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
	_prova_timer_zero()
	_prova_timer_spegne()
	_prova_timer_cambia_intervallo()
	_prova_pallina()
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
	_prova("eventi: Bersaglio1_Dropped, Raised, Slingshot e LimitEOS/LimitBOS/Collide contati 1",
		int(ec.get("Bersaglio1_Dropped", 0)) == 1 and int(ec.get("Bersaglio1_Raised", 0)) == 1
			and int(ec.get("Bersaglio1_Slingshot", 0)) == 1 and int(ec.get("Spinner1_LimitEOS", 0)) == 1
			and int(ec.get("Spinner1_LimitBOS", 0)) == 1 and int(ec.get("Paletta1_Collide", 0)) == 1, str(ec))
	_prova("eventi: timer_scattati 0", int(rp["timer_scattati"]) == 0, str(rp["timer_scattati"]))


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
