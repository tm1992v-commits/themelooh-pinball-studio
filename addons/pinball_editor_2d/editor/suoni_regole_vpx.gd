# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## SUONI DELLE REGOLE DI UN TAVOLO VPX — I SUONI CHE PARTONO DA DENTRO LE SUB DELLO SCRIPT (R13F, 12/12/2026).
## Fino a R8C si sentivano solo i suoni agganciati a un PEZZO (`desc["suoni_pezzi"]`: «il bersaglio colpito suona»).
## I suoni che lo script fa partire DENTRO LE REGOLE (la voce «lock is lit», «ball 1 locked», le missioni, le battaglie,
## il jackpot, la pallina extra, il salva-pallina, il tiro abilità, il bonus, le voci del DMD) restavano muti: qui si
## leggono e diventano dati del tavolo (`desc["suoni_regole"]`), che il gioco suona quando ESEGUE quella regola
## (motore/suoni_regole.gd).
## Lo script si LEGGE soltanto (albero di `ScriptVpxAlbero`): niente si esegue, niente si copia.
## Regole (D-029: valgono per tutti i tavoli, nessun nome di tavolo o di pezzo scritto qui):
##  - si guarda il CORPO di ogni Sub/Function; una chiamata di suono (`PlaySound`, `PlaySoundAt`, `PlaySoundAtBall`,
##    `PlayMusic`) vale per il PRIMO argomento quando è una stringa che è davvero un suono del pack; una voce passata
##    come ULTIMO argomento di una chiamata `DMD` vale come suono (nello script le voci del tabellone viaggiano lì);
##  - le Sub chiamate senza condizioni (e quelle chiamate dentro un ramo, con la stessa condizione) si seguono: i loro
##    suoni entrano nella Sub chiamante con le condizioni del punto di chiamata;
##  - CONDIZIONI: una voce dentro un `If`/`ElseIf`/`Else`/`Select Case` si salva con la sua condizione, che il gioco
##    prova a VALUTARE al momento in cui esegue la regola (stato delle luci del nostro tavolo, «in multiball» sì/no,
##    tilt sì/no, numeri, somme, confronti, And/Or/Not, `RND`/`INT`); una variabile a cui la Sub assegna un valore
##    leggibile (`tmp = INT(RND * 2)` … `Select Case tmp`) si sostituisce con quel valore: il dado lo tira il gioco,
##    come lo tirava lo script. Se la condizione non si sa leggere (una variabile
##    del tavolo che il nostro gioco non ha, una funzione), la voce NON si salva come suono: finisce in `non_lette` con
##    la riga e il motivo, e il rapporto la dichiara (mai un suono inventato, mai un suono perso in silenzio);
##  - `Select Case` con `Case 1/2/3`: quando il selettore non si sa leggere (es. `BallsInLock(CurrentPlayer)`) il gioco
##    passa il NUMERO che ha deciso lui (1 = prima pallina bloccata) e suona il caso corrispondente; nello script vero
##    vale il PRIMO `Case` che corrisponde, quindi i casi ripetuti (`Case 0: …` tre volte) non suonano tre volte;
##  - un suono che il pezzo fa già partire (`suoni_pezzi`, stessa Sub) NON si ripete: si scarta e si dice (`gia`);
##  - le chiamate scritte DENTRO una stringa (`vpmtimer.addtimer 1500, "PlaySound ""vo_x"" '"`) non si leggono: partono
##    da un timer, non dalla Sub (dichiarate in `non_lette`).
## Volume: come VPX (volume_offset del suono × table_sound_volume), lo stesso conto di `SuoniScriptVPX` per i pezzi.
class_name SuoniRegoleVPX

