# SPDX-License-Identifier: GPL-3.0-or-later
## TEST DELLE CARTELLE VERE NELL'ESPORTAZIONE (21/12/2026): nel gioco esportato per PC (Linux/Windows) lo script
## originale del tavolo e Play2D devono trovare come FILE VERI accanto all'eseguibile res://gioco/cottura,
## res://gioco/pack e res://scripts. Il plugin di esportazione (editor/esporta_cartelle_vere.gd) le copia lì con
## add_shared_object e le salta nel .pck con skip(); plugin.gd lo deve registrare e togliere.
## Uso: godot --headless --path . res://tests/test_export_cartelle_vere.tscn
extends Node

const CARTELLE_VERE := "res://addons/themelooh_pinball_studio/editor/esporta_cartelle_vere.gd"
const PLUGIN := "res://addons/themelooh_pinball_studio/plugin.gd"

var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _testo(percorso_res: String) -> String:
	var f := FileAccess.open(percorso_res, FileAccess.READ)
	if f == null:
		return ""
	var testo := f.get_as_text()
	f.close()
	return testo

func _ready() -> void:
	# a) le tre cartelle con le destinazioni giuste accanto all'eseguibile
	var script: GDScript = load(CARTELLE_VERE)
	_prova("il plugin di esportazione si carica", script != null, CARTELLE_VERE)
	var cartelle: Dictionary = {}
	if script != null:
		cartelle = script.cartelle_esterne()
	_prova("cartelle_esterne() ha 3 voci", cartelle.size() == 3, "trovate %d" % cartelle.size())
	_prova("res://gioco/cottura va in gioco", str(cartelle.get("res://gioco/cottura", "?")) == "gioco")
	_prova("res://gioco/pack va in gioco", str(cartelle.get("res://gioco/pack", "?")) == "gioco")
	_prova("res://scripts va nella radice", cartelle.has("res://scripts") and str(cartelle["res://scripts"]) == "")
	# b) il plugin copia le cartelle e le salta nel .pck
	var codice := _testo(CARTELLE_VERE)
	_prova("esporta_cartelle_vere.gd usa add_shared_object", codice.contains("add_shared_object"))
	_prova("esporta_cartelle_vere.gd usa skip()", codice.contains("skip()"))
	_prova("esporta_cartelle_vere.gd copia solo su pc", codice.contains("\"pc\""))
	# c) plugin.gd registra e toglie il plugin di esportazione
	var codice_plugin := _testo(PLUGIN)
	_prova("plugin.gd usa add_export_plugin", codice_plugin.contains("add_export_plugin"))
	_prova("plugin.gd usa remove_export_plugin", codice_plugin.contains("remove_export_plugin"))
	print("==== EXPORT CARTELLE VERE: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
