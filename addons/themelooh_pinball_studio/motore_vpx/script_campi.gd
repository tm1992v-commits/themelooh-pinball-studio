# SPDX-License-Identifier: GPL-3.0-or-later
## E11a-E11b (19/12/2026): LO SCRIPT VBSCRIPT GENERATO PER UN TAVOLO DISEGNATO — per i campi con equivalente NATIVO in
## VUPIICS («attira», «pozzo», «magnete» = cvpmMagnet, «gira» = cvpmTurntable) e per la pallina prigioniera
## 547-555, 611-615): ExecuteGlobal di core.vbs, gli oggetti di core.vbs, le Init sui pezzi di VUPIICS tradotti da
## TraduciEditor, le Sub Hit/UnHit → AddBall/RemoveBall e la Sub del tilt. La fisica e' TUTTA di core.vbs: qui non c'e'
## nessuna formula. «Territori» e «torrette» sono pezzi nativi (Trigger, Bumper): NON accendono questo script.
extends RefCounted

## Forza predefinita di un campo «attira» in unita' VPX: editor/schede.gd 95 (forza_vpx, pred 3.0).
const FORZA_VPX_PREDEFINITA := 3.0
## Velocita' massima predefinita del piatto rotante quando il campo non la scrive (motore/tavolo_fisico.gd 2296).
const VELOCITA_PREDEFINITA := 10.0
## Senso predefinito del piatto (motore/tavolo_fisico.gd 2303): positivo = verso di core.vbs con Speed > 0.
const SENSO_PREDEFINITO := 1.0
## E11b: il «magnete» (magna-save) e' un cvpmMagnet con GrabCenter: serve Strength > 14 perche' InitMagnet lo accenda
## (core.vbs 1377) e un valore da autore VPX per l'attrazione prima della presa (la schede ha gia' `forza_vpx`).
const MAGNETE_STRENGTH_PREDEFINITA := 15.0
## E11b: predefiniti del «pozzo» dal vecchio motore (tavolo_fisico.gd:2362 `float(cp.get("forza", 2400.0))`) e
## unita' di VUPIICS (traduci_editor.gd:110-111).
const POZZO_FORZA_PREDEFINITA := 2400.0
const MM := 26.9875 / 50.0
const VPT := 0.01

const INTESTAZIONE := "' TPS TheMelooh Pinball Studio - script VBScript dei campi e dei pezzi nativi del tavolo disegnato (E11a-E11b).\n' I campi (cvpmMagnet, cvpmTurntable) e la pallina prigioniera (cvpmCaptiveBall) sono classi di core.vbs\n' sui pezzi di VUPIICS: la fisica e' quella di VUPIICS, qui si collegano soltanto i pezzi.\n"


## Vero se il tavolo disegnato ha almeno un campo nativo (allora si accende lo script: rischio 5).
static func ha_campi_nativi(tavolo: Dictionary) -> bool:
	return not TraduciEditor.campi(tavolo).is_empty() or _ha_captive(tavolo)


## Vero se il tavolo ha almeno una pallina prigioniera (le sue Sub servono allo script).
static func _ha_captive(tavolo: Dictionary) -> bool:
	var elenco = tavolo.get("captive", [])
	if not elenco is Array:
		return false
	for e in elenco:
		if e is Dictionary and e.has("casa"):
			return true
	return false


## I campi del tavolo SENZA equivalente nativo: oggi nessuno (tutti e quattro i tipi sono Trigger + core.vbs). Resta
## per il rapporto e per eventuali tipi futuri.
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


## E11b: la Strength di cvpmMagnet per un «pozzo» che non ha `forza_vpx`: si calcola UNA volta dalla formula di
## cvpmMagnet.AttractBall (core.vbs 1425-1426) per dare la stessa accelerazione che il vecchio pozzo dell'editor dava a
## META' RAGGIO (tavolo_fisico.gd:2362: forza * clamp(r/dist,1,3) * (1 - dist/r*0.5), con dist = r/2 -> 1.5 * forza).
## In AttractBall: ratio = dist / (1.5*Size) = (0.5 r)/(1.5 r) = 1/3; la spinta per scatto da 10 ms (1 VPT) e'
## `Strength * exp(-0.2/ratio)/(ratio*ratio*56) * 1.5` in VPU/VPT; in mm/s² si moltiplica per MM / VPT².
## Nessun numero a occhio: e' l'inverso esatto della formula di core.vbs (con il fattore 1.5 della vecchia formula).
static func forza_vpx_pozzo(forza_mm_s2: float) -> float:
	var vecchia_accel := 1.5 * forza_mm_s2
	var ratio := 0.5 / 1.5
	var coef := exp(-0.2 / ratio) / (ratio * ratio * 56.0) * 1.5
	var accel_per_strength := coef * MM / (VPT * VPT)
	if accel_per_strength <= 0.0:
		return FORZA_VPX_PREDEFINITA
	return vecchia_accel / accel_per_strength


