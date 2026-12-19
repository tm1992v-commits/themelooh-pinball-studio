# SPDX-License-Identifier: GPL-3.0-or-later
## E2 PROVA (19/12/2026): esporta un tavolo .tavolo come PROGETTO GODOT con la stessa funzione dell'editor
## (`Esportazione.esporta_progetto`) dentro una cartella di prova (scratchpad). Crea prima un progetto `.pinproj`
## nella cartella indicata con il tavolo (e i suoi suoni) accanto. Non scrive niente nel progetto dell'editor.
## Uso: godot --headless --path . res://tools/esporta_progetto_prova.tscn -- --tavolo=FILE.tavolo --progetto=DIR --out=DIR
extends Node

func _ready() -> void:
	var tav := Parametri.arg("tavolo")
	var dir_prog := Parametri.arg("progetto")
	var out := Parametri.arg("out")
	if tav == "" or dir_prog == "" or out == "":
		print("E2_ESPORTA: servono --tavolo=FILE --progetto=DIR --out=DIR")
		get_tree().quit(2)
		return
	var desc := FileTavolo.leggi(tav)
	if desc.is_empty():
		print("E2_ESPORTA: tavolo non leggibile: ", tav)
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(dir_prog)
	if FileTavolo.salva(desc, dir_prog.path_join("tavolo.tavolo")) != OK:
		print("E2_ESPORTA: non riesco a scrivere il progetto di prova")
		get_tree().quit(2)
		return
	var p := ProgettoEditor.new()
	var ra := p.apri(dir_prog)
	if not bool(ra.get("ok", false)):
		print("E2_ESPORTA: progetto non aperto: ", ra.get("messaggio", ""))
		get_tree().quit(2)
		return
	var t0 := Time.get_ticks_msec()
	var re := Esportazione.esporta_progetto(p, out)
	var cp: Dictionary = re.get("cottura_pack", {}) if re.get("cottura_pack") is Dictionary else {}
	print("E2_ESPORTA ok=%s cartella=%s ms=%d file_cp=%d mb_cp=%.1f messaggio=%s" % [str(re.get("ok", false)),
		str(re.get("file", "")), Time.get_ticks_msec() - t0, int(cp.get("file", 0)), float(cp.get("mb", 0.0)),
		str(re.get("messaggio", ""))])
	print("E2_TABELLA_ESPORTA: ", str(re.get("file", "")))
	get_tree().quit(0 if bool(re.get("ok", false)) else 1)
