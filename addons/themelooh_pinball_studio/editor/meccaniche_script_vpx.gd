# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## MECCANICHE DALLO SCRIPT DI UN TAVOLO VPX (Pinball Editor 2D v0.34, 28/11/2026).
## Alcune cose che in VPX fa lo script diventano pezzi dell'editor che le fanno da soli. Si LEGGE il testo dello script
## (nessun codice di VPX, niente eseguito):
##  - PORTE: un muro che lo script toglie quando la pallina passa su un sensore («Muro.Collidable = 0» o
##    «Muro.IsDropped = True» dentro «Sensore_Hit») e rimette altrove → porta che si apre con quel sensore e si richiude
##    col sensore che la rimette (G6-F: «chiude_con», es. «Rampopen.Collidable = 1» in «closeexit_hit») oppure da sola
##    dopo il tempo (es. il senso unico all'uscita del lancio);
##  - DECORAZIONI CHE GIRANO: un'immagine che lo script ruota in un timer («Disco.RotZ = Disco.RotZ + 1») → decorazione
##    che gira sempre.
##  - MAGNETI (v0.35, 28/11): «Set M = New cvpmMagnet» + «M.InitMagnet Sensore, forza» (anche dentro «With M»), acceso
##    con «M.MagnetOn = 1» nel «Sensore_Hit» di un sensore e spento con «M.MagnetOn = 0» nel «Timer_Timer» di un timer
##    acceso lì → campo «attira» del motore (raggio e centro del sensore, forza, acceso da quel sensore per il tempo del
##    timer). Si legge solo QUALI pezzi e QUALI numeri lo script usa: il codice dei magneti di VPX (core.vbs) non è GPL e
##    non è usato; la fisica del magnete è nostra (motore/tavolo_fisico.gd), tarata misurando VPX.
##    Accensioni non riconosciute (es. da ROM: «.Solenoid») finiscono in «magneti_da_fare», mai ignorate in silenzio.
##  - PIATTI ROTANTI (R11B, 09/12): «Set P = New cvpmTurntable» + «P.InitTurntable Sensore, velocità», con la salita e la
##    discesa della rotazione, il senso e l'accensione (MotorOn). Un'accensione nel codice di caricamento o nella Sub di
##    inizio del tavolo («…_Init») vale da subito, cioè il piatto gira sempre; dentro una Sub di un colpo vale «acceso da
##    quel sensore», con il tempo del timer che lo spegne. Diventa un campo «gira»: centro e raggio del sensore, velocità
##    massima, salita, discesa e senso come nello script. Ciò che non si riconosce (solenoide, nessuna accensione,
##    senso da variabile) finisce in «piatti_da_fare» e stampa una riga «MECCANICHE non agganciato piatto rotante …».
## Restituisce {"porte": n, "girano": n, "magneti": n, "magneti_da_fare": [..], "piatti": n, "piatti_da_fare": [..]} per il
## messaggio dell'importazione.
class_name MeccanicheScriptVPX

