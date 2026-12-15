# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## PALLINA DI VISUAL PINBALL X riscritta in GDScript (Pinball Editor 2D 0.36-dev, 28/11/2026, D-031).
##
## Derivato da Visual Pinball X (https://github.com/vpinball/vpinball), file src/physics/hitball.cpp e hitball.h —
## license: GPLv3+. Copyright (C) The Visual Pinball X developers (vedi CREDITS.md). Fisica di VPX 10.8/10.9 così
## com'è (urto con le pareti, attrito con rotazione, contatti a riposo, urti tra palline), unità VPX.
## Questo file è distribuito sotto GPLv3+ come il resto dell'editor.
class_name PallaVPX
extends UrtiVPX.Urto

const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")

var pos := Vector3.ZERO
var vel := Vector3.ZERO
var angmom := Vector3.ZERO           # momento angolare
var orientamento := Basis.IDENTITY
var radius := 25.0
var mass := 1.0
var locked_in_kicker := false
var coll := U.Coll.new()             # urto più vicino trovato in questo giro
var vol_objs: Array = []             # sensori e buche in cui la pallina si trova
var last_event_pos := Vector3(-10000, -10000, -10000)
var last_event_sqr_dist := 0.0
var old_pos: Array = []              # posizioni ogni 10 ms, ultime 10 (per lo «spin hack» di VPX)
var contact_delta_v := Vector3.ZERO
var old_vel := Vector3.ZERO           # m_oldVel: solo per lo smusso delle buche (kicker.cpp)
var id := 0

func _init() -> void:
	tipo_obj = U.Tipo.BALL
	friction = U.C_BALL_BALL_FRICTION
	coll.palla = self
	old_pos.resize(10)
	for i in 10:
		old_pos[i] = null

func inerzia() -> float:
	return 2.0 / 5.0 * radius * radius * mass

func on_physic_step(t_ms: int) -> void:
	old_pos[int(t_ms / 10) % 10] = pos

func old_position(t_ms: int):
	if t_ms < 0:
		return null
	return old_pos[int(t_ms / 10) % 10]

func calc_bbox() -> void:
	var vl := vel.length() + radius + 0.05
	bb_min = pos - Vector3(vl, vl, vl)
	bb_max = pos + Vector3(vl, vl, vl)

func surface_velocity(surf_p: Vector3) -> Vector3:
	return vel + (angmom / inerzia()).cross(surf_p)

func surface_acceleration(surf_p: Vector3) -> Vector3:
	var av := angmom / inerzia()
	var g: Vector3 = fisica.gravita
	var linear: Vector3 = (g if fisica.profilo == U.Profilo.V10_9 else g / mass) + fisica.accel_mobile
	return linear + av.cross(av.cross(surf_p))

func apply_surface_impulse(rot_i: Vector3, impulse: Vector3) -> void:
	vel += impulse / mass
	angmom += rot_i

## Collide3DWall
func collide_3d_wall(n: Vector3, el: float, calo: float, fric: float, scatter_angle: float) -> void:
	var dot := vel.dot(n)
	if dot >= -U.C_LOWNORMVEL:
		if dot > U.C_LOWNORMVEL:
			return
		if coll.hitdistance < -U.C_EMBEDDED:
			dot = -U.C_EMBEDSHOT
		else:
			return
	var hdist := -U.C_DISP_GAIN * coll.hitdistance
	if hdist > 1.0e-4:
		if hdist > U.C_DISP_LIMIT:
			hdist = U.C_DISP_LIMIT
		pos += hdist * n
	var reaction := mass * absf(dot)
	el = U.elasticita_con_calo(el, calo, dot)
	dot *= -(1.0 + el)
	vel += dot * n
	var surf_p := -radius * n
	var sv := surface_velocity(surf_p)
	var tangent := sv - sv.dot(n) * n
	var tsq := tangent.length_squared()
	if tsq > 1e-6:
		tangent /= sqrt(tsq)
		var vt := sv.dot(tangent)
		var cr := surf_p.cross(tangent)
		var kt := 1.0 / mass + tangent.dot((cr / inerzia()).cross(surf_p))
		var max_fric := maxf(fric, 0.0) * reaction
		var jt := clampf(-vt / kt, -max_fric, max_fric)
		if not U.non_valido(jt):
			apply_surface_impulse(jt * cr, jt * tangent)
	if scatter_angle < 0.0:
		scatter_angle = fisica.hard_scatter
	scatter_angle *= fisica.difficolta
	if dot > 1.0 and scatter_angle > 1.0e-5:
		var s: float = fisica.rand_m11()
		s *= (1.0 - s * s) * 2.59808 * scatter_angle
		if fisica._traccia_urti:
			print("  DEVIAZIONE CASUALE ms %d: %.2f gradi (massimo %.2f)" % [fisica.tempo_ms, rad_to_deg(s), rad_to_deg(scatter_angle)])
		var rs := sin(s)
		var rc := cos(s)
		var vx := vel.x
		var vy := vel.y
		vel.x = vx * rc - vy * rs
		vel.y = vy * rc + vx * rs

