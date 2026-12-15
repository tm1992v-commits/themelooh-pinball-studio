# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## BERSAGLI (HIT TARGET E DROP TARGET) DI VISUAL PINBALL X riscritti in GDScript (Pinball Editor 2D 0.36-dev, 29/11/2026).
##
## Derivato da Visual Pinball X (https://github.com/vpinball/vpinball), file src/parts/hittarget.cpp
## (HitTarget::UpdateAnimation, put_IsDropped, SetupHitObject) e src/physics/collide.cpp / collideex.cpp (DoHitTest:
## i pezzi di un bersaglio abbattuto non si provano; HitTriangle / HitLine3D / HitPoint::Collide: un bersaglio in
## piedi colpito oltre la soglia «scende») — license: GPLv3+. Copyright (C) The Visual Pinball X developers
## (vedi CREDITS.md). Le forme d'urto arrivano già dalla cottura (ruolo «bersaglio», con «eventi» = m_fe: nei drop
## target solo la faccia davanti manda l'evento). Qui c'è lo stato del pezzo: in piedi, che scende, giù, che risale.
## In VPX l'animazione avanza a ogni fotogramma; qui a ogni millisecondo di fisica (stessa velocità DropSpeed in
## unità per ms, stessa attesa RaiseDelay): il bersaglio diventa «giù» nello stesso momento a meno di un fotogramma.
## Questo file è distribuito sotto GPLv3+ come il resto dell'editor.
class_name BersagliVPX

const DROP_TARGET_LIMIT := 52.0
const DROP_BEVELED := 1
const DROP_SIMPLE := 2
const DROP_FLAT_SIMPLE := 7

class Bersaglio:
	var fisica = null
	var parte := ""
	var tipo := 4                    # TargetType di VPX (DrawStyle)
	var visibile := true
	var is_dropped := false
	var hit_event := false           # m_hitEvent: colpito in questo fotogramma
	var move_animation := false
	var move_down := false
	var offset := 0.0                # m_moveAnimationOffset (VPU: 0 in piedi, -52 giù)
	var drop_speed := 0.5
	var raise_delay := 100
	var time_stamp := 0
	var con_eventi := true           # HasHitEvent

	func _init(d: Dictionary, f) -> void:
		fisica = f
		parte = str(d.get("Name", ""))
		tipo = int(d.get("DrawStyle", 4))
		visibile = bool(d.get("Visible", true))
		is_dropped = bool(d.get("IsDropped", false))
		drop_speed = float(d.get("DropSpeed", 0.5))
		raise_delay = int(d.get("RaiseDelay", 100))
		con_eventi = bool(d.get("HasHitEvent", true))
		if is_dropped and e_drop():
			offset = -DROP_TARGET_LIMIT

	func e_drop() -> bool:
		return tipo == DROP_BEVELED or tipo == DROP_SIMPLE or tipo == DROP_FLAT_SIMPLE

	## IsDropped dallo script (abbatti o rialza)
	func imposta_giu(v: bool) -> void:
		if fisica != null and fisica.mondo != null:
			fisica.bersaglio_mondo(self, v)
			return
		if is_dropped == v:
			return
		is_dropped = v
		if fisica:
			fisica.sincronizza_parte(parte)
		move_animation = true
		if v:
			offset = 0.0
			move_down = true
		else:
			offset = -DROP_TARGET_LIMIT
			move_down = false
			time_stamp = fisica.tempo_ms if fisica else 0

	## UpdateAnimation (diff in ms)
	func aggiorna(diff: float) -> void:
		if not visibile:
			return                   # come VPX: i bersagli invisibili non si animano (e non cadono)
		if hit_event:
			if not is_dropped:
				move_down = true
			move_animation = true
			hit_event = false
		if not move_animation:
			return
		var adesso: int = fisica.tempo_ms if fisica else 0
		if e_drop():
			var step := drop_speed
			if move_down:
				step = -step
			elif adesso - time_stamp < raise_delay:
				step = 0.0
			offset += step * diff
			if move_down:
				if offset <= -DROP_TARGET_LIMIT:
					offset = -DROP_TARGET_LIMIT
					move_down = false
					is_dropped = true
					if fisica:
						fisica.sincronizza_parte(parte)
					move_animation = false
					time_stamp = 0
					if con_eventi and fisica:
						fisica.evento("abbattuto", parte, null)
			elif offset >= 0.0:
				offset = 0.0
				move_animation = false
				is_dropped = false
				if fisica:
					fisica.sincronizza_parte(parte)
				if con_eventi and fisica:
					fisica.evento("rialzato", parte, null)
		else:
			# bersaglio fisso: piccolo movimento avanti e indietro (solo grafica)
			var step := drop_speed
			if not move_down:
				step = -step
			offset += step * diff
			if move_down:
				if offset >= 13.0:
					offset = 13.0
					move_down = false
			elif offset <= 0.0:
				offset = 0.0
				move_animation = false
