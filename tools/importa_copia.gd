# SPDX-License-Identifier: GPL-3.0-or-later
## IMPORTA UNA COPIA DI UN TAVOLO VPX (G6, 03/12/2026): serve alle prove, non all'editor.
## Fa quello che fa l'editor (importazione delle forme, poi della cottura) e salva il tavolo in una cartella di prova,
## così le prove lavorano su una COPIA e il progetto vero non viene toccato. Legge soltanto il pack e la cottura.
## Uso: godot --headless --path . res://tools/importa_copia.tscn -- --pack=DIR --cottura=DIR --out=FILE.tavolo
extends Node

func _ready() -> void:
	var pack := Parametri.arg("pack")
	var cottura := Parametri.arg("cottura")
	var out := Parametri.arg("out")
	if pack == "" or out == "":
		print("IMPORTA COPIA: servono --pack=DIR --out=FILE.tavolo (--cottura=DIR è facoltativa)")
		get_tree().quit(2)
		return
	var q := ProgettoEditor.new()
	var t0 := Time.get_ticks_msec()
	var r := q.esegui({"comando": "importa_vpx", "file": pack, "nome": "copia di prova G6"})
	if not bool(r.get("ok", false)):
		print("IMPORTA COPIA: importazione delle forme non riuscita: %s" % r.get("messaggio", ""))
		get_tree().quit(1)
		return
	# R9: la riga del diario dell'importazione (contiene anche i punti dei pezzi letti dallo script o la riga «ROM»)
	print("IMPORTA COPIA: diario: ", str(r.get("messaggio", "")))
	if cottura != "":
		r = q.esegui({"comando": "importa_cottura", "cartella": cottura})
		print("IMPORTA COPIA: cottura %s — %s" % ["riuscita" if bool(r.get("ok", false)) else "NON riuscita", r.get("messaggio", "")])
	# R9: cosa è stato letto dai PUNTI dei pezzi (routine di punteggio, eventi con punti, non risolti, ROM)
	print("IMPORTA COPIA: ", RegoleScriptVPX.riassunto(q.desc))
	# R10G: la tabella delle modalità (le battaglie) letta dallo script: una riga per battaglia, più avvio e salva-pallina
	var tab := RegoleScriptVPX.tabella_modalita(q.desc)
	if tab != "":
		for riga in tab.split("\n"):
			print("IMPORTA COPIA: ", riga)
	# R8C: cosa è successo ai suoni dei pezzi (agganciati e non), per il rapporto
	print("IMPORTA COPIA: ", SuoniPezzi.riassunto(q.desc))
	var nona := SuoniPezzi.riassunto_non_agganciabili(q.desc)
	if nona != "":
		print("IMPORTA COPIA: ", nona)
	# R8E: le musiche del tavolo (brani in ciclo nello script) con il momento e il peso
	var nota_m := MusichePezzi.riassunto(q.desc)
	if nota_m != "":
		print("IMPORTA COPIA: ", nota_m)
	if not FileTavolo.salva(q.desc, out) == OK:
		print("IMPORTA COPIA: non riesco a salvare %s" % out)
		get_tree().quit(1)
		return
	# R8E: peso delle musiche PRIMA (file del pack) e DOPO la copia/ricodifica, per gruppo
	if nota_m != "":
		var u := MusichePezzi.ultimo
		var gruppi: Dictionary = u.get("gruppi", {})
		var pezzi: Array = []
		for g in gruppi:
			pezzi.append("%s n=%d %.1f→%.1f MB" % [g, int(gruppi[g].get("n", 0)), float(gruppi[g].get("prima", 0.0)), float(gruppi[g].get("dopo", 0.0))])
		print("IMPORTA COPIA: MUSICHE peso %.2f MB prima → %.2f MB dopo (ffmpeg=%s, ricodificati=%d) | %s" % [
			float(u.get("mb_prima", 0.0)), float(u.get("mb_dopo", 0.0)), str(u.get("ffmpeg", false)),
			int(u.get("ricodificati", 0)), "; ".join(pezzi)])
	var conta := {}
	# il motore si può forzare nella copia (il tavolo pilota salvato usa «vpx», l'importazione non lo imposta)
	if Parametri.arg("motore") != "":
		q.desc["motore_fisico"] = Parametri.arg("motore")
		FileTavolo.salva(q.desc, out)
	for k in ["muri", "rampe", "porte"]:
		conta[k] = (q.desc.get(k, []) as Array).size()
	print("IMPORTA COPIA: salvato %s in %d ms (muri %d, rampe %d, porte %d)" % [out, Time.get_ticks_msec() - t0,
		int(conta["muri"]), int(conta["rampe"]), int(conta["porte"])])
	get_tree().quit(0)
