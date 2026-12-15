# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## LUCI DALLO SCRIPT DI UN TAVOLO VPX (Pinball Editor 2D v0.34, 28/11/2026).
## In Visual Pinball X quasi tutte le luci del piano partono SPENTE e le accende lo script del tavolo (VBScript).
## Senza questa lettura, nel nostro gioco restavano buie (si vedevano solo durante gli spettacoli di luce).
## Qui si LEGGE il testo dello script (nessun codice di VPX, nessuna esecuzione) per capire, luce per luce:
##  - sempre accesa: una collezione accesa tutta insieme («For each x in aGiLights : x.State = 1», es. GiOn), oppure
##    una luce accesa nel tavolo che lo script non SCRIVE mai;
##  - lampeggia sempre: lampeggiante nel tavolo e mai scritta dallo script;
##  - legata a una situazione, dal nome della Sub che la SCRIVE: salva-pallina, pallina extra, multiball/jackpot,
##    battaglia/modalità/missione → le regole di luce dell'editor (RegiaDati.MODI_LUCE);
##  - accesa al completamento di un BANCO di bersagli che è già una missione (R9D), se la Sub del banco la scrive
##    (`missione_fatta` + `luce_rif` = id della missione, con la condizione «solo se le luci X e Y sono spente» in
##    `luce_cond`, R10A);
##  - altrimenti legata a un pezzo: scritta dentro «NomePezzo_Hit» → «pezzo già colpito in questa pallina».
## Ciò che resta (contatori, moltiplicatori, sequenze) si rifà con i mattoncini: il messaggio dice quante.
## Le regole scritte a mano dal progettista non si toccano: si cambiano solo quelle messe da qui («luce_da_script»).
##
## R10A (07/12/2026): LETTURA CONTRO SCRITTURA. Fino a R9E questo lettore prendeva per «la luce si accende qui» anche
## un semplice CONTROLLO (`If light5.State = 1 Then EnableBallSaver 5`), perché guardava solo il testo `.State = 1`.
## Un controllo non accende niente: la luce del tavolo vero resta spenta se lo script non la scrive. Ora:
##  - un riferimento `Luce.State` dentro una condizione (`If … Then`, `ElseIf`, `Select Case`, `Case`, `While`, a destra
##    del `=` di un'assegnazione ad altro) è una LETTURA e non dà mai un `luce_modo` da solo (finisce in `lette`);
##  - solo una SCRITTURA (`Luce.State = valore`, `Luce.Visible = …`) può dare il modo della luce, e il modo si cerca
##    nella Sub dove la scrittura avviene (Sub riconosciute da `SuoniScriptVPX._script`, istruzioni e condizione che le
##    racchiude da `RegoleScriptVPX._blocchi`: niente secondo riconoscitore scritto qui);
##  - uno SCAMBIO fra due luci (`tmp = A.State : A.State = B.State : B.State = tmp`) si salva come coppia (`scambi`) e
##    diventa un'azione di gioco al pezzo che chiama quella Sub (vedi editor/regole_script_vpx.gd::_scambi_del_tavolo);
##  - quello che non si riesce ad agganciare resta SPENTO all'inizio e si dichiara con una riga
##    `LUCI_VPX non agganciata luce=… scrittura_in=Sub …` (mai un «colpito» per ripiego).
class_name LuciScriptVPX

const PAROLE := [["ballsaver", "salva"], ["ballsave", "salva"], ["extraball", "extra"], ["multiball", "multiball"],
	["jackpot", "multiball"], ["battle", "missione_in_corso"], ["mission", "missione_in_corso"], ["mode", "missione_in_corso"]]
## Luci delle battaglie/modalità: accese solo durante una missione fatta con il modello «Battaglie» (prima: durante
## QUALSIASI missione, cioè quasi sempre)
const RIF_PAROLE := {"missione_in_corso": "@battaglie"}

