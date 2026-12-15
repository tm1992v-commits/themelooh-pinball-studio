# SPDX-License-Identifier: GPL-3.0-or-later
## Prova del LANCIO come sul telefono (02/12/2026): partita normale, nessun argomento di prova, solo tocchi sullo schermo.
## 1) un tocco fuori partita la fa partire; 2) aspetta la pallina sulla molla; 3) tocco nel punto dato (--tocco=x:y in frazioni dello schermo,
## oppure sopra la corsia vista sullo schermo), tenuto premuto --tieni= secondi, poi lasciato; 4) segue la pallina: esce dalla corsia? sale in cima?
## Stampa dove sta la corsia sullo schermo, quale azione ha preso il tocco, e il risultato. Esce con codice 1 se la pallina non è stata lanciata.
## Uso: godot --path . res://tools/prova_lancio_touch.tscn -- --tavolo_file=F [--tocco=0.9:0.85] [--tieni=0.8] [--risoluzione=720]
extends Node

var main: Node

func _tocca(pos: Vector2, premuto: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = premuto
	get_viewport().push_input(e, true)

func _ready() -> void:
	main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(2.5).timeout
	var t: TavoloFisico = main.tavolo
	var dim := get_viewport().get_visible_rect().size
	print("LANCIO schermo %s motore=%s stato=%d" % [dim, t.descrizione_motore(), main.regole.stato])
	_tocca(dim * 0.5, true)       # fuori partita: un tocco = START
	_tocca(dim * 0.5, false)
	await get_tree().create_timer(2.0).timeout
	print("LANCIO dopo START: stato=%d pallina_in_corsia=%s aspetta_molla=%s" % [main.regole.stato, t.pallina_in_corsia != null, t.aspetta_molla()])
	if t.pallina_in_corsia == null:
		print("LANCIO ERRORE: nessuna pallina sulla molla dopo START")
		get_tree().quit(1)
		return
	var lancio_pos: Vector2 = t._lancio_pos
	var sulla_corsia: Vector2 = get_viewport().get_canvas_transform() * lancio_pos
	print("LANCIO corsia sullo schermo: x=%.0f y=%.0f (frazioni %.2f %.2f)" % [sulla_corsia.x, sulla_corsia.y, sulla_corsia.x / dim.x, sulla_corsia.y / dim.y])
	var pos := sulla_corsia
	if Parametri.arg("tocco") != "":
		var q := Parametri.arg("tocco").split(":")
		pos = Vector2(float(q[0]) * dim.x, float(q[1]) * dim.y)
	var tieni := float(Parametri.arg("tieni")) if Parametri.arg("tieni") != "" else 0.8
	print("LANCIO tocco a x=%.0f y=%.0f (frazioni %.2f %.2f), tenuto %.2f s" % [pos.x, pos.y, pos.x / dim.x, pos.y / dim.y, tieni])
	var palla = t.pallina_in_corsia
	var y0: float = palla.global_position.y
	_tocca(pos, true)
	await get_tree().create_timer(0.1).timeout
	print("LANCIO premuto: caricando=%s carica=%.2f" % [t.caricando, t.carica])
	await get_tree().create_timer(tieni).timeout
	print("LANCIO prima di lasciare: caricando=%s carica=%.2f" % [t.caricando, t.carica])
	_tocca(pos, false)
	var y_min := y0
	var uscita := -1.0
	for i in 120:
		await get_tree().create_timer(0.05).timeout
		if is_instance_valid(palla):
			y_min = minf(y_min, palla.global_position.y)
			if uscita < 0.0 and t.pallina_in_corsia == null and palla.global_position.y < y0 - 150.0:
				uscita = i * 0.05
	# «lanciata» = QUELLA pallina è salita di più di 150 mm uscendo dalla corsia (momento registrato nel ciclo). Non si guarda lo stato
	# finale: dopo 6 s la pallina può essere già scesa e persa, e dalla coda può essere nata una pallina NUOVA sulla molla.
	var lanciata := uscita >= 0.0
	print("LANCIO RISULTATO: lanciata=%s (y partenza %.0f, punto più alto %.0f mm, esce dopo %.2f s); alla fine: pallina in corsia (anche una nuova) = %s" % [lanciata, y0, y_min, uscita, t.pallina_in_corsia != null])
	get_tree().quit(0 if lanciata else 1)
