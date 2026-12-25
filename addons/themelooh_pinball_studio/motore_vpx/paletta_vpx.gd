# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## PALETTA DI VISUAL PINBALL X riscritta in GDScript (Pinball Editor 2D 0.36-dev, 28/11/2026, D-031).
##
## Derivato da Visual Pinball X (https://github.com/vpinball/vpinball), file src/physics/hitflipper.cpp e hitflipper.h
## — license: GPLv3+. Copyright (C) The Visual Pinball X developers (vedi CREDITS.md). Movimento (bobina con salita,
## smorzamento a fine corsa, rimbalzo sul fermo), ricerca dell'urto sulle due facce, sulla punta e sulla base, urto
## con impulso angolare e attrito, contatto a riposo: come VPX 10.8/10.9. Angoli in radianti, tempo in VPT.
## Questo file è distribuito sotto GPLv3+ come il resto dell'editor.
class_name PalettaVPX
extends UrtiVPX.Urto

const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")
const C_INTERATIONS := 20

var base: U.HitCircle                   # base rotonda (m_hitcircleBase)
var end_radius := 0.0
var flipper_radius := 0.0
var angle_start := 0.0
var angle_end := 0.0
var angle_start_gradi := 0.0             # P1f: i gradi esatti della cottura (Flipper::m_d.m_StartAngle)
var angle_end_gradi := 0.0               # P1f: Flipper::m_d.m_EndAngle
var angle_cur := 0.0
var angle_speed := 0.0
var angular_momentum := 0.0
var angular_acceleration := 0.0
var cur_torque := 0.0
var contact_torque := 0.0
var inertia := 1.0
var inertia_shape := 0.0
var zero_ang_norm := Vector2.ZERO
var direction := true
var sol_state := false                  # pulsante premuto
var is_in_contact := false
var last_hit_face := false
var last_hittime_ms := -100000
# dati del pezzo (Flipper::m_d)
var strength := 2200.0
var return_ratio := 0.058
var mass := 1.0
var ramp_up := 3.0
var torque_damping := 0.75
var torque_damping_angle := 6.0         # gradi (m_d.m_torqueDampingAngle)
var eos_angle := 0.0                    # ANGTORAD(torque_damping_angle), come hitflipper.cpp 419
var scatter_gradi := 0.0                # dispersione del pezzo in gradi (m_d.m_scatter: il ponte C++ fa ANGTORAD)
var profilo := U.Profilo.V10_8
var dati := {}                       # voce di fisica.palette (per il mondo C++)

## d = una voce di fisica.palette della cottura; box = riquadro esportato (zlow/zhigh)
func _init(d: Dictionary, zl: float, zh: float, prof: int) -> void:
	profilo = prof
	dati = d
	tipo_obj = U.Tipo.FLIPPER
	parte = str(d.get("parte", ""))
	var c: Array = d.get("centro", [0, 0])
	var baser := float(d.get("raggio_base", 21.5))
	end_radius = float(d.get("raggio_punta", 13.0))
	flipper_radius = maxf(float(d.get("lunghezza", 130.0)), 0.01)
	# ANGTORAD come parts/flipper.cpp 266: HitFlipper(..., ANGTORAD(m_d.m_StartAngle), ANGTORAD(m_d.m_EndAngle), ...)
	angle_start_gradi = float(d.get("angolo_inizio", 121.0))
	angle_end_gradi = float(d.get("angolo_fine", 70.0))
	angle_start = U.angtorad(angle_start_gradi)
	angle_end = U.angtorad(angle_end_gradi)
	strength = float(d.get("forza", 2200.0))
	return_ratio = float(d.get("ritorno", 0.058))
	mass = float(d.get("massa", 1.0))
	ramp_up = float(d.get("salita_bobina", 3.0))
	torque_damping = float(d.get("smorzamento_fine", 0.75))
	torque_damping_angle = float(d.get("angolo_smorzamento", 6.0))
	eos_angle = U.angtorad(torque_damping_angle)
	elasticity = float(d.get("elasticita", 0.8))
	elasticity_falloff = float(d.get("caduta_elasticita", 0.43))
	friction = float(d.get("attrito", 0.6))
	scatter_gradi = float(d.get("dispersione_gradi", 0.0))
	scatter = U.angtorad(scatter_gradi)         # hitflipper.cpp 178: m_scatter = ANGTORAD(m_d.m_scatter)
	base = U.HitCircle.new(Vector2(float(c[0]), float(c[1])), baser, zl, zh)
	if angle_end == angle_start:
		angle_end += 0.0001
	direction = angle_end >= angle_start
	angle_cur = angle_start
	if profilo == U.Profilo.V10_9:
		update_inertia()
	else:
		var ratio := (baser - end_radius) / flipper_radius
		inertia = (1.0 / 3.0) * mass * (flipper_radius * flipper_radius)
		zero_ang_norm = Vector2(sqrt(1.0 - ratio * ratio), -ratio)
	var r := flipper_radius + end_radius + 0.1
	bb_min = Vector3(base.center.x - r, base.center.y - r, zl)
	bb_max = Vector3(base.center.x + r, base.center.y + r, zh)

