# SPDX-License-Identifier: GPL-3.0-or-later
## Rumori meccanici di TPS (27/12/2026): con «suoni_meccanici: tps» nel tavolo i suoni del pack che lo script nomina
## si sostituiscono con questi, e l'esportazione copia solo i suoni nominati dallo script.
## La tabella (audio/meccanici/nomi.json) si legge una volta sola.
@tool
extends RefCounted

const CARTELLA := "res://addons/themelooh_pinball_studio/audio/meccanici/"
const PERCORSO_NOMI := CARTELLA + "nomi.json"

static var _tabella: Array = []      # [[RegEx, gruppo], ...] nell'ordine del file (vince la prima)
static var _quanti: Dictionary = {}  # gruppo -> quante varianti
static var _letta := false

static func _leggi() -> void:
	if _letta:
		return
	_letta = true
	_tabella = []
	_quanti = {}
	if not FileAccess.file_exists(PERCORSO_NOMI):
		return
	var x = JSON.parse_string(FileAccess.get_file_as_string(PERCORSO_NOMI))
	if not (x is Dictionary):
		return
	var j: Dictionary = x
	var q = j.get("quanti", {})
	if q is Dictionary:
		_quanti = q
	var nomi = j.get("nomi", [])
	if not (nomi is Array):
		return
	for v in nomi:
		if not (v is Array) or (v as Array).size() < 2:
			continue
		var re := RegEx.new()
		if re.compile("^(?:" + str(v[0]) + ")$") != OK:
			continue
		_tabella.append([re, str(v[1])])

## Ultimo numero intero (intero >= 0) nel nome, 0 se non ce n'e'.
static func _ultimo_numero(n: String) -> int:
	var fine := -1
	var inizio := -1
	for i in range(n.length() - 1, -1, -1):
		var c := n[i]
		if c >= "0" and c <= "9":
			if fine < 0:
				fine = i
			inizio = i
		elif fine >= 0:
			break
	if fine < 0:
		return 0
	return int(n.substr(inizio, fine - inizio + 1))

## Percorso del rumore meccanico di TPS per questo nome di suono del pack; "" se non e' un rumore meccanico.
static func per_nome(nome: String) -> String:
	_leggi()
	var n := nome.to_lower()
	if n == "":
		return ""
	for v in _tabella:
		if (v[0] as RegEx).search(n) == null:
			continue
		var gruppo: String = v[1]
		var q := int(_quanti.get(gruppo, 0))
		if q <= 0:
			return ""
		return CARTELLA + gruppo + "_" + str(_ultimo_numero(n) % q) + ".wav"
	return ""

## Insieme (chiave = nome minuscolo, valore true) dei nomi che lo script nomina: uguali a una stringa dello script
## oppure che cominciano con una stringa lunga almeno 3 caratteri. Prima si tolgono i commenti VBS.
static func nominati(testo: String, nomi: Array) -> Dictionary:
	var stringhe := {}
	for riga in testo.split("\n"):
		var r := str(riga)
		var dentro := false
		var taglio := -1
		for i in r.length():
			var c := r[i]
			if c == "\"":
				dentro = not dentro
			elif c == "'" and not dentro:
				taglio = i
				break
		var parte := r if taglio < 0 else r.substr(0, taglio)
		var j := 0
		while j < parte.length():
			if parte[j] != "\"":
				j += 1
				continue
			var k := parte.find("\"", j + 1)
			if k < 0:
				break
			stringhe[parte.substr(j + 1, k - j - 1).to_lower()] = true
			j = k + 1
	var out := {}
	for nome in nomi:
		var nl := str(nome).to_lower()
		if nl == "" or out.has(nl):
			continue
		if stringhe.has(nl):
			out[nl] = true
			continue
		for l in range(3, nl.length()):
			if stringhe.has(nl.substr(0, l)):
				out[nl] = true
				break
	return out
