# SPDX-License-Identifier: GPL-3.0-or-later
## TPS1 (02/01/2027): lo script del tavolo si cerca dove dice il tavolo, poi con lo stesso nome accanto al tavolo.
## Avvio: godot --headless --path . res://tests/test_regole_accanto.tscn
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

func _scrivi(p: String, testo: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(testo)
	f.close()

func _ready() -> void:
	var via := "res://addons/themelooh_pinball_studio/motore/file_tavolo.gd"
	if not ResourceLoader.exists(via):
		_prova("file_tavolo.gd esiste", false)
	else:
		var D = load(via)
		var cartella := ProjectSettings.globalize_path("user://prova_regole")
		var mio := cartella.path_join("mie_regole.gd")
		_scrivi(mio, "extends Node\n")
		_prova("percorso che esiste: resta quello", D.script_del_tavolo(D.REGOLE_BASE, cartella, D.REGOLE_BASE) == D.REGOLE_BASE)
		var r: String = D.script_del_tavolo("res://gioco/mie_regole.gd", cartella, D.REGOLE_BASE)
		_prova("stesso nome accanto al tavolo", r == mio, r)
		_prova("lo script accanto si carica", load(r) != null)
		_prova("non esiste ne' accanto: base", D.script_del_tavolo("res://gioco/non_esiste.gd", cartella, D.REGOLE_BASE) == D.REGOLE_BASE)
		_prova("percorso vuoto: base", D.script_del_tavolo("", cartella, D.REGOLE_BASE) == D.REGOLE_BASE)
		Parametri.argomenti["senza"] = "regole_accanto"
		_prova("--senza=regole_accanto: base", D.script_del_tavolo("res://gioco/mie_regole.gd", cartella, D.REGOLE_BASE) == D.REGOLE_BASE)
		Parametri.argomenti.erase("senza")
		DirAccess.remove_absolute(mio)
		DirAccess.remove_absolute(cartella)
	print("RISULTATO ok=%d falliti=%d" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
