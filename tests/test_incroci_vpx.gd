# SPDX-License-Identifier: GPL-3.0-or-later
## E11b fase 3, Passo B (19/12/2026): MISURA DEGLI INCROCI DI RAMPE COL MOTORE VPX IN C++.
## Due rampe che si incrociano a metà (A verticale, B orizzontale), tradotte da TraduciEditor come in gioco
## (dati_motore → CaricaVPX → mondo C++). Pallina lanciata lungo A a -1500 mm/s; si registra se prosegue su A,
## si ferma, rimbalza o passa su B.
## Casi: (1) stessa quota, (2) A 32 mm sopra B (margine LIBERO di editor/incroci.gd), (3) A 62 mm sopra B,
## (4) stessa quota con pareti a 0 (altezza_pareti 0 del nastro da cui TraduciEditor prende le pareti).
## E11c (20/12/2026): le PARETI che fermano la pallina dell'altra rampa si tolgono nella zona dell'incrocio
## (`TraduciEditor._zone_pareti_rampe`): i casi (1) e (5) ora passano come il (4); i casi (2) e (3) restano com'erano
## (dislivello sopra la soglia del motore) e una rampa senza incroci ha le stesse forme di prima.
## Avvio: godot --headless --fixed-fps 60 --path . res://tests/test_incroci_vpx.tscn
extends Node

const S := 50.0 / 26.9875            # mm → VPU
const MM := 26.9875 / 50.0
const RAGGIO := 25.0                 # raggio pallina in VPU (13,5 mm)

