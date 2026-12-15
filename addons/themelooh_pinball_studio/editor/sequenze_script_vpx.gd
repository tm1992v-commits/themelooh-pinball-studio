# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## SEQUENZE DI LUCI DI UN TAVOLO VPX, lette dal tavolo e dallo script (R8H, 06/12/2026, R3).
## In Visual Pinball X le sequenze di luci sono pezzi (`parts/LightSeq*.json`): ognuna anima un GRUPPO di luci
## (una «collection» del tavolo: `aLights`, `aGiLights`, …) con le animazioni SeqUpOn, SeqLeftOn, SeqBlinking,
## SeqRandom… e lo script del tavolo le fa partire da routine diverse (attesa, effetti delle regole, tilt).
## Qui si LEGGE il tavolo in formato aperto (niente si esegue, niente si copia) e si scrive nel nostro tavolo
## `desc["sequenze_luci"]`:
##   {"nome", "collection", "intervallo" (ms), "griglia": [w, h], "centro_griglia": [x, y],
##    "luci": [{"id" (id dell'editor), "cella": [ix, iy]}], "# non_trovate": [nomi VPX non nel tavolo],
##    "chiamate": [{"sub", "anim" (numero di VPX), "nome", "coda", "ripeti", "pausa", "intervallo", "momento"}],
##    "momenti": [elenco], "motivi": [cose non lette]}
## Il MOMENTO di una chiamata (regola generale, niente nomi di tavoli: D-029):
##   - `attesa`   la chiamata è nella parte d'attesa dello script (Sub che contiene «attract», la Sub che avvia le
##                sequenze): è il modo attesa del nostro gioco;
##   - `tilt`     la chiamata è raggiungibile dalla routine del tilt (es. «CheckTilt» → «DisableTable»);
##   - `effetto`  la chiamata sta in una routine di regole (evento di un pezzo, timer, o una Sub richiamata da altre);
##   - `sconosciuto` quando non è sicuro: si salva lo stesso, mai perso in silenzio.
## Una chiamata dentro `<Sequenza>_PlayDone` NON decide il momento: eredita il momento di chi avvia per primo quella
## sequenza fuori dal PlayDone (`"playdone": true`, `"riavvii": [sequenze]`): non parte con il modo attesa, ma quando
## la sequenza ha finito (è il `FireVoidEvent(DISPID_LightSeqEvents_PlayDone)` di lightseq.cpp).
## Il DISEGNO delle animazioni è in grafica/sequenze_luci.gd (riscrittura di src/parts/lightseq.cpp, GPLv3+).
## Il riconoscitore dello script è quello dei suoni (SuoniScriptVPX: Sub, routine d'aiuto, parametri): riusato, non
## riscritto.
class_name SequenzeScriptVPX

const MM := ImportaVPX.MM
## LIGHTSEQGRIDSCALE di VPX (src/core/stdafx.h): una cella della griglia delle sequenze ogni 20 unità VPX.
const CELLA := 20.0
## Nomi delle Sub che fanno parte del modo attesa (poi si propaga a ciò che chiamano).
const PAROLE_ATTESA := ["attract", "startlightseq"]

