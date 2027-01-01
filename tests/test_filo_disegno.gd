# SPDX-License-Identifier: GPL-3.0-or-later
## F18: prova di Esportazione.con_filo_disegno (filo di disegno separato solo nel gioco Linux esportato).
extends Node

const Esp := preload("res://addons/themelooh_pinball_studio/editor/esportazione.gd")

var ok := 0
var falliti := 0

func _controlla(nome: String, cond: bool, avuto: String = "") -> void:
	if cond:
		ok += 1
	else:
		falliti += 1
		print("FALLITO ", nome, ": ", avuto.substr(0, 400).replace("\n", "\\n"))

func _ready() -> void:
	# 1) testo normale: la riga va subito sotto [rendering], il resto non cambia
	var t1 := "[application]\n\nconfig/name=\"x\"\n\n[rendering]\nrenderer/rendering_method=\"gl_compatibility\"\n\n[display]\nwindow/size/viewport_width=1280\n"
	var r1 := Esp.con_filo_disegno(t1)
	var atteso1 := t1.replace("[rendering]\n", "[rendering]\ndriver/threads/thread_model=2\n")
	_controlla("testo normale", r1 == atteso1 and r1.count("driver/threads/thread_model=") == 1, r1)

	# 2) riga gia' presente con =1: si sostituisce, mai due
	var t2 := "[rendering]\nrenderer/rendering_method=\"gl_compatibility\"\ndriver/threads/thread_model=1\n"
	var r2 := Esp.con_filo_disegno(t2)
	var atteso2 := "[rendering]\nrenderer/rendering_method=\"gl_compatibility\"\ndriver/threads/thread_model=2\n"
	_controlla("riga con =1 sostituita", r2 == atteso2 and r2.count("driver/threads/thread_model=") == 1, r2)

	# 3) sezione [rendering] mancante: si aggiunge in fondo
	var t3 := "[application]\n\nconfig/name=\"x\"\n"
	var r3 := Esp.con_filo_disegno(t3)
	var atteso3 := t3 + "\n[rendering]\n\ndriver/threads/thread_model=2\n"
	_controlla("sezione mancante", r3 == atteso3, r3)

	# 4) applicata due volte da' lo stesso testo
	var r1b := Esp.con_filo_disegno(r1)
	var r3b := Esp.con_filo_disegno(r3)
	_controlla("due volte uguale", r1b == r1 and r3b == r3, r1b + " ||| " + r3b)

	print("==== FILO_DISEGNO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