const VERSIONE := 1
const CHIAVE := "suoni_regole"
## Quante Sub d'aiuto si seguono in profondità (le catene vere sono corte: 1-3).
const PROFONDITA := 3
## Quante voci «non lette» si tengono per Sub (il resto è contato nel riassunto): il tavolo resta piccolo.
const MAX_NON_LETTE := 12
const LUNGHEZZA_TESTO := 70
## I comandi di suono della tabella di VPX (src/scripts/core.vbs nella forma, i nomi sono dell'API).
const COMANDI_SUONO := ["PLAYSOUND", "PLAYSOUNDAT", "PLAYSOUNDATBALL", "PLAYMUSIC"]
## Le funzioni che sappiamo calcolare quando valutiamo una condizione (matematica di VBScript: `INT(RND * 2)`).
const FUNZIONI_NUMERICHE := ["RND", "INT", "CINT", "FIX", "ABS", "SGN", "CLNG"]
## Gli operatori che sappiamo calcolare (aritmetica, confronti e logica di VBScript).
const OPERATORI := ["+", "-", "*", "/", "\\", "MOD", "=", "<>", "<", ">", "<=", ">=", "AND", "OR", "XOR"]

## pack = cartella del tavolo VPX (script.vbs + sounds/); luci = [{"id": "<id nostro>", "vpx": "<nome VPX>"}];
## volume_tavolo = `table_sound_volume` (0…1); flag_multiball/flag_tilt = i nomi delle variabili dello script che
## dicono «in multiball» e «in tilt» (letti da RegoleScriptVPX: servono a VALUTARE le condizioni); gia = `suoni_pezzi`
## del tavolo (per non suonare due volte lo stesso file allo stesso evento).
## Restituisce {"versione", "flag_multiball", "flag_tilt", "sub": {nome: {"voci", "non_lette", "gia", "aiuti"}},
## "riassunto": {...}} — {} se lo script non c'è.
static func analizza(pack: String, luci: Array, volume_tavolo := 1.0, flag_multiball := "", flag_tilt := "", gia := {},
		flag_tiro := "") -> Dictionary:
	var fs := pack.path_join("script.vbs")
	if pack == "" or not FileAccess.file_exists(fs):
		return {}
	var a := ScriptVpxAlbero.leggi(FileAccess.get_file_as_string(fs))
	var p := _A.new()
	p.suoni = SuoniScriptVPX._suoni_del_pack(pack)
	p.volume = clampf(float(volume_tavolo), 0.0, 1.0)
	p.flag_multiball = String(flag_multiball).to_lower()
	p.flag_tilt = String(flag_tilt).to_lower()
	# R13F3: la variabile del TIRO ABILITÀ dello script (`bSkillShotReady`: `= True` a inizio pallina, `= False` dove il
	# tiro si spegne) è uno stato che il nostro gioco conosce (`tiro_abilita_prendibile`), come «in multiball» e «tilt».
	p.flag_tiro = String(flag_tiro).to_lower()
	for e in luci:
		if e is Dictionary and str(e.get("vpx", "")) != "" and str(e.get("id", "")) != "":
			p.luci[str(e["vpx"]).to_lower()] = str(e["id"])
	if gia is Dictionary:
		for id in gia:
			if not gia[id] is Dictionary:
				continue
			for ev in gia[id]:
				var voce = gia[id][ev]
				if not voce is Dictionary:
					continue
				var da := str(voce.get("da", "")).to_lower()
				if da == "":
					continue
				if not p.gia.has(da):
					p.gia[da] = {}
				for s in voce.get("suoni", []):
					if s is Dictionary:
						(p.gia[da] as Dictionary)[str(s.get("file", ""))] = true
	for s in a.get("sub", []):
		var d: Dictionary = s
		p.subs[String(d.get("nome", "")).to_lower()] = d
	var out := {"versione": VERSIONE, "flag_multiball": p.flag_multiball, "flag_tilt": p.flag_tilt,
		"flag_tiro": p.flag_tiro, "volume": p.volume, "sub": {}, "riassunto": {"sub": 0, "voci": 0, "condizionate": 0, "non_lette": 0, "gia": 0, "file": 0}}
	var file := {}
	# il codice globale (fuori dalle Sub) non si suona a una regola: si legge solo per le Sub che chiama
	for nome in p.subs:
		var d2: Dictionary = p.subs[nome]
		var r := p.leggi_sub(nome, d2.get("corpo", []), [], -1, [], 0)
		if (r["voci"] as Array).is_empty() and (r["non_lette"] as Array).is_empty() and (r["gia"] as Array).is_empty():
			continue
		(out["sub"] as Dictionary)[nome] = {"voci": r["voci"], "non_lette": r["non_lette"], "gia": r["gia"],
			"aiuti": r["aiuti"], "riga": int(d2.get("riga", 0))}
		out["riassunto"]["sub"] = int(out["riassunto"]["sub"]) + 1
		out["riassunto"]["voci"] = int(out["riassunto"]["voci"]) + (r["voci"] as Array).size()
		out["riassunto"]["gia"] = int(out["riassunto"]["gia"]) + (r["gia"] as Array).size()
		for v in r["voci"]:
			if not (v.get("cond", []) as Array).is_empty():
				out["riassunto"]["condizionate"] = int(out["riassunto"]["condizionate"]) + 1
			file[str(v.get("file", ""))] = true
		for _x in r["non_lette"]:
			out["riassunto"]["non_lette"] = int(out["riassunto"]["non_lette"]) + 1
	out["riassunto"]["file"] = file.size()
	out["clausole"] = p.pool                                   # le condizioni, una volta sola (le voci le citano per numero)
	# la mappa luce VPX → id nostro serve al gioco per valutare `<luce>.State` (solo le luci che le condizioni citano)
	var mappa := {}
	for n in p.usate_luci:
		if p.luci.has(n):
			mappa[str(n)] = str(p.luci[n])
	out["luci"] = mappa
	if (out["sub"] as Dictionary).is_empty():
		return {}
	return out