## Legge il tavolo VPX (cartella del pack) e restituisce le sequenze con le chiamate dello script.
static func analizza(pack: String, desc: Dictionary) -> Dictionary:
	var out := {"sequenze": [], "motivi": [], "luci_non_trovate": {}, "chiamate": 0, "effetti": 0, "dichiarati": []}
	var parti := _parti_lightseq(pack)
	if parti.is_empty():
		return out
	var raccolte := SuoniScriptVPX._raccolte(pack)
	# griglia delle posizioni: come lightseq.cpp (RenderSetup), dalle misure del tavolo in unità VPX
	var dim: Vector2 = desc.get("dimensioni", Vector2(514, 1142))
	var tv := Vector2(desc.get("vpx_tavolo", dim / MM))
	var gw := floori(float(int(tv.x)) / CELLA)
	var gh := floori(float(int(tv.y)) / CELLA)
	var nostre := _luci_nostre(desc)
	# lo script: si riusa il lettore dei suoni (Sub, firme, routine d'aiuto)
	var lett := {"subs": {}, "firme": {}}
	var fs := pack.path_join("script.vbs")
	if FileAccess.file_exists(fs):
		lett = SuoniScriptVPX._script(FileAccess.get_file_as_string(fs))
	var chiamate := _chiamate(lett, parti.keys())
	# R10E (07/12): le ROUTINE D'AIUTO con un parametro (`Select Case n` → `<sequenza>.Play …`) sono MODELLI di chiamata,
	# non chiamate: le loro righe non si contano come chiamate del tavolo (le chiamate vere sono i punti in cui lo script
	# scrive `Routine 1`, che qui sotto diventano gli effetti agganciati).
	var aiuti := _aiuti_select_case(lett, parti.keys())
	if not aiuti.is_empty():
		chiamate = chiamate.filter(func(c): return not aiuti.has(str(c["sub"])))
	var momenti := _momenti(lett, parti.keys())
	# le chiamate dentro `<Sequenza>_PlayDone` ereditano il momento (e diventano i «riavvii» della sequenza)
	_momenti_playdone(lett, momenti, chiamate, parti.keys())
	# R10E: gli EFFETTI delle regole (a quale momento di gioco parte ogni chiamata) — vedi `_effetti`.
	_effetti(pack, desc, lett, chiamate, aiuti, momenti, out)
	out["chiamate"] = chiamate.size()
	var solo_playdone: Dictionary = momenti["da_playdone"]
	var riavvii: Dictionary = momenti["riavvii"]
	var non_trovate := {}
	for nome in parti:
		var p: Dictionary = parti[nome]
		var coll := str(p.get("collection", "")).to_lower()
		var luci: Array = []
		var mancanti: Array = []
		for m in (raccolte.get(coll, []) as Array):
			var n := _nostra_luce(nostre, str(m))
			if n.is_empty():
				if not mancanti.has(str(m)):
					mancanti.append(str(m))
				continue
			var pos: Vector2 = n["pos"]
			var vpx := pos / MM
			var ix := floori(vpx.x / CELLA)
			var iy := floori(vpx.y / CELLA)
			if ix < 0 or ix >= gw or iy < 0 or iy >= gh:
				ix = -1                     # fuori dalla griglia: la sequenza la tocca solo con «tutto acceso»
				iy = -1
			luci.append({"id": str(n["id"]), "cella": [ix, iy]})
		if not mancanti.is_empty():
			non_trovate[nome] = mancanti
		var ch_seq: Array = []
		var mm: Array = []
		var motivi: Array = []
		for c in chiamate:
			if str(c["seq"]) != nome:
				continue
			var voce := {"sub": str(c["sub"]), "anim": int(c["anim"]), "nome": str(c["nome"]),
				"coda": int(c["coda"]), "ripeti": int(c["ripeti"]), "pausa": int(c["pausa"]),
				"intervallo": int(c["intervallo"]), "momento": str(c.get("momento", _momento(str(c["sub"]), momenti, lett))),
				"playdone": solo_playdone.has(str(c["sub"])),
				"riavvii": ((riavvii.get(str(c["sub"]), []) as Array) as Array).duplicate()}
			if c.has("eventi") and not (c["eventi"] as Array).is_empty():
				voce["eventi"] = (c["eventi"] as Array).duplicate()
				if str(c.get("routine", "")) != "":
					voce["routine"] = str(c["routine"])
					voce["caso"] = int(c.get("caso", 0))
				out["effetti"] = int(out["effetti"]) + 1
			if int(voce["anim"]) < 0:
				motivi.append("in «%s»: «StopPlay» (si ferma la sequenza, nessuna animazione)" % voce["sub"])
				continue
			ch_seq.append(voce)
			if not mm.has(voce["momento"]):
				mm.append(voce["momento"])
		out["sequenze"].append({
			"nome": nome, "collection": str(p.get("collection", "")),
			"intervallo": maxi(1, int(p.get("update_interval", 25))),
			"griglia": [gw, gh], "centro_griglia": [floori(float(p.get("center_x", 0.0)) / CELLA), floori(float(p.get("center_y", 0.0)) / CELLA)],
			"luci": luci, "non_trovate": mancanti, "chiamate": ch_seq, "momenti": mm, "motivi": motivi})
	out["luci_non_trovate"] = non_trovate
	out["motivi"] = out["motivi"] + _motivi_generali(pack, parti, raccolte)
	return out

## I pezzi «lightseq» del pack: nome (come nel file, il nome che usa lo script) -> dati.
static func _parti_lightseq(pack: String) -> Dictionary:
	var out := {}
	if pack == "":
		return out
	var d := pack.path_join("parts")
	if not DirAccess.dir_exists_absolute(d):
		return out
	for f in DirAccess.get_files_at(d):
		if f.get_extension().to_lower() != "json":
			continue
		var p = JSON.parse_string(FileAccess.get_file_as_string(d.path_join(f)))
		if not p is Dictionary or str(p.get("$type", "")) != "lightseq":
			continue
		out[f.get_basename()] = p
	return out

## Le NOSTRE luci (inserti e luci grandi) per nome VPX (minuscolo) e per id.
static func _luci_nostre(desc: Dictionary) -> Dictionary:
	var out := {}
	for k in ["inserti", "luci_grandi"]:
		for e in desc.get(k, []):
			if not e is Dictionary or not e.has("pos"):
				continue
			var n := str(e.get("vpx", "")).to_lower()
			if n != "":
				out[n] = {"id": str(e.get("id", "")), "pos": Vector2(e["pos"])}
			# le luci disegnate nell'editor non hanno un nome VPX: si cercano per id (come ImportaCottura._trova)
			out["#" + str(e.get("id", ""))] = {"id": str(e.get("id", "")), "pos": Vector2(e["pos"])}
	return out

