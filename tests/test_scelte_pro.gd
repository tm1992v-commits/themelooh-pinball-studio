# SPDX-License-Identifier: GPL-3.0-or-later
## Prova CP14-D25: gli elenchi a scelta di ProprietaPro corrispondono ai campi veri dei tipi VPX.
extends Node

const Prop := preload("res://addons/themelooh_pinball_studio/editor_pro/proprieta_pro.gd")
const CAMPI := "res://addons/themelooh_pinball_studio/dati/campi_vpx.json"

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
	var tipi: Dictionary = {}
	var f := FileAccess.open(CAMPI, FileAccess.READ)
	if f != null:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			tipi = (j as Dictionary).get("tipi", {})
	_prova("campi_vpx.json letto", not tipi.is_empty())
	var p = Prop.new()
	var ns = p.get_script().get_script_constant_map().get("NomiScript", null)
	_prova("NomiScript trovato", ns != null)
	if ns != null:
		p._costanti = ns.costanti()
	_prova("_costanti piene", not p._costanti.is_empty())
	var attesi := {
		"shape|trigger": [0, 7],
		"target_type|hittarget": [1, 9],
		"type|kicker": [0, 6],
		"type|ramp": [0, 5],
		"type|plunger": [1, 3],
		"type|gate": [1, 4],
		"type|decal": [0, 1],
		"sizing_type|decal": [0, 2],
	}
	for campo in Prop.SCELTE.keys():
		var tab: Dictionary = Prop.SCELTE[campo]
		for tipo in tab.keys():
			var nomi: Array = tab[tipo]
			var dove := "%s/%s" % [campo, tipo]
			if tipo != "*":
				var campi_tipo: Dictionary = tipi.get(tipo, {})
				_prova("%s: campo nel tipo %s" % [dove, tipo], campi_tipo.has(campo))
			for n in nomi:
				_prova("%s: costante %s" % [dove, n], p._costanti.has(n))
			var en = p._opzioni_enum(tipo, campo)
			_prova("%s: _opzioni_enum completo" % dove, en != null and en[0].size() == nomi.size())
			var chiave := "%s|%s" % [campo, tipo]
			if en != null and attesi.has(chiave):
				var at: Array = attesi[chiave]
				var valori: Array = en[0]
				_prova("%s: valori %d-%d" % [dove, at[0], at[1]],
					int(valori[0]) == at[0] and int(valori[valori.size() - 1]) == at[1], str(valori))
	print("==== SCELTE PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