## Riga per il diario dell'importazione: quanti suoni delle regole sono collegati e quanti restano dichiarati.
static func riassunto(desc: Dictionary) -> String:
	var r = desc.get(CHIAVE, {})
	if not r is Dictionary or (r.get("sub", {}) as Dictionary).is_empty():
		return ""
	var r2: Dictionary = r.get("riassunto", {}) if r.get("riassunto") is Dictionary else {}
	return "Suoni delle regole: %d Sub, %d suoni collegati (%d con condizione), %d file%s" % [
		int(r2.get("sub", 0)), int(r2.get("voci", 0)), int(r2.get("condizionate", 0)), int(r2.get("file", 0)),
		", %d lasciati com'erano (già suonati dal pezzo)" % int(r2.get("gia", 0)) if int(r2.get("gia", 0)) > 0 else ""]


## Le voci che il rapporto deve dichiarare (non lette), una riga per voce.
static func righe_non_lette(desc: Dictionary) -> Array:
	var out: Array = []
	var r = desc.get(CHIAVE, {})
	if not r is Dictionary:
		return out
	for nome in (r.get("sub", {}) as Dictionary):
		var voce = r["sub"][nome]
		if not voce is Dictionary:
			continue
		for m in voce.get("non_lette", []):
			out.append("sub=%s %s" % [str(nome), str(m)])
	return out


