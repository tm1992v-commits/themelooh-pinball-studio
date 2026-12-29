# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI D27 (CP17, 28/12/2026): fondo della pallina persa nel gioco VPX (tavolo_vpx.gd).
## Col pavimento infinito (piano_implicito == true) la pallina persa è sotto z = -40; con un piano proprio del
## tavolo (piano_implicito == false) lì sotto c'è il sottopassaggio, quindi il fondo è z = -1000.
## Avvio: godot --headless --path . res://tests/test_fondo_vpx.tscn
extends Node

const TAV := "res://addons/themelooh_pinball_studio/motore/tavolo_vpx.gd"
const CHIAMATA := "quota_persa(bool(fisica.piano_implicito))"
const VECCHIA := "vb.pos.z < -40.0"

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _ready() -> void:
	var S = load(TAV)
	_prova("tavolo_vpx.gd caricato", S != null)
	if S != null:
		var a: float = S.quota_persa(true)
		var b: float = S.quota_persa(false)
		_prova("quota_persa(true) == -40.0", a == -40.0, str(a))
		_prova("quota_persa(false) == -1000.0", b == -1000.0, str(b))
	var f := FileAccess.open(TAV, FileAccess.READ)
	_prova("testo di tavolo_vpx.gd leggibile", f != null)
	if f != null:
		var testo := f.get_as_text()
		f.close()
		var n := testo.count(CHIAMATA)
		_prova("la chiamata %s c'e' una volta sola" % CHIAMATA, n == 1, "trovate %d" % n)
		_prova("non c'e' piu' %s" % VECCHIA, not testo.contains(VECCHIA))
	print("==== FONDO VPX: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