## HitBall::HitTest: questa pallina (self = l'altra) contro la pallina b che si muove
func hit_test(b, dtime: float, c: U.Coll) -> float:
	var d: Vector3 = pos - b.pos
	var dv: Vector3 = vel - b.vel
	var bcddsq := d.length_squared()
	var bcdd := sqrt(bcddsq)
	var bb := dv.dot(d)
	var bnv := bb / bcdd
	if bnv > U.C_LOWNORMVEL:
		return -1.0
	var total: float = b.radius + radius
	var bnd := bcdd - total
	var hittime := 0.0
	var is_contact := false
	if bnd <= U.PHYS_TOUCH:
		if bnd < b.radius * -2.0:
			return -1.0
		hittime = 0.0
		is_contact = absf(bnv) <= U.C_CONTACTVEL and bnd > -0.5
	else:
		var a := dv.length_squared()
		if a < 1.0e-8:
			return -1.0
		var q := U.quadratica(a, 2.0 * bb, bcddsq - total * total)
		if not q[0]:
			return -1.0
		var t1: float = q[1]
		var t2: float = q[2]
		hittime = maxf(t1, t2) if t1 * t2 < 0.0 else minf(t1, t2)
	if U.non_valido(hittime) or hittime < 0.0 or hittime > dtime:
		return -1.0
	var hit_pos: Vector3 = b.pos + hittime * b.vel
	var hn: Vector3 = hit_pos - (pos + hittime * vel)
	if hn.length_squared() == 0.0:
		return -1.0
	c.hitnormal = hn.normalized()
	c.hitdistance = bnd
	c.is_contact = is_contact
	if is_contact:
		c.hit_org_normalvelocity = bnv
	return hittime

## HitBall::Collide (urto tra due palline)
func collide(c: U.Coll) -> void:
	var pb = c.palla
	var swap: bool = fisica.scambia_palline
	if ((swap and pb.id >= id) or ((not swap) and pb.id <= id)) and not locked_in_kicker:
		return
	var vrel: Vector3 = pb.vel - vel
	var vn := c.hitnormal
	var dot := vrel.dot(vn)
	var impact := -dot
	if dot >= -U.C_LOWNORMVEL:
		if dot > U.C_LOWNORMVEL:
			return
		if c.hitdistance < -U.C_EMBEDDED:
			dot = -U.C_EMBEDSHOT
		else:
			return
	if dot < -0.25:
		fisica.evento("palline", "", pb)
	if impact > 0.25 or c.hitdistance < -0.5:
		var edist := -U.C_DISP_GAIN * c.hitdistance
		if edist > 1.0e-4:
			edist = minf(edist, U.C_DISP_LIMIT)
			if not locked_in_kicker:
				edist *= 0.5
			pb.pos += edist * vn
		edist = -U.C_DISP_GAIN * coll.hitdistance
		if (not locked_in_kicker) and edist > 1.0e-4:
			edist = minf(edist, U.C_DISP_LIMIT) * 0.5
			pos -= edist * vn
	var my_inv := 0.0 if locked_in_kicker else 1.0 / mass
	var p_inv: float = 1.0 / pb.mass
	var rest := 0.8 if dot < -0.25 else 0.0
	var imp := -(1.0 + rest) * dot / (my_inv + p_inv)
	if not locked_in_kicker:
		vel -= (imp * my_inv) * vn
	pb.vel += (imp * p_inv) * vn

