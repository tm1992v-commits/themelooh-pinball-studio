# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## REGOLE FISICHE SCRITTE NELLO SCRIPT DEI TAVOLI VPX (Pinball Editor 2D 0.36-dev, 28/11/2026, D-031).
## Alcuni tavoli cambiano la fisica dallo script (non da VPX): qui si RICONOSCONO dal testo dello script, per tutti i
## tavoli, e il motore le rifà con codice NOSTRO (gli script dei tavoli non sono GPL: si osserva cosa fanno, non si copia).
## Oggi: limitatore di velocità della pallina (es. «ball speed control»: se |vx| o |vy| supera un massimo, la velocità
## si riduce in proporzione), chiamato da un timer del tavolo. 29/11: pezzi resi solidi o no dallo script quando la
## pallina tocca un sensore o un pezzo (Sub NOME_Hit / NOME_UnHit con «PEZZO.Collidable = 0/1» o «CANCELLO.Open = …»
## scritti senza condizioni), es. una porta del corridoio di lancio che si toglie al passaggio della pallina.
class_name ScriptVPX

## pack = cartella del tavolo in formato aperto (VPX -Convert: script.vbs + parts/). Restituisce
## {"limiti_velocita": [...], "regole_pezzi": [...], "stati_pezzi": [...], "calci": {...}}.
## G6 (03/12): «stati_pezzi» = OGNI cambio di stato dei pezzi (collisione, abbassato, rotazione, altezza) con la Sub che lo
## fa e se è agganciabile; «regole_pezzi» = solo quelli che il motore rifà da sé (invariato: stesse 3 voci di prima).
static func analizza(pack: String) -> Dictionary:
	var out := {"limiti_velocita": [], "regole_pezzi": [], "stati_pezzi": [], "calci": {}, "ritorni": {}}
	var f := pack.path_join("script.vbs")
	if pack == "" or not FileAccess.file_exists(f):
		return out
	var testo := FileAccess.get_file_as_string(f)
	out["calci"] = calci(testo)
	out["ritorni"] = ritorni(testo, _intervalli_pack(pack))
	var righe := testo.split("\n")
	var costanti := {}
	var re_c := RegEx.create_from_string("(?i)^\\s*(?:Const|Dim)?\\s*(\\w+)\\s*=\\s*([0-9.]+)")
	for r in righe:
		var m := re_c.search(r)
		if m:
			costanti[m.get_string(1).to_lower()] = float(m.get_string(2))
	# fattore = ABS(MASSIMO / pallina.VelX): il limitatore
	var re_l := RegEx.create_from_string("(?i)ABS\\(\\s*(\\w+)\\s*/\\s*[\\w()]+\\.VelX\\s*\\)")
	var re_sub := RegEx.create_from_string("(?i)^\\s*(?:Private\\s+|Public\\s+)?Sub\\s+(\\w+)")
	var sub_corrente := ""
	var subs_limite := {}
	for r in righe:
		var ms := re_sub.search(r)
		if ms:
			sub_corrente = ms.get_string(1)
		var ml := re_l.search(r)
		if ml and costanti.has(ml.get_string(1).to_lower()) and sub_corrente != "":
			subs_limite[sub_corrente.to_lower()] = costanti[ml.get_string(1).to_lower()]
	out["regole_pezzi"] = _regole_pezzi(righe)
	out["stati_pezzi"] = _stati_pezzi(righe, pack)
	if subs_limite.is_empty():
		return out
	# chi chiama quella Sub: un timer (Sub NOME_Timer) → intervallo dal pezzo NOME
	sub_corrente = ""
	for r in righe:
		var ms := re_sub.search(r)
		if ms:
			sub_corrente = ms.get_string(1)
			continue
		if not sub_corrente.to_lower().ends_with("_timer"):
			continue
		var parola := r.strip_edges().split(" ")[0].strip_edges().to_lower()
		if subs_limite.has(parola):
			var timer := sub_corrente.substr(0, sub_corrente.length() - 6)
			var ogni := 10
			var pj := pack.path_join("parts").path_join(timer + ".json")
			if FileAccess.file_exists(pj):
				var d = JSON.parse_string(FileAccess.get_file_as_string(pj))
				if d is Dictionary:
					ogni = int(d.get("timer_interval", 10))
			if ogni <= 0:
				ogni = 10          # timer «a ogni fotogramma»: circa ogni 10-16 ms
			out["limiti_velocita"].append({"max": subs_limite[parola], "ogni_ms": ogni, "timer": timer})
	return out