## Legge lo script (cartella pack del tavolo). Nomi delle luci in minuscolo.
static func analizza(pack: String) -> Dictionary:
	var out := _vuoto()
	if pack == "" or not DirAccess.dir_exists_absolute(pack):
		return out
	var coll := {}
	var dc := pack.path_join("collections")
	if DirAccess.dir_exists_absolute(dc):
		for f in DirAccess.get_files_at(dc):
			var c = JSON.parse_string(FileAccess.get_file_as_string(dc.path_join(f))) if f.get_extension() == "json" else null
			if c is Dictionary and c.get("parts") is Array:
				coll[f.get_basename().to_lower()] = (c["parts"] as Array).map(func(x): return str(x).to_lower())
	var fs := pack.path_join("script.vbs")
	if FileAccess.file_exists(fs):
		out["script"] = true
		var letto := analizza_testo(FileAccess.get_file_as_string(fs), coll)
		for k in letto:
			out[k] = letto[k]
	# stato delle luci nel tavolo: accese o lampeggianti e mai SCRITTE dallo script
	var dp := pack.path_join("parts")
	if DirAccess.dir_exists_absolute(dp):
		for f in DirAccess.get_files_at(dp):
			if f.get_extension() != "json":
				continue
			var t := FileAccess.get_file_as_string(dp.path_join(f))
			if not "\"light\"" in t:
				continue
			var p = JSON.parse_string(t)
			if not p is Dictionary or str(p.get("$type", "")) != "light":
				continue
			var n := f.get_basename().to_lower()
			if out["toccate"].has(n) or out["accese"].has(n):
				continue
			match int(float(p.get("state", 0))):
				1:
					out["accese"][n] = true
				2:
					out["lampeggia"][n] = true
					out["ritmo"][n] = [str(p.get("blink_pattern", "")), float(p.get("blink_interval", 125)) / 1000.0]
	return out

## Stessa lettura ma con il testo dello script già in mano (prove senza scrivere un pack: tests/).
static func analizza_testo(testo: String, coll := {}) -> Dictionary:
	var out := _vuoto()
	if testo.strip_edges() == "":
		return out
	out["script"] = true
	var lett := SuoniScriptVPX._script(testo)
	var subs: Dictionary = lett["subs"]
	# LAMPO «FlashForMs luce, durata_ms, passo_ms, stato_finale» (funzione scritta dall'autore del tavolo,
	# non copiata: si legge solo la chiamata; il lampo lo fa la nostra regia)
	var re_lampo := RegEx.create_from_string("flashforms\\s+(\\w+)\\s*,\\s*([0-9]+)\\s*,\\s*([0-9]+)\\s*,\\s*(\\w+)")
	# UNA SCRITTURA: l'istruzione comincia con la luce e prosegue con «= qualcosa»
	var re_scrittura := RegEx.create_from_string("^(?:let\\s+)?([a-z_]\\w*)\\.(?:state|visible)\\s*=\\s*(.+)$")
	var re_stato := RegEx.create_from_string("([a-z_]\\w*)\\.(?:state|visible)\\b")
	var re_for := RegEx.create_from_string("for\\s+each\\s+(\\w+)\\s+in\\s+(\\w+)")
	for s in subs:
		var righe: Array = subs[s]
		if s != "flashforms":
			for riga0 in righe:
				var ml := re_lampo.search(str(riga0).to_lower())
				if ml == null:
					continue
				var nl := ml.get_string(1)
				if not out["lampi"].has(nl):
					out["lampi"][nl] = []
				out["lampi"][nl].append([s, int(ml.get_string(2)), int(ml.get_string(3)), ml.get_string(4)])
		var giro := {}                       # variabile del For each -> collezione
		for b in RegoleScriptVPX._blocchi(righe):
			var t := str(b["testo"]).strip_edges()
			var tl := t.to_lower()
			if tl == "":
				continue
			# 1) LETTURE: le condizioni che racchiudono l'istruzione (`If … Then`, `Case …`, `While …`)
			for c in (b["pila"] as Array):
				_lette(out, str(c.get("testo", "")), s, re_stato)
			if tl.begins_with("for each"):
				var mf := re_for.search(tl)
				if mf:
					giro[mf.get_string(1)] = mf.get_string(2)
				continue
			# 2) SCRITTURE
			var m := re_scrittura.search(tl)
			if m != null:
				var n := m.get_string(1)
				var v := m.get_string(2).strip_edges()
				if giro.has(n):
					if (v == "1" or v == "true") and coll.has(str(giro[n])):
						for l in coll[giro[n]]:
							out["accese"][l] = true
					continue                  # è la variabile di un ciclo, non una luce del piano
				out["toccate"][n] = true
				if not out["scritte"].has(n):
					out["scritte"][n] = []
				out["scritte"][n].append({"sub": s, "valore": v, "cond": RegoleScriptVPX._testo_pila(b["pila"])})
				if v != "0" and v != "false":
					if not out["routine"].has(n):
						out["routine"][n] = []
					if not s in out["routine"][n]:
						out["routine"][n].append(s)
				_lette(out, v, s, re_stato)   # «A.State = B.State»: B è LETTA
			else:
				_lette(out, tl, s, re_stato)
	return out

