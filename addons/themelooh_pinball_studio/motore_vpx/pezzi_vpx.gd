# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## SPINNER, CANCELLETTI E MOLLA DI VISUAL PINBALL X riscritti in GDScript (Pinball Editor 2D 0.36-dev, 29/11/2026, D-031).
##
## Derivato da Visual Pinball X (https://github.com/vpinball/vpinball), file src/physics/collideex.cpp e collideex.h
## (HitSpinner, SpinnerMoverObject, HitGate, GateMoverObject, SwingLamina), src/physics/hitplunger.cpp (HitPlunger,
## PlungerMoverObject) e src/parts/spinner.cpp, gate.cpp, plunger.cpp
## (PhysicSetup) — license: GPLv3+. Copyright (C) The Visual Pinball X developers (vedi CREDITS.md).
## Stesso modello di VPX: l'asse del pezzo è fatto di due segmenti «non rigidi» (la pallina passa e dà la sua velocità
## alla lamina), la lamina che oscilla (SwingLamina) segue la pallina che la spinge; il cancelletto a senso unico ha in
## più un segmento rigido (esportato dalla cottura come «linea» dello stesso pezzo). Angoli in radianti, tempo in VPT.
## Questo file è distribuito sotto GPLv3+ come il resto dell'editor.
class_name PezziVPX

const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")

static func _rem(x: float, y: float) -> float:
	# remainderf del C: resto con il quoziente arrotondato al più vicino
	return x - y * roundf(x / y)

