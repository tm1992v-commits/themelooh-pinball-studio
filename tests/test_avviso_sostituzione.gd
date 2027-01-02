# SPDX-License-Identifier: GPL-3.0-or-later
## W14: prova di Esportazione.verra_sostituito (l'avviso "Il gioco esiste già" dell'editor) e di
## ConsegnaGioco.destinazione. Non esporta niente: usa solo user://prova_sostituzione.
extends Node

const Esp := preload("res://addons/themelooh_pinball_studio/editor/esportazione.gd")
const ConsegnaGioco := preload("res://addons/themelooh_pinball_studio/editor/consegna_gioco.gd")

var ok := 0
var falliti := 0

func _controlla(nome: String, cond: bool, avuto: String = "") -> void:
	if cond:
		ok += 1
	else:
		falliti += 1
		print("FALLITO ", nome, ": ", avuto.substr(0, 400).replace("\n", "\\n"))

func _metti_file(percorso: String) -> void:
	DirAccess.make_dir_recursive_absolute(percorso.get_base_dir())
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	f.store_string("prova w14")
	f.close()

func _ready() -> void:
	var base := "user://prova_sostituzione"
	var pronti := base.path_join("pronti")
	var vecchia_cartella := ConsegnaGioco.cartella_prova
	ConsegnaGioco.cartella_prova = pronti
	var creati: Array[String] = []

	# 0) destinazione: linux senza suffisso, windows con _windows
	_controlla("destinazione linux", ConsegnaGioco.destinazione("tavolo_prova", "linux") == pronti.path_join("tavolo_prova"), ConsegnaGioco.destinazione("tavolo_prova", "linux"))
	_controlla("destinazione windows", ConsegnaGioco.destinazione("tavolo_prova", "windows") == pronti.path_join("tavolo_prova_windows"), ConsegnaGioco.destinazione("tavolo_prova", "windows"))

	var pinproj := base.path_join("progetto.pinproj")
	var p := ProgettoEditor.new()
	p.desc = {"titolo": "Tavolo Prova"}
	p.cartella = pinproj

	# 1) cartella assente -> ""
	var r1 := Esp.verra_sostituito(p, "linux")
	_controlla("cartella assente", r1 == "", r1)

	# 2) cartella vuota -> ""
	DirAccess.make_dir_recursive_absolute(pronti)
	creati.append(pronti)
	var r2 := Esp.verra_sostituito(p, "linux")
	_controlla("cartella vuota", r2 == "", r2)

	# 3) con un file -> il percorso giusto (linux e windows)
	var f_linux := pronti.path_join("tavolo_prova").path_join("gioco.x86_64")
	var f_win := pronti.path_join("tavolo_prova_windows").path_join("gioco.exe")
	_metti_file(f_linux)
	creati.append(f_linux)
	creati.append(f_linux.get_base_dir())
	_metti_file(f_win)
	creati.append(f_win)
	creati.append(f_win.get_base_dir())
	var r3 := Esp.verra_sostituito(p, "linux")
	_controlla("linux con file", r3 == pronti.path_join("tavolo_prova"), r3)
	var r4 := Esp.verra_sostituito(p, "windows")
	_controlla("windows con file", r4 == pronti.path_join("tavolo_prova_windows"), r4)

	# 4) godot con progetto esistente -> percorso
	var dir_godot := pinproj.path_join("esportati").path_join("progetto_godot").path_join("tavolo_prova")
	var f_godot := dir_godot.path_join("project.godot")
	_metti_file(f_godot)
	creati.append(f_godot)
	creati.append(dir_godot)
	creati.append(dir_godot.get_base_dir())
	creati.append(dir_godot.get_base_dir().get_base_dir())
	creati.append(pinproj)
	var r5 := Esp.verra_sostituito(p, "godot")
	_controlla("godot con progetto", r5 == dir_godot, r5)

	# 5) progetto mai salvato -> ""
	var q := ProgettoEditor.new()
	q.desc = {"titolo": "Tavolo Prova"}
	var r6 := Esp.verra_sostituito(q, "linux")
	_controlla("progetto mai salvato", r6 == "", r6)
	var r7 := Esp.verra_sostituito(q, "godot")
	_controlla("progetto mai salvato godot", r7 == "", r7)

	# 6) dopo le chiamate i file ci sono ancora
	_controlla("file ancora presenti", FileAccess.file_exists(f_linux) and FileAccess.file_exists(f_win) and FileAccess.file_exists(f_godot), "")

	# pulizia: rimetto cartella_prova com'era e toglio solo cio' che ho creato
	ConsegnaGioco.cartella_prova = vecchia_cartella
	for c in creati:
		if FileAccess.file_exists(c):
			DirAccess.remove_absolute(c)
	for i in range(creati.size() - 1, -1, -1):
		var c: String = creati[i]
		if DirAccess.dir_exists_absolute(c):
			DirAccess.remove_absolute(c)   # rimuove solo cartelle vuote
	print("PROVA AVVISO SOSTITUZIONE: ok=", ok, " falliti=", falliti)
	get_tree().quit(1 if falliti > 0 else 0)