static func _nostra_luce(nostre: Dictionary, nome_vpx: String) -> Dictionary:
	var n := nome_vpx.to_lower()
	if nostre.has(n):
		return nostre[n]
	var id := n.validate_filename().replace(" ", "_").replace("-", "_")
	return nostre.get("#" + id, {})

## UNA istruzione dello script che tocca una sequenza: `<Sequenza>.UpdateInterval = N` (aggiorna il passo corrente,
## come in VPX dove la proprietà resta sul pezzo di sequenza finché non cambia) oppure `<Sequenza>.Play …` / `.StopPlay`.
## {} se l'istruzione non c'entra; {"aggiorna": true} se ha solo cambiato l'intervallo; altrimenti {"voce": {...}}.
static func _istruzione_seq(t: String, nomi_seq: Array, passo: Dictionary) -> Dictionary:
	var re := RegEx.create_from_string("(?i)\\b([a-z_]\\w*)\\s*\\.\\s*(play|stopplay|updateinterval)\\b(.*)$")
	var m := re.search(t)
	if m == null:
		return {}
	var seq := _sequenza(str(m.get_string(1)), nomi_seq)
	if seq == "":
		return {}
	var cosa := str(m.get_string(2)).to_lower()
	var resto := str(m.get_string(3)).strip_edges()
	if cosa == "updateinterval":
		var mn := RegEx.create_from_string("^\\s*=?\\s*(-?\\d+)").search(resto)
		if mn != null:
			passo[seq] = maxi(1, int(mn.get_string(1)))
		return {"aggiorna": true}
	if cosa == "stopplay":
		return {"voce": {"seq": seq, "anim": -1, "nome": "StopPlay", "coda": 0, "ripeti": 1, "pausa": 0,
			"intervallo": int(passo.get(seq, 0))}}
	var args: Array = SuoniScriptVPX._argomenti_musica(resto)
	if args.is_empty():
		return {}
	var nome_anim := str(args[0]).strip_edges()
	return {"voce": {"seq": seq, "anim": SequenzeLuci.animazione(nome_anim), "nome": SequenzeLuci.nome_animazione(nome_anim),
		"coda": _intero(args, 1), "ripeti": _intero(args, 2), "pausa": _intero(args, 3),
		"intervallo": int(passo.get(seq, 0))}}

## Le chiamate `<Sequenza>.Play …` dello script, in ordine di script, con i parametri e il passo (UpdateInterval).
static func _chiamate(lett: Dictionary, nomi_seq: Array) -> Array:
	var out: Array = []
	var subs: Dictionary = lett["subs"]
	for s in subs:
		var passo := {}                     # intervallo corrente per ogni sequenza, dentro questa Sub
		for riga in subs[s]:
			for ist in str(riga).split(":"):
				var t := str(ist).strip_edges()
				if t == "":
					continue
				var r := _istruzione_seq(t, nomi_seq, passo)
				if r.is_empty() or not r.has("voce"):
					continue
				var v: Dictionary = r["voce"]
				v["sub"] = s
				out.append(v)
	return out

# ============================================================ R10E (07/12/2026) EFFETTI DELLE REGOLE
## LE ROUTINE D'AIUTO CON UN PARAMETRO (regola generale, niente nomi fissi: D-029). È una routine d'aiuto delle sequenze
## quella che ha UN solo parametro e dentro `Select Case <quel parametro>` fa `<sequenza>.Play …` (con eventuale
## `<sequenza>.UpdateInterval = v` prima): il caso `k` della tabella dice cosa fare quando lo script scrive
## `Routine k`. Restituisce {routine (minuscolo) → {"casi": {k: [voce…]}}} — `-1` = il `Case Else`.
static func _aiuti_select_case(lett: Dictionary, nomi_seq: Array) -> Dictionary:
	var out := {}
	var subs: Dictionary = lett["subs"]
	var firme: Dictionary = lett["firme"]
	var re_sel := RegEx.create_from_string("(?i)^select\\s+case\\s+([a-z_]\\w*)\\s*$")
	var re_fine := RegEx.create_from_string("(?i)^end\\s+select\\b")
	var re_caso := RegEx.create_from_string("(?i)^case\\s+(.+)$")
	var re_intero := RegEx.create_from_string("^-?\\d+$")
	var re_else := RegEx.create_from_string("(?i)^else\\s*$")
	for s in subs:
		var par: Array = firme.get(s, [])
		if par.size() != 1:
			continue
		var nome_par := str(par[0]).strip_edges().to_lower()
		if nome_par == "":
			continue
		var dentro := false
		var casi_caso: Array = []            # i valori del Case corrente (vuoto = nessuno)
		var caso := -2                       # -2 = non siamo in un Case, -1 = Case Else, -3 = caso non numerico
		var passo := {}
		var casi := {}
		for riga in subs[s]:
			for ist in str(riga).split(":"):
				var t := str(ist).strip_edges()
				if t == "":
					continue
				var ms := re_sel.search(t)
				if ms != null:
					dentro = str(ms.get_string(1)).to_lower() == nome_par
					caso = -2
					casi_caso = []
					continue
				if re_fine.search(t) != null:
					dentro = false
					caso = -2
					casi_caso = []
					continue
				var mc := re_caso.search(t)
				if mc != null:
					var v := str(mc.get_string(1)).strip_edges()
					casi_caso = []
					caso = -3
					if re_else.search(v) != null:
						caso = -1
					else:
						var tutti := true
						for x in v.split(","):
							var xv := str(x).strip_edges()
							if re_intero.search(xv) == null:
								tutti = false                  # `Case 1 To 5` e simili: non si indovina, si dichiara
								break
							casi_caso.append(int(xv))
						if tutti and not casi_caso.is_empty():
							caso = int(casi_caso[0])
					continue
				var r := _istruzione_seq(t, nomi_seq, passo)
				if r.is_empty() or not r.has("voce") or not dentro or caso == -2 or caso == -3:
					continue
				for kv in ([caso] if casi_caso.is_empty() else casi_caso):
					if not casi.has(int(kv)):
						casi[int(kv)] = []
					if not (casi[int(kv)] as Array).has(r["voce"]):
						(casi[int(kv)] as Array).append(r["voce"])
		if not casi.is_empty():
			out[s] = {"casi": casi}
	return out

