# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## OGGETTI D'URTO DI VISUAL PINBALL X riscritti in GDScript (Pinball Editor 2D 0.36-dev, 28/11/2026, D-031).
##
## Derivato da Visual Pinball X (https://github.com/vpinball/vpinball), file src/physics/collide.cpp, collide.h,
## collideex.cpp, hitball.cpp — license: GPLv3+. Copyright (C) The Visual Pinball X developers (vedi CREDITS.md).
## Riscrittura fedele della fisica in vigore in VPX 10.8/10.9 (NEW_PHYSICS spento, come nelle build ufficiali):
## stesse unità (VPU = 0,53975 mm, VPT = 10 ms), stesse costanti, stesso ordine delle operazioni.
## Questo file è distribuito sotto GPLv3+ come il resto dell'editor.
class_name UrtiVPX

# --- costanti di physconst.h -------------------------------------------------------------------------------------
const PHYS_FACTOR := 0.1            # passo fisico (1 ms) in VPT
const PHYS_TOUCH := 0.05
const PHYS_SKIN := 25.0
const C_LOWNORMVEL := 0.0001
const C_CONTACTVEL := 0.099
const C_PRECISION := 0.01
const C_TOL_ENDPNTS := 0.0
const C_TOL_RADIUS := 0.005
const C_VOLUME_EDGE_TOL := 0.01
const C_EMBEDDED := 0.0
const C_EMBEDSHOT := 0.05
const C_DISP_GAIN := 0.9875
const C_DISP_LIMIT := 5.0
const STATICTIME := 0.02
const STATICCNTS := 10
const GRAVITYCONST := 1.81751
const C_BALL_BALL_FRICTION := 0.1

enum Profilo { V10_8 = 0, V10_9 = 1 }
## tipi di oggetto che cambiano il comportamento (m_ObjType di VPX); l'ordine conta: >= TRIGGER = sensori e buche
enum Tipo { NORMALE, BALL, FLIPPER, PLUNGER, SPINNER, GATE, HIT_TARGET, PRIMITIVE, TRIGGER, KICKER }

## Evento d'urto (CollisionEvent)
class Coll:
	var palla = null                # PallaVPX
	var obj = null                  # Urto
	var hittime := 0.0
	var hitdistance := 0.0
	var hitnormal := Vector3.ZERO
	var hit_org_normalvelocity := 0.0
	var is_contact := false
	var hitflag := false            # sensori: true = la pallina esce
	var hitvel := Vector2.ZERO      # velocità del pezzo nel punto d'urto (molla)
	func copia() -> Coll:
		var c := Coll.new()
		c.palla = palla; c.obj = obj; c.hittime = hittime; c.hitdistance = hitdistance; c.hitnormal = hitnormal
		c.hit_org_normalvelocity = hit_org_normalvelocity; c.is_contact = is_contact; c.hitflag = hitflag
		c.hitvel = hitvel
		return c

static func elasticita_con_calo(el: float, calo: float, vel: float) -> float:
	if calo > 0.0:
		return el / (1.0 + calo * absf(vel) * (1.0 / 18.53))
	return el

## SolveQuadraticEq di VPX: [ok, t1, t2]
static func quadratica(a: float, b: float, c: float) -> Array:
	var d := b * b - 4.0 * a * c
	if d < 0.0:
		return [false, 0.0, 0.0]
	d = sqrt(d)
	var inv := -0.5 / a
	return [true, (b + d) * inv, (b - d) * inv]

static func non_valido(x: float) -> bool:
	return is_nan(x) or is_inf(x)

# --- gradi → radianti come VPX (S3c, 17/12/2026) ----------------------------------------------------------------
## Numero in precisione singola, cioè il «float» del C++ (GDScript non ha un cast: lo fa PackedFloat32Array).
static func f32(x: float) -> float:
	return PackedFloat32Array([x])[0]

## ANGTORAD di VUPIICS (src/core/def.h 403): `#define ANGTORAD(x) ((x) * (float)(M_PI/180.0))`.
## Sono due float32 moltiplicati e arrotondati a float32: il prodotto di due float32 in doppia è esatto (24 + 24 bit
## < 53), quindi `f32(f32(gradi) * f32(M_PI/180.0))` dà il valore di ANGTORAD bit per bit.
## Va usata dove VPX converte in radianti un angolo in gradi per la fisica. `deg_to_rad()` di GDScript è in doppia e
## cambia l'ultimo bit (204° → 3.56047153 in VPX, 3.56047177 con deg_to_rad): la paletta a riposo si sposta di quel
static func angtorad(gradi: float) -> float:
	return f32(PackedFloat32Array([gradi])[0] * PackedFloat32Array([PI / 180.0])[0])

