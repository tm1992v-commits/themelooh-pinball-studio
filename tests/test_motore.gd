# SPDX-License-Identifier: GPL-3.0-or-later
## Collaudo dei MECCANISMI del motore su un tavolo di prova semplice (non legato a nessun tema):
## livelli (piano rialzato), passaggio che risale su un livello, binari concatenati con deviatore, porte mobili,
## spinner, captive ball, bersagli mobili, prigione con palline visibili, sicurezza dei livelli.
## Avvio: godot --headless --fixed-fps 60 --path . res://tests/test_motore.tscn
extends Node

var tavolo: TavoloFisico
var eventi: Array = []
var ok := 0
var falliti: Array[String] = []

const ZONA := [Vector2(50, 50), Vector2(350, 50), Vector2(350, 250), Vector2(50, 250)]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_esegui.call_deferred()

static func descrizione() -> Dictionary:
	var d := {}
	d["nome"] = "prova"
	d["dimensioni"] = Vector2(600, 1000)
	d["campo"] = 590.0
	d["centro_x"] = 300.0
	d["raggio_pallina"] = 13.5
	var z := PackedVector2Array(ZONA)
	z.append(ZONA[0])
	d["muri"] = [
		{"id": "scatola", "punti": PackedVector2Array([Vector2(0, 1060), Vector2(0, 0), Vector2(600, 0), Vector2(600, 1060)]), "tipo": "legno"},
		{"id": "palco", "punti": z, "tipo": "metallo", "livello": 1},
		# canale della captive ball
		{"id": "canale_sx", "punti": PackedVector2Array([Vector2(470, 470), Vector2(470, 300), Vector2(504, 300), Vector2(504, 470)]), "tipo": "metallo"},
	]
	d["livelli"] = {1: {"altezza": 40.0, "zona": PackedVector2Array(ZONA)}}
	d["cancello"] = [Vector2(595, 0), Vector2(595, 1)]
	d["lancio"] = {"pos": Vector2(598, 2000), "corsia_x": 597.0}
	d["palette"] = [{"id": "mini", "perno": Vector2(300, 225), "verso": -1.0, "lunghezza": 45.0, "comando": "paletta_sx", "livello": 1, "spessore": 8.0}]
	d["paletta_angoli"] = Vector2(0.5, -0.5)
	d["fionde"] = []
	d["bumper"] = [{"id": "bumper_palco", "pos": Vector2(200, 130), "raggio": 25.0, "livello": 1}]
	d["bersagli"] = []
	for i in 3:
		d["bersagli"].append({"id": "fila_t%d" % i, "pos": Vector2(150 + 40 * i, 950), "angolo": 0.0, "dim": Vector2(24, 8), "abbattibile": true, "gruppo": "fila_t"})
	d["bersagli_mobili"] = [{"id": "barca", "gruppo": "barca", "da": Vector2(100, 420), "a": Vector2(220, 420), "periodo": 2.0, "dim": Vector2(40, 10), "sparisce": 1.0}]
	d["buche"] = [
		{"id": "vuk", "pos": Vector2(100, 760), "raggio": 15.0, "tipo": "passaggio", "passaggio": "sotto"},
		{"id": "prigione", "pos": Vector2(550, 700), "raggio": 15.0, "tipo": "prigione", "posti": [Vector2(550, 640), Vector2(550, 610)],
			"uscita": Vector2(550, 760), "uscita_dir": Vector2(0, 1), "uscita_vel": 300.0},
	]
	d["passaggi"] = [{"id": "sotto", "percorso": PackedVector2Array([Vector2(100, 760), Vector2(100, 200)]), "vel_interna": 800.0,
		"uscita": Vector2(120, 200), "uscita_dir": Vector2(0, -1), "uscita_vel": 300.0, "variazione": 0.0, "uscita_livello": 1}]
	d["rampe"] = [
		{"id": "r1", "punti": [Vector3(300, 760, 0), Vector3(300, 650, 30), Vector3(300, 560, 50)]},
		{"id": "r2", "punti": [Vector3(300, 560, 50), Vector3(300, 400, 45), Vector3(300, 160, 40)], "livello_fine": 1},
		{"id": "r3", "punti": [Vector3(300, 560, 50), Vector3(380, 640, 25), Vector3(400, 760, 0)]},
	]
	d["deviatori"] = [{"id": "D", "rampa": "r1", "aperto_verso": "r2", "chiuso_verso": "r3"}]
	d["bocca_rampa"] = 30.0
	d["porte"] = [{"id": "porta", "punti": PackedVector2Array([Vector2(150, 560), Vector2(250, 560)])}]
	d["spinner"] = [{"id": "spinner", "pos": Vector2(60, 600), "larghezza": 40.0}]
	d["captive"] = [{"id": "bilancia", "casa": Vector2(487, 440), "fermo": [Vector2(470, 462), Vector2(504, 462)], "bersaglio": Vector2(487, 318), "corsa": 125.0}]
	d["sensori"] = []
	d["cancelli"] = [{"id": "cg", "pos": Vector2(450, 900), "larghezza": 60.0, "angolo": 0.0}]
	return d

func _esegui() -> void:
	await get_tree().process_frame
	tavolo = TavoloFisico.new(descrizione())
	add_child(tavolo)
	tavolo.evento.connect(func(t, id, _p): eventi.append(t + ":" + id))
	await passi(2)
	await _test_livelli()
	await _test_vuk()
	await _test_deviatore()
	await _test_porta()
	await _test_spinner()
	await _test_captive()
	await _test_mobile()
	await _test_prigione()
	await _test_sicurezza_livello()
	await _test_cancello()
	await _test_fila()
	await _test_fisica_tavolo()
	await _test_magnete_attira()
	await _test_campi_editor()       # R11B: magnete e piatto rotante col motore dell'editor
	await _test_campi_vpx()          # R11B: gli stessi campi col motore VPX (riserva GDScript e mondo C++)
	_test_vpx_buca()
	_test_vpx_bersaglio()
	_test_stati_pezzi()
	_test_regola_a_tempo()
	_test_tavolo_vecchio()
	_test_vpx_mondo()
	_test_vpx_mondo_mobili()
	await _test_imposta_solido()
	await _test_porte_due_sensori()
	await _test_sensori_verso()
	await _test_ritorno_buche()
	_test_ritorni_script()
	await _test_ritorno_buche_vecchie()
	await _test_ritorno_buche_vpx()
	await _test_sequenze_luci()
	await _test_sensore_quota()  # R10D2: sensori in quota col motore dell'editor (rampa finta, 1/0/2 passaggi, costo)
	await _test_calo()          # (chiude il tavolo di prova: resta l'ultima)
	print("\n==== MOTORE: %d OK, %d FALLITI ====" % [ok, falliti.size()])
	for f in falliti:
		print("  FALLITO: ", f)
	get_tree().quit(0 if falliti.is_empty() else 1)

## R6 (04/12/2026): RITORNI FRA BUCHE (teletrasporto). Una buca che nello script DISTRUGGE la pallina e, dopo i suoi
## timer, un'altra buca che ne CREA una nuova e la calcia: riconoscimento dal testo (con e senza timer in mezzo) e
## funzionamento sul tavolo minimo (motore dell'editor: due buche collegate).
func _test_ritorni_script() -> void:
	# a) distruzione e creazione nella stessa Sub: nessun timer
	var a := "Sub K_hit()\n  k.destroyball\n  k2.createball\n  k2.kick 180, 5\nEnd Sub\n"
	var ra: Dictionary = ScriptVPX.ritorni(a, {})
	controlla(ra.has("k") and str(ra["k"]["a"]) == "k2" and int(ra["k"]["tempo_ms"]) == 0
		and is_equal_approx(float(ra["k"]["kick"][0]), 180.0) and is_equal_approx(float(ra["k"]["kick"][1]), 5.0),
		"ritorni: buca che distrugge + buca che crea nella stessa Sub (k → k2, calcio 180°, 5)")
	# b) con DUE timer in mezzo: il tempo è la somma degli intervalli (600 + 300 = 900 ms)
	var b := "Sub K9_hit()\n  k9.destroyball\n  Timer009.enabled=1\nEnd Sub\n" \
		+ "Sub timer009_timer\n  Timer009.enabled=0\n  Timer010.enabled=1\nEnd Sub\n" \
		+ "Sub timer010_timer\n  Timer010.enabled=0\n  k10.createball\n  k10.kick 180, 5\nEnd Sub\n"
	var rb: Dictionary = ScriptVPX.ritorni(b, {"timer009": 600, "timer010": 300})
	controlla(rb.has("k9") and str(rb["k9"]["a"]) == "k10" and int(rb["k9"]["tempo_ms"]) == 900
		and str(rb["k9"]["timer"]) == str(["timer009", "timer010"]),
		"ritorni: catena di due timer (600+300 ms = %d ms, k9 → k10)" % int(rb.get("k9", {}).get("tempo_ms", -1)))
	# c) buca che distrugge e basta: nessun ritorno (non si inventa niente)
	controlla(ScriptVPX.ritorni("Sub K_hit()\n  k.destroyball\nEnd Sub\n", {}).is_empty(),
		"ritorni: buca che distrugge senza createball = nessun ritorno")
	# e) R14F (12/12/2026): DUE calci per la stessa buca nello script. Vale quello scritto NEL CORPO che crea la
	# pallina (dove nasce e riparte), non il più forte di tutto lo script: la buca del blocco del pilota nasceva con il
	# calcio del rilascio (15) invece che ferma (0) e la pallina usciva subito, senza contare un blocco.
	var e2 := "Sub Kramp_hit()\n  Kramp.destroyball\n  lock.createball\n  lock.kick 190, 0\nEnd Sub\n" \
		+ "Sub ReleaseLockedBall\n  lock.kick 90, 15\nEnd Sub\n"
	var re: Dictionary = ScriptVPX.ritorni(e2, {})
	controlla(re.has("kramp") and str(re["kramp"]["a"]) == "lock" and is_equal_approx(float(re["kramp"]["kick"][0]), 190.0)
		and is_equal_approx(float(re["kramp"]["kick"][1]), 0.0),
		"ritorni R14F: calcio preso dal corpo che crea la pallina (kramp → lock, 190°, %s, non 90°/15)" % str(re.get("kramp", {}).get("kick", [])))
	# e-bis) se il corpo che crea NON ha un calcio, resta il calcio dello script (comportamento di prima, ripiego)
	var e3 := "Sub A_hit()\n  a.destroyball\n  b.createball\nEnd Sub\nSub Altro\n  b.kick 180, 5\nEnd Sub\n"
	var re3: Dictionary = ScriptVPX.ritorni(e3, {})
	controlla(re3.has("a") and is_equal_approx(float(re3["a"]["kick"][1]), 5.0),
		"ritorni R14F: senza calcio nel corpo che crea, si usa quello dello script (ripiego, forza %s)" % str(re3.get("a", {}).get("kick", [])))
	# d) il tavolo vero di studio: K9 → K10 con i timer del pack (se la cartella c'è)
	# Il percorso del tavolo di studio Ombra non sta nel codice (nome privato): si legge da PE2D_PACK_STUDIO.
	var pack := OS.get_environment("PE2D_PACK_STUDIO")
	if pack != "" and DirAccess.dir_exists_absolute(pack):
		var rp: Dictionary = ScriptVPX.analizza(pack).get("ritorni", {})
		controlla(rp.has("k9") and str(rp["k9"]["a"]) == "k10" and int(rp["k9"]["tempo_ms"]) == 900,
			"ritorni: tavolo di studio Ombra letto dallo script vero (k9 → k10 dopo %d ms)" % int(rp.get("k9", {}).get("tempo_ms", -1)))
	else:
		print("SALTATA  ritorni: cartella del tavolo di studio non trovata (impostare PE2D_PACK_STUDIO)")

func _test_ritorno_buche() -> void:
	var d := descrizione()
	d["buche"] = [
		{"id": "entrata", "pos": Vector2(200, 300), "raggio": 22.0, "tipo": "buca", "tempo": 0.5,
			"uscita_dir": Vector2(0, -1), "uscita_vel": 400.0},
		{"id": "uscita", "pos": Vector2(200, 420), "raggio": 22.0, "tipo": "buca", "tempo": 0.5,
			"uscita_dir": Vector2(0, -1), "uscita_vel": 400.0},
	]
	d["ritorni"] = [{"da": "entrata", "a": "uscita", "tempo": 0.3, "angolo": 180.0, "forza": 270.0, "inclinazione": 0.0}]
	var t := TavoloFisico.new(d)
	add_child(t)
	await passi(2)
	controlla(t.ritorni.has("entrata") and str(t.ritorni["entrata"]["a"]) == "uscita",
		"ritorni: il tavolo legge desc[\"ritorni\"] (entrata → uscita)")
	t.togli_tutte()
	var b: Pallina = t.genera_pallina(Vector2(200, 300), Vector2.ZERO)
	await passi(1)
	# la pallina cade nella buca d'entrata e deve sparire (nascosta), non essere persa
	await passi(3)
	controlla(is_instance_valid(b) and b.nascosta and t.in_ritorno.has(b),
		"ritorni: la pallina entra nella buca e sparisce (nessuna pallina persa)")
	# si aspetta il riapparire (0,3 s = il tempo del ritorno) e si misura NELLO STESSO fotogramma
	var attesa := int(0.3 * Engine.physics_ticks_per_second) + int(0.2 * Engine.physics_ticks_per_second)
	for i in attesa:
		await get_tree().physics_frame
		if is_instance_valid(b) and not b.nascosta:
			break
	var vel: Vector2 = b.linear_velocity if is_instance_valid(b) else Vector2.ZERO
	var dist: float = b.global_position.distance_to(Vector2(200, 420)) if is_instance_valid(b) else 999.0
	controlla(is_instance_valid(b) and not b.nascosta and dist < 40.0 and absf(vel.y - 270.0) < 30.0,
		"ritorni: dopo %.2f s riappare dalla buca d'uscita con il calcio di VPX (angolo 180°, 270 mm/s): distanza %.1f mm, velocità %s" % [
			0.3, dist, str(vel.round())])
	t.queue_free()
	await passi(3)

## R8B (04/12): TAVOLO VECCHIO senza desc["ritorni"]. I ritorni si ricavano come prima da vpx_script (o dallo script
## del pack): questo controllo difende la compatibilità dei tavoli importati prima del salvataggio dei ritorni.
func _test_ritorno_buche_vecchie() -> void:
	var d := descrizione()
	d["buche"] = [
		{"id": "entrata", "vpx": "K9", "pos": Vector2(200, 300), "raggio": 22.0, "tipo": "tiene", "tempo": 0.5,
			"uscita_dir": Vector2(0, -1), "uscita_vel": 400.0},
		{"id": "uscita", "vpx": "K10", "pos": Vector2(200, 420), "raggio": 22.0, "tipo": "tiene", "tempo": 0.5,
			"uscita_dir": Vector2(0, -1), "uscita_vel": 400.0},
	]
	d.erase("ritorni")
	d["vpx_script"] = {"ritorni": {"k9": {"a": "k10", "kick": [180.0, 5.0, 0.0], "tempo_ms": 900,
		"timer": ["timer009", "timer010"], "da": "k9_hit"}}}
	var t := TavoloFisico.new(d)
	add_child(t)
	await passi(2)
	var r: Dictionary = t.ritorni.get("entrata", {})
	controlla(str(r.get("a", "")) == "uscita" and is_equal_approx(float(r.get("tempo", 0.0)), 0.9)
		and is_equal_approx(float(r.get("forza", 0.0)), 269.875),
		"R8B tavolo vecchio: senza desc[\"ritorni\"] il ritorno si ricava da vpx_script (entrata → uscita, 0,90 s, 269,875 mm/s)")
	t.queue_free()
	await passi(3)

