# SPDX-License-Identifier: GPL-3.0-or-later
extends Node

const CuociPro = preload("res://addons/themelooh_pinball_studio/cottura_pro/cuoci_pro.gd")

var ok := 0
var falliti := 0

func _ctrl(cond: bool, nome: String) -> void:
	if cond:
		ok += 1
	else:
		falliti += 1
		print("FALLITO: " + nome)

func _ready() -> void:
	var v := PackedVector3Array()
	for i in 6:
		v.append(Vector3(10.0 + i, 20.0 + i * 2.0, -50.0 + i * 11.0))
	var f := {"vertici": v.duplicate()}
	var r: Dictionary = CuociPro.buca_sopra(f, 0.0)
	var rv: PackedVector3Array = r.get("vertici", PackedVector3Array())
	_ctrl(rv.size() == 6, "size 6")
	var dentro := true
	var xy := true
	var ordine := true
	for i in rv.size():
		if rv[i].z < 0.2 - 0.00001 or rv[i].z > 1.0 + 0.00001:
			dentro = false
		if not is_equal_approx(rv[i].x, v[i].x) or not is_equal_approx(rv[i].y, v[i].y):
			xy = false
		if i > 0 and rv[i].z < rv[i - 1].z:
			ordine = false
	_ctrl(dentro, "z fra 0.2 e 1.0")
	_ctrl(xy, "x e y uguali")
	_ctrl(ordine, "ordine dal basso all'alto")
	var orig := f.get("vertici", PackedVector3Array()) as PackedVector3Array
	_ctrl(orig.size() == 6 and is_equal_approx(orig[0].z, -50.0) and is_equal_approx(orig[5].z, 5.0), "originale intatto")
	var vs := PackedVector3Array()
	for i in 4:
		vs.append(Vector3(float(i), 1.0, 10.0 + i * 3.0))
	var fs0 := {"vertici": vs.duplicate()}
	var rs: Dictionary = CuociPro.buca_sopra(fs0, 0.0)
	_ctrl((rs.get("vertici", PackedVector3Array()) as PackedVector3Array) == vs, "tutta sopra identica")
	var r60: Dictionary = CuociPro.buca_sopra(f, 60.0)
	var r60v: PackedVector3Array = r60.get("vertici", PackedVector3Array())
	var d60 := r60v.size() == 6
	for i in r60v.size():
		if r60v[i].z < 60.2 - 0.00001 or r60v[i].z > 61.0 + 0.00001:
			d60 = false
	_ctrl(d60, "quota 60 fra 60.2 e 61")
	var vp := PackedVector3Array()
	for i in 3:
		vp.append(Vector3(float(i), 2.0, -3.0))
	var fp0 := {"vertici": vp.duplicate()}
	var rp: Dictionary = CuociPro.buca_sopra(fp0, 0.0)
	var rpv: PackedVector3Array = rp.get("vertici", PackedVector3Array())
	var dp := rpv.size() == 3
	for i in rpv.size():
		if not is_equal_approx(rpv[i].z, 0.2):
			dp = false
	_ctrl(dp, "piatta a -3 tutta a 0.2")
	var vz := PackedVector3Array()
	for i in 3:
		vz.append(Vector3(float(i), 2.0, 0.0))
	var fz0 := {"vertici": vz.duplicate()}
	var rz: Dictionary = CuociPro.buca_sopra(fz0, 0.0)
	_ctrl((rz.get("vertici", PackedVector3Array()) as PackedVector3Array) == vz, "piatta a 0 identica")
	var fu := {}
	var ru: Dictionary = CuociPro.buca_sopra(fu, 0.0)
	_ctrl(ru.is_empty(), "vuota identica")
	print("==== BUCHE PRO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit()
