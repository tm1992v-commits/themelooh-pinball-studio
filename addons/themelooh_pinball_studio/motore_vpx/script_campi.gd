# SPDX-License-Identifier: GPL-3.0-or-later
## E11a (19/12/2026): LO SCRIPT VBSCRIPT GENERATO PER UN TAVOLO DISEGNATO — solo per i campi che hanno un equivalente
## ExecuteGlobal di core.vbs, un oggetto cvpmMagnet per ogni campo «attira» e un cvpmTurntable per ogni «gira», le
## Init sul pezzo Trigger cerchio tradotto da TraduciEditor.campi(), le Sub Hit/UnHit → AddBall/RemoveBall e la Sub
## del tilt che spegne magneti e piatti (keycode MechanicalTilt, come un autore). La fisica e' TUTTA di core.vbs:
## qui non c'e' nessuna formula.
## «pozzo» e «magnete» non hanno equivalente nativo: non generano niente (E11b), e si dichiarano in non_nativi().
extends RefCounted

## Forza predefinita di un campo «attira» in unita' VPX: editor/schede.gd 95 (forza_vpx, pred 3.0).
const FORZA_VPX_PREDEFINITA := 3.0
## Velocita' massima predefinita del piatto rotante quando il campo non la scrive (motore/tavolo_fisico.gd 2296).
const VELOCITA_PREDEFINITA := 10.0
## Senso predefinito del piatto (motore/tavolo_fisico.gd 2303): positivo = verso di core.vbs con Speed > 0.
const SENSO_PREDEFINITO := 1.0

const INTESTAZIONE := "' TPS TheMelooh Pinball Studio - script VBScript dei campi del tavolo disegnato (E11a).\n' I campi con un equivalente nativo di VUPIICS sono pezzi Trigger di VUPIICS e classi di core.vbs\n' (cvpmMagnet, cvpmTurntable): la fisica e' quella di VUPIICS, qui si collegano soltanto i pezzi.\n"


## Vero se il tavolo disegnato ha almeno un campo con equivalente nativo (allora si accende lo script: rischio 5).
static func ha_campi_nativi(tavolo: Dictionary) -> bool:
	return not TraduciEditor.campi(tavolo).is_empty()