# ================================================================================================================
## Oggetto d'urto (HitObject)
class Urto:
	var fisica = null               # FisicaVPX
	var parte := ""                 # nome del pezzo VPX (per gli eventi)
	var tipo_obj := Tipo.NORMALE
	var enabled := true
	var elasticity := 0.3
	var elasticity_falloff := 0.0
	var friction := 0.3
	var scatter := 0.0              # radianti
	var threshold := 0.0
	var fe := true                  # manda eventi
	var bersaglio = null            # BersagliVPX.Bersaglio del pezzo (solo ruolo «bersaglio»)
	var indice_nativo := -1         # posto nella parte C++ (StaticiVPX), -1 = provato in GDScript
	var ordine := -1                # posto nella lista di costruzione di VPX (cottura «ordine_urti» = «costruzione»)
	var bb_min := Vector3.ZERO      # riquadro (left, top, zlow)
	var bb_max := Vector3.ZERO      # (right, bottom, zhigh)

	func hit_test(_b, _dtime: float, _c: Coll) -> float:
		return -1.0
	func collide(_c: Coll) -> void:
		pass
	func contact(c: Coll, dtime: float) -> void:
		c.palla.handle_static_contact(c, friction, dtime, null)
	func calc_bbox() -> void:
		pass
	func profilo109() -> bool:
		return fisica != null and fisica.profilo == Profilo.V10_9
	## chiave nel volume della pallina: il PEZZO (un sensore fatto di più segmenti è uno solo), come m_obj in VPX
	func chiave():
		return parte if parte != "" else self
	## evento d'urto di primitive e bersagli (HitTriangle / HitLine3D / HitPoint::Collide di VPX): un bersaglio
	## abbattuto non manda niente; uno in piedi colpito oltre la soglia comincia a scendere
	func evento_urto(b, dot: float) -> void:
		if not fe or dot < threshold:
			return
		if tipo_obj == Tipo.PRIMITIVE:
			fire_hit_event(b)
		elif tipo_obj == Tipo.HIT_TARGET and (bersaglio == null or not bersaglio.is_dropped):
			if bersaglio != null:
				bersaglio.hit_event = true
			fire_hit_event(b)

	func fire_hit_event(b) -> void:
		if parte == "" or not fe or not enabled:
			return
		if b.last_event_sqr_dist < 0.5:
			var dist_ls: float = (b.last_event_pos - b.pos).length_squared()
			var nd := 0.0 if tipo_obj == Tipo.HIT_TARGET else 0.25
			if dist_ls <= nd:
				return
		b.last_event_sqr_dist = 0.0
		b.last_event_pos = b.pos
		if fisica:
			fisica.evento("colpito", parte, b)

