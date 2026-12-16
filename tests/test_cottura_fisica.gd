# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE C1-C6 (17/12/2026): il motore legge i dati di FISICA della cottura (editor2d.json):
## C1 fisica/molle, C2 pallina/massa, C3 fisica/bumper/dispersione_gradi, C4 fisica/fionde/p,
## C5 fisica/unita (controllo contro le costanti), C6 fisica/gravita_terra (controllo contro GRAVITYCONST).
## Per ogni voce: cottura finta col campo → il motore usa quel valore; senza campo → avviso e comportamento di prima.
## Avvio: godot --headless --path . res://tests/test_cottura_fisica.tscn
extends Node

var ok := 0
var falliti: Array[String] = []

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti.append(nome)
		print("FALLITO  ", nome, "  ", dettaglio)

func _ha(avvisi: Array, parte: String) -> bool:
	for a in avvisi:
		if str(a).contains(parte):
			return true
	return false

func _base() -> Dictionary:
	return {
		"formato_editor": 3,
		"pallina": {"raggio": 25.0, "massa": 0.42},
		"tavolo": {"bordi": [0.0, 0.0, 1000.0, 2000.0]},
		"fisica": {
			"profilo_fisico": "10.8",
			"gravita": [0.0, 0.3, -1.78],
			"gravita_terra": 1.8175100088119507,
			"unita": {"lunghezza": "VPU", "tempo": "VPT=10ms", "vpu_per_mm": 50.0 / 26.9875},
			"molle": [{"parte": "Molla1", "velocita_lancio": 123.0, "forza_meccanica": 77.0, "corsa": 140.0,
				"riposo": 0.25, "trasferimento": 0.5, "dispersione_velocita": 3.0, "automatica": true}],
			"bumper": [{"parte": "B1", "forza": 10.0, "soglia": 0.0, "dispersione_gradi": 33.0}],
			"fionde": [{"parte": "S1", "p": [10.0, 20.0, 30.0, 40.0], "forza": 80.0, "soglia": 2.0}],
			"palette": [],
		},
		"elementi": [
			{"nome": "Molla1", "tipo": "molla", "proprieta": {"Name": "Molla1", "X": 900.0, "Y": 2090.0, "Width": 25.0,
				"Stroke": 80.0, "ParkPosition": 0.1667, "FireSpeed": 80.0, "PullSpeed": 0.5, "MechStrength": 85.0,
				"MomentumXfer": 1.0, "ScatterVelocity": 0.0, "AutoPlunger": false, "MechPlunger": true}},
		],
		"urti_tutti": [
			{"tipo": "molla", "parte": "Molla1", "box": [875.0, 1909.0, 0.0, 925.0, 2110.0, 50.0], "attivo": true},
			{"tipo": "cerchio", "parte": "B1", "p": [100.0, 100.0, 40.0], "box": [60.0, 60.0, 0.0, 140.0, 140.0, 65.0],
				"dispersione_gradi": 5.0, "elasticita": 0.3, "attrito": 0.3, "attivo": true},
			{"tipo": "fionda", "parte": "S1", "p": [0.0, 0.0, 100.0, 0.0], "box": [0.0, 0.0, 0.0, 100.0, 0.0, 50.0],
				"dispersione_gradi": 0.0, "attivo": true},
		],
	}

func _ready() -> void:
	FisicaVPX.solo_gdscript = true
	await get_tree().process_frame
	_prova_c1()
	_prova_c2()
	_prova_c3()
	_prova_c4()
	_prova_c5()
	_prova_c6()
	FisicaVPX.solo_gdscript = false
	print("==== COTTURA FISICA: %d OK, %d FALLITI ====" % [ok, falliti.size()])
	get_tree().quit(0 if falliti.is_empty() else 1)