## I MOMENTI DI GIOCO già riconosciuti dalle regole (`editor/regole_script_vpx.gd`), presi dai dati del tavolo:
## desc["punti_pezzi"] (eventi dei pezzi), le MISSIONI fatte dai banchi (desc["missioni"] con `origine_sub`),
## desc["regole_vpx"] (multiball, jackpot, super jackpot, pallina extra, salva-pallina, tiro abilità) e
## desc["bonus_tavolo"] (bonus di fine pallina). Sub (minuscola) → Array di chiavi d'evento:
## «pezzo:<id>|<evento>», «banco:<Sub del banco>», «multiball», «jackpot», «super», «extra_ball»,
## «salva_pallina», «bonus», «skill_shot». Le chiavi sono quelle che il gioco usa (motore/effetti_luci.gd).
static func _momenti_gioco(pack: String, desc: Dictionary) -> Dictionary:
	var out := {}
	var pezzi: Array = SuoniScriptVPX.pezzi_del_tavolo(desc)
	var eventi := RegoleScriptVPX._mappa_eventi(pezzi, SuoniScriptVPX._raccolte(pack))
	for s in eventi:
		for e in (eventi[s] as Array):
			if str(e.get("id", "")) != "" and str(e.get("evento", "")) != "":
				_aggiungi_evento(out, str(s), "pezzo:%s|%s" % [str(e.get("id", "")), str(e.get("evento", ""))])
	# i BANCHI diventati MISSIONI: il premio del banco arriva a missione completata (motore/mattoncini.gd)
	for m in (desc.get("missioni", []) as Array):
		if not m is Dictionary or not (m.get("banco") is Dictionary):
			continue
		var sub_b := str(m.get("origine_sub", ""))
		if sub_b != "":
			_aggiungi_evento(out, sub_b.to_lower(), "banco:" + sub_b)
	var r: Dictionary = desc.get("regole_vpx", {}) if desc.get("regole_vpx") is Dictionary else {}
	var mb = r.get("multiball", {})
	if mb is Dictionary:
		var av = mb.get("avvio", {})
		if av is Dictionary:
			_aggiungi_evento(out, str(av.get("sub", "")).to_lower(), "multiball")
		var jk = mb.get("jackpot", {})
		if jk is Dictionary:
			_aggiungi_evento(out, str(jk.get("premio_sub", "")).to_lower(), "jackpot")
			var sup = jk.get("super", {})
			if sup is Dictionary:
				_aggiungi_evento(out, str(sup.get("sub", "")).to_lower(), "super")
	var eb = r.get("extra_ball", {})
	if eb is Dictionary:
		for p in (eb.get("premi", []) as Array):
			_aggiungi_evento(out, str(p).to_lower(), "extra_ball")
		var rc = eb.get("raccolta", {})
		if rc is Dictionary:
			_aggiungi_evento(out, str(rc.get("premio", "")).to_lower(), "extra_ball")
	var ss = r.get("skill_shot", {})
	if ss is Dictionary:
		_aggiungi_evento(out, str(ss.get("da", "")).to_lower(), "skill_shot")
	var bs = r.get("ball_save", {})
	if bs is Dictionary:
		_aggiungi_evento(out, str(bs.get("routine", "")).to_lower(), "salva_pallina")
	var bo = desc.get("bonus_tavolo", {})
	if bo is Dictionary:
		_aggiungi_evento(out, str(bo.get("sub", "")).to_lower(), "bonus")
	# R10I (07/12/2026): LE BATTAGLIE DEL TAVOLO (`desc["modalita_tavolo"]`). I momenti sono quelli che la modalità
	# annuncia già in gioco (`motore/modalita_battaglie.gd`): la Sub che AVVIA una battaglia accende le sue luci e fa
	# partire le sue sequenze; la Sub della VITTORIA fa gli effetti della vittoria. Le sequenze di ogni singola battaglia
	# hanno già il loro legame per numero (vedi `_effetti`, che usa `battaglie[n].sequenze`), qui si aggancia il resto.
	var mo = desc.get(RegoleScriptVPX.CHIAVE_MODALITA, {})
	if mo is Dictionary and not (mo as Dictionary).is_empty():
		var sub_mo: Dictionary = (mo as Dictionary).get("stato", {}) if (mo as Dictionary).get("stato") is Dictionary else {}
		var subs_mo: Dictionary = sub_mo.get("sub", {}) if sub_mo.get("sub") is Dictionary else {}
		_aggiungi_evento(out, str(subs_mo.get("vittoria", "")).to_lower(), "battaglia_vinta")
		_aggiungi_evento(out, str(subs_mo.get("fine_pallina", "")).to_lower(), "battaglia_fine")
	return out