## Testo VBScript completo per il tavolo disegnato. Vuoto se non ci sono campi nativi ne' palline prigioniere.
static func testo(tavolo: Dictionary) -> String:
	var pezzi := TraduciEditor.campi(tavolo)
	var cattive: Array = _captive_elenco(tavolo)
	if pezzi.is_empty() and cattive.is_empty():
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
		var prop := "MagnetOn" if tipo in ["attira", "pozzo", "magnete"] else ("MotorOn" if tipo == "gira" else "")
		if prop == "":
			continue
		variabili.append({"nome": nome, "variabile": variabile, "tipo": tipo})
		if tipo == "attira" or tipo == "pozzo" or tipo == "magnete":
			var forza := 0.0
			if tipo == "attira":
				forza = float(campo.get("forza_vpx", FORZA_VPX_PREDEFINITA))
			elif tipo == "pozzo":
				forza = float(campo["forza_vpx"]) if campo.has("forza_vpx") \
					else forza_vpx_pozzo(float(campo.get("forza", POZZO_FORZA_PREDEFINITA)))
			else:
				forza = float(campo.get("forza_vpx", MAGNETE_STRENGTH_PREDEFINITA))
			s += "\nDim %s\n" % variabile
			s += "Set %s = New cvpmMagnet\n" % variabile
			s += "With %s\n" % variabile
			s += "\t.InitMagnet %s, %s\n" % [nome, _num(forza)]
			# GrabCenter dopo InitMagnet (core.vbs 1377 lo mette a forza > 14):
			#  - attira: solo se il campo lo dichiara (come E11a);
			#  - pozzo: sempre falso (attira e smorza, non prende);
			#  - magnete (magna-save): sempre vero (prende e tiene al centro, core.vbs 1422-1423).
			if tipo == "pozzo":
				s += "\t.GrabCenter = False\n"
			elif tipo == "magnete":
				s += "\t.GrabCenter = True\n"
			elif campo.has("presa_centro"):
				s += "\t.GrabCenter = %s\n" % _vb_bool(bool(campo["presa_centro"]))
			if tipo == "magnete":
				# il magna-save parte spento: lo accende TPS quando la regola lo chiede
				s += "\t.MagnetOn = False\n"
			else:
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
		# E11b: comandi di TPS (accendi_campo / attiva_magnete), come le Sub che uno script di tavolo VPX scrive per
		# accendere e spegnere il pezzo: <Trigger>_TpsAccendi / <Trigger>_TpsSpegni.
		s += "Sub %s_TpsAccendi() : %s.%s = True : End Sub\n" % [nome, variabile, prop]
		s += "Sub %s_TpsSpegni() : %s.%s = False : End Sub\n" % [nome, variabile, prop]
	if not cattive.is_empty():
		s += _captive(cattive)
	if variabili.is_empty() and cattive.is_empty():
		return ""
	if not variabili.is_empty():
		s += _sensori(pezzi, per_id)
		s += _tilt(variabili)
	return s


## E11b: elenco delle palline prigionieri con l'indice vero nell'array del tavolo (stesso di TraduciEditor.captive):
## [{"indice", "id", "angolo"}]. Valgono solo le voci con `casa` (come TraduciEditor.captive).
static func _captive_elenco(tavolo: Dictionary) -> Array:
	var out: Array = []
	var elenco = tavolo.get("captive", [])
	if not elenco is Array:
		return out
	for i in elenco.size():
		var e = elenco[i]
		if not e is Dictionary or not e.has("casa"):
			continue
		out.append({"indice": i, "id": str(e.get("id", "captive%d" % i)), "angolo": float(e.get("angolo", 0.0))})
	return out


## kicker (NailedBalls=0), quindi Start crea la pallina a casa, BallHit la calcia con `Kick mBallDir, force` e
## BallReturn (Sub del kicker casa_Hit) la riarma. Sub del Trigger (TrigHit), del collare (BallHit) e del kicker.
static func _captive(cattive: Array) -> String:
	var s := ""
	for c in cattive:
		var i := int(c["indice"])
		var casa := TraduciEditor.nome_captive(i, "casa")
		var muro := TraduciEditor.nome_captive(i, "muro")
		var trig := TraduciEditor.nome_captive(i, "trig")
		var var_name := "m" + casa
		s += "\nDim %s\n" % var_name
		s += "Set %s = New cvpmCaptiveBall\n" % var_name
		s += "With %s\n" % var_name
		s += "\t.InitCaptive %s, %s, Array(%s), %s\n" % [trig, muro, casa, _num(float(c["angolo"]))]
		s += "\t.Start\n"
		s += "End With\n"
		s += "Sub %s_Hit() : %s.TrigHit ActiveBall : End Sub\n" % [trig, var_name]
		s += "Sub %s_UnHit() : %s.TrigHit 0 : End Sub\n" % [trig, var_name]
		s += "Sub %s_Hit() : %s.BallHit ActiveBall : End Sub\n" % [muro, var_name]
		s += "Sub %s_Hit() : %s.BallReturn Me : End Sub\n" % [casa, var_name]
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
		var prop := "MagnetOn" if tipo in ["attira", "pozzo", "magnete"] else ("MotorOn" if tipo == "gira" else "")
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
		if str(v["tipo"]) in ["attira", "pozzo", "magnete"]:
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