func _prova_c1() -> void:
	var r := CaricaVPX.da_info(_base())
	var f: FisicaVPX = r["fisica"]
	var m = f.molle[0] if not f.molle.is_empty() else null
	_prova("C1 fisica/molle: la molla usa velocita_lancio 123 (non FireSpeed 80 di elementi)",
		m != null and is_equal_approx(m.speed_fire, 123.0), str(m.speed_fire) if m else "nessuna molla")
	_prova("C1 fisica/molle: forza_meccanica 77, corsa 140, riposo 0.25, trasferimento 0.5, dispersione 3, automatica vera",
		m != null and is_equal_approx(m.mech_strength, 77.0) and is_equal_approx(m.frame_len, 140.0)
		and is_equal_approx(m.rest_pos, 0.25) and is_equal_approx(m.momentum_xfer, 0.5)
		and is_equal_approx(m.scatter_velocity, 3.0) and m.auto_plunger, str(m.dati) if m else "")
	_prova("C1 fisica/molle: nessun avviso con il campo", m != null and not _ha(r["avvisi"], "fisica/molle"), str(r["avvisi"]))
	var js := _base()
	(js["fisica"] as Dictionary).erase("molle")
	var r2 := CaricaVPX.da_info(js)
	var m2 = r2["fisica"].molle[0] if not r2["fisica"].molle.is_empty() else null
	_prova("C1 senza fisica/molle: avviso e comportamento di prima (FireSpeed 80 da elementi)",
		m2 != null and is_equal_approx(m2.speed_fire, 80.0) and _ha(r2["avvisi"], "fisica/molle"), str(r2["avvisi"]))

func _prova_c2() -> void:
	var r := CaricaVPX.da_info(_base())
	var f: FisicaVPX = r["fisica"]
	var b = f.nuova_pallina(Vector3(100, 100, 25))
	_prova("C2 pallina/massa: massa 0.42 letta e usata dalla pallina nuova",
		is_equal_approx(f.massa_pallina, 0.42) and is_equal_approx(b.mass, 0.42), "massa %s" % str(b.mass))
	_prova("C2 pallina/massa: nessun avviso con il campo", not _ha(r["avvisi"], "pallina/massa"), str(r["avvisi"]))
	var js := _base()
	(js["pallina"] as Dictionary).erase("massa")
	var r2 := CaricaVPX.da_info(js)
	var b2 = r2["fisica"].nuova_pallina(Vector3(100, 100, 25))
	_prova("C2 senza pallina/massa: avviso e massa 1.0 di prima",
		is_equal_approx(b2.mass, 1.0) and _ha(r2["avvisi"], "pallina/massa"), str(r2["avvisi"]))

func _prova_c3() -> void:
	var r := CaricaVPX.da_info(_base())
	var f: FisicaVPX = r["fisica"]
	var b = null
	for o in f.urti + f._nat_urti:
		if o.parte == "B1":
			b = o
	_prova("C3 fisica/bumper/dispersione_gradi: il bumper usa 33° (non i 5° di urti_tutti)",
		b != null and b is UrtiVPX.BumperHitCircle and is_equal_approx(rad_to_deg(b.scatter), 33.0),
		str(rad_to_deg(b.scatter)) if b else str(r["avvisi"]))
	_prova("C3 bumper: nessun avviso con il campo", not _ha(r["avvisi"], "dispersione_gradi"), str(r["avvisi"]))
	var js := _base()
	((js["fisica"]["bumper"] as Array)[0] as Dictionary).erase("dispersione_gradi")
	var r2 := CaricaVPX.da_info(js)
	var b2 = null
	for o in r2["fisica"].urti + r2["fisica"]._nat_urti:
		if o.parte == "B1":
			b2 = o
	_prova("C3 senza fisica/bumper/dispersione_gradi: avviso e valore di urti_tutti (5°) di prima",
		b2 != null and is_equal_approx(rad_to_deg(b2.scatter), 5.0) and _ha(r2["avvisi"], "dispersione_gradi"), str(r2["avvisi"]))

