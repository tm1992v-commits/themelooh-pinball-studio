# SPDX-License-Identifier: GPL-3.0-or-later
## Prova GD4: cottura ed esportazione portano script.gd.
## 1. script.gd arriva uguale nella cartella del gioco (FILE_PACK_ESPORTA);
## 2. i suoni si scelgono col testo di script.gd: colpo_a c'è, mai_usato no;
## 3. le immagini inutili si scelgono col testo di script.gd: l'immagine nominata resta;
## 4. ScriptPro.avvia su un pack in GDScript: inizio() scrive Bumper1.Force = 33 -> scritte bumper1.force = 33;
## 5. lo stesso pack in VBScript dà lo stesso elenco di scritte.
## Avvio: godot --headless --fixed-fps 60 --path . res://tests/test_esporta_gd.tscn
extends Node

const Esp := preload("res://addons/themelooh_pinball_studio/editor/esportazione.gd")
const MODELLO := "res://addons/themelooh_pinball_studio/editor_pro/modello"
const RADICE := "user://prova_esporta_gd"

const SCRIPT_GD := """# script di prova
var Punti = 0

func inizio():
	Bumper1.Force = 33

func Bumper1_Hit():
	suona("colpo_a")
	Punti = Punti + 1

func cambio():
	Prova3DA.Image = "immagine_nominata"

func tuoni():
	suona("tuono_%d" % 2)

func tutto():
	suona("%s")
"""

const SCRIPT_VBS := """' script di prova
Option Explicit
Dim Punti

Sub Table1_Init
	Bumper1.Force = 33
End Sub

Sub Bumper1_Hit
	PlaySound "colpo_a"
	Punti = Punti + 1
End Sub
"""

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _scrivi(percorso: String, testo: String) -> void:
	DirAccess.make_dir_recursive_absolute(percorso.get_base_dir())
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f != null:
		f.store_string(testo)
		f.close()


func _leggi(percorso: String) -> String:
	if not FileAccess.file_exists(percorso):
		return "<<manca>>"
	return FileAccess.get_file_as_string(percorso)


func _copia(da: String, a: String) -> void:
	DirAccess.make_dir_recursive_absolute(a)
	var d := DirAccess.open(da)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.copy_absolute(da.path_join(f), a.path_join(f))
	for s in d.get_directories():
		_copia(da.path_join(s), a.path_join(s))


func _prepara_pack(dir: String) -> void:
	_copia(MODELLO, dir)
	_scrivi(dir.path_join("sounds/colpo_a.wav"), "RIFF....colpo_a")
	_scrivi(dir.path_join("sounds/mai_usato.wav"), "RIFF....mai_usato")
	_scrivi(dir.path_join("sounds/tuono_1.wav"), "RIFF....tuono_1")
	_scrivi(dir.path_join("sounds/tuono_2.wav"), "RIFF....tuono_2")
	_scrivi(dir.path_join("sounds/vento.wav"), "RIFF....vento")
	_scrivi(dir.path_join("images/immagine_nominata.png"), "png nominata")
	_scrivi(dir.path_join("images/immagine_perduta.png"), "png perduta")
	_scrivi(dir.path_join("parts/Prova3DA.json"), JSON.stringify({"$type": "primitive", "image": "immagine_nominata"}))
	_scrivi(dir.path_join("parts/Prova3DB.json"), JSON.stringify({"$type": "primitive", "image": "immagine_perduta"}))


