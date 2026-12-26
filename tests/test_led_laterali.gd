# SPDX-License-Identifier: GPL-3.0-or-later
## LED ai lati del tavolo (25/12/2026): grafica/led_laterali.gd legge led.json della cottura.
## Avvio: godot --path . res://tests/test_led_laterali.tscn (con --headless salta le 3 prove sulle posizioni)
extends Node
var ok := 0
var falliti := 0

class ScriptFinto extends RefCounted:
	var veri := {}
	var chieste := 0
	func valuta(e: String):
		chieste += 1
		return veri.get(e, false)

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _ready() -> void:
	var percorso := "user://led_prova.json"
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	f.store_string('{"led":[[20,2142,0],[60,150,1],[952,300,0]],"dimensione":[10,19],"alone":24,"modi":[["tilt","Tilted"],["attesa","Not bGameInPlay"],["multiball","bMultiBallMode"]]}')
	f.close()
	var classe = load("res://addons/themelooh_pinball_studio/grafica/led_laterali.gd") if ResourceLoader.exists("res://addons/themelooh_pinball_studio/grafica/led_laterali.gd") else null
	_prova("led_laterali.gd esiste", classe != null)
	if classe != null:
		var s := ScriptFinto.new()
		var l = classe.new()
		add_child(l)
		_prova("prepara: 3 LED", l.prepara(percorso, s.valuta) == 3)
		var mm: MultiMesh = null
		for c in l.get_children():
			if c is MultiMeshInstance2D:
				mm = c.multimesh
		_prova("un solo MultiMesh con 3 istanze", mm != null and mm.instance_count == 3)
		if mm != null and DisplayServer.get_name() != "headless":      # senza finestra Godot non conserva le istanze
			_prova("posizione del secondo LED", mm.get_instance_transform_2d(1).origin.is_equal_approx(Vector2(60, 150)))
			_prova("coricato quello in alto", absf(mm.get_instance_transform_2d(1).get_rotation() - PI * 0.5) < 1e-4)
			_prova("posto nel giro 0, 1/3, 2/3", absf(mm.get_instance_custom_data(1).r - 1.0 / 3.0) < 1e-3)
		l.aggiorna_modo()
		_prova("nessuna condizione vera = gioco", l.modo == "gioco", str(l.modo))
		s.veri = {"Not bGameInPlay": true, "bMultiBallMode": true}
		l.aggiorna_modo()
		_prova("vince la prima vera: attesa", l.modo == "attesa", str(l.modo))
		s.veri["Tilted"] = -1
		l.aggiorna_modo()
		_prova("VBScript True = -1: tilt", l.modo == "tilt", str(l.modo))
		s.veri = {"Not bGameInPlay": "0", "bMultiBallMode": "-1", "Tilted": "False"}        # il motore risponde a parole
		l.aggiorna_modo()
		_prova("risposte a parole: 0 e False sono falsi, -1 e' vero", l.modo == "multiball", str(l.modo))
		s.veri = {"Not bGameInPlay": "True"}
		l.aggiorna_modo()
		_prova("True a parole = vero", l.modo == "attesa", str(l.modo))
		var prima: int = s.chieste
		for i in 30:
			l._process(1.0 / 60.0)
		_prova("le condizioni si chiedono al massimo 5 volte al secondo", s.chieste - prima <= 9 and s.chieste > prima, str(s.chieste - prima))
		_prova("file che manca = 0 LED", classe.new().prepara("user://non_esiste.json", s.valuta) == 0)
	print("==== LED LATERALI: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
