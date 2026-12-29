# SPDX-License-Identifier: GPL-3.0-or-later
## CL3: prove di ClassificaScript (solo testo) e del tavolo VBScript vero con la classifica di TPS.
## Avvio: timeout 90 GODOT --headless --path . res://tests/test_classifica_script.tscn
extends Node

const ClassificaScript := preload("res://addons/themelooh_pinball_studio/motore_vpx/classifica_script.gd")
const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
const RADICE := "user://prova_classifica_script"

const SRC_A := "Dim HighScore(4)\nDim HighScoreName(4)\n\nSub CheckHighscore()\n\tDim tmp\n\ttmp = Score(CurrentPlayer)\n\tIf tmp > HighScore(0)Then\n\t\tCredits = Credits + 1\n\tEnd If\n\tIf tmp > HighScore(3)Then\n\t\tHighScore(3) = tmp\n\t\tHighScoreEntryInit()\n\tElse\n\t\tEndOfBallComplete()\n\tEnd If\nEnd Sub\n"

const SCRIPT_A := """Dim HighScore(4)
Dim HighScoreName(4)
Dim Score(4)
Dim Credits
Dim CurrentPlayer
Dim esiti

Score(1) = 5000
HighScore(0) = 4000
HighScore(1) = 3000
HighScore(2) = 2000
HighScore(3) = 1000
CurrentPlayer = 1

Sub CheckHighscore()
	Dim tmp
	tmp = Score(CurrentPlayer)
	If tmp > HighScore(0)Then
		Credits = Credits + 1
	End If
	If tmp > HighScore(3)Then
		HighScore(3) = tmp
		HighScoreEntryInit()
	Else
		EndOfBallComplete()
	End If
End Sub

Sub HighScoreEntryInit()
	esiti = esiti & "nome"
End Sub

Sub EndOfBallComplete()
	esiti = esiti & "fine"
End Sub

Sub Savehs()
	esiti = esiti & "save"
End Sub
"""

const SCRIPT_B := """Dim HighScore(4)
Dim HighScoreName(4)
Dim Scores
Dim Dopo
Dim ScoresDopo
Dim NomeScritto

HighScore(0) = 0
HighScore(1) = 0
HighScore(2) = 0
HighScore(3) = 0
NomeScritto = 0
Dopo = -1
ScoresDopo = -1

Sub CheckHighScore(aScores)
	Dim i
	For i = 0 To UBound(aScores)
		If aScores(i) > HighScore(3) Then
			HighScore(3) = aScores(i)
			HighScoreEntryInit()
		End If
	Next
	Dopo = aScores(0)
End Sub

Sub HighScoreEntryInit()
	NomeScritto = NomeScritto + 1
End Sub

Sub AvviaB()
	Scores = Array(7000, 0, 300)
	CheckHighScore Scores
	ScoresDopo = Scores(0)
End Sub
"""

const SCRIPT_R := """Dim x
Sub ProvaRipiego()
	SaveValue "x", "HighScore", 700
	SaveValue "x", "HighScore", 800
	SaveValue "x", "Altra", 5000
End Sub

Sub ProvaRipiegoDopoStart()
	SaveValue "x", "HighScore", 900
End Sub
"""

const SCRIPT_A2 := """Dim HighScore(4)
Dim HighScoreName(4)
Dim Score(4)
Dim Credits
Dim CurrentPlayer
Dim esiti

Score(1) = 5000
HighScore(0) = 4000
HighScore(1) = 3000
HighScore(2) = 2000
HighScore(3) = 1000
CurrentPlayer = 1

Sub CheckHighscore()
	Dim tmp
	tmp = Score(CurrentPlayer)
	If(tmp > HighScore(0))Then
		Credits = Credits + 1
	End If
	If(tmp > HighScore(3))Then
		HighScore(3) = tmp
		HighScoreEntryInit()
	Else
		EndOfBallComplete()
	End If
End Sub

Sub HighScoreEntryInit()
	esiti = esiti & "nome"
End Sub

Sub EndOfBallComplete()
	esiti = esiti & "fine"
End Sub
"""

