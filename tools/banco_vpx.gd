# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## BANCO DEL MOTORE VPX IN GODOT (0.36-dev, 28/11/2026, D-031): rigioca nel motore riscritto (motore_vpx/) gli stessi
## tiri giocati da VPX (misura2d.json) e dice quanto la pallina si discosta, punto per punto.
## Uso: godot --headless --path PE2D_SOSPESO_editor_con_toppe res://tools/banco_vpx.tscn -- --cottura=CARTELLA --misura=FILE [--pack=PERCORSO|nessuno] [--solo=nome] [--seme=N] [--senza_pause] [--script_vpx=CARTELLA[,ALTRA]]
## Senza --pack il pack (script.vbs + parts/) si cerca da solo col contenuto della cottura (TrovaPack.cerca); --pack=nessuno lo spegne.
## Solo i tiri della pallina che non dipendono dallo script (rotola, bumper, fionde, rampe) e non le palette (prossimo passo).
## S2c1b: con --script_vpx=CARTELLA accende lo script vero del pack (ScriptTavoloVPX + PonteScriptFisica) e fa scattare i
## timer come VUPIICS (FireTimers(0) prima di ogni ms di fisica): senza l'opzione il banco fa esattamente quello di prima.
## E12c: i fotogrammi di VUPIICS (Player::PrepareFrame: animazioni di bersagli, bumper e sensori una volta per fotogramma
## a 60,02 fps) ci sono sempre. BANCO_FASE_FOTOGRAMMA=ms sposta la fase del primo fotogramma (diagnosi: in VUPIICS i
## fotogrammi seguono l'orologio vero; 0 = dall'avvio).

const CercaPack := preload("res://addons/themelooh_pinball_studio/motore_vpx/trova_pack.gd")
const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
const PonteScriptFisica := preload("res://addons/themelooh_pinball_studio/motore_vpx/ponte_script_fisica.gd")

# BANCO_CASO=1: quanti numeri del caso (mwc64x) consuma il NOSTRO motore a ogni ms, contro quanti ne consuma VUPIICS
var banco_caso := false
var caso_uguali := 0
var caso_diversi := 0
var caso_primo := -1
var rnd_vpx := {}          # 17/12: stato di Rnd (VBScript) di VPX all'inizio di ogni ms del tiro (misure con «rnd»)
var rnd_diversi := 0

# S2c1b: script vero del pack (null se --script_vpx non è dato) e ponte con la fisica
var script_tavolo = null
var ponte = null

# S2c2b1c: --traccia stampa per ogni ms posizione/velocità, eventi e COMANDI dello script ricevuti; --traccia_da=N /
# --traccia_a=M limitano ai ms del tiro (nessuna stampa senza l'opzione).
var traccia := false
var traccia_da := -1
var traccia_a := -1
var _traccia_in_passo := false
var _traccia_buf: Array = []

