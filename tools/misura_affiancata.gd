# SPDX-License-Identifier: GPL-3.0-or-later
## MISURA AFFIANCATA (Pinball Editor 2D v0.35, 28/11/2026): rifà nel NOSTRO motore gli stessi tiri di prova giocati in
## VPX (misura2d.json scritto da VPC_VPCommunity/misura_2d.py) e mette le misure una accanto all'altra: salita e ritorno
## delle palette, accelerazione della pallina, velocità prima/dopo bumper e fionde, velocità del tiro della paletta.
## Si confrontano solo risultati (numeri), mai codice. Uso:
## godot --headless --path . res://tools/misura_affiancata.tscn -- --tavolo_file=PROGETTO/tavolo.tavolo --misura=CARTELLA/misura2d.json
## [--rapporto=FILE.json]
extends Node

func _ready() -> void:
	if get_parent() != get_tree().root:
		return                        # usato come banco da un altro strumento (es. tools/misura_magnete.gd)
	await get_tree().process_frame
	var d := FileTavolo.leggi(Parametri.arg("tavolo_file"))
	var m = JSON.parse_string(FileAccess.get_file_as_string(Parametri.arg("misura")))
	if d.is_empty() or not m is Dictionary:
		print("MISURA: tavolo o misura illeggibile")
		get_tree().quit(1)
		return
	CurveEditor.prepara_tavolo(d)
	# --prova_fisica=chiave:valore,… = valori di prova della fisica del tavolo (per cercare la regolazione)
	for kv in Parametri.arg("prova_fisica").split(",", false):
		if not d.get("fisica") is Dictionary:
			d["fisica"] = {}
		d["fisica"][kv.get_slice(":", 0)] = float(kv.get_slice(":", 1))
	var solo := Parametri.arg("solo")
	var righe := await esegui(d, m, solo)
	if Parametri.argomenti.has("regola"):
		# regolazione del tiro delle palette: si cerca il «carico» che dà la velocità in volo misurata in VPX
		var lo := 0.05
		var hi := 1.0
		if not d.get("fisica") is Dictionary:
			d["fisica"] = {}
		# gravità: la nostra pallina perde un po' (attriti, passi di calcolo): si corregge in proporzione, una volta
		for r in righe:
			if r["nome"] == "rotola" and float(r["nostro"].get("accelerazione", 0.0)) > 100.0:
				var g := float(d["fisica"].get("gravita", Parametri.f("gravita", 950.0)))
				d["fisica"]["gravita"] = snappedf(g * float(r["vpx"]["accelerazione"]) / float(r["nostro"]["accelerazione"]), 1.0)
				print("REGOLA gravità %.0f → %.0f mm/s²" % [g, d["fisica"]["gravita"]])
		var obiettivo := _media(righe, "vpx", "volo")
		for passo in 7:
			var c := (lo + hi) * 0.5
			d["fisica"]["paletta_carico"] = c
			var nostro := _media(await esegui(d, m, "tiro"), "nostro", "volo")
			print("REGOLA carico %.3f → volo %.0f (VPX %.0f)" % [c, nostro, obiettivo])
			if nostro > obiettivo:
				hi = c
			else:
				lo = c
		d["fisica"]["paletta_carico"] = snappedf((lo + hi) * 0.5, 0.005)
		print("REGOLA scelto paletta_carico = %.3f" % d["fisica"]["paletta_carico"])
		righe = await esegui(d, m, solo)
		if Parametri.argomenti.has("salva"):
			var tutto = str_to_var(FileAccess.get_file_as_string(Parametri.arg("tavolo_file")))
			if not tutto["tavolo"].get("fisica") is Dictionary:
				tutto["tavolo"]["fisica"] = {}
			tutto["tavolo"]["fisica"]["paletta_carico"] = d["fisica"]["paletta_carico"]
			if d["fisica"].has("gravita"):
				tutto["tavolo"]["fisica"]["gravita"] = d["fisica"]["gravita"]
			var fw := FileAccess.open(Parametri.arg("tavolo_file"), FileAccess.WRITE)
			fw.store_string(var_to_str(tutto))
			fw.close()
			print("REGOLA salvato nel tavolo")
	if Parametri.arg("rapporto") != "":
		var f := FileAccess.open(Parametri.arg("rapporto"), FileAccess.WRITE)
		f.store_string(JSON.stringify(righe, " "))
	get_tree().quit()


