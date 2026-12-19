# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## RAPPORTO DI COPERTURA DELLO SCRIPT DI UN TAVOLO VPX — P2 del piano R13C (R13F, 12/12/2026).
## Per OGNI `Sub`/`Function` dello script del tavolo dice tre cose, senza nomi di tavoli o di pezzi scritti qui dentro
## (D-029: vale per tutti i tavoli importati):
##  1) CHI LA CHIAMA (`chiamata_da`): l'evento di un pezzo (`X_Hit`, `X_Timer`, `X_Dropped`…), un'altra Sub, un timer,
##     il codice globale; per gli eventi dei pezzi dice anche se il NOSTRO motore manda quell'evento;
##  2) COSA CONTIENE (`contiene`): luci scritte, punti, suoni, timer accesi/spenti, pezzi toccati, chiamate al DMD;
##  3) LO STATO: `giocata` (una regola importata la usa: il gioco la esegue), `in_parte` (il gioco ne esegue una parte:
##     i suoni e i punti dell'evento, una regola che la chiama…, ma non il corpo intero) oppure `non_giocata`, con il
##     MOTIVO scritto (`motivo`) — mai un «non lo so» muto.
## I dati stanno nel tavolo in `desc["copertura_script"]` (solo dati, poche decine di KB) e li stampa
## `tools/copertura_script` (e la riga di diario dell'importazione). Si calcola SOLO all'importazione: mai in partita.
## Lo script si legge con `ScriptVpxAlbero` (l'albero): niente si esegue, niente si copia.
class_name RapportoScriptVPX

const CHIAVE := "copertura_script"
const VERSIONE := 1
## Quanti percorsi del tavolo si tengono per Sub (dove una regola importata la nomina) e quanti motivi.
const MAX_PERCORSI := 3
const MAX_MOTIVI := 4
## Le chiamate che danno punti (il nome della routine di punteggio cambia da tavolo a tavolo: si riconosce dal nome).
const PAROLE_PUNTI := ["SCORE"]
## I comandi di suono della tabella di VPX.
const COMANDI_SUONO := ["PLAYSOUND", "PLAYSOUNDAT", "PLAYSOUNDATBALL", "PLAYMUSIC"]
## Quanti nodi del tavolo si guardano cercando i nomi delle Sub (il tavolo ha immagini e grafica: non servono).
const MAX_NODI_TAVOLO := 400000

## pack = cartella del tavolo VPX (script.vbs, collections/); desc = il tavolo dell'editor già convertito (con
## `suoni_regole`, `suoni_pezzi`, `timer_script`, `inserti`…). Restituisce {} se lo script non c'è.
static func analizza(pack: String, desc: Dictionary) -> Dictionary:
	var fs := pack.path_join("script.vbs") if pack != "" else ""
	if fs == "" or not FileAccess.file_exists(fs):
		return {}
	var a := ScriptVpxAlbero.leggi(FileAccess.get_file_as_string(fs))
	var pezzi := SuoniScriptVPX.pezzi_del_tavolo(desc)
	var raccolte := SuoniScriptVPX._raccolte(pack) if pack != "" else {}
	var luci := _luci(desc)
	var sub := _subs_da_albero(a, desc, pezzi, raccolte, luci)
	var rif := _riferimenti(desc, sub)
	for nome in sub:
		(sub[nome] as Dictionary)["dati"] = (rif.get(nome, []) as Array).slice(0, MAX_PERCORSI)
	# lo stato di una Sub che nessuna regola nomina dipende da chi la chiama: serve più di un giro (le Sub sono poche)
	for giro in 3:
		for nome in sub:
			var stato := _stato(sub[nome], rif.get(nome, []), sub)
			(sub[nome] as Dictionary)["stato"] = str(stato["stato"])
			(sub[nome] as Dictionary)["motivo"] = str(stato["motivo"])
	var conteggi := {"sub": 0, "function": 0, "giocata": 0, "in_parte": 0, "non_giocata": 0, "nodi": 0, "sconosciuti": 0}
	for nome in sub:
		var v: Dictionary = sub[nome]
		v["chiamata_da"] = _chiamanti(nome, v, pezzi, raccolte)
		if str(v.get("tipo", "sub")) == "function":
			conteggi["function"] = int(conteggi["function"]) + 1
		else:
			conteggi["sub"] = int(conteggi["sub"]) + 1
		conteggi[str(v["stato"])] = int(conteggi.get(str(v["stato"]), 0)) + 1
		conteggi["nodi"] = int(conteggi["nodi"]) + int(v.get("nodi", 0))
		conteggi["sconosciuti"] = int(conteggi["sconosciuti"]) + int(v.get("sconosciuti", 0))
	return {"versione": VERSIONE, "righe": int(a.get("righe", 0)), "conteggi": conteggi, "sub": sub}


