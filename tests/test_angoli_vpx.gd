# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI S3c (17/12/2026): gradi → radianti come VPX (ANGTORAD di VUPIICS src/core/def.h 403).
## `#define ANGTORAD(x) ((x) * (float)(M_PI/180.0))`: due float32 moltiplicati e arrotondati a float32.
## I numeri attesi qui sotto NON vengono da Godot: sono calcolati in Python con struct.pack('f') (arrotondamento
## float32 corretto) da c = f32(M_PI/180.0) = 0.01745329238474369 (0x3c8efa35) e r = f32(f32(gradi) * c).
## Avvio: godot --headless --path . res://tests/test_angoli_vpx.tscn
extends Node

const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")
const P = preload("res://addons/themelooh_pinball_studio/motore_vpx/pezzi_vpx.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


## I 4 byte IEEE-754 in precisione singola di un numero (come float del C++)
func _bit32(x: float) -> int:
	return PackedFloat32Array([x]).to_byte_array().decode_u32(0)


func _bit_v2(componente: float) -> int:
	return _bit32(componente)


func _ready() -> void:
	await get_tree().process_frame

	# ---- f32: il valore in precisione singola ----
	_prova("f32(0.1) = 0x3dcccccd", _bit32(U.f32(0.1)) == 0x3dcccccd, "0x%08x" % _bit32(U.f32(0.1)))
	_prova("f32(3.5604715347290039) resta 0x4063dec4", _bit32(U.f32(3.5604715347290039)) == 0x4063dec4,
		"0x%08x" % _bit32(U.f32(3.5604715347290039)))

	# ---- ANGTORAD: i valori chiesti dal compito (bit per bit) ----
	# 204° → VPX 3.56047153 (0x4063dec4); deg_to_rad in doppia arrotondato a float dà 0x4063dec5 (3.56047177)
	var a204: float = U.angtorad(204.0)
	_prova("angtorad(204) = 3,56047153 (0x4063dec4)", _bit32(a204) == 0x4063dec4, "0x%08x = %.9f" % [_bit32(a204), a204])
	_prova("angtorad(204) in byte = c4 de 63 40",
		PackedFloat32Array([a204]).to_byte_array() == PackedByteArray([0xc4, 0xde, 0x63, 0x40]),
		str(PackedFloat32Array([a204]).to_byte_array()))
	var a121: float = U.angtorad(121.0)
	_prova("angtorad(121) = 0x40072886", _bit32(a121) == 0x40072886, "0x%08x = %.9f" % [_bit32(a121), a121])
	var a70: float = U.angtorad(70.0)
	_prova("angtorad(70) = 0x3f9c61aa", _bit32(a70) == 0x3f9c61aa, "0x%08x = %.9f" % [_bit32(a70), a70])
	var am45: float = U.angtorad(-45.0)
	_prova("angtorad(-45) = 0xbf490fdb", _bit32(am45) == 0xbf490fdb, "0x%08x = %.9f" % [_bit32(am45), am45])
	var a0: float = U.angtorad(0.0)
	_prova("angtorad(0) = 0x00000000", PackedFloat32Array([a0]).to_byte_array() == PackedByteArray([0, 0, 0, 0]),
		"0x%08x" % _bit32(a0))
	# altri valori d'uso: 90° (apertura del cancelletto), 6° (angolo di smorzamento della paletta)
	_prova("angtorad(90) = 0x3fc90fdb", _bit32(U.angtorad(90.0)) == 0x3fc90fdb, "0x%08x" % _bit32(U.angtorad(90.0)))
	_prova("angtorad(6) = 0x3dd67750", _bit32(U.angtorad(6.0)) == 0x3dd67750, "0x%08x" % _bit32(U.angtorad(6.0)))
	_prova("angtorad(5) = 0x3db2b8c2", _bit32(U.angtorad(5.0)) == 0x3db2b8c2, "0x%08x" % _bit32(U.angtorad(5.0)))
	# la prova che il difetto c'era: deg_to_rad in doppia NON dà il valore di VPX per 204°
	_prova("deg_to_rad(204) in float32 = 0x4063dec5 ≠ 0x4063dec4",
		_bit32(deg_to_rad(204.0)) == 0x4063dec5 and _bit32(deg_to_rad(204.0)) != _bit32(a204),
		"0x%08x" % _bit32(deg_to_rad(204.0)))

	# ---- ANGTORAD è uguale al calcolo del C: f32(f32(gradi) * f32(M_PI/180)) su tanti angoli ----
	var c := U.f32(PI / 180.0)
	_prova("f32(PI/180) = 0x3c8efa35", _bit32(c) == 0x3c8efa35, "0x%08x" % _bit32(c))
	var uguali := true
	for i in 3601:
		var g := float(i) * 0.1
		if _bit32(U.angtorad(g)) != _bit32(U.f32(U.f32(g) * c)):
			uguali = false
			print("   diverso a ", g)
			break
	_prova("angtorad = f32(f32(gradi) * f32(PI/180)) su 3601 angoli (0,1°..360°)", uguali)

	# ---- la paletta caricata usa quel valore ----
	var pv = PalettaVPX.new({"parte": "Paletta1", "centro": [100.0, 200.0], "raggio_base": 21.5, "raggio_punta": 13.0,
		"lunghezza": 130.0, "angolo_inizio": 204.0, "angolo_fine": 70.0, "angolo_smorzamento": 6.0,
		"dispersione_gradi": 5.0}, 0.0, 50.0, U.Profilo.V10_8)
	_prova("paletta: angle_start = angtorad(204) (0x4063dec4)", _bit32(pv.angle_start) == 0x4063dec4,
		"0x%08x = %.9f" % [_bit32(pv.angle_start), pv.angle_start])
	_prova("paletta: angle_start = U.angtorad(204)", _bit32(pv.angle_start) == _bit32(U.angtorad(204.0)))
	_prova("paletta: angle_end = angtorad(70) (0x3f9c61aa)", _bit32(pv.angle_end) == 0x3f9c61aa,
		"0x%08x = %.9f" % [_bit32(pv.angle_end), pv.angle_end])
	_prova("paletta: angle_cur parte da angle_start", _bit32(pv.angle_cur) == 0x4063dec4,
		"0x%08x" % _bit32(pv.angle_cur))
	_prova("paletta: eos_angle = angtorad(6) (0x3dd67750)", _bit32(pv.eos_angle) == 0x3dd67750,
		"0x%08x" % _bit32(pv.eos_angle))
	_prova("paletta: scatter = angtorad(5) (0x3db2b8c2)", _bit32(pv.scatter) == 0x3db2b8c2,
		"0x%08x" % _bit32(pv.scatter))
	_prova("paletta: scatter_gradi restano i gradi della cottura (5)", pv.scatter_gradi == 5.0, str(pv.scatter_gradi))
	# paletta con i predefiniti (121° / 70° / 6°), come quella a riposo di un tavolo senza dati
	var pvd = PalettaVPX.new({}, 0.0, 50.0, U.Profilo.V10_8)
	_prova("paletta predefinita: angle_start = angtorad(121) (0x40072886)",
		_bit32(pvd.angle_start) == 0x40072886, "0x%08x" % _bit32(pvd.angle_start))
	_prova("paletta predefinita: angle_end = angtorad(70) (0x3f9c61aa)",
		_bit32(pvd.angle_end) == 0x3f9c61aa, "0x%08x" % _bit32(pvd.angle_end))

	# ---- spinner e cancelletto: rotazione, angoli minimi e massimi ----
	var sp = P.SpinnerVPX.new({"X": 300.0, "Y": 400.0, "Length": 80.0, "Height": 60.0, "Rotation": 204.0,
		"AngleMin": -45.0, "AngleMax": 90.0}, 0.0, null)
	_prova("spinner: angle_min = angtorad(-45) (0xbf490fdb)", _bit32(sp.angle_min) == 0xbf490fdb,
		"0x%08x" % _bit32(sp.angle_min))
	_prova("spinner: angle_max = angtorad(90) (0x3fc90fdb)", _bit32(sp.angle_max) == 0x3fc90fdb,
		"0x%08x" % _bit32(sp.angle_max))
	# tangente e normale della lamina: cos/sin di angtorad(204) = 0xbf69de1e / 0xbed03fc5 (Python, float32)
	_prova("spinner: lamina.tangent.x = cos(angtorad(204)) (0xbf69de1e)",
		_bit_v2(sp.lamina.tangent.x) == 0xbf69de1e, "0x%08x = %.9f" % [_bit_v2(sp.lamina.tangent.x), sp.lamina.tangent.x])
	_prova("spinner: lamina.tangent.y = sin(angtorad(204)) (0xbed03fc5)",
		_bit_v2(sp.lamina.tangent.y) == 0xbed03fc5, "0x%08x = %.9f" % [_bit_v2(sp.lamina.tangent.y), sp.lamina.tangent.y])

	var ga = P.CancelloVPX.new({"X": 300.0, "Y": 400.0, "Length": 100.0, "Height": 50.0, "Rotation": 204.0,
		"CloseAngle": 0.0, "OpenAngle": 90.0}, 0.0, null)
	_prova("cancello: angle_min = angtorad(0) = 0", _bit32(ga.angle_min) == 0x00000000, "0x%08x" % _bit32(ga.angle_min))
	_prova("cancello: angle_max = angtorad(90) (0x3fc90fdb)", _bit32(ga.angle_max) == 0x3fc90fdb,
		"0x%08x" % _bit32(ga.angle_max))
	_prova("cancello: lamina.tangent.x = cos(angtorad(204)) (0xbf69de1e)",
		_bit_v2(ga.lamina.tangent.x) == 0xbf69de1e, "0x%08x = %.9f" % [_bit_v2(ga.lamina.tangent.x), ga.lamina.tangent.x])
	_prova("cancello: lamina.tangent.y = sin(angtorad(204)) (0xbed03fc5)",
		_bit_v2(ga.lamina.tangent.y) == 0xbed03fc5, "0x%08x = %.9f" % [_bit_v2(ga.lamina.tangent.y), ga.lamina.tangent.y])

	# ---- traduci_editor: gli stessi angoli nei pezzi tradotti dall'editor ----
	# (rotation 204° dello spinner: il riquadro d'urto è calcolato con cos/sin di angtorad(204))
	var box: Array = TraduciEditor._urti_spinner({"livelli": []},
		{"name": "Spinner1", "center": {"x": 0.0, "y": 0.0}, "length": 80.0, "rotation": 204.0,
		"height": 60.0, "elasticity": 0.3, "show_bracket": false})
	_prova("traduci_editor spinner: un solo urto", box.size() == 1, str(box.size()))
	if box.size() == 1:
		var b: Array = box[0]["box"]
		# asse lungo 2·(80/2 + 25) = 130 VPU, inclinato di angtorad(204): largo 130·|cos|, alto 130·|sin|
		# (cos e sin di angtorad(204) sono 0.9135454893112183 e 0.4067365229129791: Python, float32)
		_prova("traduci_editor spinner: box largo = 130·|cos(angtorad(204))|",
			absf((float(b[3]) - float(b[0])) - 130.0 * 0.9135454893112183) < 1e-3,
			"%.6f invece di %.6f" % [float(b[3]) - float(b[0]), 130.0 * 0.9135454893112183])
		_prova("traduci_editor spinner: box alto = 130·|sin(angtorad(204))|",
			absf((float(b[4]) - float(b[1])) - 130.0 * 0.4067365229129791) < 1e-3,
			"%.6f invece di %.6f" % [float(b[4]) - float(b[1]), 130.0 * 0.4067365229129791])

	print("==== ANGOLI VPX: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
