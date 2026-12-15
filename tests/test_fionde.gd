# SPDX-License-Identifier: GPL-3.0-or-later
## TEST DELLE FIONDE (R13D, 08/12/2026): le due regole generali che fanno muovere la gomma e le pose delle fionde in OGNI
## tavolo (grafica/vista_2d.gd):
##   1) il tratto-fionda si tende anche quando l'evento porta l'id del PEZZO e non quello del TRATTO («<pezzo>#<n>»): il
##      motore il motore importato manda il nome del muro, il motore dell'editor la chiave del tratto;
##   2) una posa «appare» dura almeno DUE fotogrammi a 60 FPS (33 ms): con 20 ms cadeva fra due fotogrammi e la fionda
##      restava ferma (difetto del tavolo pilota: animava la sinistra e non la destra).
## Uso: godot --headless --path . res://tests/test_fionde.tscn
extends Node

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
	# 1) chiave del lampo: l'evento del PEZZO deve tendere tutti i tratti di quel muro
	var f := {}
	_prova("evento del pezzo: nessun tratto teso a riposo", Vista2D.tira_tratto(f, "muro", 0) == 0.0)
	f["muro"] = 0.12
	_prova("evento del pezzo («muro») tende il primo tratto", is_equal_approx(Vista2D.tira_tratto(f, "muro", 0), 1.0))
	_prova("evento del pezzo tende anche il secondo tratto", is_equal_approx(Vista2D.tira_tratto(f, "muro", 1), 1.0))
	_prova("evento del pezzo non tende un ALTRO muro", Vista2D.tira_tratto(f, "altro", 0) == 0.0)
	# 2) chiave del TRATTO (motore dell'editor): resta valida come prima
	var g := {"muro#1": 0.06}
	_prova("evento del tratto («muro#1») tende il tratto 1 a metà", is_equal_approx(Vista2D.tira_tratto(g, "muro", 1), 0.5))
	_prova("evento del tratto non tende il tratto 0", Vista2D.tira_tratto(g, "muro", 0) == 0.0)
	# 3) durata minima di una posa «appare»: due fotogrammi a 60 FPS, uguale per tutte le pose
	_prova("posa da 20 ms portata a due fotogrammi", is_equal_approx(Vista2D.durata_posa({"muovi_tempo": 0.02}), 2.0 / 60.0))
	_prova("posa più lunga non accorciata", is_equal_approx(Vista2D.durata_posa({"muovi_tempo": 0.5}), 0.5))
	_prova("posa senza tempo dichiarato: resta il tempo di sempre (0,3 s)", is_equal_approx(Vista2D.durata_posa({}), 0.3))
	_prova("posa da 1 fotogramma (16,7 ms) portata a due", is_equal_approx(Vista2D.durata_posa({"muovi_tempo": 1.0 / 60.0}), 2.0 / 60.0))
	# 4) il pezzo di un evento si ricava dal tratto (serve a far reagire le immagini dello script)
	_prova("pezzo dell'evento senza tratto", Vista2D.pezzo_evento("muro") == "muro")
	_prova("pezzo dell'evento con tratto", Vista2D.pezzo_evento("muro#3") == "muro")
	print("==== FIONDE: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
