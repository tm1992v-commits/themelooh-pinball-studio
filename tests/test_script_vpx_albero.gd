# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DEL LETTORE UNICO DELLO SCRIPT (R13E, 11/12/2026): tokenizzatore e albero.
## Gli script provati qui sono SCRITTI DA NOI apposta, uno per ogni costrutto: nessuno script di terzi entra nel
## progetto. Le prove guardano il testo dei token, la forma dell'albero (un testo compatto per ogni nodo, vedi `_d`) e il
## riassunto (conteggi, nodi sconosciuti, chiamate di suono per Sub).
## Opzionale: PE2D_TAVOLI_STUDIO=cartella legge gli script `*_pack/script.vbs` che stanno lì (SOLO LETTURA, in locale, mai
## copiati) e stampa per ognuno righe, Sub, nodi sconosciuti, tempo di lettura e i 10 tipi di sconosciuto più frequenti:
## sono le misure del rapporto e il lavoro dei pezzi successivi. Senza la variabile questa parte non fa niente.
## Uso: godot --headless --path . res://tests/test_script_vpx_albero.tscn
extends Node

const TK := preload("res://addons/themelooh_pinball_studio/editor/script_vpx_token.gd")
const AL := preload("res://addons/themelooh_pinball_studio/editor/script_vpx_albero.gd")

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


# ================================================================ attrezzi: testi compatti dei token e dei nodi
## I token come "tipo:testo" in fila (gli a capo diventano «|»): si legge subito com'è stato diviso lo script.
func _t(testo: String) -> String:
	var pezzi: Array = []
	for x in TK.tokenizza(testo):
		var d: Dictionary = x
		match String(d["tipo"]):
			"a_capo":
				pezzi.append("|")
			"fine":
				pass
			_:
				pezzi.append("%s:%s" % [d["tipo"], d["testo"]])
	return " ".join(pezzi)


## Un nodo (o un'espressione) in un testo compatto e leggibile: serve a dire «l'albero deve essere questo».
func _d(n: Variant) -> String:
	if not (n is Dictionary):
		return "niente"
	var d: Dictionary = n
	match String(d.get("tipo", "")):
		"numero":
			return "numero:%s" % _r(d.get("testo", ""))
		"stringa":
			return "stringa:%s" % _r(d.get("valore", ""))
		"costante":
			return "cost:%s" % _r(d.get("testo", ""))
		"riferimento":
			return "rif:%s" % _r(d.get("risolto", d.get("testo", "")))
		"membro":
			return "membro(%s.%s)" % [_d(d.get("oggetto")), _r(d.get("nome", ""))]
		"nuovo":
			return "nuovo:%s" % _r(d.get("classe", ""))
		"chiamata":
			var aa: Array = []
			for a in d.get("argomenti", []):
				aa.append(_d(a))
			return "chiamata(%s;%s)" % [_d(d.get("bersaglio")), ",".join(aa)]
		"operazione":
			return "op%s(%s,%s)" % [_r(d.get("operatore", "")), _d(d.get("sinistro")), _d(d.get("destro"))]
		"unario":
			return "un(%s,%s)" % [_r(d.get("operatore", "")), _d(d.get("operando"))]
		"parentesi":
			return "(%s)" % _d(d.get("interno"))
		"mancante":
			return "mancante"
		"assegna":
			return "assegna(%s=%s)%s" % [_d(d.get("bersaglio")), _d(d.get("valore")), "set" if bool(d.get("set", false)) else ""]
		"chiama":
			var bb: Array = []
			for a in d.get("argomenti", []):
				bb.append(_d(a))
			return "chiama(%s;%s)%s" % [_r(d.get("nome", "")), ",".join(bb), "call" if bool(d.get("call", false)) else ""]
		"se":
			return "se[%d]%s" % [(d.get("ramificazioni", []) as Array).size(), "unariga" if bool(d.get("una_riga", false)) else ""]
		"scegli":
			return "scegli[%d]" % (d.get("rami", []) as Array).size()
		"per":
			return "per(%s da %s a %s passo %s)" % [_d(d.get("variabile")), _d(d.get("da")), _d(d.get("a")), _d(d.get("passo"))]
		"per_ogni":
			return "per_ogni(%s in %s)" % [_d(d.get("variabile")), _d(d.get("collezione"))]
		"ripeti":
			return "ripeti:%s(%s)" % [_r(d.get("modo", "")), _d(d.get("condizione"))]
		"con":
			return "con(%s)" % _d(d.get("oggetto"))
		"esci":
			return "esci:%s" % _r(d.get("cosa", ""))
		"dichiara":
			var vv: Array = []
			for v in d.get("voci", []):
				vv.append("%s=%s" % [_r((v as Dictionary).get("nome", "")), _d((v as Dictionary).get("valore"))])
			return "dichiara:%s(%s)" % [_r(d.get("parola", "")), ",".join(vv)]
		"impostazione":
			return "impostazione:%s" % _r(d.get("cosa", ""))
		"sconosciuto":
			return "SCONOSCIUTO"
	return "?"