## Sub NOME_Hit / NOME_UnHit: istruzioni «X.Collidable = v» e «X.Open = v» fuori da ogni If/Select/For.
## Restituisce [{"quando": "hit"|"unhit", "da": NOME, "pezzo": X, "cosa": "solido"|"aperto", "valore": bool}]
static func _regole_pezzi(righe: PackedStringArray) -> Array:
	var out: Array = []
	var re_sub := RegEx.create_from_string("(?i)^\\s*(?:Private\\s+|Public\\s+)?Sub\\s+(\\w+?)_(Hit|UnHit)\\s*(\\(|$)")
	var re_fine := RegEx.create_from_string("(?i)^\\s*End\\s+Sub")
	var re_apre := RegEx.create_from_string("(?i)^\\s*(If\\b.*\\bThen\\s*$|Select\\s+Case|For\\b|Do\\b|While\\b|With\\b)")
	var re_chiude := RegEx.create_from_string("(?i)^\\s*(End\\s+If|End\\s+Select|Next\\b|Loop\\b|Wend\\b|End\\s+With)")
	var re_set := RegEx.create_from_string("(?i)^\\s*(\\w+)\\.(Collidable|Open)\\s*=\\s*(\\w+)\\s*$")
	var da := ""
	var quando := ""
	var livello := 0
	for r in righe:
		var riga := r.split("'")[0]
		if da == "":
			var m := re_sub.search(riga)
			if m:
				da = m.get_string(1)
				quando = m.get_string(2).to_lower()
				livello = 0
			continue
		if re_fine.search(riga):
			da = ""
			continue
		if re_chiude.search(riga):
			livello = maxi(0, livello - 1)
			continue
		if re_apre.search(riga):
			livello += 1
			continue
		if livello > 0 or riga.strip_edges().to_lower().begins_with("if "):
			continue
		for pezzo in riga.split(":"):
			var ms := re_set.search(pezzo)
			if ms == null:
				continue
			var v := ms.get_string(3).to_lower()
			if not v in ["0", "1", "true", "false"]:
				continue
			out.append({"quando": quando, "da": da, "pezzo": ms.get_string(1), "cosa": "solido" if ms.get_string(2).to_lower() == "collidable" else "aperto",
				"valore": v in ["1", "true"]})
	return out

