# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Scelta del nome per la classifica: palette di caratteri (cambia con le palette, START conferma).
class_name ScritturaNome
extends RefCounted

const CANCELLA := "<"
const FINE := ">"

var nome := ""
var punti := 0
var posto := -1
var finita := false
var _i := 0

func _init(punti_ := 0, posto_ := -1) -> void:
	punti = punti_
	posto = posto_

## I caratteri scegliibili ADESSO, in ordine.
func tasti() -> Array:
	var L := ClassificaTavolo.LETTERE
	var elenco: Array = []
	if nome.length() >= ClassificaTavolo.LUNGHEZZA:
		return [FINE, CANCELLA]
	if nome != "":
		for i in L.length():
			elenco.append(L[i])
		elenco.append(CANCELLA)
		elenco.append(FINE)
		return elenco
	# nome vuoto: niente spazio iniziale
	for i in L.length():
		if L[i] != " ":
			elenco.append(L[i])
	elenco.append(FINE)
	return elenco

func scelto() -> String:
	var t := tasti()
	return t[clampi(_i, 0, t.size() - 1)]

## Palette: _i avanti (+1) o indietro (-1), circolare; se finita non fa nulla.
func cambia(verso: int) -> void:
	if finita:
		return
	var t := tasti()
	_i = posmod(_i + verso, t.size())

## START: vero se il nome è finito adesso.
func conferma() -> bool:
	if finita:
		return false
	var c := scelto()
	if c == FINE:
		finita = true
		return true
	if c == CANCELLA:
		nome = nome.substr(0, maxi(nome.length() - 1, 0))
		_i = 0
		return false
	if nome.length() < ClassificaTavolo.LUNGHEZZA:
		nome += c
	_i = 0
	return false

## I caratteri a -n..+n attorno allo scelto, circolari (per il disegno).
func vicini(n: int) -> Array:
	var t := tasti()
	var out: Array = []
	for k in range(-n, n + 1):
		out.append(t[posmod(_i + k, t.size())])
	return out

func nome_finale() -> String:
	var s := ClassificaTavolo.pulisci_nome(nome)
	return "GIOCATORE" if s == ClassificaTavolo.VUOTO else s
