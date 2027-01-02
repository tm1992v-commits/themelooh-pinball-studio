# SPDX-License-Identifier: GPL-3.0-or-later
## W11: prova di Esportazione.scrivi_cabinato (il gioco esportato dice il suo colore all'interfaccia del cabinato).
extends Node

const Esp := preload("res://addons/themelooh_pinball_studio/editor/esportazione.gd")

var ok := 0
var falliti := 0

func _controlla(nome: String, cond: bool, avuto: String = "") -> void:
	if cond:
		ok += 1
	else:
		falliti += 1
		print("FALLITO ", nome, ": ", avuto.substr(0, 400).replace("\n", "\\n"))

func _leggi(percorso: String) -> Dictionary:
	var v = JSON.parse_string(FileAccess.get_file_as_string(percorso))
	return v if v is Dictionary else {}

func _ready() -> void:
	var dir := "user://prova_colore_cabinato"
	DirAccess.make_dir_recursive_absolute(dir)
	var f := dir.path_join("cabinato.json")
	if FileAccess.file_exists(f):
		DirAccess.remove_absolute(f)

	# 1) scrive e rilegge: nome, colore, colore2
	var desc := {"menu": {"col_a": Color(0.1, 0.2, 0.3), "col_b": Color(1, 0.5, 0)}}
	var r1 := Esp.scrivi_cabinato(desc, "Tavolo Prova", dir)
	var letto := _leggi(f)
	_controlla("scrive e rilegge", r1 and FileAccess.file_exists(f) and letto.get("nome") == "Tavolo Prova" and letto.get("colore") == "#" + Color(0.1, 0.2, 0.3).to_html(false) and letto.get("colore2") == "#ff8000", str(letto))

	# 1b) col_b non Color: niente colore2
	Esp.scrivi_cabinato({"menu": {"col_a": Color(0, 0, 1)}}, "Solo uno", dir)
	letto = _leggi(f)
	_controlla("senza col_b niente colore2", letto.get("colore") == "#0000ff" and not letto.has("colore2"), str(letto))

	# 2) file esistente valido: tiene miniatura_y e nome, cambia solo i colori
	var fw := FileAccess.open(f, FileAccess.WRITE)
	fw.store_string(JSON.stringify({"nome": "Nome Suo", "miniatura_y": 42, "colore": "#000000"}))
	fw.close()
	Esp.scrivi_cabinato({"menu": {"col_a": Color(0, 1, 0), "col_b": Color(1, 0, 0)}}, "Altro", dir)
	letto = _leggi(f)
	_controlla("conserva miniatura_y e nome", letto.get("miniatura_y") == 42 and letto.get("nome") == "Nome Suo" and letto.get("colore") == "#00ff00" and letto.get("colore2") == "#ff0000", str(letto))

	# 3) senza colori: nessun file e false
	DirAccess.remove_absolute(f)
	var r3 := Esp.scrivi_cabinato({"menu": {"col_b": Color(1, 1, 1)}}, "X", dir)
	var r3b := Esp.scrivi_cabinato({}, "X", dir)
	_controlla("senza colori nessun file", r3 == false and r3b == false and not FileAccess.file_exists(f), str(r3) + " " + str(r3b))

	# 4) JSON rotto: riscritto da zero
	fw = FileAccess.open(f, FileAccess.WRITE)
	fw.store_string("{questo non e' json")
	fw.close()
	var r4 := Esp.scrivi_cabinato({"menu": {"col_a": Color(0, 1, 0)}}, "Rotto", dir)
	letto = _leggi(f)
	_controlla("json rotto riscritto", r4 and letto.get("nome") == "Rotto" and letto.get("colore") == "#00ff00", str(letto))

	DirAccess.remove_absolute(f)
	print("==== COLORE_CABINATO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
