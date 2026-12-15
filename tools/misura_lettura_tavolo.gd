# SPDX-License-Identifier: GPL-3.0-or-later
## MISURA DELLA LETTURA DEL TAVOLO (R14A, MEM-003, 07/12/2026): quanto pesa all'avvio leggere il tavolo, in ciascuno dei
## due formati (testo del progetto, binario del gioco esportato). Serve ai numeri del rapporto, come le misure del 02/12.
## R14B (MEM-004): la riga TAVOLO dice anche quanti byte di dati e quanto testo base64 porta il tavolo (immagini, font,
## dati del motore): col binario V2 il base64 deve essere 0.
## In un processo legge UN file UNA volta: il picco di memoria si può leggere solo così (il «massimo dall'avvio» non
## scende più). Per le ripetizioni si lancia più volte.
## Uso: godot --headless --path . res://tools/misura_lettura_tavolo.tscn -- --file=/tmp/r14b/ombra/tavolo.tavolo
## Stampa:  LETTURA file=… formato=testo|binario peso=… MB ms=…
##          MEMORIA prima=… dopo_lettura=… delta=… picco_lettura=… (MB, memoria statica di Godot)
##          MEMORIA dopo_immagini=… delta=… picco_da_avvio=…
##          TAVOLO chiavi=… muri=… rampe=… immagini=… byte=… MB base64=… MB motore=byte|base64
extends Node

func _mb() -> float:
	return Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0

func _picco() -> float:
	return Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0

## R14B: somma i byte dei dati binari e i caratteri del testo base64 nei campi del tavolo che possono stare in tutte e due
## le forme (immagini, font, dati del motore). Un carattere di base64 costa 4 byte in memoria, un byte costa 1.
func _conta(desc: Dictionary) -> Dictionary:
	var out := {"byte": 0, "b64": 0}
	for chiave in FileTavolo.CAMPI_BINARI + [FileTavolo.MOTORE]:
		if chiave == FileTavolo.MOTORE:
			var mot = desc.get(chiave)
			if mot is Dictionary:
				_somma(out, mot.get("dati"))
				for bl in (mot.get("urti", []) if mot.get("urti") is Array else []):
					if bl is Dictionary:
						_somma(out, bl.get("dati"))
		elif desc.get(chiave) is Dictionary:
			for nome in desc[chiave]:
				_somma(out, desc[chiave][nome])
	return out

func _somma(out: Dictionary, v) -> void:
	if v is PackedByteArray:
		out["byte"] = int(out["byte"]) + (v as PackedByteArray).size()
	elif v is String:
		out["b64"] = int(out["b64"]) + (v as String).length()

func _ready() -> void:
	await get_tree().process_frame          # un fotogramma: l'avvio di Godot è finito, si parte puliti
	var file := Parametri.arg("file")
	if file == "" or not FileAccess.file_exists(file):
		print("LETTURA file mancante: --file=FILE.tavolo")
		get_tree().quit(2)
		return
	var prima := _mb()
	var picco_prima := _picco()
	var t0 := Time.get_ticks_usec()
	var desc := FileTavolo.leggi(file)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var dopo := _mb()
	var picco_lettura := _picco()
	var peso := float(FileAccess.open(file, FileAccess.READ).get_length()) / 1048576.0
	print("LETTURA file=%s formato=%s peso=%.1f MB ms=%.0f" % [file, "binario" if FileTavolo.e_binario(file) else "testo", peso, ms])
	print("MEMORIA prima=%.0f dopo_lettura=%.0f delta=%.0f picco_lettura=%.0f (picco prima della lettura %.0f)" % [prima, dopo, dopo - prima, picco_lettura - prima, picco_prima])
	if desc.is_empty():
		print("LETTURA tavolo ILLEGGIBILE")
		get_tree().quit(1)
		return
	var img: Dictionary = desc.get("immagini", {}) if desc.get("immagini") is Dictionary else {}
	# R14B: quanti byte di dati e quanto testo base64 porta il tavolo nei campi che possono viaggiare in tutte e due le
	# forme (immagini, font, dati del motore): è il numero che dice se il formato nuovo ha tolto il base64.
	var c := _conta(desc)
	print("TAVOLO chiavi=%d muri=%d rampe=%d immagini=%d byte=%.1f MB base64=%.1f MB motore=%s" % [desc.size(),
		(desc.get("muri", []) as Array).size(), (desc.get("rampe", []) as Array).size(), img.size(),
		float(c["byte"]) / 1048576.0, float(c["b64"]) / 1048576.0, "byte" if int(c["b64"]) == 0 else "base64"])
	# --converti_binario=FILE: scrive lo STESSO tavolo in binario (serve alle due misure sullo stesso tavolo). Si fa alla
	# fine, così non sporca la misura della lettura.
	var out := Parametri.arg("converti_binario")
	if out != "":
		var e := FileTavolo.salva_binario(desc, out, false)
		print("BINARIO %s esito=%d peso=%.2f MB" % [out, e, float(FileAccess.open(out, FileAccess.READ).get_length() if FileAccess.file_exists(out) else 0) / 1048576.0])
		get_tree().quit(0 if e == OK else 1)
		return
	# --converti_vecchio=FILE: lo STESSO tavolo nel formato binario della VERSIONE 1 (immagini in testo base64, com'erano
	# nei giochi esportati da R14A). Serve solo a misurare il guadagno del formato nuovo sullo stesso tavolo.
	var vecchio := Parametri.arg("converti_vecchio")
	if vecchio != "":
		var f := FileAccess.open(vecchio, FileAccess.WRITE)
		f.store_buffer("PE2DTAV1".to_ascii_buffer())
		f.store_8(1)
		f.store_var({"formato": FileTavolo.VERSIONE_FORMATO, "tavolo": desc})
		f.close()
		print("BINARIO_V1 %s peso=%.2f MB" % [vecchio, float(FileAccess.open(vecchio, FileAccess.READ).get_length()) / 1048576.0])
		get_tree().quit(0)
		return
	# quello che fa il gioco subito dopo aver letto il tavolo (memoria/grafica/pittore_pezzi.gd)
	PittorePezzi.compatta_immagini(desc)
	var dopo_img := _mb()
	print("MEMORIA dopo_immagini=%.0f delta=%.0f picco_da_avvio=%.0f" % [dopo_img, dopo_img - dopo, _picco()])
	get_tree().quit(0)
