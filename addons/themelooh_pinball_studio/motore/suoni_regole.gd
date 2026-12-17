# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## SUONI DELLE REGOLE DI UN TAVOLO IMPORTATO DA VPX (R13F, 12/12/2026).
## I dati stanno nel tavolo, in `desc["suoni_regole"]` (li scrive editor/suoni_regole_vpx.gd leggendo lo script albero):
##   { "<sub minuscola>": { "voci": [ {"file": "<nome>.wav", "gain": 0.83, "riga": 4099,
##                                     "cond": [<indice>, …], "dmd": true} ],
##                          "non_lette": ["riga 5070: …"], "gia": ["<nome>.wav"], "aiuti": ["<sub>"] } },
##     "clausole": [<clausola>, …], "luci": {"<luce VPX>": "<id nostro>"}, "flag_multiball", "flag_tilt" }
## (i file sono il NOME nella cartella `suoni/` accanto al tavolo, come per i suoni dei pezzi).
## Il gioco chiama `suona(regole, desc, sub, contesto)` QUANDO ESEGUE una regola che viene da quella Sub (blocco, multiball,
## jackpot, banco/missione, battaglia, pallina extra, salva-pallina, tiro abilità, bonus): da qui partono i suoni di quella
## Sub e delle Sub che chiama senza condizioni, con le condizioni del ramo in cui stanno.
## Le CLAUSOLE di una voce si valutano ADESSO su quello che il nostro gioco ha deciso:
##   {"tipo":"espr", "espr": <espressione>, "vero": true|false}   stato delle luci del nostro tavolo, in multiball, tilt,
##                                                                 numeri, somme, confronti, And/Or/Not, INT(RND*n);
##   {"tipo":"numero", "n": 1, "primo": true}                      `Select Case <numero che ha deciso il gioco>`
##                                                                 (Case 1/2/3 dei blocchi → «ball N locked»);
##   {"tipo":"scegli", "espr": <selettore>, "n": 2, "primo": true} `Select Case <selettore leggibile>` (luce, RND…).
## Se una clausola NON si sa valutare la voce non suona: la si dichiara (l'importazione l'ha già messa in `non_lette`, e
## questo file la salta in silenzio perché non è un difetto: è una regola che il nostro gioco non ha).
## NIENTE SUONI DOPPI: i file che `suoni_pezzi` fa già partire per la stessa Sub si scartano all'importazione (`gia`), e la
## stessa voce non si ripete entro `INTERVALLO_DOPPIO`.
## SOVRAPPOSIZIONE: lo script non mette le voci in coda (`PlaySound` di VPX non ha coda), quindi ogni voce nuova TAGLIA
## quella ancora in corso: una voce non copre un'altra (canale «Voci», vedi Audio.suona_voce).
class_name SuoniRegole

const CHIAVE := "suoni_regole"
## La stessa voce non si ripete prima di questi secondi (un «Case» che torna a ogni colpo non deve gracchiare).
const INTERVALLO_DOPPIO := 0.30
## Cartella `suoni/` accanto al file del tavolo (la imposta `motore/main.gd`, come per i suoni dei pezzi).
static var cartella := ""
## Per il rapporto di fine partita: quante voci partite, quante saltate perché il file non c'è, per Sub.
static var partiti := 0
static var mancanti := 0
static var per_sub := {}
static var _ultimo := {}                 # percorso -> istante in cui è partito (niente doppioni per lo stesso evento)

## Azzera i contatori (inizio partita, prove).
static func azzera() -> void:
	partiti = 0
	mancanti = 0
	per_sub = {}
	_ultimo = {}


## A1b: VERO se il tavolo di queste regole ha lo script vero acceso e i suoni li fa lui (TavoloVPX.suoni_dallo_script).
static func suoni_dallo_script(regole) -> bool:
	if not (regole is Object):
		return false
	var t = regole.get("tavolo")
	return t is Object and t.has_method("suoni_dallo_script") and bool(t.suoni_dallo_script())


