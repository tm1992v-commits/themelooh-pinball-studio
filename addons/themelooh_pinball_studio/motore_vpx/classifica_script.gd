# SPDX-License-Identifier: GPL-3.0-or-later
## CL3: la classifica di TPS (11 posti, 10 lettere) anche nei tavoli con lo script VPX.
## Riconosce la convenzione di Visual Pinball (Sub CheckHighscore, Dim HighScore(n>=3), Dim HighScoreName),
## riscrive la Sub perche' mandi i punti a TpsClassifica invece di scrivere il nome (forma A: condizione
## <espressione> > HighScore(3) -> TpsClassifica(<espressione>); forma B: array di punti -> TpsClassificaTutti)
## e prepara le istruzioni VBScript che scrivono il record di TPS nei 4 posti dello script.
class_name ClassificaScript
extends RefCounted

## La funzione aggiunta in fondo allo script quando si riscrive: manda a TpsClassifica ogni punteggio di un array
## (forma B) e ritorna un array di zeri (l'array dell'originale non cambia).
const TUTTI := "Function TpsClassificaTutti(a)\n\tDim tpsi, tpsr\n\tIf IsArray(a) Then\n\t\ttpsr = a\n\t\tFor tpsi = LBound(a) To UBound(a)\n\t\t\tTpsClassifica a(tpsi)\n\t\t\ttpsr(tpsi) = 0\n\t\tNext\n\t\tTpsClassificaTutti = tpsr\n\tElse\n\t\tTpsClassifica a\n\t\tTpsClassificaTutti = 0\n\tEnd If\nEnd Function\n"


## Il testo senza i commenti: in VBScript apostrofo (e righe REM in testa), il # racchiude le date e non e' un
## commento; in GDScript solo #. Fuori dalle stringhe.
static func _senza_commenti(testo: String, gdscript := false) -> String:
	var out := PackedStringArray()
	for riga in testo.split("\n"):
		var r := str(riga)
		if not gdscript:
			var st := r.strip_edges().to_lower()
			if st == "rem" or st.begins_with("rem "):
				out.append("")
				continue
		var dentro := false
		var taglio := -1
		for i in r.length():
			var c := r[i]
			if c == "\"":
				dentro = not dentro
			elif not dentro and ((c == "#") if gdscript else (c == "'")):
				taglio = i
				break
		if taglio >= 0:
			r = r.substr(0, taglio)
		out.append(r)
	return "\n".join(out)


## Vero se lo script segue la convenzione di Visual Pinball: una riga (non commento) Sub CheckHighscore
## (anche con Public/Private davanti), un Dim ... HighScore(n) con n >= 3 e un Dim ... HighScoreName(.
static func usa_convenzione(testo: String) -> bool:
	var t := _senza_commenti(testo)
	var re := RegEx.new()
	if re.compile("(?im)^[ \\t]*(?:(?:public|private)[ \\t]+)?sub[ \\t]+checkhighscore\\b") != OK:
		return false
	if re.search(t) == null:
		return false
	re = RegEx.new()
	if re.compile("(?im)\\bdim\\b[^\\r\\n]*\\bhighscore[ \\t]*\\(\\s*([0-9]+)\\s*\\)") != OK:
		return false
	var trovato := false
	for m in re.search_all(t):
		if m.get_string(1).to_int() >= 3:
			trovato = true
			break
	if not trovato:
		return false
	re = RegEx.new()
	if re.compile("(?im)\\bdim\\b[^\\r\\n]*\\bhighscorename[ \\t]*\\(") != OK:
		return false
	return re.search(t) != null


## Vero se lo script chiama gia' TpsClassifica (o, in GDScript, classifica(...)) fuori dai commenti.
static func chiama_da_solo(testo: String, gdscript := false) -> bool:
	var t := _senza_commenti(testo, gdscript)
	var re := RegEx.new()
	var espressione := "(?i)\\btpsclassifica\\b|\\bclassifica\\s*\\(" if gdscript else "(?i)\\btpsclassifica\\b"
	if re.compile(espressione) != OK:
		return false
	return re.search(t) != null


