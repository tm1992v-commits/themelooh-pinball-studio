# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI S2c3b (18/12/2026): LO SCRIPT VERO DEL TAVOLO ACCESO NEL GIOCO (scenes/main.tscn, la stessa scena di GIOCA).
## motore «vpx», si apre il gioco con il pack e gli script comuni (i percorsi hanno SPAZI) e si controlla:
##   a) riga «SCRIPT TAVOLO nel gioco» con avvio OK e 0 errori di script dopo 3 s di gioco;
##      paletta sinistra 200 ms: la paletta si alza perché lo SCRIPT ha chiamato RotateToEnd (si guarda la chiamata,
##      non solo l'angolo); lasciata torna giù (RotateToStart);
##   c) la pallina dello script esiste (GetBalls / palline del gioco) e la fisica avanza 1 ms alla volta coi timer;
##   d) S7 spenta: nessun campo «attira»/«gira» di tipo solo_fisica attivo.
## Se la cottura, il pack o la libreria VBScript (libwinevbs) mancano, la prova si SALTA (non fallisce): resta valida
## sulla copia pubblica senza dati di terzi.
## Avvio: godot --headless --path . res://tests/test_gioco_script_vero.tscn
extends Node

const MAIN := "res://addons/themelooh_pinball_studio/scenes/main.tscn"
var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _salta(motivo: String) -> void:
	print("PROVA SALTATA: ", motivo)
	print("==== GIOCO CON SCRIPT VERO: saltata (%s) ====" % motivo)
	get_tree().quit(0)


## Cartella 03_VIDEOGIOCHI_E_APP (accanto a TPS sta VPC_VPCommunity): due livelli sopra l'editor. Con
## PE2D_DATI_STUDIO si può indicare un'altra cartella (prova del salto quando i dati di terzi non ci sono).
func _base_dati() -> String:
	var e := OS.get_environment("PE2D_DATI_STUDIO")
	if e != "":
		return e
	return ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()


