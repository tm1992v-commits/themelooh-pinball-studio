# SPDX-License-Identifier: GPL-3.0-or-later
## TARATURA DEL MAGNETE (Pinball Editor 2D v0.35, 28/11/2026). Rifà nel NOSTRO motore i tiri giocati da VPX sul tavolo
## di prova dei magneti (VPC_VPCommunity/misura_magnete.py) e cerca le due costanti del nostro magnete («magnete_k»,
## «magnete_smorza» in config/gioco.cfg) che danno le traiettorie più vicine a VPX. Costanti UGUALI per tutti i tavoli:
## si tarano una volta sul tavolo di prova, mai tavolo per tavolo. Solo numeri: il codice dei magneti di VPX (core.vbs)
## non è GPL e non è usato. Uso:
## godot --headless --path . res://tools/misura_magnete.tscn -- --misura=.../prova_magneti/misura_magneti.json [--salva]
extends Node

var _banco := preload("res://tools/misura_affiancata.gd").new()

func _ready() -> void:
	await get_tree().process_frame
	add_child(_banco)
	var m = JSON.parse_string(FileAccess.get_file_as_string(Parametri.arg("misura")))
	if not m is Dictionary:
		print("MAGNETE: misura illeggibile")
		get_tree().quit(1)
		return
	var d := _tavolo_prova(m)
	# 1) gravità del tavolo di prova (tiro libero): si sceglie quella che rifà meglio la caduta di VPX
	var meglio_g := [INF, 700.0]
	for g in [560.0, 600.0, 640.0, 680.0, 720.0, 760.0]:
		d["fisica"]["gravita"] = g
		var e := _errore(await _banco.esegui(d, m, "libero"))
		if e < meglio_g[0]:
			meglio_g = [e, g]
	d["fisica"]["gravita"] = meglio_g[1]
	print("MAGNETE gravità del tavolo di prova %.0f mm/s² (scarto medio %.1f mm)" % [meglio_g[1], meglio_g[0]])
	# 2) costanti del magnete
	var meglio := [INF, 0.0, 0.0]
	for k in [150.0, 300.0, 600.0, 1000.0, 1600.0, 2500.0]:
		for sm in [0.0, 1.0, 2.5, 5.0, 10.0]:
			d["fisica"]["magnete_k"] = k
			d["fisica"]["magnete_smorza"] = sm
			var e := _errore(await _banco.esegui(d, m, "magnete:"))
			print("MAGNETE prova k=%.0f smorza=%.1f → scarto medio %.1f mm" % [k, sm, e])
			if e < meglio[0]:
				meglio = [e, k, sm]
	print("MAGNETE MIGLIORE k=%.0f smorza=%.1f (scarto medio %.1f mm)" % [meglio[1], meglio[2], meglio[0]])
	d["fisica"]["magnete_k"] = 0.0
	print("MAGNETE senza magnete lo scarto sarebbe %.1f mm" % _errore(await _banco.esegui(d, m, "magnete:")))
	if Parametri.argomenti.has("salva"):
		var cfg := ConfigFile.new()
		var f := "res://addons/themelooh_pinball_studio/config/gioco.cfg"
		cfg.load(f)
		for sez in cfg.get_sections():
			if cfg.has_section_key(sez, "gravita"):
				cfg.set_value(sez, "magnete_k", meglio[1])
				cfg.set_value(sez, "magnete_smorza", meglio[2])
				cfg.save(f)
				print("MAGNETE salvato in config/gioco.cfg")
				break
	get_tree().quit()

## Scarto medio (mm) tra le posizioni di VPX e le nostre nei punti misurati
func _errore(righe: Array) -> float:
	var tot := 0.0
	var n := 0
	for r in righe:
		var a: Array = r["vpx"].get("punti", [])
		var b: Array = r["nostro"].get("punti", [])
		for i in mini(a.size(), b.size()):
			tot += Vector2(a[i][0], a[i][1]).distance_to(Vector2(b[i][0], b[i][1]))
			n += 1
	return tot / maxf(n, 1)

## Tavolo di prova come quello di VPX: vuoto, misure del tavolo VPX, i magneti sempre accesi
func _tavolo_prova(m: Dictionary) -> Dictionary:
	var d := LayoutBase.descrizione("classica")
	var dim := Vector2(952.0, 2162.0) * MisuraFisicaVPX.MM
	for k in d:
		if d[k] is Array and k != "palette":
			d[k] = []
	d["cancello"] = [Vector2(-60, -60), Vector2(-59, -60)]   # nessun cancelletto di lancio (fuori dal tavolo)
	d["dimensioni"] = dim
	d["muri"] = [{"id": "sponda", "tipo": "legno", "altezza": 55.0, "chiuso": true, "senso_unico": false, "forza_fionda": 680.0,
		"controllo": PackedVector2Array([Vector2(0, dim.y), Vector2(0, 0), Vector2(dim.x, 0), Vector2(dim.x, dim.y)]),
		"punti": PackedVector2Array([Vector2(0, dim.y), Vector2(0, 0), Vector2(dim.x, 0), Vector2(dim.x, dim.y)]),
		"curvi": [false, false, false, false], "fionda": [false, false, false, false]}]
	for e in d["palette"]:
		e["perno"] = Vector2(e["perno"].x, dim.y + 400.0)        # palette fuori dal tavolo (il tavolo di prova non le ha)
	d["fisica"] = {}
	d["campi"] = []
	var visti := {}
	for t in m.get("tiri", []):
		if str(t["nome"]).begins_with("magnete:") and not visti.has(str(t["centro"])):
			visti[str(t["centro"])] = true
			d["campi"].append({"id": "m%d" % visti.size(), "tipo": "attira", "pos": Vector2(t["centro"][0], t["centro"][1]) * MisuraFisicaVPX.MM,
				"raggio": float(t["raggio_magnete"]) * MisuraFisicaVPX.MM, "forza_vpx": float(t["forza"]), "acceso": true})
	return d