static func applica(desc: Dictionary) -> Dictionary:
	var out := {"porte": 0, "girano": 0, "magneti": 0, "magneti_da_fare": [], "piatti": 0, "piatti_da_fare": []}
	var fs := PercorsiVPX.percorso_vpx(desc, "vpx_pack").path_join("script.vbs")
	if not FileAccess.file_exists(fs):
		return out
	var re_sub := RegEx.create_from_string("^\\s*(?:private\\s+|public\\s+)?sub\\s+(\\w+)")
	var re_toglie := RegEx.create_from_string("(\\w+)\\.(collidable\\s*=\\s*(0|false)|isdropped\\s*=\\s*(1|true))\\b")
	var re_rimette := RegEx.create_from_string("(\\w+)\\.(collidable\\s*=\\s*(1|true)|isdropped\\s*=\\s*(0|false))\\b")
	var re_gira := RegEx.create_from_string("(\\w+)\\.(rotz|roty|objrotz|rotation)\\s*=\\s*(\\w+)\\.(rotz|roty|objrotz|rotation)\\s*[+-]")
	var re_new_mag := RegEx.create_from_string("set\\s+(\\w+)\\s*=\\s*new\\s+cvpmmagnet\\b")
	var re_with := RegEx.create_from_string("(?:^|:)\\s*with\\s+(\\w+)")
	var re_init_mag := RegEx.create_from_string("(\\w*)\\.initmagnet\\s+(\\w+)\\s*,\\s*([\\d.]+)")
	var re_prop_mag := RegEx.create_from_string("(\\w*)\\.(strength|size|grabcenter|solenoid)\\s*=\\s*(\\w+|[\\d.]+)")
	var re_on := RegEx.create_from_string("(\\w+)\\.magneton\\s*=\\s*(1|true|0|false)\\b")
	# R11B (09/12/2026): PIATTO ROTANTE. «Set P = New cvpmTurntable» + «P.InitTurntable Sensore, velocità»; la velocità di
	# rotazione è un numero dello script (es. 10), con la sua salita (SpinUp) e la sua discesa (SpinDown), il senso
	# (SpinCW) e l'accensione (MotorOn: nel codice di caricamento o nella Sub di inizio del tavolo «…_Init» = sempre
	# acceso; dentro una Sub di un colpo = acceso da quel sensore, con il tempo del timer che lo spegne).
	var re_new_tt := RegEx.create_from_string("set\\s+(\\w+)\\s*=\\s*new\\s+cvpmturntable\\b")
	var re_init_tt := RegEx.create_from_string("(\\w*)\\.initturntable\\s+(\\w+)\\s*,\\s*(-?[\\d.]+)")
	var re_prop_tt := RegEx.create_from_string("(\\w*)\\.(maxspeed|spinup|spindown|spincw|motoron)\\s*=\\s*(-?[\\d.]+|\\w+)")
	var re_sol_tt := RegEx.create_from_string("(\\w*)\\.solmotorstate\\b")
	var re_fine_sub := RegEx.create_from_string("(?i)^\\s*end\\s+(?:sub|function)\\b")
	var re_abilita := RegEx.create_from_string("(\\w+)\\.enabled\\s*=\\s*(1|true)\\b")
	var magneti := {}                 # variabile -> {sensore, forza, presa, solenoide, accende: [sensori], timer: [timer], spenti_da: [timer]}
	var piatti := {}                  # variabile del piatto rotante -> {sensore, velocita, salita, discesa, senso, iniziale, accende, timer, spegni, altre}
	var con := ""                     # variabile del blocco «With» aperto
	var dentro_sub := false           # dentro una Sub? (una Sub «…_Init» è il codice di inizio del tavolo: vale come caricamento)
	var abilitati := {}               # routine -> timer che accende
	var routine := ""
	var apre := {}                    # muro -> sensore che lo toglie
	var chiude := {}                  # muro -> {"rimesso": true, "sensori": [sensori che lo rimettono]}
	var girano := {}
	for riga0 in FileAccess.get_file_as_string(fs).split("\n"):
		var riga := riga0.to_lower()
		var ap := riga.find("'")
		if ap >= 0:
			riga = riga.substr(0, ap)
		var m := re_sub.search(riga)
		if m:
			routine = m.get_string(1)
			dentro_sub = true
		var fine_sub := re_fine_sub.search(riga) != null
		# il codice di caricamento del tavolo: fuori da ogni Sub, oppure dentro la Sub di inizio («<nome tavolo>_Init»)
		var caricamento_riga := not dentro_sub or routine.ends_with("_init")
		var w := re_with.search(riga)
		if w:
			con = w.get_string(1)
		elif "end with" in riga:
			con = ""
		var nm := re_new_mag.search(riga)
		if nm:
			magneti[nm.get_string(1)] = {"accende": [], "timer": [], "spenti_da": [], "altre_accensioni": 0}
		var im := re_init_mag.search(riga)
		if im:
			var var_m := im.get_string(1) if im.get_string(1) != "" else con
			if magneti.has(var_m):
				magneti[var_m]["sensore"] = im.get_string(2)
				magneti[var_m]["forza"] = float(im.get_string(3))
		for pm in re_prop_mag.search_all(riga):
			var var_p := pm.get_string(1) if pm.get_string(1) != "" else con
			if magneti.has(var_p):
				magneti[var_p][pm.get_string(2)] = pm.get_string(3)
		for ab in re_abilita.search_all(riga):
			if not abilitati.has(routine):
				abilitati[routine] = []
			abilitati[routine].append(ab.get_string(1))
		for on in re_on.search_all(riga):
			var var_o := on.get_string(1)
			if not magneti.has(var_o):
				continue
			var acceso := on.get_string(2) in ["1", "true"]
			if acceso and routine.ends_with("_hit"):
				magneti[var_o]["accende"].append(routine.trim_suffix("_hit"))
				magneti[var_o]["timer"].append(routine)
			elif not acceso and routine.ends_with("_timer"):
				magneti[var_o]["spenti_da"].append(routine.trim_suffix("_timer"))
			elif acceso:
				magneti[var_o]["altre_accensioni"] += 1
		# ---------------------------------------------------------------- piatto rotante (R11B)
		var ntt := re_new_tt.search(riga)
		if ntt:
			piatti[ntt.get_string(1)] = {"velocita": 10.0, "salita": 10.0, "discesa": 4.0, "senso": 1.0,
				"iniziale": false, "accende": [], "timer": [], "spegni": [], "altre": 0}
		for it in re_init_tt.search_all(riga):
			var var_i := it.get_string(1) if it.get_string(1) != "" else con
			if piatti.has(var_i):
				piatti[var_i]["sensore"] = it.get_string(2)
				piatti[var_i]["velocita"] = float(it.get_string(3))
		for pt in re_prop_tt.search_all(riga):
			var var_pt := pt.get_string(1) if pt.get_string(1) != "" else con
			if not piatti.has(var_pt):
				continue
			var prop := pt.get_string(2)
			var val := pt.get_string(3)
			var numero := val.to_float()
			match prop:
				"maxspeed":
					piatti[var_pt]["velocita"] = numero
				"spinup":
					piatti[var_pt]["salita"] = numero
				"spindown":
					piatti[var_pt]["discesa"] = numero
				"spincw":
					if val in ["1", "true"]:
						piatti[var_pt]["senso"] = 1.0
					elif val in ["0", "false"]:
						piatti[var_pt]["senso"] = -1.0
					else:
						piatti[var_pt]["altre"] += 1
				"motoron":
					var acceso_pt := val in ["1", "true"]
					if val in ["1", "true", "0", "false"] and caricamento_riga:
						piatti[var_pt]["iniziale"] = acceso_pt
					elif acceso_pt and routine.ends_with("_hit"):
						piatti[var_pt]["accende"].append(routine.trim_suffix("_hit"))
						piatti[var_pt]["timer"].append(routine)
					elif not acceso_pt and routine.ends_with("_timer"):
						piatti[var_pt]["spegni"].append(routine.trim_suffix("_timer"))
					else:
						piatti[var_pt]["altre"] += 1
		var st_pt := re_sol_tt.search(riga)
		if st_pt:
			var var_s := st_pt.get_string(1) if st_pt.get_string(1) != "" else con
			if piatti.has(var_s):
				piatti[var_s]["altre"] += 1          # acceso da un solenoide: non si legge dallo script
		for t in re_toglie.search_all(riga):
			if routine.ends_with("_hit"):
				apre[t.get_string(1)] = routine.trim_suffix("_hit")
		for t in re_rimette.search_all(riga):
			# G6-F: non basta sapere che il muro torna: conta QUALE routine lo rimette. Se è un `<sensore>_hit` quello è
			# il sensore di CHIUSURA della porta (in Ombra: «closeexit_hit» rimette Rampopen.Collidable = 1). Se il muro
			# torna da un timer o da una routine di gioco non c'è un sensore: la porta si chiude solo col tempo.
			var mn := t.get_string(1)
			if not chiude.has(mn):
				chiude[mn] = {"rimesso": true, "sensori": []}
			if routine.ends_with("_hit"):
				var sid := _pezzo(desc, routine.trim_suffix("_hit"))
				if sid != "" and not (chiude[mn]["sensori"] as Array).has(sid):
					chiude[mn]["sensori"].append(sid)
		if routine.ends_with("_timer"):
			for g in re_gira.search_all(riga):
				if g.get_string(1) == g.get_string(3):
					girano[g.get_string(1)] = true
		if fine_sub:
			dentro_sub = false
	# porte
	for muro_nome in apre:
		if not chiude.has(muro_nome):
			continue
		var sensore := _pezzo(desc, str(apre[muro_nome]))
		var mi := -1
		var muri: Array = desc.get("muri", [])
		for i in muri.size():
			if muri[i] is Dictionary and str(muri[i].get("vpx", "")).to_lower() == muro_nome:
				mi = i
		if mi < 0 or sensore == "":
			continue
		var mu: Dictionary = muri[mi]
		var pts = mu.get("controllo", mu.get("punti", []))
		if not (pts is Array or pts is PackedVector2Array) or (pts as Array).size() < 2:
			continue
		muri.remove_at(mi)
		if not desc.get("porte") is Array:
			desc["porte"] = []
		var chiude_con: Array = chiude[muro_nome].get("sensori", [])
		desc["porte"].append({"id": str(mu.get("id", muro_nome)), "vpx": mu.get("vpx", ""), "punti": PackedVector2Array(pts), "aperta": false,
			"stile": "porta", "apre_con": "colpo", "pezzo": sensore, "chiude_con": chiude_con, "tempo_aperta": 1.5, "lato_pallina": "sinistra", "cerniera": "inizio",
			"verso_apertura": "sinistra", "angolo_apertura": 75.0, "solo_fisica": bool(mu.get("solo_fisica", false)),
			"nome": ("Porta (script del tavolo: si apre passando su «%s»%s)" % [sensore,
				(", si richiude passando su «%s»" % str(chiude_con[0])) if not chiude_con.is_empty() else ""])})
		out["porte"] += 1
	# magneti
	for var_m in magneti:
		var mg: Dictionary = magneti[var_m]
		var pack := PercorsiVPX.percorso_vpx(desc, "vpx_pack")
		var sens = _parte_pack(pack, str(mg.get("sensore", "")))
		if not sens is Dictionary or not sens.get("center") is Dictionary:
			out["magneti_da_fare"].append("%s: sensore del magnete non trovato" % var_m)
			continue
		var forza := float(mg.get("strength", mg.get("forza", 0.0)))
		var raggio := float(mg.get("size", sens.get("radius", 25.0)))
		var accendi: Array = []
		for nome_s in mg["accende"]:
			var id_s := _pezzo(desc, str(nome_s))
			if id_s != "":
				accendi.append(id_s)
		# durata: il timer acceso nella stessa routine che accende il magnete e che poi lo spegne
		var durata := 0.0
		for r_on in mg["timer"]:
			for t_nome in abilitati.get(r_on, []):
				if t_nome in mg["spenti_da"]:
					var tp = _parte_pack(pack, str(t_nome))
					if tp is Dictionary:
						durata = maxf(durata, float(tp.get("timer_interval", 0)) / 1000.0)
		var presa := forza > 14.0
		if mg.has("grabcenter"):
			presa = str(mg["grabcenter"]) in ["1", "true"]
		var c := Vector2(float(sens["center"].get("x", 0.0)), float(sens["center"].get("y", 0.0))) * ImportaVPX.MM
		if not desc.get("campi") is Array:
			desc["campi"] = []
		desc["campi"].append({"id": "magnete_" + var_m, "vpx": str(mg.get("sensore", "")), "tipo": "attira", "pos": c,
			"raggio": raggio * ImportaVPX.MM, "forza_vpx": forza, "presa_centro": presa, "accendi_con": accendi,
			"acceso_per": durata, "acceso": false, "solo_fisica": true,
			"nome": "Magnete (script del tavolo: %s, forza %s)" % [var_m, str(forza)]})
		out["magneti"] += 1
		if mg.has("solenoid") or accendi.is_empty() or int(mg["altre_accensioni"]) > 0 or (not accendi.is_empty() and durata <= 0.0):
			out["magneti_da_fare"].append("%s: acceso anche in modi che l'editor non capisce ancora (%s)" % [var_m,
				"dalla ROM (solenoide)" if mg.has("solenoid") else ("nessun sensore" if accendi.is_empty() else ("senza durata" if durata <= 0.0 else "altre routine"))])
	# PIATTI ROTANTI (R11B): il campo «gira» ha il centro e il raggio del sensore del piatto, la velocità massima, la
	# salita e la discesa della rotazione e il senso, tutti numeri letti dallo script. La fisica è nostra: la pallina
	# dentro il raggio viene trascinata dal piatto (motore/tavolo_fisico.gd, _campo_gira), uguale nei due motori.
	for var_t in piatti:
		var pt: Dictionary = piatti[var_t]
		var pack_t := PercorsiVPX.percorso_vpx(desc, "vpx_pack")
		var sens_t = _parte_pack(pack_t, str(pt.get("sensore", "")))
		if not sens_t is Dictionary or not sens_t.get("center") is Dictionary:
			out["piatti_da_fare"].append("%s: sensore del piatto non trovato" % var_t)
			continue
		var c_t := Vector2(float(sens_t["center"].get("x", 0.0)), float(sens_t["center"].get("y", 0.0))) * ImportaVPX.MM
		var accendi_t: Array = []
		for nome_st in pt["accende"]:
			var id_st := _pezzo(desc, str(nome_st))
			if id_st != "":
				accendi_t.append(id_st)
		# durata: il timer acceso nella stessa routine che accende il piatto e che poi lo spegne
		var durata_t := 0.0
		for r_on_t in pt["timer"]:
			for t_nome_t in abilitati.get(r_on_t, []):
				if t_nome_t in pt["spegni"]:
					var tp_t = _parte_pack(pack_t, str(t_nome_t))
					if tp_t is Dictionary:
						durata_t = maxf(durata_t, float(tp_t.get("timer_interval", 0)) / 1000.0)
		var acceso_t := bool(pt.get("iniziale", false)) or not accendi_t.is_empty()
		if not desc.get("campi") is Array:
			desc["campi"] = []
		desc["campi"].append({"id": "gira_" + var_t, "vpx": str(pt.get("sensore", "")), "tipo": "gira", "pos": c_t,
			"raggio": float(sens_t.get("radius", 95.0)) * ImportaVPX.MM, "velocita": float(pt.get("velocita", 10.0)),
			"accel": float(pt.get("salita", 10.0)), "accel_giu": float(pt.get("discesa", 4.0)),
			"senso": float(pt.get("senso", 1.0)), "accendi_con": accendi_t, "acceso_per": durata_t,
			"acceso": bool(pt.get("iniziale", false)), "solo_fisica": true,
			"nome": "Piatto rotante (script del tavolo: %s, velocità %s)" % [var_t, str(pt.get("velocita", 10.0))]})
		out["piatti"] += 1
		if int(pt.get("altre", 0)) > 0 or not acceso_t:
			out["piatti_da_fare"].append("%s: acceso in modi che l'editor non capisce ancora (%s)" % [var_t,
				"solenoide" if int(pt.get("altre", 0)) > 0 else "nessuna accensione riconosciuta"])
	for riga in out["piatti_da_fare"]:
		print("MECCANICHE non agganciato piatto rotante %s" % str(riga))
	# decorazioni che girano
	for de in desc.get("decorazioni", []):
		if de is Dictionary and girano.has(str(de.get("vpx", "")).to_lower()):
			de["sempre"] = "gira"
			out["girano"] += 1
	return out

static func _pezzo(desc: Dictionary, nome: String) -> String:
	for k in desc:
		if desc[k] is Array:
			for e in desc[k]:
				if e is Dictionary and str(e.get("vpx", "")).to_lower() == nome:
					return str(e.get("id", ""))
	return ""

## v0.35: un pezzo del pack di VPX per nome, senza badare a maiuscole e minuscole (lo script e i file non sempre coincidono)
static func _parte_pack(pack: String, nome: String):
	var dp := pack.path_join("parts")
	if nome == "" or not DirAccess.dir_exists_absolute(dp):
		return null
	for f in DirAccess.get_files_at(dp):
		if f.get_basename().to_lower() == nome.to_lower() and f.get_extension() == "json":
			return JSON.parse_string(FileAccess.get_file_as_string(dp.path_join(f)))
	return null