func update_inertia() -> void:
	var baser := base.radius
	var endr := end_radius
	var flipr := flipper_radius
	var ratio := (baser - endr) / flipr
	var fa := asin(ratio)
	var sin_fa := ratio
	var cos_fa := sqrt(1.0 - ratio * ratio)
	zero_ang_norm = Vector2(cos_fa, -ratio)
	var two_fa := fa + fa
	var etheta := PI - two_fa
	var btheta := PI + two_fa
	var sin2fa := sin(two_fa)
	var sin_e := sin2fa
	var sin_b := -sin2fa
	var cos_fa2 := cos_fa * cos_fa
	var a := endr * (2.0 * cos_fa)
	var b := baser * (2.0 * cos_fa)
	var ht := flipr - sin_fa * (baser - endr)
	var a_t := 0.5 * ht * (a + b)
	var i_t_c := ht * (16.0 * (ht * ht) * (a * b) + 4.0 * (ht * ht) * (a * a + b * b) + 3.0 * (a * a) * (a * a) + 6.0 * (a * a) * (b * b) + 6.0 * (a * b) * (a * a + b * b) + 3.0 * (b * b) * (b * b)) / (144.0 * (a + b))
	var xc_t := baser * sin_fa + ht * (2.0 * a + b) / (3.0 * (a + b))
	var i_t := i_t_c + a_t * xc_t * xc_t
	var a_b := 0.5 * (baser * baser) * (btheta - sin_b)
	var i_b := 0.25 * (baser * baser) * (baser * baser) * (btheta - sin_b + (2.0 / 3.0) * sin_b * cos_fa2)
	var a_e := 0.5 * (endr * endr) * (etheta - sin_e)
	var i_e_local := 0.25 * (endr * endr) * (endr * endr) * (etheta - sin_e + (2.0 / 3.0) * sin_e * cos_fa2)
	var d_e := (4.0 / 3.0) * endr * cos_fa * cos_fa2 / (etheta - sin_e)
	var i_e := i_e_local + a_e * ((flipr + d_e) * (flipr + d_e) - d_e * d_e)
	inertia_shape = (i_t + i_b + i_e) / (a_t + a_b + a_e)
	inertia = mass * inertia_shape
	angular_momentum = angle_speed * inertia