# ================================================================================================================
## Segmento verticale (LineSeg): muri, gomme, bordi
class LineSeg extends Urto:
	var v1 := Vector2.ZERO
	var v2 := Vector2.ZERO
	var normal := Vector2.ZERO
	var length := 0.0
	var ball_radius_end_tolerance := false

	func _init(p1: Vector2, p2: Vector2, zlow: float, zhigh: float) -> void:
		v1 = p1
		v2 = p2
		bb_min.z = zlow
		bb_max.z = zhigh
		calc_normal_and_length()
		calc_bbox()

	func calc_normal_and_length() -> void:
		var vt := v1 - v2
		length = vt.length()
		var inv := 1.0 / length
		normal = Vector2(vt.y * inv, -vt.x * inv)

	func calc_bbox() -> void:
		bb_min.x = minf(v1.x, v2.x); bb_max.x = maxf(v1.x, v2.x)
		bb_min.y = minf(v1.y, v2.y); bb_max.y = maxf(v1.y, v2.y)

	func hit_test_basic(b, dtime: float, c: Coll, direction: bool, lateral: bool, rigid: bool) -> float:
		if not enabled or b.locked_in_kicker:
			return -1.0
		var bvx: float = b.vel.x
		var bvy: float = b.vel.y
		var bnv := bvx * normal.x + bvy * normal.y
		var un_hit := bnv > C_LOWNORMVEL
		if direction and un_hit:
			return -1.0
		var bx: float = b.pos.x
		var by: float = b.pos.y
		var rolling: float = b.radius if lateral else C_TOL_RADIUS
		var bcpd := (bx - v1.x) * normal.x + (by - v1.y) * normal.y
		var bnd := bcpd - rolling
		if tipo_obj == Tipo.SPINNER or tipo_obj == Tipo.GATE:
			bnd = bcpd + rolling
		var inside := bnd <= 0.0
		var p109 := profilo109()
		var hittime := 0.0
		if rigid:
			if bnd < -b.radius or (lateral and bcpd < 0.0):
				return -1.0
			if lateral and bnd <= PHYS_TOUCH:
				if inside or absf(bnv) > C_CONTACTVEL or bnd <= -PHYS_TOUCH:
					hittime = 0.0
				else:
					hittime = 0.0 if p109 else bnd * (1.0 / (2.0 * PHYS_TOUCH)) + 0.5
			elif absf(bnv) > C_LOWNORMVEL:
				hittime = bnd / -bnv
			else:
				return -1.0
		else:
			if bnv * bnd >= 0.0:
				var dentro: bool = b.vol_objs.has(chiave())
				if tipo_obj != Tipo.TRIGGER or absf(bnd) >= b.radius * 0.5 or (p109 and absf(bnd) <= C_VOLUME_EDGE_TOL) or (inside != (not dentro)):
					return -1.0
				hittime = 0.0
				un_hit = not inside
			else:
				hittime = bnd / -bnv
				if p109 and tipo_obj == Tipo.TRIGGER:
					un_hit = bnv > 0.0
					if un_hit == (not b.vol_objs.has(chiave())):
						return -1.0
		if UrtiVPX.non_valido(hittime) or hittime < 0.0 or hittime > dtime:
			return -1.0
		var btv := bvx * normal.y - bvy * normal.x
		var btd := (bx - v1.x) * normal.y - (by - v1.y) * normal.x + btv * hittime
		var end_tol: float = b.radius if ball_radius_end_tolerance else C_TOL_ENDPNTS
		if btd < -end_tol or btd > length + end_tol:
			return -1.0
		if not rigid:
			c.hitflag = un_hit
		var hitz: float = b.pos.z + b.vel.z * hittime
		if hitz + b.radius * 0.5 < bb_min.z or hitz - b.radius * 0.5 > bb_max.z:
			return -1.0
		c.hitnormal = Vector3(normal.x, normal.y, 0.0)
		c.hitdistance = bnd
		c.is_contact = absf(bnv) <= C_CONTACTVEL and absf(bnd) <= PHYS_TOUCH
		if c.is_contact:
			c.hit_org_normalvelocity = bnv
		return hittime

	func hit_test(b, dtime: float, c: Coll) -> float:
		return hit_test_basic(b, dtime, c, true, true, true)

	func collide(c: Coll) -> void:
		var dot := c.hitnormal.dot(c.palla.vel)
		c.palla.collide_3d_wall(c.hitnormal, elasticity, elasticity_falloff, friction, scatter)
		if dot <= -threshold:
			fire_hit_event(c.palla)

# ================================================================================================================
## Cerchio verticale (HitCircle): paletti, base dei bumper e delle palette
class HitCircle extends Urto:
	var center := Vector2.ZERO
	var radius := 0.0

	func _init(c: Vector2, r: float, zlow: float, zhigh: float) -> void:
		center = c
		radius = r
		bb_min.z = zlow
		bb_max.z = zhigh
		calc_bbox()

	func calc_bbox() -> void:
		bb_min.x = center.x - radius; bb_max.x = center.x + radius
		bb_min.y = center.y - radius; bb_max.y = center.y + radius

	func hit_test_basic_radius(b, dtime: float, c: Coll, direction: bool, lateral: bool, rigid: bool) -> float:
		if not enabled or b.locked_in_kicker:
			return -1.0
		var cc := Vector3(center.x, center.y, 0.0)
		var dist: Vector3 = b.pos - cc
		var dv: Vector3 = b.vel
		var capsule3d: bool = (not lateral) and b.pos.z > bb_max.z
		var p109 := profilo109()
		var target_radius: float
		if capsule3d:
			target_radius = radius * (13.0 / 5.0)
			cc.z = bb_max.z - radius * (12.0 / 5.0)
			dist.z = b.pos.z - cc.z
		else:
			target_radius = radius
			if lateral:
				target_radius += b.radius
			dist.z = 0.0
			dv.z = 0.0
		var bcddsq := dist.length_squared()
		var bcdd := sqrt(bcddsq)
		if bcdd <= 1.0e-6:
			return -1.0
		var bb := dist.dot(dv)
		var bnv := bb / bcdd
		if direction and bnv > C_LOWNORMVEL:
			return -1.0
		var bnd := bcdd - target_radius
		var a := dv.length_squared()
		var hittime := 0.0
		var un_hit := false
		var is_contact := false
		if tipo_obj == Tipo.KICKER and bnd <= 0.0 and bnd >= -radius and a < C_CONTACTVEL * C_CONTACTVEL:
			b.vol_objs.erase(chiave())     # cattura
		var dentro: bool = b.vol_objs.has(chiave())
		if rigid and bnd < PHYS_TOUCH:
			if bnd < -b.radius:
				return -1.0
			elif absf(bnv) <= C_CONTACTVEL:
				is_contact = true
			else:
				hittime = maxf(0.0, -bnd / bnv)
		elif tipo_obj >= Tipo.TRIGGER and ((bnd < -C_VOLUME_EDGE_TOL if not dentro else bnd > C_VOLUME_EDGE_TOL) if p109 else ((bnd < 0.0) == (not dentro))):
			if absf(bnd - radius) < 0.05:
				b.vol_objs.append(chiave())
			else:
				un_hit = bnd > 0.0
		else:
			if ((not rigid) and bnd * bnv > 0.0) or a < 1.0e-8:
				return -1.0
			var q := UrtiVPX.quadratica(a, 2.0 * bb, bcddsq - target_radius * target_radius)
			if not q[0]:
				return -1.0
			var t1: float = q[1]
			var t2: float = q[2]
			if p109 and tipo_obj >= Tipo.TRIGGER:
				un_hit = dentro
				hittime = maxf(t1, t2) if un_hit else minf(t1, t2)
			else:
				un_hit = t1 * t2 < 0.0
				hittime = maxf(t1, t2) if un_hit else minf(t1, t2)
		if UrtiVPX.non_valido(hittime) or hittime < 0.0 or hittime > dtime:
			return -1.0
		var hitz: float = b.pos.z + b.vel.z * hittime
		if hitz + b.radius * 0.5 < bb_min.z or ((not capsule3d) and hitz - b.radius * 0.5 > bb_max.z) or (capsule3d and hitz < bb_max.z):
			return -1.0
		var hitx: float = b.pos.x + b.vel.x * hittime
		var hity: float = b.pos.y + b.vel.y * hittime
		var sqrlen := (hitx - cc.x) * (hitx - cc.x) + (hity - cc.y) * (hity - cc.y)
		if sqrlen > 1.0e-8:
			var inv := 1.0 / sqrt(sqrlen)
			c.hitnormal = Vector3((hitx - cc.x) * inv, (hity - cc.y) * inv, 0.0)
		else:
			c.hitnormal = Vector3(0, 1, 0)
		if not rigid:
			c.hitflag = un_hit
		c.is_contact = is_contact
		if is_contact:
			c.hit_org_normalvelocity = bnv
		c.hitdistance = bnd
		return hittime

	func hit_test(b, dtime: float, c: Coll) -> float:
		return hit_test_basic_radius(b, dtime, c, true, true, true)

	func collide(c: Coll) -> void:
		c.palla.collide_3d_wall(c.hitnormal, elasticity, elasticity_falloff, friction, scatter)

