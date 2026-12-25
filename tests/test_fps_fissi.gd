# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Prova di FpsFissi: chiama solo passo(dt), senza toccare Engine.

const FpsFissi = preload("res://addons/themelooh_pinball_studio/motore/fps_fissi.gd")

var ok := 0
var falliti := 0

func _controlla(condizione: bool, nome: String) -> void:
	if condizione:
		ok += 1
		print("OK ", nome)
	else:
		falliti += 1
		print("FALLITO ", nome)

func _simula(f, secondi: float, fps: float) -> void:
	var dt := 1.0 / fps
	var n := int(round(secondi * fps))
	for i in n:
		f.passo(dt)

func _ready() -> void:
	# a) 60 s a 1/60: il limite resta 60
	var f = FpsFissi.new(60)
	_simula(f, 60.0, 60.0)
	_controlla(f.limite == 60, "a) 60 s a 1/60: limite resta 60")
	f.free()

	# b) 60 s a 1/55.5: scende una volta a 55; poi 60 s a 1/55.0 e resta 55
	f = FpsFissi.new(60)
	_simula(f, 60.0, 55.5)
	var dopo_b: int = f.limite
	_simula(f, 60.0, 55.0)
	_controlla(dopo_b == 55 and f.limite == 55, "b) 60 s a 1/55.5 scende a 55 e poi 60 s a 1/55.0 resta 55")
	f.free()

	# c) 3 s lenti (1/40) in mezzo a tempo a 60: resta 60
	f = FpsFissi.new(60)
	_simula(f, 30.0, 60.0)
	_simula(f, 3.0, 40.0)
	_simula(f, 30.0, 60.0)
	_controlla(f.limite == 60, "c) 3 s a 1/40 in mezzo: limite resta 60")
	f.free()

	# d) un fotogramma da 1 s ogni 3 s: resta 60
	f = FpsFissi.new(60)
	for i in 60:
		_simula(f, 2.0, 60.0)
		f.passo(1.0)
	_controlla(f.limite == 60, "d) un fotogramma da 1 s ogni 3 s: limite resta 60")
	f.free()

	# e) 60 s a 1/20: si ferma a 30
	f = FpsFissi.new(60)
	_simula(f, 60.0, 20.0)
	_controlla(f.limite == 30, "e) 60 s a 1/20: il limite si ferma a 30")
	f.free()

	# f) primi 4 s lentissimi (1/20) e poi 1/60: resta 60
	f = FpsFissi.new(60)
	_simula(f, 4.0, 20.0)
	_simula(f, 60.0, 60.0)
	_controlla(f.limite == 60, "f) primi 4 s a 1/20, poi 1/60: limite resta 60")
	f.free()

	print("FPS FISSI: %d OK, %d falliti" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