# ================================================================================================================
## Lamina che oscilla attorno a un asse orizzontale (SwingLamina)
class Lamina:
	var tangent := Vector2(1, 0)        # direzione dell'asse
	var normal := Vector2(0, 1)         # lato verso cui la lamina si inclina per angoli positivi
	var center := Vector2.ZERO          # perno
	var pivot_z := 0.0
	var half_span := 0.0
	var along_min := 0.0
	var along_max := 0.0
	var half_thick := 0.0
	var sweep_s_min := 0.0
	var sweep_s_max := 0.0
	var zone_z_low := 0.0
	var zone_z_high := 0.0

	func sweep_z_low() -> float:
		return pivot_z - maxf(absf(along_min), absf(along_max))
	func sweep_z_high() -> float:
		return pivot_z + maxf(absf(along_min), absf(along_max))

	func is_inside_zone(b, ball_sized: bool) -> bool:
		var d := Vector2(b.pos.x - center.x, b.pos.y - center.y)
		var u := d.dot(tangent)
		var s := d.dot(normal)
		if not ball_sized:
			return absf(u) <= half_span + U.PHYS_SKIN and s >= sweep_s_min - U.PHYS_SKIN and s <= sweep_s_max + U.PHYS_SKIN and b.pos.z >= zone_z_low and b.pos.z <= zone_z_high
		var margin: float = b.radius + half_thick + 2.0
		return absf(u) <= half_span + margin and s >= sweep_s_min - margin and s <= sweep_s_max + margin and b.pos.z >= sweep_z_low() - margin and b.pos.z <= sweep_z_high() + margin

	func update_zone(applied_min: float, applied_max: float) -> void:
		var e := maxf(absf(along_min), absf(along_max))
		var smin := e * sin(applied_min)
		var smax := e * sin(applied_max)
		if smin > smax:
			var t := smin
			smin = smax
			smax = t
		if applied_max - applied_min >= TAU or (applied_min <= PI / 2.0 and applied_max >= PI / 2.0):
			smax = e
		if applied_max - applied_min >= TAU or (applied_min <= -PI / 2.0 and applied_max >= -PI / 2.0):
			smin = -e
		sweep_s_min = smin
		sweep_s_max = smax

	## EvalContact: null se non tocca, altrimenti [applied, blocked, normal]
	func eval_contact(b, cur_applied: float):
		if overlaps(b, cur_applied, 2.0) == null:
			return null
		var d := Vector2(b.pos.x - center.x, b.pos.y - center.y)
		return solve_contact(d.dot(normal), b.pos.z - pivot_z, d.dot(tangent), b.radius, cur_applied)

	## SolveContact: null oppure [applied, blocked, normal]
	func solve_contact(s: float, h: float, u: float, ball_radius: float, cur_applied: float):
		var ue := u - clampf(u, -half_span, half_span)
		var r := ball_radius + half_thick
		var reff2 := r * r - ue * ue
		if reff2 <= 0.0:
			return null
		var re := sqrt(reff2)
		var rv := sqrt(s * s + h * h)
		if rv < 1e-6:
			return null
		var beta := atan2(h, s)
		var inv_rv := 1.0 / rv
		var sin_cur := sin(cur_applied)
		var st := {"kind": 2, "best": INF, "diff": INF, "sin": 0.0, "cos": 1.0}
		var pick := func(a: float, cos_x: float, sin_x: float, penetrating: bool) -> void:
			var an := PezziVPX._rem(a, TAU)
			var sin_a := (h * cos_x + s * sin_x) * inv_rv
			var kind := 2 if sweeps_ball(an, sin_a, cur_applied, sin_cur, s, rv, beta, ball_radius) else (1 if penetrating else 0)
			var dd := absf(PezziVPX._rem(an - cur_applied, TAU))
			if kind < st["kind"] or (kind == st["kind"] and dd < st["diff"]):
				st["kind"] = kind
				st["diff"] = dd
				st["best"] = an
				st["sin"] = sin_a
				st["cos"] = (s * cos_x - h * sin_x) * inv_rv
		if rv >= re:
			var t := acos(clampf(re * inv_rv, -1.0, 1.0))
			var cos_t := re * inv_rv
			var face_along := sqrt((rv - re) * (rv + re))
			var sin_t := face_along * inv_rv
			var fa := [t, -t, PI - t, -(PI - t)]
			var fc := [cos_t, cos_t, -cos_t, -cos_t]
			var fs := [sin_t, -sin_t, sin_t, -sin_t]
			for i in 4:
				var along: float = face_along if fs[i] >= 0.0 else -face_along
				if along < along_min or along > along_max:
					continue
				pick.call(beta + fa[i], fc[i], fs[i], false)
		for e in [along_min, along_max]:
			if e == 0.0:
				continue
			var k: float = (s * s + h * h + e * e - re * re) / (2.0 * e)
			if absf(k) > rv:
				continue
			var tr := asin(clampf(k * inv_rv, -1.0, 1.0))
			var sin_tr := k * inv_rv
			var rim_delta := sqrt(maxf((rv - absf(k)) * (rv + absf(k)), 0.0))
			var cos_tr := rim_delta * inv_rv
			var off := k - clampf(k, along_min, along_max)
			var penetrating := rim_delta * rim_delta + off * off < (re - 0.25) * (re - 0.25)
			pick.call(beta + tr, cos_tr, sin_tr, penetrating)
			pick.call(beta + (PI - tr), -cos_tr, sin_tr, penetrating)
		if st["best"] == INF:
			return null
		var sb: float = st["sin"]
		var cb: float = st["cos"]
		var along2 := s * sb - h * cb
		var delta := s * cb + h * sb
		var off2 := along2 - clampf(along2, along_min, along_max)
		var ns := delta * cb + off2 * sb
		var nh := delta * sb - off2 * cb
		var nl := sqrt(ns * ns + nh * nh + ue * ue)
		if nl < 1e-6:
			return null
		var inv := 1.0 / nl
		var n := Vector3(normal.x * (ns * inv) + tangent.x * (ue * inv), normal.y * (ns * inv) + tangent.y * (ue * inv), nh * inv)
		return [st["best"], st["kind"] == 2, n]

	## Overlaps: null se la pallina non tocca la lamina all'angolo dato, altrimenti la normale
	func overlaps(b, applied: float, slack := 0.0):
		var d := Vector2(b.pos.x - center.x, b.pos.y - center.y)
		var u := d.dot(tangent)
		var ue := u - clampf(u, -half_span, half_span)
		var s := d.dot(normal)
		var h: float = b.pos.z - pivot_z
		var r: float = b.radius + half_thick + slack
		var ca := cos(applied)
		var sa := sin(applied)
		var delta := s * ca + h * sa
		var along := s * sa - h * ca
		var off := along - clampf(along, along_min, along_max)
		var ns := delta * ca + off * sa
		var nh := delta * sa - off * ca
		var nl := sqrt(ns * ns + nh * nh + ue * ue)
		if nl > r:
			return null
		if nl < 1e-6:
			return Vector3(normal.x, normal.y, 0.0)
		var inv := 1.0 / nl
		return Vector3(normal.x * (ns * inv) + tangent.x * (ue * inv), normal.y * (ns * inv) + tangent.y * (ue * inv), nh * inv)

	func sweeps_ball(applied: float, sin_applied: float, cur_applied: float, sin_cur_applied: float, s: float, rv: float, beta: float, ball_radius: float) -> bool:
		var d := applied - cur_applied
		if d == 0.0:
			return false
		if along_min == 0.0:
			var tip_s := along_max * sin_applied
			if (tip_s - along_max * sin_cur_applied) * (s - tip_s) > 0.0:
				return true
		if rv < 1e-6:
			return false
		var re := ball_radius + half_thick
		for e in [along_min, along_max]:
			if e == 0.0 or rv > absf(e) + re:
				continue
			var cross: float = beta + PI / 2.0 if e > 0.0 else beta - PI / 2.0
			var rel := cross - cur_applied
			rel -= TAU * floorf(rel / TAU)
			if (d > 0.0 and rel < d) or (d < 0.0 and rel > TAU + d):
				return true
		return false

	## HitTestContact: [t, s, h, u] oppure null
	func hit_test_contact(b, dtime: float, cur_applied: float):
		var d := Vector2(b.pos.x - center.x, b.pos.y - center.y)
		var u0 := d.dot(tangent)
		var ue := u0 - clampf(u0, -half_span, half_span)
		var r: float = b.radius + half_thick
		var reff2 := r * r - ue * ue
		if reff2 <= 0.0:
			return null
		var s0 := d.dot(normal)
		var h0: float = b.pos.z - pivot_z
		var vu: float = b.vel.x * tangent.x + b.vel.y * tangent.y
		var vs: float = b.vel.x * normal.x + b.vel.y * normal.y
		var vh: float = b.vel.z
		var re := sqrt(reff2)
		var best_t := INF
		var a := vs * vs + vh * vh
		var sca := sin(cur_applied)
		var cca := cos(cur_applied)
		if a > 1e-9:
			for e in [along_min, along_max]:
				if e == 0.0:
					continue
				var ws: float = e * sca
				var wh: float = -e * cca
				var bb := (s0 - ws) * vs + (h0 - wh) * vh
				var c := (s0 - ws) * (s0 - ws) + (h0 - wh) * (h0 - wh) - re * re
				var disc := bb * bb - a * c
				if disc >= 0.0:
					var t := (-bb - sqrt(disc)) / a
					if t >= 0.0 and t < best_t:
						best_t = t
		var d0 := s0 * cca + h0 * sca
		var dv := vs * cca + vh * sca
		if absf(dv) > 1e-9:
			for side in [1.0, -1.0]:
				var t: float = (side * re - d0) / dv
				if t >= 0.0 and t < best_t:
					var along := (s0 + vs * t) * sca - (h0 + vh * t) * cca
					if along >= along_min and along <= along_max:
						best_t = t
		if best_t == INF or best_t > dtime:
			return null
		return [best_t, s0 + vs * best_t, h0 + vh * best_t, u0 + vu * best_t]