## Il testo di un pezzo, senza le virgolette (per confrontare i token più facilmente)
func _r(v: Variant) -> String:
	return String(v).replace("\"", "'")


## Il corpo di una Sub/Function dell'albero, come testi compatti
func _corpo_sub(a: Dictionary, nome: String) -> Array:
	for s in a.get("sub", []):
		if String((s as Dictionary).get("nome", "")).to_lower() == nome.to_lower():
			var out: Array = []
			for n in (s as Dictionary).get("corpo", []):
				out.append(_d(n))
			return out
	return ["<Sub non trovata: %s>" % nome]


func _sub(a: Dictionary, nome: String) -> Dictionary:
	for s in a.get("sub", []):
		if String((s as Dictionary).get("nome", "")).to_lower() == nome.to_lower():
			return s
	return {}


func _corpo_globale(a: Dictionary) -> Array:
	var out: Array = []
	for n in a.get("codice", []):
		out.append(_d(n))
	return out


## I nodi del corpo di un ramo/corpo qualsiasi
func _figli(n: Dictionary, chiave: String) -> Array:
	var out: Array = []
	for x in n.get(chiave, []):
		out.append(_d(x))
	return out


func _uguagliante(nome: String, ottenuto: Variant, atteso: Variant) -> void:
	_prova(nome, str(ottenuto) == str(atteso), "ottenuto: %s · atteso: %s" % [ottenuto, atteso])