func _arg(nome: String, pred := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + nome + "="):
			return a.substr(nome.length() + 3)
	return pred

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	banco_caso = OS.has_environment("BANCO_CASO")
	# E12c: fase del primo fotogramma in ms (diagnosi: in VUPIICS i fotogrammi seguono l'orologio vero; 0 = dall'avvio)
	if OS.has_environment("BANCO_FASE_FOTOGRAMMA"):
		_prossimo_fotogramma = float(OS.get_environment("BANCO_FASE_FOTOGRAMMA"))
	traccia = OS.get_cmdline_user_args().has("--traccia") or _arg("traccia") != ""
	traccia_da = int(_arg("traccia_da", "-1"))
	traccia_a = int(_arg("traccia_a", "-1"))
	var r := CaricaVPX.da_file(_arg("cottura").path_join("editor2d.json"), int(_arg("seme", "0")))
	var f: FisicaVPX = r["fisica"]
	if f == null:
		print("ERRORE ", r.get("errore", ""))
		get_tree().quit(1)
		return
	if f.mondo != null and _arg("seme") != "":
		f.mondo.imposta_seme(int(_arg("seme")))   # stato del caso di VPX (mwc64x) nel motore C++
	if f.mondo != null:
		print("MOTORE C++ COMPLETO (MotoreVPX, classi originali di VPX): sì, %d forme fisse" % f.mondo.quanti())
	else:
		print("MOTORE C++ COMPLETO: no (%s) | PARTE C++ dei soli test d'urto: %s (%d forme)" % [f.perche_gdscript, "sì" if f.nativo != null else "no", f._nat_urti.size()])
	print("MOTORE VPX: %d oggetti d'urto, saltati %s, profilo %s, caricato in %d ms" % [r["oggetti"], r["saltati"], "10.9" if f.profilo == 1 else "10.8", Time.get_ticks_msec() - t0])
	var pack := _arg("pack")
	if pack == "nessuno":
		pack = ""
		print("PACK: nessuno (chiesto con --pack=nessuno)")
	elif pack != "":
		print("PACK: dato a mano")
	else:
		var tp := CercaPack.cerca(_arg("cottura"))
		pack = tp["percorso"]
		if pack != "":
			print("PACK: %s (trovato da solo, %d/%d pezzi)" % [pack, tp["coperti"], tp["totale"]])
		else:
			print("PACK: nessuno (%s)" % tp["motivo"])
	# S2c1b: --script_vpx=CARTELLA accende lo script vero del pack (come tools/prova_script_tavolo.gd)
	var cartelle_sx := _arg("script_vpx")
	var sv := ScriptVPX.analizza(pack)
	if cartelle_sx == "":
		f.limiti_velocita = sv["limiti_velocita"]
		f.imposta_regole_pezzi(sv["regole_pezzi"])
		print("SCRIPT: limiti ", sv["limiti_velocita"], " | regole dei pezzi ", sv["regole_pezzi"].size())
	else:
		# S2c2b1: con lo script vero acceso le regole vecchie ricavate dallo script NON si applicano.
		print("SCRIPT: regole vecchie NON applicate (script vero acceso): limiti %d, regole dei pezzi %d" % [(sv["limiti_velocita"] as Array).size(), (sv["regole_pezzi"] as Array).size()])
		_accendi_script(f, pack, cartelle_sx)
	var mis = JSON.parse_string(FileAccess.get_file_as_string(_arg("misura")))
	var solo := _arg("solo")
	var info_p: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(_arg("cottura").path_join("editor2d.json"))) as Dictionary).get("pallina", {})
	var r_p := float(info_p.get("raggio", 25.0))
	var m_p := 1.0               # i tiri di misura di VPX usano palline di massa 1 (Export2D, modo misura)
	var somma := 0.0
	var n_tiri := 0
	# 29/11: stesso orologio di VPX (modo misura, Export2D.cpp MeasureStep): i tiri sono giocati UNO DOPO L'ALTRO nella
	# stessa partita, il primo ad «attesa_ms» (4000), poi ognuno dura «durata_ms» e il successivo parte «pausa_ms» dopo la
	# fine (fine + pausa, senza ms in più). La pausa è quella scritta nei tiri da misura_2d.py: 600 ms (il banco usava 400 + 1
	# per errore: sfasava il timer da 10 ms del limitatore dello script). Dal 29/11 sera misura_2d.py la copia nel file di
	# misura; i file più vecchi non l'hanno e hanno tutti 600. Il motore avanza senza pallina fino all'inizio di ogni tiro:
	# pezzi e timer hanno lo stesso tempo di VPX. ACCESO DI SERIE dal 29/11 sera (--senza_pause = vecchio modo, tiri
	# attaccati). Le medie dipendono dal SEME del caso (--seme=N): si confrontano solo a pari stato del caso; quello vero di
	# VPX a ogni ms del tiro («caso» nella misura) arriva col punto C e il banco lo usa quando c'è
	var durate := {}
	for t in mis.get("tiri", []):
		durate[str(t.get("nome", ""))] = int(t.get("durata_ms", 1000))
	# S2c2b2b: Export2D::MeasureStep scrive nel file di misura solo «prove» (Export2D.cpp 8247, 8362): quando manca
	# l'elenco «tiri» (misure registrate col solo spec, es. misura2d_magneti.json) la durata del tiro è quella dello
	# spec, cioè el >= durata_ms (8353), e l'ultimo campione è a el = durata (campiona prima di chiudere, 8351-8361).
	# Senza questo il banco usava 1000 ms e accorciava le pause fra i tiri rispetto a VPX.
	for p in mis["prove"]:
		var nome_p := str(p.get("nome", ""))
		if not durate.has(nome_p):
			var cam_p: Array = p.get("campioni", [])
			if cam_p.size() > 0:
				durate[nome_p] = int((cam_p[cam_p.size() - 1] as Array)[0])
	var orologio_vpx := int(mis.get("attesa_ms", 4000))
	var pausa_vpx := int(mis.get("pausa_ms", 600))
	var pause := _arg("senza_pause") == ""
	# S2c2b1d: con lo script vero il banco tratta le palline come il registratore di VPX (Export2D.cpp MeasureStep
	# 8274-8366): le palline create dallo script (in Table1_Init) RESTANO nel mondo per tutti i tiri; a ogni tiro si
	# crea solo la pallina della prova e alla fine si toglie SOLO quella (riga 8358 g_pplayer->DestroyBall(s_misBall)).
	# Senza script il banco resta quello di sempre (svuota f.palline a ogni tiro) e con --solo salta le pause.
	var con_script := script_tavolo != null
	for p in mis["prove"]:
		var nome := str(p["nome"])
		var inizio_vpx := orologio_vpx
		orologio_vpx += durate.get(nome, 1000) + pausa_vpx
		# S2c2b1e: VPX Export2D::MeasureStep crea/distrugge la pallina DOPO il ciclo fisico del ms con now = m_time_msec
		# (Export2D.cpp 8274-8302, 8303-8366): la pallina del tiro fa il suo primo passo al ms con m_time_msec =
		# attesa + 1. Il banco la crea fra un passo e l'altro: per avere lo stesso orologio del motore (timer dello
		# script e limitatore) si arriva a inizio_vpx + 1 ms prima di crearla.
		if pause:
			if not con_script:
				f.palline.clear()
			var manca := inizio_vpx + 1 - f.tempo_ms
			if manca > 0:
				_avanza_pausa(f, manca)
		if solo != "" and not nome.contains(solo):
			continue
		if str(p.get("tipo", "")) == "paletta":
			_prova_paletta(f, p)
			continue
		if not str(p.get("tipo", "")) in ["palla", "kicker"] or (nome.begins_with("magnete:") and script_tavolo == null): # S2c2b2: con lo script vero i magneti li fa core.vbs come in VPX (il riferimento è registrato con lo script)
			continue
		if solo != "" and not nome.contains(solo):
			continue
		var cam: Array = p["campioni"]
		caso_uguali = 0
		caso_diversi = 0
		caso_primo = -1
		# stato del caso di VPX prima di ogni ms del tiro (misure dal 29/11 sera): stesse scelte casuali di VPX nel motore C++
		var caso := {}
		for q in p.get("caso", []):
			caso[int(q[0])] = (int(q[1]) << 32) | int(q[2])
		_leggi_rnd(p)
		var fine_ms := int(p.get("tolta_dallo_script_ms", 1 << 30))
		var c0: Array = cam[0]
		if not con_script:
			f.palline.clear()
		f.eventi.clear()
		var bk = null              # buca: pallina creata nella buca e calciata come lo script in VPX (CreateBall + Kick)
		var spec_k := {}
		var b
		if str(p.get("tipo", "")) == "kicker":
			for t in mis.get("tiri", []):
				if str(t.get("nome", "")) == nome:
					spec_k = t
			bk = f.buca(str(spec_k.get("kicker", nome.split(":")[1])))
			if bk == null:
				print("%-22s buca non trovata nel motore" % nome)
				continue
			bk.palla_presa = null
			b = bk.crea_pallina(25.0, m_p)
		else:
			b = f.nuova_pallina(Vector3(c0[1], c0[2], c0[3]), Vector3(c0[4], c0[5], 0.0), r_p, m_p)
		# spinner/cancelletto del tiro: parte dallo stato che aveva in VPX (gira ancora dal tiro prima)
		var pz = null
		for k in ["spinner:", "cancello:"]:
			if nome.begins_with(k):
				pz = f.pezzo(nome.split(":")[1])
		if pz and c0.size() > 7:
			pz.angle = deg_to_rad(float(c0[6]))
			pz.anglespeed = deg_to_rad(float(c0[7]))
		var bz = null              # bersaglio del tiro: parte in piedi come in VPX
		if nome.begins_with("bersaglio:"):
			bz = f.bersaglio(nome.split(":")[1])
			if bz:
				bz.is_dropped = false
				bz.offset = 0.0
				bz.move_animation = false
				bz.hit_event = false
				f.sincronizza_parte(bz.parte)
		var giu_vpx := -1
		var giu_nostro := -1
		var ml = null              # molla del tiro: si tira e si lascia come lo script in VPX
		if nome.begins_with("molla:"):
			for m in f.molle:
				if m.parte == nome.split(":")[1]:
					ml = m
			if ml:
				# 17/12: come spinner e cancelletti, la molla parte dallo stato che aveva in VPX al ms 0 del tiro (colonne
				# 6-7: posizione e velocità della punta): in VPX non è ferma, si sta ancora fermando dal tiro di prima
				# (pausa di 600 ms). Prima il banco la rimetteva a riposo con velocità 0 e i tiri si staccavano da VPX.
				ml.pos = float(c0[6]) if c0.size() > 7 else ml.frame_end + ml.rest_pos * ml.frame_len
				ml.speed = float(c0[7]) if c0.size() > 7 else 0.0
				ml.pull_force = 0.0
				ml.fire_timer = 0
				ml.set_objects(ml.pos)
		var err_molla := 0.0
		var err_ang := 0.0
		var giri_vpx := 0.0
		var giri_nostri := 0.0
		var ang_prec_vpx := float(c0[6]) if pz and c0.size() > 7 else 0.0
		var ang_prec: float = pz.angle if pz else 0.0
		var pt = null              # tiro: la paletta si preme e si lascia come in VPX
		if nome.begins_with("tiro:"):
			pt = f.paletta(nome.substr(5))
			_riposo(pt)
		var ms := 0
		var err := 0.0
		var err_max := 0.0
		var nerr := 0
		var t1 := Time.get_ticks_usec()
		var stacco1 := -1   # 29/11: primo ms in cui la nostra pallina è a più di 1 / 5 VPU da quella di VPX
		var stacco5 := -1
		var ultimo: Array = c0
		if OS.has_environment("TRACCIA_URTI"):
			print("INIZIO TIRO ms ", f.tempo_ms)
		for c in cam:
			var cms := int(c[0])
			if cms > fine_ms or (c as Array).size() < 4:
				break
			if ml and cms > ms:
				for _q in cms - ms:
					var tt := ms + 1
					if tt == int(p.get("tirato_ms", -2)) + 1:   # come le palette: lo script agisce nel passo dopo il campione
						ml.pull_back()
					if tt == int(p.get("lasciato_ms", -2)) + 1:
						ml.fire_script()
					_avanza(f, caso, ms, 1)
					ms = tt
			if bk and cms > ms:
				for _q in cms - ms:
					var tt := ms + 1
					# VPX calcia nel MeasureStep, DOPO il passo del ms «calciato_ms»: qui prima del passo successivo (29/11 sera:
					# con lo stato del caso di VPX le buche diventano identiche, prima si staccavano tutte al ms 300)
					if tt == int(p.get("calciato_ms", -2)) + int(_arg("ritardo_calcio", "1")):
						bk.kick(float(spec_k.get("angolo", 0.0)), float(spec_k.get("forza", 10.0)), float(spec_k.get("inclinazione", 0.0)))
					_avanza(f, caso, ms, 1)
					ms = tt
			if pt and cms > ms:
				for _q in cms - ms:
					var tt := ms + 1
					pt.premi(tt > int(p.get("premuto_ms", 0)) and tt <= int(p.get("lasciato_ms", 1 << 30)))
					_avanza(f, caso, ms, 1)
					ms = tt
			if cms > ms:
				if OS.has_environment("BANCO_TRACCIA"):
					print("T ", cms, " ", b.pos, " ", b.vel, " test ", f.conta_test, " us ", Time.get_ticks_usec() - t1)
				if OS.has_environment("BANCO_TRACCIA") and cms >= 76:
					for _q in cms - ms:
						_un_ms(f)
						print("  ms ", f.tempo_ms, " test ", f.conta_test, " us ", Time.get_ticks_usec() - t1, " ", b.pos)
				else:
					_avanza(f, caso, ms, cms - ms)
				ms = cms
			var d := Vector3(c[1], c[2], c[3]).distance_to(b.pos)
			if d > 1.0 and stacco1 < 0:
				stacco1 = cms
			if d > 5.0 and stacco5 < 0:
				stacco5 = cms
			if OS.has_environment("BANCO_TRACCIA") and cms >= 56 and cms <= 400 and cms % 10 == 0:
				print("  %d VPX (%.1f, %.1f, %.1f) v(%.2f, %.2f) | nostro (%.1f, %.1f, %.1f) v(%.2f, %.2f)%s" % [cms, c[1], c[2], c[3], c[4], c[5], b.pos.x, b.pos.y, b.pos.z, b.vel.x, b.vel.y, (" ang VPX %.1f nostro %.1f" % [c[6], rad_to_deg(pt.angle_cur)]) if pt and c.size() > 6 else ""])
			if OS.has_environment("BANCO_ANGOLO") and pt and c.size() > 6 and cms >= int(OS.get_environment("BANCO_ANGOLO")):
				print("  MS %d ang VPX %.8f v %.8f | nostro %.8f v %.8f | palla VPX (%.8f, %.8f, %.8f) v (%.8f, %.8f) | nostra (%.8f, %.8f, %.8f) v (%.8f, %.8f)" % [
					cms, c[6], c[7], _gradi_vpx(pt.angle_cur), _gradi_vpx(pt.angle_speed),
					c[1], c[2], c[3], c[4], c[5], b.pos.x, b.pos.y, b.pos.z, b.vel.x, b.vel.y])
			if bz and c.size() > 7:
				if giu_vpx < 0 and int(c[6]) == 1:
					giu_vpx = cms
				if giu_nostro < 0 and bz.is_dropped:
					giu_nostro = cms
			if ml and c.size() > 7:
				err_molla += absf(float(c[6]) - ml.pos)
				if OS.has_environment("BANCO_PEZZO") and cms % 10 == 0:
					print("  %d VPX molla %.2f v %.3f | nostra %.2f v %.3f | VPX palla (%.1f, %.1f) nostra (%.1f, %.1f)" % [cms, c[6], c[7], ml.pos, ml.speed, c[1], c[2], b.pos.x, b.pos.y])
			if pz and c.size() > 7:
				var av := float(c[6])
				var an := rad_to_deg(pz.angle)
				err_ang += absf(wrapf(av - an, -180.0, 180.0))
				if OS.has_environment("BANCO_PEZZO") and cms % 4 == 0 and cms < 900:
					print("  %d VPX %.2f° v %.3f | nostro %.2f° v %.3f | pallina %s" % [cms, av, float(c[7]), an, rad_to_deg(pz.anglespeed), b.pos])
				# giri dello spinner: somma degli spostamenti d'angolo (la lamina gira anche più volte)
				giri_vpx += absf(wrapf(av - ang_prec_vpx, -180.0, 180.0)) / 360.0
				giri_nostri += absf(wrapf(an - rad_to_deg(ang_prec), -180.0, 180.0)) / 360.0
				ang_prec_vpx = av
				ang_prec = pz.angle
			err += d
			err_max = maxf(err_max, d)
			nerr += 1
			ultimo = c
		# 17/12: VPX gioca anche il ms in cui lo script toglie la pallina (tolta_dallo_script_ms: il MeasureStep di quel
		# ms la trova sparita, Export2D.cpp), ma non ha più campioni da quel ms: il ciclo qui sopra si fermava all'ultimo
		# campione e il banco toglieva la pallina un ms prima dello script. Lo script allora non vedeva la pallina entrare
		# nella buca (niente pallina rilanciata dallo script e una pallina in meno nei tiri dopo). Ora si gioca fino a quel ms
		# con le palette ancora come nel tiro, e si controlla che anche il NOSTRO script abbia tolto la pallina.
		var tolta_script := ""
		if p.has("tolta_dallo_script_ms") and ms < fine_ms:
			if pt:
				for _q in fine_ms - ms:
					var tt2 := ms + 1
					pt.premi(tt2 > int(p.get("premuto_ms", 0)) and tt2 <= int(p.get("lasciato_ms", 1 << 30)))
					_avanza(f, caso, ms, 1)
					ms = tt2
			else:
				_avanza(f, caso, ms, fine_ms - ms)
				ms = fine_ms
			tolta_script = "tolta dallo script come in VPX" if not b in f.palline else "NON tolta dal nostro script (VPX la toglie al ms %d)" % fine_ms
			# 17/12: in VUPIICS, tolta la pallina dallo script, il tiro continua fino a durata_ms (Export2D.cpp 8392-8450):
			# la paletta segue premi_ms/lascia_ms e si lascia solo a el >= durata_ms (riga 8441), non a tolta_dallo_script_ms.
			if pt:
				var durata_fine := int(durate.get(nome, 1000))
				for _q in durata_fine - ms:
					var tt3 := ms + 1
					pt.premi(tt3 > int(p.get("premuto_ms", 0)) and tt3 <= int(p.get("lasciato_ms", 1 << 30)))
					_avanza(f, caso, ms, 1)
					ms = tt3
		# A fine tiro la paletta si LASCIA sempre: la pallina tolta dallo script (tolta_dallo_script_ms) esce dal ciclo
		# qui sopra con pt ancora premuto, e premuta resterebbe nei tiri dopo. In VUPIICS: Export2D.cpp riga 8356.
		if pt:
			pt.premi(false)
		# S2c2b1d: con lo script vero si toglie SOLO la pallina della prova (Export2D.cpp riga 8358), come VPX: le
		# palline create dallo script restano nel mondo. (La pallina tolta dallo script non c'è più: erase è innocuo.)
		if con_script:
			f.togli_pallina(b)
		var us := Time.get_ticks_usec() - t1
		var medio := err / maxf(1, nerr)
		somma += medio
		n_tiri += 1
		var ev := {}
		for e in f.eventi:
			ev[e[0] + ":" + e[1]] = int(ev.get(e[0] + ":" + e[1], 0)) + 1
		print("%-22s %4d ms | scarto medio %6.1f VPU (%5.1f mm), max %6.1f | fine VPX (%.0f, %.0f, %.0f) nostro (%.0f, %.0f, %.0f) | %.2f ms di calcolo per ms | eventi %s" % [
			nome, ms, medio, medio / 1.8527, err_max, ultimo[1], ultimo[2], ultimo[3], b.pos.x, b.pos.y, b.pos.z, us / 1000.0 / maxf(1, ms), ev])
		if tolta_script != "":
			print("    pallina: " + tolta_script)
		if not caso.is_empty():
			print("    caso di VPX: rimesso a ogni ms (%d valori)%s" % [caso.size(), "" if f.mondo != null else " NON usato: motore GDScript"])
		if banco_caso:
			print("    caso per ms: uguali %d / diversi %d, primo ms diverso %s" % [caso_uguali, caso_diversi, str(caso_primo) if caso_primo >= 0 else "nessuno"])
		print("    stacco da VPX: oltre 1 VPU al ms %s, oltre 5 VPU al ms %s" % [str(stacco1) if stacco1 >= 0 else "mai", str(stacco5) if stacco5 >= 0 else "mai"])
		if bz:
			print("    bersaglio %s: abbattuto VPX %s nostro %s" % [bz.parte, ("al ms %d" % giu_vpx) if giu_vpx >= 0 else "no", ("al ms %d" % giu_nostro) if giu_nostro >= 0 else "no"])
		if ml:
			print("    molla %s: posizione della punta, scarto medio %.2f VPU" % [ml.parte, err_molla / maxf(1, nerr)])
		if pz:
			print("    pezzo %s: angolo, scarto medio %.1f° | giri VPX %.2f nostri %.2f" % [pz.parte, err_ang / maxf(1, nerr), giri_vpx, giri_nostri])
	print("MEDIA DEI TIRI: %.1f VPU (%.1f mm) su %d tiri" % [somma / maxf(1, n_tiri), somma / maxf(1, n_tiri) / 1.8527, n_tiri])
	if script_tavolo != null:
		_stampa_script()
	get_tree().quit()

