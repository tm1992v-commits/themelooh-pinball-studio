# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## LETTORE UNICO DELLO SCRIPT DI UN TAVOLO VPX — SECONDA PARTE: L'ALBERO (R13E, 11/12/2026).
## Dai token di `ScriptVpxToken` qui si costruisce l'ALBERO del programma: la radice tiene il codice globale (`Dim`,
## `Const`, le istruzioni fuori dalle Sub) e l'elenco delle `Sub`/`Function` (nome, parametri, riga di inizio e di fine,
## corpo). Dentro ogni corpo ci sono i nodi dei costrutti di VBScript:
##  - `assegna` (anche `Set x = New …`), `chiama` (con e senza parentesi, anche `Call x …`),
##  - `se` (If/ElseIf/Else/End If e l'If su una riga sola), `scegli` (Select Case, più valori per `Case`, `Case Else`,
##    `Case 1 To 5`, `Case Is > 3`),
##  - `per` (For…To…Step…Next), `per_ogni` (For Each…In…Next),
##  - `ripeti` (Do While/Until…Loop, Do…Loop While/Until, While…Wend),
##  - `con` (With…End With: dentro, i `.Proprietà` vengono RISOLTI con l'oggetto del With: il nodo porta `con_oggetto`,
##    `risolto` e le `parti` complete, mentre `testo` resta quello scritto nello script),
##  - `esci` (Exit Sub/Function/For/Do), `dichiara` (Dim/Const/ReDim), `impostazione` (Option Explicit, Randomize,
##    On Error …: istruzioni che si capiscono ma non cambiano niente per noi),
##  - le ESPRESSIONI come albero, con la precedenza degli operatori di VBScript (`PRECEDENZA`): `operazione`, `unario`,
##    `numero`, `stringa`, `costante`, `riferimento`, `chiamata`, `membro`, `nuovo`, `parentesi`.
## Ogni nodo porta `riga` e `testo`: il testo è quello ORIGINALE dello script (la riga o le righe da cui il nodo viene,
## con gli spazi di testa e di coda tolti), mai una nostra riscrittura.
## REGOLA D'ORO: quello che non si capisce diventa un nodo `sconosciuto` con la sua riga e il suo testo — MAI ignorato in
## silenzio — e non ferma mai la lettura: lo script si legge fino in fondo anche con righe strane.
## Questo file AFFIANCA i lettori che ci sono già (regole/luci/suoni/timer/meccaniche): non li tocca.
## Uso: ScriptVpxAlbero.leggi(testo) -> albero; ScriptVpxAlbero.riassunto(albero) -> Dictionary (conteggi, nodi
## sconosciuti, chiamate di suono per Sub). Si usa SOLO all'importazione e nell'editor: mai durante la partita.
class_name ScriptVpxAlbero

const VERSIONE := 1

## Precedenza degli operatori di VBScript (più alto = lega prima), come la elenca il linguaggio:
## prima `^`, poi il meno unario, `* /`, `\`, `Mod`, `+ -`, `&`, i confronti, `Not`, `And`, `Or`, `Xor`, `Eqv`, `Imp`.
const PRECEDENZA := {
	"IMP": 1, "EQV": 2, "XOR": 3, "OR": 4, "AND": 5,
	"=": 6, "<>": 6, "<": 6, ">": 6, "<=": 6, ">=": 6, "IS": 6,
	"&": 7,
	"+": 8, "-": 8,
	"MOD": 9,
	"\\": 10,
	"*": 11, "/": 11,
	"^": 12,
}
## Il meno/più unario lega più di tutto; `Not` lega meno dei confronti (`Not a = b` vuol dire `Not (a = b)`).
const PRECEDENZA_UNARIO := 13
const PRECEDENZA_NOT := 6

## Come finisce una Sub/Function: un blocco lasciato aperto (un `For` senza `Next`, un `If` senza `End If`) si ferma
## qui invece di mangiarsi le Sub che vengono dopo, e il nodo dice «non_chiuso».
const TERM_SUB := [["END", "SUB"], ["END", "FUNCTION"]]

## Le chiamate che suonano qualcosa (richiesta del proprietario: i suoni che oggi partono solo dalle regole).
const SUONI := {"PLAYSOUND": true, "PLAYSOUNDAT": true, "PLAYSOUNDATBALL": true, "PLAYSOUNDATPLAYER": true}

## Quanti caratteri del testo di un nodo sconosciuto si tengono negli esempi del riassunto.
const LUNGHEZZA_ESEMPIO := 80


## Legge lo script e restituisce l'albero. Non fallisce mai e non lancia eccezioni: un pezzo che non si capisce diventa
## un nodo `sconosciuto` e la lettura va avanti fino all'ultima riga.
static func leggi(sorgente: String) -> Dictionary:
	var p := _P.new()
	return p.script(sorgente)


## Nome storico della stessa cosa (le prove e i rapporti usano tutti e due): `albero` = `leggi`.
static func albero(sorgente: String) -> Dictionary:
	return leggi(sorgente)


## Chiave con cui si raggruppa un nodo sconosciuto nei rapporti: la prima parola del testo (per esempio `VPMTIMER.ADDTIMER`
## oppure `MSGBOX`), così i pezzi successivi sanno quale costrutto manca senza leggere mille righe.
static func chiave_sconosciuto(testo: String) -> String:
	var s := testo.strip_edges()
	if s == "":
		return "(vuoto)"
	var fine := 0
	while fine < s.length():
		var c := s.unicode_at(fine)
		if c == 32 or c == 9 or c == 40 or c == 58 or c == 44 or c == 61 or c == 34:
			break
		fine += 1
	if fine == 0:
		return "(simbolo)"
	var testa := s.substr(0, fine)
	if testa.length() > 40:
		testa = testa.substr(0, 40)
	return testa.to_upper()