## P1f: scrittura di una proprietà fisica dallo script, come VUPIICS Flipper::put_* (src/parts/flipper.cpp) e
## Flipper::SetMass/SetReturn/SetElasticityFalloff di flipper.h. `chiave` = nome minuscolo del membro.
## Restituisce false se la chiave non è una proprietà fisica della paletta.
func imposta_proprieta(chiave: String, valore: float) -> bool:
	match chiave:
		"strength": strength = valore                                   # put_Strength: m_d.m_strength
		"elasticity": elasticity = valore                               # put_Elasticity: HitFlipper::m_elasticity
		"elasticityfalloff": elasticity_falloff = valore                # put_ElasticityFalloff
		"friction":                                                      # put_Friction: max(newVal, 0)
			friction = valore if valore > 0.0 else 0.0
		"scatter":                                                       # put_Scatter: ANGTORAD
			scatter_gradi = valore
			scatter = U.angtorad(valore)
		"return":                                                        # put_Return: saturate(0..1)
			return_ratio = clampf(valore, 0.0, 1.0)
		"rampup": ramp_up = valore                                       # put_RampUp
		"mass":                                                          # put_Mass -> FlipperMoverObject::SetMass
			mass = valore
			if profilo == U.Profilo.V10_9:
				inertia = mass * inertia_shape
			else:
				inertia = (1.0 / 3.0) * mass * (flipper_radius * flipper_radius)
		"eostorque": torque_damping = valore                             # put_EOSTorque: m_d.m_torqueDamping
		"eostorqueangle":                                                # put_EOSTorqueAngle (gradi -> radianti)
			torque_damping_angle = valore
			eos_angle = U.angtorad(valore)
		"startangle":                                                    # put_StartAngle -> SetStartAngle (clampa l'angolo vivo)
			angle_start_gradi = valore
			angle_start = U.angtorad(valore)
			var amin := minf(angle_start, angle_end)
			var amax := maxf(angle_start, angle_end)
			angle_cur = clampf(angle_cur, amin, amax)
		"endangle":                                                      # put_EndAngle -> SetEndAngle (clampa l'angolo vivo)
			angle_end_gradi = valore
			angle_end = U.angtorad(valore)
			var amin2 := minf(angle_start, angle_end)
			var amax2 := maxf(angle_start, angle_end)
			angle_cur = clampf(angle_cur, amin2, amax2)
		"enabled": enabled = valore != 0.0                               # put_Enabled -> m_flipperMover.m_enabled
		"overridephysics": return true                                   # put_OverridePhysics (in GDScript nessun set del giocatore)
		"baseradius", "endradius", "length", "x", "y": return true       # solo m_d in VPX: nessun effetto in corsa
		_: return false
	return true

## P1f: lettura di una proprietà fisica come VUPIICS Flipper::get_* (usata quando la paletta non è nel mondo C++).
func leggi_proprieta(chiave: String) -> Variant:
	match chiave:
		"strength": return strength
		"elasticity": return elasticity
		"elasticityfalloff": return elasticity_falloff
		"friction": return friction
		"scatter": return scatter_gradi
		"return": return return_ratio
		"rampup": return ramp_up
		"mass": return mass
		"eostorque": return torque_damping
		"eostorqueangle": return torque_damping_angle
		"startangle": return angle_start_gradi
		"endangle": return angle_end_gradi
		"enabled": return enabled
		"overridephysics": return 0
		"baseradius": return base.radius
		"endradius": return end_radius
		"length": return flipper_radius
		"x": return base.center.x
		"y": return base.center.y
	return null

## Pulsante (SetSolenoidState)
func premi(s: bool) -> void:
	sol_state = s

func tempo_al_fermo() -> float:
	if angle_speed == 0.0:
		return -1.0
	var amin := minf(angle_start, angle_end)
	var amax := maxf(angle_start, angle_end)
	var dist := (amax - angle_cur) if angle_speed > 0.0 else (amin - angle_cur)
	var t := dist / angle_speed
	if U.non_valido(t) or t < 0.0:
		return -1.0
	return t

func update_displacements(dtime: float) -> void:
	angle_cur += angle_speed * dtime
	var amin := minf(angle_start, angle_end)
	var amax := maxf(angle_start, angle_end)
	angle_cur = clampf(angle_cur, amin, amax)
	if absf(angle_speed) < 0.0005:
		return
	var evento := false
	if angle_cur == amax:
		evento = angle_speed > 0.0
	elif angle_cur == amin:
		evento = angle_speed < 0.0
	if evento:
		angular_momentum *= -0.3
		angle_speed = angular_momentum / inertia