# ================================================================================================================
## Linea verticale (HitLineZ): spigoli dei muri
class HitLineZ extends Urto:
	var xy := Vector2.ZERO
	var zlow := 0.0
	var zhigh := 0.0

	func _init(p: Vector2 = Vector2.ZERO, zl := 0.0, zh := 0.0) -> void:
		xy = p
		zlow = zl
		zhigh = zh
		calc_bbox()

	func calc_bbox() -> void:
		bb_min = Vector3(xy.x, xy.y, zlow)
		bb_max = Vector3(xy.x, xy.y, zhigh)

	## test nello spazio dato (HitLine3D lo chiama con pallina trasformata)
	func hit_test_z(pos: Vector3, vel: Vector3, radius: float, dtime: float, c: Coll) -> float:
		var bp2 := Vector2(pos.x, pos.y)
		var dist := bp2 - xy
		var dv := Vector2(vel.x, vel.y)
		var bcddsq := dist.length_squared()
		var bcdd := sqrt(bcddsq)
		if bcdd <= 1.0e-6:
			return -1.0
		var bb := dist.dot(dv)
		var bnv := bb / bcdd
		if bnv > C_CONTACTVEL:
			return -1.0
		var bnd := bcdd - radius
		var a := dv.length_squared()
		var hittime := 0.0
		var is_contact := false
		if bnd < PHYS_TOUCH:
			if absf(bnv) <= C_CONTACTVEL:
				is_contact = true
				hittime = 0.0
			else:
				hittime = -bnd / bnv
		else:
			if a < 1.0e-8:
				return -1.0
			var q := UrtiVPX.quadratica(a, 2.0 * bb, bcddsq - radius * radius)
			if not q[0]:
				return -1.0
			var t1: float = q[1]
			var t2: float = q[2]
			hittime = maxf(t1, t2) if t1 * t2 < 0.0 else minf(t1, t2)
		if UrtiVPX.non_valido(hittime) or hittime < 0.0 or hittime > dtime:
			return -1.0
		var hitz := pos.z + hittime * vel.z
		if hitz < zlow or hitz > zhigh:
			return -1.0
		var n := Vector2(pos.x + hittime * vel.x - xy.x, pos.y + hittime * vel.y - xy.y).normalized()
		c.hitnormal = Vector3(n.x, n.y, 0.0)
		c.is_contact = is_contact
		if is_contact:
			c.hit_org_normalvelocity = bnv
		c.hitdistance = bnd
		return hittime

	func hit_test(b, dtime: float, c: Coll) -> float:
		if not enabled:
			return -1.0
		return hit_test_z(b.pos, b.vel, b.radius, dtime, c)

	func collide(c: Coll) -> void:
		var dot := c.hitnormal.dot(c.palla.vel)
		c.palla.collide_3d_wall(c.hitnormal, elasticity, elasticity_falloff, friction, scatter)
		if dot <= -threshold:
			fire_hit_event(c.palla)