## Riepilogo dell'albero per il rapporto (pezzo P2): quante Sub/Function, quanti nodi per tipo, i nodi sconosciuti con
## riga e testo (e i loro tipi più frequenti) e le chiamate di suono raggruppate per Sub, con le Sub d'aiuto che le
## contengono. Nessun nome di tavolo o di pezzo è scritto qui dentro: vale per tutti i tavoli.
static func riassunto(a: Dictionary) -> Dictionary:
	var acc := _acc_vuoto()
	var codice: Array = a.get("codice", [])
	_conta(codice, acc, "")
	var nsub := 0
	var nfun := 0
	var elenco: Array = []
	for s in a.get("sub", []):
		var d: Dictionary = s
		var nome := String(d.get("nome", ""))
		var tipo := String(d.get("tipo", "sub"))
		if tipo == "function":
			nfun += 1
		else:
			nsub += 1
		var sub_acc := _acc_vuoto()
		_conta(d.get("corpo", []), sub_acc, nome)
		_fondi(acc, sub_acc)
		elenco.append({
			"nome": nome, "tipo": tipo, "riga": int(d.get("riga", 0)), "riga_fine": int(d.get("riga_fine", 0)),
			"parametri": d.get("parametri", []), "nodi": sub_acc["nodi"], "nodi_espressione": sub_acc["nodi_espressione"],
			"sconosciuti": (sub_acc["sconosciuti"] as Array).size(),
			"suoni": (sub_acc["suoni"].get(nome, []) as Array).size(),
		})
	var r := {
		"versione": VERSIONE,
		"righe": int(a.get("righe", 0)),
		"sub": nsub,
		"function": nfun,
		"nodi": acc["nodi"],
		"nodi_espressione": acc["nodi_espressione"],
		"sconosciuti": acc["sconosciuti"],
		"tipi_sconosciuti": acc["tipi_sconosciuti"],
		"suoni": acc["suoni"],
		"suoni_totali": 0,
		"suoni_con_aiuti": {},
		"sub_elenco": elenco,
	}
	var con_suoni := {}
	for k in (acc["suoni"] as Dictionary):
		var v: Array = (acc["suoni"] as Dictionary)[k]
		r["suoni_totali"] = int(r["suoni_totali"]) + v.size()
		if v.size() > 0:
			con_suoni[String(k)] = true
	# «routine che le contengono»: le Sub chiamate da questa che dentro hanno chiamate di suono
	var aiuti := {}
	for k in (acc["chiamate"] as Dictionary):
		var nomi: Array = []
		for nome in (acc["chiamate"] as Dictionary)[k]:
			var n2 := String(nome)
			if con_suoni.has(n2) and n2 != String(k) and not nomi.has(n2):
				nomi.append(n2)
		if not nomi.is_empty():
			aiuti[String(k)] = nomi
	r["suoni_con_aiuti"] = aiuti
	return r


static func _acc_vuoto() -> Dictionary:
	return {"nodi": {}, "nodi_espressione": {}, "sconosciuti": [], "tipi_sconosciuti": {}, "suoni": {}, "chiamate": {}}


## Unisce i conteggi di una Sub nei conteggi di tutto lo script.
static func _fondi(dest: Dictionary, da: Dictionary) -> void:
	for k in (da["nodi"] as Dictionary):
		(dest["nodi"] as Dictionary)[k] = int((dest["nodi"] as Dictionary).get(k, 0)) + int((da["nodi"] as Dictionary)[k])
	for k in (da["nodi_espressione"] as Dictionary):
		(dest["nodi_espressione"] as Dictionary)[k] = int((dest["nodi_espressione"] as Dictionary).get(k, 0)) + int((da["nodi_espressione"] as Dictionary)[k])
	for x in (da["sconosciuti"] as Array):
		(dest["sconosciuti"] as Array).append(x)
	for k in (da["tipi_sconosciuti"] as Dictionary):
		var voce: Dictionary = (da["tipi_sconosciuti"] as Dictionary)[k]
		var mio: Dictionary = (dest["tipi_sconosciuti"] as Dictionary).get(k, {"n": 0, "esempio": "", "riga": 0})
		mio["n"] = int(mio["n"]) + int(voce["n"])
		if String(mio["esempio"]) == "":
			mio["esempio"] = voce["esempio"]
			mio["riga"] = voce["riga"]
		(dest["tipi_sconosciuti"] as Dictionary)[k] = mio
	for k in (da["suoni"] as Dictionary):
		var lista: Array = (dest["suoni"] as Dictionary).get(k, [])
		lista.append_array((da["suoni"] as Dictionary)[k])
		(dest["suoni"] as Dictionary)[k] = lista
	for k in (da["chiamate"] as Dictionary):
		var nomi: Array = (dest["chiamate"] as Dictionary).get(k, [])
		nomi.append_array((da["chiamate"] as Dictionary)[k])
		(dest["chiamate"] as Dictionary)[k] = nomi