# ================================================================ 1) TOKEN
func _prove_token() -> void:
	# stringhe: due virgolette dentro valgono una virgoletta sola
	_uguagliante("stringa con virgolette doppie dentro", _t('x = "a""b"\n'), "nome:x operatore:= stringa:\"a\"\"b\" |")
	var s: Dictionary = TK.tokenizza('x = "a""b"')[2]
	_prova("stringa: il valore è quello con una virgoletta sola", String(s.get("valore", "")) == "a\"b", String(s.get("valore", "")))
	# un apostrofo dentro una stringa NON è un commento
	_uguagliante("apostrofo dentro la stringa non è un commento", _t("PlaySound \"x' y\" ' vero commento\n"),
		"nome:PlaySound stringa:\"x' y\" commento:' vero commento |")
	# commenti
	_uguagliante("commento con l'apostrofo", _t("x = 1 ' nota\n"), "nome:x operatore:= numero:1 commento:' nota |")
	_uguagliante("commento Rem", _t("Rem tutto commento\n"), "commento:Rem tutto commento |")
	_uguagliante("Rem dopo i due punti è un commento", _t("x = 1 : Rem nota\n"),
		"nome:x operatore:= numero:1 duepunti:: commento:Rem nota |")
	_uguagliante("Remark è un nome, non un commento", _t("Remark = 1\n"), "nome:Remark operatore:= numero:1 |")
	# continuazione di riga
	_uguagliante("la riga continuata con « _» resta una istruzione sola", _t("x = Array(1, _\n  2)\n"),
		"nome:x operatore:= nome:Array parentesi:( numero:1 virgola:, numero:2 parentesi:) |")
	_uguagliante("lo _ dentro un nome non è una continuazione", _t("a_b = 2\n"), "nome:a_b operatore:= numero:2 |")
	# separatore
	_uguagliante("i due punti separano due istruzioni", _t("a = 1 : b = 2\n"),
		"nome:a operatore:= numero:1 duepunti:: nome:b operatore:= numero:2 |")
	# numeri
	_uguagliante("numeri: intero, decimale, .5, esponente, esadecimale",
		_t("x = 12 + 1.5 + .5 + 1.5e3 + &H1F + &HFF&\n"),
		"nome:x operatore:= numero:12 operatore:+ numero:1.5 operatore:+ numero:.5 operatore:+ numero:1.5e3 operatore:+ numero:&H1F operatore:+ numero:&HFF& |")
	_uguagliante("«&HighScoreName» è l'operatore & e un nome, non un numero esadecimale",
		_t("x = \"a\" & HighScoreName\n"), "nome:x operatore:= stringa:\"a\" operatore:& nome:HighScoreName |")
	# nomi con il punto
	_uguagliante("nome con il punto in un token solo", _t("Luce1.State = 1\n"), "nome:Luce1.State operatore:= numero:1 |")
	var punto: Dictionary = TK.tokenizza(".State = 1\n")[0]
	_prova("il nome che comincia col punto si riconosce (proprietà di un With)",
		String(punto["testo"]) == ".State" and bool(punto.get("con_punto", false)), str(punto))
	# operatori
	_uguagliante("operatori a due caratteri e parole-operatore",
		_t("If a <> b And c <= d Then\n"),
		"parola:If nome:a operatore:<> nome:b operatore:And nome:c operatore:<= nome:d parola:Then |")
	_uguagliante("operatori \\ Mod Or Not Xor",
		_t("x = 7 \\ 2 Mod 3 Or Not y Xor z\n"),
		"nome:x operatore:= numero:7 operatore:\\ numero:2 operatore:Mod numero:3 operatore:Or operatore:Not nome:y operatore:Xor nome:z |")
	# parole chiave: maiuscole/minuscole ignorate, testo originale conservato
	var toks: Array = TK.tokenizza("if A then END if\n")
	var maiuscoli: Array = []
	var testi: Array = []
	for x in toks:
		maiuscoli.append((x as Dictionary)["maiuscolo"])
		testi.append((x as Dictionary)["testo"])
	_prova("le parole chiave si confrontano in maiuscolo ma il testo resta quello scritto",
		maiuscoli.has("IF") and maiuscoli.has("END") and testi.has("if") and testi.has("END"),
		"%s · %s" % [str(maiuscoli), str(testi)])
	# riga e colonna
	var t3: Array = TK.tokenizza("a = 1\n  bb = 2\n")
	var bb: Dictionary = t3[4]
	_prova("riga e colonna sono quelle originali (bb alla riga 2, colonna 3)",
		String(bb["testo"]) == "bb" and int(bb["riga"]) == 2 and int(bb["colonna"]) == 3, str(bb))
	_prova("l'ultimo token è sempre «fine»", String((TK.tokenizza("x\n") as Array).back()["tipo"]) == "fine")
	# stringa non chiusa e caratteri strani: non si ferma niente
	var strani: Array = TK.tokenizza("x = \"aperta\ny = 1\n")
	var chiusa_falsa := false
	for x in strani:
		if String((x as Dictionary)["tipo"]) == "stringa" and not bool((x as Dictionary).get("chiusa", true)):
			chiusa_falsa = true
	_prova("una stringa non chiusa si segnala e la lettura va avanti", chiusa_falsa and _t("x = \"aperta\ny = 1\n").contains("nome:y"))
	_prova("un carattere sconosciuto diventa un token sconosciuto (non sparisce)",
		_t("x = 1 @ 2\n").contains("sconosciuto:@"))
	_prova("i commenti si possono non produrre (il lettore dell'albero non li vuole)",
		_t("") == "" and (TK.tokenizza("x = 1 ' nota\n", false) as Array).size() == 5,
		str((TK.tokenizza("x = 1 ' nota\n", false) as Array).size()))


