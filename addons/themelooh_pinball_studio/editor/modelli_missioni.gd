# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## MODELLI DI MISSIONE pronti (Pinball Editor 2D v0.10, 24/11/2026). Ogni modello costruisce una missione a
## mattoncini con i pezzi che ci sono DAVVERO sul tavolo (se manca il pezzo giusto, il modello non si può usare e
## l'editor dice perché). Valori di punti e tempi = STIMA di partenza, da regolare provando.
class_name ModelliMissioni

const ELENCO := [
	["bumper", "Pioggia di colpi", "colpisci i bumper 25 volte"],
	["rampe", "Giro delle rampe", "fai 3 rampe fino in fondo"],
	["corsie", "Corsie accese", "passa nelle corsie (sensori) 6 volte"],
	["fila", "Abbatti la fila", "abbatti tutta una fila di bersagli 2 volte"],
	["tutti_bersagli", "Tiro a segno", "colpisci tutti i bersagli almeno una volta"],
	["spinner", "Elica", "fai girare lo spinner 30 volte"],
	["buca", "Caccia alla buca", "prendi la buca 2 volte"],
	["combo", "Combo", "3 tiri di fila entro 4 secondi l'uno dall'altro"],
	["a_tempo", "Corsa contro il tempo", "15 colpi in 30 secondi"],
	["hurry_up", "Hurry-up", "presto! il premio cala ogni secondo finché non prendi il tiro"],
	["jackpot", "Multiball jackpot", "multiball: 3 jackpot da prendere"],
	["wizard", "Modalità finale", "si sblocca dopo 6 missioni: multiball, punti doppi, gran premio"],
	["cattura", "Cattura", "colpisci 5 volte, poi la buca: catturi un oggetto della collezione"],
	["viaggio", "Viaggio", "2 rampe (o 2 buche): si passa alla zona successiva"],
	["tieni_vivo", "Tieni acceso", "tieni vivi i bumper per 15 secondi (un colpo almeno ogni 4 s)"],
	["energia", "Corsa all'energia", "fai 4 rampe prima che finisca l'energia (si ricarica con lo spinner o i bumper)"],
	# v0.31 (Color Domination Pinball, generici: servono i pezzi «territori» e la conquista accesa)
	["conquista", "Conquista", "conquista 2 territori"],
	["difendi", "Difendi", "respingi 2 attacchi rivali (colpisci il territorio durante il preavviso)"],
	["rifornimento", "Rifornimento", "ricarica l'inchiostro alla BASE, poi conquista un territorio entro 40 s"],
	["cattura_torrette", "Torrette tue", "colpisci le torrette 4 volte: sparano il tuo colore"],
	["raffica_navetta", "Raffica di colore", "fai partire 2 volte la raffica della navetta"],
	["dominazione", "Dominazione", "conquista TUTTI i territori: multiball e punti doppi"],
	# v0.34 (28/11, idee di gioco dal tavolo pilota; codice nostro)
	["parola", "Parola", "accendi tutte le lettere: ogni bersaglio (o corsia) della fila è una lettera"],
	["battaglie", "Battaglie", "30 secondi per vincere una sfida: ogni volta una sfida diversa"],
	["lock", "Lock e multiball", "blocca 2 palline nella buca, poi la terza libera tutte: multiball"],
	["mistero", "Premio misterioso", "accendi il mistero, poi la buca dà un premio a caso"],
	["salva_veloce", "Salva-pallina veloce", "accendi la mitragliatrice: per 20 s ogni pallina persa torna subito"],
]

