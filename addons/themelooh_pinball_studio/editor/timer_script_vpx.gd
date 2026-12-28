# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## TIMER E BUCHE COMANDATI DALLO SCRIPT DI UN TAVOLO VPX (Pinball Editor 2D 0.38, 08/12/2026, R11A).
## In VPX molte cose che si muovono o si accendono non sono «sempre»: le comanda lo script con un timer.
## Qui si LEGGE il testo dello script (niente si esegue, niente si copia) e si ricava, per tutti i tavoli:
##  - TIMER: lo stato di partenza è quello che resta dopo il CODICE DI CARICAMENTO (le scritture `<timer>.Enabled = 0/1`
##    fuori da ogni Sub: in Ombra il timer del disco è `timer_enabled: true` nel pack ma lo script lo spegne subito), poi
##    chi lo ACCENDE e chi lo SPEGNE. Una Sub si riconosce come evento quando è un colpo di un pezzo (`NOME_Hit` /
##    `NOME_UnHit`, stessa mappa dei punti e dei suoni: `RegoleScriptVPX._mappa_eventi`), quando è messa in coda da
##    `vpmtimer.addtimer ms, "Sub '"` dentro una Sub riconosciuta, o quando è una Sub di INIZIO PALLINA (la chiama una Sub
##    che crea una pallina, es. `FirstBall` → `ResetForNewPlayerBall`). Quello che non si riconosce NON si inventa:
##    finisce in `non_agganciate` e stampa una riga `MECCANICHE non agganciato …` (mai silenzio, D-029).
##    Nel CORPO del timer (`<timer>_timer`) si leggono i pezzi che ruotano (`PEZZO.RotZ = PEZZO.RotZ + v`) e le luci
##    scritte (`Luce.State = 1`): girano e si accendono SOLO mentre il timer è acceso.
##  - BUCHE: le scritture `<buca>.Enabled = 0/1`. Lo stato di partenza è `enabled` del pack, corretto dal codice di
##    caricamento. Un'accensione DENTRO una condizione si legge dal corpo: le variabili messe a 1 nelle Sub dei colpi
##    (`Target15Hit = 1` in `target15_Hit`) sommate dalla condizione (`If Target15Hit + TargetLockHit = 2 Then`) diventano
##    «si accende quando quei pezzi sono stati colpiti in questa pallina»: niente nomi di tavoli o di pezzi scritti qui.
## In una buca spenta la pallina PASSA SOPRA: in VPX `HitCircle::HitTestBasicRadius` non prova nemmeno l'urto quando
## l'oggetto è spento (src/physics/collide.cpp), quindi la buca non la prende (e con il motore VPX dell'editor vale già).
##  - MECCANISMI a due stati (R11C, 09/12): due Sub che scrivono lo STESSO pezzo con valori opposti
##    (`PEZZO.Collidable = 1` / `= 0`, `IsDropped`, `Enabled`, `RotateToEnd` / `RotateToStart`) sono i due comandi di un
##    meccanismo (la rampa su e giù, una porta, un blocco). Ogni comando porta con sé gli eventi che lo chiamano, con la
##    STESSA classificazione di R11A (colpo, inizio pallina, buca…) e la condizione che lo racchiude: se la Sub è chiamata
##    da UNA sola routine e la chiamata sta dentro un `If A.State + B.State = N` (le luci accese dai colpi), gli eventi
##    di quel lato valgono TUTTI INSIEME (`tutte`). Un evento che arriva passando per `<timer>_timer` porta il ritardo del
##    timer (`dopo_ms`). Il pezzo viene comandato solo se lo script dice il suo valore in TUTTI E DUE gli stati; lo stato
##    di partenza è quello che danno il pack e il codice di caricamento.
##    Una buca il cui `<buca>_hit` accende un timer e il cui `<timer>_timer` fa `<buca>.Kick a, v` (+ `AddMultiball n`)
##    TRATTIENE la pallina per il tempo del timer e poi la ricalcia: la voce prende `tempo`, `multiball_al_ritorno` e il
##    calcio dello script (vedi `attese_buche`).
## Il risultato va in `desc["timer_script"]`, `desc["buche_abilitate"]` e `desc["meccanismi_script"]`
## (vedi motore/regole_base.gd).
class_name TimerScriptVPX

const CHIAVE := FileTavolo.CHIAVE_TIMER
const CHIAVE_BUCHE := FileTavolo.CHIAVE_BUCHE
## R11C (09/12/2026): un MECCANISMO a due stati comandato dallo script (es. la rampa che si alza e si abbassa).
const CHIAVE_MECC := FileTavolo.CHIAVE_MECC
## Parole che iniziano una riga di VBScript e NON sono una chiamata a una Sub
const PAROLE := ["if ", "if(", "else", "elseif", "end ", "next", "loop", "wend", "dim ", "redim", "set ", "with ",
	"select ", "case ", "for ", "do ", "while ", "exit ", "on ", "const ", "sub ", "function ", "stop", "'",
	"call "]