func update_velocities() -> void:
	var desired := strength
	if not sol_state:
		desired *= -return_ratio
	var eos := eos_angle
	if absf(angle_cur - angle_end) < eos:
		var l := absf(angle_cur - angle_end) / eos
		l = l * l * l * l
		desired *= l + torque_damping * (1.0 - l)
	if not direction:
		desired = -desired
	var ramp := ramp_up
	if ramp <= 0.0:
		ramp = 1e6
	else:
		ramp = minf(strength / ramp, 1e6)
	if desired >= cur_torque:
		cur_torque = minf(cur_torque + ramp * U.PHYS_FACTOR, desired)
	else:
		cur_torque = maxf(cur_torque - ramp * U.PHYS_FACTOR, desired)
	var torque := cur_torque
	is_in_contact = false
	if absf(angle_speed) <= 1e-2:
		var amin := minf(angle_start, angle_end)
		var amax := maxf(angle_start, angle_end)
		if angle_cur >= amax - 1e-2 and torque > 0.0:
			angle_cur = amax
			is_in_contact = true
			contact_torque = torque
			angular_momentum = 0.0
			torque = 0.0
		elif angle_cur <= amin + 1e-2 and torque < 0.0:
			angle_cur = amin
			is_in_contact = true
			contact_torque = torque
			angular_momentum = 0.0
			torque = 0.0
	angular_momentum += U.PHYS_FACTOR * torque
	angle_speed = angular_momentum / inertia
	angular_acceleration = torque / inertia

func apply_impulse(rot_i: Vector3) -> void:
	angular_momentum += rot_i.z
	angle_speed = angular_momentum / inertia

func surface_velocity(p: Vector3) -> Vector3:
	return Vector3(-angle_speed * p.y, angle_speed * p.x, 0.0)

func surface_acceleration(p: Vector3) -> Vector3:
	var av2 := angle_speed * angle_speed
	return Vector3(-angular_acceleration * p.y, angular_acceleration * p.x, 0.0) + Vector3(-av2 * p.x, -av2 * p.y, 0.0)

func calc_bbox() -> void:
	pass

# ------------------------------------------------------------------------------------------------- ricerca dell'urto
func hit_test(b, dtime: float, c: U.Coll) -> float:
	if not enabled:
		return -1.0
	var lf := last_hit_face
	var t := _face(b, dtime, c, lf)
	if t >= 0.0:
		return t
	t = _face(b, dtime, c, not lf)
	if t >= 0.0:
		last_hit_face = not lf
		return t
	t = _end(b, dtime, c)
	if t >= 0.0:
		return t
	t = base.hit_test(b, dtime, c)
	if t >= 0.0:
		return t
	return -1.0