## R8B (04/12): RITORNO SALVATO fra due buche, col motore VPX. Le due buche sono pezzi veri del tavolo (campo «vpx»),
## il ritorno è in desc["ritorni"]: la pallina entra in K9, è distrutta e rinasce da K10 calciata.
func _desc_ritorni_vpx() -> Dictionary:
	var d := _desc_minima_vpx()
	d["muri"] = []
	# p dei kicker VPX è in unità VPX: le posizioni dell'editor sono in mm (1 unità = 0,53975 mm)
	var mm := 0.53975
	d["buche"] = [
		{"id": "entrata", "vpx": "K9", "pos": Vector2(500, 500) * mm, "raggio": 13.5, "tipo": "tiene", "tempo": 1.0,
			"uscita_dir": Vector2(0, -1), "uscita_vel": 650.0, "uscita": Vector2(500, 500) * mm},
		{"id": "uscita", "vpx": "K10", "pos": Vector2(500, 800) * mm, "raggio": 13.5, "tipo": "tiene", "tempo": 1.0,
			"uscita_dir": Vector2(0, -1), "uscita_vel": 650.0, "uscita": Vector2(500, 800) * mm},
	]
	d["ritorni"] = [{"da": "entrata", "a": "uscita", "tempo": 0.2, "angolo": 180.0, "forza": 270.0, "inclinazione": 0.0}]
	var js := {"fisica": {"gravita": [0.0, 0.3, -1.78]}, "tavolo": {"bordi": [0, 0, 1000, 2000]},
		"urti_tutti": [
			{"tipo": "sensore", "ruolo": "kicker", "parte": "K9", "p": [500, 500, 25], "box": [475, 475, 0, 525, 525, 50]},
			{"tipo": "sensore", "ruolo": "kicker", "parte": "K10", "p": [500, 800, 25], "box": [475, 775, 0, 525, 825, 50]},
		],
		"elementi": [
			{"tipo": "kicker", "nome": "K9", "proprieta": {"Legacy": true, "Enabled": true, "Scatter": 0.0, "HitAccuracy": 0.7, "FallThrough": false}},
			{"tipo": "kicker", "nome": "K10", "proprieta": {"Legacy": true, "Enabled": true, "Scatter": 0.0, "HitAccuracy": 0.7, "FallThrough": false}},
		]}
	d["vpx_motore"] = CaricaVPX.impacchetta(js)
	return d

func _test_ritorno_buche_vpx() -> void:
	FisicaVPX.solo_gdscript = true
	var tv := TavoloVPX.new(_desc_ritorni_vpx())
	add_child(tv)
	await passi(3)
	controlla(tv.fisica != null and tv.ritorni.has("entrata"),
		"R8B ritorno salvato (VPX): il tavolo carica desc[\"ritorni\"] e le due buche sono pezzi veri")
	var buca_a := Vector2(500, 500) * 0.53975
	var buca_b := Vector2(500, 800) * 0.53975
	tv.genera_pallina(buca_a, Vector2.ZERO)
	await passi(3)
	await passi(int(0.35 * Engine.physics_ticks_per_second))
	var rinata: Pallina = null
	for bp in tv.palline:
		if is_instance_valid(bp) and bp.global_position.distance_to(buca_b) < 80.0:
			rinata = bp
	var vv: Vector2 = tv.velocita_pallina(rinata) if rinata != null else Vector2.ZERO
	controlla(rinata != null and vv.length() > 40.0,
		"R8B ritorno salvato (VPX): la pallina entra in «entrata», rinasce in «uscita» e va a %.0f mm/s" % vv.length())
	tv.queue_free()
	await passi(3)
	FisicaVPX.solo_gdscript = false

func controlla(cond: bool, nome: String) -> void:
	if cond:
		ok += 1
		print("OK       ", nome)
	else:
		falliti.append(nome)
		print("FALLITO  ", nome)

