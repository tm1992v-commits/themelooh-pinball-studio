# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## LETTORE UNICO DELLO SCRIPT DI UN TAVOLO VPX — PRIMA PARTE: I TOKEN (R13E, 11/12/2026).
## Lo script di un tavolo importato da VPX è VBScript. Qui si LEGGE il testo e lo si divide in token (un pezzo di testo
## alla volta) dicendo per ognuno CHE COSA è (numero, stringa, nome, parola chiave, operatore, parentesi, virgola,
## separatore `:`, a capo), la sua RIGA e la sua COLONNA originali. Niente si esegue e niente si copia: si legge soltanto.
## Questo file AFFIANCA i lettori che ci sono già (regole/luci/suoni/timer/meccaniche): non li sostituisce e non li tocca.
## Le regole che segue sono quelle di VBScript, non inventate (le stesse che applica il compilatore degli script dei tavoli):
## - MAIUSCOLE/MINUSCOLE non contano per le parole chiave (`if`, `If`, `IF` sono la stessa cosa): il token porta il testo
##   ORIGINALE in `testo` (che non si tocca) e la forma per confrontarla in `maiuscolo`;
## - stringhe: `"…"` e, dentro, due virgolette `""` valgono una virgoletta sola (per esempio `"un ""ciao"""`);
##   un apostrofo DENTRO una stringa è testo, NON un commento;
## - commenti: `'…` fino a fine riga, e `Rem …` quando `Rem` comincia un'istruzione (con una parola dopo: `Remark` è un nome);
## - continuazione di riga: uno `_` a fine riga PRECEDUTO da spazio (o tabulazione) attacca la riga dopo a questa: l'a capo
##   non si emette, quindi una lista lunga scritta su più righe resta un'istruzione sola. Lo `_` dentro un nome (`a_b`) è
##   parte del nome e non è una continuazione;
## - `:` separa due istruzioni sulla stessa riga (in `Case 0: PlaySong "x"` la seconda è una istruzione);
## - numeri: interi (`123`), decimali (`1.5`, `.5`), con esponente (`1.5e3`) e esadecimali (`&H1F`, `&H1F&`) o ottali (`&O17`);
## - nomi: lettere, cifre e `_`; un nome può portare il PUNTO e le sue parti (`Luce1.State` è un token solo, `.State`
##   pure: dentro un `With` il punto davanti vuol dire «la proprietà dell'oggetto del With»);
## - operatori: `= <> < > <= >= + - * / \ ^ &` e le parole `Mod And Or Not Xor Eqv Imp Is` (che VBScript tratta come
##   operatori, quindi hanno il tipo `operatore`).
## Chi usa questi token è `ScriptVpxAlbero` (script_vpx_albero.gd): lì i token diventano l'albero del programma.
## Uso: ScriptVpxToken.tokenizza(testo) -> Array di Dictionary {"tipo", "testo", "maiuscolo", "riga", "colonna"}.
## Le colonne contano i caratteri (il primo carattere di una riga è la colonna 1); i caratteri a capo sono token a sé
## (`a_capo`) così chi legge sa dove finisce un'istruzione, e alla fine c'è sempre un token `fine`.
## Tempo: è un solo passaggio sul testo, senza espressioni regolari (misurato: il pilota, 5379 righe, in pochi
## millisecondi). Si usa SOLO all'importazione e nell'editor: mai durante la partita.
class_name ScriptVpxToken

## Tipi di token. Sono stringhe (e non numeri) perché nei rapporti e nelle prove si leggono subito.
const T_NUMERO := "numero"
const T_STRINGA := "stringa"
const T_NOME := "nome"
const T_PAROLA := "parola"
const T_OPERATORE := "operatore"
const T_PARENTESI := "parentesi"
const T_VIRGOLA := "virgola"
const T_DUEPUNTI := "duepunti"
const T_A_CAPO := "a_capo"
const T_COMMENTO := "commento"
const T_SCONOSCIUTO := "sconosciuto"
const T_FINE := "fine"