## Avanza di n ms dal ms «da_ms» del tiro; se la misura ha lo stato del caso di VPX, lo rimette prima di ogni ms.
## Con lo script acceso (--script_vpx) si avanza sempre 1 ms alla volta con i timer prima di ognuno (S2c1b).
func _avanza(f: FisicaVPX, caso: Dictionary, da_ms: int, n: int) -> void:
	if script_tavolo == null and (caso.is_empty() or f.mondo == null) and not traccia:
		if f.mondo == null:
			f.avanza_ms(n)
			return
		# G2c/E12c: i fotogrammi di VUPIICS (Player::PrepareFrame) ci sono anche senza script: bersagli, bumper e
		# sensori si animano una volta per fotogramma (60,02 fps), non a ogni ms. Si spezza il blocco al fotogramma.
		var fatto := 0
		while fatto < n:
			var al := int(ceil(_prossimo_fotogramma)) - int(f.tempo_ms)
			if al < 1:
				al = 1
			var quanti := mini(n - fatto, al)
			f.avanza_ms(quanti)
			fatto += quanti
			_fotogramma(f)
		return
	for k in n:
		_passo(f, caso, da_ms + k + 1)

## Un passo di fisica di 1 ms: con lo script acceso PRIMA scattano i timer, poi (se c'è) si rimette lo stato del caso
## di VPX e si simula il ms. In VUPIICS (PhysicsEngine.cpp 577-584) FireTimers(0) viene prima di MeasureBeforeCycle.
## P1e-c: con PinMAME (script che usa VPinMAME.Controller) il banco avanza a tempo vero: 1 ms di gioco = 1 ms di
## orologio, come VUPIICS in modalita' misura (FramePacingGameLoop "run at real time speed since the PinMAME controller
## does so and requires", player.cpp:2649-2650; la misura non salta il tempo, PhysicsEngine.cpp:556-557).
## Senza PinMAME (i tavoli senza ROM) resta veloce come prima.
var _pace_t0 := 0
var _pace_ms0 := 0
## S5 (18/12/2026): fotogrammi come la misura di VUPIICS («Synchronization mode: 3 with maximum FPS: 60.02» nel suo
## registro): dopo la fisica di ogni fotogramma FireTimers(-2) (player.cpp 2483), poi il fotogramma nuovo FireTimers(-1)
## (player.cpp 2781). Il punto esatto dei fotogrammi rispetto ai ms di fisica in VUPIICS dipende dall'orologio vero.
const MS_FOTOGRAMMA := 1000.0 / 60.02
var _prossimo_fotogramma := 0.0
## G2c (18/12/2026): ms di gioco dell'ultimo anima_fotogramma (come VUPIICS Player::PrepareFrame: m_time_msec -
## m_last_frame_time_msec, core/player.cpp 2770-2777).
var _anima_ms := 0
func _fotogramma(f: FisicaVPX) -> void:
	if float(f.tempo_ms) < _prossimo_fotogramma:
		return
	while _prossimo_fotogramma <= float(f.tempo_ms):
		_prossimo_fotogramma += MS_FOTOGRAMMA
	if script_tavolo != null:
		script_tavolo.scatta_timer_fotogramma(-2)
	# G2c/E12c: animazioni di bumper, sensori e bersagli, UNA volta per fotogramma, dopo -2 e prima di -1 (player.cpp
	# 2483, 2773-2781); ci sono anche senza script (VUPIICS Player::PrepareFrame gira sempre)
	var ms_anima := int(f.tempo_ms) - _anima_ms
	_anima_ms = int(f.tempo_ms)
	if f.mondo != null and ms_anima > 0:
		f.mondo.anima_fotogramma(float(ms_anima))
	if script_tavolo != null:
		script_tavolo.scatta_timer_fotogramma(-1)