## Gioca tutti i tiri (o quelli che iniziano con `solo`) nel nostro motore e restituisce le misure affiancate.
func esegui(d: Dictionary, m: Dictionary, solo := "") -> Array:
	var tiri := {}
	for t in m.get("tiri", []):
		tiri[str(t["nome"])] = t
	var hz := float(Engine.physics_ticks_per_second)
	var righe: Array = []
	for prova in m.get("prove", []):
		var nome := str(prova["nome"])
		var tiro: Dictionary = tiri.get(nome, {})
		if tiro.is_empty() or (solo != "" and not nome.begins_with(solo)):
			continue
		var premi := float(tiro.get("premi_ms", 50)) / 1000.0
		var lascia := float(tiro.get("lascia_ms", 550)) / 1000.0
		var vpx := MisuraFisicaVPX.metriche(tiro, MisuraFisicaVPX.campioni_vpx(prova), float(prova.get("premuto_ms", premi * 1000)) / 1000.0, float(prova.get("lasciato_ms", lascia * 1000)) / 1000.0)
		var t := TavoloFisico.new(d)
		add_child(t)
		for i in 3:
			await get_tree().physics_frame
		var pid := ""
		if tiro.has("paletta"):
			for id in t.palette:
				if str(t.palette[id].get_meta("info").get("vpx", "")) == str(tiro["paletta"]):
					pid = id
		var b: Pallina = null
		if str(tiro.get("tipo", "")) == "kicker":
			# la pallina nella nostra buca con lo stesso nome; la nostra buca la ributta fuori dopo il suo tempo
			for e in d.get("buche", []):
				if str(e.get("vpx", "")) == str(tiro["kicker"]):
					b = t.genera_pallina(e["pos"], Vector2.ZERO)
			if b == null:
				print("MISURA %-26s (buca non trovata nel nostro tavolo)" % nome)
				t.queue_free()
				continue
		if str(tiro.get("tipo", "")) == "palla":
			b = t.genera_pallina(Vector2(tiro["x"], tiro["y"]) * MisuraFisicaVPX.MM, Vector2(tiro["vx"], tiro["vy"]) * MisuraFisicaVPX.MM / MisuraFisicaVPX.VPT)
		var cc: Array = []
		if b != null and Parametri.argomenti.has("traccia"):
			b.body_entered.connect(func(c): print("TOCCA %s %s %s pallina %s" % [nome, c.get_meta("id", c.name), c.get_meta("rampa_solida", ""), b.global_position if is_instance_valid(b) else "-"]))
			t.evento.connect(func(ti, id, pp): print("EVENTO %s %s:%s a %s, pallina %s" % [nome, ti, id, pp, b.global_position if is_instance_valid(b) else "-"]))
		var durata := float(tiro.get("durata_ms", 1000)) / 1000.0
		if str(tiro.get("tipo", "")) == "kicker":
			durata = maxf(durata, 3.0)
		var n := int(durata * hz)
		for f in n + 1:
			var tt := f / hz
			if pid != "":
				if tiro.has("premi_ms"):
					t.palette_forzate[pid] = tt >= premi and (not tiro.has("lascia_ms") or tt < lascia)
			await get_tree().physics_frame
			var r := [tt, 0.0, 0.0, 0.0, 0.0, -1.0]
			if b != null and is_instance_valid(b):
				r[1] = b.global_position.x
				r[2] = b.global_position.y
				r[3] = b.linear_velocity.x
				r[4] = b.linear_velocity.y
			if pid != "":
				var p: Node2D = t.palette[pid]
				var info: Dictionary = p.get_meta("info")
				var a0 := t.rot_paletta(info, 0.0)
				var a1 := t.rot_paletta(info, 1.0)
				r[5] = clampf((p.rotation - a0) / (a1 - a0), 0.0, 1.0) if absf(a1 - a0) > 0.001 else 0.0
			cc.append(r)
		var nostro := MisuraFisicaVPX.metriche(tiro, cc, premi, lascia)
		if Parametri.argomenti.has("traccia"):
			# --traccia: posizioni e velocità ogni 30 ms, VPX e nostro (per capire una differenza)
			var cv := MisuraFisicaVPX.campioni_vpx(prova)
			for k in range(0, cc.size(), int(0.03 * hz)):
				var j := mini(cv.size() - 1, int(cc[k][0] * 1000.0 / float(tiro.get("passo_ms", 5))))
				print("TRACCIA %s t=%.3f VPX (%.0f,%.0f) v%.0f | NOSTRO (%.0f,%.0f) v%.0f" % [nome, cc[k][0], cv[j][1], cv[j][2],
					Vector2(cv[j][3], cv[j][4]).length(), cc[k][1], cc[k][2], Vector2(cc[k][3], cc[k][4]).length()])
		righe.append({"nome": nome, "vpx": vpx, "nostro": nostro})
		print("MISURA %-26s VPX %s | NOSTRO %s" % [nome, _testo(vpx), _testo(nostro)])
		t.queue_free()
		await get_tree().physics_frame
	return righe

static func _media(righe: Array, chi: String, k: String) -> float:
	var tot := 0.0
	var n := 0
	for r in righe:
		if str(r["nome"]).begins_with("tiro:") and r[chi].has(k):
			tot += float(r[chi][k])
			n += 1
	return tot / maxf(1, n)

static func _testo(m: Dictionary) -> String:
	var p: Array = []
	for k in m:
		var v = m[k]
		if k in ["salita", "ritorno", "tempo"]:
			p.append("%s %.0f ms" % [k, float(v) * 1000.0])
		elif v is float:
			p.append("%s %.0f" % [k, v])
		else:
			p.append("%s %s" % [k, v])
	return ", ".join(p)

## Regolazione rampa per rampa (28/11): per ogni rampa misurata in VPX (tiri «rampa:NOME:velocità») si cerca la frenata
## (fissa + crescente con la velocità) che dà gli stessi arrivi in cima: velocità, oppure quanto sale se ricade.
## Poi le rampe non misurate prendono il valore della misurata con l'attrito VPX più vicino (dato della cottura).
## v0.35 (28/11): tolta la regolazione «--regola_rampe» (frenata di ogni rampa cercata a tentativi): non era la fisica
## di VPX e incollava la pallina alle rampe. Ora l'attrito delle rampe è quello di VPX (motore/pallina.gd).