func passi(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func pulisci() -> void:
	tavolo.togli_tutte()
	eventi.clear()
	await passi(4)

## R10D2 (07/12/2026): SENSORI IN QUOTA col motore dell'editor. La pallina che percorre un binario ha collision_layer = 0,
## quindi l'Area2D di un sensore non la vede: i sensori con «quota»/«rampa» si controllano a ogni fotogramma con
## l'altezza del centro della pallina (TavoloFisico._sensori_in_quota_passo). Qui si misura: 1 passaggio = 1 evento,
## pallina sul piano sotto il sensore = 0, due passaggi = 2, sensore senza quota = Area2D come prima, costo del controllo.
func _test_sensore_quota() -> void:
	var d := _desc_minima_vpx()
	d["muri"] = []
	d["dimensioni"] = Vector2(600, 6000)
	d["rampe"] = [{"id": "rq", "punti": [Vector3(300, 4600, 0), Vector3(300, 4100, 50), Vector3(300, 3600, 100)]}]
	d["sensori"] = [
		{"id": "s_quota", "pos": Vector2(300, 4100), "dim": Vector2(80, 16), "quota": 50.0, "quota_alta": 27.0, "rampa": "rq"},
		{"id": "s_alto", "pos": Vector2(450, 5000), "dim": Vector2(80, 16), "quota": 60.0, "quota_alta": 27.0},
		{"id": "s_piano", "pos": Vector2(150, 5000), "dim": Vector2(80, 16)},
	]
	var t := TavoloFisico.new(d)
	add_child(t)
	var conta := {}
	t.evento.connect(func(tipo: String, id: String, _p: Vector2):
		if tipo == "sensore":
			conta[id] = int(conta.get(id, 0)) + 1)
	await passi(2)
	controlla((t.get("_sensori_quota") as Array).size() == 2 and (t.get("_sensori_quota_dentro") as Dictionary).has("s_quota"),
		"sensore in quota: i due sensori con «quota» non usano l'Area2D, quello senza quota resta il sensore di sempre")
	# --- 1) UN passaggio: la pallina sale sul binario, attraversa il sensore a metà rampa ed esce dalla cima
	var b := t.genera_pallina(Vector2(300, 4600), Vector2.ZERO)
	await passi(1)
	b.sali_su(t.rampe["rq"], 2200.0, 0.0, 0.0)
	var vicino := 1e9                       # distanza minima dal centro del sensore (in pianta)
	var altezza_li := -1.0                  # altezza (fondo) della pallina in quel fotogramma
	var centro_li := -1.0
	for i in 400:
		await get_tree().physics_frame
		if not is_instance_valid(b) or not b.sul_binario():
			break
		var dd := b.global_position.distance_to(Vector2(300, 4100))
		if dd < vicino:
			vicino = dd
			altezza_li = b.altezza
			centro_li = t.altezza_centro_pallina(b)
	print("MISURA SENSORE_IN_QUOTA fondo=%.1f mm centro=%.1f mm (quota del sensore 50,0 mm, volume 50,0-77,0 mm) a %.1f mm dal centro del sensore" % [
		altezza_li, centro_li, vicino])
	controlla(int(conta.get("s_quota", 0)) == 1,
		"sensore in quota: UN passaggio della pallina sul binario = %d evento (atteso 1)" % int(conta.get("s_quota", 0)))
	controlla(centro_li >= 50.0 and centro_li <= 77.0 and absf(altezza_li + t.r_pallina - centro_li) < 0.01,
		"sensore in quota: il centro della pallina passa a %.1f mm, dentro il volume [50,0; 77,0] (fondo %.1f + raggio %.1f)" % [
			centro_li, altezza_li, t.r_pallina])
	# --- 2) DUE passaggi: la pallina non arriva in cima, si ferma e torna giù: 1 evento in salita + 1 in discesa
	await passi(10)
	var b2 := t.genera_pallina(Vector2(300, 4600), Vector2.ZERO)
	await passi(1)
	b2.sali_su(t.rampe["rq"], 1500.0, 0.0, 0.0)
	var giri := 0
	var prima := int(conta.get("s_quota", 0))
	for i in 600:
		await get_tree().physics_frame
		if not is_instance_valid(b2):
			break
		if not b2.sul_binario():
			giri += 1                       # uscita dal binario (in fondo): la pallina è tornata giù
			if giri >= 2:
				break
	controlla(int(conta.get("s_quota", 0)) - prima == 2,
		"sensore in quota: salita e discesa della stessa pallina = %d eventi (attesi 2)" % (int(conta.get("s_quota", 0)) - prima))
	# --- 3) la pallina sul PIANO che passa sotto un altro sensore in quota (stessa forma, quota 60 mm): 0 eventi
	t.genera_pallina(Vector2(450, 5120), Vector2(0, -800))
	await passi(50)
	controlla(int(conta.get("s_alto", 0)) == 0,
		"sensore in quota: la pallina sul piano che passa SOTTO non lo fa scattare (%d eventi su «s_alto», quota 60 mm)" % int(conta.get("s_alto", 0)))
	# --- 4) il sensore SENZA quota è identico a prima (Area2D): la pallina sul piano lo fa scattare una volta
	var b3 := t.genera_pallina(Vector2(150, 5120), Vector2(0, -800))
	var ymin := 1e9
	var xmin := -1.0
	for i in 60:
		await get_tree().physics_frame
		if is_instance_valid(b3):
			ymin = minf(ymin, b3.global_position.y)
			xmin = b3.global_position.x
	print("PROVA_SENSORE_PIANO y minima=%.1f x=%.1f (sensore a y=5000, x=150) eventi s_piano=%d" % [ymin, xmin, int(conta.get("s_piano", 0))])
	controlla(int(conta.get("s_piano", 0)) == 1,
		"sensore senza quota: la pallina sul piano lo fa scattare %d volta (attesa 1, Area2D come prima)" % int(conta.get("s_piano", 0)))
	# --- 5) costo del controllo: 2000 fotogrammi con 8 sensori in quota e 3 palline
	var d8 := _desc_minima_vpx()
	d8["muri"] = []
	d8["dimensioni"] = Vector2(600, 9000)
	d8["rampe"] = []
	var sens8: Array = []
	for i in 8:
		sens8.append({"id": "q%d" % i, "pos": Vector2(40 + 65 * i, 8600), "dim": Vector2(40, 14),
			"quota": 30.0 + 10.0 * i, "quota_alta": 27.0})
	d8["sensori"] = sens8
	var t8 := TavoloFisico.new(d8)
	add_child(t8)
	await passi(2)
	for i in 3:
		t8.genera_pallina(Vector2(100 + 150 * i, 8800), Vector2.ZERO)
	await passi(2)
	var t_inizio := Time.get_ticks_usec()
	for i in 2000:
		t8._sensori_in_quota_passo()
	var us := float(Time.get_ticks_usec() - t_inizio) / 2000.0
	print("COSTO_SENSORI_IN_QUOTA %.1f us per fotogramma = %.4f ms (8 sensori, %d palline)" % [us, us / 1000.0, t8.palline.size()])
	controlla(us < 200.0,
		"sensori in quota: il controllo costa %.4f ms per fotogramma con 8 sensori e 3 palline" % (us / 1000.0))
	t.queue_free()
	t8.queue_free()
	await passi(3)

func aspetta(ev: String, max_s: float) -> bool:
	for i in int(max_s * 240.0):
		if eventi.has(ev):
			return true
		await get_tree().physics_frame
	return false

func _pallina(pos: Vector2, vel: Vector2, liv := 0) -> Pallina:
	var b := tavolo.genera_pallina(pos, vel)
	if liv > 0:
		b.imposta_livello(liv, tavolo.quota_livello(liv))
	return b

# ---------------------------------------------------------------- prove
## Calo del rimbalzo sulla gomma (falloff come VPX, 24/11): colpo forte = rimbalzo in proporzione minore;
## metallo invariato. Tavolo a parte con le pareti di tools/misura_rimbalzi.gd.
func _rimbalzo(t: TavoloFisico, punto: Vector2, v: float) -> float:
	t.togli_tutte()
	await passi(3)
	var b := t.genera_pallina(punto - Vector2(120, 0), Vector2(v, 0))
	var arrivo := 0.0
	for i in 240:
		await get_tree().physics_frame
		var vn := b.linear_velocity.x
		arrivo = maxf(arrivo, vn)
		if vn < -1.0 and b.global_position.distance_to(punto) > 30.0:
			return -vn / maxf(arrivo, 1.0)
	return 0.0

func _test_calo() -> void:
	tavolo.togli_tutte()
	tavolo.queue_free()
	await passi(2)
	var m := preload("res://tools/misura_rimbalzi.gd").new()
	var t := TavoloFisico.new(m._desc())
	m.free()
	add_child(t)
	await passi(2)
	var lento := await _rimbalzo(t, Vector2(600, 180), 500.0)
	var forte := await _rimbalzo(t, Vector2(600, 180), 3000.0)
	var met_l := await _rimbalzo(t, Vector2(600, 480), 500.0)
	var met_f := await _rimbalzo(t, Vector2(600, 480), 3000.0)
	controlla(lento > 0.6 and forte > 0.3 and forte < 0.5, "gomma: rimbalzo che cala col colpo (%.2f a 0,5 m/s, %.2f a 3 m/s; VPX 0,70 e 0,42)" % [lento, forte])
	controlla(absf(met_l - met_f) < 0.05, "metallo: rimbalzo uguale a ogni velocità (%.2f / %.2f)" % [met_l, met_f])
	t.queue_free()
	await passi(2)
	# v0.34 (28/11): fionda fatta con un muro PIENO (come le fionde di VPX): il lato «fionda» deve spingere
	var dm: Dictionary = m2_desc()
	var fio := {"id": "fionda_piena", "tipo": "metallo", "pieno": true, "chiuso": true,
		"controllo": PackedVector2Array([Vector2(1000, 300), Vector2(1000, 700), Vector2(1030, 700), Vector2(1030, 300)]),
		"fionda": [true, false, false, false], "forza_fionda": 900.0}
	CurveEditor.rigenera(fio)
	dm["muri"].append(fio)
	var t2 := TavoloFisico.new(dm)
	add_child(t2)
	var ev2: Array = []
	t2.evento.connect(func(ti, id, _p): ev2.append(ti + ":" + id))
	await passi(2)
	var bf := t2.genera_pallina(Vector2(900, 500), Vector2(300, 0))
	var vmax := 0.0
	for i in 240:
		await get_tree().physics_frame
		if is_instance_valid(bf):
			vmax = maxf(vmax, -bf.linear_velocity.x)
	controlla(ev2.has("fionda:fionda_piena#0") and vmax > 600.0, "fionda su muro pieno: spinge (torna a %.0f mm/s, arrivata a 300)" % vmax)
	t2.queue_free()

func m2_desc() -> Dictionary:
	var m := preload("res://tools/misura_rimbalzi.gd").new()
	var d: Dictionary = m._desc()
	m.free()
	return d

func _test_fila() -> void:
	await pulisci()
	var regole: RegoleBase = load("res://addons/themelooh_pinball_studio/tavoli/base/regole_tavolo.gd").new()
	add_child(regole)
	regole.collega(tavolo)
	regole.stato = RegoleBase.GIOCO
	var prima := regole.punti
	for i in 3:
		_pallina(Vector2(150 + 40 * i, 1000), Vector2(0, -700))
		await aspetta("bersaglio:fila_t%d" % i, 1.0)
		await passi(10)
	var giu: bool = tavolo.bersagli_giu["fila_t0"] and tavolo.bersagli_giu["fila_t2"]
	controlla(regole.punti - prima >= 5000, "fila di abbattibili: tutti giù = premio")
	await pulisci()
	await passi(400)
	controlla(giu and not tavolo.bersagli_giu["fila_t0"] and not tavolo.bersagli_giu["fila_t2"], "fila di abbattibili: poi si rialzano")
	regole.queue_free()

func _test_cancello() -> void:
	await pulisci()
	var b := _pallina(Vector2(450, 960), Vector2(0, -900))
	var passata := await aspetta("cancello:cg", 1.0)
	await passi(30)
	controlla(passata and b.global_position.y < 880.0, "cancelletto: la pallina che sale passa (e lo segnala)")
	await pulisci()
	var c := _pallina(Vector2(450, 830), Vector2(0, 1200))
	await passi(40)
	controlla(c.global_position.y < 895.0, "cancelletto: la pallina che scende si ferma (senso unico)")
	await pulisci()
	var veloce := _pallina(Vector2(450, 850), Vector2(0, 3200))
	await passi(20)
	controlla(veloce.global_position.y < 895.0, "cancelletto: tiene anche a 3200 mm/s")

func _test_livelli() -> void:
	await pulisci()
	var b := _pallina(Vector2(200, 230), Vector2(0, -700), 1)
	controlla(await aspetta("bumper:bumper_palco", 1.5), "livelli: pallina sul Palco colpisce il bumper del Palco")
	await passi(240)
	controlla(Geometry2D.is_point_in_polygon(b.global_position, PackedVector2Array(ZONA)), "livelli: pallina sul Palco resta dentro i muri del Palco")
	controlla(b.quota == 40.0 and b.altezza == 40.0, "livelli: altezza grafica della pallina = altezza del Palco")
	await pulisci()
	var c := _pallina(Vector2(200, 330), Vector2(0, -1100), 0)
	await passi(150)
	controlla(not eventi.has("bumper:bumper_palco"), "livelli: pallina del piano principale passa SOTTO il Palco senza toccarlo")
	controlla(c.global_position.y < 200 or c.linear_velocity.y > 0, "livelli: attraversa la zona del Palco")
	controlla(tavolo.palette["mini"].collision_layer == 2, "livelli: la mini paletta sta sul livello del Palco")

func _test_vuk() -> void:
	await pulisci()
	var b := _pallina(Vector2(100, 700), Vector2(0, 300), 0)
	var entrata := await aspetta("passaggio_entrata:vuk", 1.0)
	var uscita := await aspetta("passaggio_uscita:sotto", 2.0)
	controlla(entrata and uscita, "VUK: la pallina entra nella buca e riappare")
	await passi(2)
	controlla(b.livello == 1 and b.collision_mask == 2, "VUK: riappare sul livello del Palco")

func _test_deviatore() -> void:
	await pulisci()
	tavolo.imposta_deviatore("D", false)
	var b := _pallina(Vector2(300, 800), Vector2(0, -1600))
	controlla(await aspetta("rampa:r3", 3.0), "deviatore chiuso: binario r1 prosegue su r3")
	controlla(not eventi.has("rampa:r2"), "deviatore chiuso: non va su r2")
	await passi(30)
	controlla(b.livello == 0, "deviatore chiuso: scende sul piano principale")
	controlla(eventi.has("rampa:r1"), "binari collegati: di solito conta ogni pezzo (r1 e r3)")
	await pulisci()
	tavolo.d["rampe_catena_una"] = true
	_pallina(Vector2(300, 800), Vector2(0, -1600))
	controlla(await aspetta("rampa:r3", 3.0) and not eventi.has("rampa:r1"), "binari collegati (tavolo da VPX): il giro conta una rampa sola")
	tavolo.d.erase("rampe_catena_una")
	await pulisci()
	tavolo.imposta_deviatore("D", true)
	var c := _pallina(Vector2(300, 800), Vector2(0, -1600))
	controlla(await aspetta("rampa:r2", 3.0), "deviatore aperto: binario r1 prosegue su r2")
	await passi(10)
	controlla(c.livello == 1, "deviatore aperto: r2 porta la pallina sul Palco")
	await pulisci()
	tavolo.imposta_deviatore("D", false)
	var e := _pallina(Vector2(300, 800), Vector2(0, -500))
	controlla(await aspetta("rampa_fallita:r1", 3.0), "binario: tiro debole torna indietro")
	await passi(20)
	controlla(e.livello == 0 and not e.sul_binario(), "binario: dopo il tiro debole resta sul piano principale")

func _test_porta() -> void:
	await pulisci()
	var b := _pallina(Vector2(200, 640), Vector2(0, -900))
	var minimo := 9999.0
	for i in 240:
		if is_instance_valid(b):
			minimo = minf(minimo, b.global_position.y)
		await get_tree().physics_frame
	controlla(minimo > 540.0, "porta chiusa: la pallina rimbalza")
	await pulisci()
	tavolo.apri_porta("porta", true)
	await passi(2)
	var c := _pallina(Vector2(200, 640), Vector2(0, -900))
	minimo = 9999.0
	for i in 240:
		if is_instance_valid(c):
			minimo = minf(minimo, c.global_position.y)
		await get_tree().physics_frame
	controlla(minimo < 480.0, "porta aperta: la pallina passa")
	# chiusura con la pallina sulla linea: aspetta che si liberi
	await pulisci()
	var d2 := _pallina(Vector2(200, 560), Vector2.ZERO)
	d2.tieni(Vector2(200, 560))
	tavolo.apri_porta("porta", false)
	await passi(30)
	var ancora_aperta: bool = tavolo._porte["porta"].get_child(0).disabled
	d2.rilascia(Vector2(0, 400))
	await passi(120)
	controlla(ancora_aperta and not tavolo._porte["porta"].get_child(0).disabled, "porta: si chiude solo quando la pallina se n'è andata")

func _test_spinner() -> void:
	await pulisci()
	_pallina(Vector2(60, 700), Vector2(0, -1100))
	controlla(await aspetta("spinner:spinner", 1.0), "spinner: la pallina lo fa girare")
	controlla(tavolo.spinner_giri["spinner"] >= 5, "spinner: tiro veloce = molti giri (%d)" % tavolo.spinner_giri["spinner"])
	controlla(tavolo.spinner_vel["spinner"] > 0.0, "spinner: velocità di rotazione per la grafica")

func _test_captive() -> void:
	await pulisci()
	await passi(240)
	var cb: RigidBody2D = tavolo.captive["bilancia"]
	controlla(cb.global_position.distance_to(Vector2(487, 440)) < 15.0, "captive: a riposo sta a casa, sul fermo")
	_pallina(Vector2(487, 640), Vector2(0, -1500))
	controlla(await aspetta("captive:bilancia", 1.5), "captive: la pallina di gioco la colpisce e lei tocca il bersaglio")
	await passi(720)
	controlla(cb.global_position.distance_to(Vector2(487, 440)) < 15.0, "captive: torna a casa da sola e non esce dal canale")

func _test_mobile() -> void:
	await pulisci()
	var p0: Vector2 = tavolo.mobili["barca"].position
	# (28/11) lo spostamento più grande nel tempo: la barca va avanti e indietro, alla fine può essere tornata al via
	var mossa := 0.0
	for i in 120:
		await get_tree().physics_frame
		mossa = maxf(mossa, tavolo.mobili["barca"].position.distance_to(p0))
	controlla(mossa > 20.0, "bersaglio mobile: si muove")
	# tiro sotto la posizione attuale: lo colpisce
	var colpito := false
	for k in 4:
		await pulisci()
		var x: float = tavolo.mobili["barca"].position.x
		_pallina(Vector2(x, 520), Vector2(0, -1200))
		if await aspetta("bersaglio:barca", 0.4):
			colpito = true
			break
	controlla(colpito, "bersaglio mobile: si colpisce mirando dove si trova")
	# 19/11: colpito sparisce (la pallina ci passa attraverso) e torna dopo "sparisce" secondi
	await passi(2)
	controlla(not tavolo.mobile_visibile("barca") and tavolo.mobili["barca"].collision_layer == 0, "bersaglio mobile: colpito sparisce")
	await pulisci()
	await passi(int(1.3 * 240))
	controlla(tavolo.mobile_visibile("barca") and tavolo.mobili["barca"].collision_layer != 0, "bersaglio mobile: torna dopo qualche secondo")

func _test_prigione() -> void:
	await pulisci()
	var a := _pallina(Vector2(550, 790), Vector2(0, -420))
	controlla(await aspetta("prigione:prigione", 1.0), "prigione: la prima pallina entra")
	await passi(6)
	controlla(a.tenuta and a.global_position.distance_to(Vector2(550, 640)) < 2.0, "prigione: la pallina resta visibile nel primo posto")
	eventi.clear()
	var b := _pallina(Vector2(550, 790), Vector2(0, -420))
	controlla(await aspetta("prigione:prigione", 1.0), "prigione: la seconda pallina entra")
	await passi(6)
	controlla(b.global_position.distance_to(Vector2(550, 610)) < 2.0, "prigione: seconda pallina nel secondo posto")
	tavolo.libera_prigione("prigione", 0.3)
	await passi(360)
	controlla((not is_instance_valid(a) or not a.tenuta) and (not is_instance_valid(b) or not b.tenuta) and tavolo.prigionieri["prigione"].is_empty(), "prigione: libera tutte le palline (multiball)")

func _test_sicurezza_livello() -> void:
	await pulisci()
	var prima := tavolo.incastri
	var b := _pallina(Vector2(200, 275), Vector2.ZERO, 1)
	await passi(10)
	controlla(b.livello == 1 and Geometry2D.is_point_in_polygon(b.global_position, PackedVector2Array(ZONA)) and tavolo.incastri > prima,
		"sicurezza: pallina del Palco uscita dal bordo viene rimessa sul Palco")

## v0.35: fisica propria del tavolo (misurata in VPX): senza «fisica» tutto come prima; la paletta con la curva
## misurata la segue (20 campioni da 1 ms = 20 ms di salita); angoli di VPX convertiti nella nostra rotazione.
func _test_fisica_tavolo() -> void:
	await pulisci()
	controlla(is_equal_approx(tavolo.gravita(), Parametri.f("gravita", 950.0)), "fisica del tavolo: senza valori propri la gravità è quella di sempre")
	controlla(absf(MisuraFisicaVPX.rot_da_vpx(120.0, 1.0) - deg_to_rad(30.0)) < 0.001 and absf(MisuraFisicaVPX.rot_da_vpx(240.0, -1.0) - deg_to_rad(-30.0)) < 0.001,
		"fisica del tavolo: angoli delle palette di VPX nella nostra rotazione (sinistra e destra)")
	var p: Node2D = tavolo.palette["mini"]
	var info: Dictionary = p.get_meta("info")
	var su: Array = []
	for i in 21:
		su.append(i / 20.0)
	info["curva_su"] = su
	info["curva_giu"] = su.duplicate()
	info["curva_giu"].reverse()
	tavolo.palette_forzate["mini"] = true
	await passi(3)
	var f3 := float(p.get_meta("frazione", 0.0))
	await passi(3)
	var f6 := float(p.get_meta("frazione", 0.0))
	controlla(f3 > 0.4 and f3 < 0.8 and f6 >= 0.99, "fisica del tavolo: la paletta segue la curva misurata (%.2f dopo 12 ms, %.2f dopo 25 ms)" % [f3, f6])
	controlla(absf(p.rotation - tavolo.rot_paletta(info, 1.0)) < 0.001, "fisica del tavolo: in cima la paletta è all'angolo alzato")
	tavolo.palette_forzate["mini"] = false
	await passi(6)
	controlla(float(p.get_meta("frazione", 1.0)) <= 0.01, "fisica del tavolo: lasciata torna giù con la curva di ritorno")
	info.erase("curva_su")
	info.erase("curva_giu")
	tavolo.palette_forzate.erase("mini")

## v0.35: magnete «attira» (come i magneti dei tavoli VPX): spento non fa niente, acceso dal sensore tira la pallina verso
## il centro, si spegne da solo dopo «acceso_per».
func _test_magnete_attira() -> void:
	var d := descrizione()
	d["campi"] = [{"id": "mag", "tipo": "attira", "pos": Vector2(450, 700), "raggio": 40.0, "forza_vpx": 5.0, "acceso": false,
		"accendi_con": ["s_mag"], "acceso_per": 0.5}]
	var t := TavoloFisico.new(d)
	add_child(t)
	await passi(2)
	var b0 := t.genera_pallina(Vector2(470, 700), Vector2.ZERO)
	await passi(24)
	var spento := absf(b0.global_position.x - 470.0) < 1.0
	b0.queue_free()
	t.palline.erase(b0)
	t._segnala("sensore", "s_mag", Vector2(450, 700))
	var acceso := bool(t.campi_accesi["mag"])
	var b := t.genera_pallina(Vector2(470, 700), Vector2.ZERO)
	await passi(24)
	var tirata := b.global_position.x < 466.0
	await passi(int(0.5 * Engine.physics_ticks_per_second))
	controlla(spento and acceso and tirata and not bool(t.campi_accesi["mag"]),
		"magnete «attira»: spento fermo, acceso dal sensore tira verso il centro, si spegne da solo (x=%.1f)" % b.global_position.x)
	t.queue_free()
	await passi(2)

# ================================================================================================================================
# R11B (09/12/2026, S1 27/12/2026): CAMPI (magnete «attira») E PIATTO ROTANTE («gira»). Col MOTORE DELL'EDITOR la fisica
# dei campi è quella di motore/tavolo_fisico.gd (_campi_passo + _campo_…): magnete spento = la pallina resta entro 1 mm;
# acceso = si avvicina al centro di almeno 10 mm; piatto = la pallina dentro il raggio si sposta di almeno 3 mm in 0,4 s,
# fuori dal raggio < 1 mm. Col MOTORE VPX i campi dell'editor non girano mai: restano fermi e lo si dice con un avviso.
# Osservabile scelto: la x della pallina (la gravità tira in +y, quindi la x mostra SOLO la spinta del campo).
const CAMPO_SCATTO := 0.5        # secondi di gioco per finestra: si contano sul tempo del tavolo, non sui fotogrammi
                                 # (il motore dell'editor gira a 240 passi/s, il motore VPX a 60: stesso tempo, stesso esito)

func _test_campi_editor() -> void:
	await pulisci()
	var d := descrizione()
	# gravità bassa: la prova guarda la spinta dei campi, non la caduta (con la gravità del tavolo la pallina esce dal
	# raggio del magnete in 0,2 s e il campo non fa in tempo a lavorare)
	d["fisica"] = {"gravita": 120.0}
	d["campi"] = [
		{"id": "mag", "tipo": "attira", "pos": Vector2(450, 700), "raggio": 40.0, "forza_vpx": 5.0,
			"accendi_con": ["s_mag"], "acceso_per": 1.5, "acceso": false},
		{"id": "giro", "tipo": "gira", "pos": Vector2(200, 800), "raggio": 51.0, "velocita": 10.0,
			"accel": 10.0, "accel_giu": 10.0, "senso": 1.0, "acceso": true},
	]
	var t := TavoloFisico.new(d)
	add_child(t)
	await passi(2)
	await _prova_campi(t, "motore dell'editor")
	t.queue_free()
	await passi(2)

## R11B: le due prove dei campi su un tavolo qualunque (funziona con i due motori: usa solo le funzioni del gioco).
func _prova_campi(t: TavoloFisico, motore: String) -> void:
	var c := Vector2(450, 700)
	# 1) MAGNETE SPENTO: la pallina a 30 mm dal centro non si muove verso il centro
	var b := t.genera_pallina(c + Vector2(30, 0), Vector2.ZERO)
	var x_spento := 999.0
	var t0 := t.t_gioco
	while t.t_gioco - t0 < CAMPO_SCATTO:
		await get_tree().physics_frame
		if is_instance_valid(b):
			x_spento = minf(x_spento, b.global_position.x)
	# 2) MAGNETE ACCESO dal sensore (1,5 s): la pallina si avvicina al centro
	t._segnala("sensore", "s_mag", c)
	var acceso := bool(t.campi_accesi.get("mag", false))
	var x_acceso := 999.0
	t0 = t.t_gioco
	while t.t_gioco - t0 < CAMPO_SCATTO:
		await get_tree().physics_frame
		if is_instance_valid(b):
			x_acceso = minf(x_acceso, b.global_position.x)
	var ancora_acceso := bool(t.campi_accesi.get("mag", false))
	controlla(acceso and ancora_acceso and x_spento > c.x + 29.0 and x_acceso < c.x + 20.0,
		"[%s] magnete «attira»: spento la pallina non si muove (x minima %.1f), acceso dal sensore la tira verso il centro (x minima %.1f, centro %.1f)" % [
			motore, x_spento, x_acceso, c.x])
	# 3) si spegne da solo dopo «acceso_per» (1,5 s)
	await _attendi_gioco(t, 1.1)
	controlla(not bool(t.campi_accesi.get("mag", true)),
		"[%s] magnete «attira»: si spegne da solo dopo 1,5 s (sensore acceso, poi spento senza aiuti)" % motore)
	# 4) PIATTO ROTANTE: la pallina sotto il centro (0, 30 mm) è trascinata di lato; quella fuori dal raggio no
	var g := Vector2(200, 800)
	var dentro := t.genera_pallina(g + Vector2(0, 30), Vector2.ZERO)
	var fuori := t.genera_pallina(g + Vector2(0, 70), Vector2.ZERO)
	var xd0 := dentro.global_position.x
	var xf0 := fuori.global_position.x
	var xd := xd0
	var xf := xf0
	t0 = t.t_gioco
	while t.t_gioco - t0 < CAMPO_SCATTO:
		await get_tree().physics_frame
		if is_instance_valid(dentro):
			xd = dentro.global_position.x
		if is_instance_valid(fuori):
			xf = fuori.global_position.x
	var spostato := xd0 - xd
	var fermo := absf(xf0 - xf)
	controlla(spostato > 3.0 and fermo < 1.0,
		"[%s] piatto rotante: dentro il raggio la pallina è trascinata (%.1f mm in %.2f s), fuori dal raggio ferma (%.1f mm)" % [
			motore, spostato, CAMPO_SCATTO, fermo])

## R11B (S1 27/12/2026): gli stessi campi col MOTORE VPX, riconosciuti come li lascia l'importazione di un tavolo (campo
## «attira» acceso dal sensore che sta sopra al magnete, piatto rotante sempre acceso): col motore VPX i campi
## dell'editor non girano mai, restano fermi.
func _desc_campi_vpx() -> Dictionary:
	var mm := 0.53975
	var d := _desc_minima_vpx()
	d["dimensioni"] = Vector2(600, 1400)
	# sensore del magnete = trigger rotondo del motore VPX (raggio 40 unità = 21,6 mm) accanto al centro del magnete
	var sopra := Vector2(450, 700) / mm
	var piatto := Vector2(200, 800) / mm
	d["sensori"] = [{"id": "s_mag", "vpx": "S_mag", "pos": Vector2(450, 700), "dim": Vector2(40, 40)}]
	d["campi"] = [
		{"id": "mag", "vpx": "S_mag", "tipo": "attira", "pos": Vector2(450, 700), "raggio": 40.0, "forza_vpx": 5.0,
			"accendi_con": ["s_mag"], "acceso_per": 1.5, "acceso": false},
		{"id": "giro", "vpx": "Gira", "tipo": "gira", "pos": Vector2(200, 800), "raggio": 40.0, "velocita": 10.0,
			"accel": 10.0, "accel_giu": 10.0, "senso": 1.0, "acceso": true},
	]
	var urti: Array = [{"tipo": "linea", "parte": "Muro", "p": [0, 600, 1000, 600], "box": [0, 600, 0, 1000, 600, 50], "elasticita": 0.6},
		{"tipo": "sensore", "parte": "S_mag", "p": [sopra.x, sopra.y, 40], "box": [sopra.x - 40, sopra.y - 40, 0, sopra.x + 40, sopra.y + 40, 50]}]
	# gravità bassa (0,03 invece di 0,3): la prova guarda la spinta dei campi, non la caduta (altrimenti la pallina esce
	# dal raggio del magnete in 0,2 s e del piatto in 0,5 s)
	var js := {"fisica": {"gravita": [0.0, 0.03, -1.78]}, "tavolo": {"bordi": [0, 0, 1000, 2000]}, "urti_tutti": urti, "elementi": []}
	d["vpx_motore"] = CaricaVPX.impacchetta(js)
	return d

func _test_campi_vpx() -> void:
	var motori := [true]
	if ClassDB.class_exists("MotoreVPX"):
		motori = [true, false]          # prima la riserva GDScript, poi il mondo C++ (se la libreria c'è)
	for solo_gd in motori:
		FisicaVPX.solo_gdscript = solo_gd
		var tv := TavoloVPX.new(_desc_campi_vpx())
		add_child(tv)
		await passi(3)
		if tv.fisica == null:
			controlla(false, "R11B campi col motore VPX: motore non caricato (%s)" % tv.errore)
			tv.queue_free()
			await passi(2)
			continue
		var nome := "VPX, riserva GDScript" if solo_gd else "VPX in C++"
		controlla(tv.campi_fermi.has("mag") and tv.campi_fermi.has("giro"),
			"[%s] campi senza script: «mag» e «giro» sono in campi_fermi (%s)" % [nome, str(tv.campi_fermi.keys())])
		# 1) MAGNETE: la pallina ferma a 30 mm dal centro; il sensore prova ad accenderlo, resta spento e non la tira
		var c := Vector2(450, 700)
		var b := tv.genera_pallina(c + Vector2(30, 0), Vector2.ZERO)
		await passi(2)
		var x0 := b.global_position.x
		tv._segnala("sensore", "s_mag", c)
		await _attendi_gioco(tv, CAMPO_SCATTO)
		var acceso := bool(tv.campi_accesi.get("mag", false))
		var mossa := absf(b.global_position.x - x0) if is_instance_valid(b) else 999.0
		controlla(not acceso and mossa < 1.0,
			"[%s] magnete senza script: acceso dal sensore resta spento e la pallina ferma (x mossa %.1f mm, acceso %s)" % [
				nome, mossa, str(acceso)])
		# 2) PIATTO: la pallina sotto il centro (0, 30 mm) non si muove
		var g := Vector2(200, 800)
		var bp := tv.genera_pallina(g + Vector2(0, 30), Vector2.ZERO)
		await passi(2)
		var xp0 := bp.global_position.x
		await _attendi_gioco(tv, CAMPO_SCATTO)
		var spostata := absf(bp.global_position.x - xp0) if is_instance_valid(bp) else 999.0
		controlla(spostata < 1.0,
			"[%s] piatto senza script: la pallina dentro il raggio resta ferma (x mossa %.1f mm)" % [nome, spostata])
		tv.queue_free()
		await passi(2)
	FisicaVPX.solo_gdscript = false

## 0.36-dev (29/11): motore VPX, buca e bersaglio che cade, su un tavolo minimo costruito qui (niente tavoli di terzi)
# E12c: le animazioni dei pezzi in VUPIICS sono per FOTOGRAMMA (Player::PrepareFrame, 60,02 fps): i bersagli scendono
# a fotogrammi, non a ogni ms. Avanzamento come il gioco/banco (i mondi nuovi partono da zero).
static var _foto_stato := {}
static func _avanza_foto(f: FisicaVPX, ms: int) -> void:
	var st: Array = _foto_stato.get(f, [0.0, 0])
	var prossimo: float = float(st[0])
	var anima_ms: int = int(st[1])
	for i in ms:
		f.avanza_ms(1)
		if float(f.tempo_ms) >= prossimo:
			while prossimo <= float(f.tempo_ms):
				prossimo += 1000.0 / 60.02
			var dt := int(f.tempo_ms) - anima_ms
			anima_ms = int(f.tempo_ms)
			if dt > 0 and f.mondo != null:
				f.mondo.anima_fotogramma(float(dt))
	_foto_stato[f] = [prossimo, anima_ms]

static func _vpx_minimo(urti: Array, elementi: Array) -> FisicaVPX:
	var js := {"fisica": {"gravita": [0.0, 0.3, -1.78]}, "tavolo": {"bordi": [0, 0, 1000, 2000]}, "urti_tutti": urti, "elementi": elementi}
	return CaricaVPX.da_info(js)["fisica"]

## 29/11 (piano «MONDO C++»): lo stesso tavolo minimo nel motore C++ completo (MotoreVPX, classi originali di VPX) e
## nel motore GDScript: la pallina deve fare lo stesso percorso, con gli stessi eventi
static func _tavolo_mondo(con_paletta: bool) -> Dictionary:
	var urti := [
		{"tipo": "linea", "parte": "Muro", "p": [300, 600, 300, 1500], "box": [300, 600, 0, 300, 1500, 50], "elasticita": 0.6},
		{"tipo": "linea", "parte": "Muro", "p": [300, 1500, 300, 600], "box": [300, 600, 0, 300, 1500, 50], "elasticita": 0.6},
		{"tipo": "linea", "parte": "Muro", "p": [700, 1500, 700, 600], "box": [700, 600, 0, 700, 1500, 50], "elasticita": 0.6},
		{"tipo": "linea", "parte": "Muro", "p": [700, 600, 700, 1500], "box": [700, 600, 0, 700, 1500, 50], "elasticita": 0.6},
		{"tipo": "fionda", "parte": "Sling", "p": [420, 1250, 330, 1100], "box": [330, 1100, 0, 420, 1250, 50], "elasticita": 0.5},
		{"tipo": "cerchio", "parte": "B1", "p": [520, 900, 30], "box": [490, 870, 0, 550, 930, 50], "elasticita": 0.4},
		{"tipo": "fionda", "parte": "Sling", "p": [330, 1100, 420, 1250], "box": [330, 1100, 0, 420, 1250, 50], "elasticita": 0.5},
		{"tipo": "sensore", "parte": "S1", "p": [350, 1040, 40], "box": [310, 1000, 0, 390, 1080, 50]},
	]
	var fis := {"gravita": [0.0, 0.3, -1.78], "bumper": [{"parte": "B1", "forza": 8.0, "soglia": 1.0}],
		"fionde": [{"parte": "Sling", "forza": 6.0, "soglia": 2.0}]}
	if con_paletta:
		urti.append({"tipo": "paletta", "parte": "LF", "box": [380, 1350, 0, 560, 1450, 50]})
		fis["palette"] = [{"parte": "LF", "centro": [400, 1400], "raggio_base": 21.5, "raggio_punta": 13.0, "lunghezza": 130.0,
			"angolo_inizio": 121.0, "angolo_fine": 70.0}]
	return {"fisica": fis, "tavolo": {"bordi": [0, 0, 1000, 2000]}, "urti_tutti": urti, "elementi": []}

func _test_vpx_mondo() -> void:
	if not ClassDB.class_exists("MotoreVPX"):
		print("  (motore C++ assente: prova del mondo C++ saltata)")
		return
	for con_paletta in [false, true]:
		var js := _tavolo_mondo(con_paletta)
		var fc: FisicaVPX = CaricaVPX.da_info(js)["fisica"]
		FisicaVPX.solo_gdscript = true
		var fg: FisicaVPX = CaricaVPX.da_info(_tavolo_mondo(con_paletta))["fisica"]
		FisicaVPX.solo_gdscript = false
		controlla(fc.mondo != null and fg.mondo == null, "mondo C++: tavolo minimo tutto in C++ (%s), riserva GDScript a parte" % fc.perche_gdscript)
		var bc := fc.nuova_pallina(Vector3(450, 700, 25), Vector3(1.5, 2.0, 0))
		var bg := fg.nuova_pallina(Vector3(450, 700, 25), Vector3(1.5, 2.0, 0))
		var scarto := 0.0
		for t in 300:
			if t == 150:
				fc.nuova_pallina(Vector3(360, 950, 25), Vector3(-0.5, 4.0, 0))
				fg.nuova_pallina(Vector3(360, 950, 25), Vector3(-0.5, 4.0, 0))
			if t > 150:
				scarto = maxf(scarto, fc.palline[1].pos.distance_to(fg.palline[1].pos))
			if con_paletta and t == 60:
				fc.palette[0].premi(true)
				fg.palette[0].premi(true)
			fc.avanza_ms(10)
			fg.avanza_ms(10)
			scarto = maxf(scarto, bc.pos.distance_to(bg.pos))
		var ev_c := fc.eventi.map(func(e): return e[0] + ":" + e[1])
		var ev_g := fg.eventi.map(func(e): return e[0] + ":" + e[1])
		print("  mondo C++ %s: scarto massimo %.4f VPU in 3 s, fine C++ %s GDScript %s, eventi C++ %s | GDScript %s" % ["con paletta" if con_paletta else "senza paletta", scarto, bc.pos, bg.pos, ev_c, ev_g])
		controlla(scarto < 1.0 and ev_c == ev_g and ev_c.has("entra:S1") and ev_c.has("fionda:Sling"), "mondo C++ (%s): stesso percorso del GDScript (scarto %.3f VPU) e stessi eventi" % ["paletta" if con_paletta else "muri, bumper, fionda, sensore", scarto])
		if con_paletta:
			controlla(absf(fc.palette[0].angle_cur - fg.palette[0].angle_cur) < 0.001, "mondo C++: paletta originale di VPX allo stesso angolo del GDScript")

## 29/11: spinner, cancelletto e molla ORIGINALI di VPX nel motore C++ contro la versione GDScript (lancio con
## Plunger.PullBack / Plunger.Fire, la pallina sale, passa il cancelletto e fa girare lo spinner)
static func _tavolo_mobili() -> Dictionary:
	var urti := [
		{"tipo": "linea", "parte": "Corsia", "p": [820, 1900, 820, 300], "box": [820, 300, 0, 820, 1900, 50]},
		{"tipo": "linea", "parte": "Corsia", "p": [880, 300, 880, 1900], "box": [880, 300, 0, 880, 1900, 50]},
		{"tipo": "molla", "parte": "Molla", "box": [825, 1720, 0, 875, 1820, 50], "attrito": 0.8},
		{"tipo": "cancello", "parte": "Porta", "box": [800, 1180, 0, 900, 1220, 50]},
		{"tipo": "spinner", "parte": "Gira", "box": [810, 780, 0, 890, 820, 60]},
	]
	var el := [
		{"tipo": "molla", "nome": "Molla", "proprieta": {"X": 850.0, "Y": 1800.0, "Width": 25.0, "Stroke": 80.0, "ParkPosition": 0.1667, "FireSpeed": 300.0, "PullSpeed": 0.5}},
		{"tipo": "cancello", "nome": "Porta", "proprieta": {"X": 850.0, "Y": 1200.0, "Length": 60.0, "Height": 50.0, "Rotation": 0.0, "CloseAngle": 0.0, "OpenAngle": 90.0, "TwoWay": true}},
		{"tipo": "spinner", "nome": "Gira", "proprieta": {"X": 850.0, "Y": 800.0, "Length": 60.0, "Height": 60.0, "Rotation": 0.0, "Damping": 0.9879, "Elasticity": 0.3}},
	]
	return {"fisica": {"gravita": [0.0, 0.3, -1.78]}, "tavolo": {"bordi": [0, 0, 1000, 2000]}, "urti_tutti": urti, "elementi": el}

func _test_vpx_mondo_mobili() -> void:
	if not ClassDB.class_exists("MotoreVPX"):
		return
	var fc: FisicaVPX = CaricaVPX.da_info(_tavolo_mobili())["fisica"]
	FisicaVPX.solo_gdscript = true
	var fg: FisicaVPX = CaricaVPX.da_info(_tavolo_mobili())["fisica"]
	FisicaVPX.solo_gdscript = false
	controlla(fc.mondo != null and fc._mobili_mondo.size() == 3, "mondo C++: spinner, cancelletto e molla originali nel motore C++ (%s)" % fc.perche_gdscript)
	var bc := fc.nuova_pallina(Vector3(850, 1707, 25))
	var bg := fg.nuova_pallina(Vector3(850, 1707, 25))
	var y_c := 2000.0
	var y_g := 2000.0
	for t in 300:
		if t == 5:
			fc.molle[0].pull_back()
			fg.molle[0].pull_back()
		if t == 100:
			fc.molle[0].fire_script()
			fg.molle[0].fire_script()
		fc.avanza_ms(4)
		fg.avanza_ms(4)
		y_c = minf(y_c, bc.pos.y)
		y_g = minf(y_g, bg.pos.y)
	var giri_c := fc.eventi.filter(func(e): return e[0] == "giro").size()
	var giri_g := fg.eventi.filter(func(e): return e[0] == "giro").size()
	var porta_c := fc.eventi.any(func(e): return e[1] == "Porta")
	var porta_g := fg.eventi.any(func(e): return e[1] == "Porta")
	print("  mondo C++ mobili: pallina fino a y %.0f (GDScript %.0f), giri spinner %d (%d), cancelletto %s (%s), molla a riposo %.2f (%.2f)" % [y_c, y_g, giri_c, giri_g, porta_c, porta_g, fc.molle[0].pos, fg.molle[0].pos])
	# la pallina appoggiata sulla molla che si tira è un contatto rigido: piccole differenze di arrotondamento crescono,
	# il confronto preciso è sul banco contro VPX (tools/banco_vpx.tscn)
	controlla(y_c < 750.0 and y_g < 750.0 and absf(y_c - y_g) < 80.0 and giri_c > 0 and absf(giri_c - giri_g) <= 1 and porta_c == porta_g and absf(fc.molle[0].pos - fg.molle[0].pos) < 0.5,
		"mondo C++: lancio della molla, cancelletto e spinner originali come il GDScript (in cima a y %.0f / %.0f)" % [y_c, y_g])

func _test_vpx_buca() -> void:
	var f := _vpx_minimo([{"tipo": "sensore", "ruolo": "kicker", "parte": "K", "p": [500, 1000, 15], "box": [485, 985, 0, 515, 1015, 40]}],
		[{"tipo": "kicker", "nome": "K", "proprieta": {"Legacy": true, "FallThrough": false, "HitAccuracy": 0.7}}])
	var k = f.buca("K")
	var b := f.nuova_pallina(Vector3(500, 900, 25), Vector3(0, 3, 0))
	f.avanza_ms(800)
	var presa: bool = k != null and k.palla_presa == b and b.locked_in_kicker and b.pos.distance_to(Vector3(500, 1000, 25)) < 0.5
	controlla(presa and f.eventi.any(func(e): return e[0] == "entra" and e[1] == "K"), "motore VPX: la buca prende la pallina e la tiene al centro (evento entra)")
	k.kick(0.0, 10.0)
	f.avanza_ms(100)
	controlla(not b.locked_in_kicker and b.pos.y < 980.0 and k.palla_presa == null, "motore VPX: il calcio dello script fa uscire la pallina verso l'alto")
	var n = k.crea_pallina(25.0, 1.0)
	controlla(n != null and k.palla_presa == n and n.locked_in_kicker, "motore VPX: pallina nuova creata nella buca, già presa (CreateBall)")
	controlla(k.distruggi_pallina() == 1 and not f.palline.has(n), "motore VPX: DestroyBall toglie la pallina dalla buca")

func _test_vpx_bersaglio() -> void:
	var tri := {"tipo": "triangolo", "ruolo": "bersaglio", "parte": "T", "soglia": 0.0, "eventi": true,
		"p": [450, 800, 0, 550, 800, 0, 500, 800, 60], "normale": [0, 1, 0], "box": [450, 800, 0, 550, 800, 60]}
	var f := _vpx_minimo([tri], [{"tipo": "bersaglio", "nome": "T", "proprieta": {"Name": "T", "DrawStyle": 2, "Visible": true, "DropSpeed": 0.5, "RaiseDelay": 100}}])
	var t = f.bersaglio("T")
	var b := f.nuova_pallina(Vector3(500, 900, 25), Vector3(0, -15, 0))
	_avanza_foto(f, 60)
	var colpito: bool = f.eventi.any(func(e): return e[0] == "colpito" and e[1] == "T")
	controlla(colpito and b.vel.y > 0.0, "motore VPX: il bersaglio in piedi ferma la pallina e manda «colpito»")
	_avanza_foto(f, 150)
	controlla(t != null and t.is_dropped and f.eventi.any(func(e): return e[0] == "abbattuto" and e[1] == "T"), "motore VPX: il bersaglio colpito scende (52 unità a DropSpeed) e manda «abbattuto»")
	f.palline.clear()
	var b2 := f.nuova_pallina(Vector3(500, 900, 25), Vector3(0, -15, 0))
	_avanza_foto(f, 150)
	controlla(b2.pos.y < 760.0, "motore VPX: la pallina passa sopra il bersaglio abbattuto")
	f.palline.clear()          # come in VPX: rialzato subito «in piedi», una pallina lì sopra lo colpirebbe di nuovo
	t.imposta_giu(false)
	_avanza_foto(f, 300)
	controlla(not t.is_dropped and f.eventi.any(func(e): return e[0] == "rialzato"), "motore VPX: lo script rialza il bersaglio dopo l'attesa (RaiseDelay)")

# ================================================================================================================================
# G6 (03/12/2026): cambi di stato dei pezzi riconosciuti nello script (a-1) e regola a tempo nel motore (a-2).
# Gli script usati qui sono SINTETICI (scritti da noi): nessun contenuto di tavoli di terzi.
const SCRIPT_G6 := """
' commento: Pezzo0.Collidable = 0 non deve contare (riga commentata)
Sub Sensore1_Hit()
    Pezzo1.Collidable = 0
End Sub
Sub Sensore2_UnHit()
    Pezzo1.Collidable = 1
End Sub
Sub Sensore3_Hit()
    Pezzo2.IsDropped = 1
    Timer1.TimerInterval = 250
    Timer1.TimerEnabled = 1
End Sub
Sub Timer1_Timer()
    Timer1.TimerEnabled = 0
    Pezzo2.IsDropped = 0
End Sub
Sub Timer2_Timer()
    Pezzo3.Collidable = 1
End Sub
Sub RiseRamp()
    Meccano.RotateToEnd
    Rampa4.Collidable = 1
End Sub
Sub LowerRamp()
    Meccano.RotateToStart
End Sub
Sub RealTime_Timer()
    Rampa5.HeightBottom = Meccano.CurrentAngle
End Sub
"""

## Il pack sintetico: script.vbs + parts/Timer1.json (timer 500 ms nel pack) + parts/Timer2.json (senza intervallo).
func _pack_g6() -> String:
	var dir := OS.get_temp_dir().path_join("g6_stati_pezzi_pack")
	DirAccess.make_dir_recursive_absolute(dir.path_join("parts"))
	var f := FileAccess.open(dir.path_join("script.vbs"), FileAccess.WRITE)
	f.store_string(SCRIPT_G6)
	f.close()
	f = FileAccess.open(dir.path_join("parts").path_join("Timer1.json"), FileAccess.WRITE)
	f.store_string('{"$type": "timer", "timer_interval": 500, "timer_enabled": false}')
	f.close()
	f = FileAccess.open(dir.path_join("parts").path_join("Timer2.json"), FileAccess.WRITE)
	f.store_string('{"$type": "timer", "timer_enabled": false}')
	f.close()
	return dir

func _test_stati_pezzi() -> void:
	var sv := ScriptVPX.analizza(_pack_g6())
	var s: Array = sv.get("stati_pezzi", [])
	var regole: Array = sv.get("regole_pezzi", [])
	# le 4 forme riconosciute, in ordine di script (la riga commentata NON conta)
	controlla(s.size() == 9, "stati_pezzi: 9 cambi di stato trovati nello script sintetico (la riga commentata non conta)")
	if s.size() != 9:
		for e in s:
			print("   ", e)
		return
	controlla(str(s[0]["vpx_id"]) == "pezzo1" and str(s[0]["cosa"]) == "solido" and bool(s[0]["valore"]) == false
		and str(s[0]["aggancio"]) == "colpo" and str(s[0]["quando"]) == "hit" and str(s[0]["da_pezzo"]) == "sensore1",
		"stati_pezzi: «PEZZO.Collidable = 0» in Sensore1_Hit = colpo, hit, dal pezzo Sensore1")
	controlla(str(s[1]["quando"]) == "unhit" and bool(s[1]["valore"]) and str(s[1]["da_pezzo"]) == "sensore2",
		"stati_pezzi: «= 1» in Sensore2_UnHit = colpo, unhit, dal pezzo Sensore2")
	controlla(str(s[2]["cosa"]) == "abbassato" and bool(s[2]["valore"]) and int(s[2]["per_ms"]) == 250,
		"stati_pezzi: «IsDropped = 1» + «Timer1.TimerInterval = 250» = abbassato per 250 ms (l'intervallo scritto a mano vince quello del pack, 500)")
	controlla(str(s[3]["aggancio"]) == "timer" and bool(s[3]["auto"]) and int(s[3]["compagno"]) == 2,
		"stati_pezzi: il ritorno in Timer1_Timer è «auto» (ritorno automatico della regola a tempo, non una regola sua)")
	controlla(str(s[4]["aggancio"]) == "timer" and int(s[4]["intervallo"]) == 0 and not bool(s[4]["auto"]),
		"stati_pezzi: «Collidable = 1» in Timer2_Timer = timer senza intervallo nel pack, non agganciato")
	controlla(str(s[5]["cosa"]) == "ruota" and str(s[5]["stato"]) == "fine" and bool(s[5]["dato"]) and str(s[5]["aggancio"]) == "routine",
		"stati_pezzi: «RotateToEnd» in RiseRamp = rotazione (solo dato) in una routine")
	controlla(str(s[6]["cosa"]) == "solido" and str(s[6]["aggancio"]) == "routine",
		"stati_pezzi: «Rampa4.Collidable = 1» in RiseRamp = solido in una routine (NON agganciato)")
	controlla(str(s[7]["stato"]) == "inizio", "stati_pezzi: «RotateToStart» = rotazione all'inizio")
	controlla(str(s[8]["cosa"]) == "altezza" and str(s[8]["segue"]) == "Meccano" and bool(s[8]["dato"]),
		"stati_pezzi: «Rampa5.HeightBottom = Meccano.CurrentAngle» = altezza che segue Meccano (solo dato)")
	# aggancio: solo i colpi su collisione; il resto no
	controlla(ScriptVPX.agganciata(0, s) and ScriptVPX.agganciata(1, s) and ScriptVPX.agganciata(2, s) and ScriptVPX.agganciata(3, s),
		"stati_pezzi: agganciati i colpi su collisione (compreso il ritorno automatico del 3)")
	controlla(not ScriptVPX.agganciata(4, s) and not ScriptVPX.agganciata(6, s) and not ScriptVPX.agganciata(8, s),
		"stati_pezzi: NON agganciati timer di una routine, cambi in routine e altezza")
	# le regole di sempre restano identiche (solo i colpi con Collidable, senza durata)
	controlla(regole.size() == 2 and str(regole[0]["pezzo"]) == "Pezzo1" and str(regole[1]["pezzo"]) == "Pezzo1"
		and bool(regole[0]["valore"]) == false and bool(regole[1]["valore"]) == true,
		"stati_pezzi: «regole_pezzi» resta quello di sempre (2 regole di colpo su Collidable, IsDropped escluso)")
	controlla(not str(regole[0]).contains("per_ms"), "stati_pezzi: «regole_pezzi» non cambia forma (niente campi nuovi)")

func _test_regola_a_tempo() -> void:
	var u := {"tipo": "linea", "parte": "Muro", "p": [300, 600, 300, 1500], "box": [300, 600, 0, 300, 1500, 50], "elasticita": 0.6}
	FisicaVPX.solo_gdscript = true                 # motore GDScript: lo stato dei pezzi si legge in _per_parte
	var f := _vpx_minimo([u], [])
	var o: Array = f._per_parte.get("muro", [])
	controlla(f.mondo == null and o.size() == 1 and o[0].enabled, "regola a tempo: il muro è solido all'inizio (motore GDScript)")
	f.imposta_regole_pezzi([{"quando": "hit", "da": "Sensore", "pezzo": "Muro", "cosa": "solido", "valore": false, "per_ms": 40}])
	f.evento("entra", "Sensore", null)
	controlla(not o[0].enabled, "regola a tempo: il colpo del sensore spegne il muro")
	f.avanza_ms(39)
	controlla(not o[0].enabled, "regola a tempo: dopo 39 ms di fisica è ancora spento")
	f.avanza_ms(2)
	controlla(o[0].enabled, "regola a tempo: dopo 41 ms di fisica torna solido (si conta sul tempo della FISICA)")
	# la stessa cosa passando da «stati_pezzi» (a-1): «abbassato» = solido false, ritorno automatico dopo per_ms
	f.imposta_regole_pezzi([])
	f.imposta_stati_pezzi([{"vpx": "Muro", "vpx_id": "muro", "cosa": "abbassato", "valore": true, "aggancio": "colpo",
		"quando": "hit", "da_pezzo": "Sensore2", "per_ms": 10}])
	controlla(f.regole_pezzi.has("hit:sensore2"), "stati_pezzi: la regola a tempo entra nel motore (hit:sensore2)")
	f.evento("entra", "Sensore2", null)
	controlla(not o[0].enabled, "stati_pezzi: «abbassato» spegne il muro")
	f.avanza_ms(11)
	controlla(o[0].enabled, "stati_pezzi: dopo la durata il muro torna solido")
	# una regola senza durata non programma ritorni (comportamento di sempre)
	f.imposta_regole_pezzi([])
	f.imposta_stati_pezzi([{"vpx": "Muro", "vpx_id": "muro", "cosa": "solido", "valore": false, "aggancio": "colpo",
		"quando": "hit", "da_pezzo": "Sensore3", "per_ms": 0}])
	f.evento("entra", "Sensore3", null)
	f.avanza_ms(500)
	controlla(not o[0].enabled, "regola a tempo: senza «per_ms» il muro resta spento (niente ritorno inventato)")
	# un BERSAGLIO che si abbassa da un colpo: si usa la discesa vera del bersaglio (BersagliVPX), non la sola collisione
	var tri := {"tipo": "triangolo", "ruolo": "bersaglio", "parte": "T", "soglia": 0.0, "eventi": true,
		"p": [450, 800, 0, 550, 800, 0, 500, 800, 60], "normale": [0, 1, 0], "box": [450, 800, 0, 550, 800, 60]}
	var ft := _vpx_minimo([tri], [{"tipo": "bersaglio", "nome": "T", "proprieta": {"Name": "T", "DrawStyle": 2, "Visible": true, "DropSpeed": 0.5, "RaiseDelay": 0}}])
	var bt = ft.bersaglio("T")
	ft.imposta_stati_pezzi([{"vpx": "T", "vpx_id": "t", "cosa": "abbassato", "valore": true, "aggancio": "colpo",
		"quando": "hit", "da_pezzo": "Sensore4", "per_ms": 300}])
	var rr: Array = ft.regole_pezzi.get("hit:sensore4", [])
	controlla(rr.size() == 1 and str(rr[0]["cosa"]) == "bersaglio", "stati_pezzi: «IsDropped» di un bersaglio usa la discesa del bersaglio (cosa=bersaglio), non la sola collisione")
	ft.evento("entra", "Sensore4", null)
	controlla(bt != null and bt.is_dropped, "stati_pezzi: il colpo abbassa il bersaglio (come IsDropped = 1 di VPX)")
	ft.avanza_ms(320)
	controlla(bt != null and not bt.is_dropped, "stati_pezzi: passata la durata il bersaglio si rialza da solo")
	FisicaVPX.solo_gdscript = false
	# MONDO C++ (classi originali di VPX): la stessa regola a tempo, provata con una pallina vera. Il muro è una barra
	# orizzontale a y=600; la pallina parte da y=1000 a 4 unità VPX per ms e in 100 ms arriva al muro.
	if ClassDB.class_exists("MotoreVPX"):
		var barra := {"tipo": "linea", "parte": "Muro", "p": [0, 600, 1000, 600], "box": [0, 600, 0, 1000, 600, 50], "elasticita": 0.6}
		var fc := _vpx_minimo([barra], [])
		fc.imposta_regole_pezzi([{"quando": "hit", "da": "Sensore", "pezzo": "Muro", "cosa": "solido", "valore": false, "per_ms": 300}])
		fc.evento("entra", "Sensore", null)
		var b := fc.nuova_pallina(Vector3(500, 1000, 25), Vector3(0, -40, 0))
		fc.avanza_ms(150)
		controlla(fc.mondo != null and b.pos.y < 560.0, "regola a tempo nel mondo C++: con il muro spento la pallina passa (y %.0f)" % b.pos.y)
		fc.avanza_ms(200)                     # 350 ms: la regola è scaduta, il muro è tornato solido
		var b2 := fc.nuova_pallina(Vector3(500, 1000, 25), Vector3(0, -40, 0))
		fc.avanza_ms(150)
		controlla(b2.pos.y > 600.0 and b2.vel.y > 0.0, "regola a tempo nel mondo C++: fatto il tempo, il muro ferma di nuovo la pallina (y %.0f)" % b2.pos.y)
	else:
		print("  (motore C++ assente: prova della regola a tempo nel mondo C++ saltata)")

func _test_tavolo_vecchio() -> void:
	# un tavolo salvato PRIMA di G6: «vpx_script» senza «stati_pezzi» → si carica e si comporta come prima
	var u := {"tipo": "linea", "parte": "Muro", "p": [300, 600, 300, 1500], "box": [300, 600, 0, 300, 1500, 50], "elasticita": 0.6}
	FisicaVPX.solo_gdscript = true
	var f := _vpx_minimo([u], [])
	var o: Array = f._per_parte.get("muro", [])
	var sv := {"limiti_velocita": [], "regole_pezzi": [{"quando": "hit", "da": "Sensore", "pezzo": "Muro", "cosa": "solido", "valore": false}], "calci": {}}
	f.imposta_regole_pezzi(sv["regole_pezzi"])
	f.imposta_stati_pezzi(sv.get("stati_pezzi", []))
	f.evento("entra", "Sensore", null)
	f.avanza_ms(500)
	controlla(not o[0].enabled, "tavolo vecchio: la regola d'evento di sempre funziona e non ha ritorni (nessun «per_ms»)")
	FisicaVPX.solo_gdscript = false
	var a := ScriptVPX.analizza("")          # tavolo vecchio senza cartella del pack (script non trovato)
	controlla(a.has("regole_pezzi") and a.has("stati_pezzi") and (a["stati_pezzi"] as Array).is_empty()
		and a.has("limiti_velocita") and a.has("calci"), "tavolo vecchio: senza pack l'analisi dà le solite chiavi e nessuno stato")

# ================================================================================================================================
# G6-C2 (03/12/2026): `imposta_solido` — la collisione comandata dal gioco (a-3), provata nei due motori.
# NOTA: nessun numero è «aggiustato» per far passare la prova; le soglie sono dichiarate nel commento di ogni controllo.
func _desc_minima_vpx() -> Dictionary:
	# tavolo minimo per il MOTORE VPX: un muro orizzontale a y=600 (una sola forma d'urto, la cottura la «impacchetta»
	# come fa l'importazione) e il pezzo dell'editor che gli corrisponde (campo «vpx»)
	var js := {"fisica": {"gravita": [0.0, 0.3, -1.78]}, "tavolo": {"bordi": [0, 0, 1000, 2000]},
		"urti_tutti": [{"tipo": "linea", "parte": "Muro", "p": [0, 600, 1000, 600], "box": [0, 600, 0, 1000, 600, 50], "elasticita": 0.6}],
		"elementi": []}
	var d := {"nome": "prova", "titolo": "PROVA", "dimensioni": Vector2(600, 1000), "campo": 590.0, "centro_x": 300.0,
		"raggio_pallina": 13.5, "colori": {}, "immagini": {}, "cartella_grafica": "res://addons/themelooh_pinball_studio/grafica/",
		"lancio": {"pos": Vector2(598, 2000), "corsia_x": 597.0}, "cancello": [Vector2(595, 0), Vector2(595, 1)], "bocca_rampa": 40.0,
		"paletta_angoli": Vector2(0.5, -0.5), "palette": [], "fionde": [], "bumper": [], "bersagli": [], "bersagli_mobili": [],
		"buche": [], "passaggi": [], "deviatori": [], "spinner": [], "captive": [], "sensori": [], "elastici": [], "kickback": [],
		"campi": [], "inserti": [], "cancelli": [], "decorazioni": [], "lame": [], "nastri": [], "piani": [], "territori": [],
		"torrette": [], "mobili": [], "livelli": {}, "fisica": {}, "porte": [], "rampe": [],
		"muri": [{"id": "muro_d", "vpx": "Muro", "tipo": "metallo", "livello": 0,
			"punti": PackedVector2Array([Vector2(0, 600), Vector2(1000, 600)])}],
		"motore_fisico": "vpx", "vpx_motore": CaricaVPX.impacchetta(js)}
	return d

# ================================================================================================================================
# G6-E (03/12/2026): IL VERSO DEI SENSORI. In VPX un trigger «colpisce» quando la pallina ENTRA, da qualunque parte: nel
# pack di Ombra `sub openexit_hit()` toglie la collisione al passaggio «Rampopen» mentre la pallina SALE nella corsia di
# lancio. Un sensore importato da un pack non deve quindi avere un verso. Un sensore dei tavoli dell'editor invece ha
# «dir» = «Verso che conta» e deve continuare a contare solo in quel verso. Con il codice di prima (importazione che
# scriveva dir = (0,1) e motore che buttava via l'evento in salita) i primi due controlli FALLIVANO.
func _test_sensori_verso() -> void:
	# 1) importazione: un trigger del pack non porta con sé un verso
	var dir := OS.get_temp_dir().path_join("g6e_pack_sensore")
	DirAccess.make_dir_recursive_absolute(dir.path_join("parts"))
	var scr := func(n: String, t: String) -> void:
		var f := FileAccess.open(dir.path_join(n), FileAccess.WRITE)
		f.store_string(t)
		f.close()
	scr.call("table.json", JSON.stringify({"$type": "table", "left": 0, "top": 0, "right": 952, "bottom": 2115}))
	scr.call("manifest.json", JSON.stringify({"name": "prova"}))
	scr.call("parts/Uscita.json", JSON.stringify({"$type": "trigger", "visible": true, "enabled": true, "dragpoints": [
		{"center": {"x": 100, "y": 400}}, {"center": {"x": 140, "y": 400}},
		{"center": {"x": 140, "y": 700}}, {"center": {"x": 100, "y": 700}}]}))
	var t := {"muri": [], "rampe": [], "palette": [], "lancio": {"pos": Vector2(0, 0)}, "dimensioni": Vector2(514, 1142)}
	ImportaVPX.converti(ImportaVPX.leggi(dir), t)
	var sens: Array = t.get("sensori", [])
	var verso = Vector2(sens[0].get("dir", Vector2.ZERO)) if not sens.is_empty() else Vector2(9, 9)
	controlla(sens.size() == 1 and verso == Vector2.ZERO,
		"sensore importato da VPX: nessun verso (conta da tutte e due le parti, come il trigger di VPX) — verso %s" % str(verso))
	# 2) e 3) il motore: senza verso conta in salita e in discesa; col verso conta solo nel suo verso
	var senza := await _passaggi_sensore(null)
	controlla(int(senza["su"]) >= 1 and int(senza["giu"]) >= 1,
		"sensore senza verso: conta la pallina che passa in SALITA (%d) e in DISCESA (%d)" % [senza["su"], senza["giu"]])
	var con := await _passaggi_sensore(Vector2(0, 1))
	controlla(int(con["su"]) == 0 and int(con["giu"]) >= 1,
		"sensore con verso (0,1) come i tavoli dell'editor: in salita NON conta (%d), in discesa conta (%d)" % [con["su"], con["giu"]])

## Il sensore di prova sta a y=2620: lontano dal tavolo di prova vero (che è ancora nell'albero) — due tavoli nello
## stesso mondo fisico si toccherebbero, e la pallina di questa prova finirebbe dentro le rampe dell'altro.
const SENS_Y := 2620.0

## Manda una pallina in salita e una in discesa attraverso il sensore di prova e conta gli eventi «sensore» per verso.
func _passaggi_sensore(dir) -> Dictionary:
	var d := _desc_minima_vpx()
	d["muri"] = []
	d["sensori"] = []
	d["dimensioni"] = Vector2(600, 3000)      # spazio sotto, per stare lontano dal tavolo di prova vero
	var sn := {"id": "s_prova", "pos": Vector2(300, SENS_Y), "dim": Vector2(120, 20)}
	if dir != null:
		sn["dir"] = dir
	d["sensori"] = [sn]
	var t := TavoloFisico.new(d)
	add_child(t)
	var conta := {"su": 0, "giu": 0}
	t.evento.connect(func(tipo: String, id: String, _p: Vector2):
		if tipo == "sensore" and id == "s_prova":
			for b in t.palline:
				if is_instance_valid(b) and not b.tenuta and not b.nascosta:
					if b.linear_velocity.y < 0.0:
						conta["su"] += 1
					else:
						conta["giu"] += 1)
	await passi(2)
	# la pallina parte 80 mm sotto il sensore con velocità che basta ad attraversarlo: sul piano la salita frena
	# molto più della gravità secca (pallina che ROTOLA sul piano inclinato), quindi va lanciata decisa
	var b1 = t.genera_pallina(Vector2(300, SENS_Y + 80.0), Vector2(0, -900))
	for i in 30:
		await get_tree().physics_frame
	if is_instance_valid(b1):
		b1.queue_free()
	await passi(2)
	t.genera_pallina(Vector2(300, SENS_Y - 40.0), Vector2(0, 400))         # in discesa, attraverso il sensore
	for i in 30:
		await get_tree().physics_frame
	t.queue_free()
	await passi(2)
	return conta

## Aspetta «secondi» di tempo del gioco (t_gioco del tavolo), qualunque sia la frequenza fisica della macchina.
func _attendi_gioco(tav: TavoloFisico, secondi: float) -> void:
	var t0 := tav.t_gioco
	var i := 0
	while tav.t_gioco - t0 < secondi and i < 4000:
		await get_tree().physics_frame
		i += 1

## Aspetta che la pallina arrivi al muro di prova (y<640) o che rimbalzi (vy>20), al massimo 1200 fotogrammi.
## Aspetta «secondi» di gioco e restituisce la y MINIMA toccata dalla pallina (posizioni: vale per i due motori, la
## velocità di una pallina «congelata» dal motore VPX non è la sua velocità vera).
func _min_y_gioco(tav: TavoloFisico, b, secondi: float) -> float:
	var t0 := tav.t_gioco
	var minimo := 1e9
	var i := 0
	while tav.t_gioco - t0 < secondi and i < 4000:
		await get_tree().physics_frame
		i += 1
		if is_instance_valid(b):
			minimo = minf(minimo, b.global_position.y)
	return minimo

func _test_imposta_solido() -> void:
	# --- 1) MOTORE DELL'EDITOR: il tavolo di prova di questa suite (muri, una porta, tre rampe)
	var t := tavolo
	controlla(t != null and t.solido_acceso("scatola") and t.solido_acceso("porta"),
		"imposta_solido (editor): muro e porta sono accesi all'inizio")
	controlla(t.imposta_solido("scatola", false) and not t.solido_acceso("scatola"),
		"imposta_solido (editor): spegnere il muro riesce e lo stato cambia subito (nessuna pallina vicino)")
	controlla(t.imposta_solido("scatola", true) and t.solido_acceso("scatola"), "imposta_solido (editor): riaccendere riesce")
	controlla(not t.imposta_solido("non_esiste", false), "imposta_solido (editor): id non comandabile → false")
	# la porta: spento = aperta (il disegno mostra il varco, la pallina passa)
	controlla(t.imposta_solido("porta", false) and not t.solido_acceso("porta") and bool(t.porte_aperte.get("porta", false)),
		"imposta_solido (editor): «spento» su una porta la apre (porte_aperte = true)")
	t.imposta_solido("porta", true)
	# --- 2) REGOLA «MAI ADDOSSO A UNA PALLINA»: muro
	t.togli_tutte()
	var b := t.genera_pallina(Vector2(6, 500), Vector2.ZERO)     # 6 mm dalla sponda sinistra (raggio 13,5 → è addosso)
	await passi(1)
	controlla(b != null and not t._pallina_addosso("scatola") == false, "imposta_solido: una pallina a 6 mm dal muro conta come «addosso»")
	t.imposta_solido("scatola", false)
	controlla(t.solidi_in_attesa().has("scatola") and t.solido_acceso("scatola"),
		"imposta_solido: con la pallina addosso la richiesta ASPETTA (il muro resta acceso)")
	b.metti(Vector2(300, 900), Vector2.ZERO)                    # la pallina va via
	await passi(3)
	controlla(not t.solidi_in_attesa().has("scatola") and not t.solido_acceso("scatola"),
		"imposta_solido: appena la pallina si allontana la richiesta si applica da sola")
	t.imposta_solido("scatola", true)
	await passi(3)
	# --- 3) REGOLA «MAI ADDOSSO» per una pallina SUL BINARIO di una rampa
	t.togli_tutte()
	var br := t.genera_pallina(Vector2(300, 760), Vector2.ZERO)
	await passi(1)
	if br != null and t.rampe.has("r1"):
		br.sali_su(t.rampe["r1"], 300.0)
		t.imposta_solido("r1", false)
		controlla(t.solidi_in_attesa().has("r1") and t.solido_acceso("r1"),
			"imposta_solido: una pallina SUL BINARIO blocca il cambio della rampa (aspetta)")
		br.metti(Vector2(60, 950), Vector2.ZERO)
		br.binario = null                 # prova: la pallina è scesa dal binario (metti() non lo azzera)
		await passi(3)
		controlla(not t.solidi_in_attesa().has("r1") and not t.solido_acceso("r1"),
			"imposta_solido: la pallina scende dal binario e la rampa si spegne")
		t.imposta_solido("r1", true)
		await passi(3)
	else:
		controlla(false, "imposta_solido: rampa r1 del tavolo di prova presente")
	t.togli_tutte()
	# --- 4) RITORNO A TEMPO («per_ms») contato sul tempo del gioco
	var t0 := t.t_gioco
	t.imposta_solido("scatola", false, 200)
	controlla(not t.solido_acceso("scatola"), "imposta_solido: spento con durata → subito spento")
	await _attendi_gioco(t, 0.15)
	controlla(not t.solido_acceso("scatola"), "imposta_solido: dopo %.0f ms di gioco è ancora spento (la durata è 200 ms)" % ((t.t_gioco - t0) * 1000.0))
	await _attendi_gioco(t, 0.15)
	controlla(t.solido_acceso("scatola"), "imposta_solido: passati %.0f ms di gioco torna acceso da solo" % ((t.t_gioco - t0) * 1000.0))
	# --- 5) MOTORE VPX (GDScript e mondo C++): il comando arriva alla collisione VERA del motore.
	# La prova «la pallina passa / rimbalza» a livello di gioco è in `tools/prova_collisione.tscn` (fatta su Ombra e su un
	# tavolo di prova, nei due motori): qui si verifica che il comando tocchi i collider del motore, che è la parte nuova.
	for solo_gd in [true, false]:
		if not solo_gd and not ClassDB.class_exists("MotoreVPX"):
			continue
		FisicaVPX.solo_gdscript = bool(solo_gd)
		var tv := TavoloVPX.new(_desc_minima_vpx())
		add_child(tv)
		await passi(2)
		var motore := "GDScript" if bool(solo_gd) else "C++"
		controlla(tv.fisica != null and tv.solido_acceso("muro_d") and str(tv._vpx_di_id.get("muro_d", "")) == "muro",
			"imposta_solido (VPX %s): muro collegato al pezzo VPX «Muro» e acceso all'inizio" % motore)
		if bool(solo_gd):
			var o: Array = tv.fisica._per_parte.get("muro", [])
			controlla(o.size() == 1 and o[0].enabled, "imposta_solido (VPX GDScript): il collider del motore è acceso")
			tv.imposta_solido("muro_d", false)
			controlla(not tv.solido_acceso("muro_d") and not o[0].enabled,
				"imposta_solido (VPX GDScript): spento → il collider del motore è spento")
			tv.imposta_solido("muro_d", true)
			controlla(tv.solido_acceso("muro_d") and o[0].enabled,
				"imposta_solido (VPX GDScript): riacceso → il collider del motore è acceso")
		else:
			controlla(tv.fisica._parti_per_nome.has("muro") and not (tv.fisica._parti_per_nome["muro"] as Array).is_empty(),
				"imposta_solido (VPX C++): la parte esiste nel mondo C++ (il comando ha dove arrivare)")
			tv.imposta_solido("muro_d", false)
			controlla(not tv.solido_acceso("muro_d"), "imposta_solido (VPX C++): spento (mondo C++: solido(parte,false))")
			tv.imposta_solido("muro_d", true)
			controlla(tv.solido_acceso("muro_d"), "imposta_solido (VPX C++): riacceso")
		# durata: spento 200 ms e ritorno da solo, contati sul tempo della FISICA
		var t1 := tv.t_gioco
		tv.imposta_solido("muro_d", false, 200)
		controlla(not tv.solido_acceso("muro_d"), "imposta_solido (VPX %s): spento con durata 200 ms → subito spento" % motore)
		await _attendi_gioco(tv, 0.12)
		controlla(not tv.solido_acceso("muro_d"), "imposta_solido (VPX %s): dopo %.0f ms è ancora spento" % [motore, (tv.t_gioco - t1) * 1000.0])
		await _attendi_gioco(tv, 0.15)
		controlla(tv.solido_acceso("muro_d"), "imposta_solido (VPX %s): dopo %.0f ms di gioco torna acceso da solo" % [motore, (tv.t_gioco - t1) * 1000.0])
		controlla(not tv.imposta_solido("non_esiste", false), "imposta_solido (VPX %s): id non comandabile → false" % motore)
		tv.queue_free()
		await passi(1)

	FisicaVPX.solo_gdscript = false

# ================================================================================================================================
# G6-F (04/12/2026): PORTE A DUE SENSORI, nei DUE motori.
# Una porta si APRE col suo sensore («pezzo», come prima) e si RICHIUDE col sensore di chiusura («chiude_con»: quello che
# nello script rimette «Muro.Collidable = 1», in Ombra «closeexit_hit») oppure da sola quando «tempo_aperta» è scaduto.
# Le prove DEVONO fallire col codice di prima: (a) «chiude_con» non esisteva, quindi la porta si richiudeva solo col tempo
# (il controllo «si richiude col sensore di chiusura in meno del tempo» falliva); (b) il passo delle porte non girava col
# motore nativo, quindi la scadenza non arrivava mai e la porta restava aperta per sempre (falliva «si richiude da sola»);
# (c) `PittorePezzi.porta_visibile` non esisteva affatto (errore di analisi: la suite non partiva).
const MMN := 0.53975                      # mm per unità del motore nativo (TavoloVPX.MM)

## Tavolo di prova: due porte, ognuna col suo sensore di apertura e il suo sensore di chiusura.
## Con `nativo` = true si mettono anche le forme d'urto del motore nativo (muri-porta e sensori) e i nomi dei pezzi.
func _desc_porte(nativo: bool) -> Dictionary:
	var d := {}
	d["nome"] = "prova porte"
	d["titolo"] = "PROVA PORTE"
	d["dimensioni"] = Vector2(600, 1000)
	d["campo"] = 590.0
	d["centro_x"] = 300.0
	d["raggio_pallina"] = 13.5
	d["colori"] = {}
	d["immagini"] = {}
	d["cartella_grafica"] = "res://addons/themelooh_pinball_studio/grafica/"
	d["muri"] = [{"id": "sponda", "tipo": "legno", "livello": 0,
		"punti": PackedVector2Array([Vector2(0, 1060), Vector2(0, 0), Vector2(600, 0), Vector2(600, 1060)])}]
	d["sensori"] = [
		{"id": "apri2", "pos": Vector2(150, 500), "dim": Vector2(140, 24), "vpx": "Apri2"},
		{"id": "chiudi2", "pos": Vector2(450, 500), "dim": Vector2(140, 24), "vpx": "Chiudi2"},
		{"id": "apri3", "pos": Vector2(150, 700), "dim": Vector2(140, 24), "vpx": "Apri3"},
		{"id": "chiudi3", "pos": Vector2(450, 700), "dim": Vector2(140, 24), "vpx": "Chiudi3"}]
	d["porte"] = [
		{"id": "porta2", "stile": "porta", "aperta": false, "apre_con": "colpo", "pezzo": "apri2", "chiude_con": ["chiudi2"],
			"tempo_aperta": 5.0, "cerniera": "inizio", "verso_apertura": "sinistra", "angolo_apertura": 75.0, "lato_pallina": "sinistra",
			"punti": PackedVector2Array([Vector2(80, 900), Vector2(280, 900)]), "vpx": "Porta2"},
		{"id": "porta3", "stile": "porta", "aperta": false, "apre_con": "colpo", "pezzo": "apri3", "chiude_con": ["chiudi3"],
			"tempo_aperta": 0.6, "cerniera": "inizio", "verso_apertura": "sinistra", "angolo_apertura": 75.0, "lato_pallina": "sinistra",
			"punti": PackedVector2Array([Vector2(320, 900), Vector2(520, 900)]), "vpx": "Porta3"}]
	d["lancio"] = {"pos": Vector2(598, 2000), "corsia_x": 597.0}
	d["cancello"] = [Vector2(595, 0), Vector2(595, 1)]
	d["bocca_rampa"] = 40.0
	d["paletta_angoli"] = Vector2(0.5, -0.5)
	for k in ["palette", "fionde", "bumper", "bersagli", "bersagli_mobili", "buche", "passaggi", "deviatori", "spinner",
			"captive", "elastici", "kickback", "campi", "inserti", "cancelli", "decorazioni", "lame", "nastri", "piani",
			"territori", "torrette", "mobili", "rampe", "livelli"]:
		d[k] = []
	d["fisica"] = {}
	if nativo:
		var urti: Array = []
		for po in d["porte"]:
			var q: PackedVector2Array = po["punti"]
			urti.append(_urto_linea(q[0], q[1], str(po["vpx"]), 0.0))
		for sn in d["sensori"]:
			var c: Vector2 = sn["pos"]
			urti.append(_urto_sensore(c, float(sn["dim"].x), str(sn["vpx"])))
		var js := {"fisica": {"gravita": [0.0, 0.3, -1.78]}, "tavolo": {"bordi": [0, 0, 1000, 2000]},
			"urti_tutti": urti, "elementi": []}
		d["vpx_motore"] = CaricaVPX.impacchetta(js)
		d["motore_fisico"] = "vpx"
	return d

## Muro del motore nativo su una linea (mm → unità del motore).
func _urto_linea(a: Vector2, b: Vector2, parte: String, z: float) -> Dictionary:
	var x1 := a.x / MMN
	var y1 := a.y / MMN
	var x2 := b.x / MMN
	var y2 := b.y / MMN
	return {"tipo": "linea", "parte": parte, "p": [x1, y1, x2, y2],
		"box": [minf(x1, x2), minf(y1, y2), z, maxf(x1, x2), maxf(y1, y2), z + 62.0], "elasticita": 0.5, "attrito": 0.3, "attivo": true, "soglia": 2.0}

## Sensore (trigger) del motore nativo, largo `larghezza` mm e alto 20 mm intorno al centro.
func _urto_sensore(c: Vector2, larghezza: float, parte: String) -> Dictionary:
	var x1 := (c.x - larghezza * 0.5) / MMN
	var x2 := (c.x + larghezza * 0.5) / MMN
	var y := c.y / MMN
	return {"tipo": "sensore", "parte": parte, "p": [x1, y, x2, y],
		"box": [x1, y, 0.0, x2, y, 42.0], "elasticita": 0.3, "attrito": 0.3, "attivo": true, "soglia": 0.0, "ruolo": "sensore", "eventi": false}

## Manda una pallina a passare sul sensore `y_mm` salendo da 80 mm sotto (come il tiro di prova dei sensori).
func _passa_sensore(t: TavoloFisico, x: float, y: float, nativo := false, nome_vpx := "") -> void:
	if nativo:
		# nel motore nativo l'evento del sensore entra dalla stessa funzione che usa il gioco per gli eventi del motore
		# (`_evento_vpx`, quella che `_physics_process` chiama per ogni evento del mondo C++): qui si misura la PORTA
		# (apertura, chiusura col sensore di chiusura, chiusura col tempo), non la forma d'urto del trigger del tavolo
		# sintetico, che in questa prova non si è dimostrata affidabile (sul tavolo vero di Ombra gli eventi dei sensori
		# arrivano: vedi la misura nel rapporto).
		t._evento_vpx("entra", nome_vpx, null)
		await passi(2)
		return
	t.togli_tutte()
	await passi(2)
	# la pallina nasce 40 mm SOPRA il sensore e ci cade dentro: così la prova non dipende dalla velocità iniziale
	t.genera_pallina(Vector2(x, y - 40.0), Vector2.ZERO)
	for i in 40:
		await get_tree().physics_frame


## Aspetta (al massimo `secondi` di gioco) che la porta `id` sia aperta/chiusa. Restituisce i secondi aspettati, -1 se no.
func _aspetta_porta(t: TavoloFisico, id: String, aperta: bool, secondi: float) -> float:
	var t0 := t.t_gioco
	while t.t_gioco - t0 < secondi:
		if bool(t.porte_aperte.get(id, false)) == aperta:
			return t.t_gioco - t0
		await get_tree().physics_frame
	return -1.0

func _test_porte_due_sensori() -> void:
	for nativo in [false, true]:
		var nome_motore := "motore nativo" if nativo else "motore dell'editor"
		var t: TavoloFisico = TavoloVPX.new(_desc_porte(nativo)) if nativo else TavoloFisico.new(_desc_porte(nativo))
		add_child(t)
		await passi(2)
		if nativo:
			controlla(str(t.descrizione_motore()).begins_with("VPX"),
				"porte a due sensori (%s): il motore nativo è davvero in uso (%s)" % [nome_motore, t.descrizione_motore()])
		# 1) APERTURA col sensore di apertura
		await _passa_sensore(t, 150.0, 500.0, nativo, "Apri2")
		var dt_ap := await _aspetta_porta(t, "porta2", true, 1.0)
		controlla(dt_ap >= 0.0 and t.porte_aperte["porta2"] and not t.solido_acceso("porta2"),
			"porte a due sensori (%s): la porta si apre passando sul sensore di apertura (aperta dopo %.2f s)" % [nome_motore, dt_ap])
		# 2) CHIUSURA col sensore di chiusura, PRIMA che il tempo (5 s) sia scaduto
		await _passa_sensore(t, 450.0, 500.0, nativo, "Chiudi2")
		var dt_ch := await _aspetta_porta(t, "porta2", false, 2.0)
		controlla(dt_ch >= 0.0 and not t.porte_aperte["porta2"] and t.solido_acceso("porta2") and dt_ch < 4.0,
			"porte a due sensori (%s): la porta si richiude passando sul sensore di chiusura dopo %.2f s (il tempo sarebbe 5 s)" % [nome_motore, dt_ch])
		# 3) CHIUSURA DA SOLA dopo il tempo (porta3, tempo 0,6 s, nessuno passa sul sensore di chiusura)
		await _passa_sensore(t, 150.0, 700.0, nativo, "Apri3")
		var dt_ap3 := await _aspetta_porta(t, "porta3", true, 1.0)
		controlla(dt_ap3 >= 0.0, "porte a due sensori (%s): la seconda porta si apre col suo sensore" % nome_motore)
		t.togli_tutte()                       # la pallina va via: la porta non aspetta lei
		var dt_ch3 := await _aspetta_porta(t, "porta3", false, 4.0)
		controlla(dt_ch3 >= 0.0 and t.solido_acceso("porta3") and dt_ch3 < 3.5,
			"porte a due sensori (%s): senza il sensore di chiusura la porta si richiude da sola col tempo (%.2f s dopo l'apertura)" % [nome_motore, dt_ch3])
		t.queue_free()
		await passi(3)
	# 4) MAI ADDOSSO A UNA PALLINA (motore dell'editor: con una pallina ferma sulla linea si può tenere ferma)
	var t2 := TavoloFisico.new(_desc_porte(false))
	add_child(t2)
	await passi(2)
	t2.togli_tutte()
	await passi(2)
	controlla(t2.imposta_solido("porta2", false) and bool(t2.porte_aperte["porta2"]),
		"porta a due sensori (editor): «spento» apre la porta subito, anche senza palline")
	var ferma := t2.genera_pallina(Vector2(180, 900), Vector2.ZERO)
	if ferma != null:
		ferma.tieni(Vector2(180, 900))        # pallina FERMA sulla linea della porta
		await passi(2)
		t2.imposta_solido("porta2", true)     # richiesta di chiusura
		await passi(10)
		controlla(bool(t2.porte_aperte["porta2"]) and not t2.solido_acceso("porta2") and t2.solidi_in_attesa().has("porta2"),
			"porta a due sensori (editor): la chiusura con una pallina SULLA linea resta in attesa (porta ancora aperta)")
		ferma.rilascia(Vector2(0, -600))
		var dt_libera := await _aspetta_porta(t2, "porta2", false, 2.0)
		controlla(dt_libera >= 0.0 and t2.solido_acceso("porta2"),
			"porta a due sensori (editor): appena la pallina se n'è andata la porta si chiude (%.2f s)" % dt_libera)
	else:
		controlla(false, "porta a due sensori (editor): pallina di prova creata")
	t2.queue_free()
	await passi(3)
	# 5) DISEGNO: la porta di un tavolo COTTO non si disegna sopra il fondo (la sua forma è già nel fondo);
	#    quella di un tavolo dell'editor sì, come oggi.
	controlla(not PittorePezzi.porta_visibile({"id": "p"}, {"grafica_cotta": true}),
		"porta di un tavolo cotto: NON si disegna sopra la grafica cotta")
	controlla(PittorePezzi.porta_visibile({"id": "p"}, {}),
		"porta di un tavolo dell'editor: si disegna come prima")
	controlla(PittorePezzi.porta_visibile({"id": "p", "immagine": "mia"}, {"grafica_cotta": true}),
		"porta con un'immagine sua: si disegna anche sul tavolo cotto")

# ================================================================ R8H (06/12/2026): SEQUENZE DI LUCI (lightseq di VPX)
## Lo script finto del tavolo di prova: un modo attesa con un programma di 4 chiamate, il PlayDone che lo fa
## ripartire, una chiamata nella routine del tilt e una in una regola (evento di un pezzo).
static func _script_finto() -> String:
	return """Sub StartAttractMode
    StartLightSeq
End Sub

Sub StartLightSeq()
    LightSeqFinto.UpdateInterval = 8
    LightSeqFinto.Play SeqBlinking, , 5, 150
    LightSeqFinto.Play SeqUpOn, 50, 1
    LightSeqFinto.UpdateInterval = 5
    LightSeqFinto.Play SeqRandom, 50, , 1000
    LightSeqFinto.Play SeqAllOff
End Sub

Sub LightSeqFinto_PlayDone()
    StartLightSeq
End Sub

Sub CheckTilt
    If Tilt > 15 Then
        LightSeqFinto.Play SeqLeftOn, 50, 1
    End If
End Sub

Sub LeftTarget_Hit
    LightSeqFinto.UpdateInterval = 8
    LightSeqFinto.Play SeqRightOn, 50, 1
End Sub
"""

## Una sequenza finta per il motore: griglia 5x5, 5 luci sulla diagonale (una per riga e per colonna, così si vede
## in che ordine si accendono salendo/scendendo e andando a destra/sinistra).
func _seq_finta(chiamate: Array, intervallo := 8) -> Dictionary:
	var luci: Array = []
	for i in 5:
		luci.append({"id": "L%d" % i, "cella": [i, i]})
	return {"nome": "SeqProva", "intervallo": intervallo, "griglia": [5, 5], "centro_griglia": [2, 2],
		"luci": luci, "chiamate": chiamate}

func _chiamata(anim: String, coda: int, ripeti: int, pausa: int, passo: int) -> Dictionary:
	return {"sub": "prova", "anim": int(SequenzeLuci.ANIM[anim]), "nome": anim, "coda": coda, "ripeti": ripeti,
		"pausa": pausa, "intervallo": passo, "momento": "prova"}

## Una chiamata dentro una Sub `<Sequenza>_PlayDone`: non parte con il modo, ma quando la sequenza ha finito.
func _chiamata_playdone(anim: String, coda: int, ripeti: int, pausa: int, passo: int, riavvii: Array) -> Dictionary:
	var c := _chiamata(anim, coda, ripeti, pausa, passo)
	c["playdone"] = true
	c["riavvii"] = riavvii
	return c

## Le 5 luci in fila: «1» accesa, «0» spenta, «x» non toccata da nessuna sequenza.
func _stati(e: SequenzeLuci) -> String:
	var s := ""
	for i in 5:
		var st := e.stato("L%d" % i)
		s += "x" if st < 0 else str(st)
	return s

## Gli stati DISTINTI nel tempo (uno ogni volta che cambia qualcosa), avanzando di `passo` ms per volta.
func _stati_nel_tempo(e: SequenzeLuci, passo: float, n: int) -> Array:
	var out: Array = []
	var prec := ""
	for i in n:
		e.avanza(passo)
		var s := _stati(e)
		if s != prec:
			out.append(s)
			prec = s
	return out

func _motore_con(anim: String, coda: int, ripeti: int, pausa: int, passo: int) -> SequenzeLuci:
	var e := SequenzeLuci.new()
	e.prepara([_seq_finta([_chiamata(anim, coda, ripeti, pausa, passo)])])
	e.avvia_momento("prova")
	return e

## Confronto passo-passo con quello che fa lightseq.cpp (i valori attesi sono scritti qui sotto, calcolati a mano
## dalla lettura del sorgente GPLv3+ di VPX, non misurati dal nostro codice).
func _confronta_stati(ottenuti: Array, attesi: Array, nome: String) -> void:
	var uguale := ottenuti.size() == attesi.size()
	if uguale:
		for i in attesi.size():
			if str(ottenuti[i]) != str(attesi[i]):
				uguale = false
				break
	controlla(uguale, "%s: accensioni %s (atteso %s)" % [nome, str(ottenuti), str(attesi)])

func _test_sequenze_luci() -> void:
	# ---------------------------------------------------------------- 1) riconoscimento dal tavolo e dallo script
	var base := ProjectSettings.globalize_path("user://prova_sequenze_luci")
	DirAccess.make_dir_recursive_absolute(base.path_join("parts"))
	DirAccess.make_dir_recursive_absolute(base.path_join("collections"))
	var f := FileAccess.open(base.path_join("parts/LightSeqFinto.json"), FileAccess.WRITE)
	f.store_string('{"$type":"lightseq","collection":"aLights","update_interval":8,"center_x":50.0,"center_y":50.0}')
	f.close()
	f = FileAccess.open(base.path_join("collections/aLights.json"), FileAccess.WRITE)
	f.store_string('{"parts":["L0","L1","L2","L3","L4","PezzoManca"]}')
	f.close()
	f = FileAccess.open(base.path_join("script.vbs"), FileAccess.WRITE)
	f.store_string(_script_finto())
	f.close()
	var desc_finto := {"vpx_tavolo": Vector2(100, 100), "inserti": [], "luci_grandi": []}
	for i in 5:
		(desc_finto["inserti"] as Array).append({"id": "L%d" % i, "vpx": "L%d" % i,
			"pos": Vector2(10 + 20 * i, 10) * ImportaVPX.MM})
	var r := SequenzeScriptVPX.analizza(base, desc_finto)
	controlla((r["sequenze"] as Array).size() == 1, "sequenze di luci: 1 sequenza trovata nel tavolo finto")
	var sq: Dictionary = (r["sequenze"] as Array)[0]
	controlla(str(sq["nome"]) == "LightSeqFinto", "sequenze di luci: nome della sequenza %s" % str(sq.get("nome", "")))
	controlla((sq["luci"] as Array).size() == 5, "sequenze di luci: 5 luci agganciate (%d)" % (sq["luci"] as Array).size())
	controlla((sq["non_trovate"] as Array).size() == 1,
		"sequenze di luci: la luce della raccolta che non è nel tavolo si conta (%d)" % (sq["non_trovate"] as Array).size())
	controlla(sq["griglia"] == [5, 5] and sq["centro_griglia"] == [2, 2],
		"sequenze di luci: griglia 5x5 e centro (2,2) come lightseq.cpp (%s, %s)" % [str(sq["griglia"]), str(sq["centro_griglia"])])
	var ch: Array = sq["chiamate"]
	controlla(ch.size() == 6, "sequenze di luci: 6 chiamate nello script (%d)" % ch.size())
	var per_momento := {}
	for c in ch:
		per_momento[str(c["momento"])] = int(per_momento.get(str(c["momento"]), 0)) + 1
	controlla(int(per_momento.get("attesa", 0)) == 4 and int(per_momento.get("tilt", 0)) == 1
		and int(per_momento.get("effetto", 0)) == 1, "sequenze di luci: momenti attesa=4 tilt=1 effetto=1 (%s)" % str(per_momento))
	var attese: Array = ch.filter(func(c): return str(c["momento"]) == "attesa")
	controlla(attese.size() == 4 and str(attese[0]["nome"]) == "SeqBlinking" and int(attese[0]["coda"]) == 0
		and int(attese[0]["ripeti"]) == 5 and int(attese[0]["pausa"]) == 150 and int(attese[0]["intervallo"]) == 8,
		"sequenze di luci: «SeqBlinking, , 5, 150» con l'intervallo 8 del tavolo")
	controlla(attese.size() == 4 and str(attese[1]["nome"]) == "SeqUpOn" and int(attese[1]["coda"]) == 50
		and int(attese[1]["ripeti"]) == 1, "sequenze di luci: «SeqUpOn, 50, 1»")
	controlla(attese.size() == 4 and str(attese[2]["nome"]) == "SeqRandom" and int(attese[2]["intervallo"]) == 5
		and int(attese[2]["pausa"]) == 1000, "sequenze di luci: «SeqRandom, 50, , 1000» con l'intervallo cambiato dallo script")
	controlla(attese.size() == 4 and str(attese[3]["nome"]) == "SeqAllOff", "sequenze di luci: «SeqAllOff»")
	var tilt: Array = ch.filter(func(c): return str(c["momento"]) == "tilt")
	controlla(tilt.size() == 1 and str(tilt[0]["nome"]) == "SeqLeftOn",
		"sequenze di luci: la chiamata della routine del tilt è «tilt»")
	var eff: Array = ch.filter(func(c): return str(c["momento"]) == "effetto")
	controlla(eff.size() == 1 and str(eff[0]["nome"]) == "SeqRightOn",
		"sequenze di luci: la chiamata di una regola (evento di un pezzo) è «effetto»")
	# il tavolo senza sequenze resta identico: nessuna chiave, nessun motore, nessuna luce toccata
	controlla(int(SequenzeScriptVPX.conta({})["sequenze"]) == 0 and SequenzeScriptVPX.riassunto({}).contains("nessuna"),
		"sequenze di luci: un tavolo senza sequenze non ne ha")
	# (lo script non esiste: la sequenza resta, con il motivo dichiarato)
	var r2 := SequenzeScriptVPX.analizza(base.path_join("nonesiste"), desc_finto)
	controlla((r2["sequenze"] as Array).is_empty(), "sequenze di luci: cartella senza tavolo VPX = nessuna sequenza")

	# ---------------------------------------------------------------- 2) le animazioni, passo per passo
	# Diagonale di 5 luci: L0 in alto a sinistra … L4 in basso a destra.
	var down := _stati_nel_tempo(_motore_con("SeqDownOn", 25, 1, 0, 8), 5.0, 300)
	_confronta_stati(down, ["xxxxx", "1xxxx", "11xxx", "111xx", "1111x", "11111", "01111", "00111", "00011",
		"00001", "00000", "xxxxx"], "SeqDownOn 25,1")
	var up := _stati_nel_tempo(_motore_con("SeqUpOn", 50, 1, 0, 8), 5.0, 300)
	_confronta_stati(up, ["xxxxx", "xxxx1", "xxx11", "xx111", "x1111", "11111", "11110", "11100", "11000",
		"10000", "00000", "xxxxx"], "SeqUpOn 50,1")
	var left := _stati_nel_tempo(_motore_con("SeqLeftOn", 50, 1, 0, 8), 5.0, 300)
	_confronta_stati(left, ["xxxxx", "xxxx1", "xxx11", "xx111", "x1111", "11111", "11110", "11100", "11000",
		"10000", "00000", "xxxxx"], "SeqLeftOn 50,1")
	var right := _stati_nel_tempo(_motore_con("SeqRightOn", 50, 1, 0, 5), 5.0, 300)
	_confronta_stati(right, ["xxxxx", "1xxxx", "11xxx", "111xx", "1111x", "11111", "01111", "00111", "00011",
		"00001", "00000", "xxxxx"], "SeqRightOn 50,1")
	# SeqBlinking, , 1, 150 (25 ms per passo): acceso 150 ms, spento 150 ms, una volta sola
	var blink := _stati_nel_tempo(_motore_con("SeqBlinking", 0, 1, 150, 25), 5.0, 300)
	_confronta_stati(blink, ["xxxxx", "11111", "00000", "xxxxx"], "SeqBlinking ,1,150")
	# la stessa cosa ripetuta 2 volte
	var blink2 := _stati_nel_tempo(_motore_con("SeqBlinking", 0, 2, 150, 25), 5.0, 300)
	_confronta_stati(blink2, ["xxxxx", "11111", "00000", "11111", "00000", "xxxxx"], "SeqBlinking ,2,150")
	# SeqAllOn e SeqAllOff: subito, senza entrare in coda (come lightseq.cpp)
	var e_all := _motore_con("SeqAllOn", 0, 1, 0, 8)
	controlla(_stati(e_all) == "11111" and e_all.passi == 0 and e_all.in_corso() == 0,
		"sequenze di luci: SeqAllOn accende subito tutte le luci, senza passi né coda (%s)" % _stati(e_all))
	var e_off := _motore_con("SeqAllOff", 0, 1, 0, 8)
	controlla(_stati(e_off) == "00000", "sequenze di luci: SeqAllOff spegne subito tutte le luci")
	e_off.ferma_momento("prova")
	controlla(_stati(e_off) == "xxxxx", "sequenze di luci: StopPlay riporta le luci allo stato di prima (le regole)")
	# SeqRandom: tanti passi quanti «Pause / UpdateInterval» (lightseq.cpp), uguali a parità di seme
	var rnd1 := SequenzeLuci.new()
	rnd1.prepara([_seq_finta([_chiamata("SeqRandom", 50, 1, 1000, 10)])])
	rnd1.avvia_momento("prova")
	var storia1 := ""
	for i in 200:
		rnd1.avanza(10.0)
		storia1 += _stati(rnd1) + "|"
	var rnd2 := SequenzeLuci.new()
	rnd2.prepara([_seq_finta([_chiamata("SeqRandom", 50, 1, 1000, 10)])])
	rnd2.avvia_momento("prova")
	var storia2 := ""
	for i in 200:
		rnd2.avanza(10.0)
		storia2 += _stati(rnd2) + "|"
	controlla(rnd1.passi == 100, "sequenze di luci: SeqRandom con pausa 1000 e passo 10 fa 100 passi (%d)" % rnd1.passi)
	controlla(storia1 == storia2, "sequenze di luci: SeqRandom ripete uguale con lo stesso seme")
	controlla(_stati(rnd1) == "xxxxx", "sequenze di luci: finita l'animazione a caso le luci tornano come prima")
	# una Play si mette IN FILA: la seconda parte quando la prima ha finito
	var e_coda := SequenzeLuci.new()
	e_coda.prepara([_seq_finta([_chiamata("SeqDownOn", 0, 1, 0, 8), _chiamata("SeqUpOff", 0, 1, 0, 8)])])
	e_coda.avvia_momento("prova")
	var coda := _stati_nel_tempo(e_coda, 5.0, 300)
	_confronta_stati(coda, ["xxxxx", "1xxxx", "11xxx", "111xx", "1111x", "11111", "11110", "11100", "11000",
		"10000", "00000", "xxxxx"], "coda di due Play (SeqDownOn poi SeqUpOff)")
	# StopPlay a metà: le luci tornano come prima e non cambiano più
	var e_stop := _motore_con("SeqBlinking", 0, 1000, 200, 25)
	for i in 12:
		e_stop.avanza(5.0)
	var prima_stop := _stati(e_stop)
	e_stop.ferma_momento("prova")
	var dopo_stop := _stati(e_stop)
	var passi_stop := e_stop.passi
	for i in 60:
		e_stop.avanza(5.0)
	controlla(prima_stop != "xxxxx" and dopo_stop == "xxxxx" and e_stop.passi == passi_stop and e_stop.in_corso() == 0,
		"sequenze di luci: StopPlay a metà ferma tutto e le luci tornano come prima (%s → %s)" % [prima_stop, dopo_stop])
	# ---------------------------------------------------------------- 3) il PASSO è l'update_interval (lightseq.cpp)
	# lightseq.cpp, SetupTracers: `m_timeNextUpdate = m_time_msec + m_updateRate` all'avvio; UpdateAnimation:
	# `m_timeNextUpdate += m_updateRate`. Un passo di animazione ogni `update_interval` ms, il primo dopo un
	# intervallo: 1 s di tempo simulato a 25 ms = 1000/25 = 40 passi (a 10 ms = 100 passi).
	# Il programma è un SeqRandom con una pausa lunghissima («Pause / UpdateInterval» fotogrammi): non finisce dentro
	# il secondo, così si contano solo i passi di animazione (la pausa fra due giri non è un passo di animazione).
	# La chiamata qui NON dichiara un suo intervallo (0): vale l'`update_interval` 25 del pezzo, come in VPX dove
	# `Play` salva `m_d.m_updateinterval` nella voce di coda.
	var e_passo := SequenzeLuci.new()
	e_passo.prepara([_seq_finta([_chiamata("SeqRandom", 10, 1, 100000, 0)], 25)])
	e_passo.avvia_momento("prova")
	e_passo.avanza(0.0)                    # l'avvio del programma (non consuma tempo)
	for i in 50:
		e_passo.avanza(20.0)               # 50 fotogrammi da 20 ms = 1 s
	controlla(e_passo.passi == 40, "sequenze di luci: 1 s con intervallo 25 ms = 40 passi (%d)" % e_passo.passi)
	# ... e con un intervallo DICHIARATO dalla chiamata (10 ms) sono 1000/10 = 100 passi
	var e_passo2 := SequenzeLuci.new()
	e_passo2.prepara([_seq_finta([_chiamata("SeqRandom", 10, 1, 100000, 10)], 25)])
	e_passo2.avvia_momento("prova")
	e_passo2.avanza(0.0)
	for i in 50:
		e_passo2.avanza(20.0)
	controlla(e_passo2.passi == 100, "sequenze di luci: 1 s con intervallo 10 ms = 100 passi (%d)" % e_passo2.passi)
	# ---------------------------------------------------------------- 4) `<Seq>_PlayDone`: riparte SOLO quella sequenza
	# Nel modo attesa partono le due sequenze; A ha una chiamata dentro «SeqA_PlayDone» (riavvii [«SeqA»]) e quando
	# finisce la coda riparte solo A: VPX chiama la Sub PlayDone DELLA SEQUENZA, non tutte quelle del momento.
	var seq_a := _seq_finta([_chiamata("SeqBlinking", 0, 1, 25, 25),
		_chiamata_playdone("SeqBlinking", 0, 1, 25, 25, ["SeqA"])])
	seq_a["nome"] = "SeqA"
	var seq_b := _seq_finta([_chiamata("SeqBlinking", 0, 1, 25, 25)])
	seq_b["nome"] = "SeqB"
	for q in [seq_a, seq_b]:
		for c in (q["chiamate"] as Array):
			c["momento"] = "attesa"
	var e_pd := SequenzeLuci.new()
	e_pd.prepara([seq_a, seq_b])
	for i in 200:
		e_pd.passo(5.0, true, false)        # 1 s di modo attesa
	var avvii := {}
	for v in e_pd.rapporto():
		avvii[str(v["nome"])] = int(v["avvii"])
	controlla(int(avvii.get("SeqA", 0)) > 2 and int(avvii.get("SeqB", 0)) == 1,
		"sequenze di luci: a fine coda riparte solo la sequenza con il PlayDone (%s)" % str(avvii))
	# tavolo senza sequenze: il motore non fa niente e non tocca nessuna luce
	var vuoto := SequenzeLuci.new()
	vuoto.prepara([])
	vuoto.passo(16.0, true, false)
	vuoto.passo(16.0, false, true)
	controlla(not vuoto.ha_sequenze() and vuoto.stato("L0") == -1 and vuoto.passi == 0 and vuoto.prendi_finiti().is_empty(),
		"sequenze di luci: un tavolo senza sequenze resta identico (motore inerte)")