## Riscrive la Sub CheckHighscore per mandare i punti a TpsClassifica: testo INVARIATO se chiama gia' TpsClassifica,
## se non usa la convenzione o se non c'e' niente da riscrivere (nessuna modifica a meta').
static func riscrivi(testo: String) -> String:
	if chiama_da_solo(testo) or not usa_convenzione(testo):
		return testo
	var righe := testo.split("\n")
	var re_testa := RegEx.new()
	if re_testa.compile("(?i)^([ \\t]*(?:(?:public|private)[ \\t]+)?sub[ \\t]+checkhighscore\\b)([ \\t]*)(\\(([^)]*)\\))?(.*)$") != OK:
		return testo
	var re_fine := RegEx.new()
	if re_fine.compile("(?i)^[ \\t]*end[ \\t]+sub\\b") != OK:
		return testo
	var i_testa := -1
	var m_testa: RegExMatch = null
	for i in righe.size():
		var m_linea := re_testa.search(str(righe[i]))
		if m_linea != null:
			i_testa = i
			m_testa = m_linea
			break
	if i_testa < 0 or m_testa == null:
		return testo
	var i_fine := -1
	for j in range(i_testa + 1, righe.size()):
		if re_fine.search(str(righe[j])) != null:
			i_fine = j
			break
	if i_fine < 0:
		return testo
	var param: String = str(m_testa.get_string(4)) if m_testa.get_string(3) != "" else ""
	if param.strip_edges() == "":
		# forma A: ogni <espressione semplice> > HighScore(3) nella Sub diventa TpsClassifica(<espressione>)
		var re_c := RegEx.new()
		if re_c.compile("(?i)(\\b\\w+(?:\\.\\w+)*(?:\\([^()]*\\))?)\\s*>\\s*HighScore\\(\\s*3\\s*\\)([ \\t]*)") != OK:
			return testo
		var sostituzioni := 0
		var nuove := PackedStringArray()
		for k in righe.size():
			if k <= i_testa or k >= i_fine:
				nuove.append(str(righe[k]))
				continue
			var riga := str(righe[k])
			var out := ""
			var da := 0
			while true:
				var m_cond := re_c.search(riga, da)
				if m_cond == null:
					break
				out += riga.substr(da, m_cond.get_start() - da)
				out += "TpsClassifica(%s)" % m_cond.get_string(1)
				var spazi := m_cond.get_string(2)
				if spazi == "" and riga.substr(m_cond.get_end(), 4).to_lower() == "then":
					out += " "
				else:
					out += spazi
				da = m_cond.get_end()
				sostituzioni += 1
			out += riga.substr(da)
			nuove.append(out)
		if sostituzioni == 0:
			return testo
		var base := "\n".join(nuove)
		if not base.ends_with("\n"):
			base += "\n"
		return base + TUTTI
	# forma B: rinomina il parametro in tpsArg e ricava l'array dei punti da TpsClassificaTutti
	var re_p := RegEx.new()
	if re_p.compile("(?i)^[ \\t]*((?:byval|byref)[ \\t]+)?([A-Za-z_][A-Za-z0-9_]*)[ \\t]*$") != OK:
		return testo
	var m_par := re_p.search(param)
	if m_par == null:
		return testo
	var nome := m_par.get_string(2)
	var qual := m_par.get_string(1)
	var nuove_b := PackedStringArray()
	for k in righe.size():
		if k == i_testa:
			nuove_b.append("%s%s(%stpsArg)%s" % [m_testa.get_string(1), m_testa.get_string(2), qual, m_testa.get_string(5)])
			nuove_b.append("\tDim %s : %s = TpsClassificaTutti(tpsArg)" % [nome, nome])
		else:
			nuove_b.append(str(righe[k]))
	var base_b := "\n".join(nuove_b)
	if not base_b.ends_with("\n"):
		base_b += "\n"
	return base_b + TUTTI


## VBScript che scrive i primi 4 posti (primi = [[nome, punti], ...]) nelle variabili dello script:
## HighScore(i) = punti : HighScoreName(i) = "ABC" per ogni voce con punti > 0 (nome left(3).rpad(3)).
static func istruzioni_record(primi: Array) -> String:
	var righe := PackedStringArray()
	for i in mini(4, primi.size()):
		var voce = primi[i]
		if not (voce is Array) or (voce as Array).size() < 2:
			continue
		var punti := int((voce as Array)[1])
		if punti <= 0:
			continue
		var nome := str((voce as Array)[0]).substr(0, 3)
		while nome.length() < 3:
			nome += " "
		nome = nome.replace("\"", "\"\"")
		righe.append("HighScore(%d) = %d : HighScoreName(%d) = \"%s\"" % [i, punti, i, nome])
	if righe.is_empty():
		return ""
	return "\n".join(righe) + "\n"