## Elenca i nodi di un corpo (ricorsivo): tipi, espressioni, sconosciuti e chiamate di suono.
static func _conta(nodi: Array, acc: Dictionary, sub_nome: String) -> void:
	for nodo in nodi:
		if not (nodo is Dictionary):
			continue
		var d: Dictionary = nodo
		var tipo := String(d.get("tipo", ""))
		var conta: Dictionary = acc["nodi"]
		conta[tipo] = int(conta.get(tipo, 0)) + 1
		match tipo:
			"assegna":
				_conta_espressione(d.get("bersaglio"), acc)
				_conta_espressione(d.get("valore"), acc)
			"chiama":
				_conta_espressione(d.get("bersaglio"), acc)
				for ar in d.get("argomenti", []):
					_conta_espressione(ar, acc)
				var chiavi: Dictionary = acc["chiamate"]
				var chiamate: Array = chiavi.get(sub_nome, [])
				chiamate.append(String(d.get("nome", "")))
				chiavi[sub_nome] = chiamate
				if SUONI.has(String(d.get("nome", "")).to_upper()):
					var suoni: Dictionary = acc["suoni"]
					var lista: Array = suoni.get(sub_nome, [])
					var argomenti: Array = d.get("argomenti", [])
					var primo: Dictionary = argomenti[0] if argomenti.size() > 0 else {}
					var suono := String(primo.get("valore", primo.get("testo", "")))
					lista.append({
						"riga": int(d.get("riga", 0)), "chiamata": String(d.get("nome", "")), "suono": suono,
						"argomenti": argomenti.size(), "testo": _accorcia(String(d.get("testo", ""))),
					})
					suoni[sub_nome] = lista
			"dichiara":
				for v in d.get("voci", []):
					_conta_espressione((v as Dictionary).get("valore"), acc)
			"se":
				for ramo in d.get("ramificazioni", []):
					var rr: Dictionary = ramo
					_conta_espressione(rr.get("condizione"), acc)
					_conta(rr.get("corpo", []), acc, sub_nome)
			"scegli":
				_conta_espressione(d.get("espressione"), acc)
				for ramo in d.get("rami", []):
					var rr: Dictionary = ramo
					for v in rr.get("valori", []):
						_conta_espressione(v, acc)
					_conta(rr.get("corpo", []), acc, sub_nome)
			"per":
				_conta_espressione(d.get("variabile"), acc)
				_conta_espressione(d.get("da"), acc)
				_conta_espressione(d.get("a"), acc)
				_conta_espressione(d.get("passo"), acc)
				_conta(d.get("corpo", []), acc, sub_nome)
			"per_ogni":
				_conta_espressione(d.get("variabile"), acc)
				_conta_espressione(d.get("collezione"), acc)
				_conta(d.get("corpo", []), acc, sub_nome)
			"ripeti":
				_conta_espressione(d.get("condizione"), acc)
				_conta_espressione(d.get("condizione_fine"), acc)
				_conta(d.get("corpo", []), acc, sub_nome)
			"con":
				_conta_espressione(d.get("oggetto"), acc)
				_conta(d.get("corpo", []), acc, sub_nome)
			"sconosciuto":
				var testo := String(d.get("testo", ""))
				var chiave := String(d.get("chiave", ""))
				if chiave == "":
					chiave = chiave_sconosciuto(testo)
				(acc["sconosciuti"] as Array).append({"riga": int(d.get("riga", 0)), "testo": _accorcia(testo), "chiave": chiave})
				var tipi: Dictionary = acc["tipi_sconosciuti"]
				var voce: Dictionary = tipi.get(chiave, {"n": 0, "esempio": "", "riga": 0})
				voce["n"] = int(voce["n"]) + 1
				if String(voce["esempio"]) == "":
					voce["esempio"] = _accorcia(testo)
					voce["riga"] = int(d.get("riga", 0))
				tipi[chiave] = voce
		if d.has("residuo"):
			_conta(d["residuo"], acc, sub_nome)


static func _conta_espressione(e: Variant, acc: Dictionary) -> void:
	if not (e is Dictionary):
		return
	var d: Dictionary = e
	var tipo := String(d.get("tipo", ""))
	var conta: Dictionary = acc["nodi_espressione"]
	conta[tipo] = int(conta.get(tipo, 0)) + 1
	match tipo:
		"operazione":
			_conta_espressione(d.get("sinistro"), acc)
			_conta_espressione(d.get("destro"), acc)
		"unario":
			_conta_espressione(d.get("operando"), acc)
		"parentesi":
			_conta_espressione(d.get("interno"), acc)
		"chiamata":
			_conta_espressione(d.get("bersaglio"), acc)
			for ar in d.get("argomenti", []):
				_conta_espressione(ar, acc)
		"membro":
			_conta_espressione(d.get("oggetto"), acc)


static func _accorcia(testo: String) -> String:
	var s := testo.strip_edges()
	if s.length() > LUNGHEZZA_ESEMPIO:
		s = s.substr(0, LUNGHEZZA_ESEMPIO - 1) + "…"
	return s


