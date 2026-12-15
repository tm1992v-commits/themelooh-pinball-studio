## SPDX-License-Identifier: GPL-3.0-or-later
## RISCRIVE IL MANIFESTO DI UNA COTTURA (R7, 05/12/2026): usa lo strumento del plugin (PacchettoCottura.scrivi_manifesto),
## non si tocca pacchetto.json a mano. Serve quando nella cartella della cottura si aggiunge o si toglie un file (es. la
## misura dei tiri misura2d.json) e le impronte SHA-256 del manifesto non tornano più.
## L'«origine» del manifesto esistente (programma, versione, tavolo, profilo) si conserva; se non c'è un manifesto si scrive
## un'origine vuota.
## Uso: godot --headless --path . res://tools/scrivi_manifesto.tscn -- --cottura=DIR
## Esce 0 se il manifesto è stato scritto, 2 se manca la cartella, 1 se la scrittura non riesce.
extends Node

const PacchettoCottura := preload("res://addons/themelooh_pinball_studio/editor/pacchetto_cottura.gd")

func _ready() -> void:
	var cartella := Parametri.arg("cottura")
	if cartella == "":
		print("SCRIVI MANIFESTO: serve --cottura=DIR")
		get_tree().quit(2)
		return
	if not DirAccess.dir_exists_absolute(cartella):
		print("SCRIVI MANIFESTO: cartella non trovata: %s" % cartella)
		get_tree().quit(2)
		return
	var origine := {}
	var vecchio := cartella.path_join("pacchetto.json")
	if FileAccess.file_exists(vecchio):
		var m = JSON.parse_string(FileAccess.get_file_as_string(vecchio))
		if m is Dictionary and m.get("origine") is Dictionary:
			origine = m["origine"]
	var r := PacchettoCottura.scrivi_manifesto(cartella, origine)
	print("SCRIVI MANIFESTO: %s" % str(r.get("messaggio", "")))
	get_tree().quit(0 if bool(r.get("ok", false)) else 1)