func _end(b, dtime: float, c: U.Coll) -> float:
	var anglespeed := angle_speed
	var fb := base.center
	var amin := minf(angle_start, angle_end)
	var amax := maxf(angle_start, angle_end)
	var fer := end_radius
	var brer: float = fer + b.radius
	var bx: float = b.pos.x
	var by: float = b.pos.y
	var bvx: float = b.vel.x
	var bvy: float = b.vel.y
	var vp := Vector2(0.0, -flipper_radius)
	var bvtx := 0.0
	var bvty := 0.0
	var contact_ang := 0.0
	var bfend := 0.0
	var cbcedist := 0.0
	var t0 := 0.0
	var t1 := 0.0
	var d0 := 0.0
	var d1 := 0.0
	var dp := 0.0
	var t := 0.0
	var k := 1
	while k <= C_INTERATIONS:
		contact_ang = clampf(angle_cur + anglespeed * t, amin, amax)
		var rs := sin(contact_ang)
		var rc := cos(contact_ang)
		var vt := Vector2(vp.x * rc - vp.y * rs + fb.x, vp.y * rc + vp.x * rs + fb.y)
		bvtx = bx + bvx * t - vt.x
		bvty = by + bvy * t - vt.y
		cbcedist = sqrt(bvtx * bvtx + bvty * bvty)
		bfend = cbcedist - brer
		if absf(bfend) <= U.C_PRECISION:
			break
		if k == 1:
			if bfend < -(b.radius + fer):
				return -1.0
			if bfend <= U.PHYS_TOUCH:
				break
			t0 = dtime; t1 = dtime; d0 = 0.0; d1 = bfend
		elif k == 2:
			if dp * bfend > 0.0:
				return -1.0
			t0 = 0.0; t1 = dtime; d0 = dp; d1 = bfend
		else:
			if bfend * d0 <= 0.0:
				t1 = t; d1 = bfend
				if dp * bfend > 0.0:
					d0 *= 0.5
			else:
				t0 = t; d0 = bfend
				if dp * bfend > 0.0:
					d1 *= 0.5
		t = t0 - d0 * (t1 - t0) / (d1 - d0)
		dp = bfend
		k += 1
	if U.non_valido(t) or t < 0.0 or t > dtime or (k > C_INTERATIONS and absf(bfend) > b.radius * 0.25):
		return -1.0
	var hitz: float = b.pos.z + b.vel.z * t
	if hitz + b.radius * 0.5 < bb_min.z or hitz - b.radius * 0.5 > bb_max.z:
		return -1.0
	var inv := 1.0 / cbcedist
	c.hitnormal = Vector3(bvtx * inv, bvty * inv, 0.0)
	var dist := Vector2(bx + bvx * t - b.radius * c.hitnormal.x - fb.x, by + bvy * t - b.radius * c.hitnormal.y - fb.y)
	var distance := dist.length()
	if (contact_ang >= amax and anglespeed > 0.0) or (contact_ang <= amin and anglespeed < 0.0):
		anglespeed = 0.0
	var invd := 1.0 / distance
	var hv := Vector2(-dist.y * invd, dist.x * invd)
	var dv := Vector2(bvx - hv.x * anglespeed * distance, bvy - hv.y * anglespeed * distance)
	var bnv := dv.x * c.hitnormal.x + dv.y * c.hitnormal.y
	if bnv >= 0.0:
		return -1.0
	c.is_contact = absf(bnv) <= U.C_CONTACTVEL and bfend <= U.PHYS_TOUCH
	if c.is_contact:
		c.hit_org_normalvelocity = bnv
	c.hitdistance = bfend
	return t