## Le voci registrate per una Sub ({} se quella Sub non ha suoni delle regole).
static func voce(desc: Dictionary, sub: String) -> Dictionary:
	var r = desc.get(CHIAVE, {}) if desc is Dictionary else {}
	if not r is Dictionary:
		return {}
	var v = (r.get("sub", {}) as Dictionary).get(sub.to_lower(), {})
	return v if v is Dictionary else {}


## Le Sub che hanno almeno un suono delle regole (nomi minuscoli).
static func subs_con_suoni(desc: Dictionary) -> Array:
	var r = desc.get(CHIAVE, {})
	if not r is Dictionary:
		return []
	return (r.get("sub", {}) as Dictionary).keys()


## Tutti i file audio usati dalle regole (percorso relativo → quante volte), per la copia accanto al tavolo e per il
## registro delle licenze: gli stessi conti dei suoni dei pezzi (`SuoniPezzi.file_usati`).
static func file_usati(desc: Dictionary) -> Dictionary:
	var out := {}
	var r = desc.get(CHIAVE, {})
	if not r is Dictionary:
		return out
	for nome in (r.get("sub", {}) as Dictionary):
		var v = r["sub"][nome]
		if not v is Dictionary:
			continue
		for e in v.get("voci", []):
			if e is Dictionary and str(e.get("file", "")) != "":
				out[str(e["file"])] = int(out.get(str(e["file"]), 0)) + 1
	return out


## Fa partire i suoni delle regole di una Sub: le voci la cui condizione è vera ADESSO.
## regole = le regole del tavolo (RegoleBase: serve per lo stato delle luci, il multiball e il tilt); desc = il tavolo;
## contesto = {"numero": int (il numero che ha deciso il gioco, -1 = nessuno), "luci": {id: stato} (quello che la regola
## ha appena deciso, per le luci che il gioco ha già cambiato), "causa": "blocco"|"multiball"|…, "t": float}.
## Restituisce quante voci sono partite davvero.
static func suona(regole, desc: Dictionary, sub: String, contesto := {}) -> int:
	# A1b (18/12/2026): con lo SCRIPT VERO acceso i suoni delle regole li fa partire lo script (PlaySound): le voci
	# ricavate all'importazione non partono più. Interruttore unico del tavolo (vale per tutte le chiamate qui dentro).
	if suoni_dallo_script(regole):
		return 0
	var s := String(sub).to_lower()
	var v := voce(desc, s)
	if (v.get("voci", []) as Array).is_empty():
		return 0
	var r = desc.get(CHIAVE, {}) if desc is Dictionary else {}
	var cx := {"regole": regole, "numero": int(contesto.get("numero", -1)), "luci": contesto.get("luci", {}),
		"multiball": _multiball_di(regole), "tilt": _tilt_di(regole),
		"flag_multiball": str((r as Dictionary).get("flag_multiball", "")).to_lower(),
		"flag_tilt": str((r as Dictionary).get("flag_tilt", "")).to_lower(),
		"flag_tiro": str((r as Dictionary).get("flag_tiro", "")).to_lower(),
		"mappa_luci": (r as Dictionary).get("luci", {}), "clausole": (r as Dictionary).get("clausole", []), "memo": {}}
	var causa := str(contesto.get("causa", "regola"))
	var n := 0
	for e in v["voci"]:
		if not (e is Dictionary):
			continue
		if not _vale(e.get("cond", []), cx):
			continue
		if _fai_partire(e, s, causa):
			n += 1
	return n


## Fa partire i suoni delle regole dell'EVENTO di un pezzo (id + evento), se quel pezzo/evento ha una Sub nello script
## (le voci sono quelle della Sub: `desc["suoni_regole"]`). Serve alle regole che il gioco esegue sull'evento di un pezzo
## (per esempio il jackpot del multiball). Restituisce quante voci sono partite.
static func suona_evento(regole, desc: Dictionary, sub: String, id: String, tipo: String, contesto := {}) -> int:
	var c := contesto.duplicate()
	c["causa"] = str(c.get("causa", "%s/%s" % [id, tipo]))
	return suona(regole, desc, sub, c)


