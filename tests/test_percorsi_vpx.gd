# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA E2 (19/12/2026): i percorsi della cottura e del pack viaggiano col tavolo.
## 1) `PercorsiVPX.percorso_vpx`: un percorso RELATIVO si risolve rispetto alla cartella del file .tavolo (argomento
##    oppure cartella corrente del tavolo); un ASSOLUTO resta com'è; l'argomento `--vpx_cottura=` / `--vpx_pack=` ha
##    la priorità, come prima.
## 2) `Esportazione.copia_cottura_e_pack`: copia in `gioco/cottura/` e `gioco/pack/` SOLO i file che il gioco legge
##    davvero (play2d.json, fondo/sopra/palla/atlas*, distanza*, trasparenza, velo, velati, mappe delle pose,
##    editor2d.json, pacchetto.json; script.vbs, table.json, parts/, collections/, images/, sounds/) e riscrive nel
##    tavolo esportato i percorsi RELATIVI; i file inutili (peso.json, manifest.json, meshes/) NON si copiano.
## Uso: godot --headless --path . res://tests/test_percorsi_vpx.tscn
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


func _scrivi(percorso: String, testo: String) -> void:
	DirAccess.make_dir_recursive_absolute(percorso.get_base_dir())
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f != null:
		f.store_string(testo)
		f.close()


func _pulisci(dir: String) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	da.include_hidden = true
	for sub in da.get_directories():
		_pulisci(dir.path_join(sub))
		DirAccess.remove_absolute(dir.path_join(sub))
	for f in da.get_files():
		DirAccess.remove_absolute(dir.path_join(f))


