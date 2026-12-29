# SPDX-License-Identifier: GPL-3.0-or-later
## Base degli script dei tavoli in GDScript: lo script del tavolo la eredita senza scriverlo.
extends RefCounted

var _motore_gd: WeakRef = null
var PlungerKey := 0
var LeftFlipperKey := 0
var RightFlipperKey := 0
var StartGameKey := 0
var AddCreditKey := 0
var LeftTiltKey := 0
var RightTiltKey := 0
var CenterTiltKey := 0
var LeftMagnaSave := 0
var RightMagnaSave := 0


## Il motore (WeakRef: lo script non deve tenerlo in vita).
func _m():
	return _motore_gd.get_ref() if _motore_gd != null else null


## Il modulo vpx (magnete, piatto, impulso, prigioniera) dello script.
var vpx:
	get:
		var m = _m()
		return m._dammi_classi() if m != null else null


## Il pezzo (o raccolta) col nome dato, anche se non è stato dichiarato come variabile.
func pezzo(nome: String):
	var m = _m()
	return m._pezzo_per_nome(str(nome)) if m != null else null


## Chiama un metodo dell'oggetto globale del tavolo (parte 0, modo 2).
func globale(membro: String, args := []):
	var m = _m()
	return m._globale(str(membro), args) if m != null else null


## A fine partita: manda il punteggio alla classifica di TPS, che chiede il nome da sola.
func classifica(punti) -> void:
	globale("TpsClassifica", [int(punti)])


func suona(nome: String, ripeti := 0, volume := 1.0):
	return globale("PlaySound", [nome, ripeti, volume])


func ferma_suono(nome: String):
	return globale("StopSound", [nome])


## Le palline in gioco adesso: TpsBallsCount + TpsBallAt(i) sull'oggetto globale.
func palline() -> Array:
	var n: int = int(globale("TpsBallsCount", []))
	var out: Array = []
	for i in n:
		out.append(globale("TpsBallAt", [i]))
	return out


## Tempo del gioco in ms (GameTime dell'oggetto globale, modo 0).
func tempo() -> int:
	var m = _m()
	var v = m._leggi_globale("GameTime") if m != null else null
	return int(v) if v != null else 0


## Numero casuale fra a e b compresi, col generatore del motore.
func caso(a: int, b: int) -> int:
	var m = _m()
	return m._caso(a, b) if m != null else int(a)


## Scrive una riga nell'uscita dello script (rapporto()["uscita"]).
func scrivi(testo) -> void:
	var m = _m()
	if m != null:
		m._scrivi(str(testo))
