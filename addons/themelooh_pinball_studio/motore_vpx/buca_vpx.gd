# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## BUCA (KICKER) DI VISUAL PINBALL X riscritta in GDScript (Pinball Editor 2D 0.36-dev, 29/11/2026, D-031).
##
## Derivato da Visual Pinball X (https://github.com/vpinball/vpinball), file src/parts/kicker.cpp (PhysicSetup,
## KickerHitCircle::HitTest / DoChangeBallVelocity / DoCollide, Kicker::KickXYZ, CreateSizedBallWithMass,
## DestroyBall) e src/meshes/kickerHitMesh.h — license: GPLv3+. Copyright (C) The Visual Pinball X developers
## (vedi CREDITS.md). Stesso modello di VPX: la buca è un cilindro (cerchio con quota bassa e alta); in modo «legacy»
## la pallina viene presa appena entra; altrimenti scivola sullo smusso della buca (normali della mesh d'urto di VPX)
## e viene presa solo quando è scesa sotto l'altezza di presa (HitAccuracy). Con FallThrough la pallina cade sotto il
## piano (scarico); senza, resta ferma al centro finché lo script non la calcia (Kick) o la toglie (DestroyBall).
## Questo file è distribuito sotto GPLv3+ come il resto dell'editor.
class_name BucaVPX
extends UrtiVPX.HitCircle

const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")
const M = preload("res://addons/themelooh_pinball_studio/motore_vpx/mesh_buca_vpx.gd")

var legacy := true
var fall_through := false
var hit_accuracy := 0.7
var scatter_gradi := 0.0             # Scatter del pezzo (< 0 = valore del tavolo)
var palla_presa = null               # m_pHitBall
var ultima_presa = null              # m_lastCapturedBall
var hit_mesh := PackedVector3Array() # posizioni dei vertici della mesh d'urto (non legacy)

## d = proprietà del pezzo (elementi di editor2d.json); il cerchio arriva già col raggio ridotto di VPX
func _init(cc: Vector2, r: float, zl: float, zh: float, d: Dictionary = {}) -> void:
	super(cc, r, zl, zh)
	tipo_obj = U.Tipo.KICKER
	legacy = bool(d.get("Legacy", true))
	fall_through = bool(d.get("FallThrough", false))
	hit_accuracy = float(d.get("HitAccuracy", 0.7))
	scatter_gradi = float(d.get("Scatter", 0.0))
	enabled = bool(d.get("Enabled", true))
	if not legacy:
		var rad := radius * 0.8
		hit_mesh.resize(M.N)
		for t in M.N:
			var k := t * 6
			hit_mesh[t] = Vector3(M.DATI[k] * rad + center.x, M.DATI[k + 1] * rad + center.y,
				M.DATI[k + 2] * rad + zl)

func hit_test(b, dtime: float, c: U.Coll) -> float:
	return hit_test_basic_radius(b, dtime, c, false, false, false)   # qualsiasi lato, non laterale, non rigido

func collide(c: U.Coll) -> void:
	do_collide(c.palla, c.hitnormal, c.hitflag, false)

func _normale_mesh(idx: int) -> Vector3:
	var k := idx * 6
	return Vector3(M.DATI[k + 3], M.DATI[k + 4], M.DATI[k + 5])

## Smusso della buca: la pallina scivola verso il centro (normale del vertice più vicino della mesh, smorzata)
func do_change_ball_velocity(b, hitnormal: Vector3) -> void:
	var min_d := INF
	var idx := -1
	for t in hit_mesh.size():
		var l: float = (b.pos - hit_mesh[t]).length_squared()
		if l < min_d:
			min_d = l
			idx = t
	if idx < 0:
		return
	var hitnorm := _normale_mesh(idx)
	var dot: float = -b.vel.dot(hitnorm)
	var reaction_impulse: float = b.mass * absf(dot)
	var surf_p: Vector3 = -b.radius * hitnormal
	var surf_vel: Vector3 = b.surface_velocity(surf_p)
	var tangent: Vector3 = surf_vel - surf_vel.dot(hitnormal) * hitnorm   # così in VPX (due normali diverse)
	b.vel += dot * hitnorm
	const FRICTION := 0.3
	var tsq := tangent.length_squared()
	if tsq > 1.0e-6:
		tangent /= sqrt(tsq)
		var vt: float = surf_vel.dot(tangent)
		var cross: Vector3 = surf_p.cross(tangent)
		var kt: float = 1.0 / b.mass + tangent.dot((cross / b.inerzia()).cross(surf_p))
		var max_fric := FRICTION * reaction_impulse
		var jt := clampf(-vt / kt, -max_fric, max_fric)
		b.apply_surface_impulse(jt * cross, jt * tangent)

