# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI S1 (16/12/2026): il motore VBScript (stessa libreria dei tavoli) dentro la classe nativa MotoreVPX.
## Avvio: godot --headless --path . res://tests/test_script_vbs.tscn
extends Node

var ok := 0
var falliti := 0
var chiamate: Array = []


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

	print("==== SCRIPT VBS: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
