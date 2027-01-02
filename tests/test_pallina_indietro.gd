# SPDX-License-Identifier: GPL-3.0-or-later
# F22b: prova che una pallina scritta dallo script NON risulta «cambiata» anche dopo
# (se il mondo va avanti e si richiama _allinea_palline, la posizione nuova non torna indietro).
extends Node

class MondoFinto extends RefCounted:
	var scritte: Array = []
	func scrivi_palla(id, pos, vel, angmom, presa) -> void:
		scritte.append([id, pos, vel])
	func nuova_palla(pos, vel, r, m) -> int:
		return 1
	func togli_palla(id) -> void:
		pass

var ok := 0
var falliti := 0

func _verifica(cond: bool, nome: String) -> void:
	if cond:
		ok += 1
	else:
		falliti += 1
		print("FALLITO: " + nome)

func _ready() -> void:
	var f = load("res://addons/themelooh_pinball_studio/motore_vpx/fisica_vpx.gd").new()
	var mf := MondoFinto.new()
	f.mondo = mf
	var b = load("res://addons/themelooh_pinball_studio/motore_vpx/palla_vpx.gd").new()
	b.pos = Vector3(100.0, 200.0, 40.0)
	f.palline.append(b)

	# 1) pallina creata nel mondo, nessuna scrittura
	f._allinea_palline()
	_verifica(mf.scritte.size() == 0, "creazione: 0 scritture")
	_verifica(f._id_mondo.has(b), "pallina registrata nel mondo")

	# 2) cambio di velocità -> 1 scrittura
	b.vel.x = 55.0
	f._allinea_palline()
	_verifica(mf.scritte.size() == 1, "vel.x cambiata: 1 scrittura")

	# 3) nessun cambiamento -> resta 1 (prima diventavano 2: la pallina tornava indietro)
	f._allinea_palline()
	_verifica(mf.scritte.size() == 1, "nessun cambio: sempre 1 scrittura")

	# 4) cambio di angmom -> 2 scritture
	b.angmom.y = 0.25
	f._allinea_palline()
	_verifica(mf.scritte.size() == 2, "angmom.y cambiato: 2 scritture")

	print("==== PALLINA INDIETRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