# ================================================================================================================
## Linea 3D (HitLine3D): fili dei binari, spigoli delle rampe. Ruota il filo sull'asse z e usa HitLineZ.
class HitLine3D extends HitLineZ:
	var m := Basis.IDENTITY
	var a3 := Vector3.ZERO      # estremi del filo (29/11: la parte C++ costruisce il HitLine3D originale di VPX)
	var b3 := Vector3.ZERO

	func _init(a: Vector3, b: Vector3) -> void:
		a3 = a
		b3 = b
		var vl := (b - a).normalized()
		var ax := Vector3(vl.y, -vl.x, 0.0)
		var l := ax.length_squared()
		if l <= 1e-6:
			ax = Vector3(1, 0, 0)
		else:
			ax /= sqrt(l)
		# rotazione che porta la direzione del filo sull'asse z (il cilindro è simmetrico: basta che ci arrivi)
		var ang := acos(clampf(vl.z, -1.0, 1.0))
		m = Basis(ax, ang)
		if (m * vl).z < 0.999:
			m = Basis(ax, -ang)
		var t1 := m * a
		var t2z := (m * b).z
		xy = Vector2(t1.x, t1.y)
		zlow = minf(t1.z, t2z)
		zhigh = maxf(t1.z, t2z)
		bb_min = Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
		bb_max = Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))

	func calc_bbox() -> void:
		pass

	func hit_test(b, dtime: float, c: Coll) -> float:
		if not enabled:
			return -1.0
		var t := hit_test_z(m * b.pos, m * b.vel, b.radius, dtime, c)
		if t >= 0.0:
			c.hitnormal = m.transposed() * c.hitnormal
		return t

	func collide(c: Coll) -> void:
		var dot := -c.hitnormal.dot(c.palla.vel)
		c.palla.collide_3d_wall(c.hitnormal, elasticity, elasticity_falloff, friction, scatter)
		evento_urto(c.palla, dot)

# ================================================================================================================
## Punto (HitPoint): angoli dei pezzi 3D
class HitPoint extends Urto:
	var p := Vector3.ZERO

	func _init(q: Vector3) -> void:
		p = q
		calc_bbox()

	func calc_bbox() -> void:
		bb_min = p
		bb_max = p

	func hit_test(b, dtime: float, c: Coll) -> float:
		if not enabled:
			return -1.0
		var dist: Vector3 = b.pos - p
		var bcddsq := dist.length_squared()
		var bcdd := sqrt(bcddsq)
		if bcdd <= 1.0e-6:
			return -1.0
		var bb := dist.dot(b.vel)
		var bnv := bb / bcdd
		if bnv > C_CONTACTVEL:
			return -1.0
		var bnd: float = bcdd - b.radius
		var a: float = b.vel.length_squared()
		var hittime := 0.0
		var is_contact := false
		if bnd < PHYS_TOUCH:
			if absf(bnv) <= C_CONTACTVEL:
				is_contact = true
			else:
				hittime = maxf(0.0, -bnd / bnv)
		else:
			if a < 1.0e-8:
				return -1.0
			var q := UrtiVPX.quadratica(a, 2.0 * bb, bcddsq - b.radius * b.radius)
			if not q[0]:
				return -1.0
			var t1: float = q[1]
			var t2: float = q[2]
			hittime = maxf(t1, t2) if t1 * t2 < 0.0 else minf(t1, t2)
		if UrtiVPX.non_valido(hittime) or hittime < 0.0 or hittime > dtime:
			return -1.0
		c.hitnormal = ((b.pos + hittime * b.vel) - p).normalized()
		c.is_contact = is_contact
		if is_contact:
			c.hit_org_normalvelocity = bnv
		c.hitdistance = bnd
		return hittime

	func collide(c: Coll) -> void:
		var dot := c.hitnormal.dot(c.palla.vel)
		c.palla.collide_3d_wall(c.hitnormal, elasticity, elasticity_falloff, friction, scatter)
		if dot <= -threshold:
			fire_hit_event(c.palla)