## G6 (a-1, 03/12/2026): OGNI cambio di stato che lo script scrive, con la Sub che lo fa e come si può agganciare.
## Forme riconosciute (solo il TESTO, niente si esegue):
##   PEZZO.Collidable = 0/1 · PEZZO.IsDropped = 0/1 → cosa «solido»/«abbassato», valore vero/falso
##   PEZZO.RotateToEnd / PEZZO.RotateToStart      → cosa «ruota», stato «fine»/«inizio»
##   PEZZO.HeightBottom = ALTRO.CurrentAngle      → cosa «altezza», segue ALTRO (solo dato: il motore non la usa ancora)
## Classificazione della Sub che le contiene:
##   «colpo»   NOME_Hit / NOME_UnHit → succede quando la pallina tocca NOME (evento del motore): agganciabile con una regola;
##   «timer»   NOME_Timer → succede al timer NOME (durata da parts/NOME.json «timer_interval», o dal «TimerInterval = N»
##             scritto a mano): il timer lo accende una routine, quindi non si sa QUANDO → non agganciato;
##   «routine» qualsiasi altra Sub: la condizione non si legge dal testo → non agganciato (va rifatta con le regole).
## «per_ms»: quando il pezzo viene rimesso com'era in un timer che la Sub stessa accende (es. lockpost: «IsDropped = 1» e
## «TimerEnabled = 1» insieme, «IsDropped = 0» in «lockpost_Timer»), la durata del timer diventa «per_ms»: è la regola a
## tempo del motore (FisicaVPX.imposta_stati_pezzi). La transizione di ritorno prende «auto» = true e «compagno» = il suo
## posto nell'elenco (non è una regola a sé).
## Restituisce [{"vpx", "vpx_id", "cosa", "valore", "stato", "segue", "da", "aggancio", "quando", "da_pezzo",
##   "timer", "intervallo", "per_ms", "auto", "compagno"}]
static func _stati_pezzi(righe: PackedStringArray, pack: String) -> Array:
	var out: Array = []
	var re_sub := RegEx.create_from_string("(?i)^\\s*(?:private\\s+|public\\s+)?sub\\s+(\\w+)")
	var re_fine := RegEx.create_from_string("(?i)^\\s*end\\s+sub")
	var re_stato := RegEx.create_from_string("(?i)^(\\w+)\\.(collidable|isdropped)\\s*=\\s*(\\w+)\\s*$")
	var re_ruota := RegEx.create_from_string("(?i)^(\\w+)\\.rotate(toend|tostart)\\s*$")
	var re_altezza := RegEx.create_from_string("(?i)^(\\w+)\\.heightbottom\\s*=\\s*(\\w+)\\.currentangle\\s*$")
	var re_timer_on := RegEx.create_from_string("(?i)^(\\w+)\\.(?:timerenabled|enabled)\\s*=\\s*(1|true)\\s*$")
	var re_intervallo := RegEx.create_from_string("(?i)^(\\w+)\\.timerinterval\\s*=\\s*(\\d+)\\s*$")
	# G6: un cambio DENTRO una condizione (If/Select/For/Do/While/With) non si può agganciare: la condizione non si legge
	var re_apre := RegEx.create_from_string("(?i)^(If\\b.*\\bThen\\s*$|Select\\s+Case|For\\b|Do\\b|While\\b|With\\b)")
	var re_chiude := RegEx.create_from_string("(?i)^(End\\s+If|End\\s+Select|Next\\b|Loop\\b|Wend\\b|End\\s+With)")
	var livello := 0
	# 1) istruzioni per Sub, timer accesi da ogni Sub, intervalli scritti a mano
	var per_sub := {}
	var timer_di := {}                 # Sub → [timer accesi (minuscoli)]
	var intervallo := {}               # "sub|timer" → ms
	var sub := ""
	for r in righe:
		var riga := r.split("'")[0]     # fuori i commenti: una riga commentata non è un cambio di stato
		var ms := re_sub.search(riga)
		if ms:
			sub = ms.get_string(1).to_lower()
			per_sub[sub] = []
			continue
		if re_fine.search(riga):
			sub = ""
			continue
		if sub == "":
			continue
		# livello di condizione: le righe di chiusura abbassano, quelle di apertura alzano (come `_regole_pezzi`)
		if re_chiude.search(riga):
			livello = maxi(0, livello - 1)
			continue
		if re_apre.search(riga):
			livello += 1
			continue
		for pezzo in riga.split(":"):   # VB: più istruzioni sulla stessa riga, separate da «:»
			var s: String = pezzo.strip_edges()
			if s == "":
				continue
			per_sub[sub].append([s, livello])
			var mt := re_timer_on.search(s)
			if mt:
				var t := mt.get_string(1).to_lower()
				if not timer_di.has(sub):
					timer_di[sub] = []
				if not t in timer_di[sub]:
					timer_di[sub].append(t)
			var mi := re_intervallo.search(s)
			if mi:
				intervallo[sub + "|" + mi.get_string(1).to_lower()] = int(mi.get_string(2))
	# 2) le transizioni, in ordine di script
	var dal_pack := _intervalli_pack(pack)
	for s in per_sub:
		var ag := _aggancio(str(s))
		for x in per_sub[s]:
			var st: String = str(x[0])          # l'istruzione
			var dentro := int(x[1]) > 0         # dentro un If/Select/For: la condizione non si legge
			var e := {}
			var m := re_stato.search(st)
			if m:
				var v := m.get_string(3).to_lower()
				if not v in ["0", "1", "true", "false"]:
					continue
				e = {"vpx": m.get_string(1), "cosa": "abbassato" if m.get_string(2).to_lower() == "isdropped" else "solido",
					"valore": v in ["1", "true"]}
			else:
				m = re_ruota.search(st)
				if m:
					e = {"vpx": m.get_string(1), "cosa": "ruota", "valore": m.get_string(2).to_lower() == "toend",
						"stato": "fine" if m.get_string(2).to_lower() == "toend" else "inizio"}
				else:
					m = re_altezza.search(st)
					if m == null:
						continue
					e = {"vpx": m.get_string(1), "cosa": "altezza", "segue": m.get_string(2)}
			e["vpx_id"] = str(e["vpx"]).to_lower()
			e["condizione"] = dentro       # dentro una condizione (If/Select/For): NON si aggancia, il «se» non si legge
			e["dato"] = str(e["cosa"]) in ["ruota", "altezza"]   # solo un dato (passi 5/6): non una regola da agganciare oggi
			e["da"] = str(s)
			e["aggancio"] = ag[0]
			e["quando"] = ag[1]
			e["da_pezzo"] = ag[2]
			e["timer"] = str(s).trim_suffix("_timer") if ag[0] == "timer" else ""
			e["intervallo"] = int(dal_pack.get(str(e["timer"]), 0)) if e["timer"] != "" else 0
			e["per_ms"] = 0
			e["auto"] = false
			e["compagno"] = -1
			out.append(e)
	# 3) durata: il pezzo rimesso com'era in un timer che questa Sub accende (es. abbassato 400 ms e poi rialzato)
	for i in out.size():
		var e: Dictionary = out[i]
		if str(e["aggancio"]) == "timer" or not str(e["cosa"]) in ["solido", "abbassato"]:
			continue
		var src: String = str(e["da"])
		for j in out.size():
			var f: Dictionary = out[j]
			if j == i or str(f["aggancio"]) != "timer" or str(f["vpx_id"]) != str(e["vpx_id"]) or str(f["cosa"]) != str(e["cosa"]):
				continue
			if bool(f["valore"]) == bool(e["valore"]):
				continue            # non è il ritorno allo stato di prima
			var t_src := str(f["da"]).trim_suffix("_timer")
			if not t_src in timer_di.get(src, []):
				continue            # quel timer non lo accende questa Sub
			var ms := int(intervallo.get(src + "|" + t_src, int(f["intervallo"])))
			e["per_ms"] = ms
			f["auto"] = true
			f["compagno"] = i
			f["per_ms"] = ms
			break
	return out

