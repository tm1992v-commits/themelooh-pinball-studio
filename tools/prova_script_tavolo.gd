# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA DELLO SCRIPT VERO DI UN TAVOLO VPX (S2b2, 16/12/2026).
## Dato un pack (cartella con script.vbs, table.json, parts/, collections/) carica il tavolo come VUPIICS
## (ScriptTavoloVPX), esegue script.vbs, chiama <Tavolo>_Init e stampa l'esito, i primi 10 errori e le 40 voci di
## «uso» più frequenti (quali membri lo script usa davvero: serve a S2c). Scrive il rapporto completo in
## user://prova_script_tavolo.json.
## Uso: godot --headless --path . res://tools/prova_script_tavolo.tscn -- --pack=DIR --script_vpx=CARTELLA[,ALTRA] [--cottura=DIR] [--severo] [--senza_plugin]
##   --pack           cartella del pack (script.vbs + table.json + parts/ + collections/)
##   --script_vpx     cartella (o cartelle separate da virgola) da cui leggere i file chiesti da GetTextFile
##   --cottura        cartella della cottura di VUPIICS (con editor2d.json): valori delle proprietà dei pezzi
##   --severo         i membri non gestiti falliscono (errore con la riga) invece di rispondere vuoto
##   --senza_plugin   plugin spenti come in VUPIICS di base: NESSUNA riscrittura CreateObject → CreatePluginObject
extends Node

const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")

func _ready() -> void:
	var pack := Parametri.arg("pack")
	var sx := Parametri.arg("script_vpx")
	var cottura := Parametri.arg("cottura")
	var severo: bool = Parametri.argomenti.has("severo")
	var senza_plugin: bool = Parametri.argomenti.has("senza_plugin")
	if pack == "" or not FileAccess.file_exists(pack.path_join("script.vbs")):
		print("PROVA SCRIPT TAVOLO: serve --pack=DIR con dentro script.vbs")
		get_tree().quit(2)
		return
	var cartelle: Array = []
	for c in sx.split(",", false):
		if c.strip_edges() != "":
			cartelle.append(c.strip_edges())
	if not ClassDB.class_exists("MotoreVPX"):
		print("PROVA SCRIPT TAVOLO: classe nativa MotoreVPX non caricata")
		get_tree().quit(2)
		return
	var motore = ClassDB.instantiate("MotoreVPX")
	if not motore.script_carica(""):
		print("PROVA SCRIPT TAVOLO: libreria VBScript non caricata")
		get_tree().quit(2)
		return

	var st := ScriptTavoloVPX.new()
	st.severo = severo
	st.plugin_attivi = not senza_plugin
	print("=== PROVA SCRIPT TAVOLO ===")
	print("pack: %s" % pack)
	print("script_vpx: %s" % (", ".join(cartelle) if not cartelle.is_empty() else "(nessuna)"))
	print("cottura: %s" % (cottura if cottura != "" else "(nessuna)"))
	print("modalita: %s" % ("SEVERA" if severo else "permissiva"))
	print("plugin: %s" % ("spenti (--senza_plugin)" if senza_plugin else "attivi"))
	if not st.carica(motore, pack, cartelle, cottura):
		var r0: Dictionary = st.rapporto()
		print("CARICAMENTO: ERRORE")
		for e in r0["errori"]:
			print("  ERRORE  ", e)
		_scrivi(r0)
		get_tree().quit(1)
		return
	var avvio: bool = st.avvia()
	var r: Dictionary = st.rapporto()
	print("avvio: %s" % ("OK" if avvio else "ERRORE"))
	print("esito: %s" % ("OK" if bool(r["ok"]) else "ERRORE"))
	print("pezzi: %d — raccolte: %d — file letti: %d — righe di uscita: %d — errori: %d — errori_script: %d — init_chiamate: %d" % [
		int(r["pezzi"]), int(r["raccolte"]), (r["file_letti"] as Array).size(),
		(r["uscita"] as Array).size(), (r["errori"] as Array).size(),
		int(r.get("errori_script", 0)), int(r.get("init_chiamate", 0))])
	var errori: Array = r["errori"]
	if not errori.is_empty():
		print("errori (primi 10 di %d):" % errori.size())
		for i in mini(10, errori.size()):
			print("  %s" % str(errori[i]))
	print("uso: %d voci distinte — le 40 piu frequenti:" % (r["uso"] as Dictionary).size())
	for voce in _top(r["uso"], 40):
		print("  %6d  %s" % [int(voce[1]), str(voce[0])])
	var percorso := "user://prova_script_tavolo.json"
	_scrivi(r)
	print("rapporto completo: %s" % ProjectSettings.globalize_path(percorso))
	print("PROVA SCRIPT TAVOLO: %s" % ("RIUSCITA" if bool(r["ok"]) else "FALLITA"))
	get_tree().quit(0 if bool(r["ok"]) else 1)


func _scrivi(r: Dictionary) -> void:
	var f := FileAccess.open("user://prova_script_tavolo.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(r, "  "))
		f.close()


## Voci di un dizionario {chiave: conteggio} ordinate per conteggio decrescente (a parità, per nome).
func _top(d: Dictionary, quanti: int) -> Array:
	var voci: Array = []
	for k in d:
		voci.append([str(k), int(d[k])])
	voci.sort_custom(func(a, b):
		if int(a[1]) != int(b[1]):
			return int(a[1]) > int(b[1])
		return str(a[0]) < str(b[0]))
	return voci.slice(0, quanti)