## Legge il pack del tavolo (script.vbs + parts/) e restituisce
## {"timer": {nome: voce}, "buche": [voce], "non_agganciate": [righe in italiano]}.
static func analizza(desc: Dictionary) -> Dictionary:
	var out := {"timer": {}, "buche": [], "meccanismi": [], "attese": [], "non_agganciate": []}
	var pack := PercorsiVPX.percorso_vpx(desc, "vpx_pack")
	var fs := pack.path_join("script.vbs")
	if pack == "" or not FileAccess.file_exists(fs):
		return out
	var parti := _parti(pack)
	var lett := SuoniScriptVPX._script(FileAccess.get_file_as_string(fs))
	var subs: Dictionary = lett["subs"]
	var mappa := RegoleScriptVPX._mappa_eventi(_pezzi(desc), SuoniScriptVPX._raccolte(pack))
	var chiamanti := _chiamanti(subs)
	var creano := RegoleScriptVPX._subs_che_creano(subs)
	var testo := FileAccess.get_file_as_string(fs)
	# stato dopo il CODICE DI CARICAMENTO: assegnazioni fuori da ogni Sub
	var caricamento := _fuori_dalle_sub(testo)
	var caricamento_prop := _fuori_dalle_sub(testo, true)      # «nome|prop» → valore (serve ai meccanismi)
	var intervalli := {}
	for n in parti:
		if str(parti[n].get("$type", "")) == "timer":
			intervalli[n] = int(parti[n].get("timer_interval", 0))
	# chi accende e chi spegne ogni timer, e chi abilita ogni buca
	var timer := {}
	for n in parti:
		if str(parti[n].get("$type", "")) != "timer":
			continue
		timer[n] = {"vpx": n, "intervallo_ms": int(parti[n].get("timer_interval", 0)),
			"iniziale": bool(parti[n].get("timer_enabled", false)), "accende": [], "spegne": [], "scritto": false}
	var buche := {}
	for n in parti:
		if str(parti[n].get("$type", "")) != "kicker":
			continue
		buche[n] = {"vpx": n, "iniziale": bool(parti[n].get("enabled", true)), "accende": [], "spegne": [],
			"accende_da": "", "scritto": false}
	for n in caricamento:
		if timer.has(n):
			timer[n]["iniziale"] = bool(caricamento[n])
			timer[n]["scritto"] = true
		elif buche.has(n):
			buche[n]["iniziale"] = bool(caricamento[n])
			buche[n]["scritto"] = true
	# le scritture dentro le Sub
	for s in subs:
		var eventi := _eventi_di(str(s), mappa, chiamanti, creano, {})
		for b in RegoleScriptVPX._blocchi(subs[s]):
			var st := str(b["testo"]).strip_edges()
			var m := RegEx.create_from_string("(?i)^(\\w+)\\.(?:timerenabled|enabled)\\s*=\\s*(1|true|0|false)\\s*$").search(st)
			if m == null:
				continue
			var n2 := m.get_string(1).to_lower()
			var acceso := m.get_string(2).to_lower() in ["1", "true"]
			if timer.has(n2):
				timer[n2]["scritto"] = true
				if eventi.is_empty():
					out["non_agganciate"].append("timer %s %s in «%s», che non so collegare a un colpo, a una buca o all'inizio pallina" % [
						n2, "acceso" if acceso else "spento", s])
					continue
				var elenco: Array = timer[n2]["accende"] if acceso else timer[n2]["spegne"]
				for e in eventi:
					if not _ha_evento(elenco, e):
						elenco.append(e)
			elif buche.has(n2):
				buche[n2]["scritto"] = true
				if not acceso:
					if eventi.is_empty():
						out["non_agganciate"].append("buca %s: spenta in «%s», che non so collegare a una condizione o a un colpo" % [n2, s])
						continue
					for e in eventi:
						if not _ha_evento(buche[n2]["spegne"], e):
							buche[n2]["spegne"].append(e)
					continue
				# ACCENSIONE: se sta dentro una condizione si legge la condizione (somma di variabili = N)
				var c := _condizione_somma(b["pila"], subs, mappa, chiamanti, creano)
				if not (c["eventi"] as Array).is_empty():
					for e in c["eventi"]:
						if not _ha_evento(buche[n2]["accende"], e):
							buche[n2]["accende"].append(e)
					buche[n2]["accende_da"] = str(c["testo"])
				elif eventi.is_empty():
					out["non_agganciate"].append("buca %s: abilitata in «%s» dentro una condizione che non so leggere" % [n2, s])
				else:
					for e in eventi:
						if not _ha_evento(buche[n2]["accende"], e):
							buche[n2]["accende"].append(e)
	# il CORPO di ogni timer: cosa gira e cosa si accende
	for n in timer:
		var corpo := ""
		if subs.has(n + "_timer"):
			corpo = "\n".join((subs[n + "_timer"] as Array).map(func(x): return str(x))).to_lower()
		if corpo == "":
			continue
		var gira: Array = []
		for g in RegEx.create_from_string("(\\w+)\\.(?:rotz|roty|rotx|objrotz|objroty|objrotx)\\s*=\\s*(\\w+)\\.(?:rotz|roty|rotx|objrotz|objroty|objrotx)\\s*[+-]").search_all(corpo):
			var pn := g.get_string(1)
			if not pn in gira:
				gira.append(pn)
		var accese: Array = []
		var spente := {}
		for l in RegEx.create_from_string("(\\w+)\\.(?:state|visible)\\s*=\\s*(0|1|2|true|false)\\b").search_all(corpo):
			var ln := l.get_string(1)
			if l.get_string(2).to_lower() in ["0", "false"]:
				spente[ln] = true
			elif not ln in accese:
				accese.append(ln)
		var luci: Array = []
		for ln in accese:
			if spente.has(ln):
				continue                    # la luce si accende e si spegne nel giro: non «segue» il timer
			luci.append(ln)
		timer[n]["gira"] = gira
		timer[n]["luci"] = luci
	# COMANDATO = lo script lo accende E lo spegne (le due direzioni riconosciute), oppure lo stato è scritto nel codice di
	# caricamento (quel timer non lo muove nessuno: resta come l'ha lasciato il caricamento). Un timer acceso e mai spento
	# (o spento e mai acceso) non si può seguire: il pezzo resterebbe in moto (o fermo) per sempre, quindi NON si aggancia
	# — si dichiara, ma solo se il suo corpo fa qualcosa che si vede (pezzi che girano o luci).
	var comandati := {}
	for n in timer:
		var t: Dictionary = timer[n]
		var su := not (t.get("accende", []) as Array).is_empty()
		var giu := not (t.get("spegne", []) as Array).is_empty()
		var conta := not (t.get("gira", []) as Array).is_empty() or not (t.get("luci", []) as Array).is_empty()
		if (su and giu) or bool(t["scritto"]):
			comandati[n] = t
		elif conta:
			out["non_agganciate"].append("timer %s: lo script lo %s ma non lo %s (nel corpo: %d pezzi che girano, %d luci): resta come oggi" % [
				n, "accende" if su else "spegne", "spegne" if su else "accende",
				(t.get("gira", []) as Array).size(), (t.get("luci", []) as Array).size()])
	for n in buche:
		var b: Dictionary = buche[n]
		if bool(b["scritto"]) or not (b["accende"] as Array).is_empty() or not (b["spegne"] as Array).is_empty():
			out["buche"].append(b)
	out["timer"] = comandati
	# R11C: i MECCANISMI a due stati (collisione/abilitazione/rotazione di pezzi scritti da due Sub con valori opposti) e
	# le BUCHE che trattengono la pallina per il tempo di un timer e poi la ricalciano (kicker + «Kick» nel timer).
	# Un pezzo che HA GIÀ una regola (porta automatica, regola d'evento del motore, bersaglio abbattibile, buca di R11A o
	# di un ritorno) non si comanda due volte: il meccanismo lo salta e lo dice in una riga.
	out["meccanismi"] = _meccanismi(subs, mappa, chiamanti, creano, parti, intervalli, caricamento_prop, out,
		_id_editor(desc), _liste(desc), _gia_comandati(desc, out), _abbattibili(desc), _creano_diretto(subs))
	out["attese"] = _attese_buche(comandati, subs, _id_editor(desc), buche, out["meccanismi"], _nomi_ritorni(desc), out)
	return out