var ok := 0
var falliti := 0


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


func _ready() -> void:
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		print("==== CLASSIFICA SCRIPT: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(0 if falliti == 0 else 1)
		return
	_cancella(RADICE)
	_prova_testo()
	await _prova_script_a()
	await _prova_script_a2()
	await _prova_script_b()
	await _prova_spenta()
	await _prova_ripiego()
	_prova_tavoli_veri()
	print("==== CLASSIFICA SCRIPT: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


func _prova_tavoli_veri() -> void:
	var base := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var p_vbs := base.path_join("addons/themelooh_pinball_studio/editor_pro/modello/script.vbs")
	var testo_vbs := FileAccess.get_file_as_string(p_vbs)
	_prova("tavolo Nuovo (script.vbs) usa la classifica", testo_vbs != "" and ClassificaScript.chiama_da_solo(testo_vbs), p_vbs)
	var p_fab := base.path_join("../strumenti_privati/collaudo_pro/tavoli_pronti/La_Fabbrica_dei_Temporali/script.gd").simplify_path()
	if FileAccess.file_exists(p_fab):
		var testo_fab := FileAccess.get_file_as_string(p_fab)
		_prova("La Fabbrica dei Temporali usa la classifica", ClassificaScript.chiama_da_solo(testo_fab, true), p_fab)
	else:
		print("SALTATO  La Fabbrica dei Temporali  ", p_fab)


func _prova_testo() -> void:
	_prova("testo: forma A usa la convenzione", ClassificaScript.usa_convenzione(SRC_A), SRC_A)
	var ra := ClassificaScript.riscrivi(SRC_A)
	_prova("testo: forma A TpsClassifica(tmp) con spazio prima di Then",
		ra.contains("If TpsClassifica(tmp) Then"), ra.substr(0, 300))
	_prova("testo: forma A HighScore(0) intatto", ra.contains("If tmp > HighScore(0)Then"), ra)
	_prova("testo: forma A TpsClassificaTutti in fondo", ra.contains("Function TpsClassificaTutti(a)"), "")
	var src_sp := "Dim HighScore(4)\nDim HighScoreName(4)\nSub CheckHighscore()\n\tIf tmp> HighScore(3) Then\n\t\tx = 1\n\tEnd If\nEnd Sub\n"
	var rsp := ClassificaScript.riscrivi(src_sp)
	_prova("testo: forma A senza spazio dopo >", rsp.contains("If TpsClassifica(tmp) Then"), rsp)
	var src_then := "Dim HighScore(4)\nDim HighScoreName(4)\nSub CheckHighscore()\n\tIf tmp> HighScore(3)Then\n\t\tx = 1\n\tEnd If\nEnd Sub\n"
	var rthen := ClassificaScript.riscrivi(src_then)
	_prova("testo: forma A senza spazio prima di Then", rthen.contains("If TpsClassifica(tmp) Then"), rthen)
	var src_b := "Dim HighScore(4)\nDim HighScoreName(4)\nSub CheckHighScore(aScores)\n\tDim i\nEnd Sub\n"
	_prova("testo: forma B usa la convenzione", ClassificaScript.usa_convenzione(src_b), "")
	var rb := ClassificaScript.riscrivi(src_b)
	_prova("testo: forma B parametro rinominato e Dim inserita",
		rb.contains("Sub CheckHighScore(tpsArg)") and rb.contains("Dim aScores : aScores = TpsClassificaTutti(tpsArg)"), rb.substr(0, 300))
	var src_byval := "Dim HighScore(4)\nDim HighScoreName(4)\nSub CheckHighScore(ByVal aScores)\n\tDim i\nEnd Sub\n"
	var rby := ClassificaScript.riscrivi(src_byval)
	_prova("testo: forma B ByVal conservato",
		rby.contains("Sub CheckHighScore(ByVal tpsArg)") and rby.contains("Dim aScores : aScores = TpsClassificaTutti(tpsArg)"), rby.substr(0, 200))
	var src_nc := "Dim x\nSub Foo()\n\tx = 1\nEnd Sub\n"
	_prova("testo: senza convenzione non tocca niente", ClassificaScript.riscrivi(src_nc) == src_nc, "")
	_prova("testo: senza convenzione usa_convenzione falso", not ClassificaScript.usa_convenzione(src_nc), "")
	var src_gia := "Dim HighScore(4)\nDim HighScoreName(4)\nSub CheckHighscore()\n\tTpsClassifica 10\nEnd Sub\n"
	_prova("testo: chiama gia' TpsClassifica invariato",
		ClassificaScript.chiama_da_solo(src_gia) and ClassificaScript.riscrivi(src_gia) == src_gia, "")
	var src_com := "Dim HighScore(4)\nDim HighScoreName(4)\n' Sub CheckHighscore()\n"
	_prova("testo: CheckHighscore in un commento non conta", not ClassificaScript.usa_convenzione(src_com), "")
	var src_n3 := "Dim HighScore(2)\nDim HighScoreName(4)\nSub CheckHighscore()\nEnd Sub\n"
	_prova("testo: HighScore(2) (< 3) non basta", not ClassificaScript.usa_convenzione(src_n3), "")
	var src_mezza := "Dim HighScore(4)\nDim HighScoreName(4)\nSub CheckHighscore()\n\tIf tmp > HighScore(0) Then\n\t\tx = 1\n\tEnd If\nEnd Sub\n"
	_prova("testo: forma A senza HighScore(3) invariato", ClassificaScript.riscrivi(src_mezza) == src_mezza, "")
	var src_par := "Dim HighScore(4)\nDim HighScoreName(4)\nSub CheckHighscore()\n\tIf(tmp > HighScore(3))Then\n\t\tx = 1\n\tEnd If\nEnd Sub\n"
	var rpar := ClassificaScript.riscrivi(src_par)
	_prova("testo: forma A If(tmp)Then -> If(TpsClassifica(tmp))Then",
		rpar.contains("If(TpsClassifica(tmp))Then"), rpar)
	var src_esp := "Dim HighScore(4)\nDim HighScoreName(4)\nSub CheckHighscore()\n\tIf Score(1)>HighScore(3) Then\n\t\tx = 1\n\tEnd If\nEnd Sub\n"
	var resp := ClassificaScript.riscrivi(src_esp)
	_prova("testo: forma A Score(1) -> If TpsClassifica(Score(1)) Then",
		resp.contains("If TpsClassifica(Score(1)) Then"), resp)
	var src_prop := "Dim HighScore(4)\nDim HighScoreName(4)\nSub CheckHighscore()\n\tIf Player.Score > HighScore(3) Then\n\t\tx = 1\n\tEnd If\nEnd Sub\n"
	_prova("testo: forma A Player.Score", ClassificaScript.riscrivi(src_prop).contains("If TpsClassifica(Player.Score) Then"), ClassificaScript.riscrivi(src_prop))
	var src_cls := "Dim HighScore(4)\nDim HighScoreName(4)\nSub Classifica(n)\n\tn = n + 1\nEnd Sub\nSub CheckHighscore()\n\tIf tmp > HighScore(3) Then\n\t\tx = 1\n\tEnd If\nEnd Sub\n"
	var rcls := ClassificaScript.riscrivi(src_cls)
	_prova("testo: VBS con Sub Classifica(n) propria viene riscritto",
		not ClassificaScript.chiama_da_solo(src_cls) and rcls.contains("If TpsClassifica(tmp) Then"), rcls)
	_prova("testo: VBS # non e' commento, Sub Classifica non conta",
		ClassificaScript.chiama_da_solo("Sub Classifica(n)\nEnd Sub\n") == false, "")
	_prova("testo: GDScript classifica( conta",
		ClassificaScript.chiama_da_solo("func x():\n\tclassifica(1)\n", true), "")
	_prova("testo: GDScript # e' commento, tpsclassifica nel commento no",
		not ClassificaScript.chiama_da_solo("func x():\n\t# TpsClassifica\n", true), "")
	var src_data := "Dim HighScore(4)\nDim HighScoreName(4)\nData = #1/1/2027#\nSub CheckHighscore()\n\tIf tmp > HighScore(3) Then\n\t\tx = 1\n\tEnd If\nEnd Sub\n"
	var rdata := ClassificaScript.riscrivi(src_data)
	_prova("testo: VBS #1/1/2027# prima di Sub CheckHighscore non disturba",
		rdata.contains("If TpsClassifica(tmp) Then") and rdata.contains("#1/1/2027#"), rdata)
	var ist := ClassificaScript.istruzioni_record([["MARCO", 12345], ["LU", 300], ["", 0]])
	var atteso := "HighScore(0) = 12345 : HighScoreName(0) = \"MAR\"\nHighScore(1) = 300 : HighScoreName(1) = \"LU \"\n"
	_prova("testo: istruzioni_record primi 4 posti", ist == atteso, ist)
	_prova("testo: istruzioni_record senza Savehs",
		ClassificaScript.istruzioni_record([["MARCO", 12345]]) == "HighScore(0) = 12345 : HighScoreName(0) = \"MAR\"\n", "")


func _val(st: ScriptTavoloVPX, esp: String) -> String:
	return str(st._motore.script_valuta(esp))


func _prova_script_a() -> void:
	var pack := _crea_pack("pack_a", SCRIPT_A)
	var st := ScriptTavoloVPX.new()
	var punti: Array = []
	st.partita_finita.connect(func(p): punti.append(p))
	_prova("A: carica", st.carica(ClassDB.instantiate("MotoreVPX"), pack, []), str(st.rapporto()["errori"]))
	_prova("A: avvia", st.avvia(), str(st.rapporto()["errori"]))
	st._chiama_evento_sub("CheckHighscore", [])
	await get_tree().process_frame
	_prova("A: partita_finita(5000)", str(punti) == str([5000]), str(punti))
	_prova("A: gira EndOfBallComplete, non HighScoreEntryInit", _val(st, "esiti") == "fine", _val(st, "esiti"))
	_prova("A: il gettone in premio conta (Credits=1)", _val(st, "Credits") == "1", _val(st, "Credits"))
	_prova("A: HighScore(3) resta 1000", _val(st, "HighScore(3)") == "1000", _val(st, "HighScore(3)"))
	_prova("A: HighScore(0) intatto (4000)", _val(st, "HighScore(0)") == "4000", _val(st, "HighScore(0)"))
	st.scrivi_record([["MARCO", 5000], ["LU", 300]])
	_prova("A: scrivi_record HighScore(0)=5000", _val(st, "HighScore(0)") == "5000", _val(st, "HighScore(0)"))
	_prova("A: scrivi_record HighScoreName(0)=MAR", _val(st, "HighScoreName(0)") == "MAR", _val(st, "HighScoreName(0)"))
	_prova("A: scrivi_record HighScoreName(1)=LU rpad 3",
		_val(st, "HighScoreName(1)").strip_edges() == "LU" and _val(st, "Len(HighScoreName(1))") == "3", _val(st, "HighScoreName(1)"))
	_prova("A: scrivi_record NON chiama Savehs", not _val(st, "esiti").contains("save"), _val(st, "esiti"))


func _prova_script_a2() -> void:
	var pack := _crea_pack("pack_a2", SCRIPT_A2)
	var st := ScriptTavoloVPX.new()
	var punti: Array = []
	st.partita_finita.connect(func(p): punti.append(p))
	_prova("A2: carica", st.carica(ClassDB.instantiate("MotoreVPX"), pack, []), str(st.rapporto()["errori"]))
	_prova("A2: avvia", st.avvia(), str(st.rapporto()["errori"]))
	st._chiama_evento_sub("CheckHighscore", [])
	await get_tree().process_frame
	_prova("A2: partita_finita(5000)", str(punti) == str([5000]), str(punti))
	_prova("A2: gira il ramo Else", _val(st, "esiti") == "fine", _val(st, "esiti"))
	_prova("A2: il gettone in premio conta (Credits=1)", _val(st, "Credits") == "1", _val(st, "Credits"))


func _prova_script_b() -> void:
	var pack := _crea_pack("pack_b", SCRIPT_B)
	var st := ScriptTavoloVPX.new()
	var punti: Array = []
	st.partita_finita.connect(func(p): punti.append(p))
	_prova("B: carica", st.carica(ClassDB.instantiate("MotoreVPX"), pack, []), str(st.rapporto()["errori"]))
	_prova("B: avvia", st.avvia(), str(st.rapporto()["errori"]))
	st._chiama_evento_sub("AvviaB", [])
	await get_tree().process_frame
	_prova("B: arrivano 7000 e 300", str(punti) == str([7000, 300]), str(punti))
	_prova("B: l'array dell'originale NON cambia (Scores(0)=7000)", _val(st, "ScoresDopo") == "7000", _val(st, "ScoresDopo"))
	_prova("B: la copia aScores e' azzerata (Dopo=0)", _val(st, "Dopo") == "0", _val(st, "Dopo"))
	_prova("B: nessuna scrittura del nome", _val(st, "NomeScritto") == "0" and _val(st, "HighScore(3)") == "0",
		_val(st, "NomeScritto") + " " + _val(st, "HighScore(3)"))


func _prova_spenta() -> void:
	var pack := _crea_pack("pack_spenta", SCRIPT_A)
	var st := ScriptTavoloVPX.new()
	st.classifica_accesa = false
	var punti: Array = []
	st.partita_finita.connect(func(p): punti.append(p))
	_prova("spenta: carica", st.carica(ClassDB.instantiate("MotoreVPX"), pack, []), str(st.rapporto()["errori"]))
	_prova("spenta: avvia", st.avvia(), str(st.rapporto()["errori"]))
	st._chiama_evento_sub("CheckHighscore", [])
	await get_tree().process_frame
	_prova("spenta: nessun partita_finita", punti.is_empty(), str(punti))
	_prova("spenta: HighScoreEntryInit gira come in origine", _val(st, "esiti") == "nome", _val(st, "esiti"))
	_prova("spenta: HighScore(3)=5000", _val(st, "HighScore(3)") == "5000", _val(st, "HighScore(3)"))


func _prova_ripiego() -> void:
	var pack := _crea_pack("pack_r", SCRIPT_R)
	var st := ScriptTavoloVPX.new()
	var punti: Array = []
	st.partita_finita.connect(func(p): punti.append(p))
	_prova("ripiego: carica", st.carica(ClassDB.instantiate("MotoreVPX"), pack, []), str(st.rapporto()["errori"]))
	_prova("ripiego: avvia", st.avvia(), str(st.rapporto()["errori"]))
	st._chiama_evento_sub("ProvaRipiego", [])
	await get_tree().process_frame
	_prova("ripiego: senza START premuto nessun segnale", punti.is_empty(), str(punti))
	st.tasto(ScriptTavoloVPX.codice_tasto("Start"), true)
	st._chiama_evento_sub("ProvaRipiegoDopoStart", [])
	await get_tree().process_frame
	_prova("ripiego: dopo START premuto un segnale (900)", str(punti) == str([900]), str(punti))


func _crea_pack(nome: String, testo: String) -> String:
	var pack := RADICE.path_join(nome)
	DirAccess.make_dir_recursive_absolute(pack)
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("parts").path_join("Trigger1.json"), JSON.stringify({"$type": "trigger"}))
	_scritti(pack.path_join("script.vbs"), testo)
	return pack


func _scritti(percorso: String, testo: String) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	f.store_string(testo)
	f.close()


func _cancella(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(dir.path_join(f))
	for sub in d.get_directories():
		_cancella(dir.path_join(sub))
	DirAccess.remove_absolute(dir)