## R10I: LE SEQUENZE DI OGNI BATTAGLIA. Il lettore della modalità (`desc["modalita_tavolo"]`) sa già, per ogni battaglia,
## quali sequenze il suo caso nello script fa partire (`battaglie[n].sequenze` = [{"luce", "dopo"}]) e quale Sub le avvia
## (`avvio.sub`). Qui si prepara la chiave d'evento da dare alla chiamata letta: {«sub|sequenza» (minuscolo): ["battaglia:n"]}.
## Se la stessa sequenza è citata in più casi, l'evento le elenca tutti (parte quando parte una di quelle battaglie).
static func _sequenze_delle_battaglie(desc: Dictionary) -> Dictionary:
	var out := {}
	var mo = desc.get(RegoleScriptVPX.CHIAVE_MODALITA, {})
	if not mo is Dictionary or (mo as Dictionary).is_empty():
		return out
	var av = (mo as Dictionary).get("avvio", {})
	var sub_avvio := str((av as Dictionary).get("sub", "")) if av is Dictionary else ""
	if sub_avvio == "":
		return out
	for b in ((mo as Dictionary).get("battaglie", []) as Array):
		if not b is Dictionary:
			continue
		var n := int(b.get("n", 0))
		if n <= 0:
			continue
		for q in (b.get("sequenze", []) as Array):
			if not q is Dictionary or str(q.get("luce", "")) == "":
				continue
			var k := sub_avvio.to_lower() + "|" + str(q["luce"]).to_lower()
			if not out.has(k):
				out[k] = []
			var ev := "battaglia:%d" % n
			if not ev in (out[k] as Array):
				(out[k] as Array).append(ev)
	return out

static func _aggiungi_evento(out: Dictionary, sub: String, evento: String) -> void:
	if sub == "" or evento == "":
		return
	if not out.has(sub):
		out[sub] = []
	if not (out[sub] as Array).has(evento):
		(out[sub] as Array).append(evento)