## Le Sub chiamate con un ritardo (`vpmtimer.addtimer 500, "Sub '"`), quelle chiamate direttamente e il corpo di un
## timer (`<timer>_timer`) chiamato da chi lo accende (`<timer>.Enabled = 1` / `TimerEnabled = 1`): in VPX il corpo del
## timer succede DOPO l'intervallo, quindi i suoi eventi sono quelli di chi lo accende con il ritardo del timer.
static func _chiamanti(subs: Dictionary) -> Dictionary:
	var ch := {}
	var re_add := RegEx.create_from_string("addtimer\\s+[\\w.\\s]*,\\s*\"(\\w+)")
	var re_timer_on := RegEx.create_from_string("(?i)^(\\w+)\\.(?:timerenabled|enabled)\\s*=\\s*(1|true)\\s*$")
	var re_c := RegEx.create_from_string("^(?:call\\s+)?(\\w+)")
	for s in subs:
		for riga in subs[s]:
			for ist in str(riga).to_lower().split(":"):
				var t := ist.strip_edges()
				if t == "":
					continue
				var dest := ""
				var ma := re_add.search(t)
				if ma != null:
					dest = ma.get_string(1)
				else:
					var nome := ""
					var mc := re_c.search(t)
					if mc != null:
						nome = mc.get_string(1)
					var parola := false
					for p in PAROLE:
						if t.begins_with(p):
							parola = true
							break
					if not parola:
						dest = nome
				if dest != "" and dest != s and subs.has(dest):
					if not ch.has(dest):
						ch[dest] = []
					if not s in ch[dest]:
						ch[dest].append(s)
			# il corpo del timer: chi lo accende è il suo «chiamante» (con il ritardo lo aggiunge `_eventi_di`)
			for ist in str(riga).to_lower().split(":"):
				var mt := re_timer_on.search(str(ist).strip_edges())
				if mt == null:
					continue
				var corpo := mt.get_string(1) + "_timer"
				if corpo == s or not subs.has(corpo):
					continue
				if not ch.has(corpo):
					ch[corpo] = []
				if not s in ch[corpo]:
					ch[corpo].append(s)
	return ch

## Gli eventi che portano a una Sub (ricorsivo: colpo del pezzo, addtimer, inizio pallina). [] = non riconosciuta.
## R11C: `intervalli` (nome del timer → ms) aggiunge a ogni evento il ritardo dei timer che sta attraversando
## (`dopo_ms`): una Sub chiamata da `<timer>_timer` succede DOPO quel timer, non al colpo che l'ha acceso. `dopo`
## accumula il ritardo mentre si risale la catena delle chiamate. Chi chiama senza `intervalli` (timer e buche di R11A)
## ottiene gli stessi eventi di prima, senza il campo.
## `unisci` = true (meccanismi, R11C): un inizio pallina non nasconde gli ALTRI eventi della stessa Sub. Con `unisci` a
## false vale la regola di R11A: se una Sub di inizio pallina chiama questa, l'evento è «inizio pallina» e basta.
static func _eventi_di(sub: String, mappa: Dictionary, chiamanti: Dictionary, creano: Dictionary, visti: Dictionary,
		intervalli: Dictionary = {}, dopo := 0, unisci := false, livello := 0,
		creano_diretto: Dictionary = {}) -> Array:
	if mappa.has(sub):
		return _con_dopo(mappa[sub] as Array, dopo)
	# il limite è sulla PROFONDITA' della catena di chiamate (non sul numero di Sub visitate: chi chiama un pezzo può
	# essere chiamato da molte Sub diverse, e sono tutte alternative da guardare)
	if livello > 6 or visti.has(sub):
		return []
	visti[sub] = true
	# una Sub di inizio pallina: la chiama una Sub che crea una pallina, oppure è lei a crearla (FirstBall).
	# Per i meccanismi (`unisci`) conta solo chi crea DAVVERO una pallina (`createball`): la chiusura transitiva di
	# `_subs_che_creano` segna anche le routine che chiamano un cambio pallina, e un timer che cambia pallina non è
	# «inizio pallina» (era il caso del timer del coccodrillo, che copriva l'evento della buca).
	var cr := creano
	if unisci and not creano_diretto.is_empty():
		cr = creano_diretto
	var inizio := bool(cr.get(sub, false))
	for c in chiamanti.get(sub, []):
		if bool(cr.get(str(c), false)):
			inizio = true
	if inizio and not unisci:
		return _con_dopo([{"inizio_pallina": true}], dopo)
	var out: Array = []
	if inizio:
		for e in _con_dopo([{"inizio_pallina": true}], dopo):
			if not _ha_evento(out, e):
				out.append(e)
	for c in chiamanti.get(sub, []):
		if inizio and bool(cr.get(str(c), false)):
			continue                       # già contato come inizio pallina
		var d := dopo + (int(intervalli.get(str(c).trim_suffix("_timer"), 0)) if str(c).ends_with("_timer") else 0)
		for e in _eventi_di(str(c), mappa, chiamanti, creano, visti, intervalli, d, unisci, livello + 1, creano_diretto):
			if not _ha_evento(out, e):
				out.append(e)
	return out

## Copia degli eventi con il ritardo accumulato (se c'è): `dopo_ms` = millisecondi da aspettare.
static func _con_dopo(eventi: Array, dopo: int) -> Array:
	if dopo <= 0:
		return eventi.duplicate()
	var out: Array = []
	for e in eventi:
		if e is Dictionary:
			var c: Dictionary = (e as Dictionary).duplicate()
			c["dopo_ms"] = int(c.get("dopo_ms", 0)) + dopo
			out.append(c)
	return out

## La condizione che racchiude un'abilitazione: `If A + B = 2 Then` dove A e B sono variabili messe a 1 nelle Sub dei
## colpi. Restituisce {"eventi": [{id, evento}], "testo": "2 bersagli (A, B)"} oppure {"eventi": []}.
static func _condizione_somma(pila: Array, subs: Dictionary, mappa: Dictionary, chiamanti: Dictionary, creano: Dictionary) -> Dictionary:
	var var_eventi := {}
	for s in subs:
		var ev := _eventi_di(str(s), mappa, chiamanti, creano, {})
		if ev.is_empty():
			continue
		for b in RegoleScriptVPX._blocchi(subs[s]):
			var m := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*(\\d+)\\s*$").search(str(b["testo"]).strip_edges())
			if m == null:
				continue
			var n := m.get_string(1).to_lower()
			if not var_eventi.has(n):
				var_eventi[n] = ev
	for c in pila:
		var t := str(c.get("testo", "")).strip_edges()
		var m2 := RegEx.create_from_string("(?i)^([a-z_]\\w*(?:\\s*\\+\\s*[a-z_]\\w*)*)\\s*=\\s*(\\d+)$").search(t)
		if m2 == null:
			continue
		var nomi: Array = []
		for v in m2.get_string(1).split("+"):
			nomi.append(v.strip_edges().to_lower())
		var eventi: Array = []
		var tutti := true
		for n in nomi:
			if not var_eventi.has(n):
				tutti = false
				break
			for e in var_eventi[n]:
				if not _ha_evento(eventi, e):
					eventi.append(e)
		if not tutti or eventi.is_empty():
			continue
		return {"eventi": eventi, "testo": "%s (%s)" % [t, ", ".join(PackedStringArray(nomi))]}
	return {"eventi": []}