## I campi del tavolo SENZA equivalente nativo (oggi «pozzo» e «magnete»): [{"id", "tipo"}]. Restano al motore di
## prima (E11b).
static func non_nativi(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("campi", [])
	if not elenco is Array:
		return out
	for e in elenco:
		if not e is Dictionary:
			continue
		if TraduciEditor.CAMPO_TIPI_NATIVI.has(str(e.get("tipo", ""))):
			continue
		out.append({"id": str(e.get("id", "")), "tipo": str(e.get("tipo", ""))})
	return out


## Testo VBScript completo per il tavolo disegnato. Vuoto se non ci sono campi nativi.
static func testo(tavolo: Dictionary) -> String:
	var pezzi := TraduciEditor.campi(tavolo)
	if pezzi.is_empty():
		return ""
	var per_id := {}
	var elenco = tavolo.get("campi", [])
	if elenco is Array:
		for e in elenco:
			if e is Dictionary:
				per_id[str(e.get("id", ""))] = e
	var s := INTESTAZIONE
	s += "Option Explicit\n"
	s += "ExecuteGlobal GetTextFile(\"core.vbs\")\n"
	var variabili: Array = []
	for p in pezzi:
		var nome := str(p["name"])
		var campo: Dictionary = per_id.get(str(p.get("campo", "")), {})
		var tipo := str(campo.get("tipo", ""))
		var variabile := "m" + nome
		variabili.append({"nome": nome, "variabile": variabile, "tipo": tipo})
		if tipo == "attira":
			var forza := float(campo.get("forza_vpx", FORZA_VPX_PREDEFINITA))
			s += "\nDim %s\n" % variabile
			s += "Set %s = New cvpmMagnet\n" % variabile
			s += "With %s\n" % variabile
			s += "\t.InitMagnet %s, %s\n" % [nome, _num(forza)]
			# core.vbs InitMagnet mette GrabCenter = forza > 14: si riscrive solo se il campo lo dice (come un autore)
			if campo.has("presa_centro"):
				s += "\t.GrabCenter = %s\n" % _vb_bool(bool(campo["presa_centro"]))
			s += "\t.MagnetOn = %s\n" % _vb_bool(bool(campo.get("acceso", false)))
			s += "End With\n"
		elif tipo == "gira":
			var vel := float(campo.get("velocita", VELOCITA_PREDEFINITA))
			s += "\nDim %s\n" % variabile
			s += "Set %s = New cvpmTurntable\n" % variabile
			s += "With %s\n" % variabile
			s += "\t.InitTurntable %s, %s\n" % [nome, _num(vel)]
			# SpinUp/SpinDown: si scrivono solo se il campo li ha; altrimenti valgono i predefiniti di core.vbs (10 e 4)
			if campo.has("accel"):
				s += "\t.SpinUp = %s\n" % _num(float(campo["accel"]))
			if campo.has("accel_giu"):
				s += "\t.SpinDown = %s\n" % _num(float(campo["accel_giu"]))
			s += "\t.SpinCW = %s\n" % _vb_bool(float(campo.get("senso", SENSO_PREDEFINITO)) >= 0.0)
			s += "\t.MotorOn = %s\n" % _vb_bool(bool(campo.get("acceso", false)))
			s += "End With\n"
		else:
			continue
		s += "Sub %s_Hit() : %s.AddBall ActiveBall : End Sub\n" % [nome, variabile]
		s += "Sub %s_UnHit() : %s.RemoveBall ActiveBall : End Sub\n" % [nome, variabile]
	if variabili.is_empty():
		return ""
	s += _sensori(pezzi, per_id)
	s += _tilt(variabili)
	return s


## E11a: accensione di un campo da un sensore del tavolo (come l'importazione: `accendi_con` = id dei sensori, e
## `acceso_per` = secondi dopo cui si spegne da solo). Lo fa come un autore VPX: Sub <Sensore>_Hit con
## l'accensione e, se c'e' la durata, vpmTimer.AddTimer (core.vbs 317-329: la stringa finisce con ' per commentare
## l'argomento che vpmTimer.Update aggiunge, core.vbs 274).
static func _sensori(pezzi: Array, per_id: Dictionary) -> String:
	var per_sensore := {}          # nome sensore (minuscolo) -> [righe VBScript]
	var ordine: Array = []
	for p in pezzi:
		var campo: Dictionary = per_id.get(str(p.get("campo", "")), {})
		var elenco = campo.get("accendi_con", [])
		if not elenco is Array:
			continue
		var tipo := str(campo.get("tipo", ""))
		var prop := "MagnetOn" if tipo == "attira" else ("MotorOn" if tipo == "gira" else "")
		if prop == "":
			continue
		var variabile := "m" + str(p["name"])
		var durata := float(campo.get("acceso_per", 0.0))
		for sid in elenco:
			var sens := str(sid)
			if not _identificatore_vb(sens):
				continue
			var k := sens.to_lower()
			if not per_sensore.has(k):
				per_sensore[k] = {"nome": sens, "righe": []}
				ordine.append(k)
			(per_sensore[k]["righe"] as Array).append("\t%s.%s = True" % [variabile, prop])
			if durata > 0.0:
				(per_sensore[k]["righe"] as Array).append(
					"\tvpmTimer.AddTimer %s, \"%s.%s = False'\"" % [str(int(roundf(durata * 1000.0))), variabile, prop])
	if ordine.is_empty():
		return ""
	var s := ""
	for k in ordine:
		var d: Dictionary = per_sensore[k]
		s += "\nSub %s_Hit()\n" % str(d["nome"])
		for r in (d["righe"] as Array):
			s += str(r) + "\n"
		s += "End Sub\n"
	return s


static func _identificatore_vb(nome: String) -> bool:
	var re := RegEx.new()
	if re.compile("^[A-Za-z_][A-Za-z0-9_]*$") != OK:
		return false
	return re.search(nome) != null


## La Sub del tilt come la scrive un autore VPX: <Tavolo>_KeyDown con keycode = MechanicalTilt (0x10000 | 14 in
## VUPIICS, InputManager.cpp 913/835-840; ScriptTavoloVPX.TASTI_VPX lo serve come 65550). Spegne magneti e piatti.
static func _tilt(variabili: Array) -> String:
	var s := "\nSub Table1_KeyDown(ByVal keycode)\n"
	s += "\tIf keycode = MechanicalTilt Then\n"
	for v in variabili:
		if str(v["tipo"]) == "attira":
			s += "\t\t%s.MagnetOn = False\n" % str(v["variabile"])
		elif str(v["tipo"]) == "gira":
			s += "\t\t%s.MotorOn = False\n" % str(v["variabile"])
	s += "\tEnd If\n"
	s += "End Sub\n"
	return s


static func _vb_bool(v: bool) -> String:
	return "True" if v else "False"


## Numero come lo scrive uno script VBScript (str di Godot: la rappresentazione più corta che torna identica, senza
## arrotondare i dati).
static func _num(v: float) -> String:
	if absf(v) <= 9007199254740992.0 and v == float(int(v)):
		return str(int(v))
	return str(v)
