# SPDX-License-Identifier: GPL-3.0-or-later
## TPS – CARTELLE VERE ACCANTO ALL'ESEGUIBILE (21/12/2026). GPLv3+.
## Nel gioco esportato per PC (Linux/Windows) res:// diventa la cartella dell'eseguibile: quello che sta dentro al
## .pck non è un file vero sul disco. Il motore C++ (libwinevbs, i plugin) e Play2D (FileAccess.file_exists sui PNG
## della cottura) leggono invece res://gioco/cottura, res://gioco/pack e res://scripts come FILE VERI: senza di essi
## lo script originale del tavolo non parte («SCRIPT TAVOLO ... avvio ERRORE | file letti 0») e la grafica cotta
## non si trova. Questo plugin di esportazione copia quelle cartelle accanto all'eseguibile, con la stessa struttura
## del progetto, e le toglie dal .pck per non duplicare i 300+ MB. Vale per tutti i tavoli: non dipende dal tavolo.
## Su Android e web non ci sono cartelle accanto all'eseguibile: lì il plugin non fa niente.
@tool
extends EditorExportPlugin

## chiave = cartella del progetto, valore = sottocartella di destinazione accanto all'eseguibile ("" = radice)
const CARTELLE := {
	"res://gioco/cottura": "gioco",
	"res://gioco/pack": "gioco",
	"res://scripts": "",
}

## le cartelle che finiscono vere accanto all'eseguibile (usata dal test)
static func cartelle_esterne() -> Dictionary:
	return CARTELLE.duplicate()

func _get_name() -> String:
	return "TPS cartelle vere"

func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	# solo PC (Linux/Windows): Android e web non possono avere cartelle accanto all'eseguibile
	if not features.has("pc"):
		return
	for cartella in CARTELLE:
		if not DirAccess.dir_exists_absolute(cartella):
			continue
		# add_shared_object con una CARTELLA copia tutta la cartella nella destinazione (come le [dependencies]
		# del .gdextension per bin/plugins)
		add_shared_object(cartella, PackedStringArray(), CARTELLE[cartella])

func _export_file(path: String, _type: String, features: PackedStringArray) -> void:
	# le cartelle copiate accanto all'eseguibile non servono dentro al .pck: si salta il file
	if not features.has("pc"):
		return
	for cartella in CARTELLE:
		if path.begins_with(cartella + "/"):
			skip()
			return