func _face(b, dtime: float, c: U.Coll, face1: bool) -> float:
	var anglespeed := angle_speed
	var fb := base.center
	var fer := end_radius
	var amin := minf(angle_start, angle_end)
	var amax := maxf(angle_start, angle_end)
	var bvx: float = b.vel.x
	var bvy: float = b.vel.y
	var ffnx := zero_ang_norm.x
	if face1:
		ffnx = -ffnx
	var ffny := zero_ang_norm.y
	var vp := Vector2(base.radius * ffnx, base.radius * ffny)
	var F := Vector2.ZERO
	var bffnd := 0.0
	var bvtx := 0.0
	var bvty := 0.0
	var contact_ang := 0.0
	var t0 := 0.0
	var t1 := 0.0
	var d0 := 0.0
	var d1 := 0.0
	var dp := 0.0
	var t := 0.0
	var k := 1
	while k <= C_INTERATIONS:
		contact_ang = clampf(angle_cur + anglespeed * t, amin, amax)
		var rs := sin(contact_ang)
		var rc := cos(contact_ang)
		F = Vector2(ffnx * rc - ffny * rs, ffny * rc + ffnx * rs)
		var vt := Vector2(vp.x * rc - vp.y * rs + fb.x, vp.y * rc + vp.x * rs + fb.y)
		bvtx = b.pos.x + bvx * t - vt.x
		bvty = b.pos.y + bvy * t - vt.y
		bffnd = bvtx * F.x + bvty * F.y - b.radius
		if absf(bffnd) <= U.C_PRECISION:
			break
		if k == 1:
			if bffnd < -(b.radius + fer):
				return -1.0
			if bffnd <= U.PHYS_TOUCH:
				break
			t0 = dtime; t1 = dtime; d0 = 0.0; d1 = bffnd
		elif k == 2:
			if dp * bffnd > 0.0:
				return -1.0
			t0 = 0.0; t1 = dtime; d0 = dp; d1 = bffnd
		else:
			if bffnd * d0 <= 0.0:
				t1 = t; d1 = bffnd
				if dp * bffnd > 0.0:
					d0 *= 0.5
			else:
				t0 = t; d0 = bffnd
				if dp * bffnd > 0.0:
					d1 *= 0.5
		t = t0 - d0 * (t1 - t0) / (d1 - d0)
		dp = bffnd
		k += 1
	if U.non_valido(t) or t < 0.0 or t > dtime or (k > C_INTERATIONS and absf(bffnd) > b.radius * 0.25):
		return -1.0
	var T := Vector2(-F.y, F.x) if face1 else Vector2(F.y, -F.x)
	var bfftd := bvtx * T.x + bvty * T.y
	var ln := flipper_radius * zero_ang_norm.x
	if bfftd < -U.C_TOL_ENDPNTS or bfftd > ln + U.C_TOL_ENDPNTS:
		return -1.0
	var hitz: float = b.pos.z + b.vel.z * t
	if hitz + b.radius * 0.5 < bb_min.z or hitz - b.radius * 0.5 > bb_max.z:
		return -1.0
	c.hitnormal = Vector3(F.x, F.y, 0.0)
	var dist := Vector2(b.pos.x + bvx * t - b.radius * F.x - fb.x, b.pos.y + bvy * t - b.radius * F.y - fb.y)
	var distance := dist.length()
	var invd := 1.0 / distance
	var hv := Vector2(-dist.y * invd, dist.x * invd)
	if (contact_ang >= amax and anglespeed > 0.0) or (contact_ang <= amin and anglespeed < 0.0):
		anglespeed = 0.0
	var dv := Vector2(bvx - hv.x * (anglespeed * distance), bvy - hv.y * (anglespeed * distance))
	var bnv := dv.x * c.hitnormal.x + dv.y * c.hitnormal.y
	c.is_contact = absf(bnv) <= U.C_CONTACTVEL and bffnd <= U.PHYS_TOUCH
	if c.is_contact:
		c.hit_org_normalvelocity = bnv
	elif bnv > U.C_LOWNORMVEL:
		return -1.0
	c.hitdistance = bffnd
	return t

# ------------------------------------------------------------------------------------------------- urto e contatto
func collide(c: U.Coll) -> void:
	var b = c.palla
	var n := c.hitnormal
	var rB: Vector3 = -b.radius * n
	var hit_pos: Vector3 = b.pos + rB
	var cF := Vector3(base.center.x, base.center.y, b.pos.z)
	var rF := hit_pos - cF
	var vB: Vector3 = b.surface_velocity(rB)
	var vF := surface_velocity(rF)
	var vrel := vB - vF
	var bnv := n.dot(vrel)
	if bnv >= -U.C_LOWNORMVEL:
		if bnv > U.C_LOWNORMVEL:
			return
		if c.hitdistance < -U.C_EMBEDDED:
			bnv = -U.C_EMBEDSHOT
		else:
			return
	var hdist := -U.C_DISP_GAIN * c.hitdistance
	if hdist > 1.0e-4:
		b.pos += minf(hdist, U.C_DISP_LIMIT) * c.hitnormal
	var ang_resp := rF.cross(n)
	var ang_imp := -ang_resp.z
	var scaling := 1.0
	if is_in_contact and contact_torque * ang_imp >= 0.0:
		ang_resp = Vector3.ZERO
		scaling = 0.5
	var eps := U.elasticita_con_calo(elasticity, elasticity_falloff, bnv)
	var inv_mass: float = 1.0 / b.mass
	var impulse := -(1.0 + eps) * bnv / (inv_mass + n.dot((ang_resp / inertia).cross(rF)))
	var flip_imp := -(impulse * scaling) * n
	var rot_i := rF.cross(flip_imp)
	if is_in_contact and rot_i.z * contact_torque < 0.0:
		var recoil := -rot_i.z / contact_torque
		var bnv_after := bnv + impulse * inv_mass
		if recoil <= 0.5 or bnv_after > 0.0:
			impulse = -(1.0 + eps) * bnv * b.mass
			rot_i = Vector3.ZERO
	b.vel += (impulse * inv_mass) * n
	apply_impulse(rot_i)
	var tangent := vrel - vrel.dot(n) * n
	var tsq := tangent.length_squared()
	if tsq > 1e-6:
		tangent /= sqrt(tsq)
		var vt := vrel.dot(tangent)
		var crossB := rB.cross(tangent)
		var kt: float = inv_mass + tangent.dot((crossB / b.inerzia()).cross(rB))
		var crossF := rF.cross(tangent)
		kt += tangent.dot((crossF / inertia).cross(rF))
		var max_fric := maxf(friction, 0.0) * maxf(impulse, 0.0)
		var jt := clampf(-vt / kt, -max_fric, max_fric)
		b.apply_surface_impulse(jt * crossB, jt * tangent)
		apply_impulse(-jt * crossF)
	if fisica and bnv < -0.25 and fisica.tempo_ms - last_hittime_ms > 250:
		fisica.evento("paletta", parte, b, -bnv)   # hitflipper.cpp 1046: flipperHit = -bnv
	if fisica:
		last_hittime_ms = fisica.tempo_ms

