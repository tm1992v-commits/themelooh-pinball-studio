# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE MP27: _con_ripresa di esportazione.gd (funzioni finte, nessuna esportazione vera).
## a) crash poi 0: due giri, una pulizia, crash 1, cod 0; b) sempre crash: tre giri, cod del crash, crash 3;
## c) errore normale 1: un giro solo, nessuna pulizia; d) 0 subito: un giro, nessuna pulizia.
## Avvio: godot --headless --path . res://tests/test_esporta_riprova.tscn
extends Node

const Esportazione := preload("res://addons/themelooh_pinball_studio/editor/esportazione.gd")
const Elenco := preload("res://addons/themelooh_pinball_studio/editor/elenco_gioco.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _esiti(serie: Array, cont: Dictionary) -> Callable:
	return func() -> Dictionary:
		var i: int = int(cont.get("giri", 0))
		cont["giri"] = i + 1
		var c: int = int(serie[mini(i, serie.size() - 1)])
		return {"cod": c, "uscita": ["riga %d" % c]}


func _conta(cont: Dictionary) -> Callable:
	return func() -> void:
		cont["pulizie"] = int(cont.get("pulizie", 0)) + 1


func _ready() -> void:
	# a) crash (139), poi 0
	var ca := {"giri": 0, "pulizie": 0}
	var ra: Dictionary = Esportazione._con_ripresa(_esiti([139, 0], ca), _conta(ca))
	_prova("a) crash poi 0: due giri", int(ca["giri"]) == 2, str(ca))
	_prova("a) crash poi 0: una pulizia", int(ca["pulizie"]) == 1, str(ca))
	_prova("a) crash poi 0: crash 1", int(ra.get("crash", -1)) == 1, str(ra))
	_prova("a) crash poi 0: cod 0", int(ra.get("cod", -1)) == 0, str(ra))
	_prova("a) crash poi 0: uscita dell'ultimo", str(ra.get("uscita", [])) == str(["riga 0"]), str(ra))
	# b) sempre crash
	var cb := {"giri": 0, "pulizie": 0}
	var rb: Dictionary = Esportazione._con_ripresa(_esiti([139], cb), _conta(cb))
	_prova("b) sempre crash: tre giri", int(cb["giri"]) == 3, str(cb))
	_prova("b) sempre crash: cod 139", int(rb.get("cod", -1)) == 139, str(rb))
	_prova("b) sempre crash: crash 3", int(rb.get("crash", -1)) == 3, str(rb))
	# c) errore normale 1
	var cc := {"giri": 0, "pulizie": 0}
	var rc: Dictionary = Esportazione._con_ripresa(_esiti([1, 0], cc), _conta(cc))
	_prova("c) errore 1: un giro solo", int(cc["giri"]) == 1, str(cc))
	_prova("c) errore 1: nessuna pulizia", int(cc["pulizie"]) == 0, str(cc))
	_prova("c) errore 1: crash 0, cod 1", int(rc.get("crash", -1)) == 0 and int(rc.get("cod", -1)) == 1, str(rc))
	# d) 0 subito
	var cd := {"giri": 0, "pulizie": 0}
	var rd: Dictionary = Esportazione._con_ripresa(_esiti([0], cd), _conta(cd))
	_prova("d) 0 subito: un giro", int(cd["giri"]) == 1, str(cd))
	_prova("d) 0 subito: nessuna pulizia", int(cd["pulizie"]) == 0, str(cd))
	_prova("d) 0 subito: crash 0, cod 0", int(rd.get("crash", -1)) == 0 and int(rd.get("cod", -1)) == 0, str(rd))
	# e) MP28: _un_file_alla_volta
	var senza := "config_version=5\n\n[application]\n\nconfig/name=\"X\"\n"
	var con_editor := "config_version=5\n\n[editor]\n\nexport/convert_text_resources_to_binary=true\n\n[editor_plugins]\n\nenabled=PackedStringArray(\"res://addons/esporta_gioco/plugin.cfg\")\n"
	var gia_true := "config_version=5\n\n[editor]\n\nimport/use_multiple_threads=true\nexport/altro=true\n"
	_mp28("e1 senza [editor]", senza, ["config_version", "application"])
	_mp28("e2 con [editor]", con_editor, ["application", "editor_plugins"])
	_mp28("e3 riga gia a true", gia_true, ["application", "editor"])
	print("==== ESPORTA RIPROVA: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)


func _mp28(nome: String, testo: String, _sezioni: Array) -> void:
	var uscita := Elenco._un_file_alla_volta(testo)
	var via := "user://test_mp28_prova.gd"
	var f := FileAccess.open(via, FileAccess.WRITE)
	f.store_string(uscita)
	f.close()
	var cf := ConfigFile.new()
	var err := cf.load(via)
	_prova("MP28 %s: ConfigFile carica" % nome, err == OK, str(err))
	_prova("MP28 %s: use_multiple_threads false" % nome, cf.get_value("editor", "import/use_multiple_threads", null) == false, uscita)
	_prova("MP28 %s: riga una volta sola" % nome, uscita.count("import/use_multiple_threads=") == 1, uscita)
	_prova("MP28 %s: config_version rimasto" % nome, int(cf.get_value("", "config_version", 0)) == 5, uscita)
	if nome.begins_with("e1"):
		_prova("MP28 %s: application rimasta" % nome, str(cf.get_value("application", "config/name", "")) == "X", uscita)
	if nome.begins_with("e2"):
		_prova("MP28 %s: chiave editor rimasta" % nome, cf.get_value("editor", "export/convert_text_resources_to_binary", null) == true, uscita)
		var en = cf.get_value("editor_plugins", "enabled", [])
		_prova("MP28 %s: editor_plugins enabled" % nome, typeof(en) == TYPE_PACKED_STRING_ARRAY and Array(en) == ["res://addons/esporta_gioco/plugin.cfg"], uscita)
		_prova("MP28 %s: enabled presente" % nome, cf.has_section_key("editor_plugins", "enabled"), uscita)
	if nome.begins_with("e3"):
		_prova("MP28 %s: altra chiave editor rimasta" % nome, cf.get_value("editor", "export/altro", null) == true, uscita)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(via))