# =====================================================================================================================
# LA LETTURA DEL CORPO DI UNA SUB (classe interna: si entra da `analizza`)
# =====================================================================================================================
class _A:
	var pool: Array = []                    # elenco condiviso delle clausole (voce.cond = indici)
	var indici := {}                        # testo della clausola -> indice nel pool
	var subs := {}                  # nome minuscolo -> nodo Sub dell'albero {"corpo", "parametri", "riga", …}
	var suoni := {}                 # nome minuscolo del suono -> {"file", "offset"}
	var luci := {}                  # nome minuscolo della luce VPX -> id nostro
	var gia := {}                   # sub minuscola -> {file: true} (suoni già suonati dal pezzo)
	var usate_luci := {}            # luci VPX citate dalle condizioni che sappiamo valutare (nome -> true)
	var volume := 1.0
	var flag_multiball := ""
	var flag_tilt := ""
	var flag_tiro := ""

	## Le voci di una Sub: {"voci", "non_lette", "gia", "aiuti"}.
	## `clausole` = le condizioni che devono valere per questa posizione (una per If/Select che la racchiude),
	## `numero` = il valore del `Select Case` più interno quando è un numero, `catena` = le Sub già aperte (niente giri).
	func leggi_sub(nome: String, corpo: Array, clausole: Array, numero: int, catena: Array, prof: int,
			non_so := "") -> Dictionary:
		var out := {"voci": [], "non_lette": [], "gia": [], "aiuti": []}
		if prof > PROFONDITA or catena.has(nome):
			return out
		var cat := catena.duplicate()
		cat.append(nome)
		# `non_so` = la condizione del punto di CHIAMATA che il gioco non sa leggere (R13F3): se c'è, i suoni della Sub
		# chiamata NON diventano incondizionati: si dichiarano muti (prima `fx_fanfare2` di `AwardSkillshot` finiva in
		# `Target6_Hit` senza condizione e suonava a ogni bersaglio, anche col tiro abilità spento).
		_corpo(corpo, {"sub": nome, "clausole": clausole, "numero": numero, "catena": cat, "prof": prof,
			"non_so": non_so, "da": nome, "vars": {}}, out)
		# una Sub chiamata da più punti porta le stesse righe «non lette» più volte: si tengono una volta sola
		var uniche: Array = []
		for m in out["non_lette"]:
			if not uniche.has(m) and uniche.size() < MAX_NON_LETTE:
				uniche.append(m)
		out["non_lette"] = uniche
		return out

	func _corpo(nodi: Array, cx: Dictionary, out: Dictionary) -> void:
		for nodo in nodi:
			if not nodo is Dictionary:
				continue
			var d: Dictionary = nodo
			match String(d.get("tipo", "")):
				"chiama":
					_chiama(d, cx, out)
				"se":
					_se(d, cx, out)
				"scegli":
					_scegli(d, cx, out)
				"per", "per_ogni", "ripeti", "con":
					_corpo(d.get("corpo", []), cx, out)
				"assegna":
					_assegna(d, cx)

	## `x = <espressione leggibile>`: da qui in poi `x` vale quell'espressione (serve ai `Select Case` sui numeri a caso).
	func _assegna(d: Dictionary, cx: Dictionary) -> void:
		var b = d.get("bersaglio")
		if not (b is Dictionary) or String((b as Dictionary).get("tipo", "")) != "riferimento":
			return
		var parti: Array = (b as Dictionary).get("parti", [])
		if parti.size() != 1:
			return
		var vars: Dictionary = cx.get("vars", {})
		var nome := str(parti[0]).to_lower()
		var v = d.get("valore")
		if v is Dictionary and _valutabile(v):
			vars[nome] = v
		else:
			vars.erase(nome)

	func _chiama(d: Dictionary, cx: Dictionary, out: Dictionary) -> void:
		var nome := String(d.get("nome", ""))
		var mai := nome.to_upper()
		var argomenti: Array = d.get("argomenti", [])
		if mai in COMANDI_SUONO:
			if argomenti.is_empty():
				_non_letta(out, cx, d, "«%s» senza il nome del suono" % nome)
				return
			_suono_da_espressione(argomenti[0], nome, d, cx, out, false)
			return
		if mai == "DMD":
			# la VOCE del tabellone viaggia come ULTIMO argomento della chiamata DMD (nello script vero)
			if argomenti.is_empty():
				return
			_suono_da_espressione(argomenti[argomenti.size() - 1], nome, d, cx, out, true)
			return
		var chiave := nome.to_lower()
		if not subs.has(chiave) or chiave == str(cx["sub"]):
			return
		# Sub chiamata: se ne seguono i suoni con le condizioni di QUI (il ramo che li contiene vale anche per lei)
		var sotto := leggi_sub(chiave, (subs[chiave] as Dictionary).get("corpo", []), cx["clausole"], int(cx["numero"]),
			cx["catena"], int(cx["prof"]) + 1, str(cx["non_so"]))
		for v in sotto["voci"]:
			(out["voci"] as Array).append(v)
		for m in sotto["non_lette"]:
			(out["non_lette"] as Array).append(m)
		if not (out["aiuti"] as Array).has(chiave):
			(out["aiuti"] as Array).append(chiave)

	func _suono_da_espressione(e: Variant, comando: String, d: Dictionary, cx: Dictionary, out: Dictionary, dmd: bool) -> void:
		if not (e is Dictionary):
			return
		var n: Dictionary = e
		if String(n.get("tipo", "")) != "stringa":
			if dmd:
				return                                   # ultimo argomento non è una stringa: non è una voce
			_non_letta(out, cx, d, "«%s» con il nome del suono in una variabile o montato dallo script" % comando)
			return
		var nome_suono := String(n.get("valore", ""))
		if nome_suono.strip_edges() == "":
			return
		var k := nome_suono.to_lower()
		if not suoni.has(k):
			if dmd:
				return                                   # una voce che non è fra i suoni del pack: non è un suono
			_non_letta(out, cx, d, "il suono «%s» non è fra i suoni del pack" % nome_suono)
			return
		var rel: String = str((suoni[k] as Dictionary).get("file", ""))
		var da := str(cx["da"])
		if (gia.get(da, {}) as Dictionary).has(str((suoni[k] as Dictionary).get("file", ""))):
			if not (out["gia"] as Array).has(rel):
				(out["gia"] as Array).append(rel)
			return
		if str(cx["non_so"]) != "":
			_non_letta(out, cx, d, "«%s» dentro una condizione che il gioco non sa leggere (%s)" % [nome_suono, str(cx["non_so"])])
			return
		var gain := clampf((1.0 + float((suoni[k] as Dictionary).get("offset", 0.0))) * volume, 0.0, 4.0)
		var voce := {"file": rel, "gain": gain, "riga": int(d.get("riga", 0)),
			"cond": _cond_indici(cx["clausole"])}
		if dmd:
			voce["dmd"] = true
		# lo stesso file dalla stessa riga una volta sola (una riga può essere letta due volte: il suono è uno)
		for v in out["voci"]:
			if str(v.get("file", "")) == rel and int(v.get("riga", 0)) == int(voce["riga"]):
				return
		(out["voci"] as Array).append(voce)

	func _se(d: Dictionary, cx: Dictionary, out: Dictionary) -> void:
		var negate: Array = []
		var non_so := str(cx["non_so"])
		for ramo in d.get("ramificazioni", []):
			if not ramo is Dictionary:
				continue
			var r: Dictionary = ramo
			var c: Array = (cx["clausole"] as Array).duplicate()
			for ne in negate:
				c.append({"tipo": "espr", "espr": ne, "vero": false})
			var ns := non_so
			if String(r.get("tipo", "")) != "altrimenti":
				var cond = r.get("condizione")
				if _valutabile(cond):
					c.append({"tipo": "espr", "espr": cond, "vero": true})
					negate.append(cond)
				else:
					if ns == "":
						ns = _testo_condizione(cond)
			var cx2 := cx.duplicate()
			cx2["clausole"] = c
			cx2["non_so"] = ns
			cx2["da"] = str(cx["sub"])
			_corpo(r.get("corpo", []), cx2, out)

	func _scegli(d: Dictionary, cx: Dictionary, out: Dictionary) -> void:
		var sel = d.get("espressione")
		# `Select Case tmp` dove `tmp = INT(RND * 2)`: al posto di `tmp` si valuta quello che gli è stato assegnato
		if sel is Dictionary and String((sel as Dictionary).get("tipo", "")) == "riferimento":
			var pp: Array = (sel as Dictionary).get("parti", [])
			var vars: Dictionary = cx.get("vars", {})
			if pp.size() == 1 and vars.has(str(pp[0]).to_lower()):
				sel = vars[str(pp[0]).to_lower()]
		var sel_ok := _valutabile(sel)
		var rami: Array = d.get("rami", [])
		var primo := {}                                  # valore letterale -> già preso dal primo «Case»
		var tutti: Array = []
		for ramo in rami:
			if not ramo is Dictionary:
				continue
			var r: Dictionary = ramo
			var valori: Array = r.get("valori", [])
			if bool(r.get("altrimenti", false)):
				continue
			for v in valori:
				var n := _numero(v)
				if n != null:
					tutti.append(int(n))
		for ramo in rami:
			if not ramo is Dictionary:
				continue
			var r2: Dictionary = ramo
			var c: Array = (cx["clausole"] as Array).duplicate()
			var ns := str(cx["non_so"])
			var numero := int(cx["numero"])
			if bool(r2.get("altrimenti", false)):
				var c2: Array = (cx["clausole"] as Array).duplicate()
				if sel_ok:
					c2.append({"tipo": "scegli_altro", "espr": sel, "valori": tutti})
				else:
					if ns == "":
						ns = "il caso «Else» di un Select che il gioco non sa leggere"
				var cx3 := cx.duplicate()
				cx3["clausole"] = c2
				cx3["non_so"] = ns
				cx3["da"] = str(cx["sub"])
				_corpo(r2.get("corpo", []), cx3, out)
				continue
			var valori2: Array = r2.get("valori", [])
			if valori2.is_empty():
				continue
			var letterali: Array = []
			for v in valori2:
				var n2 := _numero(v)
				if n2 == null:
					letterali.clear()
					break
				letterali.append(int(n2))
			if letterali.is_empty():
				if ns == "":
					ns = "il caso «%s» non è un numero fisso" % _accorcia(String(r2.get("testo", "")))
				var cx4 := cx.duplicate()
				cx4["clausole"] = c
				cx4["non_so"] = ns
				cx4["da"] = str(cx["sub"])
				_corpo(r2.get("corpo", []), cx4, out)
				continue
			for n3 in letterali:
				var k := int(n3)
				# nello script VBScript esegue SOLO il primo «Case» che corrisponde: i casi ripetuti non contano
				var gia_preso := bool(primo.get(k, false))
				primo[k] = true
				if sel_ok:
					c.append({"tipo": "scegli", "espr": sel, "n": k, "primo": not gia_preso})
				else:
					c.append({"tipo": "numero", "n": k, "primo": not gia_preso})
				numero = k
			var cx5 := cx.duplicate()
			cx5["clausole"] = c
			cx5["non_so"] = ns
			cx5["numero"] = numero
			cx5["da"] = str(cx["sub"])
			_corpo(r2.get("corpo", []), cx5, out)

	## Gli indici delle clausole nel pool condiviso (una clausola che si ripete si salva una volta sola).
	func _cond_indici(clausole: Array) -> Array:
		var out: Array = []
		for c in clausole:
			var k := var_to_str(c)
			if not indici.has(k):
				indici[k] = pool.size()
				pool.append(c)
			out.append(int(indici[k]))
		return out

	func _non_letta(out: Dictionary, cx: Dictionary, d: Dictionary, motivo: String) -> void:
		if (out["non_lette"] as Array).size() >= MAX_NON_LETTE:
			var segno := "(altre voci mute di questa Sub non elencate qui: l'elenco è tagliato a %d)" % MAX_NON_LETTE
			if not (out["non_lette"] as Array).has(segno):
				(out["non_lette"] as Array).append(segno)
			return
		var riga := int(d.get("riga", 0))
		var testo := "riga %d: %s" % [riga, motivo]
		if not (out["non_lette"] as Array).has(testo):
			(out["non_lette"] as Array).append(testo)

	# ------------------------------------------------------------------ valutabilità di una condizione
	## La condizione si può calcolare al momento in cui il gioco esegue la regola? (luci del nostro tavolo, «in
	## multiball», tilt, numeri, somme, confronti, And/Or/Not, RND/INT). Se no, il suono si dichiara invece di inventarlo.
	func _valutabile(e: Variant) -> bool:
		if not (e is Dictionary):
			return false
		var d: Dictionary = e
		match String(d.get("tipo", "")):
			"numero":
				return true
			"costante":
				return String(d.get("testo", "")).to_upper() in ["TRUE", "FALSE"]
			"riferimento":
				# `.State` di una luce: è così che l'albero scrive `light27.State` (riferimento con due parti)
				var parti: Array = d.get("parti", [])
				if parti.size() >= 2 and str(parti[1]).to_lower() == "state":
					var nl := str(parti[0]).to_lower()
					if not luci.has(nl):
						return false
					usate_luci[nl] = true
					return true
				var p0 := _primo_nome(d)
				# `RND` senza parentesi è una chiamata, non una variabile (in VBScript le funzioni senza argomenti
				# si scrivono così): serve a `tmp = INT(RND * 2)` dei premi a caso
				if p0.to_upper() in FUNZIONI_NUMERICHE and parti.size() == 1:
					return true
				# R13F3: «tiro abilità aperto» (la variabile dello script, riconosciuta da RegoleScriptVPX)
				if p0 != "" and p0 == flag_tiro and flag_tiro != "":
					return true
				return p0 != "" and (p0 == flag_multiball and flag_multiball != "" or p0 == flag_tilt and flag_tilt != "")
			"membro":
				var og = d.get("oggetto")
				if not (og is Dictionary) or String((og as Dictionary).get("tipo", "")) != "riferimento":
					return false
				var nome := _primo_nome(og)
				var prop := String(d.get("nome", "")).to_lower()
				if not luci.has(nome) or prop != "state":
					return false
				usate_luci[nome] = true
				return true
			"parentesi":
				return _valutabile(d.get("interno"))
			"unario":
				return String(d.get("operatore", "")).to_upper() in ["-", "+", "NOT"] and _valutabile(d.get("operando"))
			"operazione":
				if not (String(d.get("operatore", "")).to_upper() in OPERATORI):
					return false
				return _valutabile(d.get("sinistro")) and _valutabile(d.get("destro"))
			"chiamata":
				var b = d.get("bersaglio")
				if not (b is Dictionary):
					return false
				var nb := _primo_nome(b)
				if not (nb.to_upper() in FUNZIONI_NUMERICHE):
					return false
				for a in d.get("argomenti", []):
					if not _valutabile(a):
						return false
				return true
		return false

	## Il primo nome di un riferimento (`light27`, `bMultiballMode`, `BallsInLock`), minuscolo. "" se non c'è.
	func _primo_nome(n: Variant) -> String:
		if not (n is Dictionary):
			return ""
		var d: Dictionary = n
		var parti: Array = d.get("parti", [])
		if parti.is_empty():
			return ""
		return str(parti[0]).to_lower()

	## Il testo di una condizione, accorciato (dove sta scritta nello script).
	func _testo_condizione(e: Variant) -> String:
		if not (e is Dictionary):
			return "?"
		return _accorcia(String((e as Dictionary).get("testo", "?")))

	## Il valore di un caso di `Select Case` se è un numero fisso (`Case 1`), altrimenti null.
	func _numero(e: Variant) -> Variant:
		if not (e is Dictionary):
			return null
		var d: Dictionary = e
		if String(d.get("tipo", "")) == "numero":
			return int(d.get("valore", 0))
		if String(d.get("tipo", "")) == "parentesi":
			return _numero(d.get("interno"))
		return null

	func _accorcia(testo: String) -> String:
		var s := testo.strip_edges()
		if s.length() > LUNGHEZZA_TESTO:
			s = s.substr(0, LUNGHEZZA_TESTO - 1) + "…"
		return s