## Parole di VBScript che non sono operatori (`If`, `Then`, `Sub`, tipi di variabile, …).
const PAROLE := {
	"IF": true, "THEN": true, "ELSE": true, "ELSEIF": true, "END": true, "SUB": true, "FUNCTION": true,
	"DIM": true, "CONST": true, "SET": true, "LET": true, "CALL": true, "SELECT": true, "CASE": true,
	"FOR": true, "TO": true, "STEP": true, "NEXT": true, "EACH": true, "IN": true, "DO": true, "WHILE": true,
	"LOOP": true, "UNTIL": true, "WEND": true, "WITH": true, "EXIT": true, "BYVAL": true, "BYREF": true,
	"OPTIONAL": true, "NEW": true, "TRUE": true, "FALSE": true, "NOTHING": true, "EMPTY": true, "NULL": true,
	"ME": true, "REM": true, "ON": true, "OPTION": true, "RANDOMIZE": true, "ERASE": true, "REDIM": true,
	"PRESERVE": true, "PUBLIC": true, "PRIVATE": true, "STATIC": true, "SHARED": true, "GOTO": true,
	"GOSUB": true, "RESUME": true, "ERROR": true, "STOP": true, "DECLARE": true, "EVENT": true,
	"INTEGER": true, "LONG": true, "SINGLE": true, "DOUBLE": true, "STRING": true, "BOOLEAN": true, "BYTE": true,
	"CURRENCY": true, "DATE": true, "OBJECT": true, "VARIANT": true, "DECIMAL": true,
}
## Parole che VBScript tratta come operatori (la precedenza è in `ScriptVpxAlbero`).
const OPERATORI := {
	"AND": true, "OR": true, "NOT": true, "XOR": true, "MOD": true, "EQV": true, "IMP": true, "IS": true,
}

# Codici dei caratteri che servono al lettore (numeri: il confronto è diretto e non crea stringhe).
const C_TAB := 9
const C_A_CAPO := 10
const C_RITORNO := 13
const C_SPAZIO := 32
const C_VIRGOLETTA := 34
const C_AMPERSAND := 38
const C_APOSTROFO := 39
const C_PARENTESI_A := 40
const C_PARENTESI_C := 41
const C_ASTERISCO := 42
const C_PIU := 43
const C_VIRGOLA := 44
const C_TRATTINO := 45
const C_PUNTO := 46
const C_BARRA := 47
const C_ZERO := 48
const C_NOVE := 57
const C_DUEPUNTI := 58
const C_MINORE := 60
const C_UGUALE := 61
const C_MAGGIORE := 62
const C_CHIOCCIOLA := 64
const C_MAIUSC_A := 65
const C_MAIUSC_Z := 90
const C_BARRA_ROVESCIATA := 92
const C_UNDERSCORE := 95
const C_MINUSC_A := 97
const C_MINUSCOLA_Z := 122
const C_CIRCONFLESSO := 94


static func _lettera(c: int) -> bool:
	return (c >= C_MAIUSC_A and c <= C_MAIUSC_Z) or (c >= C_MINUSC_A and c <= C_MINUSCOLA_Z) or c == C_UNDERSCORE


static func _cifra(c: int) -> bool:
	return c >= C_ZERO and c <= C_NOVE


static func _alfanumerico(c: int) -> bool:
	return _lettera(c) or _cifra(c)


static func _vuoto(c: int) -> bool:
	return c == C_SPAZIO or c == C_TAB or c == C_RITORNO


## Un token. `maiuscolo` esiste solo per le parole (nomi, parole chiave, operatori): per stringhe, numeri e commenti
## è il testo stesso, così non si trasforma in maiuscolo il contenuto di una stringa o un commento lungo.
static func _tok(tipo: String, testo: String, riga: int, colonna: int) -> Dictionary:
	var m := testo
	if tipo == T_NOME or tipo == T_PAROLA or tipo == T_OPERATORE or tipo == T_SCONOSCIUTO:
		m = testo.to_upper()
	return {"tipo": tipo, "testo": testo, "maiuscolo": m, "riga": riga, "colonna": colonna}