## Come si può agganciare una Sub: [tipo, "hit"/"unhit", pezzo che dà il colpo]. «NOME_Hit»/«NOME_UnHit» → colpo;
## «NOME_Timer» → timer; tutto il resto → routine (la condizione non si legge dal testo).
static func _aggancio(sub: String) -> Array:
	var m := RegEx.create_from_string("^(\\w+?)_(hit|unhit)$").search(sub)
	if m:
		return ["colpo", m.get_string(2).to_lower(), m.get_string(1)]
	if sub.ends_with("_timer"):
		return ["timer", "", ""]
	return ["routine", "", ""]

## Intervallo dei timer del pack: nome (minuscolo) → ms (parts/<nome>.json «timer_interval»).
static func _intervalli_pack(pack: String) -> Dictionary:
	var out := {}
	var dp := pack.path_join("parts")
	if pack == "" or not DirAccess.dir_exists_absolute(dp):
		return out
	for f in DirAccess.get_files_at(dp):
		if f.get_extension().to_lower() != "json":
			continue
		var p = JSON.parse_string(FileAccess.get_file_as_string(dp.path_join(f)))
		if p is Dictionary and p.has("timer_interval"):
			out[f.get_basename().to_lower()] = int(p["timer_interval"])
	return out

## G6 (a-7): una transizione è AGGANCIATA se il motore la rifà da solo. Sono esattamente quelle che
## FisicaVPX.imposta_stati_pezzi trasforma in regole d'evento: cambio che parte da un colpo (NOME_Hit/_UnHit) su una
## collisione (Collidable/IsDropped) di un pezzo che ha un nome. Il ritorno automatico di una regola a tempo vale quanto
## la sua transizione. Tutto il resto (routine di gioco, timer accesi da una routine) NON è agganciato: si dichiara.
static func agganciata(i: int, stati: Array) -> bool:
	if i < 0 or i >= stati.size() or not stati[i] is Dictionary:
		return false
	var e: Dictionary = stati[i]
	if bool(e.get("auto", false)):
		return agganciata(int(e.get("compagno", -1)), stati)
	if str(e.get("cosa", "")) == "abbassato" and int(e.get("per_ms", 0)) <= 0:
		return false        # «IsDropped = 1» senza il rialzo riconosciuto è mezza regola: non si aggancia (B4)
	if bool(e.get("condizione", false)):
		return false        # cambio dentro un If/Select/For: il «se» non si legge dal testo, non si aggancia
	return str(e.get("aggancio", "")) == "colpo" and str(e.get("cosa", "")) in ["solido", "abbassato"] \
		and str(e.get("da_pezzo", "")) != ""

