# SPDX-License-Identifier: GPL-3.0-or-later
## Prova D24: il piano proprio del tavolo (primitiva playfield_mesh collidable e non toy) spegne
## il pavimento infinito (piano_implicito = false), come fa VUPIICS in player.cpp.
extends Node

const DatiMotorePro := preload("res://addons/themelooh_pinball_studio/cottura_pro/dati_motore_pro.gd")

var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _piano(nome: String, collidable: bool, toy: bool, tipo := "primitive") -> Dictionary:
	return {"$type": tipo, "name": nome, "collidable": collidable, "toy": toy}

func _ready() -> void:
	# casi di ha_piano_proprio
	_prova("vuoto -> falso", not DatiMotorePro.ha_piano_proprio([]))
	_prova("altro nome -> falso", not DatiMotorePro.ha_piano_proprio([_piano("parete", true, false)]))
	_prova("Playfield_Mesh toccabile -> vero", DatiMotorePro.ha_piano_proprio([_piano("Playfield_Mesh", true, false)]))
	_prova("solo decorativo -> falso", not DatiMotorePro.ha_piano_proprio([_piano("playfield_mesh", true, true)]))
	_prova("non toccabile -> falso", not DatiMotorePro.ha_piano_proprio([_piano("playfield_mesh", false, false)]))
	_prova("tipo sbagliato -> falso", not DatiMotorePro.ha_piano_proprio([_piano("playfield_mesh", true, false, "wall")]))

	# costruisci con e senza piano
	var senza := {"parti": [_piano("parete", true, false)], "tavola": {}}
	var con := {"parti": [_piano("Playfield_Mesh", true, false), _piano("parete", true, false)], "tavola": {}}
	var d_senza: Dictionary = DatiMotorePro.costruisci(senza)
	var d_con: Dictionary = DatiMotorePro.costruisci(con)
	var f_senza: Dictionary = d_senza.get("fisica", {})
	var f_con: Dictionary = d_con.get("fisica", {})
	_prova("costruisci senza piano -> piano_implicito vero", bool(f_senza.get("piano_implicito", false)) == true,
		str(f_senza.get("piano_implicito", "assente")))
	_prova("costruisci con piano -> piano_implicito falso", bool(f_con.get("piano_implicito", true)) == false,
		str(f_con.get("piano_implicito", "assente")))

	# D41: modello dichiarato ma senza file -> nessun pavimento vero
	var senza_modello := _piano("playfield_mesh", true, false)
	senza_modello["use_mesh"] = true
	senza_modello["mesh"] = "meshes/manca.glb"
	_prova("modello mancante -> nessun piano proprio", not DatiMotorePro.ha_piano_proprio([senza_modello], "user://non_esiste"))
	var d_mod: Dictionary = DatiMotorePro.costruisci({"parti": [senza_modello], "tavola": {}, "cartella": "user://non_esiste"})
	var f_mod: Dictionary = d_mod.get("fisica", {})
	_prova("modello mancante -> piano_implicito vero", bool(f_mod.get("piano_implicito", false)) == true,
		str(f_mod.get("piano_implicito", "assente")))

	print("==== PIANO PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