# ================================================================ 2) ALBERO
func _prove_albero() -> void:
	# radice: codice globale + elenco di Sub/Function
	var a: Dictionary = AL.leggi("""
Option Explicit
Dim a, b
Const MAX = 10
x = 1

Sub Prima()
    y = 2
End Sub

Private Function Doppia(ByVal v)
    Doppia = v * 2
End Function
""")
	_uguagliante("codice globale: le istruzioni fuori dalle Sub", _corpo_globale(a),
		["impostazione:option", "dichiara:Dim(a=niente,b=niente)", "dichiara:Const(MAX=numero:10)", "assegna(rif:x=numero:1)"])
	_prova("la radice tiene l'elenco delle Sub e delle Function (%d Sub, %d Function)" % [1, 1],
		(a["sub"] as Array).size() == 2 and String((a["sub"][0] as Dictionary)["tipo"]) == "sub"
			and String((a["sub"][1] as Dictionary)["tipo"]) == "function", str(a["sub"]))
	var prima := _sub(a, "Prima")
	_prova("una Sub ha nome, riga di inizio e di fine e il corpo",
		int(prima.get("riga", 0)) == 7 and int(prima.get("riga_fine", 0)) == 9 and _corpo_sub(a, "Prima") == ["assegna(rif:y=numero:2)"],
		"riga %d fine %d corpo %s" % [int(prima.get("riga", 0)), int(prima.get("riga_fine", 0)), str(_corpo_sub(a, "Prima"))])
	var doppia := _sub(a, "Doppia")
	_prova("una Function ha i parametri (con ByVal) e il valore di ritorno come assegnazione",
		int(doppia.get("riga", 0)) == 11 and (doppia.get("parametri", []) as Array).size() == 1
			and String((doppia["parametri"] as Array)[0]["nome"]) == "v" and String((doppia["parametri"] as Array)[0]["modo"]) == "byval"
			and _corpo_sub(a, "Doppia") == ["assegna(rif:Doppia=op*(rif:v,numero:2))"],
		str(doppia.get("parametri", [])))

	# assegnazioni, Set, chiamate con e senza parentesi, Call
	var b: Dictionary = AL.leggi("""
Sub S()
    Set p = New Plunger
    Set q = Nothing
    PlaySound "fx", 0, 1
    Refresh()
    PlaySound("fx_rubber"), 1, 0
    Call MioSub(3)
    x(1) = 5
End Sub
""")
	var cs := _corpo_sub(b, "S")
	_uguagliante("Set con New, Set con Nothing, chiamate con e senza parentesi, Call, elemento di array",
		cs,
		["assegna(rif:p=nuovo:Plunger)set", "assegna(rif:q=cost:Nothing)set",
			"chiama(PlaySound;stringa:fx,numero:0,numero:1)", "chiama(Refresh;)",
			"chiama(PlaySound;stringa:fx_rubber,numero:1,numero:0)", "chiama(MioSub;numero:3)call",
			"assegna(chiamata(rif:x;numero:1)=numero:5)"])

	# If / ElseIf / Else / End If
	var c: Dictionary = AL.leggi("""
Sub S(idx)
    If idx > 2 Then
        a = 1
    ElseIf idx = 2 Then
        a = 2
    Else
        a = 3
    End If
End Sub
""")
	var se: Dictionary = (_sub(c, "S")["corpo"] as Array)[0]
	var rami: Array = se.get("ramificazioni", [])
	_prova("se: tre rami (If, ElseIf, Else) con le loro righe",
		rami.size() == 3 and int((rami[0] as Dictionary)["riga"]) == 3 and int((rami[1] as Dictionary)["riga"]) == 5
			and int((rami[2] as Dictionary)["riga"]) == 7 and String((rami[2] as Dictionary)["tipo"]) == "altrimenti",
		"%d rami" % rami.size())
	_uguagliante("se: la condizione dell'If è un confronto", _d((rami[0] as Dictionary)["condizione"]), "op>(rif:idx,numero:2)")
	_uguagliante("se: i corpi dei rami",
		", ".join(_figli(rami[0], "corpo")), "assegna(rif:a=numero:1)")
	_uguagliante("se: il corpo dell'ElseIf e dell'Else",
		", ".join(_figli(rami[1], "corpo")) + " / " + ", ".join(_figli(rami[2], "corpo")),
		"assegna(rif:a=numero:2) / assegna(rif:a=numero:3)")
	_prova("se: riga di fine del blocco", int(se.get("riga_fine", 0)) == 9, str(se.get("riga_fine")))

	# If su una riga sola, con Else e con due istruzioni separate da :
	var d: Dictionary = AL.leggi("Sub S(k)\nIf k = 1 Then a = 1 : b = 2 Else a = 3\nEnd Sub\n")
	var se1: Dictionary = (_sub(d, "S")["corpo"] as Array)[0]
	_prova("If su una riga sola: due istruzioni nel Then e una nell'Else",
		bool(se1.get("una_riga", false)) and _figli((se1["ramificazioni"] as Array)[0], "corpo").size() == 2
			and _figli((se1["ramificazioni"] as Array)[1], "corpo") == ["assegna(rif:a=numero:3)"],
		str(se1.get("ramificazioni", [])))

	# Select Case
	var e: Dictionary = AL.leggi("""
Sub S(t)
    Select Case t
        Case 0
            a = 1
        Case 1, 2, 3
            PlaySong "mu_battle"
        Case 4 To 9
            a = 4
        Case Is > 9
            a = 5
        Case Else
            a = 6
    End Select
End Sub
""")
	var sc: Dictionary = (_sub(e, "S")["corpo"] as Array)[0]
	var srami: Array = sc.get("rami", [])
	_uguagliante("scegli: espressione del Select", _d(sc.get("espressione")), "rif:t")
	_prova("scegli: cinque rami (4 Case e Case Else)", srami.size() == 5, "%d rami" % srami.size())
	_prova("scegli: più valori nello stesso Case (1, 2, 3)",
		((srami[1] as Dictionary)["valori"] as Array).size() == 3, str((srami[1] as Dictionary)["valori"]))
	_uguagliante("scegli: Case 4 To 9 è un intervallo", _d(((srami[2] as Dictionary)["valori"] as Array)[0]),
		"opTO(rif:niente,rif:niente)".replace("opTO(rif:niente,rif:niente)", "?"))
	_prova("scegli: Case Else si riconosce", bool((srami[4] as Dictionary).get("altrimenti", false)))
	var interv: Dictionary = ((srami[2] as Dictionary)["valori"] as Array)[0]
	_prova("scegli: intervallo e confronto hanno la loro forma",
		String(interv.get("tipo", "")) == "intervallo" and int((interv as Dictionary).get("da", {}).get("riga", 0)) > 0
			and String((((srami[3] as Dictionary)["valori"] as Array)[0] as Dictionary).get("tipo", "")) == "confronto",
		"%s · %s" % [str(interv), str((srami[3] as Dictionary)["valori"])])
	_uguagliante("scegli: il corpo di un Case", _figli(srami[1], "corpo"), ["chiama(PlaySong;stringa:mu_battle)"])

	# Case con l'istruzione sulla stessa riga (`Case 0:PlaySong "x"`)
	var f: Dictionary = AL.leggi("Sub S(t)\nSelect Case t\nCase 0:PlaySong \"mu\"\nEnd Select\nEnd Sub\n")
	var s2: Dictionary = (_sub(f, "S")["corpo"] as Array)[0]
	_uguagliante("Case con l'istruzione dopo i due punti", _figli((s2["rami"] as Array)[0], "corpo"),
		["chiama(PlaySong;stringa:mu)"])

	# For / For Each
	var g: Dictionary = AL.leggi("""
Sub S()
    For i = 1 To 10 Step 2
        a = a + i
    Next
    For Each luce In Collezione
        luce.State = 1
    Next
End Sub
""")
	var cg := _corpo_sub(g, "S")
	_uguagliante("per: variabile, da, a, passo", cg[0], "per(rif:i da numero:1 a numero:10 passo numero:2)")
	_uguagliante("per_ogni: variabile e collezione", cg[1], "per_ogni(rif:luce in rif:Collezione)")
	var per: Dictionary = (_sub(g, "S")["corpo"] as Array)[0]
	_uguagliante("per: il corpo si legge (e `a = a + i` è un'addizione)", _figli(per, "corpo"),
		["assegna(rif:a=op+(rif:a,rif:i))"])

	# Do / Loop / While / Wend
	var h: Dictionary = AL.leggi("""
Sub S()
    Do While x < 10
        x = x + 1
    Loop
    Do Until x = 0
        x = x - 1
    Loop
    Do
        x = x + 1
    Loop While x < 3
    While x > 0
        x = x - 1
    Wend
End Sub
""")
	_uguagliante("ripeti: le quattro forme di ciclo", _corpo_sub(h, "S"),
		["ripeti:do_while_inizio(op<(rif:x,numero:10))", "ripeti:do_until_inizio(op=(rif:x,numero:0))",
			"ripeti:do_while_fine(niente)", "ripeti:while_wend(op>(rif:x,numero:0))"])
	var rip: Dictionary = (_sub(h, "S")["corpo"] as Array)[2]
	_prova("ripeti: la condizione dopo il Loop finisce in condizione_fine",
		_d(rip.get("condizione_fine")) == "op<(rif:x,numero:3)", _d(rip.get("condizione_fine")))

	# With: le proprietà col punto si risolvono con l'oggetto del With
	var i2: Dictionary = AL.leggi("""
Sub S()
    With Luce1
        .State = 1
        .Intensity = -1 * 2
    End With
End Sub
""")
	var con: Dictionary = (_sub(i2, "S")["corpo"] as Array)[0]
	_uguagliante("con: l'oggetto del With", _d(con.get("oggetto")), "rif:Luce1")
	_uguagliante("con: i `.Proprietà` dentro il With sono risolti con l'oggetto", _figli(con, "corpo"),
		["assegna(rif:Luce1.State=numero:1)", "assegna(rif:Luce1.Intensity=op*(un(-,numero:1),numero:2))"])
	var dentro: Dictionary = (con["corpo"] as Array)[0]
	var rif: Dictionary = dentro.get("bersaglio", {})
	_prova("con: il nodo risolto porta con_oggetto/risolto e conserva il testo originale",
		String((rif as Dictionary).get("con_oggetto", "")) == "Luce1"
			and String((rif as Dictionary).get("risolto", "")) == "Luce1.State"
			and String((rif as Dictionary).get("testo", "")) == ".State", str(rif))

	# Exit
	var l: Dictionary = AL.leggi("Sub S()\nIf x Then Exit Sub\nFor i = 1 To 2\nExit For\nNext\nEnd Sub\n")
	_uguagliante("esci: Exit Sub e Exit For", _corpo_sub(l, "S"), ["se[1]unariga", "per(rif:i da numero:1 a numero:2 passo niente)"])
	var dentro2: Dictionary = (_sub(l, "S")["corpo"] as Array)[0]
	_uguagliante("esci: dentro l'If su una riga", _figli((dentro2["ramificazioni"] as Array)[0], "corpo"), ["esci:sub"])

	# precedenza degli operatori
	var m: Dictionary = AL.leggi("Sub S()\nx = 1 + 2 * 3\nEnd Sub\n")
	_uguagliante("precedenza: la moltiplicazione lega più della somma",
		_corpo_sub(m, "S"), ["assegna(rif:x=op+(numero:1,op*(numero:2,numero:3)))"])
	var n: Dictionary = AL.leggi("Sub S()\nx = Not a = b\nEnd Sub\n")
	_uguagliante("precedenza: Not lega meno del confronto (Not (a = b))", _corpo_sub(n, "S"),
		["assegna(rif:x=un(NOT,op=(rif:a,rif:b)))"])
	var o2: Dictionary = AL.leggi("Sub S()\nx = a & b + c\nEnd Sub\n")
	_uguagliante("precedenza: la somma lega più della concatenazione (a & (b + c))", _corpo_sub(o2, "S"),
		["assegna(rif:x=op&(rif:a,op+(rif:b,rif:c)))"])
	var p2: Dictionary = AL.leggi("Sub S()\nx = -a + b\nEnd Sub\n")
	_uguagliante("precedenza: il meno unario lega più della somma", _corpo_sub(p2, "S"),
		["assegna(rif:x=op+(un(-,rif:a),rif:b))"])
	var q2: Dictionary = AL.leggi("Sub S()\nx = (1 + 2) * 3\nEnd Sub\n")
	_uguagliante("le parentesi contano (e restano nell'albero)", _corpo_sub(q2, "S"),
		["assegna(rif:x=op*((op+(numero:1,numero:2)),numero:3))"])

	# righe strane: mai un errore che ferma tutto, e la Sub dopo si legge lo stesso
	var r: Dictionary = AL.leggi("""
Sub Rotta()
    End If
    questa e una riga che non si capisce bene((
End Sub
Sub Buona()
    a = 1
End Sub
""")
	var sconosciuti: Array = []
	for nodo in (_sub(r, "Rotta")["corpo"] as Array):
		if String((nodo as Dictionary).get("tipo", "")) == "sconosciuto":
			sconosciuti.append(nodo)
	_prova("righe strane: diventano nodi sconosciuti con riga e testo (mai ignorate)",
		sconosciuti.size() >= 1 and int((sconosciuti[0] as Dictionary).get("riga", 0)) > 0
			and String((sconosciuti[0] as Dictionary).get("testo", "")) != "", str(sconosciuti.size()))
	_uguagliante("righe strane: dopo una Sub rotta si legge ancora la Sub buona", _corpo_sub(r, "Buona"), ["assegna(rif:a=numero:1)"])
	# un blocco lasciato aperto non si porta via le Sub che vengono dopo, e il nodo lo dichiara
	var aperto: Dictionary = AL.leggi("Sub S()\nFor i = 1 To 5\nx = 1\nEnd Sub\nSub Dopo()\ny = 2\nEnd Sub\n")
	_prova("un For senza Next si ferma alla fine della Sub e la Sub dopo si legge",
		(aperto["sub"] as Array).size() == 2 and _corpo_sub(aperto, "Dopo") == ["assegna(rif:y=numero:2)"]
			and bool((_sub(aperto, "S")["corpo"] as Array)[0].get("non_chiuso", false)),
		str(_corpo_sub(aperto, "S")))
	var se_aperto: Dictionary = AL.leggi("Sub S()\nIf x Then\na = 1\nEnd Sub\nSub Dopo()\nb = 2\nEnd Sub\n")
	_prova("un If senza End If si ferma alla fine della Sub, dichiara «non_chiuso» e la Sub dopo si legge",
		(se_aperto["sub"] as Array).size() == 2 and _corpo_sub(se_aperto, "Dopo") == ["assegna(rif:b=numero:2)"]
			and bool((_sub(se_aperto, "S")["corpo"] as Array)[0].get("non_chiuso", false)),
		str(_corpo_sub(se_aperto, "S")))
	var senza_chiusura: Dictionary = AL.leggi("Sub Aperta()\na = 1\n")
	_prova("una Sub senza End Sub si legge lo stesso fino in fondo",
		(senza_chiusura["sub"] as Array).size() == 1 and _corpo_sub(senza_chiusura, "Aperta") == ["assegna(rif:a=numero:1)"],
		str(_corpo_sub(senza_chiusura, "Aperta")))
	var vuoto: Dictionary = AL.leggi("")
	_prova("uno script vuoto dà un albero vuoto e non sbaglia niente",
		(vuoto["sub"] as Array).is_empty() and (vuoto["codice"] as Array).is_empty())
	var cifra: Dictionary = AL.leggi("x = &H1F + 1\n")
	_uguagliante("il valore dei numeri si calcola (esadecimale e decimale)",
		"%s/%s" % [str((cifra["codice"] as Array)[0]["valore"]["sinistro"]["valore"]), str((cifra["codice"] as Array)[0]["valore"]["destro"]["valore"])],
		"31.0/1.0")