## Riga per il diario dell'importazione: quante Sub il gioco gioca, quante in parte, quante no.
static func riassunto(desc: Dictionary) -> String:
	var r = desc.get(CHIAVE, {})
	if not r is Dictionary or (r.get("sub", {}) as Dictionary).is_empty():
		return ""
	var c: Dictionary = r.get("conteggi", {})
	return "Copertura dello script: %d Sub/Function — giocate %d, in parte %d, non giocate %d (nodi %d, non letti %d)" % [
		int(c.get("sub", 0)) + int(c.get("function", 0)), int(c.get("giocata", 0)), int(c.get("in_parte", 0)),
		int(c.get("non_giocata", 0)), int(c.get("nodi", 0)), int(c.get("sconosciuti", 0))]


## Le righe del rapporto, una per Sub: `SCRIPT_SUB nome=… tipo=… stato=… da=… contiene=… motivo=…`.
## `stato` = "" per tutte, altrimenti solo quelle con quello stato («non_giocata» = l'elenco delle cose da fare).
static func righe(desc: Dictionary, stato := "") -> Array:
	var out: Array = []
	var r = desc.get(CHIAVE, {})
	if not r is Dictionary:
		return out
	var nomi: Array = (r.get("sub", {}) as Dictionary).keys()
	nomi.sort()
	for nome in nomi:
		var v = r["sub"][nome]
		if not v is Dictionary:
			continue
		if stato != "" and str(v.get("stato", "")) != stato:
			continue
		out.append("SCRIPT_SUB nome=%s tipo=%s stato=%s chiamata_da=%s contiene=%s suoni=%d non_letti=%d motivo=%s dati=%s" % [
			str(nome), str(v.get("tipo", "sub")), str(v.get("stato", "?")),
			",".join((v.get("chiamata_da", []) as Array).map(func(x): return str(x))) if not (v.get("chiamata_da", []) as Array).is_empty() else "nessuno",
			_contiene_testo(v.get("contiene", {})), int(v.get("voci", 0)), int(v.get("non_lette", 0)),
			str(v.get("motivo", "")), ",".join((v.get("dati", []) as Array).map(func(x): return str(x)))])
	return out


static func _contiene_testo(c) -> String:
	if not (c is Dictionary):
		return "niente"
	var parti: Array = []
	for k in c:
		if int(c[k]) > 0:
			parti.append("%s=%d" % [str(k), int(c[k])])
	return ",".join(parti) if not parti.is_empty() else "niente"


# =====================================================================================================================
# 1) I NODI DI OGNI SUB: cosa contiene, chi chiama, quanto è capito
# =====================================================================================================================
static func _subs_da_albero(a: Dictionary, desc: Dictionary, pezzi: Array, raccolte: Dictionary, luci: Dictionary) -> Dictionary:
	var out := {}
	var chiamate: Dictionary = {}            # sub chiamante -> [sub chiamate]
	for s in a.get("sub", []):
		var d: Dictionary = s
		var nome := String(d.get("nome", "")).to_lower()
		var c := {"tipo": String(d.get("tipo", "sub")), "riga": int(d.get("riga", 0)), "riga_fine": int(d.get("riga_fine", 0)),
			"nodi": 0, "sconosciuti": 0, "contiene": {"luci": 0, "punti": 0, "suoni": 0, "timer": 0, "pezzi": 0, "dmd": 0},
			"chiama": []}
		var nomi_pezzi := {}
		for p in pezzi:
			nomi_pezzi[str(p.get("vpx", "")).to_lower()] = true
		_conta(d.get("corpo", []), c, nomi_pezzi, luci)
		var su = (desc.get(SuoniRegoleVPX.CHIAVE, {}) as Dictionary).get("sub", {}) if desc.get(SuoniRegoleVPX.CHIAVE) is Dictionary else {}
		var sv = (su as Dictionary).get(nome, {})
		if sv is Dictionary:
			c["voci"] = (sv.get("voci", []) as Array).size()
			c["non_lette"] = (sv.get("non_lette", []) as Array).size()
			c["contiene"]["suoni"] = maxi(int(c["contiene"]["suoni"]), int(c["voci"]) + int(c["non_lette"]))
		else:
			c["voci"] = 0
			c["non_lette"] = 0
		_classifica_evento(nome, c, pezzi, raccolte)
		out[nome] = c
		chiamate[nome] = c["chiama"]
	# chi chiama chi (per le Sub che non sono eventi di pezzi)
	for nome in out:
		for chiamata in (out[nome] as Dictionary).get("chiama", []):
			var k := str(chiamata)
			if not out.has(k):
				continue
			if not (out[k] as Dictionary).has("chiamata_da_sub"):
				(out[k] as Dictionary)["chiamata_da_sub"] = []
			if not ((out[k] as Dictionary)["chiamata_da_sub"] as Array).has(nome):
				((out[k] as Dictionary)["chiamata_da_sub"] as Array).append(nome)
	return out