func _attesa_tempo_vero(f: FisicaVPX) -> void:
	if script_tavolo == null or not script_tavolo.usa_pinmame():
		return
	if _pace_t0 == 0:
		_pace_t0 = Time.get_ticks_usec()
		_pace_ms0 = f.tempo_ms
	var target := _pace_t0 + (f.tempo_ms - _pace_ms0) * 1000
	var ora := Time.get_ticks_usec()
	while ora < target:
		var resta := target - ora
		if resta > 2000:
			OS.delay_usec(resta - 1000)
		else:
			OS.delay_usec(resta)
		ora = Time.get_ticks_usec()


func _un_ms(f: FisicaVPX) -> void:
	_attesa_tempo_vero(f)
	var el := f.tempo_ms + 1
	var mostra := traccia and (traccia_da < 0 or el >= traccia_da) and (traccia_a < 0 or el <= traccia_a)
	var eventi_prima := f.eventi.size()
	_traccia_buf.clear()
	_traccia_in_passo = true
	if script_tavolo != null:
		script_tavolo.scatta_timer(f.tempo_ms)
	f.avanza_ms(1)
	_fotogramma(f)
	_traccia_in_passo = false
	if mostra:
		_stampa_traccia_ms(f, el, eventi_prima)
	_traccia_buf.clear()

