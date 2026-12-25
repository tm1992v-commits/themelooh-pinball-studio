# SPDX-License-Identifier: GPL-3.0-or-later
## Dati del tavolo dentro l'APK (25/12/2026): motore/dati_android.gd impacchetta e scompatta cottura, pack e script comuni.
## Avvio: godot --headless --path . res://tests/test_dati_android.tscn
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

func _scrivi(p: String, testo: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(testo)
	f.close()

func _ready() -> void:
	var via := "res://addons/themelooh_pinball_studio/motore/dati_android.gd"
	if not ResourceLoader.exists(via):
		_prova("dati_android.gd esiste", false)
	else:
		var D = load(via)
		var g := ProjectSettings.globalize_path("user://prova_apk/gioco")
		var u := ProjectSettings.globalize_path("user://prova_apk/telefono")
		_scrivi(g + "/tavolo.tavolo.bin", "TAVOLO1")
		_scrivi(g + "/cottura/play2d.json", "{}")
		_scrivi(g + "/pack/parts/a b.json", "pezzo")
		_scrivi(g + "/pack/sounds/x.wav", "suono")
		_scrivi(g + "/musica/m.ogg", "musica")
		_scrivi(u + "/vecchio.txt", "resto di una versione precedente")
		_prova("impacchetta: 5 file", D.impacchetta(g, ["cottura", "pack", "musica", "tavolo.tavolo.bin"], g + "/dati_tavolo.zip") == 5)
		_prova("scompatta la prima volta", D.scompatta(g + "/dati_tavolo.zip", u) == 5)
		_prova("file uguali, nomi con spazi", FileAccess.get_file_as_string(u + "/pack/parts/a b.json") == "pezzo" and FileAccess.get_file_as_string(u + "/tavolo.tavolo.bin") == "TAVOLO1")
		_prova("la versione vecchia sparisce", not FileAccess.file_exists(u + "/vecchio.txt"))
		_prova("seconda volta: gia' a posto, non riscrive (0)", D.scompatta(g + "/dati_tavolo.zip", u) == 0)
		_scrivi(g + "/tavolo.tavolo.bin", "TAVOLO2")
		D.impacchetta(g, ["cottura", "pack", "musica", "tavolo.tavolo.bin"], g + "/dati_tavolo.zip")
		_prova("APK nuovo: riscrive", D.scompatta(g + "/dati_tavolo.zip", u) == 5 and FileAccess.get_file_as_string(u + "/tavolo.tavolo.bin") == "TAVOLO2")
		_prova("archivio che manca: -1", D.scompatta(g + "/non_esiste.zip", u) == -1)
		load("res://addons/themelooh_pinball_studio/editor/esportazione.gd")._svuota(g, ["dati_tavolo.zip"])
		_prova("svuota la cartella ma tiene l'archivio", FileAccess.file_exists(g + "/dati_tavolo.zip") and not FileAccess.file_exists(g + "/tavolo.tavolo.bin") and not DirAccess.dir_exists_absolute(g + "/cottura"))
		OS.move_to_trash(ProjectSettings.globalize_path("user://prova_apk"))
	print("==== DATI ANDROID: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
