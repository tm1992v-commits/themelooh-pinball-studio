# SPDX-License-Identifier: GPL-3.0-or-later
## TEST DELLE DIPENDENZE DELL'ESPORTAZIONE (21/12/2026): il gioco esportato per Linux x86_64 deve avere accanto
## all'eseguibile le librerie native e i plugin che il motore VPX carica a runtime (libwinevbs, i plugin).
## Godot le copia solo se sono elencate in [dependencies] di pinball_vpx.gdextension, sezione linux.x86_64.
## Il test legge il .gdextension con ConfigFile e controlla che i file esistano in bin/.
## Uso: godot --headless --path . res://tests/test_dipendenze_export.tscn
extends Node

const CARTELLA := "res://addons/themelooh_pinball_studio/motore_vpx/"
const LIBRERIE_PLUGIN := [
	"libSDL3.so.0",
	"libSDL3_image.so.0",
	"libSDL3_ttf.so.0",
	"libpupdmd.so.0.4.1",
]

var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _esiste(percorso_res: String) -> bool:
	return FileAccess.file_exists(percorso_res) or DirAccess.dir_exists_absolute(percorso_res)

func _ready() -> void:
	var cfg := ConfigFile.new()
	var errore := cfg.load(CARTELLA + "pinball_vpx.gdextension")
	_prova("il .gdextension si legge con ConfigFile", errore == OK, "errore %d" % errore)
	var dipendenze: Dictionary = {}
	if errore == OK:
		_prova("esiste la sezione [dependencies]", cfg.has_section("dependencies"))
		_prova("la sezione [dependencies] ha la chiave linux.x86_64", cfg.has_section_key("dependencies", "linux.x86_64"))
		if cfg.has_section_key("dependencies", "linux.x86_64"):
			var valore = cfg.get_value("dependencies", "linux.x86_64")
			if valore is Dictionary:
				dipendenze = valore
			else:
				_prova("linux.x86_64 è una tabella", false, "tipo %s" % typeof(valore))
	# a/b) ogni voce elencata esiste davvero in bin/
	for voce in dipendenze.keys():
		_prova("la voce elencata esiste: %s" % voce, _esiste(CARTELLA + voce))
	# c) le due voci indispensabili al motore VPX
	_prova("bin/libwinevbs.so.0 è elencato", dipendenze.has("bin/libwinevbs.so.0"))
	_prova("bin/plugins è elencato", dipendenze.has("bin/plugins"))
	# d) le librerie usate dai plugin (nomi presi da readelf, non riletti qui) e presenti in bin/ sono elencate
	var plugin_trovati := 0
	var dir_plugin := DirAccess.open(CARTELLA + "bin/plugins")
	if dir_plugin != null:
		for sottocartella in dir_plugin.get_directories():
			var dentro := DirAccess.open(CARTELLA + "bin/plugins/" + sottocartella)
			if dentro == null:
				continue
			for f in dentro.get_files():
				if f.begins_with("plugin-") and f.ends_with(".so"):
					plugin_trovati += 1
	_prova("ci sono plugin-*.so in bin/plugins/", plugin_trovati > 0, "trovati %d" % plugin_trovati)
	for lib in LIBRERIE_PLUGIN:
		if FileAccess.file_exists(CARTELLA + "bin/" + lib):
			_prova("libreria dei plugin elencata: bin/%s" % lib, dipendenze.has("bin/" + lib))
	print("==== DIPENDENZE EXPORT: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