func _ready() -> void:
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		print("==== ESPORTA GD: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	var pack_gd := RADICE.path_join("pack_gd")
	var pack_vbs := RADICE.path_join("pack_vbs")
	var gioco := RADICE.path_join("gioco")
	_prepara_pack(pack_gd)
	_prepara_pack(pack_vbs)
	# il pack in GDScript ha script.gd (comanda) e script.vbs sostituto di una riga
	_scrivi(pack_gd.path_join("script.gd"), SCRIPT_GD)
	_scrivi(pack_gd.path_join("script.vbs"), "' sostituto\nSub Table1_Init : End Sub\n")
	_scrivi(pack_vbs.path_join("script.vbs"), SCRIPT_VBS)

	# 1-3: esportazione
	var r: Dictionary = Esp.copia_cottura_e_pack({"vpx_pack": pack_gd}, "", gioco)
	var dst := gioco.path_join("pack")
	_prova("1 script.gd arriva uguale nella cartella del gioco", _leggi(dst.path_join("script.gd")) == SCRIPT_GD,
		"letto: %s" % _leggi(dst.path_join("script.gd")).left(120))
	_prova("2 colpo_a copiato", FileAccess.file_exists(dst.path_join("sounds/colpo_a.wav")), str(r))
	_prova("2 mai_usato NON copiato", not FileAccess.file_exists(dst.path_join("sounds/mai_usato.wav")))
	_prova("3 immagine nominata resta", FileAccess.file_exists(dst.path_join("images/immagine_nominata.png")),
		str(r.get("immagini_tolte_nomi", [])))
	_prova("3 immagine non nominata tolta", not FileAccess.file_exists(dst.path_join("images/immagine_perduta.png")),
		str(r.get("immagini_tolte_nomi", [])))
	_prova("8 tuono_%d nomina tuono_1 e tuono_2",
		FileAccess.file_exists(dst.path_join("sounds/tuono_1.wav")) and FileAccess.file_exists(dst.path_join("sounds/tuono_2.wav")),
		"tuono_1=%s tuono_2=%s" % [str(FileAccess.file_exists(dst.path_join("sounds/tuono_1.wav"))),
			str(FileAccess.file_exists(dst.path_join("sounds/tuono_2.wav")))])
	_prova("8 vento NON copiato", not FileAccess.file_exists(dst.path_join("sounds/vento.wav")))
	_prova("9 \"%s\" da solo non tiene tutto", not FileAccess.file_exists(dst.path_join("sounds/vento.wav")),
		"vento=%s" % str(FileAccess.file_exists(dst.path_join("sounds/vento.wav"))))

	# 4-5: l'avvio dello script nella cottura PRO
	var ed_gd: Dictionary = DatiMotorePro.costruisci(DatiMotorePro.leggi_pack(pack_gd))
	var rg: Dictionary = ScriptPro.avvia(pack_gd, ed_gd)
	var scritte_gd: Dictionary = rg["scritte"]
	_prova("4 inizio() scrive Bumper1.Force = 33", is_equal_approx(float((scritte_gd.get("bumper1", {}) as Dictionary).get("force", -1.0)), 33.0),
		"scritte=%s errori=%s" % [str(scritte_gd), str(rg.get("errori", []))])
	var ed_vbs: Dictionary = DatiMotorePro.costruisci(DatiMotorePro.leggi_pack(pack_vbs))
	var rv: Dictionary = ScriptPro.avvia(pack_vbs, ed_vbs)
	var scritte_vbs: Dictionary = rv["scritte"]
	_prova("5 VBScript dà le stesse scritte", JSON.stringify(scritte_vbs) == JSON.stringify(scritte_gd),
		"vbs=%s gd=%s errori=%s" % [str(scritte_vbs), str(scritte_gd), str(rv.get("errori", []))])
	# 10: il tavolo Nuovo salvato non si porta dietro script_nuovo_gd.txt; passando a GDScript il testo c'è
	var nuovo := RADICE.path_join("nuovo")
	var doc := DocumentoPro.new()
	var e_nuovo := doc.nuovo(MODELLO)
	var e_salva := doc.salva(nuovo) if e_nuovo == "" else e_nuovo
	var nome_modello := DocumentoPro.MODELLO_GD.get_file()
	_prova("10 tavolo Nuovo salvato senza %s né script_nuovo_gd.txt" % nome_modello,
		e_salva == "" and not FileAccess.file_exists(nuovo.path_join("script_nuovo_gd.txt"))
		and not FileAccess.file_exists(nuovo.path_join(nome_modello)),
		"nuovo=%s salva=%s" % [e_nuovo, e_salva])
	doc.imposta_lingua_script("gd")
	var e_salva2 := doc.salva()
	var testo_modello := _leggi(DocumentoPro.MODELLO_GD)
	var scritto := _leggi(nuovo.path_join("script.gd"))
	_prova("10 in GDScript script.gd ha il testo di %s" % nome_modello,
		e_salva2 == "" and testo_modello != "<<manca>>" and scritto == testo_modello,
		"salva=%s script.gd=%s" % [e_salva2, scritto.left(80)])
	print("==== ESPORTA GD: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
