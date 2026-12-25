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
## E11d (20/12/2026): INNESTI (incroci comunicanti) col motore VPX: due Surface-deviatore per incrocio (una per senso
## di arrivo, Collidable comandato da TPS) + Trigger d'incrocio; logica di `_su_innesto` (alterna/sempre/mai/comandato,
## eventi incrocio e deviatore) e cambio di Collidable solo a zona libera. Prove in gioco con TavoloVPX (mondo C++).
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
	_prove_g_rampe_basse()
	await _prove_g_sbieco_curve_nastro()
	await _prove_g_due_palline()
	await _prove_innesti()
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
	# E11d: i TRIANGOLI del pavimento non cambiano; i giunti del bordo (`filo`) si tolgono solo dentro il corridoio
	# dell'altra rampa (capsula di raggio mezza 19 + 1 mm = 20 mm attorno all'asse di B, cioè |y-500| < 20): qui
	# 6 pezzi (le due sponde di A spezzate in 4 + i due capi a y=200 e y=800), nessun capo dentro |y-500| < 19,9.
	var tri_grezzi: Array = grezze1.filter(func(f): return str(f.get("tipo", "")) == "triangolo")
	var tri_tagliati: Array = tagliate1.filter(func(f): return str(f.get("tipo", "")) == "triangolo")
	var pavimento_ok: bool = tri_grezzi.size() == tri_tagliati.size() and tri_grezzi.size() == 4
	if pavimento_ok:
		for i in tri_grezzi.size():
			if JSON.stringify(tri_grezzi[i]) != JSON.stringify(tri_tagliati[i]):
				pavimento_ok = false
				break
	var fili: Array = tagliate1.filter(func(f): return str(f.get("tipo", "")) == "filo")
	var fili_ok: bool = fili.size() == 6
	var filo_vicino := 1e9
	for f in fili:
		var pp: Array = f["p"]
		var ya := float(pp[1]) * MM
		var yb := float(pp[4]) * MM
		filo_vicino = minf(filo_vicino, minf(absf(ya - 500.0), absf(yb - 500.0)))
	fili_ok = fili_ok and filo_vicino >= 19.9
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
	_prova("incrocio (1): pareti di A tagliate solo in |y−500| < 32,49 mm (8 segmenti, da y %.2f a %.2f mm, stessi valori e stessa quota di VUPIICS); triangoli del pavimento identici (4); giunti del bordo tolti solo nel corridoio dell'altra rampa (6 pezzi, capo più vicino |y−500| = %.2f mm)" % [
		cima_min, cima_max, filo_vicino], pareti_ok and pavimento_ok and fili_ok and tri_tagliati.size() > 0)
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

# ================================================================================================================
# E11d (20/12/2026): INNESTI (incroci comunicanti) col motore VPX. Un innesto diventa due Surface-deviatore
# (una per senso di arrivo, Collidable comandato da TPS come le lame) + un Trigger d'incrocio; TavoloVPX copia la
# logica di `TavoloFisico._su_innesto` (alterna/sempre/mai/comandato, eventi incrocio e deviatore).
# Prove nel mondo C++ vero (TavoloVPX con fisica.mondo != null).
func _tavolo_innesto(devia: String, zb_mm := 60.0, con_innesto := true) -> Dictionary:
	var tav := _tavolo_incrocio(60.0, zb_mm, false)
	tav["fisica"] = {"gravita": 0.0}          # tavolo piatto: la pallina non rallenta in salita, resta sul pavimento
	if con_innesto:
		tav["innesti"] = [{"id": "A|B#0", "a": "A", "sa": 300.0, "b": "B", "sb": 120.0, "devia": devia}]
	return tav


func _gioco_innesto(devia: String, zb_mm := 60.0, con_innesto := true) -> TavoloVPX:
	var t: TavoloVPX = TavoloVPX.new(_tavolo_innesto(devia, zb_mm, con_innesto))
	add_child(t)
	for i in 4:
		await get_tree().physics_frame
	return t


func _lancia_innesto(t: TavoloVPX, da: String, velocita := 1800.0, off := 0.0, quota_mm := 60.0) -> Pallina:
	var p: Vector2
	var v: Vector2
	if da == "A":
		p = Vector2(300.0 + off, 740.0)
		v = Vector2(0.0, -velocita)
	else:
		p = Vector2(200.0, 500.0 + off)
		v = Vector2(velocita, 0.0)
	var b: Pallina = t.genera_pallina(p, v)
	t.imposta_quota_pallina(b, quota_mm)
	return b


## Segue la pallina fino al capo di una rampa (o alla caduta). Ritorna i numeri veri del percorso.
func _segui_innesto(b: Pallina, da: String, quota_mm := 60.0, max_frame := 300) -> Dictionary:
	var z0 := quota_mm / MM + RAGGIO
	var out := {"fine_a": false, "fine_b": false, "su_b": false, "su_a": false,
		"z_target_min": 0.0, "z_target_max": 0.0, "caduta": false, "frame": -1, "z0": z0,
		"xmax_b": 0.0, "zb_min": 0.0, "zb_max": 0.0}
	var su_altra := false
	var zmin := 1e9
	var zmax := -1e9
	var xmax_b := 0.0
	var zb_min := 1e9
	var zb_max := -1e9
	for i in max_frame:
		await get_tree().physics_frame
		if not is_instance_valid(b):
			break
		var p := b.global_position
		var q := b.quota_vpx
		var su_rampa := absf(q - z0) < 1.5
		if q < 40.0:
			out["caduta"] = true
			out["frame"] = i
			break
		if da == "A":
			if q > 100.0 and absf(p.y - 500.0) < 40.0 and p.x > 320.0 and p.x <= 420.0:
				xmax_b = maxf(xmax_b, p.x)
				if p.x >= 330.0 and p.x <= 390.0:
					zb_min = minf(zb_min, q)
					zb_max = maxf(zb_max, q)
			if su_rampa and p.x >= 340.0 and absf(p.y - 500.0) < 40.0:
				out["su_b"] = true
				su_altra = true
			if su_rampa and p.y <= 214.0 and absf(p.x - 300.0) < 8.0:
				out["fine_a"] = true
				out["frame"] = i
				break
			if su_rampa and p.x >= 414.0 and absf(p.y - 500.0) < 40.0:
				out["fine_b"] = true
				out["frame"] = i
				break
			if su_rampa and su_altra and p.x >= 340.0 and p.x <= 414.0:
				zmin = minf(zmin, q)
				zmax = maxf(zmax, q)
		else:
			if su_rampa and p.y <= 460.0 and absf(p.x - 300.0) < 40.0:
				out["su_a"] = true
				su_altra = true
			if su_rampa and p.y <= 214.0 and absf(p.x - 300.0) < 40.0:
				out["fine_a"] = true
				out["frame"] = i
				break
			if su_rampa and p.x >= 414.0 and absf(p.y - 500.0) < 40.0:
				out["fine_b"] = true
				out["frame"] = i
				break
			if su_rampa and su_altra and p.y >= 214.0 and p.y <= 460.0:
				zmin = minf(zmin, q)
				zmax = maxf(zmax, q)
	if zmin < 1e8:
		out["z_target_min"] = zmin
		out["z_target_max"] = zmax
	out["xmax_b"] = xmax_b
	if zb_min < 1e8:
		out["zb_min"] = zb_min
		out["zb_max"] = zb_max
	return out


func _pulisci(t: TavoloVPX) -> void:
	t.togli_tutte()
	await get_tree().physics_frame
	await get_tree().physics_frame