## Riga per il rapporto di fine partita (solo con `--suoni_regola`, `--partita_guidata` o `--suoni_vpx`).
static func riassunto(desc: Dictionary) -> String:
	if cartella == "" and partiti == 0 and mancanti == 0:
		return ""
	var parti: Array = []
	for k in per_sub:
		parti.append("%s=%d" % [str(k), int(per_sub[k])])
	parti.sort()
	return "SUONI_REGOLA partiti=%d file=%d per_sub=%s mancanti=%d" % [partiti, file_usati(desc).size(),
		",".join(parti) if not parti.is_empty() else "nessuna", mancanti]


## Le righe del registro (per le prove e per il direttore): una voce partita, con la Sub e il file.
static func riga_log(sub: String, file: String, riga: int, causa: String, dmd: bool) -> String:
	return "SUONO_REGOLA sub=%s file=%s riga=%d causa=%s da_dmd=%s" % [sub, file.get_file() if file.contains("/") else file,
		riga, causa, "si" if dmd else "no"]


# =====================================================================================================================
# IL FAR PARTIRE UNA VOCE E IL VALUTARE LE CONDIZIONI
# =====================================================================================================================
static func _fai_partire(e: Dictionary, sub: String, causa: String) -> bool:
	var file := str(e.get("file", ""))
	if file == "":
		return false
	var percorso := cartella.path_join(file) if cartella != "" else file
	if not Audio.esiste(percorso):
		mancanti += 1
		if _registra():
			print("SUONO_REGOLA mancante sub=%s file=%s: il file non è accanto al tavolo" % [sub, file.get_file()])
		return false
	var ora := Time.get_ticks_msec() / 1000.0
	# R13F2: UN EVENTO SUONA UNA VOLTA SOLA PER FILE. Lo stesso file chiesto da due Sub dello stesso evento (la chiamante e
	# la sua Sub d'aiuto) non si somma: il log mostra una riga sola per suono davvero partito, e la voce non si taglia
	# da sola. Dopo `INTERVALLO_DOPPIO` secondi lo stesso file può tornare a suonare (è un altro evento).
	if ora - float(_ultimo.get(percorso, -10.0)) < INTERVALLO_DOPPIO:
		return false
	var gain := clampf(float(e.get("gain", 1.0)), 0.0, 4.0)
	if not Audio.suona_voce(percorso, gain):
		return false
	_ultimo[percorso] = ora
	partiti += 1
	per_sub[sub] = int(per_sub.get(sub, 0)) + 1
	if _registra():
		print(riga_log(sub, file, int(e.get("riga", 0)), causa, bool(e.get("dmd", false))))
	return true


static func _registra() -> bool:
	for a in ["partita_guidata", "suoni_regola", "suoni_vpx"]:
		if Parametri.argomenti.has(a):
			return true
	return false


static func _multiball_di(regole) -> bool:
	if not (regole is Object):
		return false
	var m = regole.get("multiball")
	return bool(m) if m != null else false


static func _tilt_di(regole) -> bool:
	if regole == null or not (regole is Object):
		return false
	var t = regole.get("tavolo")
	if t is Object and t.get("tilt") != null:
		return bool(t.get("tilt"))
	return false


## Tutte le clausole vere? (una clausola che non si sa valutare vale FALSO: meglio niente che un suono a caso)
static func _vale(clausole, cx: Dictionary) -> bool:
	if not (clausole is Array):
		return true
	var pool: Array = cx.get("clausole", [])
	for c in clausole:
		var cl: Dictionary = {}
		if c is int or c is float:
			var i := int(c)
			if i < 0 or i >= pool.size() or not (pool[i] is Dictionary):
				return false
			cl = pool[i]
		elif c is Dictionary:
			cl = c
		else:
			continue
		match String(cl.get("tipo", "")):
			"espr":
				var v = _valuta(cl.get("espr"), cx)
				if v == null:
					return false
				if _vero(v) != bool(cl.get("vero", true)):
					return false
			"numero":
				# `Select Case <numero che ha deciso il gioco>`: il gioco passa il numero, noi scegliamo il caso
				if not bool(cl.get("primo", true)):
					return false
				if int(cx["numero"]) < 0 or int(cx["numero"]) != int(cl.get("n", 0)):
					return false
			"scegli":
				if not bool(cl.get("primo", true)):
					return false
				var sel = _valuta_memo(cl.get("espr"), cx)
				if sel == null:
					return false
				if _num(sel) != float(cl.get("n", 0)):
					return false
			"scegli_altro":
				var sel2 = _valuta_memo(cl.get("espr"), cx)
				if sel2 == null:
					return false
				var v2 := _num(sel2)
				for x in cl.get("valori", []):
					if v2 == float(x):
						return false
	return true


