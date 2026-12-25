# SPDX-License-Identifier: GPL-3.0-or-later
## Lettura di editor2d.json con cache leggera (W1, 25/12/2026): il file si interpreta una volta sola all'avvio.
## «intera» restituisce tutto il Dictionary (urti_tutti compreso) e tiene in memoria solo le chiavi leggere;
## «leggera» restituisce le sole chiavi leggere (copia profonda) e interpreta il file solo se la firma è cambiata.
extends RefCounted

const PESANTI := ["urti_tutti", "urti"]
static var _leggeri := {}          # percorso semplificato -> {"firma": String, "dati": Dictionary}
static var letture := 0            # quante volte il file è stato interpretato davvero

## Firma del file: data di modifica e grandezza ("%d/%d"); stringa vuota se il file manca.
static func _firma(percorso: String) -> String:
	if not FileAccess.file_exists(percorso):
		return ""
	var fa := FileAccess.open(percorso, FileAccess.READ)
	if fa == null:
		return ""
	var n := fa.get_length()
	fa.close()
	return "%d/%d" % [FileAccess.get_modified_time(percorso), n]

## Interpreta il file intero: restituisce il Dictionary completo (o null se non è un Dictionary) e mette in cache
## una copia profonda di tutte le chiavi tranne PESANTI.
static func intera(percorso: String):
	# lettura veloce di Godot; il controllo carattere per carattere di _leggi_testo (secondi, su 50-100 MB) solo se il file non è UTF-8
	var testo := FileAccess.get_file_as_string(percorso)
	if testo == "" or testo.contains(String.chr(0xFFFD)):
		testo = load("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")._leggi_testo(percorso)
	var js = JSON.parse_string(testo)
	letture += 1
	if not (js is Dictionary):
		return null
	var d: Dictionary = js
	var copia := {}
	for k in d:
		if PESANTI.has(k):
			continue
		var v = d[k]
		if v is Array or v is Dictionary:
			v = v.duplicate(true)
		copia[k] = v
	_leggeri[percorso.simplify_path()] = {"firma": _firma(percorso), "dati": copia}
	return d

## Restituisce le sole chiavi leggere (copia profonda) usando la cache se la firma del file non è cambiata.
static func leggera(percorso: String):
	var chiave := percorso.simplify_path()
	if _leggeri.has(chiave) and (_leggeri[chiave] as Dictionary).get("firma", "") == _firma(percorso):
		return (_leggeri[chiave]["dati"] as Dictionary).duplicate(true)
	var d = intera(percorso)
	if d == null:
		return null
	return (_leggeri[chiave]["dati"] as Dictionary).duplicate(true)