## Crea i due segmenti dell'asse (oltre la lunghezza del pezzo di «estensione» per lato)
static func _asse(fisica, centro: Vector2, cs: float, sn: float, meta: float, height: float, tipo: int) -> Array:
	var a := Vector2(centro.x + cs * meta, centro.y + sn * meta)
	var b := Vector2(centro.x - cs * meta, centro.y - sn * meta)
	var l0 := U.LineSeg.new(b, a, height, height + 2.0 * U.PHYS_SKIN)
	var l1 := U.LineSeg.new(a, b, height, height + 2.0 * U.PHYS_SKIN)
	for l in [l0, l1]:
		l.tipo_obj = tipo
		l.fisica = fisica
	return [l0, l1]

# ================================================================================================================
## Spinner (HitSpinner + SpinnerMoverObject)
class SpinnerVPX extends UrtiVPX.Urto:
	var lineseg: Array = []
	var lamina := Lamina.new()
	var angle := 0.0
	var anglespeed := 0.0
	var angle_max := 0.0
	var angle_min := 0.0
	var gradi_min := 0.0                # AngleMin/AngleMax del pezzo (gradi): uguali = spinner libero
	var gradi_max := 0.0
	var spin_elasticity := 0.3
	var damping := 1.0
	var length := 80.0
	var height := 60.0                  # altezza dell'asse sul piano (m_d.m_height)

	## d = proprietà del pezzo (X, Y, Rotation, Length, Height, Damping, Elasticity, AngleMin, AngleMax);
	## base = altezza della superficie sotto il pezzo
	var dati := {}                      # proprietà del pezzo e altezza del piano (per il motore C++, 29/11)
	var base_z := 0.0

	func _init(d: Dictionary, base: float, f) -> void:
		fisica = f
		dati = d
		base_z = base
		tipo_obj = U.Tipo.SPINNER
		length = float(d.get("Length", 80.0))
		height = float(d.get("Height", 60.0))
		var c := Vector2(float(d.get("X", 0.0)), float(d.get("Y", 0.0)))
		var ra := U.angtorad(float(d.get("Rotation", 0.0)))    # collideex.cpp 919: ANGTORAD(m_d.m_rotation)
		var sn := sin(ra)
		var cs := cos(ra)
		var p109 := profilo109()
		lineseg = PezziVPX._asse(f, c, cs, sn, length * 0.5 + (0.0 if p109 else U.PHYS_SKIN), base, U.Tipo.SPINNER)
		for l in lineseg:
			l.ball_radius_end_tolerance = p109
		lamina.tangent = Vector2(cs, sn)
		lamina.normal = Vector2(-sn, cs)
		lamina.center = c
		lamina.pivot_z = base + height
		lamina.half_span = 0.3625 * length
		lamina.along_min = -0.2813 * length
		lamina.along_max = 0.2813 * length
		lamina.half_thick = 0.0275 * length
		lamina.zone_z_low = lamina.pivot_z - lamina.along_max - U.PHYS_SKIN
		lamina.zone_z_high = lamina.pivot_z + lamina.along_max + U.PHYS_SKIN
		lamina.update_zone(-PI, PI)
		var a0 := float(d.get("AngleMin", 0.0))
		var a1 := float(d.get("AngleMax", 0.0))
		gradi_min = minf(a0, a1)
		gradi_max = maxf(a0, a1)
		# collideex.cpp 965-966: m_spinnerMover.m_angleMax/m_angleMin = ANGTORAD(m_d.m_angleMax/m_angleMin)
		angle_max = U.angtorad(gradi_max)
		angle_min = U.angtorad(gradi_min)
		angle = clampf(0.0, angle_min, angle_max)
		anglespeed = 0.0
		damping = pow(float(d.get("Damping", 0.9879)), U.PHYS_FACTOR)
		spin_elasticity = float(d.get("Elasticity", 0.3))
		calc_bbox()

	func calc_bbox() -> void:
		var l = lineseg[0]
		bb_min = l.bb_min
		bb_max = l.bb_max

	func hit_test(b, dtime: float, c: U.Coll) -> float:
		if not enabled:
			return -1.0
		for i in 2:
			var t: float = lineseg[i].hit_test_basic(b, dtime, c, false, true, false)
			if t >= 0.0:
				c.hitflag = i == 0
				return t
		return -1.0

	func collide(c: U.Coll) -> void:
		var dot: float = c.hitnormal.dot(c.palla.vel)
		if dot < 0.0:
			return
		var h := height * 0.5
		anglespeed = absf(dot)
		if absf(h) > 1.0:
			anglespeed /= h
		anglespeed *= damping
		if c.hitflag:
			anglespeed = -anglespeed

	func contact(_c: U.Coll, _dtime: float) -> void:
		pass

	func update_displacements(dtime: float) -> void:
		if dtime > 0.0 and enabled:
			var p109 := profilo109()
			for b in fisica.palline:
				if b.locked_in_kicker or not lamina.is_inside_zone(b, p109):
					continue
				var cur_applied := -angle
				var ec = lamina.eval_contact(b, cur_applied)
				if ec == null:
					continue
				var applied: float = ec[0]
				var blocked: bool = ec[1]
				var normal: Vector3 = ec[2]
				var s: float = (b.pos.x - lamina.center.x) * lamina.normal.x + (b.pos.y - lamina.center.y) * lamina.normal.y
				var h: float = b.pos.z - lamina.pivot_z
				var ca := cos(cur_applied)
				var sa := sin(cur_applied)
				var contact_along := clampf(s * sa - h * ca, lamina.along_min, lamina.along_max)
				var ns := normal.x * lamina.normal.x + normal.y * lamina.normal.y
				var lever := contact_along * (ca * ns + sa * normal.z)
				if absf(lever) < 1e-3:
					continue
				var min_lever := 0.25 * lamina.along_max
				var eff_lever := maxf(lever, min_lever) if lever >= 0.0 else minf(lever, -min_lever)
				var w_applied := -anglespeed
				var ball_speed: float = b.vel.dot(normal)
				if w_applied * lever > ball_speed:
					var w_pushed := ball_speed / eff_lever
					if not p109:
						var h_axis := height * 0.5
						var vs: float = b.vel.x * lamina.normal.x + b.vel.y * lamina.normal.y
						var kick := (absf(vs / h_axis) if absf(h_axis) > 1.0 else absf(vs)) * damping
						w_pushed = clampf(w_pushed, -kick, kick)
					if p109 or w_applied == 0.0 or (w_pushed * w_applied > 0.0 and absf(w_pushed) > absf(w_applied)):
						anglespeed = -w_pushed
				if not blocked and lamina.overlaps(b, cur_applied) != null:
					var d := applied - cur_applied
					d -= TAU * floorf(d / TAU + 0.5)
					if d * lever < 0.0 and (p109 or anglespeed == 0.0 or d * anglespeed < 0.0):
						angle -= d
		if gradi_min != gradi_max:
			angle += anglespeed * dtime
			if angle > angle_max:
				angle = angle_max
				fisica.evento("fine_corsa", parte, null)
				if anglespeed > 0.0:
					anglespeed *= -0.005 - spin_elasticity
			if angle < angle_min:
				angle = angle_min
				fisica.evento("a_riposo", parte, null)
				if anglespeed < 0.0:
					anglespeed *= -0.005 - spin_elasticity
		else:
			var target: float
			if anglespeed > 0.0:
				target = PI if angle < PI else 3.0 * PI
			else:
				target = -PI if angle < PI else PI
			angle += anglespeed * dtime
			if anglespeed > 0.0:
				if angle > target:
					fisica.evento("giro", parte, null)
			else:
				if angle < target:
					fisica.evento("giro", parte, null)
			while angle > TAU:
				angle -= TAU
			while angle < 0.0:
				angle += TAU

	func update_velocities() -> void:
		anglespeed -= sin(angle) * (0.0025 * U.PHYS_FACTOR)
		anglespeed *= damping

