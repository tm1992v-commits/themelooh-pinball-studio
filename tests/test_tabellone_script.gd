# SPDX-License-Identifier: GPL-3.0-or-later
## Tabellone dello script senza FlexDMD (25/12/2026, telefono): grafica/tabellone_script.gd legge tabellone.json della cottura.
## Avvio: godot --headless --path . res://tests/test_tabellone_script.tscn
extends Node
var ok := 0
var falliti := 0
var righe := {"dLine(0)": "", "dLine(1)": "", "dLine(2)": " "}

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _ready() -> void:
	var via := "res://addons/themelooh_pinball_studio/grafica/tabellone_script.gd"
	if not ResourceLoader.exists(via):
		_prova("tabellone_script.gd esiste", false)
	else:
		var f := FileAccess.open("user://tab_prova.json", FileAccess.WRITE)
		f.store_string('{"area":[196,22,580,145],"scena":[256,64],"casella":[12,22],"righe":[[8,6],[8,34]],"colonne":20,"segni":{"65":"d_a","49":"d_1","177":"d_1a"},"testo":["dLine(0)","dLine(1)"],"sfondo":"dLine(2)","sfondi":["d_title"]}')
		f.close()
		var chieste: Array = []
		var tex := PlaceholderTexture2D.new()
		var t = load(via).new()
		add_child(t)
		_prova("prepara", t.prepara("user://tab_prova.json", func(e): return righe.get(e, ""), func(n): chieste.append(n); return tex))
		righe["dLine(0)"] = "A 1"
		righe["dLine(1)"] = " " + String.chr(177) + "+"
		t.aggiorna()
		var c: Array = t.caselle
		_prova("tre segni: vuoti e senza immagine saltati", c.size() == 3, str(c))
		if c.size() == 3:
			var k := 580.0 / 256.0
			_prova("nomi delle immagini", c[0][0] == "d_a" and c[1][0] == "d_1" and c[2][0] == "d_1a", str(c))
			_prova("prima casella", (c[0][1] as Rect2).is_equal_approx(Rect2(196 + 8 * k, 22 + 6 * 145.0 / 64.0, 12 * k, 22 * 145.0 / 64.0)), str(c[0][1]))
			_prova("seconda riga, seconda colonna", (c[2][1] as Rect2).position.is_equal_approx(Vector2(196 + 20 * k, 22 + 34 * 145.0 / 64.0)), str(c[2][1]))
		righe["dLine(2)"] = "d_title"
		t.aggiorna()
		_prova("titolo a tutta area, sotto le lettere", t.caselle.size() == 4 and t.caselle[0][0] == "d_title" and (t.caselle[0][1] as Rect2).is_equal_approx(Rect2(196, 22, 580, 145)))
		righe["dLine(2)"] = "d_border"
		t.aggiorna()
		_prova("altri sfondi non si disegnano", t.caselle.size() == 3)
		_prova("file che manca", not load(via).new().prepara("user://no.json", func(_e): return "", func(_n): return null))
	print("==== TABELLONE SCRIPT: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