## Avanza la pausa fra un tiro e l'altro (senza pallina): con lo script acceso 1 ms alla volta con i timer.
func _avanza_pausa(f: FisicaVPX, n: int) -> void:
	if script_tavolo == null:
		_avanza(f, {}, 0, n)      # con i fotogrammi, come il resto del banco (vedi _avanza)
		return
	for _k in n:
		_un_ms(f)

## 17/12: stato di Rnd (VBScript) di VPX per ogni ms del tiro, se la misura lo ha (VUPIICS dal 17/12)
func _leggi_rnd(p: Dictionary) -> void:
	rnd_vpx.clear()
	for q in p.get("rnd", []):
		rnd_vpx[int(q[0])] = int(q[1])


## Un ms con lo stato del caso di VPX; con BANCO_CASO=1 conta i numeri mwc64x nostri e di VUPIICS
func _passo(f: FisicaVPX, caso: Dictionary, el: int) -> void:
	var mostra := traccia and (traccia_da < 0 or el >= traccia_da) and (traccia_a < 0 or el <= traccia_a)
	var eventi_prima := f.eventi.size()
	_traccia_buf.clear()
	_traccia_in_passo = true
	# 17/12: stato di Rnd dello script come in VPX all'inizio del ms, prima dei timer (Export2D MeasureBeforeTimers)
	if script_tavolo != null and rnd_vpx.has(el):
		if banco_caso and rnd_vpx.has(el - 1):
			var nostro: int = script_tavolo.stato_rnd()
			if nostro != int(rnd_vpx[el]):
				rnd_diversi += 1
				print("  RND ms %d nostro %d vupiics %d" % [el, nostro, int(rnd_vpx[el])])
		script_tavolo.imposta_rnd(int(rnd_vpx[el]))
	if script_tavolo != null:
		script_tavolo.scatta_timer(f.tempo_ms)
	if f.mondo != null and caso.has(el):
		f.mondo.imposta_seme(caso[el])
	if not banco_caso or f.mondo == null:
		f.avanza_ms(1)
	else:
		var prima: int = f.mondo.stato_seme()
		f.avanza_ms(1)
		var dopo: int = f.mondo.stato_seme()
		var nostri := _conta_mwc(prima, dopo)
		var vpx := -1
		if caso.has(el) and caso.has(el + 1):
			vpx = _conta_mwc(caso[el], caso[el + 1])
		print("  CASO ms %d nostro %d vupiics %d" % [el, nostri, vpx])
		if vpx >= 0:
			if nostri == vpx:
				caso_uguali += 1
			else:
				caso_diversi += 1
				if caso_primo < 0:
					caso_primo = el
	_fotogramma(f)
	_traccia_in_passo = false
	if mostra:
		_stampa_traccia_ms(f, el, eventi_prima)
	_traccia_buf.clear()