var ok := 0
var falliti := 0
var numeri := {}


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _ready() -> void:
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		print("==== INCROCI VPX: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	print("  S = %.6f VPU/mm, raggio pallina %.2f VPU (13,5 mm)" % [S, RAGGIO])
	# 0) una rampa SOLA (nessun incrocio): le forme devono restare quelle di VUPIICS, identiche numero per numero
	var tav0 := _tavolo_incrocio(100.0, 100.0, false)
	(tav0["rampe"] as Array).remove_at(1)
	var pezzi0 := TraduciEditor.rampe(tav0)
	var uguali := pezzi0.size() == 1
	if uguali:
		var grezze: Array = MotoreVPX.forme_rampa(TraduciEditor._dati_rampa(pezzi0[0]))
		var del_tavolo: Array = TraduciEditor.forme(tav0).filter(func(f): return str(f.get("parte", "")) == "A")
		uguali = grezze.size() == del_tavolo.size() and grezze.size() > 0
		if uguali:
			for i in grezze.size():
				if JSON.stringify(grezze[i]) != JSON.stringify(del_tavolo[i]):
					uguali = false
					break
		print("  rampa sola (nessun incrocio): %d forme, identiche a MotoreVPX.forme_rampa: %s" % [grezze.size(), str(uguali)])
	_prova("rampa senza incroci: le forme tradotte sono IDENTICHE (confronto numerico, stessi numeri) a quelle di VUPIICS", uguali)
	_misura("1_stessa_quota", 100.0, 100.0, false)
	_misura("2_dislivello_32", 132.0, 100.0, false)
	_misura("3_dislivello_62", 162.0, 100.0, false)
	_misura("4_pareti_0", 100.0, 100.0, true)
	# 5) controllo del limite: con 20 mm (< 62 VPU = 33,46 mm di parete meno il raggio/2) la pallina di A urta la
	#    parete di B. Non e' uno dei 4 casi chiesti: serve a dare il numero della soglia.
	_misura("5_dislivello_20_controllo", 120.0, 100.0, false)
	_verifica()
	print("RISULTATI_INCROCI %s" % JSON.stringify(numeri))
	print("==== INCROCI VPX: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


static func _tavolo_incrocio(za_mm: float, zb_mm: float, pareti_zero: bool) -> Dictionary:
	var rampe: Array = [
		{"id": "A", "punti": [Vector3(300, 800, za_mm), Vector3(300, 200, za_mm)]},
		{"id": "B", "punti": [Vector3(180, 500, zb_mm), Vector3(420, 500, zb_mm)]},
	]
	var tav := {"raggio_pallina": 13.5, "dimensioni": Vector2(600, 900), "centro_x": 300.0,
		"lancio": {"pos": Vector2(550, 850), "corsia_x": 520.0}, "paletta_angoli": Vector2(0.5, -0.5),
		"muri": [], "cancello": [Vector2(590.0, 0.0), Vector2(590.0, 1.0)], "bumper": [], "fionde": [], "bersagli": [],
		"buche": [], "rampe": rampe, "sensori": [], "palette": [], "passaggi": [], "livelli": {}, "bocca_rampa": 40.0,
		"fisica": {"gravita": 950.0}}
	if pareti_zero:
		# TraduciEditor._pezzo_rampa prende le pareti di una rampa con `da_nastro` dal nastro omonimo
		# (`altezza_pareti`): 0 = nessuna parete nel pezzo di VUPIICS. Il nastro vuoto non genera altre rampe.
		for r in rampe:
			r["da_nastro"] = "senza_pareti"
		tav["nastri"] = [{"id": "senza_pareti", "altezza_pareti": 0.0, "controllo": PackedVector2Array()}]
	return tav


func _misura(nome: String, za_mm: float, zb_mm: float, pareti_zero: bool) -> void:
	var tav := _tavolo_incrocio(za_mm, zb_mm, pareti_zero)
	var pezzi := TraduciEditor.rampe(tav)
	var descr: Array = []
	for p in pezzi:
		descr.append("%s(z %.0f..%.0f mm, pareti %.0f/%.0f)" % [str(p.get("name", "")),
			float(p.get("height_bottom", 0.0)) * MM, float(p.get("height_top", 0.0)) * MM,
			float(p.get("left_wall_height", 0.0)) * MM, float(p.get("right_wall_height", 0.0)) * MM])
	var js := TraduciEditor.dati_motore(tav)
	var r := CaricaVPX.da_info(js, 0, true)
	var f: FisicaVPX = r.get("fisica")
	var mondo_ok: bool = f != null and f.mondo != null
	print("\nCASO %s: A a %.0f mm, B a %.0f mm, pareti_zero=%s; rampe %s; oggetti %s" % [
		nome, za_mm, zb_mm, str(pareti_zero), str(descr), str(r.get("oggetti", ""))])
	_prova("incrocio %s: mondo C++ costruito e rampe tradotte da TraduciEditor (%s)" % [nome, str(r.get("errore", ""))],
		mondo_ok and pezzi.size() == 2)
	if not mondo_ok:
		return
	f.eventi.clear()
	var p0 := Vector3(300.0 * S, 740.0 * S, za_mm * S + RAGGIO)
	var v0 := Vector3(0.0, -1500.0 * S / 100.0, 0.0)
	var b: PallaVPX = f.nuova_pallina(p0, v0)
	var ymin_mm := 1e9
	var xdev_max_mm := 0.0
	var ymax_mm := -1e9
	var t_ferma := -1
	var t_rimbalza := -1
	var t_supera_500 := -1
	var t_cambia_z := -1
	var zmax := -1e9
	var zmin := 1e9
	var inversione := 0
	var vel_prima := v0
	var traccia_y_500 := Vector3.ZERO
	var traccia_vel_500 := Vector3.ZERO
	var preso_500 := false
	var ev: Array = []
	for t in 1500:
		f.avanza_ms(1)
		var py := b.pos.y / S
		var px := b.pos.x / S
		ymin_mm = minf(ymin_mm, py)
		ymax_mm = maxf(ymax_mm, py)
		xdev_max_mm = maxf(xdev_max_mm, absf(px - 300.0))
		zmax = maxf(zmax, b.pos.z)
		zmin = minf(zmin, b.pos.z)
		if t_ferma < 0 and b.vel.length() < 0.1 * v0.length():
			t_ferma = t
		if t_rimbalza < 0 and b.vel.y > 0.0:
			t_rimbalza = t
		if inversione == 0 and vel_prima.y < 0.0 and b.vel.y > 0.0:
			inversione = t
		if not preso_500 and py <= 500.0:
			preso_500 = true
			t_supera_500 = t
			traccia_y_500 = b.pos
			traccia_vel_500 = b.vel
		if t_cambia_z < 0 and absf(b.pos.z - p0.z) > 1.0:
			t_cambia_z = t
		vel_prima = b.vel
		if b.pos.z < -50.0:
			break
	for e in f.eventi:
		var s := str(e[0]) + ":" + str(e[1])
		if not s in ev:
			ev.append(s)
	var vel_fin := b.vel
	var pos_fin := b.pos
	var num := {
		"za_mm": za_mm, "zb_mm": zb_mm, "pareti_zero": pareti_zero,
		"y_min_mm": snappedf(ymin_mm, 0.01), "y_max_mm": snappedf(ymax_mm, 0.01),
		"x_dev_max_mm": snappedf(xdev_max_mm, 0.01),
		"z_min_vpu": snappedf(zmin, 0.001), "z_max_vpu": snappedf(zmax, 0.001),
		"pavimento_A_vpu": snappedf(za_mm * S, 0.001), "pavimento_B_vpu": snappedf(zb_mm * S, 0.001),
		"t_500_ms": t_supera_500, "y_500_mm": snappedf(traccia_y_500.y / S, 0.01),
		"x_500_mm": snappedf(traccia_y_500.x / S, 0.01), "vy_500_mm_s": snappedf(traccia_vel_500.y * MM * 100.0, 0.1),
		"t_inversione_ms": inversione, "t_rimbalza_ms": t_rimbalza, "t_ferma_ms": t_ferma,
		"t_cambia_z_ms": t_cambia_z,
		"pos_fin_mm": [snappedf(pos_fin.x / S, 0.01), snappedf(pos_fin.y / S, 0.01), snappedf(pos_fin.z, 0.001)],
		"vel_fin_mm_s": [snappedf(vel_fin.x * MM * 100.0, 0.1), snappedf(vel_fin.y * MM * 100.0, 0.1)],
		"eventi": ev,
	}
	numeri[nome] = num
	print("  %s: y min %.2f mm, y max %.2f mm, x scarto max %.2f mm; z %.2f..%.2f VPU (pavimento A %.2f, B %.2f)" % [
		nome, ymin_mm, ymax_mm, xdev_max_mm, zmin, zmax, za_mm * S, zb_mm * S])
	print("  %s: y=500 mm a t=%d ms: x %.2f mm, vy %.1f mm/s; inversione t=%d ms; rimbalzo t=%d ms; ferma t=%d ms; fine (%.2f, %.2f) mm z %.2f VPU vel (%.1f, %.1f) mm/s" % [
		nome, t_supera_500, traccia_y_500.x / S, traccia_vel_500.y * MM * 100.0, inversione, t_rimbalza,
		t_ferma, pos_fin.x / S, pos_fin.y / S, pos_fin.z, vel_fin.x * MM * 100.0, vel_fin.y * MM * 100.0])
	print("  %s: eventi %s" % [nome, str(ev)])


func _verifica() -> void:
	var c1: Dictionary = numeri.get("1_stessa_quota", {})
	var c2: Dictionary = numeri.get("2_dislivello_32", {})
	var c3: Dictionary = numeri.get("3_dislivello_62", {})
	var c4: Dictionary = numeri.get("4_pareti_0", {})
	# 1) stessa quota (E11c): le pareti di B sono tagliate nella zona dell'incrocio come chiede il motore (parete
	#    visibile alla pallina dell'altra rampa e distanza < mezza_larghezza + raggio): la pallina di A passa
	#    l'incrocio a x 300 e prosegue su A, come nel caso (4) «pareti 0». Prima (E11b) urtava la parete di B a
	#    y = 532,5 mm e tornava indietro.
	_prova("incrocio (1) stessa quota: la pallina passa l'incrocio a y=500 a x %.2f mm con vy %.1f mm/s e prosegue su A (niente rimbalzo sulla parete di B)" % [
		float(c1.get("x_500_mm", 0.0)), float(c1.get("vy_500_mm_s", 0.0))],
		int(c1.get("t_500_ms", -1)) > 0 and absf(float(c1.get("x_500_mm", 0.0)) - 300.0) < 0.5
		and float(c1.get("vy_500_mm_s", 0.0)) < -800.0
		and absf(float(c1.get("x_dev_max_mm", 99.0))) < 0.5 and float(c1.get("y_min_mm", 999.0)) < 200.0)
	# 1b) le pareti della rampa A nel caso (1): TAGLIATE solo nella zona dell'incrocio (|y − 500| < 19 + 13,49 = 32,49 mm,
	#     mezza larghezza della rampa B più il raggio della pallina) e identiche a prima fuori (stessa retta, stessi
	#     valori e stessa finestra in quota del segmento di VUPIICS; il pavimento non cambia).
	var tav1 := _tavolo_incrocio(100.0, 100.0, false)
	var grezze1: Array = []
	for p in TraduciEditor.rampe(tav1):
		if str(p["name"]) == "A":
			grezze1 = MotoreVPX.forme_rampa(TraduciEditor._dati_rampa(p))
	var tagliate1: Array = TraduciEditor.forme(tav1).filter(func(f): return str(f.get("parte", "")) == "A")
	var segni: Array = []
	var pav_grezzo: Array = grezze1.filter(func(f): return str(f.get("tipo", "")) != "linea" and str(f.get("tipo", "")) != "punto")
	var pav_tagliato: Array = tagliate1.filter(func(f): return str(f.get("tipo", "")) != "linea" and str(f.get("tipo", "")) != "punto")
	var pavimento_ok: bool = pav_grezzo.size() == pav_tagliato.size()
	if pavimento_ok:
		for i in pav_grezzo.size():
			if JSON.stringify(pav_grezzo[i]) != JSON.stringify(pav_tagliato[i]):
				pavimento_ok = false
				break
	var pareti_ok := true
	var cima_min := 1e9
	var cima_max := -1e9
	for f in tagliate1:
		if str(f.get("tipo", "")) != "linea":
			continue
		var p: Array = f["p"]
		var ya := float(p[1]) * MM
		var yb := float(p[3]) * MM
		cima_min = minf(cima_min, minf(ya, yb))
		cima_max = maxf(cima_max, maxf(ya, yb))
		if absf(ya - 500.0) < 32.0 or absf(yb - 500.0) < 32.0:
			pareti_ok = false
		# stessa finestra in quota del segmento di VUPIICS (185,27..247,27 VPU sul pavimento a 100 mm)
		if absf(float(f["box"][2]) - 100.0 * S) > 0.01 or absf(float(f["box"][5]) - (100.0 * S + 62.0)) > 0.01:
			pareti_ok = false
		segni.append(f)
	pareti_ok = pareti_ok and segni.size() == 8 and absf(cima_min - 200.0) < 0.01 and absf(cima_max - 800.0) < 0.01
	_prova("incrocio (1): pareti di A tagliate solo in |y−500| < 32,49 mm (8 segmenti, da y %.2f a %.2f mm, stessi valori e stessa quota di VUPIICS), pavimento identico (%d forme)" % [
		cima_min, cima_max, pav_tagliato.size()], pareti_ok and pavimento_ok and pav_tagliato.size() > 0)
	# 2) 32 mm (LIBERO): le pareti di B sono alte 62 VPU = 33,46 mm e sporgono di 1,46 mm sopra il pavimento di A,
	#    ma la pallina di A passa sopra l'incrocio senza urtarle (vy a y=500 ancora -864 mm/s) e prosegue su A.
	_prova("incrocio (2) dislivello 32 mm: la pallina passa l'incrocio a y=500 a x %.2f mm con vy %.1f mm/s (prosegue su A, non passa su B, non rimbalza all'incrocio)" % [
		float(c2.get("x_500_mm", 0.0)), float(c2.get("vy_500_mm_s", 0.0))],
		int(c2.get("t_500_ms", -1)) > 0 and absf(float(c2.get("x_500_mm", 0.0)) - 300.0) < 0.5
		and float(c2.get("vy_500_mm_s", 0.0)) < -800.0
		and absf(float(c2.get("x_dev_max_mm", 99.0))) < 0.5 and float(c2.get("y_min_mm", 999.0)) < 200.0)
	# 3) 62 mm: come il 32, passa sopra l'incrocio (le pareti di B sono 33,46 mm, ben sotto il pavimento di A a 162).
	_prova("incrocio (3) dislivello 62 mm: la pallina passa l'incrocio a y=500 a x %.2f mm con vy %.1f mm/s e prosegue su A" % [
		float(c3.get("x_500_mm", 0.0)), float(c3.get("vy_500_mm_s", 0.0))],
		int(c3.get("t_500_ms", -1)) > 0 and absf(float(c3.get("x_500_mm", 0.0)) - 300.0) < 0.5
		and float(c3.get("vy_500_mm_s", 0.0)) < -800.0
		and absf(float(c3.get("x_dev_max_mm", 99.0))) < 0.5 and float(c3.get("y_min_mm", 999.0)) < 200.0)
	# 4) stessa quota con pareti a 0: nessun muro; la pallina passa l'incrocio e prosegue su A (nessun cambio di strada).
	_prova("incrocio (4) stessa quota con pareti a 0: la pallina passa l'incrocio a y=500 a x %.2f mm con vy %.1f mm/s e prosegue su A" % [
		float(c4.get("x_500_mm", 0.0)), float(c4.get("vy_500_mm_s", 0.0))],
		int(c4.get("t_500_ms", -1)) > 0 and absf(float(c4.get("x_500_mm", 0.0)) - 300.0) < 0.5
		and float(c4.get("vy_500_mm_s", 0.0)) < -800.0
		and absf(float(c4.get("x_dev_max_mm", 99.0))) < 0.5 and float(c4.get("y_min_mm", 999.0)) < 200.0)
	# 5) controllo del limite a 20 mm: 20 mm < 62 VPU − 25/2 VPU = 49,5 VPU = 26,71 mm di dislivello, quindi le pareti
	#    delle due rampe si vedono ancora (LineSeg::HitTestBasic) e vengono tagliate anche qui: la pallina passa.
	var c5: Dictionary = numeri.get("5_dislivello_20_controllo", {})
	_prova("incrocio (5) controllo 20 mm (sotto la soglia di 26,71 mm): la pallina passa l'incrocio a y=500 a x %.2f mm con vy %.1f mm/s e prosegue su A" % [
		float(c5.get("x_500_mm", 0.0)), float(c5.get("vy_500_mm_s", 0.0))],
		int(c5.get("t_500_ms", -1)) > 0 and absf(float(c5.get("x_500_mm", 0.0)) - 300.0) < 0.5
		and float(c5.get("vy_500_mm_s", 0.0)) < -800.0
		and absf(float(c5.get("x_dev_max_mm", 99.0))) < 0.5 and float(c5.get("y_min_mm", 999.0)) < 200.0)
	# 5b) controllo della SOGLIA del motore (nessun numero a occhio): `_parete_blocca` usa zlow/zhigh della parete e la
	#     fascia hitz ± raggio/2 del centro pallina (collide.cpp 169-174), in VPU. Dislivello limite = 62 − 25/2 = 49,5 VPU.
	var z0 := 100.0 * S
	var sotto: bool = TraduciEditor._parete_blocca(z0, 62.0, z0 + 49.0)
	var sopra: bool = TraduciEditor._parete_blocca(z0, 62.0, z0 + 50.0)
	_prova("soglia del motore: parete di 62 VPU ferma la pallina con 49 VPU di dislivello (%s) e non con 50 VPU (%s): limite 62 − 25/2 = 49,5 VPU = %.2f mm" % [
		str(sotto), str(sopra), 49.5 * MM], sotto and not sopra)
	# 4b) traduzione: nel caso 4 le pareti della rampa tradotta sono davvero 0 (altezza_pareti 0).
	var pezzi4 := TraduciEditor.rampe(_tavolo_incrocio(100.0, 100.0, true))
	var pareti4_ok := pezzi4.size() == 2
	for p in pezzi4:
		if float(p.get("left_wall_height", -1.0)) != 0.0 or float(p.get("right_wall_height", -1.0)) != 0.0:
			pareti4_ok = false
	_prova("incrocio (4): le due rampe tradotte hanno left/right_wall_height = 0", pareti4_ok)
	# in nessun caso la pallina passa sulla rampa B: x resta 300 su A (nessuna regola di cambio strada in VPX)
	var su_b := false
	for k in numeri:
		if float((numeri[k] as Dictionary).get("x_dev_max_mm", 0.0)) > 0.5:
			su_b = true
	_prova("incroci: in nessuno dei casi la pallina passa sulla rampa B (x deviazione massima 0,00 mm): VPX non cambia strada",
		not su_b)