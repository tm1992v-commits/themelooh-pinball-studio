# SPDX-License-Identifier: GPL-3.0-or-later
## 28/12/2026: lo script del tavolo nella cottura PRO (script_pro.gd): avvio e lettura del testo, senza tavoli veri.
extends Node

var _ok := 0
var _no := 0


func _prova(nome: String, bene: bool, dettaglio := "") -> void:
	if bene: _ok += 1
	else: _no += 1
	print(("OK: " if bene else "FALLITO: ") + nome + ("" if bene else " — " + dettaglio))


func _ready() -> void:
	var testo := """
' A.Visible = 1 in un commento non conta
Dim porte : porte = Array(P1, P2)
Sub Table1_Init : B.Visible = 0 : MaterialColor "Rosso", RGB(1,2,3) : M.Z = 40 : L1.Color = RGB(255,0,0) : End Sub
Sub Apri
  Dim x
  For Each x In porte
    x.X = 10 : x.Y = 20 : x.Z = 30
    x.Visible = True
  Next
  For i = 1 To 3 : For Each x In Gruppo : x.IsDropped = 1 : Next : Next
  G.RotX = G.RotX + 5 : I.Image = "uno" : I.Image = "due"
  F.RotY = 3
End Sub
"""
	var parti: Array = []
	for q in [["A", "primitive"], ["B", "primitive"], ["P1", "primitive"], ["P2", "primitive"], ["W", "surface"], ["G", "primitive"],
			["I", "primitive"], ["F", "flipper"], ["M", "primitive"], ["L1", "light"]]:
		parti.append({"name": q[0], "$type": q[1], "visible": true, "position": {"x": 1.0, "y": 2.0, "z": 3.0}, "color": 0xFFFFFF, "intensity": 0.0})
	var p := ScriptPro.pezzi(testo, parti, {"gruppo": ["w"]})
	_prova("1) i commenti non contano", not p.has("a"))
	_prova("2) mostrato o nascosto", p.has("b") and p["b"]["visibile"])
	_prova("3) giro su un vettore, con la posizione dove si mostra", p.has("p1") and p.has("p2") and p["p1"]["visibile"] and p["p1"]["rif"] == [Vector3(10, 20, 30), 7], str(p.get("p1")))
	_prova("4) giro su una raccolta dentro un altro giro", p.has("w") and p["w"]["abbassato"], str(p.get("w")))
	_prova("5) chi gira ha 12 scatti e l'angolo giusto", _giri(parti[5], p.get("g", {})), str(p.get("g")))
	_prova("6) le immagini che lo script gli dà", p.has("i") and p["i"]["immagini"] == ["uno", "due"], str(p.get("i")))
	_prova("7) le palette hanno già le loro", not p.has("f"))
	# l'avvio vero, con il motore di TPS
	var dir := ProjectSettings.globalize_path("user://prova_script_pro")
	DirAccess.make_dir_recursive_absolute(dir.path_join("parts"))
	_scrivi(dir.path_join("table.json"), JSON.stringify({"$type": "table", "name": "Table1", "right": 952.0, "bottom": 2162.0, "parts": parti.map(func(q): return q["name"])}))
	for q in parti:
		_scrivi(dir.path_join("parts/%s.json" % q["name"]), JSON.stringify(q))
	_scrivi(dir.path_join("script.vbs"), testo)
	var pack: Dictionary = DatiMotorePro.leggi_pack(dir)
	pack["materiali"] = [{"nome": "rosso", "base_color": 0}]
	var prima: Array = pack["parti"]
	var r := ScriptPro.prepara(pack, dir, DatiMotorePro.costruisci(pack))
	var per := {}
	for q in pack["parti"]:
		per[q["name"]] = q
	_prova("8) l'avvio cambia pezzi e materiali", per["B"]["visible"] == false and per["M"]["position"]["z"] == 40.0 and pack["materiali"][0]["base_color"] == 0x030201,
		str([per.get("B"), per.get("M"), pack["materiali"], r["errori"]]))
	_prova("9) il tavolo letto non viene toccato", prima[1]["visible"] == true and prima[8]["position"]["z"] == 3.0)
	_prova("10) la luce prende il colore dello script", int(per["L1"]["color"]) == 0x0000FF, str(per["L1"]))
	# D32: le raccolte del documento sono nomi noti al controllo dello script
	var doc := DocumentoPro.new()
	doc.lingua_script = "gd"
	doc.collezioni["LuciProva"] = {"nome": "LuciProva"}
	doc.ordine_collezioni.append("LuciProva")
	var scheda := SchedaScriptPro.new()
	scheda.costruisci()
	scheda.doc = doc
	scheda._imposta_lingua("gd")
	scheda.codice.text = "func X():\n\tfor l in LuciProva:\n\t\tl.State = 1\n"
	scheda._aggiorna_errore()
	_prova("11) la raccolta del documento e' nota al controllo", scheda.errore.text == "", scheda.errore.text)
	scheda.codice.text = "func X():\n\tfor l in NonEsiste:\n\t\tl.State = 1\n"
	scheda._aggiorna_errore()
	_prova("12) un nome che non esiste e' un errore", scheda.errore.text != "", scheda.errore.text)
	scheda.free()
	OS.move_to_trash(dir)
	print("==== SCRIPT PRO: %d OK, %d FALLITI ====" % [_ok, _no])
	get_tree().quit(1 if _no > 0 else 0)


func _giri(p: Dictionary, voce: Dictionary) -> bool:
	if voce.is_empty():
		return false
	for m in ScriptPro.scatti(p, voce):
		if m["tipo"] == "script_rot":
			return m["scatti"].size() == 12 and m["scatti"][3]["pezzo"]["prim_rot1_x"] == 90.0 and m["parte"]["proprieta_giro"] == "rotx"
	return false


func _scrivi(f: String, t: String) -> void:
	FileAccess.open(f, FileAccess.WRITE).store_string(t)