## G6: è solo un DATO (rotazione di un pezzo, altezza che segue un angolo): il direttore li vuole registrati, non ancora
## agganciati in partita (passi 5 e 6). Non è un difetto: il censimento lo dice a parte.
static func e_dato(e: Dictionary) -> bool:
	return bool(e.get("dato", false))

## Perché una transizione non è agganciata (per il censimento e per lo strumento di prova): riga in italiano.
static func motivo_non_agganciata(e: Dictionary) -> String:
	if str(e.get("cosa", "")) == "ruota":
		return "rotazione del pezzo comandata da «%s» (passo 5 del progetto G6: non ancora collegata)" % e.get("da", "")
	if str(e.get("cosa", "")) == "altezza":
		return "altezza che segue «%s» in «%s» (passo 6 del progetto G6: rimandato)" % [e.get("segue", ""), e.get("da", "")]
	if bool(e.get("auto", false)):
		return "ritorno automatico della regola a tempo di «%s» (la regola non è agganciata)" % e.get("da", "")
	if str(e.get("cosa", "")) == "abbassato" and int(e.get("per_ms", 0)) <= 0:
		return "abbassato in «%s» senza il rialzo riconosciuto (B4: il rialzo sta in una routine o in un timer acceso da una routine)" % e.get("da", "")
	if bool(e.get("condizione", false)):
		return "cambio di stato in «%s» dentro una condizione (If/Select/For): il «se» non si legge dallo script" % e.get("da", "")
	match str(e.get("aggancio", "")):
		"timer":
			return "cambio di stato in «%s» (timer %s, %d ms): il timer lo accende una routine, la condizione non si legge" % [
				e.get("da", ""), e.get("timer", ""), int(e.get("intervallo", 0))]
		"routine":
			return "cambio di stato in «%s» (routine di gioco): la condizione non si legge dallo script, da rifare con le regole dell'editor" % e.get("da", "")
	return "cambio di stato in «%s» che non corrisponde a nessuna regola d'evento" % e.get("da", "")