# ================================================================================================================
## Triangolo (HitTriangle): rampe, piani, pezzi 3D (primitive)
class HitTriangle extends Urto:
	var v := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var normal := Vector3.ZERO

	func _init(a: Vector3, b: Vector3, cc: Vector3, profilo: int, n_esportata = null) -> void:
		v = [a, b, cc]
		normal = (cc - a).cross(b - a)
		if profilo == Profilo.V10_9:
			var ls := normal.length_squared()
			normal = Vector3.ZERO if ls < 0.01 else normal / sqrt(ls)
		else:
			normal = normal.normalized() if normal.length_squared() > 0.0 else Vector3.ZERO
		if n_esportata is Vector3 and n_esportata != Vector3.ZERO and normal != Vector3.ZERO and normal.dot(n_esportata) < 0.0:
			normal = -normal         # sicurezza: la cottura dà la normale di VPX
		calc_bbox()

	func degenere() -> bool:
		return normal == Vector3.ZERO

	func calc_bbox() -> void:
		bb_min = Vector3(minf(v[0].x, minf(v[1].x, v[2].x)), minf(v[0].y, minf(v[1].y, v[2].y)), minf(v[0].z, minf(v[1].z, v[2].z)))
		bb_max = Vector3(maxf(v[0].x, maxf(v[1].x, v[2].x)), maxf(v[0].y, maxf(v[1].y, v[2].y)), maxf(v[0].z, maxf(v[1].z, v[2].z)))

	func hit_test(b, dtime: float, c: Coll) -> float:
		if not enabled:
			return -1.0
		var bnv := normal.dot(b.vel)
		if bnv > C_CONTACTVEL:
			return -1.0
		var hit_pos: Vector3 = b.pos - b.radius * normal
		var bnd := normal.dot(hit_pos - v[0])
		if bnd < -b.radius:
			return -1.0
		var is_contact := false
		var hittime := 0.0
		if bnd <= PHYS_TOUCH:
			if absf(bnv) <= C_CONTACTVEL:
				hittime = 0.0
				is_contact = true
			elif bnd <= 0.0:
				hittime = 0.0
			else:
				hittime = bnd / -bnv
		elif absf(bnv) > C_LOWNORMVEL:
			hittime = bnd / -bnv
		else:
			return -1.0
		if UrtiVPX.non_valido(hittime) or hittime < 0.0 or hittime > dtime:
			return -1.0
		hit_pos += hittime * b.vel
		var e0: Vector3 = v[2] - v[0]
		var e1: Vector3 = v[1] - v[0]
		var e2: Vector3 = hit_pos - v[0]
		var d00 := e0.dot(e0)
		var d01 := e0.dot(e1)
		var d02 := e0.dot(e2)
		var d11 := e1.dot(e1)
		var d12 := e1.dot(e2)
		var inv := 1.0 / (d00 * d11 - d01 * d01)
		var u := (d11 * d02 - d01 * d12) * inv
		var w := (d00 * d12 - d01 * d02) * inv
		if u >= 0.0 and w >= 0.0 and u + w <= 1.0:
			c.hitnormal = normal
			c.hitdistance = bnd
			c.is_contact = is_contact
			if is_contact:
				c.hit_org_normalvelocity = bnv
			return hittime
		return -1.0

	func collide(c: Coll) -> void:
		var dot := -c.hitnormal.dot(c.palla.vel)
		c.palla.collide_3d_wall(normal, elasticity, elasticity_falloff, friction, scatter)
		evento_urto(c.palla, dot)