## G (20/12/2026): RAMPE BASSE E8 CHE SI INCROCIANO. E8 (regola dell'editor) mette pareti solide `surface` lungo i lati
## di una rampa dove è bassa (< `libero_sotto_rampa` = 32 mm): se due rampe basse si incrociano, quelle pareti
## tagliavano il corridoio dell'altra e fermavano la pallina (anche dopo E11c). Ora si tagliano nella stessa zona
## d'incrocio di E11c (`_zone_pareti_rampe`); qui si verifica sulle forme tradotte e nel mondo C++ che la pallina passi.
## Tavolo: A da (300,980,0) a (300,60,70) con punto in mezzo (300,460,35); B da (230,760,0) a (480,760,60) con punto in
## mezzo (390,760,30): incrocio a (300,760) a 14,3 mm (A) e 12,3 mm (B), tutte e due basse.
func _tavolo_e8_basse() -> Dictionary:
	return {"raggio_pallina": 13.5, "dimensioni": Vector2(600, 1000), "centro_x": 300.0,
		"lancio": {"pos": Vector2(550, 950), "corsia_x": 520.0}, "paletta_angoli": Vector2(0.5, -0.5),
		"muri": [], "cancello": [Vector2(590.0, 0.0), Vector2(590.0, 1.0)], "bumper": [], "fionde": [], "bersagli": [],
		"buche": [], "rampe": [
			{"id": "A", "solida": true, "punti": [Vector3(300, 980, 0), Vector3(300, 460, 35), Vector3(300, 60, 70)]},
			{"id": "B", "solida": true, "punti": [Vector3(230, 760, 0), Vector3(390, 760, 30), Vector3(480, 760, 60)]},
		], "sensori": [], "palette": [], "passaggi": [], "livelli": {}, "bocca_rampa": 40.0, "fisica": {"gravita": 950.0}}


func _prove_g_rampe_basse() -> void:
	print("\n== G1: rampe basse E8 che si incrociano ==")
	var tav := _tavolo_e8_basse()
	var solidi: Array = TraduciEditor.muri_rampe_solide(tav)
	var nomi: Array = solidi.map(func(x): return str(x.get("name", "")))
	var lati_a: Array = nomi.filter(func(n): return str(n).begins_with("A@solido0_sx"))
	var lati_b: Array = nomi.filter(func(n): return str(n).begins_with("B@solido0_dx"))
	print("  solidi E8: %d pezzi (%s); lati di A tagliati %s, lati di B tagliati %s" % [solidi.size(), ", ".join(nomi), str(lati_a), str(lati_b)])
	_prova("G1 muri solidi E8: le pareti laterali delle due rampe basse sono SPEZZATE dalla zona d'incrocio (A@solido0_sx 2 pezzi, B@solido0_dx 2 pezzi; 12 pezzi in tutto con le chiusure)",
		solidi.size() == 12 and lati_a.size() == 2 and lati_b.size() == 2
		and nomi.has("A@solido0_sx_0") and nomi.has("A@solido0_sx_1") and nomi.has("B@solido0_dx_0") and nomi.has("B@solido0_dx_1"))
	# nessun punto delle pareti solide dentro il corridoio dell'altra rampa: A attorno a y=760 (|y-760| < 32,49 mm),
	# B attorno a x=300 (|x-300| < 32,49 mm)
	var dentro := 0
	for x in solidi:
		var nm := str(x.get("name", ""))
		for dp in x.get("dragpoints", []):
			var c: Dictionary = dp.get("center", {})
			var px := float(c.get("x", 0.0)) * MM
			var py := float(c.get("y", 0.0)) * MM
			if nm.begins_with("A@") and absf(py - 760.0) < 31.0:
				dentro += 1
			if nm.begins_with("B@") and absf(px - 300.0) < 31.0:
				dentro += 1
	_prova("G1 muri solidi E8: nessun vertice di una parete dentro il corridoio dell'altra rampa (|y-760| e |x-300| >= 31 mm)", dentro == 0, "dentro %d" % dentro)
	# nel mondo C++ (forme tradotte come in gioco): pallina lanciata lunga A e lungo B, tutte e due passano l'incrocio
	var js := TraduciEditor.dati_motore(tav)
	var r := CaricaVPX.da_info(js, 0, true)
	var f: FisicaVPX = r.get("fisica")
	if f == null or f.mondo == null:
		_prova("G1: mondo C++ costruito", false, str(r.get("errore", "")))
		return
	# A: da (300, 1030) verso l'alto a -1800 mm/s
	var b: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 1030.0 * S, RAGGIO), Vector3(0.0, -1800.0 * S / 100.0, 0.0))
	var ymin := 1e9
	var xdev := 0.0
	var zmax := -1e9
	var passato_a := false
	for t in 1300:
		f.avanza_ms(1)
		var px := b.pos.x / S
		var py := b.pos.y / S
		ymin = minf(ymin, py)
		xdev = maxf(xdev, absf(px - 300.0))
		zmax = maxf(zmax, b.pos.z)
		if absf(py - 760.0) < 2.0 and absf(px - 300.0) < 1.0:
			passato_a = true
	print("  G1 A: passa y=760 a x=300: %s; x scarto max %.2f mm, y min %.1f mm, z max %.1f VPU (%.1f mm)" % [
		str(passato_a), xdev, ymin, zmax, zmax * MM])
	_prova("G1 mondo C++ (A): la pallina sulla rampa bassa A passa l'incrocio (y=760) dritta a x=300 (scarto %.2f mm) e sale fino a y < 450 mm (y min %.1f mm, z max %.1f mm)" % [
		xdev, ymin, zmax * MM],
		passato_a and xdev < 0.5 and ymin < 450.0 and zmax * MM > 40.0)
	# B: da (170, 760) verso destra a +1800 mm/s
	var b2: PallaVPX = f.nuova_pallina(Vector3(170.0 * S, 760.0 * S, RAGGIO), Vector3(1800.0 * S / 100.0, 0.0, 0.0))
	var xmax := -1e9
	var passato_b := false
	var zmax_b := -1e9
	for t in 1300:
		f.avanza_ms(1)
		var px2 := b2.pos.x / S
		xmax = maxf(xmax, px2)
		zmax_b = maxf(zmax_b, b2.pos.z)
		if absf(px2 - 300.0) < 2.0 and absf(b2.pos.y / S - 760.0) < 12.0:
			passato_b = true
	print("  G1 B: passa x=300 dentro il corridoio (y %.1f mm): %s; x max %.1f mm, z max %.1f VPU (%.1f mm)" % [
		b2.pos.y / S, str(passato_b), xmax, zmax_b, zmax_b * MM])
	_prova("G1 mondo C++ (B): la pallina sulla rampa bassa B passa l'incrocio (x=300) e sale fino a x > 420 mm (x max %.1f mm, z max %.1f mm)" % [
		xmax, zmax_b * MM],
		passato_b and xmax > 420.0 and zmax_b * MM > 40.0)


## G2 (20/12/2026): INCROCI DI SBIECO E FRA RAMPE CURVE. E11c/E11d erano provati solo a 90° dritto: qui due tavoli
## piccoli (una rampa diritta attraversata da una di sbieco a ~29°, e una rampa curva a 4 punti attraversata da una
## diritta orizzontale), tutti e due con quote d'incrocio vicine (dislivello < 26,71 mm). Si verifica che le zone
## d'incrocio siano trovate (stessa regola di E11c), che nel mondo C++ la pallina passi dritta, e che un INNESTO
## «sempre» la porti davvero sull'altra rampa (la faccia a specchio sulla bisettrice locale, `_pezzo_muro_innesto`).
func _tavolo_sbieco() -> Dictionary:
	var tav := _tavolo_e8_basse()
	tav["rampe"] = [
		{"id": "A", "solida": false, "punti": [Vector3(300, 800, 0), Vector3(300, 200, 60)]},
		{"id": "B", "solida": false, "punti": [Vector3(120, 620, 0), Vector3(480, 420, 60)]},
	]
	return tav


