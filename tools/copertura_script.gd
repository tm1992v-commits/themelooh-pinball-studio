# SPDX-License-Identifier: GPL-3.0-or-later
## RAPPORTO DI COPERTURA DELLO SCRIPT DI UN TAVOLO IMPORTATO DA VPX (R13F, 12/12/2026; P2 del piano R13C).
## Legge il tavolo dell'editor (`.tavolo`) e stampa, per OGNI Sub/Function dello script del tavolo originale:
##  - chi la chiama (evento di un pezzo, altra Sub, timer, dato del tavolo che la nomina);
##  - cosa contiene (luci scritte, punti, suoni, timer, pezzi toccati, chiamate al DMD);
##  - lo stato: «giocata» dai nostri mattoncini/regole, «in parte», «non giocata», con il motivo.
## I dati sono quelli salvati all'importazione (`desc["copertura_script"]`, vedi editor/rapporto_script_vpx.gd): questo
## strumento non rilegge lo script e non tocca il tavolo.
## Uso: godot --headless --path . res://tools/copertura_script.tscn -- --tavolo_file=FILE.tavolo [--stato=non_giocata]
##      [--max=N]  (--stato vuoto = tutte; --max = quante righe stampare, 0 = tutte)
## Solo con `--csv` stampa le righe in forma «a virgole» per i fogli di calcolo.
extends Node

func _ready() -> void:
	await get_tree().process_frame
	var file := Parametri.arg("tavolo_file")
	if file == "" or not FileAccess.file_exists(file):
		print("COPERTURA SCRIPT: serve --tavolo_file=FILE.tavolo (il tavolo dell'editor, non il pack)")
		get_tree().quit(2)
		return
	var desc := FileTavolo.leggi(file)
	if desc.is_empty():
		print("COPERTURA SCRIPT: il file del tavolo non si legge: %s" % file)
		get_tree().quit(2)
		return
	var cop = desc.get(RapportoScriptVPX.CHIAVE, {})
	if not cop is Dictionary or (cop.get("sub", {}) as Dictionary).is_empty():
		print("COPERTURA SCRIPT: questo tavolo non ha il rapporto (non è importato da VPX, oppure è stato importato prima di R13F)")
		get_tree().quit(0)
		return
	var stato := Parametri.arg("stato")
	var massimo := int(Parametri.arg("max")) if Parametri.arg("max") != "" else 0
	print("================================================================")
	print("COPERTURA SCRIPT — tavolo «%s» (%s)" % [str(desc.get("titolo", desc.get("nome", "?"))), str(desc.get("importato_da", "?"))])
	print("  " + RapportoScriptVPX.riassunto(desc))
	# la riga dei SUONI DELLE REGOLE (quante Sub hanno voci collegate e quanti file servono)
	var riga_suoni := SuoniRegoleVPX.riassunto(desc)
	if riga_suoni != "":
		print("  " + riga_suoni)
	print("  filtro stato: %s · righe: %s" % [stato if stato != "" else "tutte", "tutte" if massimo == 0 else str(massimo)])
	var righe := RapportoScriptVPX.righe(desc, stato)
	for i in righe.size():
		if massimo > 0 and i >= massimo:
			print("  … altre %d righe (usa --max=0 per vederle tutte)" % (righe.size() - massimo))
			break
		print(righe[i])
	# le voci che restano mute col motivo: i suoni dentro condizioni che il gioco non sa leggere
	var mute: Array = SuoniRegoleVPX.righe_non_lette(desc)
	if stato == "" or stato == "non_giocata":
		print("SUONI MUTI (condizione che il gioco non sa leggere): %d" % mute.size())
		for i in mini(mute.size(), 40):
			print("  " + str(mute[i]))
		if mute.size() > 40:
			print("  … altre %d" % (mute.size() - 40))
	get_tree().quit(0)