## S2c2b1c: riga di traccia di un ms (solo con --traccia): palline (posizione, velocità), eventi del ms, comandi dello script.
func _stampa_traccia_ms(f: FisicaVPX, el: int, eventi_prima: int) -> void:
	var pall := ""
	for pk in f.palline:
		pall += " | palla#%d (%.4f, %.4f, %.4f) v (%.4f, %.4f, %.4f) w (%.4f, %.4f, %.4f) m %.4f r %.2f%s" % [int(pk.id), pk.pos.x, pk.pos.y, pk.pos.z, pk.vel.x, pk.vel.y, pk.vel.z, pk.angmom.x, pk.angmom.y, pk.angmom.z, pk.mass, pk.radius, " presa" if pk.locked_in_kicker else ""]
	if not f.palette.is_empty():
		for pv in f.palette:
			pall += " | pal %s %.4f° v %.4f" % [str(pv.parte), rad_to_deg(pv.angle_cur), rad_to_deg(pv.angle_speed)]
	var tp := _arg("traccia_pezzo")   # 17/12: stato di uno spinner/cancelletto nella traccia (--traccia_pezzo=NOME)
	if tp != "":
		var pzt = f.pezzo(tp)
		if pzt and f.mondo:   # col motore C++ lo stato vero sta nel mondo: si rilegge da lì
			for e in f._mobili_mondo:
				if e[0] == pzt:
					var r: PackedFloat32Array = f.mondo.stato_mobile(e[1])
					if r.size() >= 2:
						pall += " | pezzo %s ang %.5f° v %.6f" % [tp, rad_to_deg(r[0]), rad_to_deg(r[1])]
		elif pzt:
			pall += " | pezzo %s ang %.5f° v %.6f" % [tp, rad_to_deg(pzt.angle), rad_to_deg(pzt.anglespeed)]
	for mo in f.molle:   # 17/12: molla (posizione e velocità della punta), come le colonne 6-7 dei campioni VPX
		pall += " | molla %s pos %.5f v %.6f" % [str(mo.parte), mo.pos, mo.speed]
	var ev: Array = []
	for i in range(eventi_prima, f.eventi.size()):
		var e = f.eventi[i]
		ev.append("%s:%s" % [str(e[0]), str(e[1])])
	print("TRACCIA ms %d (t=%d)%s | eventi %s" % [el, f.tempo_ms, pall, str(ev)])
	for c in _traccia_buf:
		print("    CMD %s" % str(c))