func _tavolo_curva() -> Dictionary:
	var tav := _tavolo_e8_basse()
	tav["rampe"] = [
		{"id": "A", "solida": false, "punti": [Vector3(240, 820, 0), Vector3(330, 640, 20), Vector3(330, 460, 40), Vector3(240, 280, 60)]},
		{"id": "B", "solida": false, "punti": [Vector3(120, 540, 0), Vector3(480, 540, 60)]},
	]
	return tav


func _tavolo_nastro(incroci_modo: String) -> Dictionary:
	var tav := _tavolo_e8_basse()
	# il punto di mezzo a 30 mm è quello che l'editor mette (PianiRialzati: mai sotto la linea tra inizio e fine)
	tav["rampe"] = [{"id": "filo", "stile": "filo", "punti": [Vector3(320, 900, 0), Vector3(320, 560, 30), Vector3(320, 300, 60)]}]
	if incroci_modo != "":
		tav["rampe"][0]["incroci_modo"] = incroci_modo
	tav["nastri"] = [{"id": "corsia", "nome": "Corsia", "controllo": PackedVector2Array([Vector2(110, 560), Vector2(470, 560)]),
		"curvi": [false, false], "larghezze": [46.0, 46.0], "altezze": [0.0, 0.0]}]
	Incroci.applica(tav)
	return tav


## Un tiro nel mondo C++ (gravità 0) lungo una direzione: ritorna {x_min, x_max, y_min, y_max, z_max, passa_croce} e
## (se `innesto`) l'eventuale cambio strada.
func _tiro_g(js: Dictionary, partenza: Vector2, vel: Vector2, quota: float, passi: int, misura: Callable) -> Dictionary:
	var r := CaricaVPX.da_info(js, 0, true)
	var f: FisicaVPX = r.get("fisica")
	if f == null or f.mondo == null:
		return {"errore": str(r.get("errore", ""))}
	f.eventi.clear()
	var b: PallaVPX = f.nuova_pallina(Vector3(partenza.x * S, partenza.y * S, quota * S + RAGGIO),
		Vector3(vel.x * S / 100.0, vel.y * S / 100.0, 0.0))
	var out := {"x_min": 1e9, "x_max": -1e9, "y_min": 1e9, "y_max": -1e9, "z_max": -1e9}
	for t in passi:
		f.avanza_ms(1)
		var px := b.pos.x / S
		var py := b.pos.y / S
		out["x_min"] = minf(float(out["x_min"]), px)
		out["x_max"] = maxf(float(out["x_max"]), px)
		out["y_min"] = minf(float(out["y_min"]), py)
		out["y_max"] = maxf(float(out["y_max"]), py)
		out["z_max"] = maxf(float(out["z_max"]), b.pos.z * MM)
		if misura.is_valid():
			misura.call(px, py, b.pos.z * MM)
	return out


func _prove_g_sbieco_curve_nastro() -> void:
	print("\n== G2/G3: incroci di sbieco, curve, rampa-nastro ==")
	# --- sbieco: zone d'incrocio trovate (una per rampa) e passaggio dritto nel mondo C++
	var ts := _tavolo_sbieco()
	var zs: Dictionary = TraduciEditor._zone_pareti_rampe(ts)
	var zs_a: Array = zs.get("A", [])
	_prova("G2 sbieco: zona d'incrocio trovata per tutte e due le rampe (A e B, raggio 32,49 mm = mezza 19 + pallina 13,49)",
		zs_a.size() == 1 and (zs.get("B", []) as Array).size() == 1 and absf(float(zs_a[0]["raggio"]) - 32.49375) < 0.01
		and (zs_a[0]["pos"] as Vector2).distance_to(Vector2(300.0, 520.0)) < 0.1)
	var rs := _tiro_g(TraduciEditor.dati_motore(ts), Vector2(300, 860), Vector2(0, -1800), 0.0, 1000, Callable())
	print("  G2 sbieco A: x %.1f..%.1f, y min %.1f, z max %.1f mm" % [float(rs.get("x_min", 0.0)), float(rs.get("x_max", 0.0)), float(rs.get("y_min", 0.0)), float(rs.get("z_max", 0.0))])
	_prova("G2 sbieco (mondo C++): la pallina su A passa l'incrocio a (300,520) dritta (y min %.1f < 450, scarto x %.2f mm, z max %.1f mm)" % [
		float(rs.get("y_min", 0.0)), maxf(absf(float(rs.get("x_min", 0.0)) - 300.0), absf(float(rs.get("x_max", 0.0)) - 300.0)), float(rs.get("z_max", 0.0))],
		not rs.has("errore") and float(rs.get("y_min", 999.0)) < 450.0
		and absf(float(rs.get("x_min", 0.0)) - 300.0) < 0.5 and absf(float(rs.get("x_max", 0.0)) - 300.0) < 0.5)
	# --- curva: zona trovata e passaggio dritto (la rampa A curva a 4 punti, B orizzontale a y=540)
	var tc := _tavolo_curva()
	var zc: Dictionary = TraduciEditor._zone_pareti_rampe(tc)
	_prova("G2 curva: zona d'incrocio trovata per tutte e due le rampe (A curva e B, raggio 32,49 mm)",
		(zc.get("A", []) as Array).size() == 1 and (zc.get("B", []) as Array).size() == 1
		and absf(float((zc.get("A", []) as Array)[0]["raggio"]) - 32.49375) < 0.01)
	# pallina lungo B (orizzontale a y=540): passa oltre x=380 e sale sopra 40 mm
	var rc := _tiro_g(TraduciEditor.dati_motore(tc), Vector2(60, 540), Vector2(1800, 0), 0.0, 1000, Callable())
	print("  G2 curva B: x max %.1f, y %.1f..%.1f, z max %.1f mm" % [float(rc.get("x_max", 0.0)), float(rc.get("y_min", 0.0)), float(rc.get("y_max", 0.0)), float(rc.get("z_max", 0.0))])
	_prova("G2 curva (mondo C++): la pallina su B passa l'incrocio (x max %.1f > 380 mm, z max %.1f mm > 40)" % [float(rc.get("x_max", 0.0)), float(rc.get("z_max", 0.0))],
		not rc.has("errore") and float(rc.get("x_max", 0.0)) > 380.0 and float(rc.get("z_max", 0.0)) > 40.0)
	# --- innesti su incroci di sbieco e curvi, in gioco (TavoloVPX, mondo C++): «sempre» porta la pallina sull'altra rampa
	for nome in ["sbieco", "curva"]:
		var tav: Dictionary = _tavolo_sbieco() if nome == "sbieco" else _tavolo_curva()
		tav["fisica"] = {"gravita": 0.0}
		tav["incroci"] = {"A|B#0": {"modo": "unito", "devia": "sempre"}}
		Incroci.applica(tav)
		var info: Array = TraduciEditor.innesti_info(tav)
		var t: TavoloVPX = TavoloVPX.new(tav)
		add_child(t)
		for i in 4:
			await get_tree().physics_frame
		var part := Vector2(300, 780) if nome == "sbieco" else Vector2(250, 800)
		var vel := Vector2(0, -1600) if nome == "sbieco" else Vector2(700, -1400)
		var b: Pallina = t.genera_pallina(part, vel)
		t.imposta_quota_pallina(b, 3.0)
		var ev2: Array = []
		t.evento.connect(func(tipo: String, pid: String, _p: Vector2) -> void: ev2.append(tipo + ":" + pid))
		var xmax := 0.0
		var zmax := 0.0
		for i in 300:
			await get_tree().physics_frame
			if not is_instance_valid(b):
				break
			xmax = maxf(xmax, b.global_position.x)
			zmax = maxf(zmax, b.quota_vpx * MM)
		print("  G2 innesto «sempre» su incrocio %s: info sa/sb %s, ta %s, tb %s, meta %.1f mm; pallina x max %.1f mm, z max %.1f mm, eventi %s" % [
			nome, str([float(info[0]["sa"]), float(info[0]["sb"])]) if info.size() > 0 else "?",
			str(info[0]["ta"]) if info.size() > 0 else "?", str(info[0]["tb"]) if info.size() > 0 else "?",
			float(info[0]["meta_a2b"]) if info.size() > 0 else 0.0, xmax, zmax, str(ev2)])
		_prova("G2 innesto «sempre» su incrocio %s: la pallina arriva da A, viene deviata su B (x max %.1f > 420 mm sulla rampa B) ed evento incrocio" % [nome, xmax],
			info.size() == 1 and xmax > 420.0 and zmax > 30.0 and ev2.count("incrocio:A|B#0") >= 1)
		t.queue_free()
		await get_tree().physics_frame
	# --- G3 rampa-nastro (filo): nastro piatto (pareti 25 mm) attraversato da un binario a fili
	#  (a) binario basso (30 mm all'incrocio: rampa bassa solida): il nastro è CHIUSO (regola dell'editor, test_collaudo)
	var tb := _tavolo_nastro("")
	var rb := _tiro_g(TraduciEditor.dati_motore(tb), Vector2(60, 560), Vector2(1800, 0), 0.0, 700, Callable())
	print("  G3 nastro+filo basso (nastro): x max %.1f mm (deve fermarsi prima dell'incrocio a x=320), y %.1f" % [float(rb.get("x_max", 0.0)), float(rb.get("y_max", 0.0))])
	_prova("G3 nastro+filo basso: la pallina sul nastro è FERMATA prima dell'incrocio (x max %.1f < 292 mm: parete solida E8 del binario basso)" % float(rb.get("x_max", 0.0)),
		float(rb.get("x_max", 999.0)) < 292.0)
	var rf := _tiro_g(TraduciEditor.dati_motore(tb), Vector2(320, 985), Vector2(0, -1800), 0.0, 900, Callable())
	print("  G3 nastro+filo basso (filo): y min %.1f mm, z max %.1f mm" % [float(rf.get("y_min", 0.0)), float(rf.get("z_max", 0.0))])
	_prova("G3 nastro+filo basso: la pallina sul binario passa l'incrocio (y min %.1f < 500 mm, z max %.1f mm > 40)" % [float(rf.get("y_min", 0.0)), float(rf.get("z_max", 0.0))],
		float(rf.get("y_min", 999.0)) < 500.0 and float(rf.get("z_max", 0.0)) > 40.0)
	#  (b) binario «sopra» (incroci_modo = sopra: punti_gioco lo alzano a 32 mm all'incrocio): il nastro è APERTO
	var ta2 := _tavolo_nastro("sopra")
	var ra2 := _tiro_g(TraduciEditor.dati_motore(ta2), Vector2(60, 560), Vector2(1800, 0), 0.0, 700, Callable())
	print("  G3 nastro+filo sopra (nastro): x max %.1f mm (deve superare l'incrocio x=320)" % float(ra2.get("x_max", 0.0)))
	_prova("G3 nastro+filo «sopra»: la pallina sul nastro passa sotto il binario rialzato (x max %.1f > 400 mm)" % float(ra2.get("x_max", 0.0)),
		float(ra2.get("x_max", 0.0)) > 400.0)
	var rf2 := _tiro_g(TraduciEditor.dati_motore(ta2), Vector2(320, 985), Vector2(0, -1800), 0.0, 900, Callable())
	print("  G3 nastro+filo sopra (filo): y min %.1f mm, z max %.1f mm" % [float(rf2.get("y_min", 0.0)), float(rf2.get("z_max", 0.0))])
	_prova("G3 nastro+filo «sopra»: la pallina sul binario rialzato passa l'incrocio (y min %.1f < 500 mm, z max %.1f mm > 40)" % [float(rf2.get("y_min", 0.0)), float(rf2.get("z_max", 0.0))],
		float(rf2.get("y_min", 999.0)) < 500.0 and float(rf2.get("z_max", 0.0)) > 40.0)


