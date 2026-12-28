# SPDX-License-Identifier: GPL-3.0-or-later
## TEST DELLE DIPENDENZE DELL'ESPORTAZIONE (21/12/2026, aggiornato): il gioco esportato per Linux x86_64 deve avere
## accanto all'eseguibile solo libwinevbs (la libreria nativa del motore VPX). I vecchi plugin nativi (tabellone,
## fondale: bin/plugins, libSDL3*, libpupdmd*) non ci sono piu'. Godot copia le dipendenze solo se sono elencate in
## [dependencies] di pinball_vpx.gdextension, sezione linux.x86_64.
## Il test legge il .gdextension con ConfigFile e controlla che i file esistano in bin/.
## Uso: godot --headless --path . res://tests/test_dipendenze_export.tscn
extends Node

const CARTELLA := "res://addons/themelooh_pinball_studio/motore_vpx/"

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
	# a) ogni voce elencata esiste davvero in bin/
	for voce in dipendenze.keys():
		_prova("la voce elencata esiste: %s" % voce, _esiste(CARTELLA + voce))
	# b) linux.x86_64 elenca solo bin/libwinevbs.so.0
	_prova("bin/libwinevbs.so.0 è elencato", dipendenze.has("bin/libwinevbs.so.0"))
	_prova("linux.x86_64 non elenca altro", dipendenze.size() == 1,
		"voci: %s" % str(dipendenze.keys()))
	# c) i vecchi plugin nativi non ci sono piu'
	_prova("bin/plugins non esiste", not _esiste(CARTELLA + "bin/plugins"))
	var dir_bin := DirAccess.open(CARTELLA + "bin")
	var resti_plugin: Array = []
	if dir_bin != null:
		for f in dir_bin.get_files():
			if f.begins_with("libSDL3") or f.begins_with("libpupdmd"):
				resti_plugin.append(f)
	_prova("nessun libSDL3* o libpupdmd* in bin/", resti_plugin.is_empty(),
		"trovati: %s" % str(resti_plugin))
	print("==== DIPENDENZE EXPORT: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