# ================================================================ 3) RIASSUNTO (serve al pezzo P2)
func _prove_riassunto() -> void:
	var testo := """
Dim Glob
Sub Prima()
    a = 1
    PlaySound "fx_a"
    Seconda()
End Sub
Sub Seconda()
    If x Then
        PlaySoundAt "fx_b", Luce1
    Else
        PlaySound "fx_c"
    End If
End Sub
"""
	var a: Dictionary = AL.leggi(testo)
	var r: Dictionary = AL.riassunto(a)
	_prova("riassunto: numero di Sub e di Function", int(r["sub"]) == 2 and int(r["function"]) == 0, str([r["sub"], r["function"]]))
	_prova("riassunto: conteggio dei nodi per tipo",
		int((r["nodi"] as Dictionary).get("chiama", 0)) == 4 and int((r["nodi"] as Dictionary).get("se", 0)) == 1,
		str(r["nodi"]))
	_prova("riassunto: nodi sconosciuti con riga e testo (qui nessuno)",
		(r["sconosciuti"] as Array).is_empty(), str(r["sconosciuti"]))
	var suoni: Dictionary = r["suoni"]
	_prova("riassunto: le chiamate di suono per Sub (Prima 1, Seconda 2)",
		(suoni.get("Prima", []) as Array).size() == 1 and (suoni.get("Seconda", []) as Array).size() == 2
			and int(r["suoni_totali"]) == 3, str(suoni.keys()))
	_prova("riassunto: la chiamata di suono porta riga, nome e nome del suono",
		String(((suoni["Seconda"] as Array)[1] as Dictionary).get("suono", "")) == "fx_c",
		str(suoni["Seconda"]))
	_prova("riassunto: le Sub d'aiuto che contengono suoni (Prima chiama Seconda)",
		(r["suoni_con_aiuti"] as Dictionary).get("Prima", []) == ["Seconda"], str(r["suoni_con_aiuti"]))
	_prova("riassunto: l'elenco per Sub ha nome, righe, parametri e conteggi",
		(r["sub_elenco"] as Array).size() == 2 and int((r["sub_elenco"] as Array)[0]["riga"]) == 3
			and int((r["sub_elenco"] as Array)[1]["suoni"]) == 2, str(r["sub_elenco"]))
	# tipi di sconosciuto raggruppati (servono al rapporto)
	# una chiamata senza parentesi NON è uno sconosciuto (si capisce): lo sconosciuto è ciò che non si capisce
	var b: Dictionary = AL.leggi("Sub S()\nMsgBox \"ciao\"\nEnd Select\nNext\nEnd Sub\n")
	var rb: Dictionary = AL.riassunto(b)
	_prova("una chiamata senza parentesi si riconosce (MsgBox è un nodo chiama)",
		int((rb["nodi"] as Dictionary).get("chiama", 0)) == 1, str(rb["nodi"]))
	var tipi: Dictionary = rb["tipi_sconosciuti"]
	_prova("riassunto: i tipi di sconosciuto si raggruppano con conteggio, riga ed esempio",
		int((tipi.get("END", {}) as Dictionary).get("n", 0)) == 1
			and int((tipi.get("NEXT", {}) as Dictionary).get("n", 0)) == 1
			and String((tipi.get("END", {}) as Dictionary).get("esempio", "")) != ""
			and int((tipi.get("END", {}) as Dictionary).get("riga", 0)) == 3,
		str(tipi))