func contact(c: U.Coll, dtime: float) -> void:
	c.palla.handle_static_contact(c, friction, dtime, self)

## HandleStaticContact
func handle_static_contact(c: U.Coll, fric: float, dtime: float, other) -> void:
	var norm_vel := vel.dot(c.hitnormal)
	var p109: bool = fisica.profilo == U.Profilo.V10_9
	var vel_before := vel
	var approach: float = (other.vel - vel).dot(c.hitnormal) if other else -norm_vel
	if approach > -U.C_CONTACTVEL:
		var normal_force: float
		if other:
			var max_cancel: float = U.C_CONTACTVEL + maxf(-fisica.gravita.dot(c.hitnormal), 0.0) * U.PHYS_FACTOR
			normal_force = maxf(0.0, minf(-norm_vel, max_cancel))
		else:
			var fe_: Vector3 = mass * (fisica.gravita + fisica.accel_mobile)
			var dot := fe_.dot(c.hitnormal)
			if p109:
				var hnv := c.hit_org_normalvelocity + contact_delta_v.dot(c.hitnormal)
				normal_force = maxf(0.0, -(dot * dtime + hnv * mass) / mass)
			else:
				normal_force = maxf(0.0, -(dot * dtime + c.hit_org_normalvelocity))
		vel += normal_force * c.hitnormal
		if (other or p109) and not locked_in_kicker and c.hitdistance < 0.0:
			pos += minf(-0.5 * c.hitdistance, 0.02) * c.hitnormal
		apply_friction(c.hitnormal, dtime, fric, normal_force, other)
		if p109:
			var dvv := vel - vel_before
			if not other:
				dvv -= dvv.dot(c.hitnormal) * c.hitnormal
			contact_delta_v += dvv

func apply_friction(n: Vector3, dtime: float, fric: float, normal_impulse: float, other) -> void:
	var surf_p := -radius * n
	var fixed: bool = other != null or fisica.profilo == U.Profilo.V10_9
	var sv := surface_velocity(surf_p)
	var other_inv := 0.0
	if other:
		sv -= other.surface_velocity(other.radius * n)
		if not other.locked_in_kicker:
			other_inv = 1.0 / other.mass + other.radius * other.radius / other.inerzia()
	var slip := sv - sv.dot(n) * n
	var max_imp: float
	if fixed:
		max_imp = maxf(fric, 0.0) * mass * normal_impulse
	else:
		max_imp = maxf(fric, 0.0) * mass * maxf(-(fisica.gravita + fisica.accel_mobile).dot(n), 0.0)
	var slipspeed := slip.length()
	var slip_dir: Vector3
	var numer: float
	var numer_scale := dtime
	var norm_vel := vel.dot(n)
	var slow: bool = (norm_vel <= 0.025 and n.z > 0.5) if fixed else (norm_vel <= 0.025)
	if slow or slipspeed < U.C_PRECISION:
		var sa := surface_acceleration(surf_p)
		var slip_acc := sa - sa.dot(n) * n
		if slip_acc.length_squared() < 1e-6:
			return
		slip_dir = slip_acc.normalized()
		numer = -slip_dir.dot(sa)
		other_inv = 0.0
	else:
		slip_dir = slip / slipspeed
		numer = -slip_dir.dot(sv)
		numer_scale = 1.0
	var cp := surf_p.cross(slip_dir)
	var denom := 1.0 / mass + slip_dir.dot((cp / inerzia()).cross(surf_p)) + other_inv
	var fi: float
	if fixed:
		fi = clampf(numer_scale * numer / denom, -max_imp, max_imp)
	else:
		fi = dtime * clampf(numer / denom, -max_imp, max_imp)
	if not U.non_valido(fi):
		apply_surface_impulse(fi * cp, fi * slip_dir)

func update_displacements(dtime: float) -> void:
	if locked_in_kicker:
		return
	var ds := dtime * vel
	pos += ds
	last_event_sqr_dist += ds.length_squared()

func update_velocities() -> void:
	if locked_in_kicker:
		return
	vel += U.PHYS_FACTOR * fisica.gravita
	vel += U.PHYS_FACTOR * fisica.accel_mobile
