# SPDX-License-Identifier: GPL-3.0-or-later
## TEST DEI PERCORSI SUL DISCO (21/12/2026): nel gioco esportato lo script originale del tavolo deve accendersi anche
## quando cottura e pack sono cartelle VERE accanto all'eseguibile e NON dentro il .pck.
## `PercorsiVPX.percorso_vpx` restituisce il percorso di disco quando il risultato `res://` esiste davvero sul disco
## (`ProjectSettings.globalize_path`), altrimenti lo lascia com'era; `user://` e i percorsi assoluti non si toccano.
## Uso: godot --headless --path . res://tests/test_percorsi_disco.tscn
extends Node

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
	# a) una risorsa res:// che esiste come cartella vera → percorso assoluto di disco
	var a := PercorsiVPX.percorso_vpx({"vpx_pack": "res://addons"}, "vpx_pack")
	_prova("res://addons (cartella vera) diventa un percorso assoluto di disco",
		a.is_absolute_path() and not a.begins_with("res://"), a)
	_prova("il percorso restituito esiste come cartella (DirAccess)", DirAccess.dir_exists_absolute(a), a)
	_prova("è la stessa cartella vista da globalize_path", a == ProjectSettings.globalize_path("res://addons"), a)
	# b) una risorsa res:// che NON esiste sul disco → resta com'era
	var b := PercorsiVPX.percorso_vpx({"vpx_pack": "res://non_esiste_xyz"}, "vpx_pack")
	_prova("res://non_esiste_xyz resta invariato", b == "res://non_esiste_xyz", b)
	# c) valore relativo con cartella_tavolo = "res://" → percorso assoluto esistente
	var prima := PercorsiVPX.cartella_tavolo
	PercorsiVPX.cartella_tavolo = "res://"
	var c := PercorsiVPX.percorso_vpx({"vpx_pack": "addons"}, "vpx_pack")
	_prova("relativo «addons» con cartella_tavolo res:// diventa un percorso assoluto di disco",
		c.is_absolute_path() and not c.begins_with("res://"), c)
	_prova("il percorso relativo risolto esiste come cartella (DirAccess)", DirAccess.dir_exists_absolute(c), c)
	_prova("relativo «addons» = res://addons", c == ProjectSettings.globalize_path("res://addons"), c)
	PercorsiVPX.cartella_tavolo = prima
	_prova("cartella_tavolo rimessa com'era", PercorsiVPX.cartella_tavolo == prima,
		"%s != %s" % [PercorsiVPX.cartella_tavolo, prima])
	# d) user:// non si tocca
	var d := PercorsiVPX.percorso_vpx({"vpx_pack": "user://qualcosa"}, "vpx_pack")
	_prova("user://qualcosa resta invariato", d == "user://qualcosa", d)
	var d2 := PercorsiVPX.percorso_vpx({"vpx_cottura": "quantita"}, "vpx_cottura", "res://non_esiste_xyz")
	_prova("relativo su una cartella che non esiste lascia l'unione com'era",
		d2 == "res://non_esiste_xyz/quantita", d2)
	# e) su_disco pubblica: res://addons → percorso assoluto esistente; user:// non si tocca
	var e := PercorsiVPX.su_disco("res://addons")
	_prova("su_disco(\"res://addons\") è un percorso assoluto", e.begins_with("/"), e)
	_prova("su_disco(\"res://addons\") esiste come cartella sul disco", DirAccess.dir_exists_absolute(e), e)
	var e2 := PercorsiVPX.su_disco("user://x")
	_prova("su_disco(\"user://x\") resta invariato", e2 == "user://x", e2)
	print("==== PERCORSI DISCO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