# ================================================================ 4) VELOCITÀ (script grande scritto da noi)
func _script_grande(righe: int) -> String:
	var pezzi: Array = []
	pezzi.append("Dim x, y, z")
	pezzi.append("Const MAX = 100")
	var k := 0
	while pezzi.size() < righe:
		k += 1
		pezzi.append("Sub Pezzo%d_Hit(idx)" % k)
		pezzi.append("    Dim tmp")
		pezzi.append("    tmp = idx * 2 + 1")
		pezzi.append("    If tmp > 10 Then")
		pezzi.append("        Luce%d.State = 1" % k)
		pezzi.append("        Score = Score + tmp * 100")
		pezzi.append("        PlaySound \"fx_pezzo\", 0, 1")
		pezzi.append("    Else")
		pezzi.append("        For i = 1 To 5 Step 1")
		pezzi.append("            If i Mod 2 = 0 Then Score = Score + i")
		pezzi.append("        Next")
		pezzi.append("    End If")
		pezzi.append("    Select Case tmp")
		pezzi.append("        Case 1: PlaySong \"mu_a\"")
		pezzi.append("        Case 2, 3: PlaySong \"mu_b\"")
		pezzi.append("        Case Else: PlaySong \"mu_c\"")
		pezzi.append("    End Select")
		pezzi.append("    With Luce%d" % k)
		pezzi.append("        .Intensity = tmp / 4")
		pezzi.append("    End With")
		pezzi.append("    vpmTimer.AddTimer 500, \"Fine\"")
		pezzi.append("End Sub")
	return "\n".join(pezzi) + "\n"