## Che cosa è questa Sub per il tavolo: l'evento di un pezzo (`<vpx>_hit`, `<vpx>_timer`…), l'evento di una raccolta
## (`<raccolta>_hit`), un timer o una routine di regole. Dice anche se il NOSTRO motore manda quell'evento.
static func _classifica_evento(nome: String, c: Dictionary, pezzi: Array, raccolte: Dictionary) -> void:
	var m := RegEx.create_from_string("^(\\w+?)_(\\w+)$").search(nome)
	if m == null:
		return
	var base := m.get_string(1)
	var ev := m.get_string(2).to_lower()
	var lista := _lista_del_pezzo(base, pezzi)
	if lista != "":
		c["evento"] = "%s/%s" % [base, ev]
		var mappa: Dictionary = SuoniScriptVPX.EVENTI_LISTA.get(lista, {})
		if mappa.has(ev):
			c["evento_nostro"] = str(mappa[ev])
			if str(mappa[ev]) == "":
				c["evento_motivo"] = "il pezzo è importato come %s: il motore dell'editor non manda l'evento «%s»" % [lista, ev]
		else:
			var fuori := SuoniScriptVPX.EVENTI_FUORI.get(ev, "")
			c["evento_motivo"] = str(fuori) if fuori != "" else "il motore dell'editor non manda l'evento «%s» di un pezzo" % ev
		return
	if raccolte.has(base) and ev == "hit":
		c["evento"] = "raccolta %s" % base
		return
	if ev == "timer":
		c["evento"] = "timer %s" % base
		c["timer"] = base
		return
	c["evento"] = "%s/%s" % [base, ev]


## Conta quello che c'è dentro un corpo (ricorsivo): nodi, nodi sconosciuti, luci scritte, punti, suoni, timer,
## pezzi toccati, chiamate al DMD, e i nomi delle Sub chiamate.
static func _conta(nodi: Array, c: Dictionary, nomi_pezzi: Dictionary, luci: Dictionary) -> void:
	for nodo in nodi:
		if not nodo is Dictionary:
			continue
		var d: Dictionary = nodo
		var tipo := String(d.get("tipo", ""))
		c["nodi"] = int(c["nodi"]) + 1
		match tipo:
			"chiama":
				var nome := String(d.get("nome", ""))
				var mai := nome.to_upper()
				if mai in COMANDI_SUONO:
					c["contiene"]["suoni"] = int(c["contiene"]["suoni"]) + 1
				elif mai == "DMD":
					c["contiene"]["dmd"] = int(c["contiene"]["dmd"]) + 1
				else:
					for pa in PAROLE_PUNTI:
						if mai.contains(pa):
							c["contiene"]["punti"] = int(c["contiene"]["punti"]) + 1
							break
					if not (c["chiama"] as Array).has(nome.to_lower()):
						(c["chiama"] as Array).append(nome.to_lower())
				for ar in d.get("argomenti", []):
					_guarda_espressione(ar, c, nomi_pezzi, luci)
			"assegna":
				var b = d.get("bersaglio")
				if b is Dictionary and _e_luce(b, luci):
					c["contiene"]["luci"] = int(c["contiene"]["luci"]) + 1
				if b is Dictionary and _e_timer(b):
					c["contiene"]["timer"] = int(c["contiene"]["timer"]) + 1
				_guarda_espressione(d.get("valore"), c, nomi_pezzi, luci)
			"sconosciuto":
				c["sconosciuti"] = int(c["sconosciuti"]) + 1
			"se":
				for ramo in d.get("ramificazioni", []):
					if ramo is Dictionary:
						_guarda_espressione((ramo as Dictionary).get("condizione"), c, nomi_pezzi, luci)
						_conta((ramo as Dictionary).get("corpo", []), c, nomi_pezzi, luci)
			"scegli":
				_guarda_espressione(d.get("espressione"), c, nomi_pezzi, luci)
				for ramo in d.get("rami", []):
					if ramo is Dictionary:
						_conta((ramo as Dictionary).get("corpo", []), c, nomi_pezzi, luci)
			"per", "per_ogni", "ripeti", "con":
				_conta(d.get("corpo", []), c, nomi_pezzi, luci)


