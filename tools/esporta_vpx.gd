# SPDX-License-Identifier: GPL-3.0-or-later
## STRUMENTO: esporta un tavolo DISEGNATO in TPS in un pack VPX (E14).
## Uso: godot --headless --path . res://tools/esporta_vpx.tscn -- --tavolo_file=FILE --uscita=CARTELLA
##       [--editor2d=CARTELLA] [--solo_editor2d]
## Scrive la cartella pack (manifest.json, table.json, parts/, materials/, images/, script.vbs) con
## motore_vpx/esporta_vpx.gd e, con --editor2d=DIR, il file editor2d.json per il banco e misura_2d.py.
extends Node

func _arg(nome: String, pred := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + nome + "="):
			return a.substr(nome.length() + 3)
	return pred


func _ready() -> void:
	var file := _arg("tavolo_file")
	if file == "":
		print("ESPORTA VPX: serve --tavolo_file=FILE")
		get_tree().quit(2)
		return
	var tav := FileTavolo.leggi(file)
	if tav.is_empty():
		print("ESPORTA VPX: tavolo non leggibile: ", file)
		get_tree().quit(2)
		return
	var out := _arg("uscita")
	var ed := _arg("editor2d")
	if ed != "" or not OS.get_cmdline_user_args().has("--solo_editor2d"):
		if out == "":
			print("ESPORTA VPX: serve --uscita=CARTELLA")
			get_tree().quit(2)
			return
		var r: Dictionary = EsportaVPX.scrivi_pack(tav, out)
		print("ESPORTA VPX: %s -> %s | parti %d, materiali %d, immagini %d, script %s, file %d, errori %s" % [
			file, out, int(r.get("parti", 0)), int(r.get("materiali", 0)), int(r.get("immagini", 0)),
			str(r.get("script", false)), int(r.get("file", 0)), str(r.get("errori", []))])
		if not bool(r.get("ok", false)):
			get_tree().quit(1)
			return
	if ed != "":
		var f: String = EsportaVPX.scrivi_editor2d(tav, ed)
		print("ESPORTA VPX: editor2d scritto in ", f)
	get_tree().quit(0)
