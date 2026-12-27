# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI E11a (19/12/2026): I CAMPI NATIVI DEL TAVOLO DISEGNATO.
## Lo script VBScript generato (ScriptCampi) gira nel vero interprete (libwinevbs) su un tavolo DISEGNATO senza pack:
## ScriptTavoloVPX.carica_scena registra Table1, GlobalTable e i pezzi tradotti (TraduciEditor.scena_script), lo script
## esegue core.vbs (`ExecuteGlobal GetTextFile("core.vbs")`) e crea cvpmMagnet/cvpmTurntable. Poi, con la fisica vera
## (FisicaVPX) e il ponte (PonteScriptFisica), la pallina che passa sul magnete viene attratta con la
## spinta misurata del nostro magnete e quella sul piatto trascinata dal piatto (cvpmTurntable): si confrontano le scritture
## velx/vely viste dal ponte coi valori attesi (tabella misurata, scritta anche qui).
## Avvio: godot --headless --fixed-fps 60 --path . res://tests/test_campi_nativi.tscn
extends Node

const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
const Ponte := preload("res://addons/themelooh_pinball_studio/motore_vpx/ponte_script_fisica.gd")
const ScriptCampi := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_campi.gd")
const S := 50.0 / 26.9875            # mm → VPU

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _ready() -> void:
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		print("==== CAMPI NATIVI: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	_prova_script_generato()
	_prova_attira()
	_prova_piatto()
	_prova_senza_campi()
	_prova_sensore_durata()
	await _prova_in_gioco()
	print("==== CAMPI NATIVI: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


static func _tavolo(campo: Dictionary) -> Dictionary:
	return {
		"dimensioni": Vector2(600, 900),
		"fisica": {"pendenza_gradi": 0.0, "gravita_forza": 0.0},
		"campi": [campo],
	}


static func _campo_attira() -> Dictionary:
	return {"id": "campo_1", "tipo": "attira", "pos": Vector2(200, 300), "raggio": 35.08, "forza_vpx": 5.0, "acceso": true}


static func _campo_gira() -> Dictionary:
	return {"id": "campo_2", "tipo": "gira", "pos": Vector2(400, 500), "raggio": 45.0, "velocita": 10.0,
		"accel": 10.0, "accel_giu": 4.0, "senso": 1.0, "acceso": true}


## Avvia lo script generato sul tavolo disegnato e la fisica vera, collegata dal ponte come in TavoloVPX.
func _accendi(tav: Dictionary):
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	var scena: Dictionary = TraduciEditor.scena_script(tav)
	var testo: String = ScriptCampi.testo(tav)
	var cartelle: Array = [ProjectSettings.globalize_path("res://scripts")]
	if not st.carica_scena(motore, scena, testo, cartelle):
		return [st, null, null]
	var f: FisicaVPX = CaricaVPX.da_info(TraduciEditor.dati_motore(tav))["fisica"]
	var ponte := Ponte.new()
	ponte.collega(st, f)
	return [st, f, ponte]


func _prova_script_generato() -> void:
	var tav := _tavolo(_campo_attira())
	var r: Array = _accendi(tav)
	var st: ScriptTavoloVPX = r[0]
	var f: FisicaVPX = r[1]
	var avvio: bool = st.avvia()
	var rap: Dictionary = st.rapporto()
	print("  campi nativi script: avvio %s, pezzi %d, file letti %s, errori_script %d, errori %s" % [
		str(avvio), int(rap.get("pezzi", 0)), str(rap.get("file_letti", [])),
		int(rap.get("errori_script", 0)), str(rap.get("errori", []))])
	_prova("script generato: carica_scena + avvia senza errori, core.vbs letto da res://scripts",
		st != null and f != null and avvio and bool(rap.get("ok", false))
		and (rap.get("file_letti", []) as Array).has("core.vbs") and int(rap.get("errori_script", 0)) == 0,
		str(rap.get("errori", [])))
	# InitMagnet/InitTurntable hanno scritto il timer sul Trigger: 40 \ 4 = 10 ms (core.vbs)
	var ti: int = int(st.valore_pezzo("tps_campo_1", "TimerInterval", -1))
	var te_att
	te_att = st.valore_pezzo("tps_campo_1", "TimerEnabled", null)
	print("  campi nativi script: attira TimerInterval %d TimerEnabled %s" % [ti, str(te_att)])
	_prova("script generato: InitTimer di core.vbs mette TimerInterval 10 sul Trigger; l'attira è spento (nessuna pallina: la fisica non si muove finché una pallina non entra)",
		ti == 10 and te_att == false, "attira %d/%s" % [ti, str(te_att)])
	# con anche il piatto (che di core.vbs accende subito il suo timer da 10 ms) lo script gira e leTimer restano 10 ms
	var r2: Array = _accendi(_tavolo(_campo_gira()))
	var st2: ScriptTavoloVPX = r2[0]
	var avvio2: bool = st2.avvia()
	var te_giro = st2.valore_pezzo("tps_campo_1", "TimerEnabled", null)
	var ti_giro: int = int(st2.valore_pezzo("tps_campo_1", "TimerInterval", -1))
	print("  campi nativi script: piatto da solo → avvio %s, TimerInterval %d TimerEnabled %s" % [str(avvio2), ti_giro, str(te_giro)])
	_prova("script generato: piatto rotante da solo: avvio ok, InitTimer 10 ms, timer acceso subito (SpinUp/SpinDown di core.vbs)",
		avvio2 and ti_giro == 10 and te_giro == true, "avvio %s, %d/%s" % [str(avvio2), ti_giro, str(te_giro)])
	# il nome del tavolo e' Table1 (parte 1): lo script lo vede come oggetto globale
	var code: String = st._testo_script
	_prova("script generato: testo con Option Explicit, ExecuteGlobal core.vbs e cvpmMagnet; Table1 parte 1",
		code.contains("Option Explicit") and code.contains("ExecuteGlobal GetTextFile(\"core.vbs\")")
		and code.contains("New cvpmMagnet") and str(st._nome_tavolo) == "Table1")


## Una pallina attraversa il Trigger del magnete «attira»: lo script la mette in mBalls (Hit), accende il timer (10 ms)
## e a ogni scatto il magnete ne cambia la velocità. Si confronta con la spinta misurata.
func _prova_attira() -> void:
	var tav := _tavolo(_campo_attira())
	var r: Array = _accendi(tav)
	var st: ScriptTavoloVPX = r[0]
	var f: FisicaVPX = r[1]
	st.avvia()
	var scritti: Array = []
	st.traccia = func(nome: String, tipo: String, membro: String, modo: int, args: Array, _risp: Array) -> void:
		if modo == 1 and tipo == "ball" and (membro == "velx" or membro == "vely"):
			scritti.append([membro, float(args[0])])
	var cx := 200.0 * S
	var cy := 300.0 * S
	var raggio := 35.08 * S
	var forza := 5.0
	# la pallina arriva da sinistra a 600 mm/s (in VPU per 10 ms: mm/s × S / 100)
	var b: PallaVPX = f.nuova_pallina(Vector3(140.0 * S, cy, 25.0), Vector3(600.0 * S / 100.0, 0.0, 0.0))
	var n_scatti := 0
	var scarto_max := 0.0
	var prima := Vector3.ZERO
	var v0 := Vector3.ZERO
	for i in 400:
		var p0: Vector3 = b.pos
		var vel0: Vector3 = b.vel
		st.scatta_timer(f.tempo_ms)
		if b.vel != vel0 and absf(p0.x - cx) < raggio and absf(p0.y - cy) < raggio:
			# spinta attesa: tabella misurata del nostro magnete, verso il centro, con la perdita dell'1,5%
			var dx := p0.x - cx
			var dy := p0.y - cy
			var dist := sqrt(dx * dx + dy * dy)
			if dist <= raggio and dist >= 1.0:
				var spinta := forza * _curva_magnete(st, dist / raggio) / dist
				var ex := vel0.x * 0.985 - dx * spinta
				var ey := vel0.y * 0.985 - dy * spinta
				scarto_max = maxf(scarto_max, maxf(absf(b.vel.x - ex), absf(b.vel.y - ey)))
				n_scatti += 1
				if prima == Vector3.ZERO:
					prima = p0
					v0 = vel0
		f.avanza_ms(1)
		if b.pos.x > 260.0 * S:
			break
	var conta_vel := 0
	for s in scritti:
		conta_vel += 1
	print("  attira: pallina da (%.1f, %.1f) mm a (%.2f, %.2f) mm; prime scritture dello script da (%.1f, %.1f) mm vel (%.4f, %.4f) VPU/VPT; %d scatti col magnete, scarto max dalla tabella misurata %.9f VPU/VPT; %d scritture velx/vely viste dal ponte" % [
		prima.x / S, prima.y / S, b.pos.x / S, b.pos.y / S, prima.x / S, prima.y / S, v0.x, v0.y,
		n_scatti, scarto_max, conta_vel])
	_prova("attira: la pallina che passa sul Trigger viene attratta (velocità cambiata) con la spinta misurata (scritture velx/vely dal ponte, scarto %.9f)" % scarto_max,
		n_scatti > 0 and _curva_giusta(st) and scarto_max < 1e-4 and scritti.size() >= 2 and conta_vel >= 2, "scatti %d, scritti %d" % [n_scatti, scritti.size()])
	# la velocità finale è cambiata rispetto a quella di partenza (600 mm/s) e la pallina è stata rallentata/curvata
	var v_fin_mm := Vector2(b.vel.x, b.vel.y).length() * (1.0 / S) * 100.0
	_prova("attira: la pallina che esce dal magnete non ha più la velocità d'ingresso (600 mm/s → %.1f mm/s)" % v_fin_mm,
		absf(v_fin_mm - 600.0) > 0.5)

## Spinta misurata del nostro magnete (tps_magneti.vbs) alla distanza x = d / raggio, chiesta allo script stesso.
func _curva_magnete(st: ScriptTavoloVPX, x: float) -> float:
	st._motore.script_esegui("Debug.Print CStr(tps_Curva(%.15f))" % x)
	st._raccogli_uscita()
	return str(st._uscita[-1]).replace(",", ".").to_float() if not st._uscita.is_empty() else INF


## Valori misurati (d / raggio -> spinta con forza 1), scritti qui: la tabella dello script non puo' cambiare per sbaglio.
func _curva_giusta(st: ScriptTavoloVPX) -> bool:
	for v in [[0.02, 0.00005], [0.05, 0.05886], [0.1, 0.29556], [0.16, 0.35561], [0.2, 0.33115],
			# fuori dai punti della tabella e fino al bordo
			[0.047, 0.04542], [0.27, 0.26807], [0.43, 0.1598], [0.5, 0.13032], [0.61, 0.09756], [0.77, 0.06782], [0.93, 0.04971], [1.0, 0.04398]]:
		if absf(_curva_magnete(st, v[0]) - float(v[1])) > 2e-5:
			return false
	return true


## Una pallina ferma dentro il Trigger del piatto rotante: il piatto accelera (SpinUp 10) e la trascina di lato
## (cvpmTurntable.AffectBall: VelX -= dY·Speed/8000, VelY += dX·Speed/8000).
func _prova_piatto() -> void:
	var tav := _tavolo(_campo_gira())
	var r: Array = _accendi(tav)
	var st: ScriptTavoloVPX = r[0]
	var f: FisicaVPX = r[1]
	st.avvia()
	var scritti: Array = []
	st.traccia = func(nome: String, tipo: String, membro: String, modo: int, args: Array, _risp: Array) -> void:
		if modo == 1 and tipo == "ball" and (membro == "velx" or membro == "vely"):
			scritti.append([membro, float(args[0])])
	var cx := 400.0 * S
	var cy := 500.0 * S
	var raggio := 45.0 * S
	# pallina a 30 VPU a destra del centro, ferma: entra nel cerchio (il Trigger la vede al primo passo)
	var b: PallaVPX = f.nuova_pallina(Vector3(cx + 30.0, cy, 25.0), Vector3(0.0, 0.0, 0.0))
	var scarto_max := 0.0
	var n_scatti := 0
	var v_prima := Vector3.ZERO
	for i in 400:
		var vel0: Vector3 = b.vel
		var p0: Vector3 = b.pos
		st.scatta_timer(f.tempo_ms)
		if b.vel != vel0:
			# cvpmTurntable.AffectBall (core.vbs) rifatta QUI SOLO per confronto, con lo Speed vero dello script
			var speed_vbs: float = float(_valore_speed(st))
			var dx := p0.x - cx
			var dy := p0.y - cy
			var ex := vel0.x - (dy * speed_vbs / 8000.0)
			var ey := vel0.y + (dx * speed_vbs / 8000.0)
			scarto_max = maxf(scarto_max, maxf(absf(b.vel.x - ex), absf(b.vel.y - ey)))
			n_scatti += 1
			if v_prima == Vector3.ZERO:
				v_prima = vel0
		f.avanza_ms(1)
	var v_fin := Vector2(b.vel.x, b.vel.y)
	var v_fin_mm := v_fin.length() * (1.0 / S) * 100.0
	print("  piatto: pallina a 30 VPU dal centro → velocità (%.5f, %.5f) VPU/VPT = %.2f mm/s in 400 ms; %d scatti del piatto, %d scritture velx/vely, scarto max %.9f" % [
		v_fin.x, v_fin.y, v_fin_mm, n_scatti, scritti.size(), scarto_max])
	# senso positivo (SpinCW vero): a destra del centro la pallina va verso +y (giù), come AffectBall di core.vbs
	_prova("piatto: il piatto acceso trascina la pallina verso +y (cvpmTurntable.AffectBall, scritture velx/vely dal ponte)",
		n_scatti > 0 and v_fin.y > 0.0 and scarto_max < 1e-5 and scritti.size() >= 2,
		"scatti %d, vel %s, scritti %d, scarto %f" % [n_scatti, str(v_fin), scritti.size(), scarto_max])


## Lo Speed del cvpmTurntable dello script, letto come lo chiederebbe lo script stesso (variabile VBScript interna).
func _valore_speed(st: ScriptTavoloVPX):
	var s: String = st._motore.script_valuta("mtps_campo_1.Speed")
	if s == "":
		return 0.0
	return float(s)


## Rischio 5: un tavolo disegnato SENZA campi nativi non accende nessuno script (come oggi). E il tavolo disegnato con
## campi nativi ma motore NON VPX resta com'era (lo script non c'entra).
func _prova_senza_campi() -> void:
	var st := ScriptTavoloVPX.new()
	_prova("rischio 5: ScriptCampi.testo vuoto se non ci sono campi nativi (nessuno script da accendere)",
		ScriptCampi.testo({"campi": []}) == ""
		and ScriptCampi.testo({"campi": [{"id": "c3", "tipo": "sconosciuto", "pos": Vector2(100, 100)}]}) == ""
		and st != null)


## E11a passo 5: campo nativo acceso da un sensore del tavolo (accendi_con) per una durata (acceso_per): Sub
## <sensore>_Hit → MagnetOn = True e vpmTimer.AddTimer che lo spegne (con il PulseTimer lento di core.vbs).
func _prova_sensore_durata() -> void:
	var tav := {
		"dimensioni": Vector2(600, 900),
		"fisica": {"pendenza_gradi": 0.0, "gravita_forza": 0.0},
		"sensori": [{"id": "sensore_1", "pos": Vector2(250, 400), "dim": Vector2(36, 8)}],
		"campi": [{"id": "campo_1", "tipo": "attira", "pos": Vector2(200, 300), "raggio": 35.08, "forza_vpx": 5.0,
			"acceso": false, "accendi_con": ["sensore_1"], "acceso_per": 0.5}],
	}
	var r: Array = _accendi(tav)
	var st: ScriptTavoloVPX = r[0]
	var avvio: bool = st.avvia()
	var prima := _valore(st, "mtps_campo_1.MagnetOn")
	st.chiama_evento("sensore_1", "Hit", [])
	var acceso := _valore(st, "mtps_campo_1.MagnetOn")
	var spento_a := -1
	for ms in range(1, 900):
		st.scatta_timer(ms)
		if spento_a < 0 and _valore(st, "mtps_campo_1.MagnetOn") == "0":
			spento_a = ms
	var pulse_i: int = int(st.valore_pezzo("PulseTimer", "TimerInterval", -1))
	print("  sensore+durata: avvio %s, MagnetOn prima %s, dopo il sensore %s, spento a %d ms (acceso_per 500 ms), PulseTimer %d ms" % [
		str(avvio), str(prima), str(acceso), spento_a, pulse_i])
	_prova("sensore+durata: il sensore accende il magnete e vpmTimer.AddTimer lo spegne (500 ms → spento a %d ms), col PulseTimer di core.vbs a 40 ms" % spento_a,
		avvio and str(prima) == "0" and str(acceso) == "-1" and spento_a >= 480 and spento_a <= 560 and pulse_i == 40,
		"avvio %s, %s/%s, spento %d, pulse %d" % [str(avvio), str(prima), str(acceso), spento_a, pulse_i])


## IL GIOCO VERO (TavoloVPX, motore VPX in C++, tavolo DISEGNATO): pallina che passa sul magnete «attira» e pallina
## sul piatto «gira». Numeri: posizione/velocità prima e dopo; traccia delle scritture velx/vely viste dal ponte
## (la forza viene da cvpmMagnet/cvpmTurntable di core.vbs). E il resto del tavolo resta del gioco TPS.
func _prova_in_gioco() -> void:
	var tav := {
		"raggio_pallina": 13.5, "dimensioni": Vector2(600, 900), "centro_x": 300.0,
		"lancio": {"pos": Vector2(550, 850), "corsia_x": 520.0}, "paletta_angoli": Vector2(0.5, -0.5),
		"muri": [], "cancello": [Vector2(590.0, 0.0), Vector2(590.0, 1.0)], "bumper": [], "fionde": [], "bersagli": [],
		"buche": [], "rampe": [], "sensori": [], "palette": [], "passaggi": [], "livelli": {}, "bocca_rampa": 40.0,
		"fisica": {"pendenza_gradi": 0.0, "gravita_forza": 0.0},
		"campi": [
			{"id": "campo_1", "tipo": "attira", "pos": Vector2(200, 300), "raggio": 35.08, "forza_vpx": 5.0, "acceso": true},
			{"id": "campo_2", "tipo": "gira", "pos": Vector2(400, 500), "raggio": 45.0, "velocita": 10.0,
				"accel": 10.0, "accel_giu": 4.0, "senso": 1.0, "acceso": true},
		],
	}
	var t: TavoloVPX = TavoloVPX.new(tav)
	add_child(t)
	for i in 6:
		await get_tree().physics_frame
	print("  in gioco: motore «%s» | script generato %s | script vero %s | suoni dallo script %s | campi nativi %s" % [
		t.descrizione_motore(), str(t.script_campi_generato()), str(t.script_vero_acceso()),
		str(t.suoni_dallo_script()), str(t.campi_nativi)])
	_prova("in gioco: tavolo disegnato con attira+gira → motore VPX + script GENERATO coi campi nativi; script_vero_acceso e suoni_dallo_script falsi (resto del tavolo di TPS)",
		t.fisica != null and t.fisica.mondo != null and t.script_campi_generato() and not t.script_vero_acceso()
		and not t.suoni_dallo_script() and t.campi_nativi.has("campo_1") and t.campi_nativi.has("campo_2")
		and not t.campi_nativi.has("campo_3"))
	# traccia delle scritture dello script alla pallina (modo 1 su velx/vely)
	var scritture: Array = []
	var st = t.script_tavolo()
	if st != null:
		st.traccia = func(nome: String, tipo: String, membro: String, modo: int, args: Array, _r: Array) -> void:
			if modo == 1 and tipo == "ball" and (membro == "velx" or membro == "vely"):
				scritture.append([membro, float(args[0])])
	# 1) ATTORA: pallina a 600 mm/s che passa 10 mm sotto il centro del magnete (200, 300)
	var b1: Pallina = t.genera_pallina(Vector2(150.0, 310.0), Vector2(600.0, 0.0))
	var p_prima := b1.global_position
	var v_prima := t.velocita_pallina(b1)
	for i in 40:
		await get_tree().physics_frame
	var p_dopo := b1.global_position
	var v_dopo := t.velocita_pallina(b1)
	var n_att := scritture.size()
	print("  in gioco attira: pos (%.1f, %.1f) → (%.1f, %.1f) mm, vel (%.1f, %.1f) → (%.1f, %.1f) mm/s, %d scritture velx/vely dello script" % [
		p_prima.x, p_prima.y, p_dopo.x, p_dopo.y, v_prima.x, v_prima.y, v_dopo.x, v_dopo.y, n_att])
	_prova("in gioco attira: la pallina che passa sul magnete viene attratta (velocità y verso il centro, modulo ridotto) con %d scritture velx/vely dal ponte" % n_att,
		n_att > 0 and v_dopo.y < -5.0 and v_dopo.length() < v_prima.length() and p_dopo.x > p_prima.x)
	# 2) PIATTO: pallina ferma a 30 VPU (16,2 mm) a destra del centro (400, 500): il piatto la trascina verso +y
	scritture.clear()
	var b2: Pallina = t.genera_pallina(Vector2(400.0 + 16.2, 500.0), Vector2.ZERO)
	for i in 40:
		await get_tree().physics_frame
	var v2 := t.velocita_pallina(b2)
	print("  in gioco piatto: pallina a 16,2 mm dal centro → vel (%.2f, %.2f) mm/s, %d scritture velx/vely dello script" % [
		v2.x, v2.y, scritture.size()])
	_prova("in gioco piatto: il piatto acceso trascina la pallina (velocità +y) con %d scritture velx/vely dal ponte" % scritture.size(),
		scritture.size() > 0 and v2.y > 0.2)
	# 2b) TILT (rischio 8): il gioco TPS mette tilt; lo script generato riceve MechanicalTilt e spegne magnete e piatto
	var m_prima = _valore(st, "mtps_campo_1.MagnetOn")
	var g_prima = _valore(st, "mtps_campo_2.MotorOn")
	t.tilt = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	var m_dopo = _valore(st, "mtps_campo_1.MagnetOn")
	var g_dopo = _valore(st, "mtps_campo_2.MotorOn")
	print("  in gioco tilt: MagnetOn %s → %s, MotorOn %s → %s" % [str(m_prima), str(m_dopo), str(g_prima), str(g_dopo)])
	# VBScript dà i booleani come -1 (vero) e 0 (falso)
	_prova("in gioco tilt: il tilt del tavolo manda MechanicalTilt allo script generato → Table1_KeyDown spegne magnete e piatto",
		str(m_prima) == "-1" and str(g_prima) == "-1" and str(m_dopo) == "0" and str(g_dopo) == "0",
		"%s→%s, %s→%s" % [str(m_prima), str(m_dopo), str(g_prima), str(g_dopo)])
	t.tilt = false
	await get_tree().physics_frame
	# 3) le palline restano del gioco TPS: togli_tutte svuota (non esce prima) e aggiungi_palline ne fa nascere una
	t.togli_tutte()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var dopo_togli: int = t.palline.size()
	t.aggiungi_palline(1, false)
	for i in 20:
		await get_tree().physics_frame
	print("  in gioco palline: dopo togli_tutte %d, dopo aggiungi_palline(1) %d" % [dopo_togli, t.palline.size()])
	_prova("in gioco: con lo script generato le palline restano del gioco TPS (togli_tutte svuota, aggiungi_palline ne crea una)",
		dopo_togli == 0 and t.palline.size() == 1)
	t.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


## Valore di un'espressione VBScript nello script (per la prova: es. mtps_campo_1.MagnetOn).
func _valore(st, espressione: String) -> String:
	if st == null:
		return "?"
	return str(st._motore.script_valuta(espressione))
