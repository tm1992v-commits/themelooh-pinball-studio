# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE C1-C6 (17/12/2026): il motore legge i dati di FISICA della cottura (editor2d.json):
## C1 fisica/molle, C2 pallina/massa, C3 fisica/bumper/dispersione_gradi, C4 fisica/fionde/p,
## C5 fisica/unita (controllo contro le costanti), C6 fisica/gravita_terra (controllo contro GRAVITYCONST).
## PROVE C7-C9 (17/12/2026): C7 materiali[] (tabella per nome nel motore, `materiale(nome)`), C8 urti[]/attrito,
## elasticita, dispersione_gradi per il motore vecchio (MisuraFisicaVPX.applica), C9 formato_editor (conosciuto in
## una costante; sconosciuto o assente → avviso, il resto si carica come oggi).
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
			"fionde": [{"parte": "S1", "p": [10.0, 20.0, 30.0, 40.0], "forza": 80.0, "soglia": 2.0, "soglia_fionda": 3.0}],
			"palette": [],
		},
		"materiali": [
			{"nome": "Bumper Green", "colore": [0, 64, 16], "attrito": 0.35, "elasticita": 0.72,
				"caduta_elasticita": 0.15, "dispersione_gradi": 4.5, "opacity": 0.9, "opacity_attiva": true},
			{"nome": "Rubber", "colore": [255, 0, 0], "attrito": 0.6, "elasticita": 0.88,
				"caduta_elasticita": 0.3, "dispersione_gradi": 0.0, "opacity": 1.0, "opacity_attiva": false},
		],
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
	_prova_c4b()
	_prova_c5()
	_prova_c6()
	_prova_c7()
	_prova_c8()
	_prova_c9()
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

## 18/12 (regressione AFM): un muro con più tratti di fionda (Leftslingshot di Attack from Mars: 3 tratti) tiene
## ogni tratto con i suoi punti; prima vinceva l'ultima voce di fisica/fionde e tutti i tratti prendevano i suoi punti.
func _prova_c4b() -> void:
	var js := _base()
	js["fisica"]["fionde"] = [
		{"parte": "S1", "p": [0.0, 0.0, 100.0, 0.0], "forza": 80.0, "soglia": 2.0, "soglia_fionda": 3.0},
		{"parte": "S1", "p": [100.0, 0.0, 100.0, 60.0], "forza": 90.0, "soglia": 2.0, "soglia_fionda": 4.0}]
	var u2 := ((js["urti_tutti"] as Array)[1] as Dictionary).duplicate(true) if (js["urti_tutti"] as Array).size() > 1 else {}
	for u in js["urti_tutti"]:
		if u is Dictionary and str(u.get("tipo", "")) == "fionda":
			u2 = (u as Dictionary).duplicate(true)
	u2["p"] = [100.0, 0.0, 100.0, 60.0]
	u2["box"] = [100.0, 0.0, 0.0, 100.0, 60.0, 50.0]
	(js["urti_tutti"] as Array).append(u2)
	var r := CaricaVPX.da_info(js)
	var tratti: Array = []
	for o in r["fisica"].urti + r["fisica"]._nat_urti:
		if o.parte == "S1" and o is UrtiVPX.LineSegSlingshot:
			tratti.append(o)
	var a = null
	var b = null
	for t in tratti:
		if t.v2.is_equal_approx(Vector2(100, 0)): a = t
		if t.v2.is_equal_approx(Vector2(100, 60)): b = t
	_prova("C4b due tratti di fionda dello stesso muro: ognuno coi suoi punti, forza e soglia",
		tratti.size() == 2 and a != null and b != null and is_equal_approx(a.forza, 80.0) and is_equal_approx(b.forza, 90.0)
		and is_equal_approx(b.soglia_fionda, 4.0), str(tratti.map(func(t): return [t.v1, t.v2, t.forza])))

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
	# 17/12: la soglia per far scattare la fionda è soglia_fionda (Surface::m_slingshot_threshold), non «soglia»
	_prova("C4 fisica/fionde/soglia_fionda: la fionda scatta da 3 (non dalla soglia dell'evento, 2)",
		s != null and is_equal_approx(s.soglia_fionda, 3.0), str(s.soglia_fionda) if s else "")
	var js3 := _base()
	((js3["fisica"]["fionde"] as Array)[0] as Dictionary).erase("soglia_fionda")
	var r3 := CaricaVPX.da_info(js3)
	var s3 = null
	for o in r3["fisica"].urti + r3["fisica"]._nat_urti:
		if o.parte == "S1" and o is UrtiVPX.LineSegSlingshot:
			s3 = o
	_prova("C4 cottura vecchia senza soglia_fionda: avviso e «soglia» (2) come prima",
		s3 != null and is_equal_approx(s3.soglia_fionda, 2.0) and _ha(r3["avvisi"], "soglia_fionda"), str(r3["avvisi"]))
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