## G5 (20/12/2026): DUE PALLINE INSIEME IN UN INCROCIO (a 90° a 60 mm, tavolo piatto).
## Misurato prima della correzione: con l'innesto «sempre» e due palline in arrivo, il muro a specchio acceso per la
## più vicina stava in mezzo all'incrocio e faceva rimbalzare indietro l'altra pallina (non «passava dritta» come
## dichiarato in E11d). Ora il muro si accende solo se l'altra pallina non sarà nella portata dello specchio mentre la
## scelta lo attraversa (`_conflitto_innesto`): se arrivano insieme nessuna delle due devia e fanno quello che fanno
## senza innesto (si urtano fra loro, fisica delle palline di VUPIICS).
func _gioco_due(innesti: Array) -> TavoloVPX:
	var tav := _tavolo_incrocio(60.0, 60.0, false)
	tav["fisica"] = {"gravita": 0.0}
	if not innesti.is_empty():
		tav["innesti"] = innesti
	var t: TavoloVPX = TavoloVPX.new(tav)
	add_child(t)
	for i in 4:
		await get_tree().physics_frame
	return t


func _due_palline(t: TavoloVPX, pa: Vector2, va: Vector2, pb: Vector2, vb: Vector2) -> Dictionary:
	var ba: Pallina = t.genera_pallina(pa, va)
	t.imposta_quota_pallina(ba, 60.0)
	var bb: Pallina = t.genera_pallina(pb, vb)
	t.imposta_quota_pallina(bb, 60.0)
	var out := {"a_x_min": 1e9, "a_x_max": -1e9, "a_y_min": 1e9, "a_y_max": -1e9,
		"b_x_min": 1e9, "b_x_max": -1e9, "b_y_min": 1e9, "b_y_max": -1e9}
	for i in 160:
		await get_tree().physics_frame
		if is_instance_valid(ba):
			out["a_x_min"] = minf(float(out["a_x_min"]), ba.global_position.x)
			out["a_x_max"] = maxf(float(out["a_x_max"]), ba.global_position.x)
			out["a_y_min"] = minf(float(out["a_y_min"]), ba.global_position.y)
			out["a_y_max"] = maxf(float(out["a_y_max"]), ba.global_position.y)
		if is_instance_valid(bb):
			out["b_x_min"] = minf(float(out["b_x_min"]), bb.global_position.x)
			out["b_x_max"] = maxf(float(out["b_x_max"]), bb.global_position.x)
			out["b_y_min"] = minf(float(out["b_y_min"]), bb.global_position.y)
			out["b_y_max"] = maxf(float(out["b_y_max"]), bb.global_position.y)
	return out