## Gli EFFETTI AGGANCIATI: per ogni chiamata alle routine d'aiuto (`Routine k`) e per ogni `<sequenza>.Play` scritto
## DIRETTAMENTE dentro una Sub che è un momento di gioco, si salva a quale evento appartiene. Quello che non si aggancia
## si DICHIARA (riga «LUCI_SEQ effetto non agganciato …»), mai perso in silenzio (D-029: vale per tutti i tavoli).
## Le voci si aggiungono a `chiamate` (il motore le suona con `SequenzaLuci.avvia_evento`).
static func _effetti(pack: String, desc: Dictionary, lett: Dictionary, chiamate: Array, aiuti: Dictionary,
		momenti: Dictionary, out: Dictionary) -> void:
	var giochi := _momenti_gioco(pack, desc)
	var dichiarati: Array = out.get("dichiarati", [])
	# R10I: le sequenze che lo script fa partire per UNA battaglia (dentro il caso della battaglia nella Sub dell'avvio)
	# prendono l'evento «battaglia:<n>»: la sequenza giusta parte quando parte quella battaglia, con i suoi parametri.
	var per_battaglia := _sequenze_delle_battaglie(desc)
	# 1) le chiamate DIRETTE nelle Sub che sono un momento di gioco (e non attesa/tilt/PlayDone: quelle hanno già il loro)
	for c in chiamate:
		var mom := str(c.get("momento", _momento(str(c["sub"]), momenti, lett)))
		if mom in ["attesa", "tilt"] or str(c["sub"]).ends_with("_playdone"):
			continue                          # attesa, tilt e `<Sequenza>_PlayDone` hanno già il loro motore (`riavvia`)
		var k_b := (str(c["sub"]).to_lower() + "|" + str(c["seq"]).to_lower())
		if per_battaglia.has(k_b):
			c["eventi"] = (per_battaglia[k_b] as Array).duplicate()
			continue
		var ev: Array = giochi.get(str(c["sub"]), [])
		if ev.is_empty():
			dichiarati.append("LUCI_SEQ effetto non agganciato routine=diretta caso=- da=%s seq=%s: la Sub non è un evento di gioco riconosciuto" % [
				str(c["sub"]), str(c["seq"])])
			continue
		c["eventi"] = ev.duplicate()
	# 2) i PUNTI IN CUI LO SCRIPT CHIAMA UNA ROUTINE D'AIUTO (`Routine k`, anche `Routine(k)`, anche su una riga con «:»)
	var nuovi: Array = []
	var subs: Dictionary = lett["subs"]
	for s in subs:
		if aiuti.has(str(s)):
			continue                          # dentro una routine d'aiuto il `Routine k` è un modello: non è una chiamata
		var mom_s := _momento(str(s), momenti, lett)
		# attesa, tilt e PlayDone hanno già il loro motore (`avvia_momento`/`riavvia`): le loro chiamate si aggiungono lo
		# stesso (così una routine d'aiuto chiamata dal modo attesa suona davvero) ma NON sono «effetti delle regole»
		var proprio := mom_s in ["attesa", "tilt"] or bool((momenti["da_playdone"] as Dictionary).has(str(s))) \
			or str(s).ends_with("_playdone")
		for riga in subs[s]:
			for ist in str(riga).split(":"):
				var t := str(ist).strip_edges()
				if t == "":
					continue
				var ch := SuoniScriptVPX._chiamata_sub(t)
				if str(ch["nome"]) == "" or not aiuti.has(str(ch["nome"])):
					continue
				var args: Array = ch.get("args", [])
				var qua := -2
				if not args.is_empty():
					var a0 := str(args[0]).strip_edges()
					if RegEx.create_from_string("^-?\\d+$").search(a0) != null:
						qua = int(a0)
				var casi: Dictionary = aiuti[str(ch["nome"])]["casi"]
				var noto := casi.has(qua) or casi.has(-1)
				if not noto and not proprio:
					dichiarati.append("LUCI_SEQ effetto non agganciato routine=%s caso=%s da=%s: il parametro non è un caso della tabella Select Case" % [
						str(ch["nome"]), "-" if qua == -2 else str(qua), s])
					continue
				if not noto:
					continue                  # attesa/tilt: un caso che non c'è non suona (non è un effetto delle regole)
				var modello: Array = casi.get(qua, casi.get(-1, []))
				var ev2: Array = [] if proprio else giochi.get(str(s), [])
				if ev2.is_empty() and not proprio:
					dichiarati.append("LUCI_SEQ effetto non agganciato routine=%s caso=%d da=%s: la Sub non è un evento di gioco riconosciuto" % [
						str(ch["nome"]), qua, s])
					continue
				for mo in modello:
					var v: Dictionary = (mo as Dictionary).duplicate()
					v["sub"] = s
					v["momento"] = mom_s
					if not ev2.is_empty():
						v["eventi"] = ev2.duplicate()
					v["routine"] = str(ch["nome"])
					v["caso"] = qua
					nuovi.append(v)
	chiamate.append_array(nuovi)
	out["dichiarati"] = dichiarati
	for r in dichiarati:
		print(r)

## Nome della sequenza se `qual` è il nome di un pezzo lightseq (lo script non distingue le maiuscole).
static func _sequenza(qual: String, nomi_seq: Array) -> String:
	var q := qual.to_lower()
	for n in nomi_seq:
		if str(n).to_lower() == q:
			return str(n)
	return ""

static func _intero(args: Array, i: int) -> int:
	if i >= args.size():
		return 0
	var a := str(args[i]).strip_edges()
	if a == "" or not RegEx.create_from_string("^-?\\d+$").search(a):
		return 0
	return int(a)

## Per ogni Sub: quali momenti la raggiungono ("attesa"/"tilt"). Si parte dalle Sub con il nome giusto e si
## propaga verso quelle che chiamano (fixpoint), così «DisableTable» prende il tilt da «CheckTilt».
## Le Sub `<Sequenza>_PlayDone` NON sono un seme: il loro momento si eredita (`_momenti_playdone`).
static func _momenti(lett: Dictionary, nomi_seq: Array) -> Dictionary:
	var subs: Dictionary = lett["subs"]
	var tag := {}
	var chiamanti := {}
	for s in subs:
		var n := str(s).to_lower()
		var seme := ""
		for p in PAROLE_ATTESA:
			if n.contains(p):
				seme = "attesa"
		if n.contains("tilt"):
			seme = "tilt"
		if seme != "":
			tag[s] = seme
	# chi chiama chi (anche nelle subroutine d'aiuto)
	for s in subs:
		for riga in subs[s]:
			for ist in str(riga).split(":"):
				var ch := SuoniScriptVPX._chiamata_sub(str(ist))
				if ch["nome"] == "" or ch["nome"] == s or not subs.has(ch["nome"]):
					continue
				if not chiamanti.has(ch["nome"]):
					chiamanti[ch["nome"]] = []
				if not (s in chiamanti[ch["nome"]]):
					chiamanti[ch["nome"]].append(s)
	_propaga(tag, chiamanti, subs)
	return {"tag": tag, "chiamanti": chiamanti, "da_playdone": {}, "riavvii": {}}