## S2c2b1c: riceve da ScriptTavoloVPX ogni chiamata dello script (nome pezzo, tipo, membro, modo, argomenti, risposta).
func _traccia_comando(nome: String, tipo: String, membro: String, modo: int, args: Array, r: Array) -> void:
	var testo := ""
	var val = args[0] if args.size() > 0 else null
	match modo:
		0:
			testo = "%s[%s].%s letto -> %s" % [nome, tipo, membro, _fmt_traccia(r[1] if r.size() > 1 else null)]
		1:
			testo = "%s[%s].%s = %s" % [nome, tipo, membro, _fmt_traccia(val)]
		2:
			var aa: Array = []
			for a in args:
				aa.append(_fmt_traccia(a))
			testo = "%s[%s].%s(%s) -> %s" % [nome, tipo, membro, ", ".join(aa), _fmt_traccia(r[1] if r.size() > 1 else (r[0] if r.size() > 0 else null))]
		_:
			testo = "%s[%s].%s modo %d args %s -> %s" % [nome, tipo, membro, modo, str(args), str(r)]
	if _traccia_in_passo:
		_traccia_buf.append(testo)
	else:
		print("TRACCIA avvio | CMD %s" % testo)

func _fmt_traccia(v) -> String:
	if v == null:
		return "null"
	if v is Dictionary and (v as Dictionary).has("parte"):
		return "{parte:%s}" % str((v as Dictionary)["parte"])
	return str(v)

## Quante chiamate di mwc64x portano lo stato «da» in «a» (limite 500; -1 se non ci arriva)
func _conta_mwc(da: int, a: int) -> int:
	var s := da
	for i in 501:
		if s == a:
			return i
		if i == 500:
			break
		var c := (s >> 32) & 0xffffffff
		var x := s & 0xffffffff
		s = x * 4294883355 + c
	return -1

## RADTOANG di VPX in virgola singola (def_fisica.h: x * (float)(180.0/M_PI)), per confrontare i gradi esatti
func _gradi_vpx(rad: float) -> float:
	var c2 := PackedFloat32Array([180.0 / PI])[0]
	var r := PackedFloat32Array([rad])[0]
	return PackedFloat32Array([r * c2])[0]

func _riposo(pt) -> void:
	if pt == null:
		return
	pt.premi(false)
	pt.angle_cur = pt.angle_start
	pt.angle_speed = 0.0
	pt.angular_momentum = 0.0
	pt.cur_torque = 0.0

## Alzata a vuoto della paletta: angolo (gradi) nel tempo, VPX contro nostro
func _prova_paletta(f: FisicaVPX, p: Dictionary) -> void:
	var nome := str(p["nome"])
	var pt = f.paletta(nome.substr(8))
	if pt == null:
		print("%-22s paletta non trovata" % nome)
		return
	# S2c2b1d: con lo script vero le palline dello script restano nel mondo anche durante le alzate a vuoto (in VPX
	# MeasureStep non tocca nessuna pallina nei tiri di tipo «paletta», Export2D.cpp 8274-8302).
	if script_tavolo == null:
		f.palline.clear()
	_riposo(pt)
	caso_uguali = 0
	caso_diversi = 0
	caso_primo = -1
	var caso := {}
	if banco_caso:
		for q in p.get("caso", []):
			caso[int(q[0])] = (int(q[1]) << 32) | int(q[2])
	_leggi_rnd(p)
	var ms := 0
	var err := 0.0
	var err_max := 0.0
	var n := 0
	var t_su_vpx := -1
	var t_su_noi := -1
	var fine := deg_to_rad(float(p["angolo_fine"]))
	for c in p["campioni"]:
		var cms := int(c[0])
		while ms < cms:
			ms += 1
			pt.premi(ms > int(p["premuto_ms"]) and ms <= int(p["lasciato_ms"]))
			_passo(f, caso, ms)
		var a := rad_to_deg(pt.angle_cur)
		if OS.has_environment("BANCO_PAL_ESATTO") and cms >= int(OS.get_environment("BANCO_PAL_ESATTO")):
			print("  PAL MS %d VPX ang %.8f v %.8f | nostro %.8f v %.8f" % [cms, float(c[1]), float(c[2]), _gradi_vpx(pt.angle_cur), _gradi_vpx(pt.angle_speed)])
		var d := absf(float(c[1]) - a)
		err += d
		err_max = maxf(err_max, d)
		n += 1
		if t_su_vpx < 0 and absf(float(c[1]) - float(p["angolo_fine"])) < 0.5:
			t_su_vpx = cms
		if t_su_noi < 0 and absf(pt.angle_cur - fine) < deg_to_rad(0.5):
			t_su_noi = cms
	print("%-22s angolo: scarto medio %.2f°, max %.2f° | arriva su: VPX %d ms, nostro %d ms" % [nome, err / maxf(1, n), err_max, t_su_vpx - int(p["premuto_ms"]), t_su_noi - int(p["premuto_ms"])])
	if banco_caso:
		print("    caso per ms: uguali %d / diversi %d, primo ms diverso %s" % [caso_uguali, caso_diversi, str(caso_primo) if caso_primo >= 0 else "nessuno"])