static func _guarda_espressione(e: Variant, c: Dictionary, nomi_pezzi: Dictionary, luci: Dictionary) -> void:
	if not (e is Dictionary):
		return
	var d: Dictionary = e
	var parti: Array = d.get("parti", [])
	if not parti.is_empty():
		var p0 := str(parti[0]).to_lower()
		if nomi_pezzi.has(p0):
			c["contiene"]["pezzi"] = int(c["contiene"]["pezzi"]) + 1
	for figlio in ["oggetto", "bersaglio", "interno", "operando", "sinistro", "destro", "condizione", "espressione", "bersaglio"]:
		if d.has(figlio) and d[figlio] is Dictionary:
			_guarda_espressione(d[figlio], c, nomi_pezzi, luci)
	for lista in ["argomenti"]:
		if d.has(lista) and d[lista] is Array:
			for x in d[lista]:
				_guarda_espressione(x, c, nomi_pezzi, luci)


static func _e_luce(b: Dictionary, luci: Dictionary) -> bool:
	if String(b.get("tipo", "")) != "membro":
		return false
	var og = b.get("oggetto")
	if not (og is Dictionary):
		return false
	var parti: Array = (og as Dictionary).get("parti", [])
	if parti.is_empty():
		return false
	return luci.has(str(parti[0]).to_lower()) and String(b.get("nome", "")).to_lower() in ["state", "isdropped"]


static func _e_timer(b: Dictionary) -> bool:
	if String(b.get("tipo", "")) != "membro":
		return false
	return String(b.get("nome", "")).to_lower() in ["enabled", "timerenabled", "timerinterval"]


# =====================================================================================================================
# 2) CHI LA CHIAMA (evento di un pezzo, altra Sub, timer) E LO STATO
# =====================================================================================================================
static func _chiamanti(nome: String, v: Dictionary, pezzi: Array, raccolte: Dictionary) -> Array:
	var out: Array = []
	# a) evento di un pezzo: `<vpx>_<evento VPX>`
	var m := RegEx.create_from_string("^(\\w+?)_(\\w+)$").search(nome)
	if m != null:
		var base := m.get_string(1)
		var ev := m.get_string(2).to_lower()
		var lista := _lista_del_pezzo(base, pezzi)
		if lista != "":
			var mappa: Dictionary = SuoniScriptVPX.EVENTI_LISTA.get(lista, {})
			if mappa.has(ev):
				var nostro := str(mappa[ev])
				out.append("evento del pezzo %s (%s/%s → %s)" % [base, lista, ev, ("il nostro «%s»" % nostro) if nostro != "" else "il motore non lo manda"])
			else:
				out.append("evento del pezzo %s (%s/%s: il motore non lo manda)" % [base, lista, ev])
		elif raccolte.has(base):
			out.append("evento dei pezzi della raccolta %s" % base)
		elif ev == "timer":
			out.append("timer %s" % base)
	# b) altre Sub
	for x in v.get("chiamata_da_sub", []):
		out.append("Sub %s" % str(x))
	# c) le voci del tavolo che nominano questa Sub (regole importate)
	for x in v.get("dati", []):
		out.append("dato del tavolo %s" % str(x))
	return out


static func _lista_del_pezzo(vpx: String, pezzi: Array) -> String:
	for p in pezzi:
		if str(p.get("vpx", "")).to_lower() == vpx:
			return str(p.get("lista", ""))
	return ""


