# SPDX-License-Identifier: GPL-3.0-or-later
## Dati del tavolo dentro l'APK Android: l'esportazione li mette in un archivio ZIP (res://gioco/dati_tavolo.zip) e il
## gioco lo scompatta in user:// al primo avvio. Su Android res:// sta dentro l'APK e non è una cartella vera.
extends RefCounted

const ARCHIVIO := "dati_tavolo.zip"
const SEGNO := "versione_dati.txt"
const BLOCCO := 4 * 1024 * 1024

## Raccoglie i nomi relativi (con «/») di una voce: file singolo o cartella intera (ricorsiva).
static func _raccogli(base: String, rel: String, elenco: Array) -> void:
	var tutto := base.path_join(rel)
	if DirAccess.dir_exists_absolute(tutto):
		var da := DirAccess.open(tutto)
		if da == null:
			return
		da.include_hidden = true
		for sub in da.get_directories():
			_raccogli(base, rel + "/" + sub, elenco)
		for f in da.get_files():
			elenco.append(rel + "/" + f)
	elif FileAccess.file_exists(tutto):
		elenco.append(rel)

## Mette in un unico ZIP i file e le cartelle di `voci` (dentro `cartella`). Ritorna quanti file (-1 se non apre).
static func impacchetta(cartella: String, voci: Array, archivio: String) -> int:
	var elenco: Array = []
	for v in voci:
		_raccogli(cartella, str(v), elenco)
	var z := ZIPPacker.new()
	if z.open(archivio) != OK:
		return -1
	var quanti := 0
	for rel in elenco:
		var byte := FileAccess.get_file_as_bytes(cartella.path_join(str(rel)))
		z.start_file(str(rel))
		z.write_file(byte)
		z.close_file()
		quanti += 1
	z.close()
	return quanti

## Cancella ricorsivamente il contenuto di `dir` (solo dentro di esso, anche i file nascosti).
static func _svuota_dentro(dir: String) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	da.include_hidden = true
	for sub in da.get_directories():
		_svuota_dentro(dir.path_join(sub))
		DirAccess.remove_absolute(dir.path_join(sub))
	for f in da.get_files():
		DirAccess.remove_absolute(dir.path_join(f))

## Copia un file a blocchi di 4 MB (ZIPReader non apre gli archivi dentro l'APK).
static func _copia_a_blocchi(da: String, a: String) -> bool:
	var fin := FileAccess.open(da, FileAccess.READ)
	if fin == null:
		return false
	var fout := FileAccess.open(a, FileAccess.WRITE)
	if fout == null:
		fin.close()
		return false
	while fin.get_position() < fin.get_length():
		var pezzo := fin.get_buffer(BLOCCO)
		if pezzo.size() == 0:
			break
		fout.store_buffer(pezzo)
	fin.close()
	fout.close()
	return true

## Scompatta l'archivio in `destinazione`. Ritorna i file scritti, 0 se è già la stessa versione, -1 se manca o non si apre.
static func scompatta(archivio: String, destinazione: String) -> int:
	if not FileAccess.file_exists(archivio):
		return -1
	var impronta := FileAccess.get_md5(archivio)
	var segno := destinazione.path_join(SEGNO)
	if FileAccess.file_exists(segno) and FileAccess.get_file_as_string(segno).strip_edges() == impronta:
		return 0
	var sorgente := archivio
	var temporaneo := ""
	if archivio.begins_with("res://"):
		temporaneo = destinazione + ".zip"
		DirAccess.make_dir_recursive_absolute(destinazione.get_base_dir())
		if not _copia_a_blocchi(archivio, temporaneo):
			return -1
		sorgente = temporaneo
	var zr := ZIPReader.new()
	if zr.open(sorgente) != OK:
		if temporaneo != "":
			DirAccess.remove_absolute(temporaneo)
		return -1
	DirAccess.make_dir_recursive_absolute(destinazione)
	_svuota_dentro(destinazione)
	var quanti := 0
	for f in zr.get_files():
		if f.ends_with("/") or f.contains(".."):
			continue
		var byte := zr.read_file(f)
		var fuori := destinazione.path_join(f)
		DirAccess.make_dir_recursive_absolute(fuori.get_base_dir())
		var fw := FileAccess.open(fuori, FileAccess.WRITE)
		if fw == null or not fw.store_buffer(byte):      # memoria piena: niente segno, al prossimo avvio si riprova
			return -1
		fw.close()
		quanti += 1
	zr.close()
	if temporaneo != "":
		DirAccess.remove_absolute(temporaneo)
	# il segno si scrive PER ULTIMO: se si interrompe, al prossimo avvio la scompattata si rifà da capo
	var fs := FileAccess.open(segno, FileAccess.WRITE)
	if fs != null:
		fs.store_string(impronta)
		fs.close()
	return quanti