## Le scritture fatte FUORI da ogni Sub (codice di caricamento): nome (minuscolo) → true/false.
## `per_prop` = true: la chiave porta anche la proprietà («nome|collidable») e si leggono anche `Collidable` e `IsDropped`
## (servono ai meccanismi: lo stato di partenza è quello che il caricamento lascia).
static func _fuori_dalle_sub(testo: String, per_prop := false) -> Dictionary:
	var out := {}
	var re_sub := RegEx.create_from_string("(?i)^\\s*(?:private\\s+|public\\s+)?(?:sub|function)\\s+\\w+")
	var re_fine := RegEx.create_from_string("(?i)^\\s*end\\s+(?:sub|function)\\b")
	var re_set := RegEx.create_from_string("(?i)^(\\w+)\\.(timerenabled|enabled|collidable|isdropped)\\s*=\\s*(1|true|0|false)\\s*$")
	var dentro := false
	for riga0 in testo.split("\n"):
		var riga := riga0
		var q := riga.find("'")
		if q >= 0:
			riga = riga.substr(0, q)
		if re_sub.search(riga) != null:
			dentro = true
			continue
		if re_fine.search(riga) != null:
			dentro = false
			continue
		if dentro:
			continue
		for ist in riga.split(":"):
			var m := re_set.search(str(ist).strip_edges())
			if m == null:
				continue
			if per_prop:
				out[m.get_string(1).to_lower() + "|" + m.get_string(2).to_lower()] = m.get_string(3).to_lower() in ["1", "true"]
			elif m.get_string(2).to_lower() in ["timerenabled", "enabled"]:
				# come prima: solo `TimerEnabled`/`Enabled` (il timer e la buca)
				out[m.get_string(1).to_lower()] = m.get_string(3).to_lower() in ["1", "true"]
	return out

static func _ha_evento(elenco: Array, e: Dictionary) -> bool:
	for x in elenco:
		if x is Dictionary and str(x.get("inizio_pallina", false)) == str(e.get("inizio_pallina", false)) \
				and str(x.get("id", "")) == str(e.get("id", "")) and str(x.get("evento", "")) == str(e.get("evento", "")):
			return true
	return false

## I pezzi del tavolo nella forma che serve a `RegoleScriptVPX._mappa_eventi` ({"id", "vpx", "lista"}).
static func _pezzi(desc: Dictionary) -> Array:
	var out: Array = []
	for k in desc:
		if not desc[k] is Array:
			continue
		for e in desc[k]:
			if e is Dictionary and str(e.get("vpx", "")) != "" and str(e.get("id", "")) != "":
				out.append({"id": str(e["id"]), "vpx": str(e["vpx"]).to_lower(), "lista": str(k)})
	return out

## nome VPX (minuscolo) → id del pezzo dell'editor
static func _id_editor(desc: Dictionary) -> Dictionary:
	var m := {}
	for k in desc:
		if not desc[k] is Array:
			continue
		for e in desc[k]:
			if e is Dictionary and str(e.get("vpx", "")) != "" and str(e.get("id", "")) != "":
				m[str(e["vpx"]).to_lower()] = str(e["id"])
	return m

## I pezzi del pack: nome (minuscolo) → proprietà (parts/<nome>.json).
static func _parti(pack: String) -> Dictionary:
	var out := {}
	var dp := pack.path_join("parts")
	if not DirAccess.dir_exists_absolute(dp):
		return out
	for f in DirAccess.get_files_at(dp):
		if f.get_extension() != "json":
			continue
		var p = JSON.parse_string(FileAccess.get_file_as_string(dp.path_join(f)))
		if p is Dictionary:
			out[f.get_basename().to_lower()] = p
	return out

## Mette i dati letti nel tavolo e segna i pezzi che ne dipendono. Si può chiamare più volte (idempotente): le decorazioni
## dei pezzi dello script nascono DOPO la prima chiamata (editor/azioni_script_vpx.gd).
## Restituisce {"timer", "luci", "gira", "buche", "non_agganciate": [righe]} per il messaggio dell'importazione.
## `stampa` = false: non si ripetono le righe `MECCANICHE` (il tavolo si aggancia più volte: le decorazioni dei pezzi dello
## script nascono dopo la prima).
static func aggancia(desc: Dictionary, letto: Dictionary, stampa := true) -> Dictionary:
	var out := {"timer": 0, "luci": 0, "gira": 0, "buche": 0, "meccanismi": 0, "attese": 0,
		"non_agganciate": letto.get("non_agganciate", [])}
	var timer: Dictionary = letto.get("timer", {})
	var buche: Array = letto.get("buche", [])
	var id_di := _id_editor(desc)
	if not timer.is_empty():
		desc[CHIAVE] = timer
	else:
		desc.erase(CHIAVE)
	# le BUCHE comandate dallo script
	var elenco: Array = []
	for b in buche:
		var v: Dictionary = b
		var id := str(id_di.get(str(v.get("vpx", "")), ""))
		if id == "":
			out["non_agganciate"].append("buca %s: comandata dallo script ma non è un pezzo del nostro tavolo" % v.get("vpx", ""))
			continue
		var acc: Array = []
		for e in v.get("accende", []):
			if e.has("inizio_pallina"):
				continue
			acc.append(e)
		var spe: Array = []
		var inizio := false
		for e in v.get("spegne", []):
			if e.has("inizio_pallina"):
				inizio = true
			else:
				spe.append(e)
		elenco.append({"buca": id, "vpx": str(v.get("vpx", "")), "iniziale": bool(v.get("iniziale", true)),
			"accende": acc, "accende_da": str(v.get("accende_da", "")), "spegne": spe,
			"inizio_pallina": inizio})
		out["buche"] += 1
		var chi := []
		for e in acc:
			chi.append("%s/%s" % [e.get("id", ""), e.get("evento", "")])
		if stampa:
			print("MECCANICHE agganciato buca=%s: all'inizio %s, si abilita con %s%s" % [id,
			"ABILITATA" if bool(v.get("iniziale", true)) else "SPENTA (la pallina passa sopra)",
				", ".join(PackedStringArray(chi)) if not chi.is_empty() else "niente di riconosciuto",
				(" (%s)" % str(v.get("accende_da", ""))) if str(v.get("accende_da", "")) != "" else ""])
	if not elenco.is_empty():
		desc[CHIAVE_BUCHE] = elenco
	else:
		desc.erase(CHIAVE_BUCHE)
	# R11C: i MECCANISMI a due stati (rampa su/giù, porta, blocco) comandati dallo script
	var mecc := _aggancia_meccanismi(desc, letto, out, stampa)
	if not mecc.is_empty():
		desc[CHIAVE_MECC] = mecc
	else:
		desc.erase(CHIAVE_MECC)
	# R11C: le BUCHE che trattengono la pallina per il tempo di un timer e poi la ricalciano (tempo, palline in più, calcio)
	out["attese"] = 0
	for a in (letto.get("attese", []) as Array):
		if not a is Dictionary:
			continue
		var vpx := str(a.get("vpx", ""))
		var toccata := false
		for bu in (desc.get("buche", []) as Array):
			if not bu is Dictionary or str(bu.get("vpx", "")).to_lower() != vpx:
				continue
			bu["tempo"] = float(a.get("tempo_ms", 0)) / 1000.0
			bu["multiball_al_ritorno"] = int(a.get("multiball", 0))
			bu["calcio_script"] = [float(a.get("angolo", 0.0)), float(a.get("forza", 0.0)), float(a.get("inclinazione", 0.0))]
			toccata = true
			out["attese"] += 1
			if stampa:
				print("MECCANICHE agganciato buca=%s: trattiene la pallina %d ms (timer «%s») e poi la ricalcia a %.0f° con forza %.0f%s" % [
					str(bu.get("id", vpx)), int(a.get("tempo_ms", 0)), str(a.get("timer", "")), float(a.get("angolo", 0.0)),
					float(a.get("forza", 0.0)), (", %d pallina in più" % int(a.get("multiball", 0))) if int(a.get("multiball", 0)) > 0 else ""])
		if not toccata:
			out["non_agganciate"].append("buca %s: trattiene la pallina per il timer «%s» ma non è un pezzo del nostro tavolo" % [
				vpx, str(a.get("timer", ""))])
	# decorazioni che girano SOLO col timer acceso, e luci che seguono il timer
	var gira_di := {}
	for n in timer:
		for g in (timer[n].get("gira", []) as Array):
			gira_di[str(g).to_lower()] = str(n)
	var luci_nome := {}                  # nome VPX della luce → timer
	for n in timer:
		for l in (timer[n].get("luci", []) as Array):
			luci_nome[str(l).to_lower()] = str(n)
	if not gira_di.is_empty():
		for de in desc.get("decorazioni", []):
			if not de is Dictionary:
				continue
			var nome := str(de.get("vpx_script", de.get("vpx", ""))).to_lower()
			if not gira_di.has(nome):
				continue
			de["gira_con"] = str(gira_di[nome])
			de.erase("sempre")
			out["gira"] += 1
	if not luci_nome.is_empty():
		var mancanti := []
		for chiave in ["inserti", "luci_grandi"]:
			for e in desc.get(chiave, []):
				if not e is Dictionary:
					continue
				var nome_l := str(e.get("vpx", "")).to_lower()
				if not luci_nome.has(nome_l):
					continue
				mancanti.append(nome_l)
				if str(e.get("luce_modo", "")) != "":
					continue                      # la luce ha già la sua regola (colpo, missione…): non si sovrappone
				e["luce_timer"] = str(luci_nome[nome_l])
				var t_l: Dictionary = timer[str(luci_nome[nome_l])]
				if not t_l.has("luci_id"):
					t_l["luci_id"] = []
				if not str(e.get("id", "")) in (t_l["luci_id"] as Array):
					(t_l["luci_id"] as Array).append(str(e.get("id", "")))
				out["luci"] += 1
		if stampa:
			for l in luci_nome:
				if not l in mancanti:
					out["non_agganciate"].append("timer %s: la luce «%s» scritta nel corpo non è un inserto del nostro tavolo" % [luci_nome[l], l])
	for n in timer:
		var t: Dictionary = timer[n]
		var acc: Array = []
		for e in t.get("accende", []):
			acc.append("inizio pallina" if e.has("inizio_pallina") else "%s/%s" % [e.get("id", ""), e.get("evento", "")])
		var spe: Array = []
		for e in t.get("spegne", []):
			spe.append("inizio pallina" if e.has("inizio_pallina") else "%s/%s" % [e.get("id", ""), e.get("evento", "")])
		out["timer"] += 1
		if not stampa:
			continue
		print("MECCANICHE agganciato timer=%s (%d ms): all'inizio %s, acceso da %s, spento da %s; %d pezzi che girano, %d luci" % [
			n, int(t.get("intervallo_ms", 0)), "ACCESO" if bool(t.get("iniziale", false)) else "spento",
			", ".join(PackedStringArray(acc)) if not acc.is_empty() else "-",
			", ".join(PackedStringArray(spe)) if not spe.is_empty() else "-",
			(t.get("gira", []) as Array).size(), (t.get("luci", []) as Array).size()])
	if stampa:
		for riga in out["non_agganciate"]:
			print("MECCANICHE non agganciato %s" % str(riga))
	return out