func _prove_g_due_palline() -> void:
	print("\n== G5: due palline insieme in un incrocio ==")
	# 1) senza innesto, sfalsate: B passa 67 ms prima di A; tutte e due dritte sulla propria rampa
	var t0 := await _gioco_due([])
	var r0 := await _due_palline(t0, Vector2(300, 740), Vector2(0, -1200), Vector2(180, 500), Vector2(1800, 0))
	print("  G5 senza innesto, sfalsate: A x %.0f..%.0f y min %.0f | B x max %.0f y %.0f..%.0f" % [
		float(r0["a_x_min"]), float(r0["a_x_max"]), float(r0["a_y_min"]), float(r0["b_x_max"]), float(r0["b_y_min"]), float(r0["b_y_max"])])
	_prova("G5 senza innesto, due palline sfalsate: ognuna prosegue dritta sulla sua rampa (A x 300 e y min %.0f < 214; B x max %.0f > 414 e y 500)" % [float(r0["a_y_min"]), float(r0["b_x_max"])],
		absf(float(r0["a_x_min"]) - 300.0) < 0.5 and absf(float(r0["a_x_max"]) - 300.0) < 0.5 and float(r0["a_y_min"]) < 214.0
		and float(r0["b_x_max"]) > 414.0 and absf(float(r0["b_y_min"]) - 500.0) < 0.5 and absf(float(r0["b_y_max"]) - 500.0) < 0.5)
	t0.queue_free()
	await get_tree().physics_frame
	# 2) senza innesto, insieme: si urtano nell'incrocio (fisica delle palline di VUPIICS): A finisce sulla corsia di B e
	#    B su quella di A
	var t1 := await _gioco_due([])
	var r1 := await _due_palline(t1, Vector2(300, 740), Vector2(0, -1800), Vector2(190, 500), Vector2(900, 0))
	print("  G5 senza innesto, insieme: A x %.0f..%.0f y min %.0f | B x max %.0f y %.0f..%.0f" % [
		float(r1["a_x_min"]), float(r1["a_x_max"]), float(r1["a_y_min"]), float(r1["b_x_max"]), float(r1["b_y_min"]), float(r1["b_y_max"])])
	_prova("G5 senza innesto, due palline insieme: si urtano e si scambiano le corsie (A x max %.0f > 400, B y min %.0f < 300); nessuna resta ferma nell'incrocio" % [
		float(r1["a_x_max"]), float(r1["b_y_min"])],
		float(r1["a_x_max"]) > 400.0 and float(r1["b_y_min"]) < 300.0)
	t1.queue_free()
	await get_tree().physics_frame
	# 3) innesto «alterna» (spento all'inizio), due palline sfalsate (B 1800 arriva 133 ms prima di A 1200):
	#    B passa dritta su B (stato spento → acceso), poi A arriva a zona libera e devia su B (stato acceso → spento)
	var id := "A|B#0"
	var t2 := await _gioco_due([{"id": id, "a": "A", "sa": 300.0, "b": "B", "sb": 120.0, "devia": "alterna"}])
	var ev2: Array = []
	t2.evento.connect(func(tipo: String, pid: String, _p: Vector2) -> void: ev2.append(tipo + ":" + pid))
	var r2 := await _due_palline(t2, Vector2(300, 740), Vector2(0, -1200), Vector2(180, 500), Vector2(1800, 0))
	print("  G5 innesto alterna, sfalsate: A x %.0f..%.0f y min %.0f | B x max %.0f y %.0f..%.0f | eventi %s" % [
		float(r2["a_x_min"]), float(r2["a_x_max"]), float(r2["a_y_min"]), float(r2["b_x_max"]), float(r2["b_y_min"]), float(r2["b_y_max"]), str(ev2)])
	_prova("G5 innesto alterna, due palline sfalsate: la 1a (B) passa dritta su B (x max %.0f > 414) e commuta lo stato; la 2a (A) devia su B (x max %.0f > 420)" % [
		float(r2["b_x_max"]), float(r2["a_x_max"])],
		float(r2["b_x_max"]) > 414.0 and absf(float(r2["b_y_min"]) - 500.0) < 0.5 and float(r2["a_x_max"]) > 420.0
		and ev2.count("deviatore:" + id) == 2 and ev2.count("incrocio:" + id) == 1)
	t2.queue_free()
	await get_tree().physics_frame
	# 4) innesto «sempre», due palline INSIEME: nessuna delle due devia (il muro non si accende: l'altra pallina sarebbe
	#    nella portata dello specchio) → stesso risultato del caso 2 senza innesto (si urtano fra loro)
	var t3 := await _gioco_due([{"id": id, "a": "A", "sa": 300.0, "b": "B", "sb": 120.0, "devia": "sempre"}])
	var r3 := await _due_palline(t3, Vector2(300, 740), Vector2(0, -1800), Vector2(190, 500), Vector2(900, 0))
	print("  G5 innesto sempre, insieme: A x %.0f..%.0f y min %.0f | B x max %.0f y %.0f..%.0f" % [
		float(r3["a_x_min"]), float(r3["a_x_max"]), float(r3["a_y_min"]), float(r3["b_x_max"]), float(r3["b_y_min"]), float(r3["b_y_max"])])
	var uguale := absf(float(r3["a_x_max"]) - float(r1["a_x_max"])) < 1.5 and absf(float(r3["b_y_min"]) - float(r1["b_y_min"])) < 1.5
	_prova("G5 innesto sempre, due palline insieme: nessun muro si accende (stesse traiettorie del tavolo senza innesto: A x max %.0f, B y min %.0f): niente rimbalzi all'indietro" % [
		float(r3["a_x_max"]), float(r3["b_y_min"])],
		uguale and float(r3["a_x_max"]) > 400.0 and float(r3["b_y_min"]) < 300.0)
	t3.queue_free()
	await get_tree().physics_frame
	# 5) una pallina sola con l'innesto «sempre» devia ancora (comportamento E11d invariato)
	var t4 := await _gioco_due([{"id": id, "a": "A", "sa": 300.0, "b": "B", "sb": 120.0, "devia": "sempre"}])
	var b4: Pallina = t4.genera_pallina(Vector2(300, 740), Vector2(0, -1800))
	t4.imposta_quota_pallina(b4, 60.0)
	var xmax4 := 0.0
	for i in 160:
		await get_tree().physics_frame
		if is_instance_valid(b4):
			xmax4 = maxf(xmax4, b4.global_position.x)
	print("  G5 innesto sempre, una pallina sola: x max %.1f mm (deviata su B se > 420)" % xmax4)
	_prova("G5 innesto sempre, una pallina sola: devia ancora su B (x max %.1f > 420 mm) — comportamento E11d invariato" % xmax4, xmax4 > 420.0)
	t4.queue_free()
	await get_tree().physics_frame


