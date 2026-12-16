# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI R1 (17/12/2026): il banco trova da solo il pack del tavolo col contenuto della cottura (TrovaPack.cerca).
## Dati finti creati qui in user:// (nessun dato esterno): 1 cottura con 20 pezzi + 2 palle, 2 pack per caso:
## 1. vince il pack che copre 19/20 pezzi (95 %, al limite);
## 2. sotto soglia (18/20) → nessun pack;
## 3. parità (20/20 e 20/20) → nessun pack.
## Avvio: godot --headless --path . res://tests/test_trova_pack.tscn
extends Node

const CercaPack := preload("res://addons/themelooh_pinball_studio/motore_vpx/trova_pack.gd")
const RADICE := "user://prova_trova_pack"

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
	await get_tree().process_frame
	_cancella(RADICE)
	_prova_vince_giusto()
	_prova_sotto_soglia()
	_prova_parita()
	_cancella(RADICE)
	print("==== TROVA PACK: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


func _prova_vince_giusto() -> void:
	var caso := RADICE.path_join("giusto")
	_crea_caso(caso, [19, 10])
	var r := CercaPack.cerca(caso.path_join("cottura"))
	_prova("vince il pack che copre di più", str(r["percorso"]).ends_with("pack_a"), str(r))
	_prova("conta 19/20 pezzi (palle escluse)", int(r["coperti"]) == 19 and int(r["totale"]) == 20, str(r))
	_prova("trovato => motivo vuoto", str(r["motivo"]) == "", str(r))


func _prova_sotto_soglia() -> void:
	var caso := RADICE.path_join("sotto")
	_crea_caso(caso, [18, 5])
	var r := CercaPack.cerca(caso.path_join("cottura"))
	_prova("sotto il 95% nessun pack", str(r["percorso"]) == "", str(r))
	_prova("sotto soglia spiega il motivo", str(r["motivo"]).contains("95"), str(r))


func _prova_parita() -> void:
	var caso := RADICE.path_join("parita")
	_crea_caso(caso, [20, 20])
	var r := CercaPack.cerca(caso.path_join("cottura"))
	_prova("a parità nessun pack", str(r["percorso"]) == "", str(r))
	_prova("parità spiegata nel motivo", str(r["motivo"]).contains("parità"), str(r))


## Crea cottura finta (20 pezzi + 2 palle) e due pack (script.vbs + parts/) con i pezzi coperti richiesti.
func _crea_caso(caso: String, coperti: Array) -> void:
	var cot := caso.path_join("cottura")
	DirAccess.make_dir_recursive_absolute(cot)
	var elementi: Array = []
	var nomi: Array = []
	for i in 20:
		var n := "pezzo_%02d" % i
		nomi.append(n)
		elementi.append({"nome": n, "tipo": "primitive"})
	for i in 2:
		elementi.append({"nome": "palla_%d" % i, "tipo": "palla"})
	_scritti(cot.path_join("editor2d.json"), JSON.stringify({"elementi": elementi}))
	var lettere := ["a", "b"]
	for k in 2:
		var pack := caso.path_join("pack_" + lettere[k])
		DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
		_scritti(pack.path_join("script.vbs"), "' script finto\n")
		for i in int(coperti[k]):
			_scritti(pack.path_join("parts").path_join(nomi[i] + ".json"), "{}")


func _scritti(percorso: String, testo: String) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	f.store_string(testo)
	f.close()


func _cancella(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(dir.path_join(f))
	for sub in d.get_directories():
		_cancella(dir.path_join(sub))
	DirAccess.remove_absolute(dir)