static func _vuoto() -> Dictionary:
	return {"accese": {}, "lampeggia": {}, "ritmo": {}, "routine": {}, "toccate": {}, "lampi": {},
		"scritte": {}, "lette": {}, "script": false}

## Le luci CITATE (lette) in un testo, con la Sub in cui la lettura avviene.
static func _lette(out: Dictionary, testo: String, sub: String, re_stato: RegEx) -> void:
	for m in re_stato.search_all(testo.to_lower()):
		var n := m.get_string(1)
		if not out["lette"].has(n):
			out["lette"][n] = []
		if not sub in out["lette"][n]:
			out["lette"][n].append(sub)

## Regola di luce per l'inserto `e` (nome VPX `nome`) secondo lo script letto.
static func applica(e: Dictionary, nome: String, sl: Dictionary, desc: Dictionary) -> void:
	if bool(e.get("luce_da_banco", false)):
		return                               # R9D: luce di un BANCO di bersagli importato: la sua regola è più precisa
	if str(e.get("luce_modo", "")) != "" and not bool(e.get("luce_da_script", false)):
		return                               # regola scelta dal progettista: resta
	e.erase("luce_modo")
	e.erase("luce_rif")
	e.erase("luce_da_script")
	e.erase("luce_schema")
	e.erase("luce_passo")
	e.erase("luce_cond")
	e.erase("governata_da")
	var n := nome.to_lower()
	var modo := ""
	var rif := ""
	# R10B (07/12/2026): le luci del MULTIBALL (contatore delle palline bloccate, jackpot, super jackpot) le governa la
	# regola multiball letta dallo script (`desc["regole_vpx"]["multiball"]`): qui NON prendono un modo, così il loro
	# stato lo decide il gioco (accese/spente/lampo) come nel tavolo vero, e non finiscono fra le «non agganciate».
	var gov := _governata_dal_multiball(n, desc)
	if gov != "":
		e["governata_da"] = gov
		e["luce_da_script"] = true
		_lampi(e, n, sl, desc)
		return
	if sl["accese"].has(n):
		modo = "accesa"
	elif sl["lampeggia"].has(n):
		modo = "lampeggia"
		var rt: Array = sl.get("ritmo", {}).get(n, ["", 0.125])
		if str(rt[0]).length() >= 2 and "0" in str(rt[0]):
			e["luce_schema"] = str(rt[0])
			e["luce_passo"] = float(rt[1])
	elif sl["routine"].has(n):
		var rr: Array = sl["routine"][n]
		# prima la situazione (una luce di jackpot si accende anche quando colpisci qualcosa, ma è del jackpot)
		for pr in PAROLE:
			for r in rr:
				if pr[0] in str(r):
					modo = pr[1]
					rif = str(RIF_PAROLE.get(modo, ""))
					break
			if modo != "":
				break
		if modo == "":
			for r in rr:
				if str(r).ends_with("_hit"):
					var pz := _pezzo(desc, str(r).trim_suffix("_hit"))
					if pz != "":
						modo = "colpito"
						rif = pz
						break
	if modo == "":
		# R10A: la luce si accende al completamento di un BANCO che è già una missione (R9D), con la sua condizione
		var bw := _banco_che_scrive(n, desc)
		if not bw.is_empty():
			modo = "missione_fatta"
			rif = str(bw.get("rif", ""))
			if bw.get("cond") is Dictionary and not (bw["cond"] as Dictionary).is_empty():
				e["luce_cond"] = bw["cond"]
	# 01/12: lampi quando la pallina colpisce un pezzo («Pezzo_Hit» → FlashForMs): restano anche con un'altra regola
	_lampi(e, n, sl, desc)
	if modo == "":
		# R10A: la luce resta SPENTA all'inizio (mai un «colpito» per ripiego) e si dichiara dove lo script la scrive
		_dichiara(e, nome, sl, desc)
		return
	e["luce_modo"] = modo
	if rif != "":
		e["luce_rif"] = rif
	e["luce_da_script"] = true