func _prova_c7() -> void:
	var r := CaricaVPX.da_info(_base())
	var f: FisicaVPX = r["fisica"]
	var m: Dictionary = f.materiale("Bumper Green")
	_prova("C7 materiali: tabella per nome con tutti i 2 materiali della cottura",
		f.materiali.size() == 2 and f.materiali.has("Bumper Green") and f.materiali.has("Rubber"),
		str(f.materiali.keys()))
	_prova("C7 materiale: attrito 0.35, elasticita 0.72, caduta_elasticita 0.15, dispersione_gradi 4.5, colore [0,64,16], opacity 0.9, opacity_attiva vera",
		is_equal_approx(float(m.get("attrito", -1.0)), 0.35) and is_equal_approx(float(m.get("elasticita", -1.0)), 0.72)
		and is_equal_approx(float(m.get("caduta_elasticita", -1.0)), 0.15) and is_equal_approx(float(m.get("dispersione_gradi", -1.0)), 4.5)
		and str(m.get("colore", [])) == str([0, 64, 16]) and is_equal_approx(float(m.get("opacity", -1.0)), 0.9)
		and bool(m.get("opacity_attiva", false)), str(m))
	_prova("C7 materiale(nome): nome con maiuscole diverse trovato (VPX GetMaterial), nome assente o vuoto → vuoto",
		str(f.materiale("bumper green")) == str(m) and f.materiale("Non Esiste").is_empty() and f.materiale("").is_empty(),
		"bumper green: %s | non esiste: %s" % [str(f.materiale("bumper green")), str(f.materiale("Non Esiste"))])
	_prova("C7 materiali: nessun avviso con tutti i campi", not _ha(r["avvisi"], "material"), str(r["avvisi"]))
	var js := _base()
	js.erase("materiali")
	var r2 := CaricaVPX.da_info(js)
	var f2: FisicaVPX = r2["fisica"]
	_prova("C7 senza materiali: avviso, tabella vuota, il resto si carica come oggi",
		f2.materiali.is_empty() and f2.materiale("Bumper Green").is_empty() and _ha(r2["avvisi"], "materiali")
		and (f2.urti.size() + f2._nat_urti.size()) > 0 and is_equal_approx(f2.massa_pallina, 0.42), str(r2["avvisi"]))
	var js2 := _base()
	((js2["materiali"] as Array)[0] as Dictionary).erase("opacity")
	((js2["materiali"] as Array)[0] as Dictionary).erase("opacity_attiva")
	var r3 := CaricaVPX.da_info(js2)
	var m3: Dictionary = r3["fisica"].materiale("Bumper Green")
	_prova("C7 materiale senza opacity/opacity_attiva (cottura vecchia): avviso e gli altri campi restano letti",
		_ha(r3["avvisi"], "opacity") and _ha(r3["avvisi"], "opacity_attiva") and not m3.has("opacity")
		and is_equal_approx(float(m3.get("attrito", -1.0)), 0.35), str(r3["avvisi"]))
	var js3 := _base()
	(js3["materiali"] as Array).append({"attrito": 0.1})
	var r4 := CaricaVPX.da_info(js3)
	_prova("C7 materiale senza nome: saltato con avviso (la tabella tiene gli altri)",
		r4["fisica"].materiali.size() == 2 and _ha(r4["avvisi"], "senza nome"), str(r4["avvisi"]))
	var r5 := CaricaVPX.da_motore(CaricaVPX.impacchetta(_base()))
	var f5: FisicaVPX = r5["fisica"]
	_prova("C7 materiali salvati nel tavolo (impacchetta → da_motore): arrivano al motore",
		f5 != null and f5.materiali.size() == 2 and is_equal_approx(float(f5.materiale("Rubber").get("elasticita", -1.0)), 0.88)
		and not _ha(r5["avvisi"], "material"), str(r5.get("avvisi", [])))