func _ready() -> void:
	await get_tree().process_frame
	var base := _base_dati()          # 03_VIDEOGIOCHI_E_APP
	var d := base.path_join("VPC_VPCommunity/VPC_DATI_tavoli_studio")
	# cottura e pack di studio (dati di terzi, mai nel progetto): dalle variabili TPS_PROVA_COTTURA e TPS_PROVA_PACK
	# (nome della cartella dentro VPC_DATI_tavoli_studio o percorso intero); senza, la prova si salta
	var nc := OS.get_environment("TPS_PROVA_COTTURA")
	var np := OS.get_environment("TPS_PROVA_PACK")
	if nc == "" or np == "":
		_salta("TPS_PROVA_COTTURA / TPS_PROVA_PACK non impostate")
		return
	var cottura := nc if nc.is_absolute_path() else d.path_join(nc)
	var pack := np if np.is_absolute_path() else d.path_join(np)
	var sx := base.path_join("VPC_VPCommunity/VUPIICS/src/scripts")
	if not FileAccess.file_exists(cottura.path_join("editor2d.json")):
		_salta("manca la cottura di studio «%s»" % cottura)
		return
	if not FileAccess.file_exists(pack.path_join("script.vbs")) or not FileAccess.file_exists(pack.path_join("table.json")):
		_salta("manca il pack di studio «%s»" % pack)
		return
	if not DirAccess.dir_exists_absolute(sx):
		_salta("mancano gli script comuni di VUPIICS «%s»" % sx)
		return
	if not ClassDB.class_exists("MotoreVPX"):
		_salta("manca l'estensione nativa MotoreVPX")
		return
	var motore = ClassDB.instantiate("MotoreVPX")
	if not motore.script_carica(""):
		_salta("manca la libreria VBScript (libwinevbs)")
		return
	# 1) il tavolo: si importa la cottura come fa l'editor (forme + cottura), poi motore «vpx»
	var q := ProgettoEditor.new()
	var r: Dictionary = q.esegui({"comando": "importa_vpx", "file": pack, "nome": "Tavolo di studio (prova script vero)"})
	if not bool(r.get("ok", false)):
		_prova("importazione delle forme del pack di studio riuscita", false, str(r.get("messaggio", "")))
		_fine()
		return
	r = q.esegui({"comando": "importa_cottura", "cartella": cottura})
	if not bool(r.get("ok", false)):
		_prova("importazione della cottura di studio riuscita", false, str(r.get("messaggio", "")))
		_fine()
		return
	q.desc["motore_fisico"] = "vpx"
	var file_tavolo := ProjectSettings.globalize_path("user://prova_gioco_script_vero.tavolo")
	if FileTavolo.salva(q.desc, file_tavolo) != OK:
		_prova("tavolo di studio salvato per il gioco", false, file_tavolo)
		_fine()
		return
	# 2) a) il gioco lanciato DAVVERO come lo lancia GIOCA dell'editor (processo separato, stessi argomenti con gli
	# spazi nei percorsi), 3 s in attesa poi chiude: si guarda la riga «SCRIPT TAVOLO nel gioco»
	var uscita: Array = []
	var cod := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		MAIN, "--quit-after", "1200", "--", "--tavolo_file=" + file_tavolo, "--vpx_cottura=" + cottura,
		"--vpx_pack=" + pack, "--script_vpx=" + sx, "--attesa", "--esci_dopo=3"], uscita, true)
	var testo := "\n".join(uscita)
	var riga := ""
	for l in testo.split("\n"):
		if str(l).begins_with("SCRIPT TAVOLO nel gioco:"):
			riga = str(l)
	_prova("gioco lanciato come GIOCA (processo separato, uscita %d): riga «SCRIPT TAVOLO nel gioco» con avvio OK e 0 errori_script" % cod,
		cod == 0 and riga != "" and riga.contains("avvio OK") and riga.contains("errori_script 0"),
		riga if riga != "" else testo.right(400))
	_prova("gioco lanciato come GIOCA: motore VPX + script del tavolo e partita di 3 s chiusa (FINE_PROVA)",
		testo.contains("MOTORE DELLA PALLINA:") and testo.contains("script del tavolo") and testo.contains("FINE_PROVA"),
		testo.right(400))
	# 3) il gioco vero (scenes/main.tscn) in questa stessa sessione, per i controlli che servono il gioco vivo
	Parametri.argomenti["tavolo_file"] = file_tavolo
	Parametri.argomenti["vpx_cottura"] = cottura
	Parametri.argomenti["vpx_pack"] = pack
	Parametri.argomenti["script_vpx"] = sx
	var m = load(MAIN).instantiate()
	add_child(m)
	for i in 6:
		await get_tree().process_frame
	await get_tree().physics_frame
	var t = m.tavolo
	if t == null:
		_prova("il gioco ha un tavolo", false)
		_fine()
		return
	_prova("motore nel gioco: VPX + script del tavolo (%s)" % t.descrizione_motore(),
		t.script_vero_acceso() and str(t.descrizione_motore()).contains("script del tavolo"))
	if not t.script_vero_acceso():
		_fine()
		return
	var st = t._script_tavolo
	var rg: Dictionary = st.rapporto()
	_prova("script caricato e avviato senza errori (pezzi %d, raccolte %d, file letti %d, init %d): %s" % [
		int(rg["pezzi"]), int(rg["raccolte"]), (rg["file_letti"] as Array).size(), int(rg.get("init_chiamate", 0)),
		str((rg["errori"] as Array).slice(0, 3))], bool(rg["ok"]), str(rg["errori"]))
	# traccia dello script (solo quello che serve alla prova: chiamate della paletta, GetBalls)
	var tr := {"rot_end": 0, "rot_start": 0, "get_balls": -1}
	var interessanti: Array = []
	st.traccia = func(nome, tipo, membro, modo, args, rr):
		var nm := str(nome).to_lower()
		var mb := str(membro).to_lower()
		if nm == "leftflipper" and mb == "rotatetoend":
			tr["rot_end"] = int(tr["rot_end"]) + 1
		elif nm == "leftflipper" and mb == "rotatetostart":
			tr["rot_start"] = int(tr["rot_start"]) + 1
		elif nm == "globale" and mb == "tpsballscount" and (rr as Array).size() > 1:
			tr["get_balls"] = maxi(int(tr["get_balls"]), int(rr[1]))
		if interessanti.size() < 12 and nm == "leftflipper":
			interessanti.append("%s.%s" % [str(nome), str(membro)])
	# a) 3 s di gioco: nessun errore di script, e il tempo dello script resta 1 ms indietro a quello della fisica
	# (scatta_timer(fisica.tempo_ms) prima di ogni passo da 1 ms → _tempo_ms = tempo - 1), con i timer scattati
	var t0: float = t.t_gioco
	var giri := 0
	var passi_1ms_ok := 0
	var passi_1ms_no := 0
	while t.t_gioco - t0 < 3.0 and giri < 600:
		await get_tree().physics_frame
		giri += 1
		if t.fisica.tempo_ms > 0:
			if int(st._tempo_ms) == int(t.fisica.tempo_ms) - 1:
				passi_1ms_ok += 1
			else:
				passi_1ms_no += 1
	rg = st.rapporto()
	_prova("dopo 3,0 s di gioco: %d errori_script, %d errori (timer scattati %d, init %d)" % [
		int(rg.get("errori_script", 0)), (rg["errori"] as Array).size(), int(rg.get("timer_scattati", 0)), int(rg.get("init_chiamate", 0))],
		int(rg.get("errori_script", 0)) == 0 and (rg["errori"] as Array).is_empty(), str((rg["errori"] as Array).slice(0, 5)))
	# d) S7 spenta
	var s7: Array = []
	for id in t.campi:
		var cp: Dictionary = t.campi[id]
		if bool(cp.get("solo_fisica", false)) and str(cp.get("tipo", "")) in ["attira", "gira"]:
			s7.append("campi:%s:%s" % [str(cp.get("tipo", "")), str(id)])
	for id in t.campi_accesi:
		if not t.campi.has(id) or str(t.campi[id].get("tipo", "")) in ["attira", "gira"]:
			var cp2: Dictionary = t.campi.get(id, {})
			if bool(cp2.get("solo_fisica", false)):
				s7.append("accesi:%s:%s" % [str(cp2.get("tipo", "")), str(id)])
	_prova("S7 spenta: nessun campo attira/gira solo_fisica attivo (trovati %d)" % s7.size(), s7.is_empty(), str(s7))
	# c) la pallina dello script esiste e la fisica avanza 1 ms alla volta coi timer
	var n_fisica: int = t.fisica.palline.size()
	_prova("pallina dello script nella fisica: %d (palline del gioco: %d)" % [n_fisica, t.palline.size()],
		n_fisica >= 1, "nessuna pallina nella fisica")
	_prova("la pallina dello script ha la sua Pallina nel gioco (gioco %d, fisica %d)" % [t.palline.size(), n_fisica],
		t.palline.size() == n_fisica and t.palline.size() >= 1, "palline del gioco %d contro fisica %d" % [t.palline.size(), n_fisica])
	_prova("GetBalls dello script vede le palline: %d (fisica %d)" % [int(tr["get_balls"]), n_fisica],
		int(tr["get_balls"]) == n_fisica and int(tr["get_balls"]) >= 1, str(tr))
	var sub_timer := 0
	for k in st._eventi_chiamati:
		if str(k).to_lower().ends_with("_timer"):
			sub_timer += int(st._eventi_chiamati[k])
	_prova("fisica avanza 1 ms alla volta coi timer (tempo fisica %d, tempo script %d, timer scattati %d, Sub dei timer %d, passi da 1 ms giusti %d/%d)" % [
		int(t.fisica.tempo_ms), int(st._tempo_ms), int(rg.get("timer_scattati", 0)), sub_timer, passi_1ms_ok, passi_1ms_ok + passi_1ms_no],
		passi_1ms_no == 0 and passi_1ms_ok > 100 and int(rg.get("timer_scattati", 0)) > 0 and sub_timer > 0, "")
	# b) gettone, Start, poi paletta sinistra 200 ms
	interessanti.clear()
	var n_palline_prima: int = t.palline.size()
	var kd0: int = int(st._eventi_chiamati.get("Table1_KeyDown", 0))
	var ku0: int = int(st._eventi_chiamati.get("Table1_KeyUp", 0))
	# senza VPReg.ini salvato Credits = 0; 629-631 lo aumenta; 697-700 lo consuma per far partire la partita)
	Input.action_press("credito")
	for i in 4:
		await get_tree().physics_frame
	Input.action_release("credito")
	for i in 4:
		await get_tree().physics_frame
	# Start: come un tasto vero (Comandi.premuto lo legge TavoloVPX per lo script; _unhandled_input è quello di main.gd)
	var evs := InputEventAction.new()
	evs.action = "start"
	evs.pressed = true
	Input.action_press("start")
	m._unhandled_input(evs)
	for i in 4:
		await get_tree().physics_frame
	var evr := InputEventAction.new()
	evr.action = "start"
	evr.pressed = false
	Input.action_release("start")
	m._unhandled_input(evr)
	for i in 4:
		await get_tree().physics_frame
	var kd: int = int(st._eventi_chiamati.get("Table1_KeyDown", 0)) - kd0
	var ku: int = int(st._eventi_chiamati.get("Table1_KeyUp", 0)) - ku0
	_prova("gettone + Start premuti: Table1_KeyDown/KeyUp chiamate (%d/%d)" % [kd, ku], kd >= 2 and ku >= 2, str(interessanti))
	_prova("Start non svuota il tavolo dello script: palline del gioco %d (prima %d), fisica %d" % [
		t.palline.size(), n_palline_prima, t.fisica.palline.size()],
		t.palline.size() == t.fisica.palline.size() and t.palline.size() >= n_palline_prima, "")
	interessanti.clear()
	# trova la paletta sinistra
	var pv_sx = null
	for id in t._palette_vpx:
		var pv = t._palette_vpx[id]
		var info: Dictionary = t.palette[id].get_meta("info")
		if str(info.get("comando", "")) == "paletta_sx":
			pv_sx = pv
	var a0: float = pv_sx.angle_cur if pv_sx != null else 0.0
	tr["rot_end"] = 0
	tr["rot_start"] = 0
	Input.action_press("paletta_sx")
	var tb: float = t.t_gioco
	var g2 := 0
	while t.t_gioco - tb < 0.2 and g2 < 60:
		await get_tree().physics_frame
		g2 += 1
	var alzata: bool = pv_sx != null and absf(pv_sx.angle_cur - pv_sx.angle_end) < absf(pv_sx.angle_cur - pv_sx.angle_start)
	_prova("paletta sinistra premuta 200 ms (%.3f s): lo SCRIPT ha chiamato LeftFlipper.RotateToEnd (%d volte)" % [
		t.t_gioco - tb, int(tr["rot_end"])], int(tr["rot_end"]) >= 1, str(interessanti))
	_prova("paletta sinistra alzata (angolo %.4f verso fine %.4f, da %.4f)" % [pv_sx.angle_cur if pv_sx else 0.0,
		pv_sx.angle_end if pv_sx else 0.0, a0], alzata, "")
	interessanti.clear()
	Input.action_release("paletta_sx")
	var tc: float = t.t_gioco
	var g3 := 0
	while t.t_gioco - tc < 0.4 and g3 < 120:
		await get_tree().physics_frame
		g3 += 1
	_prova("paletta lasciata: lo SCRIPT ha chiamato LeftFlipper.RotateToStart (%d volte)" % int(tr["rot_start"]),
		int(tr["rot_start"]) >= 1, str(interessanti))
	var giu: bool = pv_sx != null and absf(pv_sx.angle_cur - pv_sx.angle_start) < absf(pv_sx.angle_cur - pv_sx.angle_end)
	_prova("paletta sinistra tornata giù (angolo %.4f verso inizio %.4f)" % [pv_sx.angle_cur if pv_sx else 0.0,
		pv_sx.angle_start if pv_sx else 0.0], giu, "")
	# dopo 1,5 s dallo Start lo script crea la pallina di partita (script.vbs 1259 vpmtimer.addtimer 1500, "FirstBall",
	# 1339 CreateNewBall → BallRelease.CreateSizedBallWithMass): anche questa deve avere la sua Pallina nel gioco
	var gp := 0
	while t.t_gioco - tb < 3.0 and t.fisica.palline.size() == n_palline_prima and gp < 400:
		await get_tree().physics_frame
		gp += 1
	_prova("pallina di partita creata dallo script dopo lo Start: fisica %d (prima %d), palline del gioco %d" % [
		t.fisica.palline.size(), n_palline_prima, t.palline.size()],
		t.fisica.palline.size() == n_palline_prima + 1 and t.palline.size() == t.fisica.palline.size(),
		"fisica %d, gioco %d" % [t.fisica.palline.size(), t.palline.size()])
	# le buche dei lock): la Pallina del gioco nasce e sparisce con lei
	var parte_drain: int = int(st._per_nome.get("drain", -1))
	var nq0: int = t.fisica.palline.size()
	if parte_drain >= 0:
		st._chiamata(parte_drain, "CreateBall", 2, [])
		for i in 3:
			await get_tree().physics_frame
		var nq1: int = t.fisica.palline.size()
		var ng1: int = t.palline.size()
		st._chiamata(parte_drain, "DestroyBall", 2, [])
		for i in 3:
			await get_tree().physics_frame
		_prova("buca Drain: CreateBall porta le palline da %d a %d (gioco %d), DestroyBall le riporta a %d (gioco %d)" % [
			nq0, nq1, ng1, t.fisica.palline.size(), t.palline.size()],
			nq1 == nq0 + 1 and ng1 == nq1 and t.fisica.palline.size() == nq0 and t.palline.size() == nq0,
			"fisica %d → %d → %d, gioco %d → %d → %d" % [nq0, nq1, t.fisica.palline.size(), nq0, ng1, t.palline.size()])
	else:
		_prova("buca Drain nel pack (per la prova CreateBall/DestroyBall)", false, str(parte_drain))
	rg = st.rapporto()
	_prova("fine prova: %d errori_script, %d errori" % [int(rg.get("errori_script", 0)), (rg["errori"] as Array).size()],
		int(rg.get("errori_script", 0)) == 0 and (rg["errori"] as Array).is_empty(), str((rg["errori"] as Array).slice(0, 5)))
	m.queue_free()
	await get_tree().process_frame
	_fine()


func _fine() -> void:
	print("==== GIOCO CON SCRIPT VERO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