func contact(c: U.Coll, dtime: float) -> void:
	var b = c.palla
	var n := c.hitnormal
	if c.hitdistance < -U.C_EMBEDDED:
		b.vel += n * 0.1
	var rB: Vector3 = -b.radius * n
	var hit_pos: Vector3 = b.pos + rB
	var cF := Vector3(base.center.x, base.center.y, b.pos.z)
	var rF := hit_pos - cF
	var vB: Vector3 = b.surface_velocity(rB)
	var vF := surface_velocity(rF)
	var vrel := vB - vF
	var norm_vel := vrel.dot(n)
	if norm_vel > U.C_CONTACTVEL:
		return
	var aB: Vector3 = b.surface_acceleration(rB)
	var aF := surface_acceleration(rF)
	var arel := aB - aF
	var nderiv := Vector3(-angle_speed * n.y, angle_speed * n.x, 0.0)
	var norm_acc: float
	if profilo == U.Profilo.V10_9:
		norm_acc = (fisica.gravita + fisica.accel_mobile - aF).dot(n) + 2.0 * nderiv.dot(vrel)
	else:
		norm_acc = arel.dot(n) + 2.0 * nderiv.dot(vrel)
	if norm_acc >= 0.0:
		return
	var inv_mass: float = 1.0 / b.mass
	var aBc := inv_mass * n
	var cross := rF.cross(-n)
	var aFc := (cross / inertia).cross(rF)
	var cfa := n.dot(aBc - aFc)
	var j := -norm_acc / cfa
	b.vel += ((j * dtime) * inv_mass - c.hit_org_normalvelocity) * n
	apply_impulse((j * dtime) * cross)
	var slip := vrel - norm_vel * n
	var max_fric := j * maxf(friction, 0.0)
	var slipspeed := slip.length()
	var slip_dir: Vector3
	var crossF: Vector3
	var numer: float
	var denomF: float
	if slipspeed < U.C_PRECISION:
		var slip_acc := arel - arel.dot(n) * n
		if slip_acc.length_squared() < 1e-6:
			return
		slip_dir = slip_acc.normalized()
		numer = -slip_dir.dot(arel)
		crossF = rF.cross(slip_dir)
		denomF = slip_dir.dot((crossF / (inertia if profilo == U.Profilo.V10_9 else -inertia)).cross(rF))
	else:
		slip_dir = slip / slipspeed
		numer = -slip_dir.dot(vrel)
		crossF = rF.cross(slip_dir)
		denomF = slip_dir.dot((crossF / inertia).cross(rF))
	var crossB := rB.cross(slip_dir)
	var denomB: float = inv_mass + slip_dir.dot((crossB / b.inerzia()).cross(rB))
	var fric := clampf(numer / (denomB + denomF), -max_fric, max_fric)
	b.apply_surface_impulse((dtime * fric) * crossB, (dtime * fric) * slip_dir)
	apply_impulse(-(dtime * fric) * crossF)