## R11C: mette nel tavolo i MECCANISMI a due stati che si possono comandare (pezzo del nostro tavolo, collisione o buca).
## Restituisce le voci pronte per il gioco: {"nome", "perno", "iniziale": "su"|"giu", "pezzi", "stati": {…}}.
static func _aggancia_meccanismi(desc: Dictionary, letto: Dictionary, out: Dictionary, stampa: bool) -> Array:
	var elenco: Array = []
	for v in (letto.get("meccanismi", []) as Array):
		if not v is Dictionary:
			continue
		var pezzi: Array = []
		for x in (v.get("pezzi", []) as Array):
			if not x is Dictionary:
				continue
			if bool(x.get("applica", false)):
				pezzi.append(x)
			elif bool(x.get("cambia", false)):
				out["non_agganciate"].append("meccanismo %s: «%s» (%s) non si comanda nel nostro tavolo (%s)" % [
					str(v.get("nome", "")), str(x.get("vpx", "")), str(x.get("cosa", "")),
					"pezzo non importato" if str(x.get("lista", "")) == "" else "pezzo che il motore non sa accendere"])
		var stati := {}
		var applicabili := {}
		for x in pezzi:
			applicabili[str(x.get("vpx", ""))] = true
		for l in ["su", "giu"]:
			var st: Dictionary = ((v.get("stati", {}) as Dictionary).get(l, {}) as Dictionary)
			var cm: Array = []
			for c in (st.get("comandi", []) as Array):
				if c is Dictionary and applicabili.has(str(c.get("vpx", ""))):
					cm.append(c)
			stati[l] = {"sub": st.get("sub", []), "eventi": st.get("eventi", []), "tutte": bool(st.get("tutte", false)),
				"cond": str(st.get("cond", "")), "comandi": cm}
		if (stati["su"]["comandi"] as Array).is_empty() and (stati["giu"]["comandi"] as Array).is_empty():
			out["non_agganciate"].append("meccanismo %s: nessuno dei pezzi comandati dallo script è nel nostro tavolo" % str(v.get("nome", "")))
			continue
		elenco.append({"nome": str(v.get("nome", "")), "perno": str(v.get("perno", "")),
			"iniziale": str(v.get("iniziale", "su")), "pezzi": pezzi, "stati": stati})
		out["meccanismi"] += 1
		if stampa:
			print("MECCANICHE agganciato meccanismo=%s (perno «%s»): all'inizio %s; SU con %s da %s%s, GIÙ con %s da %s%s; %d pezzi comandati" % [
				str(v.get("nome", "")), str(v.get("perno", "")), "SU" if str(v.get("iniziale", "su")) == "su" else "GIÙ",
				_nomi_eventi((stati["su"] as Dictionary).get("eventi", [])), _nomi_sub((stati["su"] as Dictionary).get("sub", [])),
				(" (%s)" % str((stati["su"] as Dictionary).get("cond", ""))) if str((stati["su"] as Dictionary).get("cond", "")) != "" else "",
				_nomi_eventi((stati["giu"] as Dictionary).get("eventi", [])), _nomi_sub((stati["giu"] as Dictionary).get("sub", [])),
				(" (%s)" % str((stati["giu"] as Dictionary).get("cond", ""))) if str((stati["giu"] as Dictionary).get("cond", "")) != "" else "",
				pezzi.size()])
	return elenco

## Gli eventi di una voce, in parole («pezzo/evento», «inizio pallina», con il ritardo dei timer).
static func _nomi_eventi(lista) -> String:
	if not lista is Array or (lista as Array).is_empty():
		return "niente di riconosciuto"
	var parti: Array = []
	for e in lista:
		if not e is Dictionary:
			continue
		var t := str(e.get("id", "")) + "/" + str(e.get("evento", "")) if not e.has("inizio_pallina") else "inizio pallina"
		if int(e.get("dopo_ms", 0)) > 0:
			t += " dopo %d ms" % int(e.get("dopo_ms", 0))
		parti.append(t)
	return ", ".join(PackedStringArray(parti))