func do_collide(b, hitnormal: Vector3, hitbit: bool, new_ball: bool) -> void:
	if palla_presa != null:
		return                                    # c'è già una pallina nella buca
	var dentro: bool = b.vol_objs.has(chiave())
	if not (new_ball or ((not hitbit) == (not dentro))):
		return
	var p109 := profilo109()
	if (legacy or new_ball) and not p109:
		b.pos += U.STATICTIME * b.vel             # sposta la pallina un poco avanti
	if not dentro:
		# entra nel volume della buca
		var grab: float
		if p109:
			grab = bb_min.z + b.radius * hit_accuracy
		else:
			grab = (bb_min.z + b.radius) * hit_accuracy
		var hit_event: bool = b.pos.z < grab or legacy or new_ball
		if not hit_event:
			do_change_ball_velocity(b, hitnormal)
			# «hack» di VPX: se la pallina quasi si ferma sullo smusso riprende l'ultima velocità buona
			if b.vel.length_squared() < 0.2 * 0.2:
				b.vel = b.old_vel
			b.old_vel = b.vel
			return
		b.locked_in_kicker = not fall_through
		if b.locked_in_kicker:
			b.vol_objs.append(chiave())
			palla_presa = b
			ultima_presa = b
		if not new_ball and fisica:
			fisica.evento("entra", parte, b)      # Kicker_Hit (prima di cambiare la pallina, come VPX)
		if b.locked_in_kicker or fall_through:   # lo script può averla già liberata
			b.vel = Vector3.ZERO
			b.angmom = Vector3.ZERO
			b.pos.x = center.x
			b.pos.y = center.y
			if fall_through:
				b.pos.z = bb_min.z - b.radius - 5.0
			else:
				b.pos.z = bb_min.z + b.radius
		else:
			palla_presa = null
	else:
		b.vol_objs.erase(chiave())
		if fisica:
			fisica.evento("esce", parte, b)       # Kicker_UnHit

## Kick / KickZ / KickXYZ dello script: angolo in gradi (0 = verso l'alto del tavolo), velocità in VPU per 10 ms,
## inclinazione in radianti (o gradi se > 90°, come VPX)
func kick(angolo: float, velocita: float, inclinazione := 0.0, dx := 0.0, dy := 0.0, dz := 0.0) -> void:
	if fisica != null and fisica.mondo != null:
		fisica.buca_mondo(self, "calcia", [angolo, velocita, inclinazione, Vector3(dx, dy, dz)])
		return
	var b = palla_presa
	if b == null:
		return
	# qui sotto come Kicker::KickXYZ (parts/kicker.cpp 652-657, e il ponte mondo_vpx.cpp 841-844):
	# ANGTORAD per l'angolo, (float)(M_PI/180.0) per l'inclinazione in gradi, ANGTORAD per la dispersione
	var anglerad := U.angtorad(angolo)
	if absf(inclinazione) > U.f32(PI / 2.0):
		inclinazione = U.angtorad(inclinazione)
	var sa: float = U.angtorad(scatter_gradi) if scatter_gradi >= 0.0 else (fisica.hard_scatter if fisica else 0.0)
	if fisica:
		sa *= fisica.difficolta
	if sa > 1.0e-5:
		var s: float = fisica.rand_m11() if fisica else 0.0
		s *= (1.0 - s * s) * 2.59808 * sa
		anglerad += s
	var speedz := sin(inclinazione) * velocita
	if speedz > 0.0:
		velocita *= cos(inclinazione)
	b.angmom = Vector3.ZERO
	b.coll.hitdistance = 0.0
	b.coll.hittime = -1.0
	b.coll.hitnormal = Vector3.ZERO
	b.coll.hitvel = Vector2.ZERO
	b.coll.hitflag = false
	b.coll.is_contact = false
	b.pos += Vector3(dx, dy, dz)
	b.vel = Vector3(sin(anglerad) * velocita, -cos(anglerad) * velocita, speedz)
	b.locked_in_kicker = false
	palla_presa = null

## CreateBall / CreateSizedBallWithMass: nuova pallina ferma nella buca (presa subito, senza evento).
## massa < 0: usa la massa della pallina letta dalla cottura (fisica.massa_pallina, 1.0 se non c'è).
func crea_pallina(raggio := 25.0, massa := -1.0):
	if fisica == null:
		return null
	if massa < 0.0:
		massa = fisica.massa_pallina
	if fisica.mondo != null:
		return fisica.buca_mondo(self, "crea", [raggio, massa])
	var b = fisica.nuova_pallina(Vector3(center.x, center.y, bb_min.z + 0.1), Vector3.ZERO, raggio, massa)
	b.coll.hitflag = true                         # «hack» di VPX: evita la presa all'uscita
	do_collide(b, Vector3.ZERO, false, true)
	return b

## DestroyBall: toglie la pallina presa; restituisce quante (0 o 1)
func distruggi_pallina() -> int:
	if fisica != null and fisica.mondo != null:
		return fisica.buca_mondo(self, "distruggi", [])
	if palla_presa == null:
		return 0
	var b = palla_presa
	palla_presa = null
	if fisica:
		fisica.togli_pallina(b)
	return 1
