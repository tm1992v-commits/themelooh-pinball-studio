# SPDX-License-Identifier: GPL-3.0-or-later
## Prova CP11c: vista «Collisioni» (contatto() e voce di menu).
extends Node

const Fog := preload("res://addons/themelooh_pinball_studio/editor_pro/foglio_pro.gd")
const Amb := preload("res://addons/themelooh_pinball_studio/editor_pro/ambiente_pro.gd")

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
	await _corpo()
	print("==== COLLISIONI PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


func _t(p: Dictionary, atteso: int, nome: String) -> void:
	var r: int = Fog.contatto(p)
	_prova(nome, r == atteso, "atteso %d, avuto %d" % [atteso, r])


func _corpo() -> void:
	_t({"$type": "flipper"}, 2, "flipper")
	_t({"$type": "plunger"}, 2, "plunger")
	_t({"$type": "surface"}, 2, "surface")
	_t({"$type": "ramp"}, 2, "ramp")
	_t({"$type": "rubber"}, 2, "rubber")
	_t({"$type": "hittarget"}, 2, "hittarget")
	_t({"$type": "bumper"}, 2, "bumper")
	_t({"$type": "primitive"}, 2, "primitive")
	_t({"$type": "trigger"}, 1, "trigger")
	_t({"$type": "kicker"}, 1, "kicker")
	_t({"$type": "gate"}, 1, "gate")
	_t({"$type": "spinner"}, 1, "spinner")
	_t({"$type": "light"}, 0, "light")
	_t({}, 0, "vuoto")
	_t({"$type": "surface", "collidable": false}, 0, "surface spento")
	_t({"$type": "ramp", "collidable": false}, 0, "ramp spento")
	_t({"$type": "rubber", "collidable": false}, 0, "rubber spento")
	_t({"$type": "hittarget", "collidable": false}, 0, "hittarget spento")
	_t({"$type": "bumper", "collidable": false}, 0, "bumper spento")
	_t({"$type": "primitive", "collidable": false}, 0, "primitive spento")
	_t({"$type": "primitive", "toy": true}, 0, "primitive giocattolo")
	_t({"$type": "flipper", "collidable": false}, 2, "flipper spento")

	var amb = Amb.new()
	add_child(amb)
	await get_tree().process_frame
	var d: Array = amb._spunte.get("Collisioni", [])
	_prova("voce Collisioni nel menu", d.size() >= 2, str(d))
	if d.size() < 2:
		return
	var titolo := str(d[0])
	var pm: PopupMenu = amb._menu.get(titolo)
	var id := -1
	var mappa: Dictionary = amb._voci[titolo]
	for k in mappa:
		if str(mappa[k]) == "Collisioni":
			id = int(k)
	_prova("id della voce Collisioni", id >= 0, str(id))
	if id < 0:
		return
	_prova("foglio pronto", amb.foglio != null)
	_prova("spunta spenta all'inizio", not amb._e_spuntata("Collisioni"))
	amb._su_voce_menu(id, pm)
	_prova("accesa: foglio.collisioni", amb.foglio.collisioni == true, str(amb.foglio.collisioni))
	_prova("accesa: spunta", amb._e_spuntata("Collisioni") == true)
	amb._su_voce_menu(id, pm)
	_prova("spenta: foglio.collisioni", amb.foglio.collisioni == false, str(amb.foglio.collisioni))
	_prova("spenta: spunta", amb._e_spuntata("Collisioni") == false)
