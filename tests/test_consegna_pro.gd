# SPDX-License-Identifier: GPL-3.0-or-later
## Prova CP23/D36: _consegna del ponte PRO consegna il progetto Godot esportato nella cartella
## «progetto_godot»; se c'e' gia' ed e' stata modificata in Godot si mette da parte, non si cancella.
extends Node

const BASE := "user://prova_consegna"

var ok := 0
var falliti := 0

func _controlla(cond: bool, nome: String) -> void:
	if cond:
		ok += 1
	else:
		falliti += 1
		print("FALLITO: " + nome)

func _scrivi(p: String, testo: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f != null:
		f.store_string(testo)
		f.close()

func _pulisci(p: String) -> void:
	if not DirAccess.dir_exists_absolute(p):
		return
	var d := DirAccess.open(p)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if n != "." and n != "..":
			var q := p.path_join(n)
			if d.current_is_dir():
				_pulisci(q)
			else:
				DirAccess.remove_absolute(q)
		n = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(p)

func _ready() -> void:
	_pulisci(BASE)
	var src := BASE.path_join("src")
	var dst := BASE.path_join("dst")
	_scrivi(src.path_join("progetto_godot/gioco/project.godot"), "config_version=5\n")
	_scrivi(src.path_join("linux/LEGGIMI_ESPORTAZIONE.md"), "legge\n")
	var p = load("res://addons/themelooh_pinball_studio/editor_pro/ponte_pro.gd").new()
	# 1) consegna del progetto Godot: finisce in dst/progetto_godot
	_controlla(p._consegna(src, dst, "godot") == "", "consegna godot rende vuoto")
	_controlla(FileAccess.file_exists(dst.path_join("progetto_godot/gioco/project.godot")), "dst/progetto_godot/gioco/project.godot esiste")
	# 2) linux sullo stesso dst: progetto_godot resta
	_controlla(p._consegna(src, dst, "linux") == "", "consegna linux rende vuoto")
	_controlla(FileAccess.file_exists(dst.path_join("linux/LEGGIMI_ESPORTAZIONE.md")), "dst/linux/LEGGIMI_ESPORTAZIONE.md esiste")
	_controlla(FileAccess.file_exists(dst.path_join("progetto_godot/gioco/project.godot")), "progetto_godot resta dopo linux")
	# 3) progetto_godot modificato in Godot: messo da parte in progetto_godot.prima_*
	_scrivi(dst.path_join("progetto_godot/mio.txt"), "lavoro mio\n")
	_controlla(p._consegna(src, dst, "godot") == "", "seconda consegna godot rende vuoto")
	var messo := ""
	for sub in DirAccess.get_directories_at(dst):
		if str(sub).begins_with("progetto_godot.prima_"):
			messo = str(sub)
			break
	_controlla(messo != "", "cartella progetto_godot.prima_* presente")
	_controlla(messo != "" and FileAccess.file_exists(dst.path_join(messo).path_join("mio.txt")), "mio.txt sta ancora in progetto_godot.prima_*")
	_controlla(FileAccess.file_exists(dst.path_join("progetto_godot/gioco/project.godot")), "nuovo progetto_godot consegnato")
	# 4) dst che non e' una nostra esportazione: rifiutato e intatto
	var estraneo := BASE.path_join("estraneo")
	_scrivi(estraneo.path_join("altro/x.txt"), "x\n")
	_controlla(p._consegna(src, estraneo, "godot") != "", "dst estraneo rifiutato")
	_controlla(FileAccess.file_exists(estraneo.path_join("altro/x.txt")), "dst estraneo intatto")
	_controlla(DirAccess.get_directories_at(estraneo).size() == 1, "dst estraneo non modificato")
	# 5) piattaforma senza cartella in src: errore
	_controlla(p._consegna(src, dst, "windows") != "", "windows senza cartella da errore")
	p.free()
	print("==== CONSEGNA PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