## I LAMPI quando la pallina colpisce un pezzo (`Pezzo_Hit` → `FlashForMs`): restano anche con un'altra regola.
static func _lampi(e: Dictionary, n: String, sl: Dictionary, desc: Dictionary) -> void:
	var lampi: Array = []
	for lp in sl.get("lampi", {}).get(n, []):
		var r := str(lp[0])
		if r.ends_with("_hit"):
			var pz := _pezzo(desc, r.trim_suffix("_hit"))
			if pz != "":
				lampi.append({"pezzo": pz, "durata": float(lp[1]) / 1000.0, "passo": maxf(0.02, float(lp[2]) / 1000.0),
					"finale": 1 if str(lp[3]) in ["1", "true"] else 0})
	e.erase("luce_lampi")
	if not lampi.is_empty():
		e["luce_lampi"] = lampi
		e["luce_da_script"] = true

## R10B: la luce è governata dalla regola MULTIBALL letta dallo script (contatore delle palline bloccate, jackpot,
## super jackpot)? "multiball" oppure "". Gli id delle luci sono quelli del nostro tavolo (inserti).
static func _governata_dal_multiball(n: String, desc: Dictionary) -> String:
	var r = desc.get("regole_vpx", {})
	if not r is Dictionary:
		return ""
	var mb = (r as Dictionary).get("multiball", {})
	if not mb is Dictionary or (mb as Dictionary).is_empty():
		return ""
	var id := ""
	for e in desc.get("inserti", []):
		if e is Dictionary and str(e.get("vpx", "")).to_lower() == n:
			id = str(e.get("id", ""))
			break
	if id == "":
		return ""
	var b = (mb as Dictionary).get("blocco", {})
	if b is Dictionary:
		for x in ((b as Dictionary).get("luci_contatore", []) as Array):
			if x is Dictionary and str(x.get("luce", "")) == id:
				return "multiball"
	var j = (mb as Dictionary).get("jackpot", {})
	if j is Dictionary and not (j as Dictionary).is_empty():
		for k in ["luci_multiball", "luci_battaglia"]:
			for l in ((j as Dictionary).get(k, []) as Array):
				if str(l) == id:
					return "multiball"
		var s = (j as Dictionary).get("super", {})
		if s is Dictionary:
			for l in ((s as Dictionary).get("luci", []) as Array):
				if str(l) == id:
					return "multiball"
	return ""

## La scrittura della luce `nome` (minuscolo) dentro la Sub di completamento di un banco che è già una missione (R9D):
## {"rif": id della missione, "cond": {"luci": [id nostri], "modo": "spente"}} — {} se non c'è o non si può agganciare.
static func _banco_che_scrive(nome: String, desc: Dictionary) -> Dictionary:
	var banchi: Array = desc.get("banchi_tavolo", []) if desc.get("banchi_tavolo") is Array else []
	if banchi.is_empty():
		return {}
	var missioni: Array = desc.get("missioni", []) if desc.get("missioni") is Array else []
	for b in banchi:
		if not b is Dictionary:
			continue
		for w in (b.get("luci_scritte", []) as Array):
			if not w is Dictionary or str(w.get("nome", "")) != nome:
				continue
			var sub := str(b.get("nome", ""))
			var rif := ""
			for m in missioni:
				if m is Dictionary and str(m.get("origine_sub", "")) == sub and str(m.get("id", "")) != "":
					rif = str(m["id"])
					break
			if rif == "":
				continue                      # il banco non è diventato una missione: resta dichiarata (vedi _dichiara)
			return {"rif": rif, "cond": w.get("cond", {}), "sub": sub}
	return {}

## R10A: la luce viene scritta dallo script ma non si riesce ad agganciarla a una regola del gioco: resta spenta
## all'inizio e lo si dice (una riga per luce, all'importazione). Se la luce è una delle due di uno SCAMBIO già
## agganciato a un pezzo, il suo stato lo dà lo scambio: non c'è niente da dichiarare.
static func _dichiara(e: Dictionary, nome: String, sl: Dictionary, desc: Dictionary) -> void:
	var sc: Array = sl.get("scritte", {}).get(nome.to_lower(), []) if sl.get("scritte", {}).has(nome.to_lower()) else []
	if sc.is_empty():
		return
	# R11A: una luce scritta nel CORPO di un timer comandato dallo script non resta spenta: segue il timer (si accende
	# mentre il timer gira). Non è «non agganciata»: è agganciata al timer (vedi editor/timer_script_vpx.gd).
	var t := _timer_che_la_scrive(e, nome, desc)
	if t != "":
		e["governata_da"] = "timer"
		e["luce_da_timer"] = t
		return
	if _nello_scambio(str(e.get("id", "")), nome.to_lower(), desc):
		return
	var sub := str(sc[0].get("sub", ""))
	print("LUCI_VPX non agganciata luce=%s scrittura_in=Sub %s: la luce resta spenta all'inizio" % [nome, sub])