func _prove_innesti() -> void:
	print("\n== E11d: INNESTI (incroci comunicanti) ==")
	var tav := _tavolo_innesto("alterna")
	var pz: Array = TraduciEditor.innesti(tav)
	var muri: Array = pz.filter(func(p): return str(p.get("$type", "")) == "surface")
	var trig: Array = pz.filter(func(p): return str(p.get("$type", "")) == "trigger")
	var nomi: Array = pz.map(func(p): return str(p.get("name", "")))
	print("  traduzione innesto: pezzi %d (%s), 2 Surface + 1 Trigger: muri %d, trigger %d" % [pz.size(), str(nomi), muri.size(), trig.size()])
	var tr_ok := pz.size() == 3 and muri.size() == 2 and trig.size() == 1 \
		and nomi.has("tps_inn_0_a2b") and nomi.has("tps_inn_0_b2a") and nomi.has("tps_inn_0_trig")
	var propri_ok := true
	for m in muri:
		if bool(m.get("collidable", true)) or absf(float(m.get("elasticity", 0.0)) - 1.0) > 1e-6 \
				or absf(float(m.get("friction", 9.0))) > 1e-6 or absf(float(m.get("scatter", 9.0))) > 1e-6 \
				or absf(float(m.get("height_bottom", 0.0)) - 60.0 * S) > 0.01 \
				or absf(float(m.get("height_top", 0.0)) - (60.0 * S + 62.0)) > 0.01:
			propri_ok = false
	var tg: Dictionary = trig[0] if trig.size() == 1 else {}
	var trig_ok := int(tg.get("shape", -1)) == 4 and absf(float(tg.get("radius", 0.0)) - 21.0 * S) < 0.01 \
		and absf(float(tg.get("quota", -1.0)) - 60.0) < 0.01 and int(tg.get("hit_height", 0)) == 50
	_prova("E11d traduzione: 1 innesto → 2 Surface-deviatore (tps_inn_0_a2b/b2a) + 1 Trigger d'incrocio (tps_inn_0_trig)",
		tr_ok)
	_prova("E11d traduzione: muri Collidable falso all'avvio, Elasticity 1.0, Friction 0, Scatter 0 (riflessione a specchio), in quota 60 mm + 62 VPU di parete",
		propri_ok)
	_prova("E11d traduzione: Trigger d'incrocio cerchio (forma 4) raggio 21 mm = mezza larghezza 19 + 2, quota 60 mm", trig_ok)
	# le due facce utili stanno a r = 13,5 mm dalla bisettrice, una per lato (A→B dal lato di chi arriva da A, B→A dall'altro)
	var x0 := Vector2(300.0, 500.0)
	var nb := Vector2(1.0, 1.0).normalized()
	var facce_ok := true
	var lunghezze := []
	for m in muri:
		var segni: Array = []
		for dp in m.get("dragpoints", []):
			var c: Dictionary = dp.get("center", {})
			var p := Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0))) * MM - x0
			segni.append(p.dot(nb))
		segni.sort()
		var nome_m := str(m.get("name", ""))
		if nome_m == "tps_inn_0_a2b":
			if absf(float(segni[2]) + 13.5) > 0.02 or absf(float(segni[3]) + 13.5) > 0.02 \
					or absf(float(segni[0]) + 14.0) > 0.02 or absf(float(segni[1]) + 14.0) > 0.02:
				facce_ok = false
		elif nome_m == "tps_inn_0_b2a":
			if absf(float(segni[0]) - 13.5) > 0.02 or absf(float(segni[1]) - 13.5) > 0.02 \
					or absf(float(segni[2]) - 14.0) > 0.02 or absf(float(segni[3]) - 14.0) > 0.02:
				facce_ok = false
		# lunghezza della faccia (i due punti a |±13.5|): almeno il corridoio 19 mm / sin 45° = 26,87 mm per lato
		var faccia := []
		for dp in m.get("dragpoints", []):
			var c: Dictionary = dp.get("center", {})
			var q := Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0))) * MM
			if absf((q - x0).dot(nb) - (-13.5 if nome_m == "tps_inn_0_a2b" else 13.5)) < 0.02:
				faccia.append(q)
		if faccia.size() == 2:
			lunghezze.append(faccia[0].distance_to(faccia[1]))
		else:
			facce_ok = false
	print("  facce: distanze dalla bisettrice a ±13,5 mm (spessore 0,5 mm verso l'esterno), lunghezze %s mm (corridoio 19/sin45×2 = 53,74)" % str(lunghezze))
	var lung_ok := lunghezze.size() == 2 and float(lunghezze[0]) > 53.7 and float(lunghezze[1]) > 53.7
	_prova("E11d traduzione: le due facce utili stanno a ±13,5 mm dalla bisettrice (una per senso) e coprono il corridoio (> 53,74 mm)",
		facce_ok and lung_ok)
	var el: Array = (TraduciEditor.dati_motore(tav).get("elementi", []) as Array)
	var el_muri := el.filter(func(e): return str(e.get("nome", "")).begins_with("tps_inn_0_") and str(e.get("tipo", "")) == "superficie")
	var el_trig := el.filter(func(e): return str(e.get("nome", "")) == "tps_inn_0_trig" and str(e.get("tipo", "")) == "sensore")
	var forme_inn := TraduciEditor.forme(tav).filter(func(f): return str(f.get("parte", "")).begins_with("tps_inn_0_"))
	var sc := TraduciEditor.scena_script(tav)
	var sc_nomi: Array = (sc.get("pezzi", []) as Array).map(func(p): return str(p.get("nome", "")))
	print("  traduzione innesto: elementi superficie %d, sensore %d; forme %d; scena script nomi %s" % [
		el_muri.size(), el_trig.size(), forme_inn.size(), str(nomi.filter(func(n): return sc_nomi.has(n)))])
	_prova("E11d traduzione: elementi (2 superficie Collidable falso + 1 sensore), forme d'urto e scena_script contengono i pezzi dell'innesto",
		el_muri.size() == 2 and el_trig.size() == 1 and forme_inn.size() > 0
		and bool((el_muri[0].get("proprieta", {}) as Dictionary).get("Collidable", true)) == false
		and int((el_trig[0].get("proprieta", {}) as Dictionary).get("TriggerShape", -1)) == 4
		and sc_nomi.has("tps_inn_0_a2b") and sc_nomi.has("tps_inn_0_trig"))
	# tavolo SENZA innesto (modo «stesso»): traduzione identica a prima (nessun pezzo tps_inn_, stessi numeri)
	var base := _tavolo_incrocio(60.0, 60.0, false)
	base["fisica"] = {"gravita": 0.0}
	var senza := _tavolo_innesto("mai", 60.0, false)
	var forme_inn_senza := TraduciEditor.forme(senza).filter(func(f): return str(f.get("parte", "")).begins_with("tps_inn_"))
	var uguali := JSON.stringify(TraduciEditor.dati_motore(base)) == JSON.stringify(TraduciEditor.dati_motore(senza))
	_prova("E11d: tavolo SENZA innesto (modo «stesso») → nessun pezzo tps_inn_ e dati al motore IDENTICI a prima",
		forme_inn_senza.is_empty() and TraduciEditor.innesti(senza).is_empty() and uguali)

	# ---------------- in gioco (TavoloVPX, mondo C++ vero)
	var id := "A|B#0"
	# 0) mondo C++ vero
	var t0 := await _gioco_innesto("mai")
	var mondo_cpp := t0.fisica != null and t0.fisica.mondo != null
	print("  motore in gioco: %s" % t0.descrizione_motore())
	_prova("E11d in gioco: il mondo C++ è quello vero (fisica.mondo != null) e l'innesto è preparato (2 muri spenti + Trigger)",
		mondo_cpp and t0._innesti_vpx.has(id) and bool(t0._innesti_vpx[id].get("a2b_on", true)) == false
		and bool(t0._innesti_vpx[id].get("b2a_on", true)) == false, t0.descrizione_motore())
	# 1) «mai»: resta su A (e da B resta su B)
	var ev: Array = []
	t0.evento.connect(func(tipo: String, pid: String, _p: Vector2) -> void: ev.append(tipo + ":" + pid))
	ev.clear()
	var b: Pallina = _lancia_innesto(t0, "A")
	var r := await _segui_innesto(b, "A")
	print("  mai da A: fine A %s, su B %s, caduta %s, frame %d, eventi %s" % [str(r["fine_a"]), str(r["su_b"]), str(r["caduta"]), int(r["frame"]), str(ev)])
	_prova("E11d mai (da A): resta sulla rampa A fino in fondo (non passa su B), nessun evento incrocio",
		bool(r["fine_a"]) and not bool(r["su_b"]) and not ev.has("incrocio:" + id))
	await _pulisci(t0)
	ev.clear()
	b = _lancia_innesto(t0, "B")
	r = await _segui_innesto(b, "B")
	print("  mai da B: fine B %s, su A %s, caduta %s, frame %d" % [str(r["fine_b"]), str(r["su_a"]), str(r["caduta"]), int(r["frame"])])
	_prova("E11d mai (da B): resta sulla rampa B fino in fondo (simmetrico)", bool(r["fine_b"]) and not bool(r["su_a"]))
	t0.queue_free()
	await get_tree().physics_frame

	# 2) «sempre»: da A passa su B e la percorre fino in fondo; da B passa su A (simmetrico)
	var t1 := await _gioco_innesto("sempre")
	ev.clear()
	t1.evento.connect(func(tipo: String, pid: String, _p: Vector2) -> void: ev.append(tipo + ":" + pid))
	b = _lancia_innesto(t1, "A")
	r = await _segui_innesto(b, "A")
	print("  sempre da A: su B %s, fine B %s (frame %d), fine A %s, caduta %s, quota su B %.2f..%.2f VPU (pavimento+pallina %.2f), eventi %s" % [
		str(r["su_b"]), str(r["fine_b"]), int(r["frame"]), str(r["fine_a"]), str(r["caduta"]),
		float(r["z_target_min"]), float(r["z_target_max"]), float(r["z0"]), str(ev)])
	var z_ok := float(r["z_target_min"]) > float(r["z0"]) - 2.0 and float(r["z_target_max"]) < float(r["z0"]) + 2.0
	_prova("E11d sempre (da A): passa sulla rampa B, la percorre fino in fondo alla stessa quota (niente scalino: quota %.2f..%.2f VPU su %.2f) ed evento incrocio" % [
		float(r["z_target_min"]), float(r["z_target_max"]), float(r["z0"])],
		bool(r["su_b"]) and bool(r["fine_b"]) and not bool(r["fine_a"]) and not bool(r["caduta"]) and z_ok
		and ev.count("incrocio:" + id) == 1)
	await _pulisci(t1)
	ev.clear()
	b = _lancia_innesto(t1, "B")
	r = await _segui_innesto(b, "B")
	print("  sempre da B: su A %s, fine A %s (frame %d), fine B %s, caduta %s, quota su A %.2f..%.2f VPU, eventi %s" % [
		str(r["su_a"]), str(r["fine_a"]), int(r["frame"]), str(r["fine_b"]), str(r["caduta"]),
		float(r["z_target_min"]), float(r["z_target_max"]), str(ev)])
	var z_ok_b := float(r["z_target_min"]) > float(r["z0"]) - 2.0 and float(r["z_target_max"]) < float(r["z0"]) + 2.0
	_prova("E11d sempre (da B): passa sulla rampa A e la percorre fino in fondo (simmetrico), evento incrocio",
		bool(r["su_a"]) and bool(r["fine_a"]) and not bool(r["caduta"]) and z_ok_b and ev.count("incrocio:" + id) == 1)
	t1.queue_free()
	await get_tree().physics_frame

	# 3) «alterna»: 1a pallina resta su A, 2a passa su B; stato commutato a ogni passaggio (evento deviatore)
	var t2 := await _gioco_innesto("alterna")
	ev.clear()
	t2.evento.connect(func(tipo: String, pid: String, _p: Vector2) -> void: ev.append(tipo + ":" + pid))
	b = _lancia_innesto(t2, "A")
	r = await _segui_innesto(b, "A")
	var st1 := bool(t2.deviatori.get(id, false))
	print("  alterna 1a (A): fine A %s, su B %s, stato dopo %s, eventi %s" % [str(r["fine_a"]), str(r["su_b"]), str(st1), str(ev)])
	_prova("E11d alterna (1a da A): resta su A, lo stato commuta (deviatore) e nessun incrocio",
		bool(r["fine_a"]) and not bool(r["su_b"]) and st1 and ev.has("deviatore:" + id) and not ev.has("incrocio:" + id))
	await _pulisci(t2)
	ev.clear()
	b = _lancia_innesto(t2, "A")
	r = await _segui_innesto(b, "A")
	var st2 := bool(t2.deviatori.get(id, false))
	print("  alterna 2a (A): su B %s, fine B %s (frame %d), stato dopo %s, quota su B %.2f..%.2f, eventi %s" % [
		str(r["su_b"]), str(r["fine_b"]), int(r["frame"]), str(st2), float(r["z_target_min"]), float(r["z_target_max"]), str(ev)])
	_prova("E11d alterna (2a da A): passa sulla rampa B fino in fondo, lo stato torna spento e arriva l'evento incrocio",
		bool(r["su_b"]) and bool(r["fine_b"]) and not st2 and ev.has("deviatore:" + id) and ev.count("incrocio:" + id) == 1)
	await _pulisci(t2)
	ev.clear()
	b = _lancia_innesto(t2, "A")
	r = await _segui_innesto(b, "A")
	print("  alterna 3a (A): fine A %s, su B %s" % [str(r["fine_a"]), str(r["su_b"])])
	_prova("E11d alterna (3a da A): torna a restare su A", bool(r["fine_a"]) and not bool(r["su_b"]))
	t2.queue_free()
	await get_tree().physics_frame

	# 4) «alterna» da B (simmetrico): 1a resta su B, 2a passa su A
	var t3 := await _gioco_innesto("alterna")
	ev.clear()
	t3.evento.connect(func(tipo: String, pid: String, _p: Vector2) -> void: ev.append(tipo + ":" + pid))
	b = _lancia_innesto(t3, "B")
	r = await _segui_innesto(b, "B")
	var sb1 := bool(t3.deviatori.get(id, false))
	print("  alterna 1a (B): fine B %s, su A %s, stato dopo %s, eventi %s" % [str(r["fine_b"]), str(r["su_a"]), str(sb1), str(ev)])
	_prova("E11d alterna da B (1a): resta su B e commuta lo stato",
		bool(r["fine_b"]) and not bool(r["su_a"]) and sb1 and ev.has("deviatore:" + id))
	await _pulisci(t3)
	ev.clear()
	b = _lancia_innesto(t3, "B")
	r = await _segui_innesto(b, "B")
	var sb2 := bool(t3.deviatori.get(id, false))
	print("  alterna 2a (B): su A %s, fine A %s (frame %d), stato dopo %s, quota su A %.2f..%.2f, eventi %s" % [
		str(r["su_a"]), str(r["fine_a"]), int(r["frame"]), str(sb2), float(r["z_target_min"]), float(r["z_target_max"]), str(ev)])
	_prova("E11d alterna da B (2a): passa sulla rampa A fino in fondo, stato spento, evento incrocio",
		bool(r["su_a"]) and bool(r["fine_a"]) and not sb2 and ev.count("incrocio:" + id) == 1)
	t3.queue_free()
	await get_tree().physics_frame

	# 5) «comandato»: ubbidisce a imposta_deviatore (stato iniziale spento → resta su A; acceso → passa su B)
	var t4 := await _gioco_innesto("comandato")
	ev.clear()
	t4.evento.connect(func(tipo: String, pid: String, _p: Vector2) -> void: ev.append(tipo + ":" + pid))
	b = _lancia_innesto(t4, "A")
	r = await _segui_innesto(b, "A")
	print("  comandato spento da A: fine A %s, su B %s, eventi %s" % [str(r["fine_a"]), str(r["su_b"]), str(ev)])
	_prova("E11d comandato (spento): la pallina resta su A", bool(r["fine_a"]) and not bool(r["su_b"]))
	await _pulisci(t4)
	ev.clear()
	t4.imposta_deviatore(id, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var acceso := bool(t4.deviatori.get(id, false))
	b = _lancia_innesto(t4, "A")
	r = await _segui_innesto(b, "A")
	print("  comandato acceso da A: stato %s, su B %s, fine B %s, quota su B %.2f..%.2f, eventi %s" % [
		str(acceso), str(r["su_b"]), str(r["fine_b"]), float(r["z_target_min"]), float(r["z_target_max"]), str(ev)])
	_prova("E11d comandato: imposta_deviatore(true) → evento deviatore e la pallina passa su B fino in fondo (evento incrocio)",
		acceso and ev.has("deviatore:" + id) and bool(r["su_b"]) and bool(r["fine_b"]) and ev.count("incrocio:" + id) == 1)
	await _pulisci(t4)
	ev.clear()
	t4.imposta_deviatore(id, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	b = _lancia_innesto(t4, "A")
	r = await _segui_innesto(b, "A")
	print("  comandato spento di nuovo da A: fine A %s, su B %s, stato %s" % [str(r["fine_a"]), str(r["su_b"]), str(t4.deviatori.get(id, true))])
	_prova("E11d comandato: imposta_deviatore(false) → resta su A",
		bool(r["fine_a"]) and not bool(r["su_b"]) and not bool(t4.deviatori.get(id, true)))
	t4.queue_free()
	await get_tree().physics_frame

	# 6) «nessun cambio di Collidable mentre la pallina è nella zona»: pallina ferma nella zona d'incrocio, poi si comanda
	#    l'accensione del deviatore: i muri restano spenti finché la zona è occupata; appena libera, il muro si accende.
	var t5 := await _gioco_innesto("comandato")
	ev.clear()
	t5.evento.connect(func(tipo: String, pid: String, _p: Vector2) -> void: ev.append(tipo + ":" + pid))
	var ferma: Pallina = t5.genera_pallina(Vector2(330.0, 500.0), Vector2.ZERO)
	t5.imposta_quota_pallina(ferma, 60.0)
	for i in 3:
		await get_tree().physics_frame
	var p_ferma := ferma.global_position
	t5.imposta_deviatore(id, true)
	for i in 3:
		await get_tree().physics_frame
	var muri_durante := [bool(t5._innesti_vpx[id].get("a2b_on", true)), bool(t5._innesti_vpx[id].get("b2a_on", true))]
	var p_dopo := ferma.global_position
	print("  zona occupata: pallina ferma a (%.1f, %.1f) mm (prima %.1f, %.1f), muri accesi durante %s, stato %s" % [
		p_dopo.x, p_dopo.y, p_ferma.x, p_ferma.y, str(muri_durante), str(t5.deviatori.get(id, true))])
	_prova("E11d zona occupata: imposta_deviatore(true) con una pallina nella zona d'incrocio NON accende i muri (restano spenti) e non sposta la pallina",
		not bool(muri_durante[0]) and not bool(muri_durante[1])
		and p_dopo.distance_to(p_ferma) < 0.2 and bool(t5.deviatori.get(id, true)))
	await _pulisci(t5)
	ev.clear()
	b = _lancia_innesto(t5, "A")
	r = await _segui_innesto(b, "A")
	print("  zona libera poi da A: su B %s, fine B %s, quota su B %.2f..%.2f, eventi %s" % [
		str(r["su_b"]), str(r["fine_b"]), float(r["z_target_min"]), float(r["z_target_max"]), str(ev)])
	_prova("E11d zona occupata: appena la zona è libera il muro si accende e la pallina che arriva passa su B fino in fondo",
		bool(r["su_b"]) and bool(r["fine_b"]) and ev.count("incrocio:" + id) == 1)
	t5.queue_free()
	await get_tree().physics_frame

	# 7) «alterna»: lo stato cambia MENTRE la pallina è nella zona (al passaggio) ma il muro resta acceso finché non
	#    l'ha lasciata: la 2a pallina (stato acceso prima del passaggio) arriva in fondo su B.
	#    (già misurato al punto 3: qui si verifica esplicitamente la sequenza degli eventi e lo stato)
	var t6 := await _gioco_innesto("alterna")
	ev.clear()
	t6.evento.connect(func(tipo: String, pid: String, _p: Vector2) -> void: ev.append(tipo + ":" + pid))
	b = _lancia_innesto(t6, "A")
	await _segui_innesto(b, "A")
	await _pulisci(t6)
	ev.clear()
	b = _lancia_innesto(t6, "A")
	# appena arriva l'evento deviatore (stato commutato a spento) la pallina è nella zona: il muro deve essere ancora acceso
	var visto_dev := false
	var muri_al_dev := []
	var fine_b2 := false
	for i in 300:
		await get_tree().physics_frame
		if not visto_dev and ev.has("deviatore:" + id):
			visto_dev = true
			muri_al_dev = [bool(t6._innesti_vpx[id].get("a2b_on", false)), bool(t6._innesti_vpx[id].get("b2a_on", false))]
		if is_instance_valid(b):
			var p := b.global_position
			if absf(b.quota_vpx - (60.0 / MM + RAGGIO)) < 1.5 and p.x >= 414.0 and absf(p.y - 500.0) < 40.0:
				fine_b2 = true
				break
	print("  alterna stato commutato al passaggio: evento deviatore visto %s, muri in quel momento %s, 2a pallina fino in fondo su B %s" % [
		str(visto_dev), str(muri_al_dev), str(fine_b2)])
	_prova("E11d zona occupata: al passaggio di «alterna» lo stato commuta (deviatore) ma il muro resta acceso finché la pallina è nella zona (2a pallina arriva in fondo su B)",
		visto_dev and bool(muri_al_dev[0]) and fine_b2)
	t6.queue_free()
	await get_tree().physics_frame

	# 8) incrocio NON innesto (modo «stesso»): la pallina prosegue dritta su A (comportamento E11c invariato)
	var t7 := await _gioco_innesto("mai", 60.0, false)
	b = _lancia_innesto(t7, "A")
	r = await _segui_innesto(b, "A")
	print("  senza innesto (modo stesso) da A: fine A %s, su B %s, caduta %s; pezzi innesto nel gioco %d" % [
		str(r["fine_a"]), str(r["su_b"]), str(r["caduta"]), t7._innesti_vpx.size()])
	_prova("E11d incrocio NON innesto (modo «stesso»): nessun pezzo innesto e la pallina prosegue dritta su A",
		bool(r["fine_a"]) and not bool(r["su_b"]) and not bool(r["caduta"]) and t7._innesti_vpx.is_empty())
	t7.queue_free()
	await get_tree().physics_frame

	# 9) quote entro 8 mm: innesto con B più alta di A di 4 mm e di 8 mm (il limite dell'editor: `|za - zb| <= 8 mm`).
	#    La pallina passa su B, la percorre tutta (fino a x >= 405 su 420) e la sua quota resta entro 8 mm da quella
	#    del pavimento di B: nessun scalino la ferma. (In VPX le rampe sono triangoli senza spessore e in 10.8 il
	#    contatto di riposo non espelle una pallina infossata: con un dislivello la pallina corre sul pavimento più
	#    basso, cioè infossata di quanto è il dislivello, e i giunti del bordo della rampa alta sono stati tolti
	#    nell'altro corridoio per non scalciarla.)
	for delta in [4.0, 8.0]:
		var t8 := await _gioco_innesto("sempre", 60.0 + float(delta))
		var ev8: Array = []
		t8.evento.connect(func(tipo: String, pid: String, _p: Vector2) -> void: ev8.append(tipo + ":" + pid))
		b = _lancia_innesto(t8, "A")
		r = await _segui_innesto(b, "A", 60.0)
		var z_b: float = (60.0 + float(delta)) / MM + RAGGIO
		var z_medio := (float(r["zb_min"]) + float(r["zb_max"])) * 0.5
		var scarto_mm := absf(z_medio - z_b) * MM
		print("  dislivello %.0f mm (B a %.0f mm): su B %s, x max su B %.1f mm, quota su B %.2f..%.2f VPU (pavimento B %.2f), scarto %.2f mm, eventi %s" % [
			float(delta), 60.0 + float(delta), str(r["su_b"]), float(r["xmax_b"]), float(r["zb_min"]), float(r["zb_max"]),
			z_b, scarto_mm, str(ev8)])
		_prova("E11d quote entro 8 mm (B %.0f mm sopra A): la pallina passa su B, la percorre fino al tratto finale (x %.1f mm su 420) con quota entro 8 mm dal pavimento di B (scarto %.2f mm), nessun scalino che la ferma" % [
			float(delta), float(r["xmax_b"]), scarto_mm],
			bool(r["su_b"]) and float(r["xmax_b"]) >= 405.0 and scarto_mm <= 8.0 and ev8.count("incrocio:" + id) == 1)
		t8.queue_free()
		await get_tree().physics_frame