## I nomi delle Sub in minuscolo, in fila.
static func _nomi_sub(lista) -> String:
	if not lista is Array:
		return "-"
	var parti: Array = []
	for s in lista:
		parti.append(str(s))
	return ", ".join(PackedStringArray(parti)) if not parti.is_empty() else "-"

## I comandi di una scrittura di pezzo: `PEZZO.Collidable/IsDropped/Enabled = 0/1`, `PEZZO.RotateToEnd/RotateToStart`.
## {} se l'istruzione non è una di queste.
static func _comando(testo: String) -> Dictionary:
	var st := testo.strip_edges()
	var m := RegEx.create_from_string("(?i)^(\\w+)\\.(collidable|isdropped|enabled)\\s*=\\s*(1|true|0|false)\\s*$").search(st)
	if m != null:
		var cosa: String = {"collidable": "solido", "isdropped": "abbassato", "enabled": "abilitato"}[m.get_string(2).to_lower()]
		return {"pezzo": m.get_string(1).to_lower(), "nome": m.get_string(1), "cosa": cosa,
			"valore": m.get_string(3).to_lower() in ["1", "true"]}
	var r := RegEx.create_from_string("(?i)^(\\w+)\\.rotate(toend|tostart)\\s*$").search(st)
	if r != null:
		return {"pezzo": r.get_string(1).to_lower(), "nome": r.get_string(1), "cosa": "ruota",
			"valore": r.get_string(2).to_lower() == "toend"}
	return {}

## R11C: i due stati di un meccanismo. Due Sub che scrivono lo STESSO pezzo con valori opposti sono il «su» e il «giù»
## (quello con valore vero è il «su»). Per ogni lato: gli eventi che lo chiamano (classificazione di R11A), se valgono
## tutti insieme (`tutte`: la Sub è chiamata da una sola routine e la chiamata sta dentro un `If … Then`), e la
## condizione in parole. I pezzi comandati sono SOLO quelli scritti in tutti e due i lati: uno scritto in un lato solo non
## si può comandare (non si sa come deve stare nell'altro) e viene dichiarato.
static func _meccanismi(subs: Dictionary, mappa: Dictionary, chiamanti: Dictionary, creano: Dictionary,
		parti: Dictionary, intervalli: Dictionary, caricamento: Dictionary, out: Dictionary,
		id_di: Dictionary, liste: Dictionary, gia: Dictionary, abbattibili: Dictionary,
		creano_diretto: Dictionary) -> Array:
	var comandi := {}                          # Sub → [comando] (solo fuori dalle condizioni)
	for s in subs:
		for b in RegoleScriptVPX._blocchi(subs[s]):
			var c := _comando(str(b["testo"]))
			if c.is_empty():
				continue
			var tipo := str((parti.get(str(c["pezzo"]), {}) as Dictionary).get("$type", ""))
			if tipo == "" or tipo == "timer":
				continue                       # non è un pezzo del pack, oppure è un timer (lo legge R11A)
			if not (b["pila"] as Array).is_empty():
				continue                       # scritto dentro una condizione di QUESTA Sub: non si sa quando
			if not comandi.has(str(s)):
				comandi[str(s)] = []
			(comandi[str(s)] as Array).append(c)
	if comandi.size() < 2:
		return []
	var per_pezzo := {}                        # pezzo → {Sub: comando}
	for s in comandi:
		for c in (comandi[s] as Array):
			if not per_pezzo.has(str(c["pezzo"])):
				per_pezzo[str(c["pezzo"])] = {}
			(per_pezzo[str(c["pezzo"])] as Dictionary)[str(s)] = c
	var perni: Array = []
	for p in per_pezzo:
		var si: Array = []
		var no: Array = []
		for s in per_pezzo[p]:
			if bool(((per_pezzo[p] as Dictionary)[s] as Dictionary).get("valore", false)):
				si.append(str(s))
			else:
				no.append(str(s))
		if si.is_empty() or no.is_empty():
			continue
		perni.append({"pezzo": p, "si": si, "no": no, "tavolo": id_di.has(p)})
	# prima i pezzi che sono nel nostro tavolo (sono quelli che si possono comandare)
	perni.sort_custom(func(a, b): return (0 if bool(a["tavolo"]) else 1) < (0 if bool(b["tavolo"]) else 1))
	var fatti := {}
	var elenco: Array = []
	for per in perni:
		if fatti.has(str(per["pezzo"])):
			continue
		var m_si := _comandi_di(comandi, per["si"])
		var m_no := _comandi_di(comandi, per["no"])
		var ev_si := _eventi_stato(per["si"], subs, mappa, chiamanti, creano, intervalli, creano_diretto)
		var ev_no := _eventi_stato(per["no"], subs, mappa, chiamanti, creano, intervalli, creano_diretto)
		if (ev_si["eventi"] as Array).is_empty() or (ev_no["eventi"] as Array).is_empty():
			fatti[str(per["pezzo"])] = true    # non è un meccanismo da seguire: non si ritenta con lo stesso perno
			continue
		var pezzi: Array = []
		var solo_uno: Array = []
		var con_regola: Array = []
		for p in m_si:
			if not m_no.has(p):
				solo_uno.append(p)
				continue
			var a: Dictionary = m_si[p]
			var b: Dictionary = m_no[p]
			if str(a["cosa"]) != str(b["cosa"]):
				solo_uno.append(p)
				continue
			var lista := str(liste.get(p, ""))
			var applica := (str(a["cosa"]) == "solido" and lista in ["rampe", "muri", "porte"]) \
				or (str(a["cosa"]) == "abilitato" and lista == "buche")
			# un bersaglio ABBATTIBILE lo abbassa e lo rialza già il motore (`bersagli_giu`, il rialzo del gruppo): lo
			# script che scrive `IsDropped` su quel bersaglio non è una seconda regola da aggiungere
			var regola := str(gia.get(p, ""))
			if regola == "" and str(a["cosa"]) == "abbassato" and bool(abbattibili.get(p, false)):
				regola = "bersaglio abbattibile: lo abbassa e lo rialza già il motore"
			if regola != "":
				con_regola.append(p)
				continue
			pezzi.append({"vpx": p, "id": str(id_di.get(p, "")), "cosa": str(a["cosa"]), "lista": lista,
				"su": bool(a["valore"]), "giu": bool(b["valore"]), "applica": applica and str(id_di.get(p, "")) != "",
				"cambia": bool(a["valore"]) != bool(b["valore"])})
		for p in m_no:
			if not m_si.has(p):
				solo_uno.append(p)
		if not pezzi.any(func(x): return bool(x["cambia"])):
			# niente da comandare: il perno e i suoi pezzi si segnano come visti (non si ritenta con un altro perno) e
			# NON si stampa altro rumore: solo la riga dei pezzi che hanno già la loro regola
			fatti[str(per["pezzo"])] = true
			for p in m_si:
				fatti[str(p)] = true
			for p in m_no:
				fatti[str(p)] = true
			for p in con_regola:
				var perche := str(gia.get(p, ""))
				if perche == "":
					perche = "bersaglio abbattibile: lo abbassa e lo rialza già il motore"
				out["non_agganciate"].append("meccanismo %s: «%s» ha già la sua regola (%s), quindi il meccanismo non lo comanda" % [
					str(per["pezzo"]), p, perche])
			continue
		var voce := {"nome": str(per["pezzo"]), "perno": str(per["pezzo"]), "pezzi": pezzi,
			"stati": {
				"su": {"sub": per["si"], "eventi": ev_si["eventi"], "tutte": bool(ev_si["tutte"]),
					"cond": str(ev_si["cond"]), "comandi": _comandi_applicabili(m_si, pezzi)},
				"giu": {"sub": per["no"], "eventi": ev_no["eventi"], "tutte": bool(ev_no["tutte"]),
					"cond": str(ev_no["cond"]), "comandi": _comandi_applicabili(m_no, pezzi)}},
			"iniziale": _stato_iniziale(pezzi, parti, caricamento)}
		elenco.append(voce)
		for x in pezzi:
			fatti[str(x["vpx"])] = true
		for p in solo_uno:
			if gia.has(p) or str((parti.get(p, {}) as Dictionary).get("$type", "")) == "timer":
				continue
			if str(id_di.get(p, "")) == "":
				continue
			out["non_agganciate"].append("meccanismo %s: il pezzo «%s» è scritto in un lato solo (%s): non so come deve stare nell'altro stato, quindi non lo comando" % [
				str(per["pezzo"]), p, ", ".join(PackedStringArray((per["si"] if m_si.has(p) else per["no"]).map(func(x): return str(x))))])
	return elenco