## Nomi in inglese (tabellone in inglese)
const NOMI_EN := {"bumper": "Bumper Storm", "rampe": "Ramp Tour", "corsie": "Lane Lights", "fila": "Drop the Bank",
	"tutti_bersagli": "Sharpshooter", "spinner": "Propeller", "buca": "Hole Hunt", "combo": "Combo", "a_tempo": "Beat the Clock",
	"hurry_up": "Hurry-Up", "jackpot": "Multiball Jackpot", "wizard": "Wizard Mode", "cattura": "Capture", "viaggio": "Journey", "tieni_vivo": "Keep It Lit", "energia": "Energy Run",
	"conquista": "Conquest", "difendi": "Defend", "rifornimento": "Refuel", "cattura_torrette": "Turret Takeover",
	"raffica_navetta": "Color Barrage", "dominazione": "Domination",
	"parola": "Word", "battaglie": "Battles", "lock": "Lock & Multiball", "mistero": "Mystery Award", "salva_veloce": "Quick Ball Save"}

static func _conquista_ok(desc: Dictionary) -> String:
	if _ha(desc, "territori").is_empty():
		return "sul tavolo non ci sono territori"
	if not desc.get("conquista") is Dictionary:
		return "la conquista non è accesa (impostazioni del tavolo)"
	return ""

static func _ha(desc: Dictionary, k: String, filtro := Callable()) -> Array:
	var out: Array = []
	for e in desc.get(k, []):
		if e is Dictionary and e.has("id") and not e.has("da_nastro") and (not filtro.is_valid() or filtro.call(e)):
			out.append(e)
	return out

## Le rampe vere: anche i NASTRI alzati (nel gioco sono rampe, id "<nastro>@rampa").
static func _rampe(desc: Dictionary) -> Array:
	return desc.get("rampe", []).filter(func(e): return e is Dictionary and e.has("id"))

static func _file(desc: Dictionary) -> Array:
	var g := {}
	for b in _ha(desc, "bersagli", func(e): return bool(e.get("abbattibile", false)) and str(e.get("gruppo", "")) != ""):
		g[str(b["gruppo"])] = true
	return g.keys()

## [{id, nome, testo, ok, perche}] per la finestra «Aggiungi da modello».
static func disponibili(desc: Dictionary) -> Array:
	var out: Array = []
	for v in ELENCO:
		var m := crea(v[0], desc)
		out.append({"id": v[0], "nome": v[1], "testo": v[2], "ok": not m.has("errore"), "perche": str(m.get("errore", ""))})
	return out