static func _vero(v: Variant) -> bool:
	if v is bool:
		return v
	return _num(v) != 0.0


static func _num(v: Variant) -> float:
	if v is bool:
		return 1.0 if v else 0.0
	if v is int or v is float:
		return float(v)
	return 0.0


## Valuta un'espressione dell'albero: numero, luce `.State`, «in multiball», tilt, somme, confronti, And/Or/Not, RND/INT.
## null = non si sa (e allora la voce non suona: si dichiara).
static func _valuta(e: Variant, cx: Dictionary) -> Variant:
	if not (e is Dictionary):
		return null
	var d: Dictionary = e
	match String(d.get("tipo", "")):
		"numero":
			return float(d.get("valore", 0))
		"costante":
			match String(d.get("testo", "")).to_upper():
				"TRUE":
					return true
				"FALSE":
					return false
			return null
		"riferimento":
			var parti: Array = d.get("parti", [])
			if parti.size() >= 2 and str(parti[1]).to_lower() == "state":
				return _stato_luce_nome(str(parti[0]).to_lower(), cx)
			var p0 := _primo_nome(d)
			if parti.size() == 1 and p0 == "rnd":
				return randf()                      # `RND` senza parentesi: il dado dello script
			if p0 != "" and p0 == str(cx.get("flag_multiball", "")):
				return 1 if bool(cx["multiball"]) else 0
			if p0 != "" and p0 == str(cx.get("flag_tilt", "")):
				return 1 if bool(cx["tilt"]) else 0
			if p0 != "" and p0 == str(cx.get("flag_tiro", "")):
				# R13F3: «tiro abilità aperto» (la variabile dello script): lo stato lo sa il nostro gioco
				var reg = cx.get("regole")
				if reg is Object and reg.has_method("tiro_abilita_prendibile"):
					return 1 if bool(reg.tiro_abilita_prendibile()) else 0
				return null
			return null
		"membro":
			return _stato_luce(d, cx)
		"parentesi":
			return _valuta(d.get("interno"), cx)
		"unario":
			var op := String(d.get("operatore", "")).to_upper()
			var x = _valuta(d.get("operando"), cx)
			if x == null:
				return null
			match op:
				"-":
					return -_num(x)
				"+":
					return _num(x)
				"NOT":
					return not _vero(x)
			return null
		"operazione":
			return _operazione(String(d.get("operatore", "")).to_upper(), d.get("sinistro"), d.get("destro"), cx)
		"chiamata":
			return _funzione(d, cx)
	return null


## Il valore di `<luce>.State` nel nostro tavolo: `contesto.luci` (quello che la regola ha appena deciso) vince sullo
## stato vero delle nostre luci. null = la luce non è nel nostro tavolo (o non se ne conosce lo stato).
static func _stato_luce(d: Dictionary, cx: Dictionary) -> Variant:
	var og = d.get("oggetto")
	if not (og is Dictionary):
		return null
	var nome := _primo_nome(og)
	var prop := String(d.get("nome", "")).to_lower()
	if nome == "" or prop != "state":
		return null
	var mappa: Dictionary = cx.get("mappa_luci", {})
	if not mappa.has(nome):
		return null
	var id := str(mappa[nome])
	return _stato_luce_nome(nome, cx)