## I comandi scritti dalle Sub di un lato: pezzo → comando (l'ultimo vince).
static func _comandi_di(comandi: Dictionary, subs_lato: Array) -> Dictionary:
	var out := {}
	for s in subs_lato:
		for c in (comandi.get(str(s), []) as Array):
			if c is Dictionary:
				out[str(c["pezzo"])] = c
	return out

## I comandi di un lato che il gioco sa applicare, nella forma {"id", "vpx", "cosa", "valore"}.
static func _comandi_applicabili(m: Dictionary, pezzi: Array) -> Array:
	var out: Array = []
	for x in pezzi:
		if not bool((x as Dictionary).get("applica", false)):
			continue
		var p := str(x["vpx"])
		if not m.has(p):
			continue
		out.append({"id": str(x["id"]), "vpx": p, "cosa": str(x["cosa"]),
			"valore": bool((m[p] as Dictionary).get("valore", false))})
	return out

## R11C: gli eventi di un lato del meccanismo, e se valgono TUTTI INSIEME. Vale «tutte» quando la Sub è chiamata da UNA
## sola routine e la chiamata sta dentro un `If … Then` (la condizione su più luci/pezzi: `If A.State + B.State = 3`).
## In quel caso gli eventi sono le parti di quella condizione (i colpi che la soddisfano), non tre alternative.
static func _eventi_stato(subs_lato: Array, subs: Dictionary, mappa: Dictionary, chiamanti: Dictionary,
		creano: Dictionary, intervalli: Dictionary, creano_diretto: Dictionary) -> Dictionary:
	var eventi: Array = []
	var tutte := false
	var cond := ""
	for s in subs_lato:
		for e in _eventi_di(str(s), mappa, chiamanti, creano, {}, intervalli, 0, true, 0, creano_diretto):
			if not _ha_evento(eventi, e):
				eventi.append(e)
		var ch: Array = chiamanti.get(str(s), [])
		if ch.size() != 1:
			continue
		var c := str(ch[0])
		var testo := _condizione_della_chiamata(subs, c, str(s))
		if testo == "":
			continue
		if _eventi_di(c, mappa, chiamanti, creano, {}, intervalli, 0, true, 0, creano_diretto).size() >= 2:
			tutte = true
			cond = testo
	return {"eventi": eventi, "tutte": tutte, "cond": cond}

## La condizione che racchiude la chiamata a `chiamata` dentro il corpo di `chiamante` ("" se non c'è): il testo dell'If.
static func _condizione_della_chiamata(subs: Dictionary, chiamante: String, chiamata: String) -> String:
	if not subs.has(chiamante):
		return ""
	var nome := chiamata.to_lower()
	for b in RegoleScriptVPX._blocchi(subs[chiamante]):
		var t := str(b["testo"]).strip_edges().to_lower()
		if not (t == nome or t.begins_with(nome + " ") or t.begins_with(nome + "(")):
			continue
		var testo := ""
		for c in (b["pila"] as Array):
			if c is Dictionary and str(c.get("tipo", "")) == "if":
				testo = str(c.get("testo", ""))
		return testo
	return ""

## Lo stato di partenza del meccanismo: quello che danno il pack e il codice di caricamento (il lato che combacia con più
## pezzi). In parità «su» (cioè il pezzo solido/acceso: non si apre niente per sbaglio).
static func _stato_iniziale(pezzi: Array, parti: Dictionary, caricamento: Dictionary) -> String:
	var punti := {"su": 0, "giu": 0}
	for x in pezzi:
		if not bool((x as Dictionary).get("cambia", false)):
			continue
		var v = _valore_iniziale(str(x["vpx"]), str(x["cosa"]), parti, caricamento)
		if v == null:
			continue
		if bool(v) == bool(x["su"]):
			punti["su"] = int(punti["su"]) + 1
		else:
			punti["giu"] = int(punti["giu"]) + 1
	return "giu" if int(punti["giu"]) > int(punti["su"]) else "su"

## Il valore che il pezzo ha all'inizio, dalle proprietà del pack o dal codice di caricamento (null = non si sa).
static func _valore_iniziale(pezzo: String, cosa: String, parti: Dictionary, caricamento: Dictionary):
	var prop := str({"solido": "collidable", "abbassato": "isdropped", "abilitato": "enabled"}.get(cosa, ""))
	if prop == "":
		return null
	if caricamento.has(pezzo + "|" + prop):
		return bool(caricamento[pezzo + "|" + prop])
	if not parti.has(pezzo):
		return null
	var p: Dictionary = parti[pezzo]
	match prop:
		"collidable":
			return bool(p.get("collidable", true))
		"isdropped":
			return bool(p.get("is_dropped", false))
	return bool(p.get("enabled", true))

