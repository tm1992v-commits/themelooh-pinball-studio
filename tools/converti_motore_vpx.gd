# SPDX-License-Identifier: GPL-3.0-or-later
## Porta i dati del motore VPX di un tavolo al formato 2 (forme d'urto a blocchi, MEM-002, 02/12/2026): all'avvio il gioco le
## legge un blocco alla volta e non ha più il picco di memoria di +170 MB. I tavoli nuovi nascono già così (importa_cottura);
## questo strumento serve per i tavoli salvati prima. Non cambia altro nel tavolo. Prima di scrivere controlla che i dati
## riletti siano UGUALI a quelli di prima; copia il tavolo vecchio in «<file>.formato1».
## Uso: godot --headless --path . res://tools/converti_motore_vpx.tscn -- --tavolo_file=F
extends Node

func _ready() -> void:
	await get_tree().process_frame
	var percorso := Parametri.arg("tavolo_file")
	var dati_file = str_to_var(FileAccess.get_file_as_string(percorso))
	if not dati_file is Dictionary or not dati_file.has("tavolo"):
		print("CONVERTI ERRORE: file del tavolo non leggibile")
		get_tree().quit(1)
		return
	var desc: Dictionary = dati_file["tavolo"]
	var m = desc.get("vpx_motore")
	if not m is Dictionary:
		print("CONVERTI: il tavolo non ha dati del motore VPX dentro (niente da fare)")
		get_tree().quit()
		return
	if int(m.get("formato", 0)) == 2:
		print("CONVERTI: già al formato 2 (niente da fare)")
		get_tree().quit()
		return
	var prima := CaricaVPX.spacchetta(m)
	var nuovo := CaricaVPX.impacchetta(prima)
	var dopo := CaricaVPX.spacchetta(nuovo)
	if prima.is_empty() or prima != dopo:
		print("CONVERTI ERRORE: i dati riletti non sono uguali a quelli di prima: non scrivo niente")
		get_tree().quit(1)
		return
	DirAccess.copy_absolute(percorso, percorso + ".formato1")
	desc["vpx_motore"] = nuovo
	var tmp := percorso + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(var_to_str(dati_file))
	f.close()
	if FileTavolo.leggi(tmp).is_empty():
		print("CONVERTI ERRORE: il file nuovo non si rilegge, non lo sostituisco")
		DirAccess.remove_absolute(tmp)
		get_tree().quit(1)
		return
	DirAccess.rename_absolute(tmp, percorso)
	print("CONVERTI: fatto. %d forme d'urto in %d blocchi; il tavolo di prima è in %s.formato1" % [(prima.get("urti_tutti", []) as Array).size(), (nuovo["urti"] as Array).size(), percorso])
	get_tree().quit()