# ================================================================================================================
## Poligono orizzontale (Hit3DPoly): cima dei muri, pavimenti dei piani rialzati, sensori a forma libera
class Hit3DPoly extends Urto:
	var pts: PackedVector3Array
	var normal := Vector3.ZERO

	func _init(punti: PackedVector3Array) -> void:
		pts = punti
		var n := Vector3.ZERO
		var cnt := pts.size()
		for i in cnt:
			var m := i + 1 if i < cnt - 1 else 0
			n.x += (pts[i].y - pts[m].y) * (pts[i].z + pts[m].z)
			n.y += (pts[i].z - pts[m].z) * (pts[i].x + pts[m].x)
			n.z += (pts[i].x - pts[m].x) * (pts[i].y + pts[m].y)
		var sl := n.length_squared()
		normal = n * (-1.0 / sqrt(sl)) if sl > 0.0 else Vector3.ZERO
		calc_bbox()

	func calc_bbox() -> void:
		if pts.is_empty():
			return
		bb_min = pts[0]
		bb_max = pts[0]
		for q in pts:
			bb_min = bb_min.min(q)
			bb_max = bb_max.max(q)

	func hit_test(b, dtime: float, c: Coll) -> float:
		if not enabled:
			return -1.0
		var bnv := normal.dot(b.vel)
		if tipo_obj != Tipo.TRIGGER and bnv > C_LOWNORMVEL:
			return -1.0
		var hit_pos: Vector3 = b.pos - b.radius * normal
		var bnd := normal.dot(hit_pos - pts[0])
		var un_hit := bnv > C_LOWNORMVEL
		var inside := bnd <= 0.0
		var rigid := tipo_obj != Tipo.TRIGGER
		var p109 := profilo109()
		var hittime := 0.0
		var is_contact := false
		if rigid:
			if bnd < -b.radius:
				return -1.0
			if bnd <= PHYS_TOUCH:
				if p109:
					if absf(bnv) <= C_CONTACTVEL and bnd > -PHYS_TOUCH:
						hittime = 0.0
						is_contact = true
					elif inside:
						hittime = 0.0
					else:
						hittime = bnd / -bnv
				else:
					if inside or absf(bnv) > C_CONTACTVEL or bnd <= -PHYS_TOUCH:
						hittime = 0.0
					else:
						hittime = bnd * (1.0 / (2.0 * PHYS_TOUCH)) + 0.5
			elif absf(bnv) > C_LOWNORMVEL:
				hittime = bnd / -bnv
			else:
				return -1.0
		else:
			var dentro: bool = b.vol_objs.has(chiave())
			if bnv * bnd >= 0.0:
				if absf(bnd) >= b.radius * 0.5 or (p109 and absf(bnd) <= C_VOLUME_EDGE_TOL) or (inside != (not dentro)):
					return -1.0
				hittime = 0.0
				un_hit = not inside
			else:
				hittime = bnd / -bnv
				if p109:
					un_hit = bnv > 0.0
					if un_hit == (not dentro):
						return -1.0
		if UrtiVPX.non_valido(hittime) or hittime < 0.0 or hittime > dtime:
			return -1.0
		hit_pos += hittime * b.vel
		var x2 := pts[0].x
		var y2 := pts[0].y
		var hx2 := hit_pos.x >= x2
		var hy2 := hit_pos.y <= y2
		var cross := 0
		var cnt := pts.size()
		for i in cnt:
			var x1 := x2
			var y1 := y2
			var hx1 := hx2
			var hy1 := hy2
			var j := i + 1 if i < cnt - 1 else 0
			x2 = pts[j].x
			y2 = pts[j].y
			hx2 = hit_pos.x >= x2
			hy2 = hit_pos.y <= y2
			if y1 == y2 or (hy1 and hy2) or ((not hy1) and (not hy2)) or (hx1 and hx2):
				continue
			if (not hx1) and (not hx2):
				cross ^= 1
				continue
			if x2 == x1:
				if not hx2:
					cross ^= 1
				continue
			if x2 - (y2 - hit_pos.y) * (x1 - x2) / (y1 - y2) > hit_pos.x:
				cross ^= 1
		if cross & 1:
			c.hitnormal = normal
			if not rigid:
				c.hitflag = un_hit
			c.hitdistance = bnd
			if p109:
				c.is_contact = is_contact
				if is_contact:
					c.hit_org_normalvelocity = bnv
			return hittime
		return -1.0

	func collide(c: Coll) -> void:
		var b = c.palla
		if tipo_obj != Tipo.TRIGGER:
			var dot := -c.hitnormal.dot(b.vel)
			b.collide_3d_wall(normal, elasticity, elasticity_falloff, friction, scatter)
			evento_urto(b, dot)
		else:
			var dentro: bool = b.vol_objs.has(chiave())
			if (not c.hitflag) == (not dentro):
				if not profilo109():
					b.pos += STATICTIME * b.vel
				if not dentro:
					b.vol_objs.append(chiave())
					if fisica:
						fisica.evento("entra", parte, b)
				else:
					b.vol_objs.erase(chiave())
					if fisica:
						fisica.evento("esce", parte, b)

# ================================================================================================================
## Piano infinito (HitPlane): il piano di gioco e il vetro
class HitPlane extends Urto:
	var normal := Vector3(0, 0, 1)
	var d := 0.0

	func _init(n: Vector3, dist: float) -> void:
		normal = n
		d = dist

	func hit_test(b, dtime: float, c: Coll) -> float:
		if not enabled:
			return -1.0
		var bnv := normal.dot(b.vel)
		if bnv > C_CONTACTVEL:
			return -1.0
		var bnd: float = normal.dot(b.pos) - b.radius - d
		if bnd < b.radius * -2.0:
			return -1.0
		var hittime := 0.0
		var is_contact := false
		if profilo109():
			if bnd <= PHYS_TOUCH:
				if absf(bnv) <= C_CONTACTVEL and bnd >= -PHYS_TOUCH:
					hittime = 0.0
					is_contact = true
				elif bnd <= 0.0:
					hittime = 0.0
				else:
					hittime = bnd / -bnv
			elif absf(bnv) > C_LOWNORMVEL:
				hittime = bnd / -bnv
			else:
				return -1.0
		else:
			if absf(bnv) <= C_CONTACTVEL:
				if absf(bnd) <= PHYS_TOUCH:
					c.is_contact = true
					c.hitnormal = normal
					c.hit_org_normalvelocity = bnv
					c.hitdistance = bnd
					return 0.0
				return -1.0
			hittime = bnd / -bnv
			if hittime < 0.0:
				hittime = 0.0
		if UrtiVPX.non_valido(hittime) or hittime < 0.0 or hittime > dtime:
			return -1.0
		c.hitnormal = normal
		c.hitdistance = bnd
		if profilo109():
			c.is_contact = is_contact
			if is_contact:
				c.hit_org_normalvelocity = bnv
		return hittime

	func collide(c: Coll) -> void:
		c.palla.collide_3d_wall(c.hitnormal, elasticity, elasticity_falloff, friction, scatter)
		var bnd: float = normal.dot(c.palla.pos) - c.palla.radius - d
		if bnd < 0.0:
			c.palla.pos -= bnd * normal