## R11C: le BUCHE che TRATTENGONO la pallina. Il `<buca>_hit` accende un timer e il corpo di `<timer>_timer` fa
## `<buca>.Kick angolo, forza[, inclinazione]` (la pallina riparte dalla stessa buca dopo l'intervallo del timer); se nel
## corpo c'è anche `AddMultiball n` quelle palline in più entrano in gioco. La buca che DISTRUGGE la pallina è un ritorno
## e la legge già R6: qui non si tocca.
static func _attese_buche(timer: Dictionary, subs: Dictionary, id_di: Dictionary, buche: Dictionary,
		meccanismi: Array, con_ritorno: Dictionary, esiti: Dictionary) -> Array:
	var out: Array = []
	var re_kick := RegEx.create_from_string("(?i)(\\w+)\\.kick\\s*\\(?\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)(?:\\s*,\\s*(-?[\\d.]+))?")
	var re_mb := RegEx.create_from_string("(?i)\\baddmultiball\\s*\\(?\\s*(\\d+)")
	var re_distruggi := RegEx.create_from_string("(?i)\\b(\\w+)\\.destroyball\\b")
	# le Sub dei meccanismi: una buca che trattiene la pallina conta solo se il suo timer FA CAMBIARE lo stato del tavolo
	# (chiama una Sub di un meccanismo). Una buca che ha già il suo ritorno (R6) non si tocca: sarebbe una seconda regola.
	var subs_mecc := {}
	for v in meccanismi:
		if not v is Dictionary:
			continue
		for l in ["su", "giu"]:
			var st: Dictionary = ((v.get("stati", {}) as Dictionary).get(l, {}) as Dictionary)
			for s in (st.get("sub", []) as Array):
				subs_mecc[str(s).to_lower()] = true
	var re_subs_mecc = null
	if not subs_mecc.is_empty():
		re_subs_mecc = RegEx.create_from_string("(?i)\\b(" + "|".join(PackedStringArray(subs_mecc.keys())) + ")\\b")
	for n in timer:
		var t: Dictionary = timer[n]
		if int(t.get("intervallo_ms", 0)) <= 0:
			continue
		var corpo: Array = subs.get(str(n) + "_timer", []) as Array
		if corpo.is_empty():
			continue
		var testo := "\n".join(corpo.map(func(x): return str(x))).to_lower()
		var mk := re_kick.search(testo)
		if mk == null:
			continue
		var buca_vpx := mk.get_string(1).to_lower()
		if not buche.has(buca_vpx):
			continue
		if con_ritorno.has(buca_vpx):
			# la buca ha già il suo ritorno (R6): non le si mette sopra una seconda regola
			esiti["non_agganciate"].append("buca %s: il timer «%s» la ricalcia ma la buca ha già il suo ritorno fra buche: non si tocca" % [
				buca_vpx, str(n)])
			continue
		var md := re_distruggi.search(testo)
		if md != null and str(md.get_string(1)).to_lower() == buca_vpx:
			continue                        # distrugge la pallina: è un ritorno (R6)
		# il timer che la ricalcia deve far cambiare lo stato del tavolo (una Sub di un meccanismo): altrimenti è una buca
		# che ha già il suo comportamento (la sua uscita) e resta com'è
		var cambia_stato := re_subs_mecc != null and re_subs_mecc.search(testo) != null
		if not cambia_stato:
			esiti["non_agganciate"].append("buca %s: il timer «%s» (%d ms) la ricalcia ma non fa cambiare lo stato del tavolo (la buca ha già il suo comportamento: uscita e calcio suoi): resta com'è" % [
				buca_vpx, str(n), int(t.get("intervallo_ms", 0))])
			continue
		var nostra := str(id_di.get(buca_vpx, ""))
		var entra := false
		for e in (t.get("accende", []) as Array):
			if e is Dictionary and not e.has("inizio_pallina") and nostra != "" and str(e.get("id", "")) == nostra:
				entra = true
		if not entra:
			continue                        # il timer non lo accende quella buca: non è la pallina che ci entra
		var mb := 0
		var mm := re_mb.search(testo)
		if mm != null:
			mb = int(mm.get_string(1))
		out.append({"vpx": buca_vpx, "buca": buca_vpx, "tempo_ms": int(t.get("intervallo_ms", 0)),
			"angolo": float(mk.get_string(2)), "forza": float(mk.get_string(3)),
			"inclinazione": float(mk.get_string(4)) if mk.get_string(4) != "" else 0.0,
			"multiball": mb, "timer": str(n)})
	return out

## R11C: le Sub che creano DAVVERO una pallina (`createball`), senza la chiusura transitiva di `_subs_che_creano`.
static func _creano_diretto(subs: Dictionary) -> Dictionary:
	var out := {}
	var re_crea := RegEx.create_from_string("(?i)create(?:sized)?ball")
	for s in subs:
		for r in subs[s]:
			if re_crea.search(str(r)) != null:
				out[str(s)] = true
				break
	return out

## R11C: i pezzi che HANNO GIÀ una regola nel nostro tavolo (nome VPX minuscolo → perché). Il meccanismo nuovo non li
## comanda: due regole sullo stesso pezzo sono un doppio comando. Sono: le porte automatiche (G6-F: si aprono e si
## richiudono con i sensori), i cambi di stato che il motore già rifà da solo (`stati_pezzi` agganciati a un colpo o con il
## ritorno a tempo), le buche di R11A e le buche con il loro ritorno fra buche (R6).
static func _gia_comandati(desc: Dictionary, out: Dictionary) -> Dictionary:
	var gia := {}
	for p in (desc.get("porte", []) as Array):
		if p is Dictionary and str(p.get("vpx", "")) != "":
			gia[str(p["vpx"]).to_lower()] = "porta automatica dello script (si apre e si richiude con i sensori)"
	var sv = desc.get("vpx_script", {})
	if sv is Dictionary:
		for e in (sv.get("stati_pezzi", []) as Array):
			if not e is Dictionary:
				continue
			var come := str(e.get("aggancio", ""))
			if bool(e.get("auto", false)) or (come == "colpo" and str(e.get("cosa", "")) in ["solido", "abbassato"]):
				gia[str(e.get("vpx_id", ""))] = "cambio di stato già comandato dalle regole dello script («%s»)" % str(e.get("da", ""))
	for b in (out.get("buche", []) as Array):
		if b is Dictionary:
			gia[str(b.get("vpx", "")).to_lower()] = "buca già comandata da R11A (abilita/spenge dallo script)"
	for r in (desc.get("ritorni", []) as Array):
		if not r is Dictionary:
			continue
		for n in (r.get("vpx", []) as Array):
			gia[str(n).to_lower()] = "buca del ritorno fra buche (R6)"
	return gia

## R11C: i bersagli ABBATTIBILI del tavolo (nome VPX minuscolo → true): li abbassa e li rialza già il motore.
static func _abbattibili(desc: Dictionary) -> Dictionary:
	var out := {}
	for b in (desc.get("bersagli", []) as Array):
		if b is Dictionary and bool(b.get("abbattibile", false)) and str(b.get("vpx", "")) != "":
			out[str(b["vpx"]).to_lower()] = true
	return out

## R11C: i nomi VPX delle buche che hanno già il loro ritorno fra buche (R6, `desc["ritorni"]`).
static func _nomi_ritorni(desc: Dictionary) -> Dictionary:
	var out := {}
	for r in (desc.get("ritorni", []) as Array):
		if not r is Dictionary:
			continue
		for n in (r.get("vpx", []) as Array):
			out[str(n).to_lower()] = true
	return out

## Il tipo di elenco del tavolo in cui sta ogni pezzo (nome VPX minuscolo → «rampe», «muri», «buche», …).
static func _liste(desc: Dictionary) -> Dictionary:
	var out := {}
	for k in desc:
		if not desc[k] is Array:
			continue
		for e in desc[k]:
			if e is Dictionary and str(e.get("vpx", "")) != "":
				out[str(e["vpx"]).to_lower()] = str(k)
	return out