func _prova_c8() -> void:
	var desc := {
		"muri": [
			{"id": "wall34", "vpx": "Wall34", "tipo": "metallo", "punti": [Vector2(0, 0), Vector2(10, 0)],
				"fisica_vpx": {"elasticita": 0.3, "calo": 0.0, "attrito": 0.9, "dispersione_gradi": 9.0, "soglia": 2.0, "da": "pezzo"}},
			{"id": "senza_urti", "vpx": "SenzaUrti", "tipo": "metallo", "punti": [Vector2(0, 10), Vector2(10, 10)],
				"fisica_vpx": {"elasticita": 0.5, "attrito": 0.4, "dispersione_gradi": 1.0, "da": "pezzo"}},
		],
		"rampe": [
			{"id": "ramp013", "vpx": "Ramp013", "punti": [Vector3(0, 0, 0), Vector3(0, 100, 50)],
				"fisica_vpx": {"elasticita": 0.9, "attrito": 0.9, "dispersione_gradi": 9.0, "soglia": 2.0, "da": "pezzo"}},
		],
		"bumper": [
			{"id": "bumper1", "vpx": "Bumper1", "pos": Vector2(1, 2), "raggio": 10.0},
		],
		"fionde": [
			{"id": "left", "vpx": "Leftslingshot", "punti": [Vector2(0, 0), Vector2(10, 0), Vector2(0, 10)]},
		],
	}
	var info := {
		"pallina": {"raggio": 25.0},
		"fisica": {},
		"urti": [
			{"parte": "Wall34", "tipo": "linea", "z": [0.0, 50.0], "p": [0.0, 0.0, 10.0, 0.0],
				"attrito": 0.1, "elasticita": 0.3, "dispersione_gradi": 5.0},
			{"parte": "Ramp013", "tipo": "linea", "z": [90.0, 150.0], "p": [0.0, 0.0, 10.0, 0.0],
				"attrito": 0.15, "elasticita": 0.3, "dispersione_gradi": 5.0},
			{"parte": "Bumper1", "tipo": "cerchio", "z": [0.0, 65.0], "p": [100.0, 150.0, 40.0],
				"attrito": 0.3, "elasticita": 0.3, "dispersione_gradi": 10.0},
			{"parte": "Leftslingshot", "tipo": "fionda", "z": [0.0, 50.0], "p": [0.0, 0.0, 10.0, 0.0],
				"attrito": 0.25, "elasticita": 0.95, "dispersione_gradi": 5.0, "caduta_elasticita": 0.85},
		],
	}
	var rr := MisuraFisicaVPX.applica(desc, "/cartella_che_non_esiste_c8", info)
	var w: Dictionary = desc["muri"][0]
	var wv: Dictionary = w.get("fisica_vpx", {})
	_prova("C8 urti/muri: attrito 0.1, elasticita 0.3, dispersione 5° della cottura (non 0.9/9 del pack), soglia resta",
		is_equal_approx(float(wv.get("attrito", -1.0)), 0.1) and is_equal_approx(float(wv.get("elasticita", -1.0)), 0.3)
		and is_equal_approx(float(wv.get("dispersione_gradi", -1.0)), 5.0) and str(wv.get("da", "")) == "urti"
		and is_equal_approx(float(wv.get("soglia", -1.0)), 2.0), str(wv))
	var rv: Dictionary = desc["rampe"][0].get("fisica_vpx", {})
	_prova("C8 urti/rampe: attrito 0.15, elasticita 0.3, dispersione 5°, soglia 2.0 del pezzo resta",
		is_equal_approx(float(rv.get("attrito", -1.0)), 0.15) and is_equal_approx(float(rv.get("elasticita", -1.0)), 0.3)
		and is_equal_approx(float(rv.get("dispersione_gradi", -1.0)), 5.0) and is_equal_approx(float(rv.get("soglia", -1.0)), 2.0), str(rv))
	var b: Dictionary = desc["bumper"][0]
	var bv: Dictionary = b.get("fisica_vpx", {})
	_prova("C8 urti/bumper: rimbalzo 0.3 (non il fisso 0.85 del motore vecchio), attrito 0.3, dispersione 10°, raggio 40",
		is_equal_approx(float(b.get("rimbalzo", -1.0)), 0.3) and is_equal_approx(float(bv.get("attrito", -1.0)), 0.3)
		and is_equal_approx(float(bv.get("dispersione_gradi", -1.0)), 10.0) and is_equal_approx(float(b.get("raggio", 0.0)), 40.0 * MisuraFisicaVPX.MM),
		str(b))
	var fv: Dictionary = desc["fionde"][0].get("fisica_vpx", {})
	_prova("C8 urti/fionde: attrito 0.25, elasticita 0.95, dispersione 5°, calo 0.85",
		is_equal_approx(float(fv.get("attrito", -1.0)), 0.25) and is_equal_approx(float(fv.get("elasticita", -1.0)), 0.95)
		and is_equal_approx(float(fv.get("dispersione_gradi", -1.0)), 5.0) and is_equal_approx(float(fv.get("calo", -1.0)), 0.85), str(fv))
	var sv: Dictionary = desc["muri"][1].get("fisica_vpx", {})
	_prova("C8 pezzo assente da urti: resta com'era (nessun valore inventato)",
		is_equal_approx(float(sv.get("attrito", -1.0)), 0.4) and is_equal_approx(float(sv.get("elasticita", -1.0)), 0.5)
		and str(sv.get("da", "")) == "pezzo", str(sv))
	_prova("C8 conteggio pezzi aggiornati da urti = 4", int(rr.get("fisica_urti", -1)) == 4, str(rr))