# ================================================================================================================
## Cancelletto (HitGate + GateMoverObject)
class CancelloVPX extends UrtiVPX.Urto:
	var lineseg: Array = []
	var lamina := Lamina.new()
	var blockseg = null                 # segmento rigido del senso unico (U.LineSeg), se c'è
	var two_way := false
	var collidable := true
	var anglespeed := 0.0
	var angle := 0.0
	var damping := 1.0
	var gravityfactor := 1.0
	var angle_min := 0.0                # radianti (CloseAngle)
	var angle_max := PI / 2.0           # radianti (OpenAngle)
	var d_angle_min := 0.0              # valori del pezzo (m_d), usati da «apri»
	var d_angle_max := PI / 2.0
	var open := false
	var forced_move := false
	var hit_direction := false
	var axis_half_span := 0.0
	var at_limit := false
	var height := 50.0
	var _balls: Array = []
	var _ball_s: Array = []

	var dati := {}                      # proprietà del pezzo e altezza del piano (per il motore C++, 29/11)
	var base_z := 0.0

	func _init(d: Dictionary, base: float, f) -> void:
		fisica = f
		dati = d
		base_z = base
		tipo_obj = U.Tipo.GATE
		var length := float(d.get("Length", 100.0))
		height = float(d.get("Height", 50.0))
		var c := Vector2(float(d.get("X", 0.0)), float(d.get("Y", 0.0)))
		var ra := U.angtorad(float(d.get("Rotation", 0.0)))    # collideex.cpp 134: ANGTORAD(pgate->m_d.m_rotation)
		var sn := sin(ra)
		var cs := cos(ra)
		var hs := 0.236
		var dp := 0.350
		var ht := 0.005
		match int(d.get("DrawStyle", d.get("GateType", 1))):
			1:
				hs = 0.240; dp = 0.352; ht = 0.006
			2:
				hs = 0.216; dp = 0.341; ht = 0.005
			4:
				hs = 0.161; dp = 0.490; ht = 0.005
		lamina.tangent = Vector2(cs, sn)
		lamina.normal = Vector2(-sn, cs)
		lamina.center = c
		lamina.pivot_z = base + height
		lamina.half_span = hs * length
		lamina.along_min = 0.0
		lamina.along_max = dp * length
		lamina.half_thick = ht * length
		lamina.zone_z_low = base
		lamina.zone_z_high = base + 2.0 * U.PHYS_SKIN
		axis_half_span = length * 0.5
		if not profilo109():
			lineseg = PezziVPX._asse(f, c, cs, sn, length * 0.5 + U.PHYS_SKIN, base, U.Tipo.GATE)
		# gate.cpp 145 e 168 (SetOpenAngle / SetCloseAngle): m_d.m_angleMax/m_angleMin = ANGTORAD(gradi)
		var a0 := U.angtorad(float(d.get("CloseAngle", 0.0)))
		var a1 := U.angtorad(float(d.get("OpenAngle", 90.0)))
		d_angle_min = minf(a0, a1)
		d_angle_max = maxf(a0, a1)
		angle_min = d_angle_min
		angle_max = d_angle_max
		angle = angle_min
		damping = pow(float(d.get("Damping", 0.985)), U.PHYS_FACTOR)
		gravityfactor = float(d.get("GravityFactor", 1.0))
		two_way = bool(d.get("TwoWay", false))
		collidable = bool(d.get("Collidable", true))
		enabled = collidable
		update_zone_extents()
		calc_bbox()

	func clamp_applied_angle(a: float) -> float:
		if two_way:
			var c := clampf(a, -angle_max, angle_max)
			return (angle_min if a >= 0.0 else -angle_min) if absf(c) < angle_min else c
		return clampf(a, -angle_max, -angle_min)

	func update_zone_extents() -> void:
		lamina.update_zone(-angle_max, angle_max if two_way else -angle_min)

	func _in_crossing_region(b) -> Array:
		var d := Vector2(b.pos.x - lamina.center.x, b.pos.y - lamina.center.y)
		var u := d.dot(lamina.tangent)
		var s := d.dot(lamina.normal)
		var ok: bool = absf(u) <= axis_half_span + b.radius and b.pos.z + b.radius * 0.5 >= lamina.zone_z_low and b.pos.z - b.radius * 0.5 <= lamina.zone_z_high
		return [ok, s]

	func _track_axis_crossings() -> void:
		var nb: Array = []
		var ns: Array = []
		for i in _balls.size():
			var b = _balls[i]
			if not fisica.palline.has(b) or b.locked_in_kicker:
				continue
			var r := _in_crossing_region(b)
			if not r[0]:
				continue
			var s: float = r[1]
			if (_ball_s[i] > 0.0) != (s > 0.0) and (two_way or _ball_s[i] > 0.0):
				fire_hit_event(b)
			nb.append(b)
			ns.append(s)
		_balls = nb
		_ball_s = ns
		for b in fisica.palline:
			if b.locked_in_kicker or _balls.has(b):
				continue
			var r := _in_crossing_region(b)
			if r[0]:
				_balls.append(b)
				_ball_s.append(r[1])

	func calc_bbox() -> void:
		if profilo109():
			var margin := lamina.half_thick + 2.0
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for i in 4:
				var p := lamina.center + lamina.tangent * ((lamina.half_span + margin) if (i & 1) else -(lamina.half_span + margin)) \
					+ lamina.normal * ((lamina.sweep_s_max + margin) if (i & 2) else (lamina.sweep_s_min - margin))
				lo = lo.min(p)
				hi = hi.max(p)
			bb_min = Vector3(lo.x, lo.y, lamina.sweep_z_low() - margin)
			bb_max = Vector3(hi.x, hi.y, lamina.sweep_z_high() + margin)
			return
		bb_min = lineseg[0].bb_min
		bb_max = lineseg[0].bb_max

	func hit_test(b, dtime: float, c: U.Coll) -> float:
		if not enabled:
			return -1.0
		if profilo109():
			if not two_way:
				return -1.0
			if b.locked_in_kicker:
				return -1.0
			var cur_applied := angle if two_way else -angle
			if lamina.is_inside_zone(b, true):
				var ec = lamina.eval_contact(b, cur_applied)
				if ec != null:
					if ec[1]:
						return -1.0
					var eval_angle := clamp_applied_angle(ec[0])
					if eval_angle == ec[0]:
						return -1.0
					var n = lamina.overlaps(b, eval_angle)
					if n == null:
						return -1.0
					c.hitnormal = n
					return 0.0
			var ht = lamina.hit_test_contact(b, dtime, cur_applied)
			if ht == null:
				return -1.0
			var sc = lamina.solve_contact(ht[1], ht[2], ht[3], b.radius, cur_applied)
			if sc == null:
				return -1.0
			if sc[1] or clamp_applied_angle(sc[0]) == sc[0]:
				return -1.0
			c.hitnormal = sc[2]
			return ht[0]
		for i in 2:
			var t: float = lineseg[i].hit_test_basic(b, dtime, c, false, true, false)
			if t >= 0.0:
				c.hitflag = i == 1
				return t
		return -1.0

	func collide(c: U.Coll) -> void:
		var b = c.palla
		if profilo109():
			b.collide_3d_wall(c.hitnormal, elasticity, elasticity_falloff, friction, scatter)
			fire_hit_event(b)
			return
		var dot: float = c.hitnormal.dot(b.vel)
		var h := height * 0.5
		var speed := absf(dot)
		if absf(h) > 1.0:
			speed /= h
		anglespeed = speed
		if not c.hitflag and not two_way:
			hit_direction = dot > 0.0
			anglespeed *= 1.0 / 50.0
			return
		hit_direction = false
		if c.hitflag and two_way:
			anglespeed = -anglespeed
		fire_hit_event(b)

	func contact(_c: U.Coll, _dtime: float) -> void:
		pass

	## Script del tavolo: Gate.Open = vero/falso (Gate::put_Open)
	func apri(v: bool) -> void:
		if fisica != null and fisica.mondo != null:
			fisica.azione_mondo(self, "apri", v)
			return
		hit_direction = false
		angle_max = d_angle_max
		angle_min = d_angle_min
		forced_move = true
		open = v
		if open:
			enabled = false
			if blockseg:
				blockseg.enabled = false
			if angle < angle_max:
				anglespeed = 0.2
		else:
			enabled = collidable
			if blockseg:
				blockseg.enabled = collidable
			if angle > angle_min:
				anglespeed = -0.2

	func update_displacements(dtime: float) -> void:
		var p109 := profilo109()
		if not forced_move and enabled and dtime > 0.0:
			if p109:
				_track_axis_crossings()
			var sign := 1.0 if two_way else -1.0
			if two_way or not hit_direction:
				for b in fisica.palline:
					if b.locked_in_kicker or not lamina.is_inside_zone(b, p109):
						continue
					var cur_applied := sign * angle
					var ec = lamina.eval_contact(b, cur_applied)
					if ec == null:
						continue
					var applied: float = ec[0]
					var blocked: bool = ec[1]
					var normal: Vector3 = ec[2]
					var s: float = (b.pos.x - lamina.center.x) * lamina.normal.x + (b.pos.y - lamina.center.y) * lamina.normal.y
					var h: float = b.pos.z - lamina.pivot_z
					var ca := cos(cur_applied)
					var sa := sin(cur_applied)
					var contact_along := clampf(s * sa - h * ca, lamina.along_min, lamina.along_max)
					var ns := normal.x * lamina.normal.x + normal.y * lamina.normal.y
					var lever := contact_along * (ca * ns + sa * normal.z)
					if absf(lever) < 1e-3:
						continue
					var min_lever := 0.25 * lamina.along_max
					var eff_lever := maxf(lever, min_lever) if lever >= 0.0 else minf(lever, -min_lever)
					var w_applied := sign * anglespeed
					var ball_speed: float = b.vel.dot(normal)
					var penetrating: bool = lamina.overlaps(b, cur_applied) != null
					var rest_applied := (angle_min if cur_applied >= 0.0 else -angle_min) if two_way else -angle_min
					# collideex.cpp 764: `(float)(20.0 * M_PI / 180.0)` — in doppia e poi arrotondato a float (non è ANGTORAD)
					var holds := p109 or (penetrating and absf(cur_applied - rest_applied) < U.f32(20.0 * PI / 180.0))
					if w_applied * lever > ball_speed:
						var w_pushed := ball_speed / eff_lever
						if (w_pushed > 0.0 and clamp_applied_angle(cur_applied + 1e-3) <= cur_applied) or (w_pushed < 0.0 and clamp_applied_angle(cur_applied - 1e-3) >= cur_applied):
							w_pushed = 0.0
						var apply := true
						if not p109:
							var h_axis := height * 0.5
							var vs: float = b.vel.x * lamina.normal.x + b.vel.y * lamina.normal.y
							var kick := absf(vs / h_axis) if absf(h_axis) > 1.0 else absf(vs)
							w_pushed = clampf(w_pushed, -kick, kick)
							apply = holds or w_applied == 0.0 or (w_pushed * w_applied > 0.0 and absf(w_pushed) > absf(w_applied))
						if apply:
							anglespeed = sign * w_pushed
					if penetrating and not blocked:
						var d := clamp_applied_angle(applied) - cur_applied
						if d * lever < 0.0 and (holds or anglespeed == 0.0 or d * sign * anglespeed > 0.0):
							angle += sign * d
		else:
			_balls.clear()
			_ball_s.clear()
		if p109 and blockseg:
			blockseg.enabled = collidable and angle <= angle_min + 1e-4
		if two_way:
			if absf(angle) > angle_max:
				angle = -angle_max if angle < 0.0 else angle_max
				if not at_limit:
					fisica.evento("fine_corsa", parte, null)
				at_limit = true
				if not forced_move:
					anglespeed = -anglespeed * damping * 0.8
				elif anglespeed > 0.0:
					anglespeed = 0.0
			if absf(angle) < angle_min:
				angle = -angle_min if angle < 0.0 else angle_min
				if not forced_move:
					anglespeed = -anglespeed * damping * 0.8
				elif anglespeed < 0.0:
					anglespeed = 0.0
		else:
			var direction := -1.0 if hit_direction else 1.0
			if direction * angle > angle_max:
				angle = direction * angle_max
				if not at_limit:
					fisica.evento("fine_corsa", parte, null)
				at_limit = true
				if not forced_move:
					anglespeed = -anglespeed * damping * 0.8
				elif anglespeed > 0.0:
					anglespeed = 0.0
			if direction * angle < angle_min:
				angle = direction * angle_min
				fisica.evento("a_riposo", parte, null)
				if not forced_move:
					anglespeed = -anglespeed * damping * 0.8
				elif anglespeed < 0.0:
					anglespeed = 0.0
		if absf(angle) < angle_max:
			at_limit = false
		if anglespeed == 0.0:
			forced_move = false
		angle += anglespeed * dtime

	func update_velocities() -> void:
		if not open:
			if absf(angle) < angle_min + 0.01 and absf(anglespeed) < 0.01:
				angle = angle_min
				anglespeed = 0.0
			var rest_angle := angle_min if two_way else (-angle_min if hit_direction else angle_min)
			if angle != rest_angle:
				anglespeed -= sin(angle) * gravityfactor * (U.PHYS_FACTOR / 100.0)
				anglespeed *= damping

