# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI S1 (16/12/2026): il motore VBScript (stessa libreria dei tavoli) dentro la classe nativa MotoreVPX.
## Avvio: godot --headless --path . res://tests/test_script_vbs.tscn
extends Node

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
	print("==== SCRIPT VBS: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