## S2c1b: accende lo script vero del pack come tools/prova_script_tavolo.gd (MotoreVPX + ScriptTavoloVPX.carica/avvia)
## e lo collega alla fisica col ponte (PonteScriptFisica.collega). cartelle_txt = cartelle separate da virgola.
func _accendi_script(f: FisicaVPX, pack: String, cartelle_txt: String) -> void:
	var cartelle: Array = []
	for c in cartelle_txt.split(",", false):
		if c.strip_edges() != "":
			cartelle.append(c.strip_edges())
	print("SCRIPT TAVOLO: pack %s | script_vpx %s" % [pack if pack != "" else "(nessuno)", ", ".join(cartelle)])
	if pack == "":
		print("SCRIPT TAVOLO: ERRORE, serve --pack=... per caricare lo script del pack")
		return
	if not ClassDB.class_exists("MotoreVPX"):
		print("SCRIPT TAVOLO: ERRORE, classe nativa MotoreVPX non caricata")
		return
	var motore = ClassDB.instantiate("MotoreVPX")
	if not motore.script_carica(""):
		print("SCRIPT TAVOLO: ERRORE, libreria VBScript non caricata")
		return
	var st := ScriptTavoloVPX.new()
	if not st.carica(motore, pack, cartelle, _arg("cottura")):
		var r0: Dictionary = st.rapporto()
		print("SCRIPT TAVOLO: CARICAMENTO ERRORE: %s" % str(r0["errori"]))
		return
	# S2c2b1: la fisica si collega PRIMA di avvia(): in Table1_Init lo script crea gia' palline (CapKicker1).
	ponte = PonteScriptFisica.new()
	ponte.collega(st, f)
	if traccia:
		st.traccia = Callable(self, "_traccia_comando")
	st.orologio_di_gioco = true   # 20/12: il banco è una prova ripetibile (orologio di gioco, seme fisso)
	var avvio: bool = st.avvia()
	var r: Dictionary = st.rapporto()
	print("SCRIPT TAVOLO: avvio %s | esito %s | pezzi %d — raccolte %d — file letti %d — uscita %d — errori %d — errori_script %d — init_chiamate %d" % [
		"OK" if avvio else "ERRORE", "OK" if bool(r["ok"]) else "ERRORE",
		int(r["pezzi"]), int(r["raccolte"]), (r["file_letti"] as Array).size(),
		(r["uscita"] as Array).size(), (r["errori"] as Array).size(),
		int(r.get("errori_script", 0)), int(r.get("init_chiamate", 0))])
	script_tavolo = st
	print("SCRIPT TAVOLO: collegato alla fisica (PonteScriptFisica)")


## S2c1b: in fondo al banco, il consuntivo dello script: errori, Sub chiamate, timer scattati, uso.
func _stampa_script() -> void:
	var r: Dictionary = script_tavolo.rapporto()
	var errori: Array = r["errori"]
	print("SCRIPT TAVOLO: errori di script %d, voci di errore %d" % [int(r.get("errori_script", 0)), errori.size()])
	for i in mini(20, errori.size()):
		print("  ERRORE  %s" % str(errori[i]))
	if errori.size() > 20:
		print("  ... altri %d errori" % (errori.size() - 20))
	print("SCRIPT TAVOLO: timer scattati %d" % int(r.get("timer_scattati", 0)))
	var subs: Dictionary = r["eventi_chiamati"]
	print("SCRIPT TAVOLO: Sub chiamate: %d distinte — le 40 piu frequenti:" % subs.size())
	for voce in _top(subs, 40):
		print("  %6d  %s" % [int(voce[1]), str(voce[0])])
	var uso: Dictionary = r["uso"]
	print("SCRIPT TAVOLO: uso: %d voci distinte — le 40 piu frequenti:" % uso.size())
	for voce in _top(uso, 40):
		print("  %6d  %s" % [int(voce[1]), str(voce[0])])


## Voci di un dizionario {chiave: conteggio} ordinate per conteggio decrescente (a parità, per nome).
func _top(d: Dictionary, quanti: int) -> Array:
	var voci: Array = []
	for k in d:
		voci.append([str(k), int(d[k])])
	voci.sort_custom(func(a, b):
		if int(a[1]) != int(b[1]):
			return int(a[1]) > int(b[1])
		return str(a[0]) < str(b[0]))
	return voci.slice(0, quanti)