## Divide il testo dello script in token. Restituisce un Array di Dictionary; l'ultimo token è di tipo `fine`.
## Non fallisce mai: un carattere che non si conosce diventa un token `sconosciuto` e la lettura va avanti.
## È un solo passaggio sul testo e i confronti sui caratteri sono scritti qui dentro (non in funzione) perché questo è il
## punto più caldo della lettura: così il pilota intero si legge in poche decine di millisecondi.
static func tokenizza(sorgente: String, con_commenti := true) -> Array:
	var out: Array = []
	var n := sorgente.length()
	var i := 0
	var riga := 1
	var col := 1
	# vero quando il prossimo token può cominciare un'istruzione: serve al commento `Rem` (VBScript lo vuole a inizio
	# istruzione: dentro `Remark` o `x.Rem` non è un commento).
	var inizio_istruzione := true
	while i < n:
		var c := sorgente.unicode_at(i)
		if c == C_SPAZIO or c == C_TAB or c == C_RITORNO:
			# continuazione di riga: spazi/tabulazioni, poi `_`, poi fine riga (spazi finali ammessi)
			var j := i
			while j < n:
				var cj := sorgente.unicode_at(j)
				if cj == C_SPAZIO or cj == C_TAB or cj == C_RITORNO:
					j += 1
					continue
				break
			if j < n and sorgente.unicode_at(j) == C_UNDERSCORE:
				var k := j + 1
				while k < n:
					var ck := sorgente.unicode_at(k)
					if ck == C_SPAZIO or ck == C_TAB or ck == C_RITORNO:
						k += 1
						continue
					break
				if k >= n or sorgente.unicode_at(k) == C_A_CAPO:
					# riga continuata: si salta l'underscore e l'a capo, l'istruzione continua
					if k >= n:
						i = n
					else:
						i = k + 1
						riga += 1
					col = 1
					continue
			col += j - i
			i = j
			continue
		if c == C_A_CAPO:
			out.append(_tok(T_A_CAPO, "\n", riga, col))
			inizio_istruzione = true
			i += 1
			riga += 1
			col = 1
			continue
		if c == C_APOSTROFO:
			var a_comm := i
			while i < n and sorgente.unicode_at(i) != C_A_CAPO:
				i += 1
			if con_commenti:
				out.append(_tok(T_COMMENTO, sorgente.substr(a_comm, i - a_comm), riga, col))
			col += i - a_comm
			continue
		if c == C_VIRGOLETTA:
			var a_s := i
			i += 1
			var chiusa := false
			while i < n:
				var d := sorgente.unicode_at(i)
				if d == C_A_CAPO:
					break
				if d == C_VIRGOLETTA:
					if i + 1 < n and sorgente.unicode_at(i + 1) == C_VIRGOLETTA:
						i += 2
						continue
					i += 1
					chiusa = true
					break
				i += 1
			var t_s := _tok(T_STRINGA, sorgente.substr(a_s, i - a_s), riga, col)
			t_s["chiusa"] = chiusa
			if chiusa:
				t_s["valore"] = sorgente.substr(a_s + 1, i - a_s - 2).replace("\"\"", "\"")
			else:
				t_s["valore"] = sorgente.substr(a_s + 1, i - a_s - 1)
			out.append(t_s)
			col += i - a_s
			inizio_istruzione = false
			continue
		if c == C_AMPERSAND and i + 2 < n:
			# `&H1F` è un numero, `&HighScoreName` invece è l'operatore `&` seguito da un nome (dopo `&H` ci vogliono
			# cifre esadecimali, dopo `&O` cifre ottali)
			var base := 0
			var c1 := sorgente.unicode_at(i + 1)
			if c1 == 72 or c1 == 104:
				base = 2
			elif c1 == 79 or c1 == 111:
				base = 1
			if base > 0:
				var c2 := sorgente.unicode_at(i + 2)
				var cifra_giusta := (c2 >= 48 and c2 <= (56 if base == 1 else 57)) or \
					(base == 2 and ((c2 >= 65 and c2 <= 70) or (c2 >= 97 and c2 <= 102)))
				if cifra_giusta:
					var a_h := i
					i += 2
					while i < n and _alfanumerico(sorgente.unicode_at(i)):
						i += 1
					if i < n and sorgente.unicode_at(i) == C_AMPERSAND:
						i += 1
					var t_h := _tok(T_NUMERO, sorgente.substr(a_h, i - a_h), riga, col)
					t_h["base"] = 16 if base == 2 else 8
					t_h["decimale"] = false
					out.append(t_h)
					col += i - a_h
					inizio_istruzione = false
					continue
		if (c >= 48 and c <= 57) or (c == C_PUNTO and i + 1 < n and sorgente.unicode_at(i + 1) >= 48 and sorgente.unicode_at(i + 1) <= 57):
			var a_n := i
			while i < n and sorgente.unicode_at(i) >= 48 and sorgente.unicode_at(i) <= 57:
				i += 1
			var decimale := false
			if i + 1 < n and sorgente.unicode_at(i) == C_PUNTO and sorgente.unicode_at(i + 1) >= 48 and sorgente.unicode_at(i + 1) <= 57:
				decimale = true
				i += 1
				while i < n and sorgente.unicode_at(i) >= 48 and sorgente.unicode_at(i) <= 57:
					i += 1
			# esponente: 1.5e3, 2E-4
			if i < n and (sorgente.unicode_at(i) == 69 or sorgente.unicode_at(i) == 101):
				var k := i + 1
				if k < n and (sorgente.unicode_at(k) == C_PIU or sorgente.unicode_at(k) == C_TRATTINO):
					k += 1
				if k < n and sorgente.unicode_at(k) >= 48 and sorgente.unicode_at(k) <= 57:
					decimale = true
					i = k
					while i < n and sorgente.unicode_at(i) >= 48 and sorgente.unicode_at(i) <= 57:
						i += 1
			var t_n := _tok(T_NUMERO, sorgente.substr(a_n, i - a_n), riga, col)
			t_n["decimale"] = decimale
			out.append(t_n)
			col += i - a_n
			inizio_istruzione = false
			continue
		if ((c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95) or \
				(c == C_PUNTO and i + 1 < n and _lettera(sorgente.unicode_at(i + 1))):
			var a_i := i
			var con_punto_iniziale := c == C_PUNTO
			if con_punto_iniziale:
				i += 1
			while i < n:
				var ci := sorgente.unicode_at(i)
				if (ci >= 48 and ci <= 57) or (ci >= 65 and ci <= 90) or (ci >= 97 and ci <= 122) or ci == 95:
					i += 1
					continue
				break
			# parti dopo il punto: `Luce1.State` (il punto di `1.5` non arriva qui: è dentro il numero)
			while i + 1 < n and sorgente.unicode_at(i) == C_PUNTO and _lettera(sorgente.unicode_at(i + 1)):
				i += 1
				while i < n:
					var ci2 := sorgente.unicode_at(i)
					if (ci2 >= 48 and ci2 <= 57) or (ci2 >= 65 and ci2 <= 90) or (ci2 >= 97 and ci2 <= 122) or ci2 == 95:
						i += 1
						continue
					break
			var testo := sorgente.substr(a_i, i - a_i)
			var up := testo.to_upper()
			if up == "REM" and inizio_istruzione and not con_punto_iniziale:
				# commento vero e proprio (`Rem` a inizio istruzione): arriva fino a fine riga
				while i < n and sorgente.unicode_at(i) != C_A_CAPO:
					i += 1
				if con_commenti:
					out.append(_tok(T_COMMENTO, sorgente.substr(a_i, i - a_i), riga, col))
				col += i - a_i
				continue
			var tipo := T_NOME
			if OPERATORI.has(up):
				tipo = T_OPERATORE
			elif PAROLE.has(up):
				tipo = T_PAROLA
			var t_i := {"tipo": tipo, "testo": testo, "maiuscolo": up, "riga": riga, "colonna": col}
			if con_punto_iniziale:
				t_i["con_punto"] = true
			out.append(t_i)
			col += i - a_i
			inizio_istruzione = false
			continue
		# operatori e segni
		var testo2 := sorgente.substr(i, 1)
		var tipo2 := T_OPERATORE
		match c:
			C_PARENTESI_A, C_PARENTESI_C, C_VIRGOLA, C_DUEPUNTI:
				tipo2 = T_PARENTESI if c == C_PARENTESI_A or c == C_PARENTESI_C else (T_VIRGOLA if c == C_VIRGOLA else T_DUEPUNTI)
			C_MINORE, C_MAGGIORE:
				if i + 1 < n and sorgente.unicode_at(i + 1) == C_UGUALE:
					testo2 = sorgente.substr(i, 2)
				elif c == C_MINORE and i + 1 < n and sorgente.unicode_at(i + 1) == C_MAGGIORE:
					testo2 = "<>"
			C_UGUALE, C_PIU, C_TRATTINO, C_ASTERISCO, C_BARRA, C_BARRA_ROVESCIATA, C_AMPERSAND, C_CIRCONFLESSO:
				pass
			_:
				tipo2 = T_SCONOSCIUTO
		out.append(_tok(tipo2, testo2, riga, col))
		i += testo2.length()
		col += testo2.length()
		inizio_istruzione = tipo2 == T_DUEPUNTI
	out.append(_tok(T_FINE, "", riga, col))
	return out


## 1 = ottale, 2 = esadecimale, 0 = nessuna base: serve a riconoscere `&H…` e `&O…` (che non sono l'operatore `&`).
static func _base_numerica(c: int) -> int:
	if c == 72 or c == 104:  # H h
		return 2
	if c == 79 or c == 111:  # O o
		return 1
	return 0


## I token rimessi in fila, separati da uno spazio (tranne gli a capo, che diventano « | »): serve alle prove e ai
## rapporti per far vedere com'è stato letto un pezzo di script senza doverlo copiare.
static func testo_di(token: Array) -> String:
	var pezzi: Array = []
	for t in token:
		var d: Dictionary = t
		match d["tipo"]:
			T_A_CAPO:
				pezzi.append("|")
			T_FINE:
				pass
			_:
				pezzi.append(d["testo"])
	return " ".join(pezzi)


## I soli token che contano per capire il programma (via i commenti): è quello che legge `ScriptVpxAlbero`.
static func senza_commenti(token: Array) -> Array:
	var out: Array = []
	for t in token:
		if (t as Dictionary)["tipo"] != T_COMMENTO:
			out.append(t)
	return out