func _ready() -> void:
	await get_tree().process_frame
	var base := ProjectSettings.globalize_path("user://e2_percorsi_prova")
	_pulisci(base)
	DirAccess.make_dir_recursive_absolute(base)
	var cart := base.path_join("tabella")
	DirAccess.make_dir_recursive_absolute(cart)

	# ---------------------------------------------------------------- 1) percorsi relativi / assoluti / argomento
	var desc := {"vpx_cottura": "cottura", "vpx_pack": "pack", "vpx_immagini": "pack/images",
		"vpx_fisica": "cottura/editor2d.json"}
	_prova("relativo: vpx_cottura si risolve rispetto alla cartella del tavolo (argomento)",
		PercorsiVPX.percorso_vpx(desc, "vpx_cottura", cart) == cart.path_join("cottura").simplify_path(),
		PercorsiVPX.percorso_vpx(desc, "vpx_cottura", cart))
	_prova("relativo: vpx_pack si risolve rispetto alla cartella del tavolo (argomento)",
		PercorsiVPX.percorso_vpx(desc, "vpx_pack", cart) == cart.path_join("pack").simplify_path())
	_prova("relativo: vpx_immagini si risolve rispetto alla cartella del tavolo (argomento)",
		PercorsiVPX.percorso_vpx(desc, "vpx_immagini", cart) == cart.path_join("pack/images").simplify_path())
	_prova("relativo: vpx_fisica si risolve rispetto alla cartella del tavolo (argomento)",
		PercorsiVPX.percorso_vpx(desc, "vpx_fisica", cart) == cart.path_join("cottura/editor2d.json").simplify_path())
	# senza argomento si usa la cartella corrente del tavolo (quella che imposta chi apre il .tavolo)
	PercorsiVPX.cartella_tavolo = cart
	_prova("relativo: con cartella_tavolo corrente (nessun argomento) si risolve lo stesso",
		PercorsiVPX.percorso_vpx(desc, "vpx_cottura") == cart.path_join("cottura").simplify_path()
		and PercorsiVPX.percorso_vpx(desc, "vpx_pack") == cart.path_join("pack").simplify_path())
	PercorsiVPX.cartella_tavolo = ""
	var assoluto := "/altra_cartella/del/pc/cottura"
	var d_ass := {"vpx_cottura": assoluto, "vpx_pack": "/un/altro/pack"}
	_prova("assoluto: resta così com'è (non si attacca alla cartella del tavolo)",
		PercorsiVPX.percorso_vpx(d_ass, "vpx_cottura", cart) == assoluto
		and PercorsiVPX.percorso_vpx(d_ass, "vpx_pack") == "/un/altro/pack")
	_prova("risorsa Godot (res://): resta così com'è",
		PercorsiVPX.percorso_vpx({"vpx_cottura": "res://gioco/cottura"}, "vpx_cottura", cart) == "res://gioco/cottura")
	_prova("chiave vuota o assente: stringa vuota",
		PercorsiVPX.percorso_vpx({}, "vpx_cottura", cart) == "" and PercorsiVPX.percorso_vpx({"vpx_pack": ""}, "vpx_pack", cart) == "")
	# argomento da riga di comando: prioritario (come --vpx_pack= di _pack_dello_script)
	Parametri.argomenti["vpx_cottura"] = "/da/argomento/cottura"
	Parametri.argomenti["vpx_pack"] = "/da/argomento/pack"
	_prova("argomento --vpx_cottura= prioritario sulla chiave del tavolo",
		PercorsiVPX.percorso_vpx(desc, "vpx_cottura", cart) == "/da/argomento/cottura")
	_prova("argomento --vpx_pack= prioritario sulla chiave del tavolo",
		PercorsiVPX.percorso_vpx(desc, "vpx_pack", cart) == "/da/argomento/pack")
	_prova("l'argomento non cambia le altre chiavi (vpx_immagini resta relativo)",
		PercorsiVPX.percorso_vpx(desc, "vpx_immagini", cart) == cart.path_join("pack/images").simplify_path())
	Parametri.argomenti.erase("vpx_cottura")
	Parametri.argomenti.erase("vpx_pack")
	# E5 (19/12/2026): le risorse Godot (res://, user://) vanno convertite in percorso di disco, come globalize_path
	var r_res := ScriptTavoloVPX._relativo_a_cwd("res://x/y")
	_prova("E5: _relativo_a_cwd(res://x/y) non inizia più con res:// ed è come passare globalize_path",
		not r_res.begins_with("res://")
		and r_res == ScriptTavoloVPX._relativo_a_cwd(ProjectSettings.globalize_path("res://x/y")), r_res)
	var r_user := ScriptTavoloVPX._relativo_a_cwd("user://a/b")
	_prova("E5: _relativo_a_cwd(user://a/b) non inizia più con user:// ed è come passare globalize_path",
		not r_user.begins_with("user://")
		and r_user == ScriptTavoloVPX._relativo_a_cwd(ProjectSettings.globalize_path("user://a/b")), r_user)

	# ---------------------------------------------------------------- 2) copia nell'esportato (solo file usati)
	var cot := base.path_join("sorgente").path_join("cottura")
	var pack := base.path_join("sorgente").path_join("pack")
	var gioco := base.path_join("esportato").path_join("gioco")
	DirAccess.make_dir_recursive_absolute(gioco)
	# cottura: play2d.json cita i file da copiare (trasparenza, velati, prof); gli altri sono estranei
	var pj := {
		"formato_play2d": 1, "larghezza": 4, "altezza": 8,
		"trasparenza": {"file": "trasparenza.bin", "distanza_opaca": "distanza_opaca.bin",
			"plastica_piu": "plastica_piu.png", "plastica_meno": "plastica_meno.png", "velo": "velo.bin"},
		"velati": [{"immagine": "inserttxt", "file": "velati/inserttxt.png"}],
		"parti": [{"nome": "Palla", "tipo": "palla", "fotogrammi": [{"prof": {"file": "pose_palla.bin", "w": 2, "h": 2}}]}],
	}
	_scrivi(cot.path_join("play2d.json"), JSON.stringify(pj))
	for f in ["fondo.png", "sopra.png", "palla.png", "atlas.png", "atlas_1.png", "distanza.bin", "editor2d.json",
			"pacchetto.json", "trasparenza.bin", "distanza_opaca.bin", "plastica_piu.png", "plastica_meno.png", "velo.bin",
			"velati/inserttxt.png", "pose_palla.bin", "scene.json", "stati.json", "scene/oggetto.png", "stati/notte.png"]:
		_scrivi(cot.path_join(f), "contenuto di " + f)
	# file della cottura che il gioco NON legge: non devono entrare nel gioco
	_scrivi(cot.path_join("peso.json"), "{}")
	_scrivi(cot.path_join("tavolo_senza_veli.png"), "x")
	_scrivi(cot.path_join("velati/non_citato.png"), "x")
	# pack: letti dal gioco
	for f in ["script.vbs", "table.json", "parts/Flipper1.json", "collections/raccolta.json",
			"sounds/colpo.wav", "sounds/colpo.json", "images/flasher.png"]:
		_scrivi(pack.path_join(f), "contenuto di " + f)
	_scrivi(pack.path_join("script.vbs"), "contenuto di script.vbs\nPlaySound \"colpo\"")        # 27/12: nel gioco vanno solo i suoni che lo script nomina
	# pack: NON letti dal gioco
	for f in ["manifest.json", "meshes/uno.bin", "materials/uno.json", "renderprobes/uno.json"]:
		_scrivi(pack.path_join(f), "x")
	var d3 := {"vpx_cottura": cot, "vpx_pack": pack, "vpx_immagini": pack.path_join("images"), "titolo": "Prova E2"}
	var r := Esportazione.copia_cottura_e_pack(d3, "", gioco)
	_prova("esportato: le chiavi del tavolo diventano RELATIVE (cottura, pack, pack/images)",
		str(d3.get("vpx_cottura", "")) == "cottura" and str(d3.get("vpx_pack", "")) == "pack"
		and str(d3.get("vpx_immagini", "")) == "pack/images", str(d3))
	_prova("esportato: nessun percorso assoluto rimasto nelle chiavi (grep della cartella del PC)",
		not str(d3.get("vpx_cottura", "")).contains(base) and not str(d3.get("vpx_pack", "")).contains(base)
		and not str(d3.get("vpx_immagini", "")).contains(base))
	for f in ["play2d.json", "fondo.png", "sopra.png", "palla.png", "atlas.png", "atlas_1.png", "distanza.bin",
			"editor2d.json", "pacchetto.json", "trasparenza.bin", "distanza_opaca.bin", "plastica_piu.png",
			"plastica_meno.png", "velo.bin", "velati/inserttxt.png", "pose_palla.bin",
			"scene.json", "stati.json", "scene/oggetto.png", "stati/notte.png"]:
		_prova("esportato: cottura/%s copiato" % f, FileAccess.file_exists(gioco.path_join("cottura").path_join(f)))
	for f in ["peso.json", "tavolo_senza_veli.png", "velati/non_citato.png"]:
		_prova("esportato: cottura/%s (non letto dal gioco) NON copiato" % f,
			not FileAccess.file_exists(gioco.path_join("cottura").path_join(f)))
	for f in ["script.vbs", "table.json", "parts/Flipper1.json", "collections/raccolta.json",
			"sounds/colpo.wav", "sounds/colpo.json", "images/flasher.png"]:
		_prova("esportato: pack/%s copiato" % f, FileAccess.file_exists(gioco.path_join("pack").path_join(f)))
	for f in ["manifest.json", "meshes/uno.bin", "materials/uno.json", "renderprobes/uno.json"]:
		_prova("esportato: pack/%s (non letto dal gioco) NON copiato" % f,
			not FileAccess.file_exists(gioco.path_join("pack").path_join(f)))
	# i percorsi relativi del tavolo esportato si risolvono rispetto alla cartella del gioco esportato
	_prova("esportato: i percorsi relativi del tavolo si risolvono rispetto alla cartella del gioco",
		PercorsiVPX.percorso_vpx(d3, "vpx_cottura", gioco) == gioco.path_join("cottura").simplify_path()
		and FileAccess.file_exists(PercorsiVPX.percorso_vpx(d3, "vpx_cottura", gioco).path_join("play2d.json"))
		and FileAccess.file_exists(PercorsiVPX.percorso_vpx(d3, "vpx_pack", gioco).path_join("script.vbs")))
	# il tavolo del progetto non cambia: il dizionario di partenza del progetto passa copiato (come in esporta_progetto)
	var d_progetto := {"vpx_cottura": cot, "vpx_pack": pack}
	_prova("progetto: passando una copia, l'originale resta assoluto come prima",
		Esportazione.copia_cottura_e_pack(d_progetto.duplicate(true), "", gioco).get("file", 0) > 0
		and str(d_progetto["vpx_cottura"]) == cot and str(d_progetto["vpx_pack"]) == pack)
	_pulisci(base)
	print("==== PERCORSI VPX: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
