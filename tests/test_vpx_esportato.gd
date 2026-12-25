# SPDX-License-Identifier: GPL-3.0-or-later
## Il .vpx del tabellone si ritrova anche nel gioco esportato (25/12/2026): nell'esportazione le cartelle cambiano nome
## («cottura», «pack») e un file riconosciuto solo dal nome della sua cartella non si trovava più: tabellone vuoto.
## Avvio: godot --headless --path . res://tests/test_vpx_esportato.tscn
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

func _caso(cartella: String, file_vpx: String, nome_nel_file: String) -> String:
	var radice := ProjectSettings.globalize_path("user://prova_vpx_esportato/" + cartella)
	var cot := radice.path_join("tavolo").path_join(cartella)
	_scrivi(cot + "/play2d.json", "{}")
	_scrivi(cot + "/editor2d.json", JSON.stringify({"tavolo": {"proprieta": {"FileName": nome_nel_file}}}))
	_scrivi(cot + "/tavolo/script.vbs", "' prova")
	_scrivi(cot + "/" + file_vpx, "VPX " + cartella)
	var gioco := radice.path_join("uscita/gioco")
	var d := {"vpx_cottura": cot, "vpx_pack": cot + "/tavolo"}
	var r: Dictionary = Esportazione.copia_cottura_e_pack(d, radice, gioco)
	_prova(cartella + ": il .vpx viene copiato", bool(r["vpx"]))
	var t := ScriptTavoloVPX.trova_vpx_file(gioco.path_join("pack"), gioco.path_join("cottura"))
	_prova(cartella + ": il gioco esportato lo ritrova", t != "" and t.begins_with(gioco) and FileAccess.get_file_as_string(t) == "VPX " + cartella, t)
	return t.get_file()

func _ready() -> void:
	_caso("cottura_nuova", "cottura_nuova.vpx", "tavolo_di_partenza")
	_prova("nome gia' riconosciuto: non cambia", _caso("cottura_uguale", "Tavolo Vero.vpx", "Tavolo Vero") == "Tavolo Vero.vpx")
	print("RISULTATO: %d ok, %d falliti" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