## Lo stato di una Sub, con il motivo. `percorsi` = dove il tavolo importato la nomina.
static func _stato(v: Dictionary, percorsi: Array, sub: Dictionary) -> Dictionary:
	var motivi: Array = []
	var in_parte := false
	var sconosciuti := int(v.get("sconosciuti", 0))
	var non_lette := int(v.get("non_lette", 0))
	if not percorsi.is_empty():
		if sconosciuti > 0:
			in_parte = true
			motivi.append("%d nodi dello script che non si leggono" % sconosciuti)
		if non_lette > 0:
			in_parte = true
			motivi.append("%d suoni dentro condizioni che il gioco non sa leggere" % non_lette)
		if (v.get("chiama", []) as Array).size() > 0:
			motivi.append("chiama %d Sub (si seguono solo quelle senza condizioni)" % (v["chiama"] as Array).size())
		var st := "in_parte" if in_parte else "giocata"
		if st == "giocata" and motivi.is_empty():
			motivi.append("una regola importata la usa: il gioco la esegue")
		return {"stato": st, "motivo": "; ".join(motivi.slice(0, MAX_MOTIVI))}
	# non è nominata da nessuna regola importata: si guarda il suo evento
	var chi := (v.get("chiamata_da_sub", []) as Array)
	var evento := str(v.get("evento", ""))
	if evento != "":
		if str(v.get("evento_nostro", "")) != "":
			return {"stato": "in_parte", "motivo": "evento del pezzo: il gioco manda l'evento, ne suona i suoni e dà i punti letti, ma il corpo della Sub non si esegue"}
		return {"stato": "non_giocata", "motivo": str(v.get("evento_motivo", "evento che il nostro motore non manda"))}
	if str(v.get("timer", "")) != "":
		return {"stato": "in_parte", "motivo": "timer del tavolo: il gioco ne segue l'accensione e le luci scritte, ma il corpo della Sub non si esegue"}
	if not chi.is_empty():
		# la chiama un'altra Sub: se quella è giocata, questa è eseguita (in parte: il corpo non si esegue)
		for c in chi:
			var cs = sub.get(str(c), {})
			if cs is Dictionary and str(cs.get("stato", "")) in ["giocata", "in_parte"]:
				return {"stato": "in_parte", "motivo": "la chiama «%s», che il gioco esegue; il corpo della Sub però non si esegue" % str(c)}
		return {"stato": "non_giocata", "motivo": "la chiamano solo Sub che il gioco non esegue (%s)" % ", ".join(chi.slice(0, 3))}
	return {"stato": "non_giocata", "motivo": "nessuna regola importata la nomina e nessun evento del tavolo la chiama: lo script la usa solo da codice che il nostro gioco non esegue"}


# =====================================================================================================================
# 3) DOVE IL TAVOLO IMPORTATO NOMINA UNA SUB (i percorsi dei dati: «regole_vpx.multiball.blocco.sub»…)
# =====================================================================================================================
static func _riferimenti(desc: Dictionary, sub: Dictionary) -> Dictionary:
	var out := {}
	var nodi := [0]
	_cerca(desc, "", sub, out, nodi, 0)
	return out


static func _cerca(v: Variant, dove: String, sub: Dictionary, out: Dictionary, nodi: Array, prof: int) -> void:
	if int(nodi[0]) > MAX_NODI_TAVOLO or prof > 12:
		return
	nodi[0] = int(nodi[0]) + 1
	if v is String:
		var s := String(v)
		if s.length() <= 80 and s.find(" ") < 0:
			var k := s.to_lower()
			if sub.has(k):
				if not out.has(k):
					out[k] = []
				if (out[k] as Array).size() < MAX_PERCORSI and not (out[k] as Array).has(dove):
					(out[k] as Array).append(dove)
		return
	if v is Dictionary:
		for k in (v as Dictionary):
			var nk := str(k)
			if nk in ["immagini", "grafica_cotta", "vpx_copertura", "censimento_vpx", "vpx_tavolo",
					"vpx_script", CHIAVE, SuoniRegoleVPX.CHIAVE, "suoni_pezzi", "suoni_non_agganciabili", "copertura_script"] \
					or PercorsiVPX.CHIAVI.has(nk):
				continue
			_cerca((v as Dictionary)[k], (dove + "." + nk) if dove != "" else nk, sub, out, nodi, prof + 1)
		return
	if v is Array:
		var i := 0
		for x in (v as Array):
			if i >= 60:
				break
			_cerca(x, "%s[%d]" % [dove, i], sub, out, nodi, prof + 1)
			i += 1


static func _luci(desc: Dictionary) -> Dictionary:
	var out := {}
	for chiave in ["inserti", "luci_grandi"]:
		for e in (desc.get(chiave, []) as Array):
			if e is Dictionary and str(e.get("vpx", "")) != "":
				out[str(e["vpx"]).to_lower()] = true
	return out
