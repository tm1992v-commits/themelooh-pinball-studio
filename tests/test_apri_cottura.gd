# SPDX-License-Identifier: GPL-3.0-or-later
## «Apri cottura» (25/12/2026): un solo comando apre una cottura di VUPIICS, forme e grafica insieme.
## Avvio: godot --headless --path . res://tests/test_apri_cottura.tscn [-- --cottura=CARTELLA]
extends Node
const PREDEFINITA := "../../VPC_VPCommunity/VPC_DATI_tavoli_studio/jp_7pollici"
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
	var cot := ProjectSettings.globalize_path("res://").path_join(PREDEFINITA).simplify_path()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cottura="):
			cot = a.trim_prefix("--cottura=")
	# 1) quale cartella: la cottura, il suo play2d.json, la cartella «tavolo» dentro, o quella che contiene una sola cottura
	var base := ProjectSettings.globalize_path("user://prova_apri_cottura")
	_scrivi(base + "/una/tavolo_2d/play2d.json", "{}")
	_scrivi(base + "/una/tavolo_2d/tavolo/table.json", "{}")
	_scrivi(base + "/due/a_2d/play2d.json", "{}")
	_scrivi(base + "/due/b_2d/play2d.json", "{}")
	_scrivi(base + "/vuota/nota.txt", "niente")
	var P = load("res://addons/themelooh_pinball_studio/editor/progetto_editor.gd")
	var p = P.new()
	if not p.has_method("trova_cottura"):
		_prova("trova_cottura esiste", false)
	else:
		var giusta := base + "/una/tavolo_2d"
		for scelta in ["/una/tavolo_2d", "/una/tavolo_2d/", "/una/tavolo_2d/play2d.json", "/una/tavolo_2d/tavolo", "/una"]:
			_prova("trova la cottura da «%s»" % scelta, str(P.trova_cottura(base + scelta).get("cartella", "")) == giusta, str(P.trova_cottura(base + scelta)))
		var due: Dictionary = P.trova_cottura(base + "/due")
		_prova("due cotture: chiede quale, coi nomi", str(due.get("cartella", "")) == "" and str(due.get("messaggio", "")).contains("a_2d") and str(due.get("messaggio", "")).contains("b_2d"), str(due))
		_prova("nessuna cottura: lo dice", str(P.trova_cottura(base + "/vuota").get("cartella", "")) == "" and str(P.trova_cottura(base + "/vuota").get("messaggio", "")) != "")
	# 2) se non si può aprire, il tavolo aperto resta com'era
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prima"})
	var prima: String = var_to_str(p.desc)
	var passi: int = p._annulla.size()
	var r: Dictionary = p.esegui({"comando": "apri_cottura", "cartella": base + "/una"})
	_prova("cottura rotta: rifiutata con un messaggio", not r.get("ok", false) and str(r.get("messaggio", "")) != "" and not str(r.get("messaggio", "")).contains("sconosciuto"), str(r.get("messaggio", "")))
	_prova("cottura rotta: il tavolo aperto non cambia", var_to_str(p.desc) == prima and p._annulla.size() == passi)
	# 3) una cottura vera in un colpo solo, e un solo «annulla» per tornare indietro
	if not FileAccess.file_exists(cot.path_join("play2d.json")):
		print("SALTATA  cottura vera: non c'è ", cot)
	else:
		r = p.esegui({"comando": "apri_cottura", "cartella": cot})
		_prova("cottura vera: aperta", r.get("ok", false), str(r.get("messaggio", "")).left(300))
		_prova("cottura vera: forme, script e grafica", str(p.desc.get("vpx_cottura", "")) == cot and str(p.desc.get("vpx_pack", "")) != "" and (p.desc.get("palette", []) as Array).size() >= 2)
		p.annulla()
		_prova("un solo annulla torna al tavolo di prima", var_to_str(p.desc) == prima)
		# 4) forme buone ma grafica rifiutata: si torna esattamente al tavolo di prima
		_scrivi(base + "/guasta/play2d.json", "{}")
		DirAccess.open(base + "/guasta").create_link(cot.path_join("tavolo"), base + "/guasta/tavolo")
		p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prima"})
		prima = var_to_str(p.desc)
		passi = p._annulla.size()
		p.cartella = "/un/progetto.pinproj"
		r = p.esegui({"comando": "apri_cottura", "cartella": base + "/guasta"})
		_prova("grafica rifiutata: tavolo, annulla e cartella come prima", not r.get("ok", false) and var_to_str(p.desc) == prima and p._annulla.size() == passi and p.cartella == "/un/progetto.pinproj", str(r.get("messaggio", "")))
		DirAccess.remove_absolute(base + "/guasta/tavolo")
		# 5) il pulsante dell'editor
		var ed = load("res://addons/themelooh_pinball_studio/editor/editor.tscn").instantiate()
		add_child(ed)
		for i in 5:
			await get_tree().process_frame
		var tasti: Array = ed.find_children("*", "Button", true, false).filter(func(b): return str(b.text).contains("Apri cottura"))
		_prova("editor: c'è un pulsante «Apri cottura»", tasti.size() == 1)
		await ed._apri_cottura(cot)
		_prova("editor: il pulsante apre la cottura", str(ed.progetto.desc.get("vpx_cottura", "")) == cot and str(ed._stato.text).begins_with("Cottura aperta"), str(ed._stato.text).left(200))
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--foto_editor="):
				for i in 60:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(a.trim_prefix("--foto_editor="))
	print("RISULTATO: %d ok, %d falliti" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