# =====================================================================================================================
# LA LETTURA VERA E PROPRIA (classe interna: nessuno la usa da fuori, si entra da `leggi`)
# =====================================================================================================================
class _P:
	var tok: Array = []
	var n := 0
	var i := 0
	var righe := PackedStringArray()
	var pulite := PackedStringArray()
	## oggetto del `With` in corso: serve a risolvere i `.Proprietà` (`""` = nessun With)
	var con := ""

	func script(sorgente: String) -> Dictionary:
		tok = ScriptVpxToken.tokenizza(sorgente, false)
		n = tok.size()
		i = 0
		righe = PackedStringArray(sorgente.split("\n"))
		pulite = PackedStringArray()
		for r in righe:
			pulite.append((r as String).strip_edges())
		var codice: Array = []
		var sub: Array = []
		while true:
			_salta_separatori()
			if _fine():
				break
			if _inizio_sub():
				sub.append(_sub())
			else:
				var prima := i
				var nodo := _istruzione()
				if not nodo.is_empty():
					codice.append(nodo)
				if i == prima:
					codice.append(_sconosciuto("lettura bloccata", true))
					_avanza()
		return {"tipo": "script", "riga": 1, "testo": "codice globale", "codice": codice, "sub": sub,
			"righe": pulite.size(), "versione": VERSIONE}

	# ------------------------------------------------------------------ attrezzi di lettura
	func _avanza(quanti := 1) -> void:
		i += quanti
		if i >= n:
			i = n - 1

	func _tip() -> String:
		return String((tok[i] as Dictionary)["tipo"])

	func _mai() -> String:
		return String((tok[i] as Dictionary)["maiuscolo"])

	func _txt() -> String:
		return String((tok[i] as Dictionary)["testo"])

	func _riga() -> int:
		return int((tok[i] as Dictionary)["riga"])

	func _fine() -> bool:
		return (tok[i] as Dictionary)["tipo"] == "fine"

	func _salta_capi() -> void:
		while String((tok[i] as Dictionary)["tipo"]) == "a_capo":
			i += 1

	## Salta quello che separa due istruzioni senza essere un'istruzione: gli a capo e i `:`.
	func _salta_separatori() -> void:
		while true:
			var tp := String((tok[i] as Dictionary)["tipo"])
			if tp != "a_capo" and tp != "duepunti":
				return
			i += 1

	func _e(mai: String) -> bool:
		var t := tok[i] as Dictionary
		var tp := String(t["tipo"])
		return (tp == "parola" or tp == "operatore") and String(t["maiuscolo"]) == mai

	func _op(segno: String) -> bool:
		return _tip() == "operatore" and _txt() == segno

	func _e2(a: String, b: String) -> bool:
		return _e(a) and i + 1 < n and String((tok[i + 1] as Dictionary)["maiuscolo"]) == b

	func _fine_istruzione() -> bool:
		var t := _tip()
		return t == "a_capo" or t == "duepunti" or t == "fine"

	func _ultima_riga() -> int:
		var k := i - 1
		while k > 0 and String((tok[k] as Dictionary)["tipo"]) == "a_capo":
			k -= 1
		return int((tok[maxi(k, 0)] as Dictionary)["riga"])

	func _testo_righe(a: int, b: int) -> String:
		if b < a:
			b = a
		# caso normale (nove nodi su dieci stanno su una riga sola): si restituisce la riga già pronta, senza copiarla
		if a == b:
			if a >= 1 and a <= pulite.size():
				return String(pulite[a - 1])
			return ""
		var da := maxi(a, 1)
		var a2 := mini(b, pulite.size())
		if da > a2:
			return ""
		var pezzi: Array = []
		for k in range(da, a2 + 1):
			var s := String(pulite[k - 1])
			if s != "":
				pezzi.append(s)
		return " ".join(pezzi)

	## il testo originale da `riga0` fino all'ultimo token consumato
	func _testo_da(riga0: int) -> String:
		var u := _ultima_riga()
		if u == riga0:
			if riga0 >= 1 and riga0 <= pulite.size():
				return String(pulite[riga0 - 1])
			return ""
		return _testo_righe(riga0, u)

	func _e_terminatore(terminatori: Array) -> bool:
		for seq in terminatori:
			var combacia := true
			var k := 0
			for parola in seq:
				var kk := i + k
				if kk >= n or String((tok[kk] as Dictionary)["maiuscolo"]) != String(parola):
					combacia = false
					break
				k += 1
			if combacia:
				return true
		return false

	func _inizio_sub() -> bool:
		var k := i
		if String((tok[k] as Dictionary)["tipo"]) == "parola" and String((tok[k] as Dictionary)["maiuscolo"]) in ["PUBLIC", "PRIVATE", "STATIC"]:
			k += 1
		if k >= n:
			return false
		return String((tok[k] as Dictionary)["maiuscolo"]) in ["SUB", "FUNCTION"]

	# ------------------------------------------------------------------ Sub e Function
	func _sub() -> Dictionary:
		var riga0 := _riga()
		var visibilita := ""
		if _e("PUBLIC") or _e("PRIVATE") or _e("STATIC"):
			visibilita = _mai().to_lower()
			_avanza()
		var tipo := "function" if _e("FUNCTION") else "sub"
		_avanza()
		var nome := ""
		if _tip() == "nome":
			nome = _txt()
			_avanza()
		var parametri: Array = []
		if _tip() == "parentesi" and _txt() == "(":
			_avanza()
			while not _fine():
				if _tip() == "parentesi" and _txt() == ")":
					break
				var modo := ""
				if _e("BYVAL") or _e("BYREF") or _e("OPTIONAL"):
					modo = _mai().to_lower()
					_avanza()
				var pnome := ""
				if _tip() == "nome":
					pnome = _txt()
					_avanza()
				# firma con parentesi nel nome: `Sub Foo(arr())`
				while _tip() == "parentesi" and _txt() == "(" and i + 1 < n and (tok[i + 1] as Dictionary)["tipo"] == "parentesi":
					_avanza(2)
				if pnome != "":
					parametri.append({"nome": pnome, "modo": modo})
				if _tip() == "virgola":
					_avanza()
					continue
				if _tip() == "parentesi" and _txt() == ")":
					break
				# qualcosa di inatteso nella firma: si salta un token per non restare fermi
				if _fine_istruzione():
					break
				_avanza()
			if _tip() == "parentesi" and _txt() == ")":
				_avanza()
		# residui dell'intestazione (per esempio un tipo dopo il nome): si consumano fino a fine riga
		var guardia := 0
		while not _fine_istruzione() and guardia < 1000:
			_avanza()
			guardia += 1
		var testa := _testo_da(riga0)
		var corpo := _blocco([["END", "SUB"], ["END", "FUNCTION"]])
		var riga_fine := _ultima_riga()
		if _e_terminatore([["END", "SUB"], ["END", "FUNCTION"]]):
			riga_fine = _riga()
			_avanza(2)
		return {"tipo": tipo, "nome": nome, "parametri": parametri, "visibilita": visibilita, "riga": riga0,
			"riga_fine": riga_fine, "corpo": corpo, "testo": testa}

	# ------------------------------------------------------------------ blocchi e istruzioni
	func _blocco(terminatori: Array) -> Array:
		var out: Array = []
		var guardia := 0
		while true:
			guardia += 1
			if guardia > 1000000:
				break
			_salta_separatori()
			if _fine() or _e_terminatore(terminatori) or _e_terminatore(TERM_SUB):
				break
			var prima := i
			var nodo := _istruzione()
			if not nodo.is_empty():
				out.append(nodo)
			if i == prima:
				out.append(_sconosciuto("lettura bloccata", true))
				_avanza()
		return out

	## Istruzioni sulla stessa riga (dopo `:`), fermandosi a un a capo o a una delle parole indicate.
	func _istruzioni_riga(fermate: Array) -> Array:
		var out: Array = []
		var guardia := 0
		while true:
			guardia += 1
			if guardia > 100000:
				break
			while _tip() == "duepunti":
				_avanza()
			if _fine() or _tip() == "a_capo":
				break
			var fermo := false
			for f in fermate:
				if _e(String(f)):
					fermo = true
					break
			if fermo:
				break
			var prima := i
			var nodo := _istruzione()
			if not nodo.is_empty():
				out.append(nodo)
			if i == prima:
				_avanza()
		return out

	func _istruzione() -> Dictionary:
		var t0 := tok[i] as Dictionary
		var riga0 := int(t0["riga"])
		if String(t0["tipo"]) == "parola":
			match String(t0["maiuscolo"]):
				"IF":
					return _se()
				"SELECT":
					return _scegli()
				"FOR":
					return _per()
				"DO":
					return _ripeti_do()
				"WHILE":
					return _ripeti_while()
				"WITH":
					return _con()
				"DIM", "CONST", "REDIM", "PUBLIC", "PRIVATE", "STATIC", "SHARED":
					return _dichiara()
				"EXIT":
					return _esci()
				"CALL":
					return _semplice(true, true)
				"SET", "LET":
					return _semplice(true, false)
				"OPTION", "RANDOMIZE", "ON", "ERASE":
					return _impostazione()
				"END", "ELSE", "ELSEIF", "CASE", "NEXT", "LOOP", "WEND", "SUB", "FUNCTION":
					return _sconosciuto("chiude un blocco che qui non è aperto", false)
		return _semplice(false, false)

	func _se() -> Dictionary:
		var riga0 := _riga()
		_avanza()  # IF
		var condizione := _espressione()
		var ha_then := false
		if _e("THEN"):
			_avanza()
			ha_then = true
		var rami: Array = []
		if ha_then and not _fine_istruzione():
			# If su una riga sola: `If x Then a = 1 Else a = 2`
			var testa := _testo_da(riga0)
			var corpo := _istruzioni_riga(["ELSE", "END"])
			rami.append({"tipo": "se", "condizione": condizione, "corpo": corpo, "riga": riga0, "testo": testa})
			if _e("ELSE"):
				var riga_e := _riga()
				_avanza()
				var altr := _istruzioni_riga(["END"])
				rami.append({"tipo": "altrimenti", "condizione": null, "corpo": altr, "riga": riga_e, "testo": _testo_da(riga_e)})
			if _e_terminatore([["END", "IF"]]):
				_avanza(2)
			return {"tipo": "se", "una_riga": true, "ramificazioni": rami, "riga": riga0, "riga_fine": _ultima_riga(),
				"testo": testa, "condizione": condizione}
		var testa2 := _testo_da(riga0)
		var corpo2 := _blocco([["ELSEIF"], ["ELSE"], ["END", "IF"]])
		rami.append({"tipo": "se", "condizione": condizione, "corpo": corpo2, "riga": riga0, "testo": testa2})
		while _e("ELSEIF"):
			var riga_b := _riga()
			_avanza()
			var c2 := _espressione()
			if _e("THEN"):
				_avanza()
			var testa_b := _testo_da(riga_b)
			var corpo_b := _blocco([["ELSEIF"], ["ELSE"], ["END", "IF"]])
			rami.append({"tipo": "altrimenti_se", "condizione": c2, "corpo": corpo_b, "riga": riga_b, "testo": testa_b})
		if _e("ELSE"):
			var riga_c := _riga()
			_avanza()
			var corpo_c := _blocco([["END", "IF"]])
			rami.append({"tipo": "altrimenti", "condizione": null, "corpo": corpo_c, "riga": riga_c, "testo": _testo_da(riga_c)})
		var riga_fine := _ultima_riga()
		var chiuso := false
		if _e_terminatore([["END", "IF"]]):
			riga_fine = _riga()
			_avanza(2)
			chiuso = true
		return {"tipo": "se", "una_riga": false, "ramificazioni": rami, "riga": riga0, "riga_fine": riga_fine,
			"testo": testa2, "condizione": condizione, "ha_then": ha_then, "non_chiuso": not chiuso}

	func _scegli() -> Dictionary:
		var riga0 := _riga()
		_avanza()  # SELECT
		if _e("CASE"):
			_avanza()
		var espressione := _espressione()
		var testa := _testo_da(riga0)
		var rami: Array = []
		var residuo: Array = []
		var guardia := 0
		while true:
			guardia += 1
			if guardia > 100000:
				break
			_salta_separatori()
			if _fine() or _e_terminatore([["END", "SELECT"]]):
				break
			if _e("CASE"):
				var riga_c := _riga()
				_avanza()
				if _e("ELSE"):
					_avanza()
					var testa_e := _testo_da(riga_c)
					var corpo_e := _blocco([["CASE"], ["END", "SELECT"]])
					rami.append({"valori": [], "altrimenti": true, "corpo": corpo_e, "riga": riga_c, "testo": testa_e})
					continue
				var valori: Array = []
				var guardia2 := 0
				while true:
					guardia2 += 1
					if guardia2 > 10000:
						break
					if _e("IS"):
						var riga_v := _riga()
						_avanza()
						var segno := ""
						if _tip() == "operatore":
							segno = _txt()
							_avanza()
						var v := _espressione()
						valori.append({"tipo": "confronto", "operatore": segno, "valore": v, "riga": riga_v,
							"testo": _testo_da(riga_v)})
					else:
						var da := _espressione()
						if _e("TO"):
							_avanza()
							var a2 := _espressione()
							valori.append({"tipo": "intervallo", "da": da, "a": a2, "riga": int(da.get("riga", riga_c)),
								"testo": _testo_da(int(da.get("riga", riga_c)))})
						else:
							valori.append(da)
					if _tip() == "virgola":
						_avanza()
						continue
					break
				var testa_r := _testo_da(riga_c)
				var corpo: Array = []
				if _tip() == "duepunti":
					corpo = _istruzioni_riga([])
				else:
					corpo = _blocco([["CASE"], ["END", "SELECT"]])
				rami.append({"valori": valori, "altrimenti": false, "corpo": corpo, "riga": riga_c, "testo": testa_r})
				continue
			# dentro un Select c'è qualcosa che non è un Case: non si perde niente
			var prima := i
			var n2 := _istruzione()
			if not n2.is_empty():
				residuo.append(n2)
			if i == prima:
				_avanza()
		var riga_fine := _ultima_riga()
		var chiuso := false
		if _e_terminatore([["END", "SELECT"]]):
			riga_fine = _riga()
			_avanza(2)
			chiuso = true
		var nodo := {"tipo": "scegli", "espressione": espressione, "rami": rami, "riga": riga0, "riga_fine": riga_fine,
			"testo": testa, "non_chiuso": not chiuso}
		if not residuo.is_empty():
			nodo["residuo"] = residuo
		return nodo

	func _per() -> Dictionary:
		var riga0 := _riga()
		_avanza()  # FOR
		if _e("EACH"):
			_avanza()
			var variabile := _postfisso()
			if _e("IN"):
				_avanza()
			var coll := _espressione()
			var testa := _testo_da(riga0)
			var corpo := _blocco([["NEXT"]])
			var riga_fine := _ultima_riga()
			var chiuso := false
			if _e("NEXT"):
				riga_fine = _riga()
				_avanza()
				if _tip() == "nome":
					_avanza()
				chiuso = true
			return {"tipo": "per_ogni", "variabile": variabile, "collezione": coll, "corpo": corpo, "riga": riga0,
				"riga_fine": riga_fine, "testo": testa, "non_chiuso": not chiuso}
		var variabile2 := _postfisso()
		var da: Variant = null
		var a2: Variant = null
		var passo: Variant = null
		if _op("="):
			_avanza()
			da = _espressione()
			if _e("TO"):
				_avanza()
				a2 = _espressione()
			if _e("STEP"):
				_avanza()
				passo = _espressione()
		var testa2 := _testo_da(riga0)
		var corpo2 := _blocco([["NEXT"]])
		var riga_fine2 := _ultima_riga()
		var chiuso2 := false
		if _e("NEXT"):
			riga_fine2 = _riga()
			_avanza()
			if _tip() == "nome":
				_avanza()
			chiuso2 = true
		return {"tipo": "per", "variabile": variabile2, "da": da, "a": a2, "passo": passo, "corpo": corpo2,
			"riga": riga0, "riga_fine": riga_fine2, "testo": testa2, "non_chiuso": not chiuso2}

	func _ripeti_do() -> Dictionary:
		var riga0 := _riga()
		_avanza()  # DO
		var modo := "do_loop"
		var cond: Variant = null
		if _e("WHILE"):
			_avanza()
			modo = "do_while_inizio"
			cond = _espressione()
		elif _e("UNTIL"):
			_avanza()
			modo = "do_until_inizio"
			cond = _espressione()
		var testa := _testo_da(riga0)
		var corpo := _blocco([["LOOP"]])
		var riga_fine := _ultima_riga()
		var cond_fine: Variant = null
		var chiuso := false
		if _e("LOOP"):
			chiuso = true
			riga_fine = _riga()
			_avanza()
			if _e("WHILE"):
				_avanza()
				cond_fine = _espressione()
				if cond == null:
					modo = "do_while_fine"
			elif _e("UNTIL"):
				_avanza()
				cond_fine = _espressione()
				if cond == null:
					modo = "do_until_fine"
		var nodo := {"tipo": "ripeti", "modo": modo, "condizione": cond, "corpo": corpo, "riga": riga0,
			"riga_fine": riga_fine, "testo": testa, "non_chiuso": not chiuso}
		if cond_fine != null:
			nodo["condizione_fine"] = cond_fine
		return nodo

	func _ripeti_while() -> Dictionary:
		var riga0 := _riga()
		_avanza()  # WHILE
		var cond := _espressione()
		var testa := _testo_da(riga0)
		var corpo := _blocco([["WEND"]])
		var riga_fine := _ultima_riga()
		var chiuso := false
		if _e("WEND"):
			riga_fine = _riga()
			_avanza()
			chiuso = true
		return {"tipo": "ripeti", "modo": "while_wend", "condizione": cond, "corpo": corpo, "riga": riga0,
			"riga_fine": riga_fine, "testo": testa, "non_chiuso": not chiuso}

	func _con() -> Dictionary:
		var riga0 := _riga()
		_avanza()  # WITH
		var oggetto := _espressione()
		var testa := _testo_da(riga0)
		var nome := _nome_di(oggetto)
		var prima_con := con
		if nome != "":
			con = nome
		var corpo := _blocco([["END", "WITH"]])
		con = prima_con
		var riga_fine := _ultima_riga()
		var chiuso := false
		if _e_terminatore([["END", "WITH"]]):
			riga_fine = _riga()
			_avanza(2)
			chiuso = true
		return {"tipo": "con", "oggetto": oggetto, "oggetto_nome": nome, "corpo": corpo, "riga": riga0,
			"riga_fine": riga_fine, "testo": testa, "non_chiuso": not chiuso}

	func _dichiara() -> Dictionary:
		var riga0 := _riga()
		var parola := _txt()
		_avanza()
		var voci: Array = []
		var guardia := 0
		while not _fine_istruzione():
			guardia += 1
			if guardia > 10000:
				break
			if _tip() == "nome":
				var riga_v := _riga()
				var nome := _txt()
				_avanza()
				# `Dim a(10)` o `Dim a()`: le parentesi della dimensione non sono una chiamata
				while _tip() == "parentesi" and _txt() == "(":
					var prof := 0
					while not _fine():
						if _tip() == "parentesi":
							if _txt() == "(":
								prof += 1
							else:
								prof -= 1
						_avanza()
						if prof <= 0:
							break
				var valore: Variant = null
				if _op("="):
					_avanza()
					valore = _espressione()
				voci.append({"tipo": "voce", "nome": nome, "valore": valore, "riga": riga_v, "testo": _testo_da(riga_v)})
			else:
				# qualcosa che qui non si capisce (per esempio `Dim Shared x`): si annota, non si perde
				var t := tok[i] as Dictionary
				voci.append({"tipo": "voce", "nome": "", "valore": null, "riga": int(t["riga"]),
					"testo": String(t["testo"]), "inatteso": true})
				_avanza()
			if _tip() == "virgola":
				_avanza()
				continue
			break
		return {"tipo": "dichiara", "parola": parola, "voci": voci, "riga": riga0, "testo": _testo_da(riga0)}

	func _esci() -> Dictionary:
		var riga0 := _riga()
		_avanza()  # EXIT
		var cosa := ""
		if _tip() == "parola":
			cosa = _mai().to_lower()
			_avanza()
		return {"tipo": "esci", "cosa": cosa, "riga": riga0, "testo": _testo_da(riga0)}

	func _impostazione() -> Dictionary:
		var riga0 := _riga()
		var cosa := _mai().to_lower()
		var guardia := 0
		while not _fine_istruzione() and guardia < 1000:
			_avanza()
			guardia += 1
		return {"tipo": "impostazione", "cosa": cosa, "riga": riga0, "testo": _testo_da(riga0)}

	## Un'istruzione che non si capisce: si porta via tutta la riga (fino a un `:` o a un a capo) e diventa un nodo
	## `sconosciuto` con riga, testo e «chiave» (il tipo, per contarli nei rapporti).
	func _sconosciuto(motivo: String, gia_consumato := false) -> Dictionary:
		var riga0 := _riga()
		var primo := i
		if not gia_consumato:
			var prof := 0
			while not _fine():
				if _tip() == "parentesi":
					if _txt() == "(":
						prof += 1
					else:
						prof -= 1
				elif prof <= 0 and (_tip() == "a_capo" or _tip() == "duepunti"):
					break
				_avanza()
		if i == primo:
			# non si è mosso niente (per esempio un `:`): si porta via almeno un token, così la lettura va avanti
			_avanza()
		var testo := _testo_da(riga0)
		return {"tipo": "sconosciuto", "riga": riga0, "testo": testo, "motivo": motivo}

	# ------------------------------------------------------------------ assegnazione e chiamata
	func _semplice(set_esplicito: bool, con_call: bool) -> Dictionary:
		var riga0 := _riga()
		if set_esplicito or con_call:
			_avanza()
		var bersaglio := _postfisso()
		if String((bersaglio as Dictionary).get("tipo", "")) == "mancante":
			return _sconosciuto("nessun valore dove servirebbe", false)
		if not con_call and _op("="):
			_avanza()
			var valore := _espressione()
			return {"tipo": "assegna", "bersaglio": bersaglio, "valore": valore, "set": set_esplicito,
				"riga": riga0, "testo": _testo_da(riga0)}
		var argomenti: Array = []
		if (bersaglio as Dictionary).get("tipo", "") == "chiamata":
			# `PlaySound("x"), 1, 2`: le parentesi chiudono solo il PRIMO argomento, gli altri seguono dopo la virgola
			argomenti = bersaglio["argomenti"]
			bersaglio = bersaglio["bersaglio"]
			while _tip() == "virgola":
				_avanza()
				argomenti.append(_espressione())
		else:
			var guardia := 0
			while not _fine_istruzione():
				guardia += 1
				if guardia > 10000:
					break
				argomenti.append(_espressione())
				if _tip() == "virgola":
					_avanza()
					continue
				break
		return {"tipo": "chiama", "bersaglio": bersaglio, "nome": _nome_di(bersaglio), "argomenti": argomenti,
			"riga": riga0, "testo": _testo_da(riga0), "call": con_call}

	## L'ultima parte del nome (`PlaySound` in `x.PlaySound`, `Turn` in `Turntable1.Turn`).
	func _nome_di(nodo: Variant) -> String:
		if not (nodo is Dictionary):
			return ""
		var d: Dictionary = nodo
		match String(d.get("tipo", "")):
			"riferimento":
				var parti: Array = d.get("parti", [])
				return String(parti[parti.size() - 1]) if parti.size() > 0 else ""
			"membro":
				return String(d.get("nome", ""))
			"chiamata":
				return _nome_di(d.get("bersaglio"))
		return ""

	# ------------------------------------------------------------------ espressioni
	func _espressione(min_bp := 0) -> Dictionary:
		var sinistro := _postfisso()
		while true:
			var t := tok[i] as Dictionary
			if String(t["tipo"]) != "operatore":
				break
			var op := String(t["maiuscolo"])
			var bp := int(PRECEDENZA.get(op, -1))
			if bp < 0 or bp < min_bp:
				break
			_avanza()
			var destro := _espressione(bp if op == "^" else bp + 1)
			sinistro = {"tipo": "operazione", "operatore": op, "sinistro": sinistro, "destro": destro,
				"riga": int((sinistro as Dictionary).get("riga", _riga())),
				"testo": _testo_da(int((sinistro as Dictionary).get("riga", _riga())))}
		return sinistro

	func _primario() -> Dictionary:
		var t := tok[i] as Dictionary
		var riga0 := int(t["riga"])
		match String(t["tipo"]):
			"numero":
				_avanza()
				return {"tipo": "numero", "testo": String(t["testo"]), "valore": _numero(t), "riga": riga0}
			"stringa":
				_avanza()
				return {"tipo": "stringa", "testo": String(t["testo"]), "valore": String(t.get("valore", "")),
					"riga": riga0, "chiusa": bool(t.get("chiusa", true))}
			"parentesi":
				if String(t["testo"]) == "(":
					_avanza()
					var dentro: Variant = null
					if not (_tip() == "parentesi" and _txt() == ")"):
						dentro = _espressione()
					if _tip() == "parentesi" and _txt() == ")":
						_avanza()
					return {"tipo": "parentesi", "interno": dentro, "riga": riga0, "testo": _testo_da(riga0)}
			"nome":
				_avanza()
				return _riferimento(t)
			"parola", "operatore":
				var mai := String(t["maiuscolo"])
				if mai == "-" or mai == "+":
					_avanza()
					var op := _espressione(PRECEDENZA_UNARIO)
					return {"tipo": "unario", "operatore": mai, "operando": op, "riga": riga0, "testo": _testo_da(riga0)}
				if mai == "NOT":
					_avanza()
					var op2 := _espressione(PRECEDENZA_NOT)
					return {"tipo": "unario", "operatore": "NOT", "operando": op2, "riga": riga0, "testo": _testo_da(riga0)}
				if mai in ["TRUE", "FALSE", "NOTHING", "EMPTY", "NULL"]:
					_avanza()
					return {"tipo": "costante", "testo": String(t["testo"]), "riga": riga0}
				if mai == "NEW":
					_avanza()
					var classe := ""
					if _tip() == "nome":
						classe = _txt()
						_avanza()
					return {"tipo": "nuovo", "classe": classe, "riga": riga0, "testo": _testo_da(riga0)}
				if mai == "ME":
					_avanza()
					return {"tipo": "riferimento", "parti": ["Me"], "testo": String(t["testo"]), "riga": riga0}
				_avanza()
				return {"tipo": "sconosciuto", "testo": String(t["testo"]), "riga": riga0}
		# una virgola, un a capo, un `:`: qui non c'è nessun valore (non si consuma niente)
		return {"tipo": "mancante", "testo": "", "riga": riga0}

	func _riferimento(t: Dictionary) -> Dictionary:
		var testo := String(t["testo"])
		var parti: Array = testo.split(".")
		var con_punto := bool(t.get("con_punto", testo.begins_with(".")))
		var nodo := {"tipo": "riferimento", "parti": parti, "testo": testo, "riga": int(t["riga"])}
		if con_punto:
			nodo["con_oggetto"] = con
			if con != "":
				nodo["risolto"] = con + testo
				var p2: Array = []
				for pezzo in con.split("."):
					p2.append(pezzo)
				for pezzo in parti:
					if String(pezzo) != "":
						p2.append(pezzo)
				nodo["parti"] = p2
		return nodo

	## Un valore seguito da quello che può venire dopo: chiamata con parentesi (`f(1)`), membro (`a(1).Stato`).
	func _postfisso() -> Dictionary:
		var nodo := _primario()
		while true:
			var tp := tok[i] as Dictionary
			if String(tp["tipo"]) == "parentesi" and String(tp["testo"]) == "(":
				_avanza()
				var argomenti: Array = []
				if not (_tip() == "parentesi" and _txt() == ")"):
					var guardia := 0
					while true:
						guardia += 1
						if guardia > 10000 or _fine():
							break
						argomenti.append(_espressione())
						if _tip() == "virgola":
							_avanza()
							continue
						break
				if _tip() == "parentesi" and _txt() == ")":
					_avanza()
				nodo = {"tipo": "chiamata", "bersaglio": nodo, "argomenti": argomenti,
					"riga": int((nodo as Dictionary).get("riga", _riga())),
					"testo": _testo_da(int((nodo as Dictionary).get("riga", _riga())))}
				continue
			if String(tp["tipo"]) == "nome" and String(tp["testo"]).begins_with("."):
				var t := tp
				_avanza()
				nodo = {"tipo": "membro", "oggetto": nodo, "nome": String(t["testo"]).substr(1),
					"riga": int((nodo as Dictionary).get("riga", _riga())),
					"testo": _testo_da(int((nodo as Dictionary).get("riga", _riga())))}
				continue
			break
		return nodo

	func _numero(t: Dictionary) -> float:
		var testo := String(t["testo"])
		var base := int(t.get("base", 0))
		if base == 16:
			return float(("0x" + testo.substr(2).trim_suffix("&")).hex_to_int())
		if base == 8:
			var s := testo.substr(2).trim_suffix("&")
			var v := 0
			for k in s.length():
				v = v * 8 + ("01234567".find(s[k]))
			return float(v)
		return testo.to_float()