## R11A: il timer comandato dallo script nel cui CORPO questa luce viene accesa ("" se nessuno).
static func _timer_che_la_scrive(e: Dictionary, nome: String, desc: Dictionary) -> String:
	var t = desc.get(TimerScriptVPX.CHIAVE, {})
	if not t is Dictionary:
		return ""
	if str(e.get("luce_modo", "")) != "":
		return ""                        # ha già una sua regola: il timer non si sovrappone
	for n in t:
		for l in ((t[n] as Dictionary).get("luci", []) as Array):
			if str(l).to_lower() == nome.to_lower():
				return str(n)
	return ""

## La luce è una delle due di uno scambio che il gioco può fare (evento di un pezzo riconosciuto)?
static func _nello_scambio(id: String, nome: String, desc: Dictionary) -> bool:
	var r = desc.get("regole_vpx", {})
	if not r is Dictionary:
		return false
	for sc in (r.get("scambi", []) as Array):
		if not sc is Dictionary or not bool(sc.get("agganciata", false)):
			continue
		if str(sc.get("a", "")) == id or str(sc.get("b", "")) == id:
			return true
		if str(sc.get("nome_a", "")) == nome or str(sc.get("nome_b", "")) == nome:
			return true
	return false

## Quante luci cotte hanno una regola e quante no. R10B: le luci GOVERNATE dalla regola multiball (contatore delle
## palline bloccate, jackpot, super jackpot) non hanno un `luce_modo` ma non sono «da rifare»: si contano a parte.
static func conta(desc: Dictionary) -> Dictionary:
	var per := {}
	var con := 0
	var senza := 0
	var governate := 0
	for e in desc.get("inserti", []):
		if not e is Dictionary or not bool(e.get("luce_cotta", false)):
			continue
		var m := str(e.get("luce_modo", ""))
		if m == "":
			if str(e.get("governata_da", "")) != "":
				governate += 1
				per["governata:" + str(e["governata_da"])] = int(per.get("governata:" + str(e["governata_da"]), 0)) + 1
			else:
				senza += 1
		else:
			con += 1
			per[m] = int(per.get(m, 0)) + 1
	var parti: Array = []
	var governate_nomi: Array = []
	for m in per:
		if str(m).begins_with("governata:"):
			governate_nomi.append("%d %s" % [per[m], str(m).substr(10)])
		else:
			parti.append("%d %s" % [per[m], m])
	return {"con_regola": con, "senza": senza, "governate": governate, "per_modo": per,
		"riassunto": ", ".join(parti) if not parti.is_empty() else "nessuna",
		"riassunto_governate": ", ".join(governate_nomi)}

## Nome dell'immagine della pallina del tavolo: quella del tavolo, oppure quella che lo script mette (es. «BallImage =
## "ball"» o una tabella «CustomBallImage(0) = "ball"»), solo se l'immagine esiste nel tavolo. "" = nessuna.
static func immagine_pallina(pack: String) -> String:
	if pack == "" or not FileAccess.file_exists(pack.path_join("table.json")):
		return ""
	var esiste := func(n: String) -> bool:
		for est in ["png", "webp", "jpg", "jpeg", "bmp"]:
			if FileAccess.file_exists(pack.path_join("images").path_join(n + "." + est)):
				return true
		return false
	var t = JSON.parse_string(FileAccess.get_file_as_string(pack.path_join("table.json")))
	if t is Dictionary:
		var b := str(t.get("ball_image", ""))
		if b != "" and b != "<None>" and esiste.call(b):
			return b
	var fs := pack.path_join("script.vbs")
	if FileAccess.file_exists(fs):
		var re := RegEx.create_from_string("ballimage[^=\\n]*=\\s*\"([^\"]+)\"")
		for m in re.search_all(FileAccess.get_file_as_string(fs).to_lower()):
			if esiste.call(m.get_string(1)):
				return m.get_string(1)
	return ""

## id del pezzo dell'editor che in VPX si chiamava `nome` (qualsiasi tipo). "" se non c'è.
static func _pezzo(desc: Dictionary, nome: String) -> String:
	for k in desc:
		if not desc[k] is Array:
			continue
		for e in desc[k]:
			if e is Dictionary and str(e.get("vpx", "")).to_lower() == nome:
				return str(e.get("id", ""))
	return ""
