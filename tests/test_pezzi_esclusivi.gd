# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI E11b (19/12/2026): I PEZZI ESCLUSIVI DI TPS COL MOTORE VPX NEI TAVOLI DISEGNATI.
## Territori (Trigger), torrette (Bumper), lame (due Wall con Collidable), campi pozzo/magnete (Trigger + cvpmMagnet),
## pallina prigioniera (Kicker + Trigger + Wall + cvpmCaptiveBall), deviatori (Ramp.Collidable). Per i pezzi con fisica
## vera si confrontano i numeri con le formule di core.vbs (rifatte QUI SOLO per la prova), come in test_campi_nativi.
## Avvio: godot --headless --fixed-fps 60 --path . res://tests/test_pezzi_esclusivi.tscn
extends Node

const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
const Ponte := preload("res://addons/themelooh_pinball_studio/motore_vpx/ponte_script_fisica.gd")
const ScriptCampi := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_campi.gd")
const S := 50.0 / 26.9875            # mm → VPU
const VPT := 0.01
const MM := 26.9875 / 50.0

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
		print("==== PEZZI ESCLUSIVI: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	_prova_territori_traduzione()
	_prova_torrette_traduzione()
	_prova_lame_traduzione()
	_prova_campi_traduzione()
	_prova_pozzo_interprete()
	_prova_captive_traduzione()
	_prova_captive_interprete()
	await _prova_in_gioco_territori_torrette()
	await _prova_in_gioco_lame()
	await _prova_in_gioco_magnete()
	await _prova_in_gioco_captive()
	await _prova_in_gioco_deviatori()
	print("==== PEZZI ESCLUSIVI: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


static func _tavolo(extra := {}) -> Dictionary:
	var tav := {
		"raggio_pallina": 13.5, "dimensioni": Vector2(600, 900), "centro_x": 300.0,
		"lancio": {"pos": Vector2(550, 850), "corsia_x": 520.0}, "paletta_angoli": Vector2(0.5, -0.5),
		"muri": [], "cancello": [Vector2(590.0, 0.0), Vector2(590.0, 1.0)], "bumper": [], "fionde": [], "bersagli": [],
		"buche": [], "rampe": [], "sensori": [], "palette": [], "passaggi": [], "livelli": {}, "bocca_rampa": 40.0,
		"fisica": {"pendenza_gradi": 0.0, "gravita_forza": 0.0},
	}
	tav.merge(extra, true)
	return tav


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


## E11b passo 1 — TERRITORI: Trigger poligono ellittico 24 punti, nessuna collisione, non accende lo script.
func _prova_territori_traduzione() -> void:
	var tav := _tavolo({"territori": [
		{"id": "terr1", "pos": Vector2(300, 400), "dim": Vector2(120, 80), "angolo": 0.0, "nome": "T", "luci": 3, "tiri": "", "pallina_sopra": true},
		{"id": "terr2", "pos": Vector2(100, 100), "dim": Vector2(60, 60), "angolo": 0.0, "nome": "N", "luci": 1, "tiri": "", "pallina_sopra": false},
	]})
	var pz := TraduciEditor.territori(tav)
	print("  territori: %d pezzi, dragpoints %d" % [pz.size(), (pz[0].get("dragpoints", []) as Array).size() if pz.size() > 0 else -1])
	_prova("territori: solo pallina_sopra → 1 Trigger col poligono ellittico di 24 punti, invisibile",
		pz.size() == 1 and str(pz[0].get("$type", "")) == "trigger" and str(pz[0].get("name", "")) == "terr1"
		and (pz[0].get("dragpoints", []) as Array).size() == 24 and not bool(pz[0].get("visible", true)))
	var js := TraduciEditor.dati_motore(tav)
	var urti_t: Array = (js.get("urti_tutti", []) as Array).filter(func(u): return str(u.get("parte", "")) == "terr1")
	print("  territori: %d urti (tutti sensore), elementi %d" % [urti_t.size(), (js.get("elementi", []) as Array).size()])
	_prova("territori: urti solo «sensore» (24 segmenti + 1 poligono, nessuna collisione) e 1 elemento Trigger",
		urti_t.size() == 25 and urti_t.all(func(u): return str(u.get("tipo", "")) in ["sensore", "poligono"])
		and (js.get("elementi", []) as Array).any(func(e): return str(e.get("nome", "")) == "terr1" and str(e.get("tipo", "")) == "sensore"))
	_prova("territori: NON accendono lo script generato (nessun campo, nessuna prigioniera)",
		not ScriptCampi.ha_campi_nativi(tav) and ScriptCampi.testo(tav) == "")
	# fisica: la pallina attraversa il territorio senza cambiare velocità e il Trigger manda entra/esce
	var r := CaricaVPX.da_info(js)
	var f: FisicaVPX = r["fisica"]
	if f == null or f.mondo == null:
		_prova("territori: mondo C++ costruito (%s)" % str(r.get("errore", "")), false)
		return
	f.eventi.clear()
	var b: PallaVPX = f.nuova_pallina(Vector3(305.0 * S, 520.0 * S, 25.0), Vector3(0.0, -500.0 * S / 100.0, 0.0))
	var v0 := Vector3(0.0, -500.0 * S / 100.0, 0.0)
	for i in 400:
		f.avanza_ms(1)
		if b.pos.y < 300.0 * S:
			break
	var ev: Array = f.eventi.map(func(e): return str(e[0]) + ":" + str(e[1]))
	var v_fin := Vector3(0.0, -500.0 * S / 100.0, 0.0)
	print("  territori: pallina da (300, 520) a (%.1f, %.1f) mm → eventi %s, vel (%.3f, %.3f) VPU/VPT" % [
		b.pos.x / S, b.pos.y / S, str(ev), b.vel.x, b.vel.y])
	_prova("territori: la pallina attraversa il Trigger (entra/esce terr1) con velocità invariata (nessuna collisione)",
		ev.has("entra:terr1") and ev.has("esce:terr1") and (b.vel - v0).length() < 1e-4, str(ev))


## E11b passo 2 — TORRETTE: Bumper di VUPIICS (forza in VPU/VPT come i bumper), non accende lo script.
func _prova_torrette_traduzione() -> void:
	var tav := _tavolo({"torrette": [{"id": "torr1", "pos": Vector2(300, 400), "raggio": 13.0, "forza": 420.0}]})
	var pz := TraduciEditor.torrette(tav)
	var forza_attesa := 420.0 * VPT / MM
	print("  torrette: %d pezzo, raggio %.4f VPU, forza %.4f VPU/VPT" % [pz.size(),
		float((pz[0].get("radius", 0.0) if pz.size() > 0 else 0.0)), float((pz[0].get("force", 0.0) if pz.size() > 0 else 0.0))])
	_prova("torrette: 1 Bumper col raggio del piede (13 mm → %.4f VPU), forza 420 mm/s → %.4f VPU/VPT, hit_event vero" % [13.0 * S, forza_attesa],
		pz.size() == 1 and str(pz[0].get("$type", "")) == "bumper" and str(pz[0].get("name", "")) == "torr1"
		and absf(float(pz[0].get("radius", 0.0)) - 13.0 * S) < 1e-6
		and absf(float(pz[0].get("force", 0.0)) - forza_attesa) < 1e-6
		and bool(pz[0].get("hit_event", false)) and not bool(pz[0].get("cap_visible", true)))
	var js := TraduciEditor.dati_motore(tav)
	var fb: Array = (js.get("fisica", {}) as Dictionary).get("bumper", [])
	var uc: Array = (js.get("urti_tutti", []) as Array).filter(func(u): return str(u.get("parte", "")) == "torr1")
	_prova("torrette: fisica/bumper ha la torretta (forza, soglia) e l'urto è un cerchio col suo raggio",
		fb.size() == 1 and str(fb[0].get("parte", "")) == "torr1" and absf(float(fb[0].get("forza", 0.0)) - forza_attesa) < 1e-6
		and uc.size() == 1 and str(uc[0].get("tipo", "")) == "cerchio"
		and absf(float((uc[0].get("p", [0, 0, 0]) as Array)[2]) - 13.0 * S) < 1e-6)
	_prova("torrette: NON accendono lo script generato", not ScriptCampi.ha_campi_nativi(tav) and ScriptCampi.testo(tav) == "")


## E11b passo 3 — LAME: due Surface (una per posizione), la giusta Collidable, HasHitEvent.
func _prova_lame_traduzione() -> void:
	var tav := _tavolo({"lame": [{"id": "lama1", "perno": Vector2(300, 400), "lunghezza": 60.0,
		"angolo_a": 0.0, "angolo_b": -1.5707963267948966, "posizione": "a", "cambia": "colpo"}]})
	var pz := TraduciEditor.lame(tav)
	print("  lame: %d pezzi (%s)" % [pz.size(), str(pz.map(func(p): return str(p.get("name", ""))))])
	_prova("lame: due Surface lama1@a e lama1@b, A collidable (posizione a) e B spenta, entrambe con hitEvent",
		pz.size() == 2 and str(pz[0].get("$type", "")) == "surface" and str(pz[0].get("name", "")) == "lama1@a"
		and str(pz[1].get("name", "")) == "lama1@b" and bool(pz[0].get("collidable", false))
		and not bool(pz[1].get("collidable", true)) and bool(pz[0].get("hitEvent", false)) and bool(pz[1].get("hitEvent", false)))
	var tav2 := _tavolo({"lame": [{"id": "lama1", "perno": Vector2(300, 400), "lunghezza": 60.0,
		"angolo_a": 0.0, "angolo_b": -1.5707963267948966, "posizione": "b", "cambia": "missioni"}]})
	var pz2 := TraduciEditor.lame(tav2)
	_prova("lame: posizione b → A spenta e B collidable", not bool(pz2[0].get("collidable", true)) and bool(pz2[1].get("collidable", false)))
	var js := TraduciEditor.dati_motore(tav)
	var ul: Array = (js.get("urti_tutti", []) as Array).filter(func(u): return str(u.get("parte", "")).begins_with("lama1@"))
	print("  lame: %d urti (uno per lama), forme con eventi" % ul.size())
	_prova("lame: forme d'urto del muro (MotoreVPX.forme_muro) presenti per entrambe le posizioni",
		ul.size() > 0 and ul.any(func(u): return str(u.get("parte", "")) == "lama1@a")
		and ul.any(func(u): return str(u.get("parte", "")) == "lama1@b"))


## E11b passo 4 — CAMPI POZZO e MAGNETE: Trigger + cvpmMagnet (senza/con GrabCenter), TpsAccendi/TpsSpegni.
func _prova_campi_traduzione() -> void:
	var tav := _tavolo({"campi": [
		{"id": "p1", "tipo": "pozzo", "pos": Vector2(200, 300), "raggio": 60.0, "forza": 2400.0, "acceso": true},
		{"id": "m1", "tipo": "magnete", "pos": Vector2(300, 300), "raggio": 60.0, "acceso": true},
	]})
	var pz := TraduciEditor.campi(tav)
	var s := ScriptCampi.testo(tav)
	var forza_pozzo := ScriptCampi.forza_vpx_pozzo(2400.0)
	print("  campi E11b: %d Trigger; pozzo 2400 mm/s2 → Strength %.6f (formula AttractBall)" % [pz.size(), forza_pozzo])
	_prova("pozzo/magnete: 2 Trigger cerchio (tps_campo_1, tps_campo_2)",
		pz.size() == 2 and str(pz[0].get("name", "")) == "tps_campo_1" and str(pz[1].get("name", "")) == "tps_campo_2"
		and pz.all(func(p): return str(p.get("$type", "")) == "trigger" and int(p.get("shape", -1)) == 4))
	_prova("pozzo: InitMagnet con la Strength calcolata da AttractBall (a metà raggio la stessa accel. di 1.5*forza), GrabCenter False, MagnetOn acceso",
		s.contains("\t.InitMagnet tps_campo_1, " + str(forza_pozzo) + "\n\t.GrabCenter = False\n\t.MagnetOn = True\n")
		and absf(forza_pozzo - 5.0420) < 0.05)
	_prova("magnete: cvpmMagnet Strength 15 con GrabCenter True, spento all'inizio, comandi TpsAccendi/TpsSpegni",
		s.contains("\t.InitMagnet tps_campo_2, 15\n\t.GrabCenter = True\n\t.MagnetOn = False\n")
		and s.contains("Sub tps_campo_2_TpsAccendi() : mtps_campo_2.MagnetOn = True : End Sub")
		and s.contains("Sub tps_campo_2_TpsSpegni() : mtps_campo_2.MagnetOn = False : End Sub"))
	# con forza_vpx il pozzo usa quel valore (nessuna conversione)
	var tav2 := _tavolo({"campi": [{"id": "p2", "tipo": "pozzo", "pos": Vector2(100, 100), "raggio": 50.0,
		"forza": 2400.0, "forza_vpx": 7.0, "acceso": false}]})
	var s2 := ScriptCampi.testo(tav2)
	_prova("pozzo con forza_vpx: usa il valore di VPX (7) invece della conversione",
		s2.contains("\t.InitMagnet tps_campo_1, 7\n\t.GrabCenter = False\n\t.MagnetOn = False\n"))
	_prova("pozzo/magnete: nessun campo non nativo", ScriptCampi.non_nativi(tav).is_empty())


## E11b passo 4 — POZZO col vero interprete (core.vbs): la pallina è attratta con la formula di cvpmMagnet.AttractBall.
func _prova_pozzo_interprete() -> void:
	var tav := _tavolo({"campi": [{"id": "p1", "tipo": "pozzo", "pos": Vector2(200, 300), "raggio": 60.0,
		"forza_vpx": 5.0, "acceso": true}]})
	var r: Array = _accendi(tav)
	var st: ScriptTavoloVPX = r[0]
	var f: FisicaVPX = r[1]
	var avvio: bool = st.avvia()
	var rap: Dictionary = st.rapporto()
	var scritti: Array = []
	st.traccia = func(_nome: String, tipo: String, membro: String, modo: int, args: Array, _risp: Array) -> void:
		if modo == 1 and tipo == "ball" and (membro == "velx" or membro == "vely"):
			scritti.append([membro, float(args[0])])
	var cx := 200.0 * S
	var cy := 300.0 * S
	var raggio := 60.0 * S
	var forza := 5.0
	var b: PallaVPX = f.nuova_pallina(Vector3(120.0 * S, cy, 25.0), Vector3(500.0 * S / 100.0, 0.0, 0.0))
	var n_scatti := 0
	var scarto_max := 0.0
	for i in 500:
		var p0: Vector3 = b.pos
		var vel0: Vector3 = b.vel
		st.scatta_timer(f.tempo_ms)
		if b.vel != vel0 and absf(p0.x - cx) < raggio and absf(p0.y - cy) < raggio:
			var dx := p0.x - cx
			var dy := p0.y - cy
			var dist := sqrt(dx * dx + dy * dy)
			if dist <= raggio and dist >= 1.0:
				var ratio := dist / (1.5 * raggio)
				var force := forza * exp(-0.2 / ratio) / (ratio * ratio * 56.0) * 1.5
				var ex := (vel0.x - dx * force / dist) * 0.985
				var ey := (vel0.y - dy * force / dist) * 0.985
				scarto_max = maxf(scarto_max, maxf(absf(b.vel.x - ex), absf(b.vel.y - ey)))
				n_scatti += 1
		f.avanza_ms(1)
		if b.pos.x > 280.0 * S:
			break
	var v_fin_mm := Vector2(b.vel.x, b.vel.y).length() * (1.0 / S) * 100.0
	print("  pozzo interprete: avvio %s, errori_script %d, %d scatti, %d scritture, scarto max %.9f, vel finale %.1f mm/s" % [
		str(avvio), int(rap.get("errori_script", -1)), n_scatti, scritti.size(), scarto_max, v_fin_mm])
	_prova("pozzo: cvpmMagnet.AttractBall (scarto max %.9f < 1e-4) e la pallina non ha più i 500 mm/s d'ingresso" % scarto_max,
		avvio and int(rap.get("errori_script", 9)) == 0 and n_scatti > 0 and scarto_max < 1e-4
		and scritti.size() >= 2 and absf(v_fin_mm - 500.0) > 0.5)


## E11b passo 5 — CAPTIVE: 4 pezzi nativi, script cvpmCaptiveBall generato anche senza campi.
func _prova_captive_traduzione() -> void:
	var tav := _tavolo({"captive": [{"id": "pr1", "casa": Vector2(300, 400), "angolo": 0.0, "corsa": 90.0,
		"nome": "", "bersaglio": Vector2(300, 310)}]})
	var pz := TraduciEditor.captive(tav)
	var nomi: Array = pz.map(func(p): return str(p.get("name", "")) + "/" + str(p.get("$type", "")))
	print("  captive: %s" % str(nomi))
	_prova("captive: 4 pezzi nativi (kicker casa, surface collare con hitEvent, Trigger trig e bersaglio)",
		pz.size() == 4 and nomi == ["tps_prig_1_casa/kicker", "tps_prig_1_muro/surface", "tps_prig_1_trig/trigger", "tps_prig_1_bers/trigger"]
		and bool(pz[1].get("hitEvent", false)) and bool(pz[1].get("collidable", false))
		and int(pz[2].get("shape", -1)) == 4 and int(pz[3].get("shape", -1)) == 4
		and absf(float(pz[3].get("radius", 0.0)) - (13.5 + 4.0) * S) < 1e-3)
	var s := ScriptCampi.testo(tav)
	_prova("captive: accende lo script generato (nessun campo) e scrive cvpmCaptiveBall come in un tavolo VPX",
		ScriptCampi.ha_campi_nativi(tav) and s.contains("Set mtps_prig_1_casa = New cvpmCaptiveBall")
		and s.contains("\t.InitCaptive tps_prig_1_trig, tps_prig_1_muro, Array(tps_prig_1_casa), 0")
		and s.contains("\t.Start")
		and s.contains("Sub tps_prig_1_trig_Hit() : mtps_prig_1_casa.TrigHit ActiveBall : End Sub")
		and s.contains("Sub tps_prig_1_muro_Hit() : mtps_prig_1_casa.BallHit ActiveBall : End Sub")
		and s.contains("Sub tps_prig_1_casa_Hit() : mtps_prig_1_casa.BallReturn Me : End Sub"))
	var js := TraduciEditor.dati_motore(tav)
	var urti_c: Array = (js.get("urti_tutti", []) as Array).filter(func(u): return str(u.get("parte", "")).begins_with("tps_prig_"))
	print("  captive: %d urti, %d elementi" % [urti_c.size(), (js.get("elementi", []) as Array).size()])
	var ha_kicker := false
	var ha_muro := false
	var ha_trig := false
	var ha_bers := false
	for u in urti_c:
		var pn := str(u.get("parte", ""))
		if pn == "tps_prig_1_casa" and str(u.get("ruolo", "")) == "kicker" and (u.get("p", []) as Array).size() == 3:
			ha_kicker = true
		elif pn == "tps_prig_1_muro":
			ha_muro = true
		elif pn == "tps_prig_1_trig" and str(u.get("tipo", "")) == "sensore":
			ha_trig = true
		elif pn == "tps_prig_1_bers" and str(u.get("tipo", "")) == "sensore":
			ha_bers = true
	var n_el_c := (js.get("elementi", []) as Array).filter(func(e): return str(e.get("nome", "")).begins_with("tps_prig_")).size()
	_prova("captive: urti del kicker (3 valori, ruolo kicker), Trigger cerchi e collare; 4 elementi",
		ha_kicker and ha_muro and ha_trig and ha_bers and n_el_c == 4,
		"kicker %s muro %s trig %s bers %s elementi %d" % [str(ha_kicker), str(ha_muro), str(ha_trig), str(ha_bers), n_el_c])


## E11b passo 5 — CAPTIVE col vero interprete: Start crea la pallina sul kicker; il colpo sul collare la calcia con la
## formula di cvpmCaptiveBall.BallHit e il Trigger al bersaglio vede il passaggio.
func _prova_captive_interprete() -> void:
	var tav := _tavolo({"captive": [{"id": "pr1", "casa": Vector2(300, 400), "angolo": 0.0, "corsa": 90.0,
		"nome": "", "bersaglio": Vector2(300, 310)}]})
	var r: Array = _accendi(tav)
	var st: ScriptTavoloVPX = r[0]
	var f: FisicaVPX = r[1]
	if st == null or f == null:
		_prova("captive interprete: script e fisica caricati", false, str(st.rapporto().get("errori", []) if st else ""))
		return
	var avvio: bool = st.avvia()
	var rap: Dictionary = st.rapporto()
	var k = f.buca("tps_prig_1_casa")
	var cattiva = k.palla_presa if k != null else null
	print("  captive interprete: avvio %s, errori_script %d, palline %d, pallina prigioniera %s" % [
		str(avvio), int(rap.get("errori_script", -1)), f.palline.size(), str(cattiva != null)])
	_prova("captive: avvio senza errori, cvpmCaptiveBall.Start crea la pallina sul kicker casa (presa, ferma a casa)",
		avvio and int(rap.get("errori_script", 9)) == 0 and cattiva != null and f.palline.size() == 1
		and cattiva.locked_in_kicker and a_mm(cattiva.pos).distance_to(Vector2(300, 400)) < 0.5,
		"errori %s" % str(rap.get("errori", [])))
	if cattiva == null:
		return
	# pallina di gioco che arriva da sotto (il canale punta in su: angolo 0 = -Y) a 800 mm/s
	f.eventi.clear()
	var gb: PallaVPX = f.nuova_pallina(Vector3(300.0 * S, 480.0 * S, 25.0), Vector3(0.0, -800.0 * S / 100.0, 0.0))
	var v_cattiva_0: Vector3 = cattiva.vel
	var ev: Array = []
	for i in 600:
		f.avanza_ms(1)
		if f.eventi.size() > 0:
			for e in f.eventi:
				ev.append(str(e[0]) + ":" + str(e[1]))
			f.eventi.clear()
		if cattiva.vel.y < -1.0 and gb.vel.y > 0.0 and ev.has("entra:tps_prig_1_bers"):
			break
	print("  captive: dopo il colpo la prigioniera va a (%.4f, %.4f) VPU/VPT (era %s); pallina di gioco vel (%.3f, %.3f) VPU/VPT; eventi %s" % [
		cattiva.vel.x, cattiva.vel.y, str(v_cattiva_0), gb.vel.x, gb.vel.y, str(ev.slice(0, 6))])
	# forza di cvpmCaptiveBall.BallHit con mBallDir=0 e impatto quasi verticale: ~0.5 * velocità d'ingresso (14.8 VPU/VPT)
	_prova("captive: il collare colpito fa calciare la prigioniera in su (cvpmCaptiveBall.BallHit: vel y ≈ -0.5·v_in ≈ -7.4) e il Trigger al bersaglio manda entra:tps_prig_1_bers",
		cattiva.vel.y < -5.0 and cattiva.vel.y > -9.5 and absf(cattiva.vel.x) < 1.0
		and gb.vel.y > 1.0 and ev.has("entra:tps_prig_1_bers"), str(ev.slice(0, 8)))
	_prova("captive: la pallina prigioniera parte da casa (300, 400) e arriva oltre il bersaglio (330, 310) mm",
		cattiva != null and a_mm(cattiva.pos).distance_to(Vector2(300, 400)) > 30.0, "pos %s" % str(a_mm(cattiva.pos) if cattiva else Vector2.ZERO))


func a_mm(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y) * MM


## In gioco (TavoloVPX, tavolo DISEGNATO): TERRITORI e TORRETTE senza script generato.
func _prova_in_gioco_territori_torrette() -> void:
	var tav := _tavolo({
		"torrette": [{"id": "torr1", "pos": Vector2(300, 400), "raggio": 13.0, "forza": 420.0}],
		"territori": [{"id": "terr1", "pos": Vector2(300, 650), "dim": Vector2(120, 80), "angolo": 0.0, "nome": "T", "luci": 3, "tiri": "", "pallina_sopra": true}],
	})
	var t: TavoloVPX = TavoloVPX.new(tav)
	add_child(t)
	var ev: Array = []
	t.evento.connect(func(tipo: String, id: String, _p: Vector2) -> void: ev.append(tipo + ":" + id))
	for i in 4:
		await get_tree().physics_frame
	print("  in gioco terr/torr: motore «%s», script generato %s" % [t.descrizione_motore(), str(t.script_campi_generato())])
	_prova("in gioco: territorio e torretta sono nativi e NON accendono lo script generato",
		t.fisica != null and t.fisica.mondo != null and not t.script_campi_generato() and t.campi_nativi.is_empty())
	# 1) la pallina passa nel territorio: nessuna collisione e 1 evento «territorio»
	ev.clear()
	var b1: Pallina = t.genera_pallina(Vector2(300, 730), Vector2(0, -500))
	for i in 25:
		await get_tree().physics_frame
	var v1 := t.velocita_pallina(b1)
	var n_terr := ev.count("territorio:terr1")
	print("  in gioco territorio: vel dopo (%.2f, %.2f) mm/s, eventi territorio %d" % [v1.x, v1.y, n_terr])
	_prova("in gioco territorio: 1 evento «territorio:terr1» e la pallina non è toccata (vel 0,-500)",
		n_terr == 1 and absf(v1.x) < 0.5 and absf(v1.y + 500.0) < 2.0, str(ev))
	# 2) la pallina colpisce la torretta: respinta + 1 evento «torretta»
	ev.clear()
	var b2: Pallina = t.genera_pallina(Vector2(300, 480), Vector2(0, -500))
	for i in 25:
		await get_tree().physics_frame
	var v2 := t.velocita_pallina(b2)
	var n_tor := ev.count("torretta:torr1")
	print("  in gioco torretta: vel dopo (%.2f, %.2f) mm/s, eventi torretta %d" % [v2.x, v2.y, n_tor])
	_prova("in gioco torretta: Bumper respinge (vel y +≈ forza 420 mm/s) e 1 evento «torretta:torr1»",
		n_tor == 1 and v2.y > 300.0, "vel %s eventi %s" % [str(v2), str(ev)])
	t.togli_tutte()
	t.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


## In gioco: LAME (due Surface con Collidable): il colpo fa scattare «lama» e commuta la posizione.
func _prova_in_gioco_lame() -> void:
	var tav := _tavolo({"lame": [{"id": "lama1", "perno": Vector2(300, 400), "lunghezza": 60.0,
		"angolo_a": 0.0, "angolo_b": -1.5707963267948966, "posizione": "a", "cambia": "colpo"}]})
	var t: TavoloVPX = TavoloVPX.new(tav)
	add_child(t)
	var ev: Array = []
	t.evento.connect(func(tipo: String, id: String, _p: Vector2) -> void: ev.append(tipo + ":" + id))
	for i in 4:
		await get_tree().physics_frame
	_prova("in gioco lama: tavolo disegnato con la lama, senza script generato (nessun campo né prigioniera)",
		t.fisica != null and t.fisica.mondo != null and not t.script_campi_generato() and t.lame_in_b.get("lama1", true) == false)
	# pallina che sale e colpisce la lama in posizione A (orizzontale a y=400)
	var b1: Pallina = t.genera_pallina(Vector2(330, 520), Vector2(0, -700))
	for i in 20:
		await get_tree().physics_frame
	var n_l1 := ev.count("lama:lama1")
	var v1 := t.velocita_pallina(b1)
	print("  in gioco lama: 1° tiro eventi lama %d, vel dopo colpo (%.1f, %.1f) mm/s" % [n_l1, v1.x, v1.y])
	_prova("in gioco lama: la pallina colpisce la lama in A → 1 evento «lama:lama1» e rimbalza (vel y > 0)",
		n_l1 == 1 and v1.y > 50.0, "eventi %s vel %s" % [str(ev), str(v1)])
	# attesa che la lama commuti (aspetta la zona libera: ~25 fotogrammi)
	for i in 60:
		await get_tree().physics_frame
	var mossa := ev.count("lama_mossa:lama1")
	print("  in gioco lama: dopo il colpo in_b=%s, eventi lama_mossa %d" % [str(t.lame_in_b.get("lama1", null)), mossa])
	_prova("in gioco lama: colpo → muovi_lama commuta in B (lame_in_b vero) e manda «lama_mossa»",
		bool(t.lame_in_b.get("lama1", false)) and mossa == 1, str(ev))
	# secondo tiro: in B la lama è verticale (x=300): la pallina a x=330 passa senza colpirla
	ev.clear()
	var b2: Pallina = t.genera_pallina(Vector2(330, 520), Vector2(0, -700))
	for i in 25:
		await get_tree().physics_frame
	var v2 := t.velocita_pallina(b2)
	var n_l2 := ev.count("lama:lama1")
	print("  in gioco lama: 2° tiro eventi lama %d, pallina a (%.1f, %.1f) mm" % [n_l2, b2.global_position.x, b2.global_position.y])
	_prova("in gioco lama: in posizione B (verticale) la pallina a x=330 passa: nessun evento lama, continua in su (vel y < -600)",
		n_l2 == 0 and b2.global_position.y < 360.0 and v2.y < -600.0, "eventi %s pos %s" % [str(ev), str(b2.global_position)])
	t.togli_tutte()
	t.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


## In gioco: MAGNA-SAVE nativo (cvpmMagnet con GrabCenter): presa al centro, tenuta, lancio con VelX/VelY.
func _prova_in_gioco_magnete() -> void:
	var tav := _tavolo({"campi": [{"id": "m1", "tipo": "magnete", "pos": Vector2(300, 300), "raggio": 60.0,
		"acceso": true, "tempo_presa": 0.3, "tempo_rilascio": 0.2, "lancio_dir": Vector2(0, -1), "lancio_vel": 900.0}]})
	var t: TavoloVPX = TavoloVPX.new(tav)
	add_child(t)
	var ev: Array = []
	t.evento.connect(func(tipo: String, id: String, _p: Vector2) -> void: ev.append(tipo + ":" + id))
	for i in 6:
		await get_tree().physics_frame
	var rap: Dictionary = t.script_tavolo().rapporto() if t.script_tavolo() != null else {}
	print("  in gioco magnete: motore «%s», script generato %s, errori_script %d, campi nativi %s" % [
		t.descrizione_motore(), str(t.script_campi_generato()), int(rap.get("errori_script", -1)), str(t.campi_nativi)])
	_prova("in gioco magnete: script generato acceso col cvpmMagnet (GrabCenter), campo nativo, nessun errore di script",
		t.script_campi_generato() and t.campi_nativi.has("m1") and int(rap.get("errori_script", 9)) == 0
		and (rap.get("file_letti", []) as Array).size() >= 1, str(rap.get("errori", [])))
	ev.clear()
	var b: Pallina = t.genera_pallina(Vector2(300, 320), Vector2.ZERO)
	var preso: bool = t.attiva_magnete("m1")
	# 0,15 s: la pallina è attratta e tenuta al centro (GrabCenter di core.vbs)
	for i in 9:
		await get_tree().physics_frame
	var p_centro := b.global_position
	var v_centro := t.velocita_pallina(b)
	print("  in gioco magnete: attiva %s, dopo 0,15 s pos (%.2f, %.2f) mm (centro 300, 300), vel (%.2f, %.2f) mm/s" % [
		str(preso), p_centro.x, p_centro.y, v_centro.x, v_centro.y])
	_prova("in gioco magnete: preso e tenuto al centro da cvpmMagnet con GrabCenter (pos a < 1,5 mm da 300,300, vel ~0) e evento magnete_presa",
		preso and p_centro.distance_to(Vector2(300, 300)) < 1.5 and v_centro.length() < 5.0 and ev.has("magnete_presa:m1"),
		"pos %s vel %s eventi %s" % [str(p_centro), str(v_centro), str(ev)])
	# dopo tempo_presa 0,3 + tempo_rilascio 0,2 → lanciata a 900 mm/s verso l'alto (lancio_dir 0,-1)
	for i in 40:
		await get_tree().physics_frame
		if ev.has("magnete_lancio:m1"):
			break
	var v_lancio := t.velocita_pallina(b)
	print("  in gioco magnete: dopo il rilascio vel (%.2f, %.2f) mm/s, eventi %s" % [v_lancio.x, v_lancio.y, str(ev)])
	_prova("in gioco magnete: al rilascio la pallina parte a 900 mm/s verso l'alto (vel ~0,-900) ed evento magnete_lancio",
		ev.has("magnete_lancio:m1") and absf(v_lancio.x) < 1.0 and absf(v_lancio.y + 900.0) < 6.0,
		"vel %s eventi %s" % [str(v_lancio), str(ev)])
	t.togli_tutte()
	t.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


## In gioco: PALLINA PRIGIONIERA nativa (cvpmCaptiveBall): evento «captive», mai pallina di gioco, togli_tutte la lascia.
func _prova_in_gioco_captive() -> void:
	var tav := _tavolo({"captive": [{"id": "pr1", "casa": Vector2(300, 400), "angolo": 0.0, "corsa": 90.0,
		"nome": "", "bersaglio": Vector2(300, 310), "fermo": [Vector2(286.5, 400.0), Vector2(313.5, 400.0)]}]})
	var t: TavoloVPX = TavoloVPX.new(tav)
	add_child(t)
	var ev: Array = []
	t.evento.connect(func(tipo: String, id: String, _p: Vector2) -> void: ev.append(tipo + ":" + id))
	for i in 6:
		await get_tree().physics_frame
	var rap: Dictionary = t.script_tavolo().rapporto() if t.script_tavolo() != null else {}
	print("  in gioco captive: motore «%s», script generato %s, errori_script %d, palline di gioco %d, palline nel motore %d" % [
		t.descrizione_motore(), str(t.script_campi_generato()), int(rap.get("errori_script", -1)),
		t.palline.size(), (t.fisica.palline.size() if t.fisica != null else -1)])
	_prova("in gioco captive: script generato col cvpmCaptiveBall, la pallina prigioniera è nel motore ma NON è una pallina di gioco",
		t.script_campi_generato() and int(rap.get("errori_script", 9)) == 0 and t.palline.size() == 0
		and t.fisica.palline.size() == 1, str(rap.get("errori", [])))
	ev.clear()
	var b: Pallina = t.genera_pallina(Vector2(300, 480), Vector2(0, -800))
	for i in 60:
		await get_tree().physics_frame
		if ev.has("captive:pr1"):
			break
	print("  in gioco captive: eventi %s, palline di gioco %d, palline nel motore %d" % [
		str(ev), t.palline.size(), (t.fisica.palline.size() if t.fisica != null else -1)])
	_prova("in gioco captive: il colpo sul collare manda l'evento «captive:pr1» e la prigioniera non diventa una pallina di gioco (né persa né multiball)",
		ev.has("captive:pr1") and t.palline.size() == 1 and t.fisica.palline.size() == 2 and not ev.any(func(e): return str(e).begins_with("buca:")),
		str(ev))
	t.togli_tutte()
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("  in gioco captive: dopo togli_tutte palline di gioco %d, palline nel motore %d" % [
		t.palline.size(), (t.fisica.palline.size() if t.fisica != null else -1)])
	_prova("in gioco captive: togli_tutte svuota le palline di gioco ma lascia la prigioniera nel motore",
		t.palline.size() == 0 and t.fisica.palline.size() == 1)
	t.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


## In gioco: DEVIATORI a fine rampa (Ramp.Collidable): la rampa del ramo scelto è solida, l'altra no; alterna.
func _prova_in_gioco_deviatori() -> void:
	var tav := _tavolo({
		"rampe": [
			{"id": "R", "punti": [Vector3(300, 600, 0), Vector3(300, 500, 0)], "solida": false},
			{"id": "S1", "punti": [Vector3(300, 500, 0), Vector3(240, 400, 0)], "solida": false},
			{"id": "S2", "punti": [Vector3(300, 500, 0), Vector3(360, 400, 0)], "solida": false},
		],
		"deviatori": [{"id": "dev1", "rampa": "R", "aperto_verso": "S1", "chiuso_verso": "S2", "aperto": true, "alterna": true}],
	})
	var t: TavoloVPX = TavoloVPX.new(tav)
	add_child(t)
	var ev: Array = []
	t.evento.connect(func(tipo: String, id: String, _p: Vector2) -> void: ev.append(tipo + ":" + id))
	for i in 4:
		await get_tree().physics_frame
	print("  in gioco deviatori: dev1 aperto=%s (rampa di uscita scelta S1)" % str(t.deviatori.get("dev1", null)))
	_prova("in gioco deviatori: all'avvio il ramo scelto è S1 (aperto vero)", bool(t.deviatori.get("dev1", false)))
	var b1: Pallina = t.genera_pallina(Vector2(300, 640), Vector2(0, -900))
	for i in 70:
		await get_tree().physics_frame
		if b1.global_position.y < 450.0:
			break
	var p1 := b1.global_position
	print("  in gioco deviatori: 1° pallina a (%.1f, %.1f) mm, dev1=%s, eventi %s" % [p1.x, p1.y, str(t.deviatori.get("dev1", null)), str(ev.slice(0, 6))])
	_prova("in gioco deviatori: 1° pallina prende il ramo S1 (x < 300) e il deviatore alterna (dev1 falso) mandando «deviatore:dev1»",
		p1.x < 290.0 and p1.y < 470.0 and t.deviatori.get("dev1", true) == false and ev.has("deviatore:dev1"),
		"pos %s eventi %s" % [str(p1), str(ev)])
	ev.clear()
	var b2: Pallina = t.genera_pallina(Vector2(300, 640), Vector2(0, -900))
	for i in 70:
		await get_tree().physics_frame
		if b2.global_position.y < 450.0:
			break
	var p2 := b2.global_position
	print("  in gioco deviatori: 2° pallina a (%.1f, %.1f) mm, dev1=%s" % [p2.x, p2.y, str(t.deviatori.get("dev1", null))])
	_prova("in gioco deviatori: 2° pallina prende il ramo S2 (x > 300) dopo l'alternanza",
		p2.x > 310.0 and p2.y < 470.0, "pos %s eventi %s" % [str(p2), str(ev)])
	t.togli_tutte()
	t.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