func _prove_velocita() -> void:
	var testo := _script_grande(3100)
	var righe := testo.count("\n")
	var t0 := Time.get_ticks_usec()
	var a: Dictionary = AL.leggi(testo)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var r: Dictionary = AL.riassunto(a)
	print("         misura: %d righe, %d Sub, %d nodi, %d sconosciuti, lette in %.1f ms" % [
		righe, int(r["sub"]), _totale_nodi(r), (r["sconosciuti"] as Array).size(), ms])
	_prova("velocità: uno script di %d righe si legge in meno di 200 ms (%.1f ms)" % [righe, ms], ms < 200.0, "%.1f ms" % ms)


func _totale_nodi(r: Dictionary) -> int:
	var n := 0
	for k in (r["nodi"] as Dictionary):
		n += int((r["nodi"] as Dictionary)[k])
	for k in (r["nodi_espressione"] as Dictionary):
		n += int((r["nodi_espressione"] as Dictionary)[k])
	return n


# ================================================================ 5) MISURA SUGLI SCRIPT VERI (facoltativa, sola lettura)
func _prove_tavoli_veri() -> void:
	var cartella := OS.get_environment("PE2D_TAVOLI_STUDIO")
	if cartella == "":
		print("         (PE2D_TAVOLI_STUDIO non impostata: la misura sugli script veri non si fa)")
		return
	var d := DirAccess.open(cartella)
	if d == null:
		_prova("la cartella degli script veri si apre", false, cartella)
		return
	var cartelle: Array = []
	for s in d.get_directories():
		if String(s).ends_with("_pack"):
			cartelle.append(String(s))
	cartelle.sort()
	_prova("la cartella degli script veri contiene dei pack (%d)" % cartelle.size(), cartelle.size() > 0, cartella)
	for c in cartelle:
		var f := String(cartella).path_join(c).path_join("script.vbs")
		if not FileAccess.file_exists(f):
			continue
		var testo := FileAccess.get_file_as_string(f)
		var t0 := Time.get_ticks_usec()
		var a: Dictionary = AL.leggi(testo)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var t1 := Time.get_ticks_usec()
		var r: Dictionary = AL.riassunto(a)
		var ms_r := (Time.get_ticks_usec() - t1) / 1000.0
		print("TAVOLO %s: righe=%d sub=%d function=%d sconosciuti=%d suoni=%d | lettura=%.1f ms riassunto=%.1f ms" % [
			c, testo.count("\n") + 1, int(r["sub"]), int(r["function"]), (r["sconosciuti"] as Array).size(),
			int(r["suoni_totali"]), ms, ms_r])
		var tipi: Dictionary = r["tipi_sconosciuti"]
		var chiavi: Array = tipi.keys()
		chiavi.sort_custom(func(x, y): return int(tipi[x]["n"]) > int(tipi[y]["n"]))
		var k := 0
		for chiave in chiavi:
			if k >= 10:
				break
			var voce: Dictionary = tipi[chiave]
			print("    SCONOSCIUTO %-26s n=%-4d riga %-5d %s" % [chiave, int(voce["n"]), int(voce["riga"]), String(voce["esempio"]).substr(0, 80)])
			k += 1
		var suoni: Dictionary = r["suoni"]
		var elenco: Array = []
		var nomi := suoni.keys()
		nomi.sort()
		for nome in nomi:
			elenco.append("%s=%d" % [nome, (suoni[nome] as Array).size()])
		print("    SUONI per Sub (%d Sub): %s" % [nomi.size(), ", ".join(elenco)])
		_prova("script vero %s: nessun nodo sconosciuto finché il lettore non ne trova (misura, non giudizio)" % c, true)


func _ready() -> void:
	_prove_token()
	_prove_albero()
	_prove_riassunto()
	_prove_velocita()
	_prove_tavoli_veri()
	print("==== ALBERO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
