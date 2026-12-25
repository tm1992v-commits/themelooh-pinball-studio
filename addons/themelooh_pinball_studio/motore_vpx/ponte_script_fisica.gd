# SPDX-License-Identifier: GPL-3.0-or-later
## PONTE FRA GLI EVENTI DELLA FISICA (FisicaVPX) E LE Sub DELLO SCRIPT (ScriptTavoloVPX), come VUPIICS (S2c1a,
## 16/12/2026). I nomi degli eventi e i loro parametri sono quelli dell'API di script di VPX (src/core/vpinball.idl
## e src/core/generated/vpinball_standalone_i_proxy.cpp, GPLv3+): Hit(), Unhit(), Slingshot(), Spin(), Dropped(),
## Raised(), LimitEOS(parm), LimitBOS(parm), Collide(parm).
## entra/colpito → Hit, esce → Unhit, fionda → Slingshot, giro → Spin, abbattuto → Dropped, rialzato → Raised,
## fine_corsa → LimitEOS(velocità), a_riposo → LimitBOS(velocità), paletta → Collide(velocità dell'urto).
## «palline» (parte vuota) → Sub globale OnBallBallCollision(ball1, ball2, velocity), come VUPIICS
## PinTable::InvokeBallBallCollisionCallback (pintable.cpp 7140): non cambia ActiveBall.
## 25/12/2026: la velocità è quella che il codice VPX passa a FireVoidEventParm (prima valeva sempre 0).
class_name PonteScriptFisica
extends RefCounted

## evento della fisica → [nome evento VPX, argomenti della Sub]
const EVENTI := {
	"entra": ["Hit", []],
	"colpito": ["Hit", []],
	"esce": ["Unhit", []],
	"fionda": ["Slingshot", []],
	"giro": ["Spin", []],
	"abbattuto": ["Dropped", []],
	"rialzato": ["Raised", []],
	"fine_corsa": ["LimitEOS", [0.0]],
	"a_riposo": ["LimitBOS", [0.0]],
	"paletta": ["Collide", [0.0]],
	"anima": ["Animate", []],   # G2c: Bumper::UpdateAnimation / Trigger::UpdateAnimation (DISPID_AnimateEvents_Animate)
}

var _script = null
var _fisica = null


## Collega lo script del tavolo alla fisica: da ora ogni evento della fisica diventa la Sub dello script.
func collega(script, fisica) -> void:
	_script = script
	_fisica = fisica
	if script != null and script.has_method("imposta_fisica"):
		script.imposta_fisica(fisica)
	if fisica != null:
		fisica.ascolta_eventi = Callable(self, "_evento")


## F22: scollega il ponte (alla chiusura del tavolo) per non lasciare riferimenti circolari ponte ↔ script ↔ fisica.
func scollega() -> void:
	if _fisica != null:
		_fisica.ascolta_eventi = Callable()
	_script = null
	_fisica = null

func _evento(tipo: String, parte: String, palla, valore := 0.0) -> void:
	if _script == null:
		return
	if tipo == "palline":
		if palla != null and _fisica.altra_palla != null:
			_script.chiama_urto_palline(palla, _fisica.altra_palla, valore)
		return
	if parte == "":
		return
	if not EVENTI.has(tipo):
		return
	# S2c2a: come VPX (PhysicsEngine.cpp 769: m_pactiveball = palla dell'urto), durante la chiamata dell'evento la
	# pallina attiva (ActiveBall) è quella dell'evento; resta poi l'ultima (VPX non la azzera).
	if palla != null and _script.has_method("imposta_palla_attiva"):
		_script.imposta_palla_attiva(palla)
	var e: Array = EVENTI[tipo]
	var args: Array = [] if (e[1] as Array).is_empty() else [valore]
	_script.chiama_evento(parte, str(e[0]), args)