## Il momento passa da chi chiama a chi è chiamato (se la Sub chiamata non ne ha già uno suo). Fixpoint.
static func _propaga(tag: Dictionary, chiamanti: Dictionary, subs: Dictionary) -> void:
	for _giro in 8:
		var cambiato := false
		for s in subs:
			for c in chiamanti.get(s, []):
				if tag.has(c) and not tag.has(s):
					tag[s] = tag[c]
					cambiato = true
		if not cambiato:
			break

## Il nome della sequenza se `s` è la Sub `<Sequenza>_PlayDone` (quella che lightseq.cpp richiama a fine coda:
## `FireVoidEvent(DISPID_LightSeqEvents_PlayDone)`), altrimenti "".
static func _seq_playdone(s: String, nomi_seq: Array) -> String:
	var n := str(s).to_lower()
	for q in nomi_seq:
		if n == str(q).to_lower() + "_playdone":
			return str(q)
	return ""

## UNA CHIAMATA DENTRO `<Sequenza>_PlayDone` NON DECIDE IL MOMENTO (regola generale, niente nomi di tavoli: D-029):
## eredita il momento di chi avvia per primo quella sequenza FUORI dal PlayDone. Serve anche a sapere cosa far
## ripartire quando la sequenza ha finito: quelle chiamate sono i «riavvii» della sequenza.
## Vale anche per le Sub che un PlayDone chiama («StartLightSeq» in «LightSeqAttract_PlayDone»): una Sub raggiunta
## ANCHE dal percorso normale (i semi attesa/tilt) resta un avvio normale.
static func _momenti_playdone(lett: Dictionary, m: Dictionary, chiamate: Array, nomi_seq: Array) -> void:
	var tag: Dictionary = m["tag"]
	var subs: Dictionary = lett["subs"]
	var chiamanti: Dictionary = m["chiamanti"]
	# 1) chi avvia per primo ogni sequenza, fuori dal PlayDone: è lui che decide il momento
	var primo := {}
	for c in chiamate:
		if int(c.get("anim", -1)) < 0:            # «StopPlay»: non avvia niente
			continue
		if _seq_playdone(str(c["sub"]), nomi_seq) != "":
			continue
		var q := str(c["seq"])
		if not primo.has(q):
			primo[q] = _momento(str(c["sub"]), m, lett)
	# 2) le Sub raggiunte da un `<Sequenza>_PlayDone` (esso compreso): Sub -> {sequenza: momento ereditato}
	var da := {}
	for s in subs:
		var q := _seq_playdone(str(s), nomi_seq)
		if q != "":
			da[s] = {q: str(primo.get(q, "sconosciuto"))}
	if da.is_empty():
		return
	for _giro in 8:
		var cambiato := false
		for s in subs:
			for c in (chiamanti.get(s, []) as Array):
				if not da.has(c):
					continue
				if not da.has(s):
					da[s] = {}
				for q in (da[c] as Dictionary):
					if not (da[s] as Dictionary).has(q):
						(da[s] as Dictionary)[q] = (da[c] as Dictionary)[q]
						cambiato = true
		if not cambiato:
			break
	# 3) chi si raggiunge SOLO dal PlayDone prende il momento ereditato (e non è un avvio del modo)
	var solo_playdone := {}
	for s in da:
		if tag.has(s):
			continue
		solo_playdone[s] = true
		for q in (da[s] as Dictionary):
			tag[s] = str((da[s] as Dictionary)[q])
			break
	_propaga(tag, chiamanti, subs)
	var riavvii := {}
	for s in da:
		riavvii[s] = (da[s] as Dictionary).keys()
	m["da_playdone"] = solo_playdone
	m["riavvii"] = riavvii

## Il momento di una chiamata fatta nella Sub `s`.
static func _momento(s: String, m: Dictionary, lett: Dictionary) -> String:
	var tag: Dictionary = m["tag"]
	var chiamanti: Dictionary = m["chiamanti"]
	if str(tag.get(s, "")) == "attesa":
		return "attesa"
	if str(tag.get(s, "")) == "tilt":
		return "tilt"
	if _e_evento(s) or not (chiamanti.get(s, []) as Array).is_empty():
		return "effetto"
	return "sconosciuto"

