# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA G2c (18/12/2026): animazioni di VUPIICS (Bumper::UpdateAnimation/UpdateSkirt, Trigger::UpdateAnimation) nel
## motore C++ di TPS, su un tavolo minimo costruito qui (niente tavoli di terzi): anello del bumper (ringSpeed fino a
## -limit, poi 0), gonna del bumper (cos·5, sin·5 col segno giusto, 0 dopo 161 ms), offset del trigger (fino a
## -GetAnimLimit, poi 0 all'unhit). Avvio: godot --headless --path . res://tests/test_animazioni_vpx.tscn
extends Node

const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _vicino(a: float, b: float, eps := 1.0e-3) -> bool:
	return absf(a - b) <= eps


func _ready() -> void:
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		print("FALLITO  classe nativa MotoreVPX assente")
		get_tree().quit(1)
		return
	FisicaVPX.solo_gdscript = false
	var js := {
		"fisica": {
			"gravita": [0.0, 0.0, 0.0],
			"bumper": [
				{"parte": "B", "forza": 0.0, "soglia": 1.0, "dispersione_gradi": 0.0},
				{"parte": "B2", "forza": 0.0, "soglia": 1.0, "dispersione_gradi": 0.0},
			],
		},
		"tavolo": {"bordi": [0, 0, 1400, 2000]},
		"urti_tutti": [
			{"tipo": "cerchio", "parte": "B", "p": [500, 1000, 30], "box": [470, 970, 0, 530, 1030, 50], "elasticita": 0.3},
			{"tipo": "cerchio", "parte": "B2", "p": [500, 1400, 30], "box": [470, 1370, 0, 530, 1430, 50], "elasticita": 0.3},
			{"tipo": "sensore", "parte": "S", "p": [300, 1500, 40], "box": [260, 1460, 0, 340, 1540, 50]},
		],
		"elementi": [
			{"tipo": "bumper", "nome": "B", "proprieta": {"X": 500.0, "Y": 1000.0, "Radius": 30.0, "HeightScale": 65.0,
				"RingSpeed": 0.5, "RingDropOffset": 10.0, "EnableSkirtAnimation": true}},
			{"tipo": "bumper", "nome": "B2", "proprieta": {"X": 500.0, "Y": 1400.0, "Radius": 30.0, "HeightScale": 40.0,
				"RingSpeed": 1.0, "RingDropOffset": 10.0, "EnableSkirtAnimation": true}},
			{"tipo": "sensore", "nome": "S", "proprieta": {"X": 300.0, "Y": 1500.0, "Radius": 40.0, "AnimSpeed": 2.0,
				"TriggerShape": 4}},
		],
	}
	var r: Dictionary = CaricaVPX.da_info(js)
	var f: FisicaVPX = r["fisica"]
	_prova("tavolo minimo tutto nel motore C++ (mondo != null)", f != null and f.mondo != null, str(f.perche_gdscript) if f != null else "fisica null")
	if f == null or f.mondo == null:
		_fine()
		return
	var m = f.mondo
	var idb := _pid(f, "B")
	var idb2 := _pid(f, "B2")
	var ids := _pid(f, "S")
	_prova("parti nel motore C++: bumper B=%d, B2=%d, sensore S=%d" % [idb, idb2, ids], idb >= 0 and idb2 >= 0 and ids >= 0)

	# --- animazione iniziale di VUPIICS: BumperHitCircle nasce con m_bumperanim_hitEvent = m_d.m_hitEvent (true) ---
	# B: limit = RingDropOffset 10 + HeightScale 65 * 0.5 = 42.5, RingSpeed 0.5, 85 ms -> -42.5
	# B2: limit = 10 + 40 * 0.5 = 30, RingSpeed 1.0, 85 ms -> -30 (fermato al limite)
	m.anima_fotogramma(85.0)
	var a1: PackedFloat32Array = m.anim_bumper(idb)
	var a2: PackedFloat32Array = m.anim_bumper(idb2)
	_prova("anello bumper: dopo 85 ms al primo giro B = -42.5 (limit 10 + 65*0.5), B2 = -30 (limit 10 + 40*0.5)",
		a1.size() == 3 and a2.size() == 3 and _vicino(a1[0], -42.5) and _vicino(a2[0], -30.0), "B=%s B2=%s" % [str(a1), str(a2)])
	m.anima_fotogramma(85.0)
	a1 = m.anim_bumper(idb)
	var g1: PackedFloat32Array = m.anim_bumper(idb)
	_prova("anello bumper: al primo giro risale a 0 e la gonna torna (0, 0) dopo piu' di 160 ms (B=%s gonna=%s)" % [
		str(a1[0]), str(Vector2(g1[1], g1[2]))],
		_vicino(a1[0], 0.0) and _vicino(g1[1], 0.0) and _vicino(g1[2], 0.0))

	# --- anello del bumper B: colpo da destra, discesa con RingSpeed 0.5 per ms fino a -limit, poi risalita a 0 ---
	var b := f.nuova_pallina(Vector3(560, 1000, 25), Vector3(-10, 0, 0), 10.0, 1.0)
	var colpito := false
	for _i in 200:
		f.eventi.clear()
		f.avanza_ms(1)
		if f.eventi.any(func(e): return e[0] == "colpito" and e[1] == "B"):
			colpito = true
			break
	_prova("pallina che colpisce il bumper B (evento colpito:B)", colpito, str(f.eventi))
	# anima_fotogramma con ms = 0 non fa nulla (player.cpp 2774: if (diff_time_msec > 0.f))
	m.anima_fotogramma(0.0)
	var z0: PackedFloat32Array = m.anim_bumper(idb)
	_prova("anima_fotogramma(0) non muove niente (anello ancora 0)", _vicino(z0[0], 0.0), str(z0))
	m.anima_fotogramma(1.0)
	a1 = m.anim_bumper(idb)
	_prova("anello bumper colpito: dopo 1 ms a RingSpeed 0.5 = -0.5", _vicino(a1[0], -0.5), str(a1[0]))
	var g: PackedFloat32Array = m.anim_bumper(idb)
	# gonna: colpo da destra (hitx > centro.x), stesso y del centro: dx > 0, dy = 0.000001 -> atan ~ 90°,
	# rotx = cos(90°)*5 ~ 0, roty = sin(90°)*5 = +5 (m_vCenter.x > hitx e' falso: segno +)
	_prova("gonna bumper colpito da destra: (cos*5, sin*5) = (~0, +5) -> (%.6f, %.6f)" % [g[1], g[2]],
		_vicino(g[1], 0.0) and _vicino(g[2], 5.0))
	m.anima_fotogramma(159.0)
	var g160: PackedFloat32Array = m.anim_bumper(idb)
	_prova("gonna bumper: dopo 160 ms e' ancora inclinata (%.3f, %.3f)" % [g160[1], g160[2]],
		_vicino(g160[1], 0.0) and _vicino(g160[2], 5.0))
	m.anima_fotogramma(1.0)
	var g161: PackedFloat32Array = m.anim_bumper(idb)
	_prova("gonna bumper: dopo 161 ms torna (0, 0) (%.6f, %.6f)" % [g161[1], g161[2]], _vicino(g161[1], 0.0) and _vicino(g161[2], 0.0))
	_prova("anello bumper: dopo 159+1 ms e' al limite -42.5 e risale (%.4f)" % g161[0], _vicino(g161[0], -42.0))
	m.anima_fotogramma(10.0)
	var a_r: PackedFloat32Array = m.anim_bumper(idb)
	_prova("anello bumper: in risalita a RingSpeed 0.5, dopo 10 ms = -37.0 (%.4f)" % a_r[0], _vicino(a_r[0], -37.0))
	m.anima_fotogramma(80.0)
	a_r = m.anim_bumper(idb)
	_prova("anello bumper: risalito a 0 e fermo (%.4f)" % a_r[0], _vicino(a_r[0], 0.0))
	m.anima_fotogramma(10.0)
	a_r = m.anim_bumper(idb)
	_prova("anello bumper: resta 0 dopo il ciclo (%.4f)" % a_r[0], _vicino(a_r[0], 0.0))
	f.togli_pallina(b)

	# --- gonna del bumper B2: colpo da sinistra (hitx < centro.x) -> roty = -5 ---
	var b2 := f.nuova_pallina(Vector3(440, 1400, 25), Vector3(10, 0, 0), 10.0, 1.0)
	var colpito2 := false
	for _i in 200:
		f.eventi.clear()
		f.avanza_ms(1)
		if f.eventi.any(func(e): return e[0] == "colpito" and e[1] == "B2"):
			colpito2 = true
			break
	_prova("pallina che colpisce il bumper B2 (evento colpito:B2)", colpito2, str(f.eventi))
	m.anima_fotogramma(1.0)
	var g2: PackedFloat32Array = m.anim_bumper(idb2)
	_prova("gonna bumper B2 colpito da sinistra: (cos*5, sin*5) = (~0, -5), anello -1.0 (RingSpeed 1) -> gonna (%.6f, %.6f) anello %.4f" % [
		g2[1], g2[2], g2[0]],
		_vicino(g2[1], 0.0) and _vicino(g2[2], -5.0) and _vicino(g2[0], -1.0))
	m.anima_fotogramma(100.0)
	var g2b: PackedFloat32Array = m.anim_bumper(idb2)
	_prova("anello B2 fermato al limite -30 (%.4f)" % g2b[0], _vicino(g2b[0], -30.0))
	m.anima_fotogramma(60.0)
	var g2c: PackedFloat32Array = m.anim_bumper(idb2)
	_prova("B2: gonna a (0,0) dopo 161 ms e anello a 0 (%.4f, gonna %.4f, %.4f)" % [g2c[0], g2c[1], g2c[2]],
		_vicino(g2c[0], 0.0) and _vicino(g2c[1], 0.0) and _vicino(g2c[2], 0.0))
	f.togli_pallina(b2)

	# --- trigger S: TriggerButton (shape 4) raggio 40 -> GetAnimLimit = 40 * 1/10 = 4, AnimSpeed 2 ---
	var bs := f.nuova_pallina(Vector3(200, 1500, 25), Vector3(10, 0, 0), 10.0, 1.0)
	var entrato := false
	for _i in 200:
		f.eventi.clear()
		f.avanza_ms(1)
		if f.eventi.any(func(e): return e[0] == "entra" and e[1] == "S"):
			entrato = true
			break
	_prova("pallina che entra nel sensore S (evento entra:S)", entrato, str(f.eventi))
	m.anima_fotogramma(0.0)
	_prova("trigger: anima_fotogramma(0) non muove l'offset", _vicino(float(m.anim_trigger(ids)), 0.0))
	m.anima_fotogramma(1.0)
	var o1: float = float(m.anim_trigger(ids))
	_prova("trigger colpito: offset scende con AnimSpeed 2 per ms = -2 dopo 1 ms (%.4f)" % o1, _vicino(o1, -2.0))
	m.anima_fotogramma(1.0)
	var o2: float = float(m.anim_trigger(ids))
	_prova("trigger colpito: si ferma a -GetAnimLimit = -4 (%.4f)" % o2, _vicino(o2, -4.0))
	m.anima_fotogramma(5.0)
	var o3: float = float(m.anim_trigger(ids))
	_prova("trigger: resta a -4 mentre e' premuto (%.4f)" % o3, _vicino(o3, -4.0))
	var uscito := false
	for _i in 200:
		f.eventi.clear()
		f.avanza_ms(1)
		if f.eventi.any(func(e): return e[0] == "esce" and e[1] == "S"):
			uscito = true
			break
	_prova("pallina che esce dal sensore S (evento esce:S)", uscito, str(f.eventi))
	m.anima_fotogramma(1.0)
	var o4: float = float(m.anim_trigger(ids))
	_prova("trigger all'unhit: riparte da +animLimit e torna a 0 nel fotogramma (VUPIICS trigger.cpp 312-345) = %.4f" % o4, _vicino(o4, 0.0))

	# --- letture di parti sbagliate ---
	_prova("anim_bumper su un sensore = elenco vuoto", m.anim_bumper(ids).is_empty())
	_prova("anim_trigger su un bumper = NAN", is_nan(float(m.anim_trigger(idb))))
	_fine()


static func _pid(f: FisicaVPX, nome: String) -> int:
	for pid in f._parti_per_nome.get(nome.to_lower(), []):
		return int(pid)
	return -1


func _fine() -> void:
	print("==== ANIMAZIONI_VPX: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
