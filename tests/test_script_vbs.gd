# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI S1 (16/12/2026): il motore VBScript (stessa libreria dei tavoli) dentro la classe nativa MotoreVPX.
## Avvio: godot --headless --path . res://tests/test_script_vbs.tscn
extends Node

var ok := 0
var falliti := 0
var chiamate: Array = []
var chiamate2: Array = []
var estraneo_visto := -1


## Test callback: records every piece member call and answers a few known members.
func _rispondi(parte: int, membro: String, modo: int, args: Array) -> Array:
	chiamate.append([parte, membro, modo, args])
	if membro == "nonesiste":
		return [false]
	if parte == 7 and membro == "state" and modo == 0:
		return [true, 2]
	if membro == "etichetta":
		return [true, "città"]
	return [true, null]


## Test callback for S2b1: global object, pieces as values, collection.
func _rispondi_s2b1(parte: int, membro: String, modo: int, args: Array) -> Array:
	if modo == 3:
		# Global object: member existence check (no call, not recorded).
		return [parte == 0 and (membro == "gametime" or membro == "playsound")]
	chiamate2.append([parte, membro, modo, args])
	if parte == 0:
		if membro == "gametime" and modo == 0:
			return [true, 1234]
		return [true, null]
	if parte == 3 and membro == "createball":
		return [true, {"parte": 100}]
	if parte == 100 and membro == "velx" and modo == 0:
		return [true, 7.5]
	if parte == 9:
		if membro == "count" and modo == 0:
			return [true, 3]
		if (membro == "item" or membro == "_valore") and args.size() >= 1:
			return [true, {"parte": 20 + int(args[0])}]
		return [true, null]
	if parte >= 20 and parte <= 22 and membro == "name":
		return [true, "P%d" % parte]
	if parte == 6 and membro == "prendi":
		if args.size() == 1 and args[0] is Dictionary and args[0].has("estraneo"):
			estraneo_visto = int(args[0]["estraneo"])
		return [true, null]
	if parte == 6 and membro == "ridai":
		return [true, {"estraneo": estraneo_visto}]
	return [true, null]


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
		print("==== SCRIPT VBS: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	var motore = ClassDB.instantiate("MotoreVPX")
	_prova("script_carica(\"\") vero", motore.script_carica(""))
	_prova("script_disponibile() vero", motore.script_disponibile())
	_prova("script_valuta(\"1 + 1\") == \"2\"", motore.script_valuta("1 + 1") == "2", motore.script_valuta("1 + 1"))
	_prova("script_valuta(\"2 + 3 * 4\") == \"14\"", motore.script_valuta("2 + 3 * 4") == "14", motore.script_valuta("2 + 3 * 4"))
	_prova("script_valuta(\"\\\"città\\\"\") == \"città\"", motore.script_valuta("\"città\"") == "città",
		motore.script_valuta("\"città\""))
	_prova("script_esegui Debug.Print \"ciao\" vero", motore.script_esegui("Debug.Print \"ciao\""), motore.script_errore())
	var u: PackedStringArray = motore.script_uscita()
	_prova("script_uscita() == [\"ciao\"]", u.size() == 1 and u[0] == "ciao", str(u))
	_prova("script_uscita() svuota", motore.script_uscita().is_empty())
	var sub_ok: bool = motore.script_esegui("Sub Prova : Debug.Print \"dentro\" : End Sub")
	_prova("definizione Sub Prova", sub_ok, motore.script_errore())
	_prova("script_chiama(\"Prova\") vero", motore.script_chiama("Prova"), motore.script_errore())
	var d: PackedStringArray = motore.script_uscita()
	_prova("script_chiama: uscita [\"dentro\"]", d.size() == 1 and d[0] == "dentro", str(d))
	_prova("script_chiama(\"NonEsiste\") falso", not motore.script_chiama("NonEsiste"))
	_prova("script con errore di sintassi falso", not motore.script_esegui("If x Then"))
	var e: String = motore.script_errore()
	_prova("script_errore() contiene «riga»", e.contains("riga"), e)

	# ---- S2a: table pieces and arguments ----
	var m2 = ClassDB.instantiate("MotoreVPX")
	m2.script_imposta_chiamata(Callable(self, "_rispondi"))
	_prova("script_aggiungi_pezzo Kicker1", m2.script_aggiungi_pezzo("Kicker1", 3))
	_prova("script_aggiungi_pezzo Light1", m2.script_aggiungi_pezzo("Light1", 7))

	chiamate.clear()
	var r1: bool = m2.script_esegui("Kicker1.Kick 90, 7")
	_prova("Kicker1.Kick 90, 7 vero", r1, m2.script_errore())
	_prova("Kick registrato [3, \"kick\", 2, [90, 7]]",
		chiamate.size() == 1 and chiamate[0] == [3, "kick", 2, [90, 7]], str(chiamate))

	chiamate.clear()
	var r2: bool = m2.script_esegui("Light1.State = 1")
	_prova("Light1.State = 1 vero", r2, m2.script_errore())
	_prova("State=1 registrato [7, \"state\", 1, [1]]",
		chiamate.size() == 1 and chiamate[0] == [7, "state", 1, [1]], str(chiamate))

	var r3: bool = m2.script_esegui("x = Light1.State : Debug.Print x")
	var u3: PackedStringArray = m2.script_uscita()
	_prova("x = Light1.State : Debug.Print x -> [\"2\"]", r3 and u3.size() == 1 and u3[0] == "2", str(u3))

	chiamate.clear()
	var r4: bool = m2.script_esegui("KICKER1.kick 1, 2.5")
	_prova("KICKER1.kick 1, 2.5 vero", r4, m2.script_errore())
	_prova("KICKER1.kick registrato [3, \"kick\", 2, [1, 2.5]]",
		chiamate.size() == 1 and chiamate[0] == [3, "kick", 2, [1, 2.5]], str(chiamate))

	chiamate.clear()
	var r5: bool = m2.script_esegui("Light1.State = \"abc\"")
	_prova("Light1.State = \"abc\" registrato",
		r5 and chiamate.size() == 1 and chiamate[0] == [7, "state", 1, ["abc"]], str(chiamate))

	chiamate.clear()
	var r6: bool = m2.script_esegui("Light1.State = True")
	_prova("Light1.State = True registrato true",
		r6 and chiamate.size() == 1 and chiamate[0] == [7, "state", 1, [true]], str(chiamate))

	chiamate.clear()
	var r7: bool = m2.script_esegui("Light1.NonEsiste = 1")
	var e7: String = m2.script_errore()
	_prova("Light1.NonEsiste = 1 fallisce con errore", not r7 and e7 != "", e7)

	_prova("definizione Sub Kicker1_Hit", m2.script_esegui("Sub Kicker1_Hit : Debug.Print \"preso\" : End Sub"),
		m2.script_errore())
	var r8: bool = m2.script_chiama_args("Kicker1_Hit", [])
	var u8: PackedStringArray = m2.script_uscita()
	_prova("script_chiama_args Kicker1_Hit -> [\"preso\"]", r8 and u8.size() == 1 and u8[0] == "preso", str(u8))

	_prova("definizione Sub Coll_Hit(idx)", m2.script_esegui("Sub Coll_Hit(idx) : Debug.Print idx * 2 : End Sub"),
		m2.script_errore())
	var r9: bool = m2.script_chiama_args("Coll_Hit", [5])
	var u9: PackedStringArray = m2.script_uscita()
	_prova("script_chiama_args Coll_Hit [5] -> [\"10\"]", r9 and u9.size() == 1 and u9[0] == "10", str(u9))

	var r10: bool = m2.script_chiama_args("Nessuna_Hit", [])
	var e10: String = m2.script_errore()
	_prova("script_chiama_args Nessuna_Hit falso senza errore", not r10 and e10 == "", e10)

	var r11b: bool = m2.script_esegui("Debug.Print Light1.Etichetta")
	var u11b: PackedStringArray = m2.script_uscita()
	_prova("lettura testo da TPS -> VBScript [\"città\"]", r11b and u11b.size() == 1 and u11b[0] == "città", str(u11b))
	_prova("definizione Sub Saluta(s)", m2.script_esegui("Sub Saluta(s) : Debug.Print s : End Sub"), m2.script_errore())
	var r11c: bool = m2.script_chiama_args("Saluta", ["ciao"])
	var u11c: PackedStringArray = m2.script_uscita()
	_prova("argomento testo GDScript -> VBScript [\"ciao\"]", r11c and u11c.size() == 1 and u11c[0] == "ciao", str(u11c))

	chiamate.clear()
	var r11: bool = m2.script_esegui("Dim i\nFor i = 0 To 999\nLight1.State = i\nNext")
	_prova("1000 scritture Light1.State in ciclo", r11 and chiamate.size() == 1000,
		"%s, %d chiamate" % [m2.script_errore(), chiamate.size()])

	# ---- S2b1: global object, objects as values, collections ----
	var m3 = ClassDB.instantiate("MotoreVPX")
	m3.script_imposta_chiamata(Callable(self, "_rispondi_s2b1"))
	_prova("script_aggiungi_globale Globale (0)", m3.script_aggiungi_globale("Globale", 0))
	_prova("script_aggiungi_pezzo Trigger1 (5)", m3.script_aggiungi_pezzo("Trigger1", 5))
	_prova("script_aggiungi_pezzo Kicker1 (3)", m3.script_aggiungi_pezzo("Kicker1", 3))
	_prova("script_aggiungi_pezzo Coll (9)", m3.script_aggiungi_pezzo("Coll", 9))
	_prova("script_aggiungi_pezzo Magnete (6)", m3.script_aggiungi_pezzo("Magnete", 6))
	for i in 3:
		_prova("script_aggiungi_pezzo P%d" % (20 + i), m3.script_aggiungi_pezzo("P%d" % (20 + i), 20 + i))

	chiamate2.clear()
	var g1: bool = m3.script_esegui("Debug.Print GameTime")
	var gu1: PackedStringArray = m3.script_uscita()
	_prova("Debug.Print GameTime -> [\"1234\"]", g1 and gu1.size() == 1 and gu1[0] == "1234",
		"%s %s" % [m3.script_errore(), str(gu1)])

	chiamate2.clear()
	var g2: bool = m3.script_esegui("PlaySound \"ding\", 1")
	_prova("PlaySound \"ding\", 1 registrato", g2 and chiamate2.size() == 1
		and chiamate2[0] == [0, "playsound", 2, ["ding", 1]],
		"%s %s" % [m3.script_errore(), str(chiamate2)])

	chiamate2.clear()
	var g3: bool = m3.script_esegui("Magnete.Prendi Trigger1, 10")
	_prova("Magnete.Prendi Trigger1, 10 args [{\"parte\": 5}, 10]", g3 and chiamate2.size() == 1
		and chiamate2[0][0] == 6 and chiamate2[0][1] == "prendi" and chiamate2[0][2] == 2
		and chiamate2[0][3].size() == 2 and chiamate2[0][3][0] is Dictionary
		and chiamate2[0][3][0].size() == 1 and chiamate2[0][3][0].get("parte", -1) == 5
		and chiamate2[0][3][1] == 10,
		"%s %s" % [m3.script_errore(), str(chiamate2)])

	chiamate2.clear()
	var g4: bool = m3.script_esegui("Set b = Kicker1.CreateBall : Debug.Print b.VelX")
	var gu4: PackedStringArray = m3.script_uscita()
	_prova("Set b = Kicker1.CreateBall : Debug.Print b.VelX -> [\"7.5\"]",
		g4 and gu4.size() == 1 and gu4[0] == "7.5", "%s %s" % [m3.script_errore(), str(gu4)])
	_prova("velx registrato [100, \"velx\", 0, []]", chiamate2.has([100, "velx", 0, []]), str(chiamate2))

	var g5: bool = m3.script_esegui("Dim x\nFor Each x In Coll\nDebug.Print x.Name\nNext")
	var gu5: PackedStringArray = m3.script_uscita()
	_prova("For Each Coll -> [\"P20\", \"P21\", \"P22\"]", g5 and gu5.size() == 3
		and gu5[0] == "P20" and gu5[1] == "P21" and gu5[2] == "P22",
		"%s %s" % [m3.script_errore(), str(gu5)])

	var g6: bool = m3.script_esegui("Debug.Print Coll(1).Name")
	var gu6: PackedStringArray = m3.script_uscita()
	_prova("Debug.Print Coll(1).Name -> [\"P21\"]", g6 and gu6.size() == 1 and gu6[0] == "P21",
		"%s %s" % [m3.script_errore(), str(gu6)])

	var g7: bool = m3.script_esegui("Debug.Print Coll.Count")
	var gu7: PackedStringArray = m3.script_uscita()
	_prova("Debug.Print Coll.Count -> [\"3\"]", g7 and gu7.size() == 1 and gu7[0] == "3",
		"%s %s" % [m3.script_errore(), str(gu7)])

	var g8: bool = m3.script_esegui("Class C\nPublic v\nEnd Class")
	_prova("definizione Class C", g8, m3.script_errore())

	chiamate2.clear()
	estraneo_visto = -1
	var g9: bool = m3.script_esegui("Dim o\nSet o = New C\no.v = 42\nMagnete.Prendi o")
	_prova("classe VBScript passata come {\"estraneo\": n}", g9 and estraneo_visto >= 0
		and chiamate2.size() == 1 and chiamate2[0][0] == 6 and chiamate2[0][1] == "prendi"
		and chiamate2[0][2] == 2 and chiamate2[0][3].size() == 1
		and chiamate2[0][3][0] is Dictionary and chiamate2[0][3][0].size() == 1
		and chiamate2[0][3][0].get("estraneo", -1) == estraneo_visto,
		"%s %s" % [m3.script_errore(), str(chiamate2)])

	var g10: bool = m3.script_esegui("Debug.Print Magnete.Ridai().v")
	var gu10: PackedStringArray = m3.script_uscita()
	_prova("Debug.Print Magnete.Ridai().v -> [\"42\"]", g10 and gu10.size() == 1 and gu10[0] == "42",
		"%s %s" % [m3.script_errore(), str(gu10)])

	# Destroy the engine with foreign objects still in its table: must not crash.
	m3 = null
	await get_tree().process_frame
	_prova("motore S2b1 distrutto senza crash", true)

	print("==== SCRIPT VBS: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