## La missione del modello (con "errore" se sul tavolo manca il pezzo che serve).
static func crea(modello: String, desc: Dictionary) -> Dictionary:
	var nome := modello
	for v in ELENCO:
		if v[0] == modello:
			nome = v[1]
	var m := {"nome": nome, "nome_en": NOMI_EN.get(modello, nome), "attiva": true, "ripeti": true, "modello": modello}
	var colpo := "bumper" if not _ha(desc, "bumper").is_empty() else ("bersaglio" if not _ha(desc, "bersagli").is_empty() else "qualsiasi")
	match modello:
		"bumper":
			if _ha(desc, "bumper").is_empty():
				return {"errore": "sul tavolo non ci sono bumper"}
			m["fasi"] = [{"quando": {"tipo": "bumper"}, "volte": 25, "testo": "colpisci i bumper"}]
			m["premio"] = {"punti": 50000}
		"rampe":
			if _rampe(desc).is_empty():
				return {"errore": "sul tavolo non ci sono rampe"}
			m["fasi"] = [{"quando": {"tipo": "rampa"}, "volte": 3, "testo": "fai le rampe fino in fondo"}]
			m["premio"] = {"punti": 100000}
		"corsie":
			if _ha(desc, "sensori").is_empty():
				return {"errore": "sul tavolo non ci sono corsie con sensore"}
			m["fasi"] = [{"quando": {"tipo": "sensore"}, "volte": 6, "testo": "passa nelle corsie"}]
			m["premio"] = {"punti": 40000}
		"fila":
			var f := _file(desc)
			if f.is_empty():
				return {"errore": "sul tavolo non c'è una fila di bersagli abbattibili"}
			m["fasi"] = [{"quando": {"tipo": "fila"}, "volte": 2, "testo": "abbatti tutta la fila"}]
			m["premio"] = {"punti": 75000, "bonus_x": 1}
		"tutti_bersagli":
			if _ha(desc, "bersagli").size() < 2:
				return {"errore": "servono almeno 2 bersagli"}
			m["fasi"] = [{"quando": {"tipo": "bersaglio"}, "modo": "tutti", "testo": "colpisci tutti i bersagli"}]
			m["premio"] = {"punti": 80000}
		"spinner":
			if _ha(desc, "spinner").is_empty():
				return {"errore": "sul tavolo non c'è uno spinner"}
			m["fasi"] = [{"quando": {"tipo": "spinner"}, "volte": 30, "testo": "fai girare lo spinner"}]
			m["premio"] = {"punti": 40000}
		"buca":
			if _ha(desc, "buche").is_empty():
				return {"errore": "sul tavolo non ci sono buche"}
			m["fasi"] = [{"quando": {"tipo": "buca"}, "volte": 2, "testo": "prendi la buca"}]
			m["premio"] = {"punti": 60000}
		"combo":
			var tipo := "rampa" if not _rampe(desc).is_empty() else ("sensore" if not _ha(desc, "sensori").is_empty() else colpo)
			m["fasi"] = [{"quando": {"tipo": tipo}, "modo": "combo", "volte": 3, "finestra": 4.0, "testo": "combo: 3 tiri di fila"}]
			m["premio"] = {"punti": 150000}
		"a_tempo":
			m["tempo"] = 30.0
			m["fasi"] = [{"quando": {"tipo": colpo}, "volte": 15, "testo": "presto: 15 colpi"}]
			m["premio"] = {"punti": 100000}
		"hurry_up":
			var tipo2 := "buca" if not _ha(desc, "buche").is_empty() else ("rampa" if not _rampe(desc).is_empty() else "")
			if tipo2 == "":
				return {"errore": "serve una buca o una rampa"}
			m["tempo"] = 30.0
			m["fasi"] = [{"quando": {"tipo": tipo2}, "modo": "hurry_up", "cala": 10000.0, "premio": {"punti": 500000, "minimo": 50000}}]
		"jackpot":
			var tipo3 := "rampa" if not _rampe(desc).is_empty() else ("buca" if not _ha(desc, "buche").is_empty() else colpo)
			m["inizio"] = {"multiball": 1, "salva_pallina": 15.0}
			m["fasi"] = []
			for i in 3:
				m["fasi"].append({"quando": {"tipo": tipo3}, "volte": 1, "testo": "JACKPOT %d/3" % (i + 1), "premio": {"punti": 250000 * (i + 1)}})
			m["premio"] = {"punti": 250000}
		"tieni_vivo":
			var tv := "bumper" if not _ha(desc, "bumper").is_empty() else ("spinner" if not _ha(desc, "spinner").is_empty() else "")
			if tv == "":
				return {"errore": "servono bumper o uno spinner"}
			m["fasi"] = [{"quando": {"tipo": tv}, "modo": "stato", "durata": 15.0, "finestra": 4.0, "testo": "tieni acceso!"}]
			m["premio"] = {"punti": 120000}
		"energia":
			var bersaglio := "rampa" if not _rampe(desc).is_empty() else ("buca" if not _ha(desc, "buche").is_empty() else "")
			if bersaglio == "":
				return {"errore": "serve una rampa o una buca"}
			var ric := "spinner" if not _ha(desc, "spinner").is_empty() else colpo
			m["energia"] = {"luci": 6, "cala": 5.0, "ricarica": {"tipo": ric}}
			m["fasi"] = [{"quando": {"tipo": bersaglio}, "volte": 4, "testo": "4 tiri prima che finisca l'energia"}]
			m["premio"] = {"punti": 200000}
		"wizard":
			m["sblocco"] = {"completate": 6}
			m["ripeti"] = true
			m["priorita"] = 1                 # v0.13: è una MODALITÀ: parte da sola e mette in pausa la missione in corso
			m["inizio"] = {"multiball": 2, "salva_pallina": 30.0, "punti_x": 2}
			m["tempo"] = 60.0
			m["fasi"] = [{"quando": {"tipo": "qualsiasi"}, "volte": 60, "testo": "MODALITÀ FINALE: colpisci tutto"}]
			m["premio"] = {"punti": 5000000, "pallina_extra": true}
		"cattura":
			if not desc.get("collezione") is Dictionary or (desc["collezione"].get("oggetti", []) as Array).is_empty():
				return {"errore": "prima crea la collezione (Collezione e zone)"}
			var tipo4 := "buca" if not _ha(desc, "buche").is_empty() else ("rampa" if not _rampe(desc).is_empty() else colpo)
			m["fasi"] = [{"quando": {"tipo": colpo}, "volte": 5, "testo": "apri la cattura"},
				{"quando": {"tipo": tipo4}, "volte": 1, "testo": "CATTURA!"}]
			m["premio"] = {"cattura": true}
		"viaggio":
			if not desc.get("zone") is Array or (desc["zone"] as Array).size() < 2:
				return {"errore": "prima crea almeno 2 zone (Collezione e zone)"}
			var tipo5 := "rampa" if not _rampe(desc).is_empty() else ("buca" if not _ha(desc, "buche").is_empty() else colpo)
			m["fasi"] = [{"quando": {"tipo": tipo5}, "volte": 2, "testo": "viaggia: 2 tiri"}]
			m["premio"] = {"punti": 50000, "zona_avanti": true}
		"conquista", "difendi", "rifornimento", "dominazione":
			var e := _conquista_ok(desc)
			if e != "":
				return {"errore": e}
			match modello:
				"conquista":
					m["fasi"] = [{"quando": {"tipo": "territorio"}, "volte": 2, "testo": "conquista 2 territori"}]
					m["premio"] = {"punti": 150000}
				"difendi":
					m["fasi"] = [{"quando": {"tipo": "difesa"}, "volte": 2, "testo": "respingi 2 attacchi"}]
					m["premio"] = {"punti": 120000, "salva_pallina": 15.0}
				"rifornimento":
					if (desc["conquista"].get("inchiostro", {}).get("ricarica", []) as Array).is_empty():
						return {"errore": "manca il tiro che ricarica l'inchiostro (BASE)"}
					m["fasi"] = [{"quando": {"tipo": "ricarica"}, "volte": 1, "testo": "torna alla BASE"},
						{"quando": {"tipo": "territorio"}, "volte": 1, "entro": 40.0, "testo": "ora conquista!"}]
					m["premio"] = {"punti": 200000, "bonus_x": 1}
				"dominazione":
					m["sblocco"] = {"completate": 3}
					m["priorita"] = 1
					m["fasi"] = [{"quando": {"tipo": "dominazione"}, "volte": 1, "testo": "DOMINA: tutti i territori"}]
					m["premio"] = {"punti": 2000000, "multiball": 2, "pallina_extra": true}
		"cattura_torrette":
			if _ha(desc, "torrette").is_empty():
				return {"errore": "sul tavolo non ci sono torrette"}
			m["fasi"] = [{"quando": {"tipo": "torretta"}, "volte": 4, "testo": "colpisci le torrette"}]
			m["premio"] = {"punti": 90000}
		"raffica_navetta":
			if _ha(desc, "torrette", func(e): return str(e.get("territorio", "")) != "" and str(e.get("attiva_con", "")) != "").is_empty():
				return {"errore": "serve una torretta con RAFFICA (territorio + «parte quando»)"}
			m["fasi"] = [{"quando": {"tipo": "raffica"}, "volte": 2, "testo": "fai partire la raffica"}]
			m["premio"] = {"punti": 180000}
		"parola":
			var lettere := _lettere(desc)
			if lettere.size() < 3:
				return {"errore": "servono almeno 3 bersagli o corsie dello stesso gruppo (le lettere)"}
			m["fasi"] = [{"quando": {"tipo": lettere[0]}, "modo": "tutti", "ids": lettere.slice(1), "testo": "accendi tutte le lettere"}]
			m["premio"] = {"punti": 150000, "bonus_x": 1}
		"battaglie":
			var vv := _varianti_battaglia(desc)
			if vv.size() < 2:
				return {"errore": "servono almeno 2 tipi di pezzi diversi (bumper, rampe, spinner, bersagli, corsie, buche)"}
			m["varianti"] = vv
			m["fasi"] = vv[0]["fasi"]
			m["tempo"] = 30.0
			m["premio"] = {"punti": 250000}
		"lock":
			var lk := _buca_lock(desc)
			if lk.is_empty():
				return {"errore": "serve una buca che restituisce la pallina (o una prigione)"}
			var q := {"tipo": "prigione" if str(lk.get("tipo", "")) == "prigione" else "buca", "id": str(lk["id"])}
			m["fasi"] = [{"quando": q, "volte": 1, "testo": "LOCK: tira nella buca", "premio": {"blocca": true}},
				{"quando": q, "volte": 1, "testo": "LOCK 2: ancora la buca", "premio": {"blocca": true}},
				{"quando": q, "volte": 1, "testo": "MULTIBALL: libera le palline", "premio": {"libera": true, "punti": 100000}}]
			m["premio"] = {"punti": 50000}
		"mistero":
			var bm := _buca_lock(desc, ["pyramid", "piramid", "myst", "mister"])
			if bm.is_empty():
				return {"errore": "serve una buca"}
			var acc := "spinner" if not _ha(desc, "spinner").is_empty() else colpo
			m["fasi"] = [{"quando": {"tipo": acc}, "volte": 10 if acc == "spinner" else 6, "testo": "accendi il mistero"},
				{"quando": {"tipo": "buca", "id": str(bm["id"])}, "volte": 1, "testo": "PREMIO MISTERIOSO: la buca!", "premio": {"misterioso": true}}]
			m["premio"] = {}
		"salva_veloce":
			var sv := "spinner" if not _ha(desc, "spinner").is_empty() else ("sensore" if not _ha(desc, "sensori").is_empty() else colpo)
			m["fasi"] = [{"quando": {"tipo": sv}, "volte": 15, "testo": "carica la mitragliatrice"}]
			m["premio"] = {"salva_tutte": 20.0, "messaggio": "MITRAGLIATRICE: 20 s"}
		_:
			return {"errore": "modello sconosciuto: " + modello}
	return m

