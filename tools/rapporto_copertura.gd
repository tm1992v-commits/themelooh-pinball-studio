# SPDX-License-Identifier: GPL-3.0-or-later
## RAPPORTO DI COPERTURA VPX (Pinball Editor 2D v0.35, 28/11/2026): per qualsiasi tavolo di Visual Pinball X in formato
## aperto (cartella pack o file .vpz) converte il tavolo come fa l'editor e scrive quali valori propri del tavolo l'editor
## non usa ancora, quali tipi o campi non conosce e quali pezzi non converte (editor/copertura_vpx.gd). Uso:
## godot --headless --path . res://tools/rapporto_copertura.tscn -- --pack=CARTELLA_O_FILE.vpz [--salva=FILE.md]
extends Node

func _ready() -> void:
	await get_tree().process_frame
	var pack := Parametri.arg("pack")
	var letto := ImportaVPX.leggi(pack)
	if not letto.get("ok", false):
		print("COPERTURA: ", letto.get("messaggio", "tavolo illeggibile"))
		get_tree().quit(1)
		return
	var nuovo := LayoutBase.descrizione("classica")
	var rap := ImportaVPX.converti(letto, nuovo)
	var r := CoperturaVPX.rapporto(letto, rap.get("nomi", {}))
	print(CoperturaVPX.riassunto(r, 10))
	var f := Parametri.arg("salva")
	if f != "":
		var w := FileAccess.open(f, FileAccess.WRITE)
		w.store_string(CoperturaVPX.testo(r, str(letto.get("nome", pack.get_file()))))
		w.close()
		print("COPERTURA: scritto ", f)
	get_tree().quit(0 if r.get("ok", false) and r["tipi_sconosciuti"].is_empty() and r["campi_sconosciuti"].is_empty() else 2)