func _prova_c9() -> void:
	var r := CaricaVPX.da_info(_base())
	_prova("C9 formato_editor 3: conosciuto, nessun avviso", not _ha(r["avvisi"], "formato_editor"), str(r["avvisi"]))
	_prova("C9 formati conosciuti nella costante (1, 2, 3)", CaricaVPX.FORMATI_EDITOR == [1, 2, 3], str(CaricaVPX.FORMATI_EDITOR))
	var js := _base()
	js["formato_editor"] = 99
	var r2 := CaricaVPX.da_info(js)
	_prova("C9 formato_editor 99 sconosciuto: avviso, il resto si carica come oggi",
		_ha(r2["avvisi"], "formato_editor") and (r2["fisica"].urti.size() + r2["fisica"]._nat_urti.size()) > 0
		and is_equal_approx(r2["fisica"].massa_pallina, 0.42), str(r2["avvisi"]))
	var js2 := _base()
	js2.erase("formato_editor")
	var r3 := CaricaVPX.da_info(js2)
	_prova("C9 formato_editor assente: avviso, il resto si carica come oggi",
		_ha(r3["avvisi"], "formato_editor") and (r3["fisica"].urti.size() + r3["fisica"]._nat_urti.size()) > 0, str(r3["avvisi"]))
	for n in [1, 2]:
		var jsn := _base()
		jsn["formato_editor"] = n
		_prova("C9 formato_editor %d (cottura vecchia): conosciuto, nessun avviso" % n,
			not _ha(CaricaVPX.da_info(jsn)["avvisi"], "formato_editor"))