# ================================================================================================================
## Molla di lancio (HitPlunger + PlungerMoverObject). Senza sensore analogico (tastiera / pulsante del telefono): la
## posizione «meccanica» letta è quella di riposo e la velocità d'urto è 0, come fa src/input/PlungerHandler.cpp (GPL)
## quando non c'è un plunger vero collegato (StepOneMillisecond, GetPosition, GetHitVelocity). Nessun valore preso da
## PlungerHandler.h (file senza riga GPL): vedi docs/licensing/VPX_ENGINE_PORT.md.
class MollaVPX extends UrtiVPX.Urto:
	const MASS := 30.0
	const PLUNGERHEIGHT := 50.0
	var x := 0.0
	var x2 := 0.0
	var y := 0.0
	var seg_base: UrtiVPX.LineSeg
	var seg_end: UrtiVPX.LineSeg
	var seg_side: Array = []
	var joint_base: Array = []
	var joint_end: Array = []
	var pos := 0.0
	var speed := 0.0
	var travel_limit := 0.0
	var pull_force := 0.0
	var reverse_impulse := 0.0
	var fire_timer := 0
	var fire_speed := 0.0
	var fire_bounce := 0.0
	var rest_pos := 0.1667
	var frame_start := 0.0
	var frame_end := 0.0
	var frame_len := 1.0
	var stroke_events_armed := false
	var scatter_velocity := 0.0
	var initial_speed := 0.0
	var retract_wait_loop := 0
	var add_retract_motion := false
	var retract_motion := false
	var pull_back_and_retract := false  # opzione del giocatore in VPX; spenta per scelta nostra (non dal file senza GPL)
	# proprietà del pezzo
	var speed_fire := 100.0
	var speed_pull := 0.2
	var mech_strength := 85.0
	var momentum_xfer := 1.0
	var auto_plunger := false
	var mech_plunger := false

	## d = proprietà del pezzo (X, Y, Width, Stroke, ParkPosition, FireSpeed, PullSpeed, MechStrength, MomentumXfer,
	## ScatterVelocity, AutoPlunger, MechPlunger); box = riquadro dell'urto esportato (dà l'altezza del corpo e del piano)
	var dati := {}                      # proprietà del pezzo (per il motore C++, 29/11)
	var box_urto: Array = []

	func _init(d: Dictionary, box: Array, f) -> void:
		fisica = f
		dati = d
		box_urto = box
		tipo_obj = U.Tipo.PLUNGER
		var vx := float(d.get("X", 0.0))
		var vy := float(d.get("Y", 0.0))
		var w := float(d.get("Width", 25.0))
		var stroke := float(d.get("Stroke", 80.0))
		var zheight := float(box[2])
		x = vx - w
		x2 = vx + w
		y = float(box[4]) - 0.1          # m_v.y + m_d.m_height (CalcHitBBox: bottom = y + 0.1)
		frame_end = vy - stroke
		frame_start = vy
		frame_len = frame_start - frame_end
		travel_limit = frame_end
		scatter_velocity = float(d.get("ScatterVelocity", 0.0))
		rest_pos = float(d.get("ParkPosition", 0.1667))
		pos = frame_end + rest_pos * frame_len
		speed_fire = float(d.get("FireSpeed", 80.0))
		speed_pull = float(d.get("PullSpeed", 0.5))
		mech_strength = float(d.get("MechStrength", 85.0))
		momentum_xfer = float(d.get("MomentumXfer", 1.0))
		auto_plunger = bool(d.get("AutoPlunger", false))
		mech_plunger = bool(d.get("MechPlunger", false))
		var zl := zheight
		var zh := zheight + PLUNGERHEIGHT
		seg_base = U.LineSeg.new(Vector2.ZERO, Vector2(1, 0), zl, zh)
		seg_end = U.LineSeg.new(Vector2.ZERO, Vector2(1, 0), zl, zh)
		seg_side = [U.LineSeg.new(Vector2.ZERO, Vector2(1, 0), zl, zh), U.LineSeg.new(Vector2.ZERO, Vector2(1, 0), zl, zh)]
		joint_base = [U.HitLineZ.new(Vector2.ZERO, zl, zh), U.HitLineZ.new(Vector2.ZERO, zl, zh)]
		joint_end = [U.HitLineZ.new(Vector2.ZERO, zl, zh), U.HitLineZ.new(Vector2.ZERO, zl, zh)]
		for o in [seg_base, seg_end] + seg_side + joint_base + joint_end:
			o.fisica = f
		bb_min = Vector3(x - 0.1, frame_end - 0.1, zl)
		bb_max = Vector3(x2 + 0.1, y + 0.1, zh)
		set_objects(pos)

	func calc_bbox() -> void:
		pass                            # fisso: fatto nel costruttore (CalcHitBBox)

	func _seg(l, a: Vector2, b: Vector2) -> void:
		l.v1 = a
		l.v2 = b
		l.calc_normal_and_length()

	func set_objects(len_: float) -> void:
		_seg(seg_base, Vector2(x, y), Vector2(x2, y))
		joint_base[0].xy = Vector2(x, y)
		joint_base[1].xy = Vector2(x2, y)
		_seg(seg_side[0], Vector2(x + 0.0001, len_), Vector2(x, y))
		_seg(seg_side[1], Vector2(x2, y), Vector2(x2 + 0.0001, len_))
		_seg(seg_end, Vector2(x2, len_), Vector2(x, len_))
		joint_end[0].xy = Vector2(x, len_)
		joint_end[1].xy = Vector2(x2, len_)

	## Proprietà che lo script legge e scrive (Plunger::get_*/put_*, parts/plunger.cpp): nome VPX minuscolo → variabile
	const PROPRIETA := {"autoplunger": "auto_plunger", "mechplunger": "mech_plunger", "pullspeed": "speed_pull", "firespeed": "speed_fire",
		"mechstrength": "mech_strength", "momentumxfer": "momentum_xfer", "scattervelocity": "scatter_velocity"}
	func imposta_proprieta(chiave: String, valore: float) -> void:
		set(PROPRIETA[chiave], valore != 0.0 if chiave.ends_with("plunger") else valore)

	## Script: Plunger.PullBack (tasto premuto)
	func pull_back() -> void:
		if fisica != null and fisica.mondo != null:
			fisica.azione_mondo(self, "tira", true)
			return
		if pull_back_and_retract:
			speed = 0.0
			pull_force = speed_pull
			add_retract_motion = not auto_plunger
			retract_motion = false
			initial_speed = speed_pull
			return
		speed = 0.0
		pull_force = speed_pull
		add_retract_motion = false
		retract_motion = false
		initial_speed = speed_pull

	## Script: Plunger.Fire (tasto lasciato); automatica = dal fondo corsa
	func fire_script() -> void:
		if fisica != null and fisica.mondo != null:
			fisica.azione_mondo(self, "lascia", true)
			return
		if auto_plunger:
			fire(1.0)
		else:
			fire((pos - frame_end) / (frame_start - frame_end))

	func fire(start_pos: float) -> void:
		pull_force = 0.0
		if start_pos < rest_pos:
			start_pos = rest_pos
		pos = frame_end + start_pos * frame_len
		var dx := start_pos - rest_pos
		fire_speed = -(speed_fire / 100.0) * frame_len * (dx * (100.0 / 13.0)) / MASS
		var max_pull := 0.5
		var bounce_dist := dx / max_pull if dx < max_pull else 1.0
		fire_bounce = -bounce_dist * rest_pos
		fire_timer = 200
		retract_motion = false

	## Posizione per lo script (Plunger.Position): 0 = tutta avanti, 25 = tutta tirata
	func posizione_script() -> float:
		return 25.0 * clampf((frame_end - pos) / (frame_end - frame_start), 0.0, 1.0)

	func update_displacements(dtime: float) -> void:
		var dx := dtime * speed
		pos += dx
		if pos < travel_limit:
			pos = travel_limit
		var rel_pos := (pos - frame_end) / frame_len
		var bounce_pos := rest_pos + fire_bounce
		if fire_timer != 0 and dtime != 0.0 and (rel_pos <= bounce_pos if fire_speed < 0.0 else rel_pos >= bounce_pos):
			pos = frame_end + bounce_pos * frame_len
			fire_speed = -fire_speed * 0.4
			fire_bounce *= -0.4
		if pos < travel_limit:
			pos = travel_limit
		if dtime != 0.0:
			if pos < frame_end:
				speed = 0.0
				pos = frame_end
			elif pos > frame_start:
				speed = 0.0
				pos = frame_start
			if pos < travel_limit:
				pos = travel_limit
		travel_limit = frame_end
		var lim := frame_len / 50.0
		var hyst := lim * 2.0
		if stroke_events_armed and pos + dx > frame_start - lim:
			fisica.evento("a_riposo", parte, null)
			stroke_events_armed = false
		elif stroke_events_armed and pos + dx < frame_end + lim:
			fisica.evento("fine_corsa", parte, null)
			stroke_events_armed = false
		elif pos > frame_end + hyst and pos < frame_start - hyst:
			stroke_events_armed = true
		set_objects(pos)

	func update_velocities() -> void:
		var p := (pos - frame_end) / frame_len
		if fire_timer > 0:
			speed = fire_speed
			fire_timer -= 1
		elif pull_force != 0.0:
			speed += pull_force / MASS
			var rest := frame_end + rest_pos * frame_len
			if not add_retract_motion:
				if pos > frame_start:
					speed = 0.0
					pos = frame_start
				if pos < rest:
					speed = 0.0
					pos = rest
			else:
				if pos >= frame_start and pull_force > 0.0:
					speed = 0.0
					pos = frame_start
					retract_wait_loop += 1
					if retract_wait_loop > 1000:
						pull_force = -initial_speed
						pos = frame_start
						retract_motion = true
						retract_wait_loop = 0
				if pos <= rest and pull_force <= 0.0:
					speed = 0.0
					pull_force = initial_speed
					pos = rest
				if pos > 1.0 + rest and pull_force > 0.0:
					retract_motion = false
					speed = 3.0 * pull_force
		elif mech_plunger:
			# nessun sensore: posizione «meccanica» = riposo, velocità d'urto 0
			var target := rest_pos
			var dxm := target - p
			speed *= 0.95
			speed += 0.1 * mech_strength * dxm * frame_len / (MASS * 13.0)
			speed += reverse_impulse
		reverse_impulse = 0.0

	func hit_test(b, dtime: float, c: U.Coll) -> float:
		var hittime := dtime
		var hit := false
		var ce := U.Coll.new()
		var t: float = seg_base.hit_test(b, dtime, ce)
		if t >= 0.0 and t <= hittime:
			hit = true
			hittime = t
			_copia(ce, c, Vector2.ZERO)
		for i in 2:
			ce = U.Coll.new()
			t = seg_side[i].hit_test(b, hittime, ce)
			if t >= 0.0 and t <= hittime:
				hit = true
				hittime = t
				_copia(ce, c, Vector2.ZERO)
			ce = U.Coll.new()
			t = joint_base[i].hit_test(b, hittime, ce)
			if t >= 0.0 and t <= hittime:
				hit = true
				hittime = t
				_copia(ce, c, Vector2.ZERO)
		# la punta che si muove: si prova con la velocità della pallina relativa alla molla
		var vel0: Vector3 = b.vel
		b.vel.y -= speed
		var ball_mass: float = b.mass if b.mass > 0.05 else 0.05
		var impulse := speed * (momentum_xfer / ball_mass)
		ce = U.Coll.new()
		t = seg_end.hit_test(b, hittime, ce)
		if t >= 0.0 and t <= hittime:
			hit = true
			hittime = t
			_copia(ce, c, Vector2(0.0, impulse))
		for i in 2:
			ce = U.Coll.new()
			t = joint_end[i].hit_test(b, hittime, ce)
			if t >= 0.0 and t <= hittime:
				hit = true
				hittime = t
				_copia(ce, c, Vector2(0.0, impulse))
		b.vel = vel0
		if hit and not retract_motion:
			if travel_limit < pos:
				travel_limit = pos
			if c.hitdistance <= 0.0 and c.hitvel.y == impulse and absf(impulse) < absf(c.hitdistance):
				c.hitvel.y = -absf(c.hitdistance)
			return hittime
		return -1.0

	func _copia(da: U.Coll, a: U.Coll, hv: Vector2) -> void:
		a.hitnormal = da.hitnormal
		a.hitdistance = da.hitdistance
		a.is_contact = da.is_contact
		a.hit_org_normalvelocity = da.hit_org_normalvelocity
		a.hitflag = da.hitflag
		a.hitvel = hv

	func collide(c: U.Coll) -> void:
		var b = c.palla
		var dot: float = (b.vel.x - c.hitvel.x) * c.hitnormal.x + (b.vel.y - c.hitvel.y) * c.hitnormal.y
		if dot >= -U.C_LOWNORMVEL:
			if dot > U.C_LOWNORMVEL:
				return
			if c.hitdistance < -U.C_EMBEDDED:
				dot = -U.C_EMBEDSHOT
			else:
				return
		var hdist := -U.C_DISP_GAIN * c.hitdistance
		if hdist > 1.0e-4:
			if hdist > U.C_DISP_LIMIT:
				hdist = U.C_DISP_LIMIT
			b.pos += hdist * c.hitnormal
		var impulse := dot * -1.45 / (1.0 + 1.0 / MASS)
		fire_bounce *= 0.6
		if c.hitvel.y != 0.0:
			reverse_impulse = b.vel.y * impulse * (b.mass / MASS) * 0.22
		b.vel += impulse * c.hitnormal
		b.vel *= 0.999
		var sv: float = scatter_velocity * fisica.difficolta
		if sv > 0.0 and absf(b.vel.y) > sv:
			var s: float = fisica.rand_m11()
			s *= (1.0 - s * s) * 2.59808 * sv
			b.vel.y += s