## Lo stato di una luce del nostro tavolo: `cx.luci` (quello che la regola ha appena deciso) vince sullo stato vero.
## null = la luce non è nel nostro tavolo (o non se ne conosce lo stato): la condizione non si sa, il suono non parte.
static func _stato_luce_nome(nome: String, cx: Dictionary) -> Variant:
	var mappa: Dictionary = cx.get("mappa_luci", {})
	if not mappa.has(nome):
		return null
	var id := str(mappa[nome])
	if (cx["luci"] as Dictionary).has(id):
		return _num(cx["luci"][id])
	var regole = cx.get("regole")
	if regole is Object and regole.has_method("stato_luce_gioco"):
		var s := int(regole.stato_luce_gioco(id))
		if s >= 0:
			return float(s)
	return null


static func _operazione(op: String, sinistro: Variant, destro: Variant, cx: Dictionary) -> Variant:
	var a = _valuta(sinistro, cx)
	if a == null:
		return null
	var b = _valuta(destro, cx)
	if b == null:
		return null
	match op:
		"+":
			return _num(a) + _num(b)
		"-":
			return _num(a) - _num(b)
		"*":
			return _num(a) * _num(b)
		"/":
			if _num(b) == 0.0:
				return null
			return _num(a) / _num(b)
		"\\":
			if _num(b) == 0.0:
				return null
			return floorf(_num(a) / _num(b))
		"MOD":
			if _num(b) == 0.0:
				return null
			return fmod(_num(a), _num(b))
		"=":
			if a is bool or b is bool:
				return _vero(a) == _vero(b)
			return _num(a) == _num(b)
		"<>":
			if a is bool or b is bool:
				return _vero(a) != _vero(b)
			return _num(a) != _num(b)
		"<":
			return _num(a) < _num(b)
		">":
			return _num(a) > _num(b)
		"<=":
			return _num(a) <= _num(b)
		">=":
			return _num(a) >= _num(b)
		"AND":
			return _vero(a) and _vero(b)
		"OR":
			return _vero(a) or _vero(b)
		"XOR":
			return _vero(a) != _vero(b)
	return null


## Le funzioni matematiche di VBScript che sappiamo calcolare (`INT(RND * 2)` dei premi a caso). null = non si sa.
static func _funzione(d: Dictionary, cx: Dictionary) -> Variant:
	var b = d.get("bersaglio")
	var nome := _primo_nome(b) if b is Dictionary else ""
	var args: Array = d.get("argomenti", [])
	match nome:
		"rnd":
			return randf()
		"int":
			if args.size() != 1:
				return null
			var x = _valuta(args[0], cx)
			return null if x == null else floorf(_num(x))
		"cint":
			if args.size() != 1:
				return null
			var x2 = _valuta(args[0], cx)
			return null if x2 == null else roundf(_num(x2))
		"fix":
			if args.size() != 1:
				return null
			var x3 = _valuta(args[0], cx)
			return null if x3 == null else float(int(_num(x3)))
		"clng":
			if args.size() != 1:
				return null
			var x4 = _valuta(args[0], cx)
			return null if x4 == null else roundf(_num(x4))
		"abs":
			if args.size() != 1:
				return null
			var x5 = _valuta(args[0], cx)
			return null if x5 == null else absf(_num(x5))
		"sgn":
			if args.size() != 1:
				return null
			var x6 = _valuta(args[0], cx)
			return null if x6 == null else signf(_num(x6))
	return null


## Il selettore di un `Select Case` si valuta UNA volta per voce (RND non deve dare un numero diverso a ogni clausola).
static func _valuta_memo(espr: Variant, cx: Dictionary) -> Variant:
	var chiave := str(espr)
	var memo: Dictionary = cx["memo"]
	if memo.has(chiave):
		return memo[chiave]
	var v = _valuta(espr, cx)
	memo[chiave] = v
	return v


static func _primo_nome(n: Variant) -> String:
	if not (n is Dictionary):
		return ""
	var parti: Array = (n as Dictionary).get("parti", [])
	if parti.is_empty():
		return ""
	return str(parti[0]).to_lower()