## R6 (04/12/2026): RITORNO DELLA PALLINA (buca che la distrugge + buca che ne crea una nuova). Alcuni tavoli non
## fanno proseguire la pallina in cima a una rampa: la buca la DISTRUGGE («NOME.destroyball») e un'altra buca ne CREA una
## nuova («ALTRO.createball», poi «ALTRO.Kick angolo, forza»), di solito dopo una catena di timer accesi dalla prima.
## In VPX la pallina sparisce lì e riappare dall'altra parte, calciata: il percorso NON si percorre (Ombra: K9 distrugge,
## Timer009 600 ms → Timer010 300 ms → K10 crea e calcia 180°, 5).
## Si segue la catena dei timer accesi sommando i loro intervalli (letti dai pezzi: `intervalli` nome→ms).
## Restituisce {nome che distrugge (minuscolo): {"a": nome che crea, "kick": [angolo, forza, inclinazione],
## "tempo_ms": somma degli intervalli, "timer": [nomi], "multiball": palline in più chieste dal corpo, "da": Sub del colpo}}
static func ritorni(testo: String, intervalli: Dictionary = {}) -> Dictionary:
	var re_sub := RegEx.create_from_string("(?i)^\\s*(?:private\\s+|public\\s+)?sub\\s+(\\w+)")
	var subs := {}
	var sub := ""
	for r in testo.split("\n"):
		var ms := re_sub.search(r)
		if ms:
			sub = ms.get_string(1).to_lower()
			subs[sub] = ""
			continue
		if sub != "":
			subs[sub] = str(subs[sub]) + r + "\n"
	var re_distruggi := RegEx.create_from_string("(?i)\\b(\\w+)\\.destroyball\\b")
	var re_crea := RegEx.create_from_string("(?i)\\b(\\w+)\\.createball\\b")
	var re_timer := RegEx.create_from_string("(?i)\\b(\\w+)\\.enabled\\s*=\\s*1\\b")
	var tutti_calci := calci(testo)
	# R14F: si cerca il calcio di UNA buca dentro un corpo (creata una volta, non a ogni passo del ciclo)
	var re_kick := RegEx.create_from_string("(?i)\\b(\\w+)\\.kick\\s*\\(?\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)(?:\\s*,\\s*(-?[\\d.]+))?")
	var out := {}
	for nome_sub in subs:
		var corpo: String = subs[nome_sub]
		var md := re_distruggi.search(corpo)
		if md == null:
			continue
		var chi := md.get_string(1).to_lower()
		var coda: Array = [[corpo, 0]]          # [testo della Sub, ms accumulati]
		var visitati := {nome_sub: true}
		var crea := ""
		var attesa := 0
		var mult := 0
		var re_mb := RegEx.create_from_string("(?i)\\baddmultiball\\s*\\(?\\s*(\\d+)")
		var timers: Array = []
		while not coda.is_empty() and crea == "":
			var e: Array = coda.pop_front()
			var mc := re_crea.search(str(e[0]))
			if mc != null:
				crea = mc.get_string(1).to_lower()
				attesa = int(e[1])
				# R11A: nel CORPO che fa riapparire la pallina lo script può chiedere anche altre palline (multiball)
				var mm := re_mb.search(str(e[0]))
				if mm != null:
					mult = int(mm.get_string(1))
				# R14F (12/12/2026): il CALCIO è quello scritto nello STESSO corpo che crea la pallina (in VPX la pallina
				# nasce e parte lì). Prima si prendeva il calcio più forte di tutto lo script: se la stessa buca aveva due
				# calci (uno all'uscita e uno quando lo script la vuota) la pallina ripartiva con la velocità sbagliata.
				# Nel pilota la buca del blocco nasceva con 809 mm/s invece di restare ferma: non contava mai un blocco.
				for mk in re_kick.search_all(str(e[0])):
					if mk.get_string(1).to_lower() != crea:
						continue
					tutti_calci[crea] = [float(mk.get_string(2)), float(mk.get_string(3)),
						float(mk.get_string(4)) if mk.get_string(4) != "" else 0.0]
					break
				break
			for mt in re_timer.search_all(str(e[0])):
				var tn := mt.get_string(1).to_lower()
				var t := tn + "_timer"
				if subs.has(t) and not visitati.has(t):
					visitati[t] = true
					timers.append(tn)
					coda.append([subs[t], int(e[1]) + int(intervalli.get(tn, 0))])
		if crea != "":
			out[chi] = {"a": crea, "kick": tutti_calci.get(crea, [0.0, 0.0, 0.0]), "tempo_ms": attesa,
				"timer": timers, "multiball": mult, "da": nome_sub}
	return out

## 29/11: calci delle buche scritti nello script («NOME.Kick angolo, forza[, inclinazione]»): per ogni nome il calcio più
## forte (codice nostro: si legge il testo, come la misura di VPX). Restituisce {nome minuscolo: [angolo, forza, incl.]}
static func calci(testo: String) -> Dictionary:
	var out := {}
	var re_k := RegEx.create_from_string("(?i)\\b(\\w+)\\.kick\\s*\\(?\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)(?:\\s*,\\s*(-?[\\d.]+))?")
	for m in re_k.search_all(testo):
		var n := m.get_string(1).to_lower()
		var forza := float(m.get_string(3))
		if not out.has(n) or forza > float(out[n][1]):
			out[n] = [float(m.get_string(2)), forza, float(m.get_string(4)) if m.get_string(4) != "" else 0.0]
	return out
