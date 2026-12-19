# SPDX-License-Identifier: GPL-3.0-or-later
## E1 (19/12/2026): la FONTE DELL'EDITOR per Play2D (passo E1 del piano PIANO_EDITOR_PLAY2D.md): lo stato di RIPOSO del
## tavolo, quello che si vede nell'editor senza gioco e senza script acceso.
## La classe base Play2DFonte dà già i predefiniti di riposo del C++: luci spente (luce_intensita_viva 0), nessuna
## pallina, nessun flasher, nessun pezzo per stato contro le palline, pezzi dello script mostrati, bumper/bersagli/
## trigger/molla nella posa predefinita. Manca solo quello che il C++ salta quando la fonte non risponde
## (Play2D.cpp:2388-2405: HitFlipper / HitSpinner / HitGate null → il pezzo non si disegna): palette, spinner e
## cancelletti. Qui rispondono con l'angolo con cui sono stati COTTI (il valore del primo fotogramma della loro parte in
## play2d.json: la cottura è fatta a riposo, come dice ImportaCottura), così Play2D li disegna esattamente come sono nel
## fondo cotto. Un pezzo che nella cottura non c'è resta null (non si disegna), come fa il C++ senza il pezzo.
class_name Play2DFonteEditor
extends "res://addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte.gd"

## I tipi che il C++ legge dallo stato vivo di un movimento (Play2D.cpp:2388-2405)
const TIPI_ANGOLO := ["flipper", "spinner", "cancello"]

## "nome\t tipo" (minuscolo) -> angolo di riposo in radianti (il valore del primo fotogramma cotto)
var _angoli := {}


## dati = la cottura (Play2DDati) del tavolo; null = nessun angolo (come la classe base).
func _init(dati = null) -> void:
	if dati == null:
		return
	for p in dati.parti:
		var parte: Dictionary = p
		var tipo := str(parte.get("tipo", ""))
		if not (tipo in TIPI_ANGOLO):
			continue
		var fotogrammi = parte.get("fotogrammi", null)
		if not (fotogrammi is Array) or (fotogrammi as Array).is_empty():
			continue
		var chiave := _chiave(str(parte.get("nome", "")), tipo)
		if _angoli.has(chiave):
			continue
		_angoli[chiave] = float((fotogrammi[0] as Dictionary).get("valore", 0.0))


static func _chiave(nome: String, tipo: String) -> String:
	return nome.to_lower() + "\t" + tipo


func _angolo(nome: String, tipo: String) -> Variant:
	var chiave := _chiave(nome, tipo)
	return _angoli[chiave] if _angoli.has(chiave) else null


## Play2D.cpp:2388-2391 (HitFlipper::m_flipperMover.m_angleCur): angolo di riposo della paletta.
func angolo_paletta(nome: String) -> Variant:
	return _angolo(nome, "flipper")


## Play2D.cpp:2395-2398 (HitSpinner::m_spinnerMover.m_angle): angolo di riposo dello spinner.
func angolo_spinner(nome: String) -> Variant:
	return _angolo(nome, "spinner")


## Play2D.cpp:2402-2405 (HitGate::m_gateMover.m_angle): angolo di riposo del cancelletto.
func angolo_cancello(nome: String) -> Variant:
	return _angolo(nome, "cancello")
