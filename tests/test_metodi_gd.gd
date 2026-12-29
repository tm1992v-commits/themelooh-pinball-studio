# SPDX-License-Identifier: GPL-3.0-or-later
## Controlla che i metodi dei pezzi esposti in GDScript esistano e inoltriino parte, nome, modo e argomenti.
extends Node

const PezzoGD := preload("res://addons/themelooh_pinball_studio/motore_vpx/pezzo_gd.gd")

var ok := 0
var falliti := 0


class Finta:
	var chiamate: Array = []

	func chiama(parte: int, nome: String, modo: int, args: Array) -> Array:
		chiamate.append({"parte": parte, "nome": nome.to_lower(), "modo": modo, "args": args})
		return [true, "VALORE_FINTO"]


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", str(dettaglio))


func _controlla(metodo: String, args: Array) -> void:
	var finta := Finta.new()
	var pz = PezzoGD.new(Callable(finta, "chiama"), 7)
	var res = pz.callv(metodo, args)
	_prova(metodo + " rende il valore finto", str(res) == "VALORE_FINTO", str(res))
	_prova(metodo + " una sola chiamata", finta.chiamate.size() == 1, str(finta.chiamate.size()))
	if finta.chiamate.size() != 1:
		return
	var c: Dictionary = finta.chiamate[0]
	_prova(metodo + " parte 7", int(c["parte"]) == 7, str(c["parte"]))
	_prova(metodo + " nome", str(c["nome"]) == metodo.to_lower(), str(c["nome"]))
	_prova(metodo + " modo 2", int(c["modo"]) == 2, str(c["modo"]))
	_prova(metodo + " argomenti", str(c["args"]) == str(args), str(c["args"]))


func _ready() -> void:
	_controlla("GetInPlayState", [])
	_controlla("GetInPlayStateBool", [])
	_controlla("GetInPlayIntensity", [])
	_controlla("SpinReel", [3, 5])
	_controlla("PlaySlingshotHit", [])

	var pz = PezzoGD.new(func(_a, _b, _c, _d): return [true, null], 0)
	var elenco := [
		"RotateToEnd", "RotateToStart", "PullBack", "PullBackandRetract", "Fire",
		"CreateBall", "CreateSizedBall", "CreateSizedBallWithMass", "Kick", "KickZ",
		"KickXYZ", "DestroyBall", "BallCntOver", "PlayHit", "Play", "StopPlay",
		"AddValue", "SetValue", "ResetToZero", "Duration", "PlayAnim", "PlayAnimEndless",
		"StopAnim", "ContinueAnim", "ShowFrame", "GetInPlayState", "GetInPlayStateBool",
		"GetInPlayIntensity", "SpinReel", "PlaySlingshotHit",
	]
	for m in elenco:
		_prova("esiste " + m, pz.has_method(m), "manca")

	print("==== METODI GD: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
