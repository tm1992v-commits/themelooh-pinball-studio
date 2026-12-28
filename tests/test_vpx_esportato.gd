# SPDX-License-Identifier: GPL-3.0-or-later
## EX1 (28/12/2026): nel gioco esportato entra solo ciò che il gioco legge. Un .vpx accanto alla cottura non finisce nel
## gioco; con il motore VPX (vpx_motore) editor2d.json copiato non porta urti ne' urti_tutti; senza motore il file
## copiato è identico; il file di partenza non cambia mai.
## Avvio: godot --headless --path . res://tests/test_vpx_esportato.tscn
extends Node
var ok := 0
var falliti := 0

const EDITOR2D_PESANTE := '{"tavolo":{"proprieta":{"FileName":"Tavolo Vero"}},"urti_tutti":[1,2,3],"urti":{"a":1},"numero":0.1,"grande":1234567.891,"lungo":1.5126981234567}'

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _scrivi(p: String, testo: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(testo)
	f.close()

func _files_con_estensione(dir: String, est: String, trovati: Array) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if f.get_extension().to_lower() == est:
			trovati.append(dir.path_join(f))
	for sub in da.get_directories():
		_files_con_estensione(dir.path_join(sub), est, trovati)

func _stessi_dati(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in b:
		if not a.has(k) or str(a[k]) != str(b[k]):
			return false
	return true

func _prepara(caso: String) -> Dictionary:
	var radice := ProjectSettings.globalize_path("user://prova_vpx_esportato/" + caso)
	var cot := radice.path_join("tavolo")
	var pack := cot.path_join("pack")
	_scrivi(cot.path_join("cottura/play2d.json"), "{}")
	_scrivi(cot.path_join("cottura/editor2d.json"), EDITOR2D_PESANTE)
	_scrivi(pack.path_join("script.vbs"), "' prova")
	_scrivi(pack.path_join("table.json"), "{}")
	_scrivi(pack.path_join("Tavolo Vero.vpx"), "VPX finto nel pack")
	_scrivi(cot.path_join("cottura/accanto.vpx"), "VPX finto accanto alla cottura")
	return {"radice": radice, "cottura": cot.path_join("cottura"), "pack": pack, "gioco": radice.path_join("uscita/gioco")}

func _caso_con_motore() -> void:
	var c := _prepara("con_motore")
	var sorgente := str(c["cottura"]).path_join("editor2d.json")
	var testo_prima := FileAccess.get_file_as_string(sorgente)
	var d := {"vpx_cottura": c["cottura"], "vpx_pack": c["pack"], "vpx_motore": {"tipo": "vpx"}}
	var r: Dictionary = Esportazione.copia_cottura_e_pack(d, str(c["radice"]), str(c["gioco"]))
	var copiato := str(c["gioco"]).path_join("cottura/editor2d.json")
	var testo_dopo := FileAccess.get_file_as_string(copiato)
	var j = JSON.parse_string(testo_dopo)
	var atteso: Dictionary = JSON.parse_string(testo_prima)
	atteso.erase("urti_tutti")
	atteso.erase("urti")
	_prova("con motore: editor2d.json copiato", FileAccess.file_exists(copiato) and j is Dictionary, testo_dopo.left(80))
	_prova("con motore: niente urti ne' urti_tutti", j is Dictionary and not (j as Dictionary).has("urti") and not (j as Dictionary).has("urti_tutti"), testo_dopo.left(120))
	var jd: Dictionary = j if j is Dictionary else {}
	_prova("con motore: altre chiavi uguali (0.1, 1234567.891)", j is Dictionary and _stessi_dati(jd, atteso) \
			and float(jd.get("numero", 0.0)) == 0.1 and float(jd.get("grande", 0.0)) == 1234567.891 \
			and float(jd.get("lungo", 0.0)) == 1.5126981234567, testo_dopo)
	_prova("con motore: file di partenza non cambia", FileAccess.get_file_as_string(sorgente) == testo_prima)
	var vpx: Array = []
	_files_con_estensione(str(c["gioco"]), "vpx", vpx)
	_prova("con motore: nessun .vpx nel gioco", vpx.is_empty(), str(vpx))
	_prova("con motore: editor2d.json non mancante", not (r.get("mancanti", []) as Array).has("editor2d.json"), str(r.get("mancanti", [])))

func _caso_senza_motore() -> void:
	var c := _prepara("senza_motore")
	var sorgente := str(c["cottura"]).path_join("editor2d.json")
	var testo_prima := FileAccess.get_file_as_string(sorgente)
	var d := {"vpx_cottura": c["cottura"], "vpx_pack": c["pack"]}
	Esportazione.copia_cottura_e_pack(d, str(c["radice"]), str(c["gioco"]))
	var copiato := str(c["gioco"]).path_join("cottura/editor2d.json")
	_prova("senza motore: editor2d.json identico byte per byte", FileAccess.file_exists(copiato) and FileAccess.get_file_as_string(copiato) == testo_prima)
	_prova("senza motore: file di partenza non cambia", FileAccess.get_file_as_string(sorgente) == testo_prima)
	var vpx: Array = []
	_files_con_estensione(str(c["gioco"]), "vpx", vpx)
	_prova("senza motore: nessun .vpx nel gioco", vpx.is_empty(), str(vpx))

func _ready() -> void:
	_caso_con_motore()
	_caso_senza_motore()
	print("==== VPX ESPORTATO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