## La Sub è l'evento di un pezzo o di un timer (non una routine di regole chiamata da altre)?
static func _e_evento(s: String) -> bool:
	var mm := RegEx.create_from_string("^(\\w+?)_(\\w+)$").search(s)
	if mm == null:
		return false
	var ev := mm.get_string(2).to_lower()
	return ev in SuoniScriptVPX.EVENTI_VPX or ev == "hit" or ev == "timer"

## Cose che non si sono potute leggere (dichiarate, mai perse in silenzio).
static func _motivi_generali(pack: String, parti: Dictionary, raccolte: Dictionary) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(pack.path_join("script.vbs")):
		out.append("script del tavolo non trovato: le sequenze restano ma non si sa quando partono")
	for n in parti:
		var coll := str(parti[n].get("collection", "")).to_lower()
		if not raccolte.has(coll):
			out.append("«%s»: la raccolta «%s» non è nel pack" % [n, parti[n].get("collection", "")])
	return out

# ================================================================ per l'editor e i rapporti
static func sequenze(desc: Dictionary) -> Array:
	var s = desc.get("sequenze_luci", [])
	return s if s is Array else []

## Le animazioni usate da una sequenza, in ordine (senza ripetizioni).
static func animazioni(seq: Dictionary) -> Array:
	var out: Array = []
	for c in seq.get("chiamate", []):
		var n := str(c.get("nome", ""))
		if n != "" and not out.has(n):
			out.append(n)
	return out

## Quante sequenze, quante luci agganciate, quante non trovate, quante chiamate, quanti EFFETTI agganciati agli eventi
## delle regole (R10E) e quanti eventi diversi.
static func conta(desc: Dictionary) -> Dictionary:
	var s := sequenze(desc)
	var n_luci := 0
	var mancanti := 0
	var chiamate := 0
	var effetti := 0
	var momenti := {}
	var ev := {}
	for q in s:
		n_luci += luci_di(q)
		mancanti += (q.get("non_trovate", []) as Array).size()
		chiamate += (q.get("chiamate", []) as Array).size()
		for c in effetti_di(q):
			effetti += 1
			for k in (c.get("eventi", []) as Array):
				ev[str(k)] = true
		for m in q.get("momenti", []):
			momenti[str(m)] = int(momenti.get(str(m), 0)) + 1
	return {"sequenze": s.size(), "luci": n_luci, "non_trovate": mancanti, "chiamate": chiamate, "momenti": momenti,
		"effetti": effetti, "eventi": ev.size()}

## R10E: le CHIAMATE DI UNA SEQUENZA AGGANCIATE A UN MOMENTO DI GIOCO (ognuna ha `eventi`: le chiavi d'evento).
static func effetti_di(seq: Dictionary) -> Array:
	var out: Array = []
	for c in (seq.get("chiamate", []) as Array):
		if c is Dictionary and not (c.get("eventi", []) as Array).is_empty():
			out.append(c)
	return out

## R10E: l'elenco in italiano degli eventi di una chiamata (per l'editor e i rapporti).
static func etichette_eventi(c: Dictionary) -> Array:
	var out: Array = []
	for e in (c.get("eventi", []) as Array):
		var t := etichetta_evento(str(e))
		if not out.has(t):
			out.append(t)
	return out

## R10E: la descrizione in italiano di una chiave d'evento (quella che il gioco usa in motore/effetti_luci.gd).
static func etichetta_evento(evento: String) -> String:
	if evento.begins_with("pezzo:"):
		var r := evento.substr(6)
		return "colpo su «%s» (%s)" % [r.get_slice("|", 0), r.get_slice("|", 1)]
	if evento.begins_with("banco:"):
		return "banco completato «%s»" % evento.substr(6)
	match evento:
		"multiball":
			return "inizio multiball"
		"jackpot":
			return "jackpot preso"
		"super":
			return "super jackpot preso"
		"extra_ball":
			return "pallina extra"
		"salva_pallina":
			return "salva-pallina"
		"bonus":
			return "bonus di fine pallina"
		"skill_shot":
			return "tiro abilità preso"
	return evento

static func luci_di(seq: Dictionary) -> int:
	return (seq.get("luci", []) as Array).size()

## Riga breve per il messaggio dell'importazione.
static func riassunto(desc: Dictionary) -> String:
	var c := conta(desc)
	if int(c["sequenze"]) == 0:
		return "Sequenze di luci: nessuna."
	var mm: Array = []
	for m in c["momenti"]:
		mm.append("%d %s" % [c["momenti"][m], m])
	var riga := "Sequenze di luci: %d (%s), %d luci agganciate, %d nomi non nel tavolo, %d chiamate." % [
		c["sequenze"], ", ".join(mm), c["luci"], c["non_trovate"], c["chiamate"]]
	if int(c["effetti"]) > 0:
		riga += " Effetti delle regole agganciati: %d su %d eventi diversi." % [int(c["effetti"]), int(c["eventi"])]
	return riga
