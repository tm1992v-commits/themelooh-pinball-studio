# SPDX-License-Identifier: GPL-3.0-or-later
## CONFRONTO DELL'ALBERO DEGLI URTI DEL MOTORE C++ CON QUELLO DI VUPIICS (17/12/2026).
## VPX prova gli urti di una pallina foglia per foglia del suo albero (HitQuadtree): l'ordine delle prove e dei contatti,
## quindi i numeri, dipende dall'albero, che dipende dall'ordine in cui riceve le forme e dai bordi del tavolo.
## Questo strumento costruisce il mondo C++ dalla cottura (--cottura, editor2d.json) e confronta l'albero costruito
## (MotoreVPX.albero: tipo e riquadro di ogni forma, nell'ordine dell'albero) con --albero=FILE: un editor2d.json scritto
## da VUPIICS PRIMA del 17/12, il cui «urti_tutti» è proprio l'albero costruito da VPX (GetHitObjects dopo la costruzione).
## Dice dove si separano i due elenchi. Nessun nome di tavolo qui dentro. Legge soltanto.
## Uso: godot --headless --path . res://tools/confronta_albero_vupiics.tscn -- --cottura=CARTELLA --albero=FILE
extends Node

const TIPI := ["nulla", "punto3d", "linea", "fionda", "punto", "cerchio", "paletta", "molla", "spinner", "palla",
	"poligono", "triangolo", "piano", "filo", "cancello", "testo", "rullo", "sequenza_luci", "primitiva", "bersaglio", "sensore", "kicker"]
const EPS := 1e-3

func _arg(nome: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + nome + "="):
			return a.substr(nome.length() + 3)
	return ""

func _ready() -> void:
	await get_tree().process_frame
	var r := CaricaVPX.da_file(_arg("cottura").path_join("editor2d.json"))
	var f: FisicaVPX = r["fisica"]
	if f == null or f.mondo == null:
		print("ALBERO: mondo C++ non creato (%s)" % ("cottura" if f == null else f.perche_gdscript))
		get_tree().quit(2)
		return
	var rif = JSON.parse_string(FileAccess.get_file_as_string(_arg("albero")))
	if not rif is Dictionary:
		print("ALBERO: --albero non leggibile")
		get_tree().quit(2)
		return
	var a: PackedFloat32Array = f.mondo.albero()
	var noi := a.size() / 7
	var loro: Array = rif["urti_tutti"]
	print("ALBERO: ordine della cottura «%s» | forme: nostre %d, VPX %d" % [str(f.ordine_costruzione), noi, loro.size()])
	var uguali := 0
	var primo := -1
	for i in mini(noi, loro.size()):
		var u: Dictionary = loro[i]
		var ok: bool = str(TIPI[int(a[i * 7])]) == str(u["tipo"])
		var bx: Array = u["box"]
		for k in 6:
			if absf(a[i * 7 + 1 + k] - float(bx[k])) > EPS:
				ok = false
		if ok:
			uguali += 1
		elif primo < 0:
			primo = i
	print("ALBERO: posizioni uguali %d su %d" % [uguali, maxi(noi, loro.size())])
	if primo >= 0:
		print("ALBERO: prima differenza alla posizione %d" % primo)
		for i in range(maxi(0, primo - 2), mini(mini(noi, loro.size()), primo + 4)):
			print("  %d noi %s %s | VPX %s %s %s" % [i, TIPI[int(a[i * 7])], str(Array(a.slice(i * 7 + 1, i * 7 + 7))),
				loro[i]["tipo"], loro[i]["parte"], str(loro[i]["box"])])
	get_tree().quit(0 if primo < 0 and noi == loro.size() else 1)
