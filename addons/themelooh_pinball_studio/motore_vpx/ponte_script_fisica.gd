# SPDX-License-Identifier: GPL-3.0-or-later
## PONTE FRA GLI EVENTI DELLA FISICA (FisicaVPX) E LE Sub DELLO SCRIPT (ScriptTavoloVPX), come VUPIICS (S2c1a,
## 16/12/2026). I nomi degli eventi e i loro parametri sono quelli dell'API di script di VPX (src/core/vpinball.idl
## e src/core/generated/vpinball_standalone_i_proxy.cpp, GPLv3+): Hit(), Unhit(), Slingshot(), Spin(), Dropped(),
## Raised(), LimitEOS(parm), LimitBOS(parm), Collide(parm).
## entra/colpito → Hit, esce → Unhit, fionda → Slingshot, giro → Spin, abbattuto → Dropped, rialzato → Raised,
## fine_corsa → LimitEOS(0), a_riposo → LimitBOS(0), paletta → Collide(0).
## «palline» (parte vuota) è un evento interno del ponte motore_vpx: in VUPIICS non esiste → si ignora.
## FisicaVPX non porta la velocità di LimitEOS/LimitBOS/Collide: il parametro vale 0.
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
	"fine_corsa": ["LimitEOS", [0]],
	"a_riposo": ["LimitBOS", [0]],
	"paletta": ["Collide", [0]],
}

var _script = null
var _fisica = null


## Collega lo script del tavolo alla fisica: da ora ogni evento della fisica diventa la Sub dello script.
func collega(script, fisica) -> void:
	_script = script
	_fisica = fisica
	if fisica != null:
		fisica.ascolta_eventi = Callable(self, "_evento")


func _evento(tipo: String, parte: String, _palla) -> void:
	if _script == null or parte == "":
		return
	if not EVENTI.has(tipo):
		return
	var e: Array = EVENTI[tipo]
	_script.chiama_evento(parte, str(e[0]), (e[1] as Array).duplicate())