func _prova_c4() -> void:
	var r := CaricaVPX.da_info(_base())
	var f: FisicaVPX = r["fisica"]
	var s = null
	for o in f.urti + f._nat_urti:
		if o.parte == "S1" and o is UrtiVPX.LineSegSlingshot:
			s = o
	_prova("C4 fisica/fionde/p: la fionda usa i punti (10,20)-(30,40) della cottura (non (0,0)-(100,0))",
		s != null and s.v1.is_equal_approx(Vector2(10, 20)) and s.v2.is_equal_approx(Vector2(30, 40)),
		str(s.v1) + " " + str(s.v2) if s else str(r["avvisi"]))
	_prova("C4 fionde: nessun avviso con il campo", not _ha(r["avvisi"], "fionde senza"), str(r["avvisi"]))
	var js := _base()
	((js["fisica"]["fionde"] as Array)[0] as Dictionary).erase("p")
	var r2 := CaricaVPX.da_info(js)
	var s2 = null
	for o in r2["fisica"].urti + r2["fisica"]._nat_urti:
		if o.parte == "S1" and o is UrtiVPX.LineSegSlingshot:
			s2 = o
	_prova("C4 senza fisica/fionde/p: avviso e punti di urti_tutti (0,0)-(100,0) di prima",
		s2 != null and s2.v1.is_equal_approx(Vector2(0, 0)) and s2.v2.is_equal_approx(Vector2(100, 0))
		and _ha(r2["avvisi"], "fisica/fionde"), str(r2["avvisi"]))

func _prova_c5() -> void:
	var r := CaricaVPX.da_info(_base())
	var f: FisicaVPX = r["fisica"]
	_prova("C5 fisica/unita: letta e uguale alle costanti (nessun avviso)",
		str(f.unita.get("lunghezza", "")) == "VPU" and str(f.unita.get("tempo", "")) == "VPT=10ms"
		and is_equal_approx(float(f.unita.get("vpu_per_mm", 0.0)), 50.0 / 26.9875) and not _ha(r["avvisi"], "unita"),
		str(r["avvisi"]))
	var js := _base()
	js["fisica"]["unita"] = {"lunghezza": "VPU", "tempo": "VPT=10ms", "vpu_per_mm": 2.5}
	var r2 := CaricaVPX.da_info(js)
	_prova("C5 fisica/unita diversa: avviso (niente valore inventato)", _ha(r2["avvisi"], "fisica/unita"), str(r2["avvisi"]))
	var js2 := _base()
	(js2["fisica"] as Dictionary).erase("unita")
	var r3 := CaricaVPX.da_info(js2)
	_prova("C5 senza fisica/unita: avviso e costanti di prima", _ha(r3["avvisi"], "fisica/unita"), str(r3["avvisi"]))

func _prova_c6() -> void:
	var r := CaricaVPX.da_info(_base())
	var f: FisicaVPX = r["fisica"]
	_prova("C6 fisica/gravita_terra: letta (float32 di 1.81751), uguale a GRAVITYCONST, nessun avviso",
		is_equal_approx(f.gravita_terra, 1.8175100088119507) and not _ha(r["avvisi"], "gravita_terra"), str(r["avvisi"]))
	var js := _base()
	js["fisica"]["gravita_terra"] = 2.5
	var r2 := CaricaVPX.da_info(js)
	var f2: FisicaVPX = r2["fisica"]
	_prova("C6 fisica/gravita_terra diversa: avviso e resta GRAVITYCONST del motore",
		_ha(r2["avvisi"], "gravita_terra") and is_equal_approx(f2.gravita_terra, 1.81751), str(r2["avvisi"]))
	var js2 := _base()
	(js2["fisica"] as Dictionary).erase("gravita_terra")
	var r3 := CaricaVPX.da_info(js2)
	_prova("C6 senza fisica/gravita_terra: avviso e costante di prima",
		_ha(r3["avvisi"], "gravita_terra") and is_equal_approx(r3["fisica"].gravita_terra, 1.81751), str(r3["avvisi"]))