# ================================================================================================================
## Sensore a segmenti (TriggerLineSeg): non ferma la pallina, dice quando entra ed esce
class TriggerLineSeg extends LineSeg:
	func _init(p1: Vector2, p2: Vector2, zl: float, zh: float) -> void:
		super(p1, p2, zl, zh)
		tipo_obj = Tipo.TRIGGER

	func hit_test(b, dtime: float, c: Coll) -> float:
		if not enabled:
			return -1.0
		return hit_test_basic(b, dtime, c, false, false, false)

	func collide(c: Coll) -> void:
		UrtiVPX.volume_collide(self, c)

## Sensore rotondo (TriggerHitCircle) e buca (kicker: stesso test, la cattura è nel kicker)
class TriggerHitCircle extends HitCircle:
	func _init(cc: Vector2, r: float, zl: float, zh: float) -> void:
		super(cc, r, zl, zh)
		tipo_obj = Tipo.TRIGGER

	func hit_test(b, dtime: float, c: Coll) -> float:
		return hit_test_basic_radius(b, dtime, c, false, false, false)

	func collide(c: Coll) -> void:
		UrtiVPX.volume_collide(self, c)

## Entrata / uscita da un volume (sensori e buche), comune a TriggerLineSeg e TriggerHitCircle
static func volume_collide(u: Urto, c: Coll) -> void:
	var b = c.palla
	if u.tipo_obj < Tipo.TRIGGER:
		return
	var k = u.chiave()
	var dentro: bool = b.vol_objs.has(k)
	if (not c.hitflag) == (not dentro):
		if not u.profilo109():
			b.pos += STATICTIME * b.vel
		if not dentro:
			b.vol_objs.append(k)
			if u.fisica:
				u.fisica.evento("entra", u.parte, b)
		else:
			b.vol_objs.erase(k)
			if u.fisica:
				u.fisica.evento("esce", u.parte, b)

## Bumper (BumperHitCircle): rimbalzo + spinta della sua forza oltre la soglia
class BumperHitCircle extends HitCircle:
	var forza := 0.0
	var soglia := 0.0
	var con_evento := true

	func collide(c: Coll) -> void:
		if not enabled:
			return
		var dot := c.hitnormal.dot(c.palla.vel)
		c.palla.collide_3d_wall(c.hitnormal, elasticity, elasticity_falloff, friction, scatter)
		if con_evento and dot <= -soglia:
			c.palla.vel += c.hitnormal * forza
			if fisica:
				fisica.evento("colpito", parte, c.palla)

## Fionda (LineSegSlingshot): spinta più forte al centro del lato
class LineSegSlingshot extends LineSeg:
	var forza := 0.0
	var soglia_fionda := 0.0
	var disabilitata := false

	func collide(c: Coll) -> void:
		var b = c.palla
		var hn := c.hitnormal
		var dot := hn.dot(b.vel)
		var sopra := dot <= -soglia_fionda
		if not disabilitata and sopra:
			var ln := (v2.x - v1.x) * hn.y - (v2.y - v1.y) * hn.x
			var vh := Vector2(b.pos.x - hn.x * b.radius, b.pos.y - hn.y * b.radius)
			var btd := (vh.x - v1.x) * hn.y - (vh.y - v1.y) * hn.x
			var f := ((btd + btd) / ln - 1.0) if absf(ln) > 1.0e-6 else -1.0
			f = 0.5 * (1.0 - f * f) * forza
			b.vel -= hn * f
		b.collide_3d_wall(hn, elasticity, elasticity_falloff, friction, scatter)
		if fe and not disabilitata and sopra:
			var dl: float = (b.last_event_pos - b.pos).length_squared()
			b.last_event_pos = b.pos
			if dl > 0.25 and fisica:
				fisica.evento("fionda", parte, b)