## PAROLA: [tipo, id…] del gruppo con più pezzi (3-8) tra bersagli e corsie; senza gruppi, i bersagli (se 3-8).
static func _lettere(desc: Dictionary) -> Array:
	var migliore: Array = []
	for k in [["bersagli", "bersaglio"], ["sensori", "sensore"]]:
		var g := {}
		for e in _ha(desc, k[0]):
			var gr := str(e.get("gruppo", ""))
			if gr != "":
				if not g.has(gr):
					g[gr] = []
				g[gr].append(str(e["id"]))
		for gr in g:
			var n: int = (g[gr] as Array).size()
			if n >= 3 and n <= 8 and n > migliore.size() - 1:
				migliore = [k[1]] + g[gr]
	if migliore.is_empty():
		var bb := _ha(desc, "bersagli")
		if bb.size() >= 3 and bb.size() <= 8:
			migliore = ["bersaglio"] + bb.map(func(e): return str(e["id"]))
	return migliore

## BATTAGLIE: una sfida per ogni tipo di pezzo che c'è (valori = STIMA di partenza).
static func _varianti_battaglia(desc: Dictionary) -> Array:
	var vv: Array = []
	if not _ha(desc, "bumper").is_empty():
		vv.append({"nome": "Pioggia", "nome_en": "Storm", "fasi": [{"quando": {"tipo": "bumper"}, "volte": 12, "testo": "12 bumper in 30 s"}]})
	if not _rampe(desc).is_empty():
		vv.append({"nome": "Rampe", "nome_en": "Ramps", "fasi": [{"quando": {"tipo": "rampa"}, "volte": 2, "testo": "2 rampe in 30 s"}]})
	if not _ha(desc, "spinner").is_empty():
		vv.append({"nome": "Elica", "nome_en": "Spin", "fasi": [{"quando": {"tipo": "spinner"}, "volte": 20, "testo": "20 giri di spinner in 30 s"}]})
	if _ha(desc, "bersagli").size() >= 2:
		vv.append({"nome": "Bersagli", "nome_en": "Targets", "fasi": [{"quando": {"tipo": "bersaglio"}, "volte": 5, "testo": "5 bersagli in 30 s"}]})
	if not _ha(desc, "sensori").is_empty():
		vv.append({"nome": "Corsie", "nome_en": "Lanes", "fasi": [{"quando": {"tipo": "sensore"}, "volte": 5, "testo": "5 corsie in 30 s"}]})
	if not _ha(desc, "buche", func(e): return str(e.get("tipo", "")) != "scarico").is_empty():
		vv.append({"nome": "Buca", "nome_en": "Hole", "fasi": [{"quando": {"tipo": "buca"}, "volte": 1, "testo": "una buca in 30 s"}]})
	return vv

## Buca per lock o mistero: prima una prigione, poi una buca il cui nome contiene una parola data, poi la prima buca
## che restituisce la pallina (mai lo scarico).
static func _buca_lock(desc: Dictionary, parole := ["lock"]) -> Dictionary:
	# (tavolo pilota) mai lo scarico né le buche FUORI dal tavolo (alcuni tavoli importati le usano come magazzino di palline)
	var dim: Vector2 = desc.get("dimensioni", Vector2(514, 1142))
	var buche := _ha(desc, "buche", func(e): return str(e.get("tipo", "")) != "scarico" and Rect2(Vector2.ZERO, dim).has_point(Vector2(e.get("pos", Vector2(-1, -1)))))
	if parole == ["lock"]:
		for b in buche:
			if str(b.get("tipo", "")) == "prigione":
				return b
	for p in parole:
		for b in buche:
			if p in (str(b["id"]) + " " + str(b.get("vpx", ""))).to_lower():
				return b
	return buche[0] if not buche.is_empty() else {}

## Problemi delle missioni (per CONTROLLA): pezzo citato che non esiste più, gruppo vuoto, missione mai sbloccabile.
static func controlla(desc: Dictionary) -> Array:
	var out: Array = []
	var ids := {}
	for k in ["bumper", "bersagli", "rampe", "buche", "spinner", "sensori", "elastici", "kickback", "cancelli", "fionde", "muri"]:
		for e in desc.get(k, []):
			if e is Dictionary and e.has("id"):
				ids[str(e["id"])] = true
	var lista: Array = desc.get("missioni", []) if desc.get("missioni") is Array else []
	var mids := {}
	for m in lista:
		mids[str(m.get("id", ""))] = true
	for m in lista:
		if not m is Dictionary or not bool(m.get("attiva", true)):
			continue
		var nome := str(m.get("nome", m.get("id", "")))
		if (m.get("fasi", []) as Array).is_empty():
			out.append("Missione «%s»: non ha fasi, non parte mai." % nome)
		for f in m.get("fasi", []):
			var q: Dictionary = f.get("quando", {})
			if str(q.get("id", "")) != "" and not ids.has(str(q["id"])):
				out.append("Missione «%s»: il pezzo «%s» non esiste più." % [nome, q["id"]])
			for x in f.get("ids", []):
				if not ids.has(str(x)):
					out.append("Missione «%s»: il pezzo «%s» non esiste più." % [nome, x])
		var sb: Dictionary = m.get("sblocco", {}) if m.get("sblocco") is Dictionary else {}
		if str(sb.get("dopo", "")) != "" and not mids.has(str(sb["dopo"])):
			out.append("Missione «%s»: si sblocca dopo una missione che non c'è più." % nome)
		if int(sb.get("completate", 0)) > lista.size() - 1:
			out.append("Missione «%s»: chiede %d missioni completate ma ce ne sono solo %d: non si sblocca mai." % [nome, int(sb["completate"]), lista.size() - 1])
		# v0.18.3: dipende da una missione spenta
		var dopo := str(sb.get("dopo", ""))
		for m2 in lista:
			if m2 is Dictionary and str(m2.get("id", "")) == dopo and dopo != "" and not bool(m2.get("attiva", true)):
				out.append("Missione «%s»: si sblocca dopo «%s», che è spenta: non parte mai." % [nome, m2.get("nome", dopo)])
		# v0.18.3: energia senza un tiro di ricarica che esista sul tavolo
		var en = m.get("energia")
		if en is Dictionary and float(en.get("cala", 4.0)) * float(en.get("luci", 6)) < 10.0:
			out.append("Missione «%s»: l'energia dura meno di 10 s: quasi impossibile." % nome)
	# v0.18.3: CICLI IMPOSSIBILI (A dopo B, B dopo A…): nessuna missione del giro parte mai
	for g in cicli(lista):
		out.append("Missioni in cerchio: %s → di nuovo la prima. Ognuna aspetta l'altra: non parte nessuna." % " → ".join(g.map(func(x): return "«%s»" % _nome_id(lista, x))))
	return out

static func _nome_id(lista: Array, id: String) -> String:
	for m in lista:
		if m is Dictionary and str(m.get("id", "")) == id:
			return str(m.get("nome", id))
	return id

## Giri chiusi nelle dipendenze «si sblocca dopo» (ogni giro una volta, come elenco di id).
static func cicli(lista: Array) -> Array:
	var dopo := {}
	for m in lista:
		if m is Dictionary and m.get("sblocco") is Dictionary and str(m["sblocco"].get("dopo", "")) != "":
			dopo[str(m.get("id", ""))] = str(m["sblocco"]["dopo"])
	var out: Array = []
	var visti := {}
	for inizio in dopo:
		if visti.has(inizio):
			continue
		var strada: Array = []
		var x: String = inizio
		while dopo.has(x) and not strada.has(x) and not visti.has(x):
			strada.append(x)
			x = dopo[x]
		if strada.has(x):
			out.append(strada.slice(strada.find(x)))
		for y in strada:
			visti[y] = true
	return out

## Livelli dello schema: [[id, ...] per colonna]; colonna 0 = missioni che non aspettano un'altra missione.
static func colonne(lista: Array) -> Array:
	var dopo := {}
	for m in lista:
		if m is Dictionary and m.get("sblocco") is Dictionary and str(m["sblocco"].get("dopo", "")) != "":
			dopo[str(m.get("id", ""))] = str(m["sblocco"]["dopo"])
	var prof := {}
	for m in lista:
		if not m is Dictionary:
			continue
		var id := str(m.get("id", ""))
		var d := 0
		var x := id
		var giro := {}
		while dopo.has(x) and not giro.has(x):
			giro[x] = true
			x = dopo[x]
			d += 1
		prof[id] = d if not giro.has(x) else -1          # -1 = in un cerchio
	var out: Array = []
	for id in prof:
		var c: int = prof[id] if prof[id] >= 0 else 99
		while out.size() <= mini(c, 98) and c != 99:
			out.append([])
		if c == 99:
			continue
		out[c].append(id)
	var in_cerchio: Array = prof.keys().filter(func(k): return prof[k] < 0)
	if not in_cerchio.is_empty():
		out.append(in_cerchio)
	return out
