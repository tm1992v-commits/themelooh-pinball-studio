# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI S2b2 + S2b3 + S2b4 + S2b5 (16/12/2026): ScriptTavoloVPX carica un pack VPX e avvia Init/Animate come VUPIICS.
## Dati finti creati in user:// (nessun dato esterno): table.json {"name": "Tavolo1"}, 3 pezzi (Light1 light con
## timer_interval 50, Kicker1 kicker, Trigger1 trigger), 1 raccolta Luci [Light1], aiuto.vbs e script.vbs.
## Avvio: godot --headless --path . res://tests/test_script_tavolo.tscn
extends Node

const ScriptTavoloVPX := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
const RADICE := "user://prova_script_tavolo"

const SCRIPT_VBS := """Option Explicit
ExecuteGlobal GetTextFile("aiuto.vbs")
Sub Tavolo1_Init
	Aiuto
	Debug.Print Light1.TimerInterval
	Light1.State = 1
	Debug.Print Light1.State
	Dim x
	For Each x In Luci
		Debug.Print x.Name
	Next
	PlaySound "ding"
	Kicker1.CreateBall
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
	await get_tree().process_frame
	if not ClassDB.class_exists("MotoreVPX"):
		_prova("classe nativa MotoreVPX caricata", false)
		print("==== SCRIPT TAVOLO: %d OK, %d FALLITI ====" % [ok, falliti])
		get_tree().quit(1)
		return
	_cancella(RADICE)
	var pack := _crea_pack()
	var cottura := _crea_cottura()
	_prova_permissiva(pack, cottura)
	_prova_severa(pack, cottura)
	_prova_option_explicit(pack, cottura)
	_prova_gettextfile(pack, cottura)
	_prova_cottura()
	_prova_senza_cottura()
	_prova_lettura_testi()
	_prova_errore_alto_e_animate()
	_prova_ordine_parti_e_raccolte()
	_prova_plugin_riscrittura()
	_prova_plugin_oggetti()
	_prova_plugin_non_elenco()
	_prova_plugin_severa()
	_prova_plugin_catena()
	_prova_plugin_spenti()
	_prova_plugin_severa_catena()
	_prova_plugin_limite()
	_prova_plugin_stesso_figlio()
	_prova_versione_e_vbs_letti()
	_prova_modalita_gioco()
	_prova_costanti_vpx()
	_prova_definisce()
	_prova_tipi_com()
	_cancella(RADICE)
	print("==== SCRIPT TAVOLO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)


func _prova_permissiva(pack: String, cottura: String) -> void:
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	_prova("permissiva: carica() vero", st.carica(motore, pack, [], cottura), str(st.rapporto()["errori"]))
	_prova("permissiva: avvia() vero", st.avvia(), str(st.rapporto()["errori"]))
	var r: Dictionary = st.rapporto()
	_prova("permissiva: rapporto ok", bool(r["ok"]), str(r["errori"]))
	_prova("permissiva: nessun errore", (r["errori"] as Array).is_empty(), str(r["errori"]))
	_prova("permissiva: uscita [aiuto, 50, 1, Light1]",
		str(r["uscita"]) == str(["aiuto", "50", "1", "Light1"]), str(r["uscita"]))
	var uso: Dictionary = r["uso"]
	_prova("permissiva: uso globale.playsound:2", int(uso.get("globale.playsound:2", 0)) == 1, str(uso))
	_prova("permissiva: uso kicker.createball:2", int(uso.get("kicker.createball:2", 0)) == 1, str(uso))
	_prova("permissiva: uso globale.gettextfile:2", int(uso.get("globale.gettextfile:2", 0)) == 1, str(uso))
	_prova("permissiva: uso light.timerinterval:0 (dalla cottura)", int(uso.get("light.timerinterval:0", 0)) == 1, str(uso))
	_prova("permissiva: senza_valori vuoto (tutti i pezzi hanno voce in cottura)",
		(r["senza_valori"] as Array).is_empty(), str(r["senza_valori"]))
	_prova("permissiva: nessun avviso con la cottura", (r["avvisi"] as Array).is_empty(), str(r["avvisi"]))
	_prova("permissiva: uso light.state:1 e light.state:0",
		int(uso.get("light.state:1", 0)) == 1 and int(uso.get("light.state:0", 0)) == 1, str(uso))
	_prova("permissiva: uso light.name:0 (For Each x.Name)", int(uso.get("light.name:0", 0)) == 1, str(uso))
	_prova("permissiva: uso collection.count:0 e collection.item:2",
		int(uso.get("collection.count:0", 0)) >= 1 and int(uso.get("collection.item:2", 0)) == 1, str(uso))
	_prova("permissiva: pezzi 3, raccolte 1", int(r["pezzi"]) == 3 and int(r["raccolte"]) == 1, str(r))
	_prova("permissiva: file_letti contiene aiuto.vbs", (r["file_letti"] as Array).has("aiuto.vbs"), str(r["file_letti"]))
	_prova("permissiva: il tavolo si chiama table (uso table.*) o none",
		not uso.is_empty(), str(uso))


func _prova_severa(pack: String, cottura: String) -> void:
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	st.severo = true
	_prova("severa: carica() vero", st.carica(motore, pack, [], cottura), str(st.rapporto()["errori"]))
	_prova("severa: avvia() falso (PlaySound non gestito)", not st.avvia())
	var r: Dictionary = st.rapporto()
	_prova("severa: rapporto non ok e con errori", not bool(r["ok"]) and not (r["errori"] as Array).is_empty(), str(r))
	var errore := ""
	if not (r["errori"] as Array).is_empty():
		errore = str((r["errori"] as Array)[0])
	_prova("severa: l'errore nomina la riga (riga 12: PlaySound \"ding\")",
		errore.contains("riga 12"), errore)
	_prova("severa: l'uscita si ferma prima di PlaySound",
		str(r["uscita"]) == str(["aiuto", "50", "1", "Light1"]), str(r["uscita"]))


func _prova_option_explicit(pack: String, cottura: String) -> void:
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	_prova("option explicit: carica() vero", st.carica(motore, pack, [], cottura))
	_prova("option explicit: avvia() vero (permissiva)", st.avvia(), str(st.rapporto()["errori"]))
	# Una variabile di script (non globale) NON deve passare dall'oggetto globale: il nome sconosciuto risponde false
	# al controllo di esistenza (modo 3) e VBScript la crea come variabile di script.
	var r: bool = motore.script_esegui("VariabileNonDichiarata = 5\nDebug.Print VariabileNonDichiarata")
	var u: PackedStringArray = motore.script_uscita()
	_prova("variabile di script creata e letta (5)", r and u.size() == 1 and u[0] == "5",
		"%s / %s" % [motore.script_errore(), str(u)])
	var uso: Dictionary = st.rapporto()["uso"]
	var finita_sul_globale := false
	for k in uso:
		if str(k).begins_with("globale.variabilenondichiarata"):
			finita_sul_globale = true
	_prova("la variabile NON finisce all'oggetto globale", not finita_sul_globale, str(uso))
	# Option Explicit resta attivo dentro script.vbs: variabile non dichiarata -> errore con la riga.
	var pack_oe := RADICE.path_join("pack_oe")
	DirAccess.make_dir_recursive_absolute(pack_oe.path_join("parts"))
	_scritti(pack_oe.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack_oe.path_join("parts").path_join("Trigger1.json"), JSON.stringify({"$type": "trigger"}))
	_scritti(pack_oe.path_join("script.vbs"),
		"Option Explicit\nSub Tavolo1_Init\n\tVariabileMaiDichiarata = 1\nEnd Sub\n")
	var motore2 = ClassDB.instantiate("MotoreVPX")
	var st2 := ScriptTavoloVPX.new()
	_prova("Option Explicit: carica() vero", st2.carica(motore2, pack_oe, []), str(st2.rapporto()["errori"]))
	_prova("Option Explicit: variabile non dichiarata rifiutata", not st2.avvia())
	var e2 := ""
	var rr: Dictionary = st2.rapporto()
	if not (rr["errori"] as Array).is_empty():
		e2 = str((rr["errori"] as Array)[0])
	_prova("Option Explicit: errore che nomina la riga 3", e2.contains("riga 3"), e2)


func _prova_gettextfile(pack: String, cottura: String) -> void:
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	_prova("gettextfile: carica() vero", st.carica(motore, pack, [], cottura))
	# Lettura di un file che non esiste: "" e nota negli errori del rapporto.
	var ok_esegui: bool = motore.script_esegui("Debug.Print Len(GetTextFile(\"nonEsiste.vbs\"))")
	var uscita: PackedStringArray = motore.script_uscita()
	_prova("gettextfile mancante: lo script va avanti e stampa 0",
		ok_esegui and uscita.size() == 1 and uscita[0] == "0", "%s / %s" % [motore.script_errore(), str(uscita)])
	var r: Dictionary = st.rapporto()
	var nota := false
	for e in r["errori"]:
		if str(e).contains("nonEsiste.vbs"):
			nota = true
	_prova("gettextfile mancante: annotato negli errori", nota, str(r["errori"]))
	_prova("gettextfile mancante: rapporto non ok", not bool(r["ok"]), str(r))


## S2c2a2: valori delle proprietà dalla cottura di VUPIICS (editor2d.json): Table1.Width dal tavolo, valore del
## pezzo dalla cottura, valore presente solo nel pack NON letto (permissivo + uso, o errore in severa), scrittura
## dello script che vince sulla cottura, senza_valori per pezzi/elementi senza voce corrispondente.
func _prova_cottura() -> void:
	var pack := RADICE.path_join("pack_cottura")
	var cot := RADICE.path_join("cottura_cottura")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	DirAccess.make_dir_recursive_absolute(cot)
	_scritti(pack.path_join("table.json"), JSON.stringify({"$type": "table", "name": "Table1", "parts": ["Muro1", "Solo1"]}))
	# «solo_pack» sta SOLO nel JSON del pack: non deve essere letto (S1 tolta).
	_scritti(pack.path_join("parts").path_join("Muro1.json"),
		JSON.stringify({"$type": "wall", "solo_pack": 42}))
	_scritti(pack.path_join("parts").path_join("Solo1.json"), JSON.stringify({"$type": "wall"}))
	var script := """Option Explicit
Sub Table1_Init
	Debug.Print "w=" & Table1.Width
	Debug.Print "c=" & Muro1.DaCottura
	Debug.Print "p=[" & Muro1.SoloPack & "]"
	Muro1.DaCottura = 7
	Debug.Print "dopo=" & Muro1.DaCottura
End Sub
"""
	_scritti(pack.path_join("script.vbs"), script)
	_scritti(cot.path_join("editor2d.json"), JSON.stringify({
		"tavolo": {"proprieta": {"Name": "Table1", "Width": 952.0, "Height": 2115.0}},
		"elementi": [
			{"nome": "Muro1", "tipo": "muro", "proprieta": {
				"Name": "Muro1", "DaCottura": 321, "TimerEnabled": false, "TimerInterval": 100}},
			# elemento della cottura che nel pack non c'è: va segnalato in senza_valori (anche Solo1 manca in cottura)
			{"nome": "Fantasmino", "tipo": "muro", "proprieta": {"Name": "Fantasmino"}},
		],
	}))
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	_prova("cottura: carica() vero", st.carica(motore, pack, [], cot), str(st.rapporto()["errori"]))
	_prova("cottura: avvia() vero", st.avvia(), str(st.rapporto()["errori"]))
	var r: Dictionary = st.rapporto()
	_prova("cottura: Table1.Width (952) e Muro1.DaCottura (321) dalla cottura, SoloPack permissivo vuoto",
		str(r["uscita"]) == str(["w=952", "c=321", "p=[]", "dopo=7"]), str(r["uscita"]))
	var uso: Dictionary = r["uso"]
	_prova("cottura: uso table.width:0 = 1", int(uso.get("table.width:0", 0)) == 1, str(uso))
	_prova("cottura: uso wall.solopack:0 = 1 (valore solo nel pack: permissivo)",
		int(uso.get("wall.solopack:0", 0)) == 1, str(uso))
	_prova("cottura: scrittura dello script vince sulla cottura (wall.dacottura:1 = 1, letto 7)",
		int(uso.get("wall.dacottura:1", 0)) == 1, str(uso))
	var sv: Array = r["senza_valori"]
	_prova("cottura: senza_valori elenca Solo1 (pack senza cottura) e Fantasmino (cottura senza pack)",
		sv.has("Solo1") and sv.has("Fantasmino") and not sv.has("Muro1"), str(sv))
	_prova("cottura: nessun errore e nessun avviso",
		(r["errori"] as Array).is_empty() and (r["avvisi"] as Array).is_empty(),
		"%s / %s" % [str(r["errori"]), str(r["avvisi"])])
	# In severa il valore solo nel pack NON è letto: errore alla riga di SoloPack (riga 5).
	var motore2 = ClassDB.instantiate("MotoreVPX")
	var st2 := ScriptTavoloVPX.new()
	st2.severo = true
	_prova("cottura severa: carica() vero", st2.carica(motore2, pack, [], cot), str(st2.rapporto()["errori"]))
	_prova("cottura severa: avvia() falso (SoloPack non esiste in cottura)", not st2.avvia())
	var e2 := ""
	var r2: Dictionary = st2.rapporto()
	if not (r2["errori"] as Array).is_empty():
		e2 = str((r2["errori"] as Array)[0])
	_prova("cottura severa: errore che nomina la riga 5 (SoloPack)", e2.contains("riga 5"), e2)


## S2c2a2: senza cottura nessun valore iniziale (tutto permissivo, contato in uso) e avviso nel rapporto;
## anche i timer senza valore dalla cottura non rispondono con un valore iniziale.
func _prova_senza_cottura() -> void:
	var pack := RADICE.path_join("pack_senza_cottura")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"$type": "table", "name": "Table1", "parts": ["Muro1"]}))
	_scritti(pack.path_join("parts").path_join("Muro1.json"), JSON.stringify({"$type": "wall"}))
	_scritti(pack.path_join("script.vbs"), """Sub Table1_Init
	Debug.Print "w=[" & Table1.Width & "]"
	Debug.Print "t=[" & Muro1.TimerInterval & "]"
End Sub
""")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	_prova("senza cottura: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("senza cottura: avvia() vero", st.avvia(), str(st.rapporto()["errori"]))
	var r: Dictionary = st.rapporto()
	_prova("senza cottura: valori dei pezzi assenti (permissivo vuoto)",
		str(r["uscita"]) == str(["w=[]", "t=[]"]), str(r["uscita"]))
	var uso: Dictionary = r["uso"]
	_prova("senza cottura: uso table.width:0 e wall.timerinterval:0 contati",
		int(uso.get("table.width:0", 0)) == 1 and int(uso.get("wall.timerinterval:0", 0)) == 1, str(uso))
	_prova("senza cottura: avviso «senza cottura: valori dei pezzi assenti»",
		(r["avvisi"] as Array).has("senza cottura: valori dei pezzi assenti"), str(r["avvisi"]))
	_prova("senza cottura: nessun errore", (r["errori"] as Array).is_empty(), str(r["errori"]))


func _prova_lettura_testi() -> void:
	var p_utf := RADICE.path_join("utf8.txt")
	var f := FileAccess.open(p_utf, FileAccess.WRITE)
	f.store_buffer("città".to_utf8_buffer())
	f.close()
	_prova("testo UTF-8 valido letto come UTF-8", ScriptTavoloVPX._leggi_testo(p_utf) == "città",
		ScriptTavoloVPX._leggi_testo(p_utf))
	var p_lat := RADICE.path_join("latin1.txt")
	var b := PackedByteArray([0x63, 0x61, 0x66, 0xE9])
	f = FileAccess.open(p_lat, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()
	var letto: String = ScriptTavoloVPX._leggi_testo(p_lat)
	_prova("testo non UTF-8 letto come latin-1 byte per byte",
		letto.length() == 4 and letto == "caf" + String.chr(0xE9), letto)


## S2b3: errore a livello alto dello script → si continua come VUPIICS (player.cpp: Init del tavolo, poi Init di
## ogni pezzo, poi Animate solo per i tipi previsti: light sì, kicker no).
func _prova_errore_alto_e_animate() -> void:
	var pack := RADICE.path_join("pack_errore")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1", "parts": ["Light1", "Kicker1"]}))
	_scritti(pack.path_join("parts").path_join("Light1.json"), JSON.stringify({"$type": "light"}))
	_scritti(pack.path_join("parts").path_join("Kicker1.json"), JSON.stringify({"$type": "kicker"}))
	_scritti(pack.path_join("script.vbs"),
		"X = 1 / 0\n" +
		"Sub Tavolo1_Init\n\tDebug.Print \"Tavolo1_Init\"\nEnd Sub\n" +
		"Sub Light1_Init\n\tDebug.Print \"Light1_Init\"\nEnd Sub\n" +
		"Sub Light1_Animate\n\tDebug.Print \"Light1_Animate\"\nEnd Sub\n" +
		"Sub Kicker1_Init\n\tDebug.Print \"Kicker1_Init\"\nEnd Sub\n" +
		"Sub Kicker1_Animate\n\tDebug.Print \"Kicker1_Animate\"\nEnd Sub\n")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	_prova("errore alto: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("errore alto: avvia() falso (c'è l'errore)", not st.avvia())
	var r: Dictionary = st.rapporto()
	var uscita: Array = r["uscita"]
	_prova("errore alto: Tavolo1_Init chiamata lo stesso",
		uscita.has("Tavolo1_Init"), str(uscita))
	_prova("errore alto: Light1_Init, Light1_Animate, Kicker1_Init in quest'ordine dopo Tavolo1_Init",
		str(uscita) == str(["Tavolo1_Init", "Light1_Init", "Light1_Animate", "Kicker1_Init"]), str(uscita))
	_prova("errore alto: Kicker1_Animate NON chiamata", not uscita.has("Kicker1_Animate"), str(uscita))
	_prova("errore alto: errori_script 1", int(r["errori_script"]) == 1, str(r["errori_script"]))
	_prova("errore alto: init_chiamate 4 (Tavolo1_Init, Light1_Init, Light1_Animate, Kicker1_Init)",
		int(r["init_chiamate"]) == 4, str(r["init_chiamate"]))
	_prova("errore alto: ok falso", not bool(r["ok"]), str(r))


## S2b3: l'ordine dei pezzi (e delle raccolte) viene da table.json["parts"]/["collections"], non dall'ordine dei file;
## un pezzo elencato senza file si salta e si annota; un file non elencato va in coda, in ordine di nome.
func _prova_ordine_parti_e_raccolte() -> void:
	var pack := RADICE.path_join("pack_ordine")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	DirAccess.make_dir_recursive_absolute(pack.path_join("collections"))
	_scritti(pack.path_join("table.json"), JSON.stringify({
		"name": "Tavolo1",
		"parts": ["Zeta1", "Alfa1", "Mezzo1", "Assente1"],
		"collections": ["Zeta", "Alfa"],
	}))
	_scritti(pack.path_join("parts").path_join("Zeta1.json"), JSON.stringify({"$type": "timer"}))
	_scritti(pack.path_join("parts").path_join("Alfa1.json"), JSON.stringify({"$type": "kicker"}))
	_scritti(pack.path_join("parts").path_join("Mezzo1.json"), JSON.stringify({"$type": "trigger"}))
	_scritti(pack.path_join("parts").path_join("Extra1.json"), JSON.stringify({"$type": "timer"}))
	_scritti(pack.path_join("collections").path_join("Alfa.json"),
		JSON.stringify({"$type": "collection", "parts": ["Alfa1"]}))
	_scritti(pack.path_join("collections").path_join("Zeta.json"),
		JSON.stringify({"$type": "collection", "parts": ["Zeta1"]}))
	_scritti(pack.path_join("script.vbs"),
		"Sub Tavolo1_Init\n\tDebug.Print \"Tavolo1_Init\"\nEnd Sub\n" +
		"Sub Zeta1_Init\n\tDebug.Print \"Zeta1_Init\"\nEnd Sub\n" +
		"Sub Alfa1_Init\n\tDebug.Print \"Alfa1_Init\"\nEnd Sub\n" +
		"Sub Mezzo1_Init\n\tDebug.Print \"Mezzo1_Init\"\nEnd Sub\n" +
		"Sub Extra1_Init\n\tDebug.Print \"Extra1_Init\"\nEnd Sub\n")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	_prova("ordine parti: carica() vero (con nota per Assente1)", st.carica(motore, pack, []),
		str(st.rapporto()["errori"]))
	_prova("ordine parti: Assente1 annotato negli errori", str(st.rapporto()["errori"]).contains("Assente1"),
		str(st.rapporto()["errori"]))
	_prova("ordine parti: 4 pezzi (Assente1 saltato, Extra1 in coda)", int(st.rapporto()["pezzi"]) == 4,
		str(st.rapporto()))
	_prova("ordine parti: raccolte numerate nell'ordine di table.json (Zeta poi Alfa)",
		int(st.rapporto()["raccolte"]) == 2 and str(st._raccolte[2]["nome"]) == "Zeta"
			and str(st._raccolte[3]["nome"]) == "Alfa",
		str([st._raccolte.get(2, {}).get("nome", ""), st._raccolte.get(3, {}).get("nome", "")]))
	st.avvia()
	var uscita: Array = st.rapporto()["uscita"]
	_prova("ordine parti: _Init in ordine di table.json poi Extra1",
		str(uscita) == str(["Tavolo1_Init", "Zeta1_Init", "Alfa1_Init", "Mezzo1_Init", "Extra1_Init"]),
		str(uscita))


## S2b4: stessa riscrittura di VUPIICS (CreateObject("classe di plugin") → CreatePluginObject("classe")).
func _prova_plugin_riscrittura() -> void:
	var casi := {
		"PinUpPlayer.PinDisplay": "pinupplayer.pindisplay",
		"FlexDMD.FlexDMD": "flexdmd.flexdmd",
		"UltraDMD.DMDObject": "ultradmd.dmdobject",
		"B2S.Server": "b2s.server",
		"WMPlayer.OCX": "wmplayer.ocx",
	}
	for c in casi:
		var dentro := "CreateObject(\"%s\")" % c
		var atteso := "CreatePluginObject(\"%s\")" % casi[c]
		var avuto: String = ScriptTavoloVPX._riscrivi_createobject(dentro)
		_prova("plugin riscrittura: %s -> %s" % [c, casi[c]], avuto == atteso, avuto)
	var con_spazi := "Set q = CreateObject( \"flexdmd.FlexDMD\" )"
	_prova("plugin riscrittura: spazi e maiuscole CreateObject( \"flexdmd.FlexDMD\" )",
		ScriptTavoloVPX._riscrivi_createobject(con_spazi) == "Set q = CreatePluginObject(\"flexdmd.flexdmd\")",
		ScriptTavoloVPX._riscrivi_createobject(con_spazi))
	var minuscolo := "set p = createobject(\"PinUpPlayer.PinDisplay\")"
	_prova("plugin riscrittura: CreateObject senza distinzione di maiuscole",
		ScriptTavoloVPX._riscrivi_createobject(minuscolo) == "set p = CreatePluginObject(\"pinupplayer.pindisplay\")",
		ScriptTavoloVPX._riscrivi_createobject(minuscolo))
	var fso := "Set f = CreateObject(\"Scripting.FileSystemObject\")"
	_prova("plugin riscrittura: classe fuori elenco NON riscritta (Scripting.FileSystemObject)",
		ScriptTavoloVPX._riscrivi_createobject(fso) == fso, ScriptTavoloVPX._riscrivi_createobject(fso))
	var vpm := "Set m = CreateObject(\"VPinMAME.Controller\")"
	_prova("plugin riscrittura: VPinMAME.Controller -> vpinmame.controller (P1e-b, come VUPIICS)",
		ScriptTavoloVPX._riscrivi_createobject(vpm) == "Set m = CreatePluginObject(\"vpinmame.controller\")",
		ScriptTavoloVPX._riscrivi_createobject(vpm))
	var varibile := "Set x = CreateObject(progId)"
	_prova("plugin riscrittura: CreateObject con variabile NON toccato",
		ScriptTavoloVPX._riscrivi_createobject(varibile) == varibile,
		ScriptTavoloVPX._riscrivi_createobject(varibile))
	var due_righe := "Set a = CreateObject(\"B2S.Server\")\nSet b = CreateObject(\"FlexDMD.FlexDMD\")"
	var due_atteso := "Set a = CreatePluginObject(\"b2s.server\")\nSet b = CreatePluginObject(\"flexdmd.flexdmd\")"
	_prova("plugin riscrittura: due righe, entrambe riscritte",
		ScriptTavoloVPX._riscrivi_createobject(due_righe) == due_atteso,
		ScriptTavoloVPX._riscrivi_createobject(due_righe))


## S2b4: CreatePluginObject crea un oggetto muto (parte nuova) che risponde in modo permissivo e conta in uso
## «plugin.<classe>.<membro>»; rapporto() lo elenca in oggetti_plugin.
func _prova_plugin_oggetti() -> void:
	var pack := RADICE.path_join("pack_plugin")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("script.vbs"), """Option Explicit
Sub Tavolo1_Init
	Dim p, q
	Set p = CreateObject("PinUpPlayer.PinDisplay")
	If p Is Nothing Then
		Debug.Print "nothing"
	Else
		Debug.Print "oggetto"
	End If
	p.B2SInit "", "x"
	Set q = CreateObject( "b2s.server" )
	q.Init 0
	q.Settings = 1
	Debug.Print q.Settings
End Sub
""")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	st.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
	_prova("plugin: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("plugin: avvia() vero", st.avvia(), str(st.rapporto()["errori"]))
	var r: Dictionary = st.rapporto()
	_prova("plugin: rapporto ok, nessun errore", bool(r["ok"]) and (r["errori"] as Array).is_empty(), str(r["errori"]))
	_prova("plugin: p is Nothing falso (uscita oggetto) e memoria Settings letta",
		str(r["uscita"]) == str(["oggetto", "1"]), str(r["uscita"]))
	var uso: Dictionary = r["uso"]
	_prova("plugin: uso plugin.b2s.server.init:2",
		int(uso.get("plugin.b2s.server.init:2", 0)) == 1, str(uso))
	_prova("plugin: uso plugin.b2s.server.init:2",
		int(uso.get("plugin.b2s.server.init:2", 0)) == 1, str(uso))
	_prova("plugin: uso plugin.b2s.server.settings:1 e :0",
		int(uso.get("plugin.b2s.server.settings:1", 0)) == 1
			and int(uso.get("plugin.b2s.server.settings:0", 0)) == 1, str(uso))
	_prova("plugin: uso globale.createpluginobject:2 (2 chiamate)",
		int(uso.get("globale.createpluginobject:2", 0)) == 2, str(uso))
	_prova("plugin: oggetti_plugin = classi create",
		str(r["oggetti_plugin"]) == str(["pinupplayer.pindisplay", "b2s.server"]),
		str(r["oggetti_plugin"]))


## S2b4: una classe non in elenco non viene riscritta: resta l'errore ActiveX di prima.
func _prova_plugin_non_elenco() -> void:
	var pack := RADICE.path_join("pack_plugin_ignoto")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("script.vbs"),
		"Sub Tavolo1_Init\n\tSet x = CreateObject(\"Non.Esiste.ProgID\")\nEnd Sub\n")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	st.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
	_prova("plugin ignoto: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("plugin ignoto: avvia() falso", not st.avvia())
	var r: Dictionary = st.rapporto()
	var errore := ""
	if not (r["errori"] as Array).is_empty():
		errore = str((r["errori"] as Array)[0])
	_prova("plugin ignoto: errore ActiveX come prima", errore.contains("ActiveX"), errore)
	_prova("plugin ignoto: nessun oggetto di plugin creato",
		(r["oggetti_plugin"] as Array).is_empty(), str(r["oggetti_plugin"]))


## S2b4: in modalità severa l'oggetto muto risponde [false] ai membri sconosciuti, come gli altri pezzi.
func _prova_plugin_severa() -> void:
	var pack := RADICE.path_join("pack_plugin_severo")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("script.vbs"), """Option Explicit
Sub Tavolo1_Init
	Dim p
	Set p = CreateObject("B2S.Server")
	Debug.Print p.Qualcosa
End Sub
""")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	st.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
	st.severo = true
	_prova("plugin severa: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("plugin severa: avvia() falso (membro sconosciuto)", not st.avvia())
	var r: Dictionary = st.rapporto()
	var errore := ""
	if not (r["errori"] as Array).is_empty():
		errore = str((r["errori"] as Array)[0])
	_prova("plugin severa: l'errore nomina la riga 5", errore.contains("riga 5"), errore)
	_prova("plugin severa: uso plugin.b2s.server.qualcosa:0",
		int((r["uso"] as Dictionary).get("plugin.b2s.server.qualcosa:0", 0)) == 1, str(r["uso"]))
	_prova("plugin severa: l'oggetto è stato creato prima dell'errore",
		str(r["oggetti_plugin"]) == str(["b2s.server"]), str(r["oggetti_plugin"]))


## S2b5: oggetti muti a catena (solo per le parti dei plugin, permissiva). Un membro letto o un metodo chiamato
## sconosciuto restituisce un NUOVO oggetto muto figlio, sempre contato con il nome della classe d'origine; il
## valore predefinito (_valore, DISPID_VALUE) è vuoto (tipo 0) così If x Then e x & "" non danno errore; le
## proprietà scritte si rileggono uguali.
func _prova_plugin_catena() -> void:
	var pack := RADICE.path_join("pack_plugin_catena")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("script.vbs"), """Option Explicit
Sub Tavolo1_Init
	Dim F, g, x
	Set F = CreateObject("b2s.server")
	Set g = F.NewGroup("S")
	g.AddActor F.NewImage("a", "b")
	F.Run = True
	If F.Run Then
		Debug.Print "run"
	Else
		Debug.Print "norun"
	End If
	If F.Qualcosa Then
		Debug.Print "vero"
	Else
		Debug.Print "falso"
	End If
	x = F.Altro & ""
	Debug.Print Len(x)
	If g Is Nothing Then
		Debug.Print "nothing"
	Else
		Debug.Print "oggetto"
	End If
End Sub
""")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	st.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
	_prova("plugin catena: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("plugin catena: avvia() vero", st.avvia(), str(st.rapporto()["errori"]))
	var r: Dictionary = st.rapporto()
	_prova("plugin catena: nessun errore, rapporto ok",
		bool(r["ok"]) and (r["errori"] as Array).is_empty(), str(r["errori"]))
	_prova("plugin catena: Set g = F.NewGroup(\"S\") è un oggetto (non Nothing)",
		str(r["uscita"]) == str(["run", "falso", "0", "oggetto"]), str(r["uscita"]))
	var uso: Dictionary = r["uso"]
	_prova("plugin catena: uso plugin.b2s.server.newgroup:2",
		int(uso.get("plugin.b2s.server.newgroup:2", 0)) == 1, str(uso))
	_prova("plugin catena: g.AddActor conta con la classe d'origine (addactor:2)",
		int(uso.get("plugin.b2s.server.addactor:2", 0)) == 1, str(uso))
	_prova("plugin catena: F.NewImage(\"a\",\"b\") conta newimage:2",
		int(uso.get("plugin.b2s.server.newimage:2", 0)) == 1, str(uso))
	_prova("plugin catena: F.Run = True poi If F.Run (memoria: :1 e :0)",
		int(uso.get("plugin.b2s.server.run:1", 0)) == 1
			and int(uso.get("plugin.b2s.server.run:0", 0)) == 1, str(uso))
	_prova("plugin catena: If F.Qualcosa Then conta qualcosa:0 e dà falso (tipo 0)",
		int(uso.get("plugin.b2s.server.qualcosa:0", 0)) == 1, str(uso))
	_prova("plugin catena: x = F.Altro & \"\" conta altro:0 e non dà errore",
		int(uso.get("plugin.b2s.server.altro:0", 0)) == 1, str(uso))
	_prova("plugin catena: valore predefinito _valore:0 consultato (If e & \"\")",
		int(uso.get("plugin.b2s.server._valore:0", 0)) >= 2, str(uso))
	var solo_classe_origine := true
	for k in uso:
		if str(k).begins_with("plugin.") and not str(k).begins_with("plugin.b2s.server."):
			solo_classe_origine = false
	_prova("plugin catena: ogni uso plugin.* porta il nome della classe d'origine", solo_classe_origine, str(uso))
	_prova("plugin catena: 6 oggetti muti (F, g, AddActor, NewImage, Qualcosa, Altro) e 1 classe creata",
		st._plugin.size() == 6 and str(r["oggetti_plugin"]) == str(["b2s.server"]),
		"%d / %s" % [st._plugin.size(), str(r["oggetti_plugin"])])


## S2b5: con plugin_attivi = false NESSUNA riscrittura: CreateObject("b2s.server") dà l'errore ActiveX
## come in S2b3; con plugin_attivi = true (default) lo stesso script prosegue.
func _prova_plugin_spenti() -> void:
	var pack := RADICE.path_join("pack_plugin_spenti")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("script.vbs"), """Option Explicit
Sub Tavolo1_Init
	Dim F
	Set F = CreateObject("b2s.server")
	Debug.Print "dopo"
End Sub
""")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	st.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
	st.plugin_attivi = false
	_prova("plugin spenti: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("plugin spenti: avvia() falso", not st.avvia())
	var r: Dictionary = st.rapporto()
	var errore := ""
	if not (r["errori"] as Array).is_empty():
		errore = str((r["errori"] as Array)[0])
	_prova("plugin spenti: errore ActiveX come in S2b3", errore.contains("ActiveX"), errore)
	_prova("plugin spenti: nessun oggetto di plugin creato",
		(r["oggetti_plugin"] as Array).is_empty(), str(r["oggetti_plugin"]))
	var uso: Dictionary = r["uso"]
	var toccato_plugin := false
	for k in uso:
		if str(k).begins_with("plugin.") or str(k).begins_with("globale.createpluginobject"):
			toccato_plugin = true
	_prova("plugin spenti: nessuna riscrittura (nessun uso createpluginobject/plugin.*)", not toccato_plugin, str(uso))
	_prova("plugin spenti: lo script si ferma prima di Debug.Print \"dopo\"",
		not (r["uscita"] as Array).has("dopo"), str(r["uscita"]))
	# Lo stesso pack con plugin_attivi = true (predefinito) prosegue.
	var motore2 = ClassDB.instantiate("MotoreVPX")
	var st2 := ScriptTavoloVPX.new()
	st2.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
	_prova("plugin attivi: carica() vero", st2.carica(motore2, pack, []), str(st2.rapporto()["errori"]))
	_prova("plugin attivi: avvia() vero", st2.avvia(), str(st2.rapporto()["errori"]))
	var r2: Dictionary = st2.rapporto()
	_prova("plugin attivi: uscita [dopo] e classe creata",
		str(r2["uscita"]) == str(["dopo"]) and str(r2["oggetti_plugin"]) == str(["b2s.server"]),
		"%s / %s" % [str(r2["uscita"]), str(r2["oggetti_plugin"])])


## S2b5: in modalità severa resta tutto come S2b4: un metodo sconosciuto su un oggetto muto dà [false]
## (errore con la riga) e NON crea oggetti figli.
func _prova_plugin_severa_catena() -> void:
	var pack := RADICE.path_join("pack_plugin_severa_catena")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("script.vbs"), """Option Explicit
Sub Tavolo1_Init
	Dim p, g
	Set p = CreateObject("B2S.Server")
	Set g = p.NewGroup("S")
	Debug.Print "dopo"
End Sub
""")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	st.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
	st.severo = true
	_prova("plugin severa catena: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("plugin severa catena: avvia() falso (metodo sconosciuto)", not st.avvia())
	var r: Dictionary = st.rapporto()
	var errore := ""
	if not (r["errori"] as Array).is_empty():
		errore = str((r["errori"] as Array)[0])
	_prova("plugin severa catena: l'errore nomina la riga 5", errore.contains("riga 5"), errore)
	_prova("plugin severa catena: nessun oggetto figlio creato (solo p)",
		st._plugin.size() == 1 and str(r["oggetti_plugin"]) == str(["b2s.server"]),
		"%d / %s" % [st._plugin.size(), str(r["oggetti_plugin"])])
	_prova("plugin severa catena: uso plugin.b2s.server.newgroup:2",
		int((r["uso"] as Dictionary).get("plugin.b2s.server.newgroup:2", 0)) == 1, str(r["uso"]))
	_prova("plugin severa catena: lo script si ferma all'errore",
		not (r["uscita"] as Array).has("dopo"), str(r["uscita"]))


## 17/12/2026: versione come VUPIICS (10.9.0, build 10900.9999) e riscrittura CreateObject → CreatePluginObject anche
## nei .vbs letti con GetTextFile (VUPIICS ScriptGlobalTable::GetTextFile): controller.vbs crea B2S.Server.
func _prova_versione_e_vbs_letti() -> void:
	var pack := RADICE.path_join("pack_versione")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("aiuto.vbs"), """Dim Ctl
Sub CreaCtl
	On Error Resume Next
	Set Ctl = CreateObject("B2S.Server")
	If Err Then Debug.Print "errore " & Err.Number
End Sub
""")
	_scritti(pack.path_join("script.vbs"), """Option Explicit
ExecuteGlobal GetTextFile("aiuto.vbs")
Sub Tavolo1_Init
	CreaCtl
	Debug.Print "v=" & Version & " " & VersionMajor & "." & VersionMinor & "." & VersionRevision & " b=" & VPBuildVersion
	Debug.Print "vecchio=" & (VPBuildVersion < 10704) & " ctl=" & TypeName(Ctl)
End Sub
""")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	st.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
	_prova("versione: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("versione: avvia() vero", st.avvia(), str(st.rapporto()["errori"]))
	var u: Array = st.rapporto()["uscita"]
	_prova("versione: 10900 10.9.0, build 10900.9999", u.has("v=10900 10.9.0 b=10900.9999") or u.has("v=10900 10.9.0 b=10900,9999"), str(u))
	_prova("versione: non «vecchia» e CreateObject(\"B2S.Server\") in un .vbs letto crea l'oggetto",
		u.has("vecchio=False ctl=Object") and not str(u).contains("errore"), str(u))
	# 17/12/2026: stato di Rnd impostato e riletto (come lo registra VUPIICS: Rnd(0) * 2^24) e numero estratto dopo
	var rnd_ok := true
	var rnd_dett := ""
	for stato in [0, 1, 12345, 0xc39ec3, 8388608, 0xffffff]:
		st.imposta_rnd(int(stato))
		var letto: int = st.stato_rnd()
		var dopo := int(round(str(motore.script_valuta("Rnd() * 16777216")).to_float()))
		var atteso: int = (int(stato) * 0x43fd43fd + 0xc39ec3) & 0xffffff
		if letto != stato or dopo != atteso:
			rnd_ok = false
			rnd_dett += "%d: letto %d, dopo %d (atteso %d); " % [stato, letto, dopo, atteso]
	_prova("Rnd: imposta_rnd mette lo stato voluto e Rnd() estrae il numero seguente di Wine vbscript", rnd_ok, rnd_dett)


## H (21/12/2026): RenderingMode, ShowDT, ShowFSS dell'oggetto globale come ScriptGlobalTable.cpp di VUPIICS.
## TPS è solo 2D: RenderingMode = 0 (Long), ShowDT/ShowFSS = False (in Play2D, Play2D::RispostaCabinato). In
## permissiva e in severa: prima rispondevano vuoto (Empty) e in severa fallivano.
func _prova_modalita_gioco() -> void:
	var pack := RADICE.path_join("pack_modalita")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("script.vbs"), """Option Explicit
Sub Tavolo1_Init
	Debug.Print "mode=" & TypeName(RenderingMode) & ":" & CStr(RenderingMode)
	Debug.Print "vr=" & CStr(RenderingMode = 2)
	Debug.Print "due=" & CStr(RenderingMode = 0)
	Debug.Print "dt=" & TypeName(ShowDT) & ":" & CStr(ShowDT)
	Debug.Print "fss=" & TypeName(ShowFSS) & ":" & CStr(ShowFSS)
End Sub
""")
	var atteso := ["mode=Long:0", "vr=False", "due=True", "dt=Boolean:False", "fss=Boolean:False"]
	for severo in [false, true]:
		var etichetta := "severa" if severo else "permissiva"
		var motore = ClassDB.instantiate("MotoreVPX")
		var st := ScriptTavoloVPX.new()
		st.plugin_veri = false
		st.severo = severo
		_prova("modalita %s: carica() vero" % etichetta, st.carica(motore, pack, []),
			str(st.rapporto()["errori"]))
		_prova("modalita %s: avvia() vero" % etichetta, st.avvia(), str(st.rapporto()["errori"]))
		var r: Dictionary = st.rapporto()
		_prova("modalita %s: RenderingMode Long 0, ShowDT/ShowFSS Boolean False" % etichetta,
			str(r["uscita"]) == str(atteso), str(r["uscita"]))
		_prova("modalita %s: nessun errore" % etichetta,
			bool(r["ok"]) and (r["errori"] as Array).is_empty() and int(r["errori_script"]) == 0,
			str(r["errori"]) + " " + str(r["errori_script"]))


## 17/12/2026: lo stesso membro con gli stessi argomenti sullo stesso oggetto muto dà lo stesso figlio (come un oggetto
## vero): una partita lunga non consuma più oggetti muti a ogni chiamata del DMD.
func _prova_plugin_stesso_figlio() -> void:
	var pack := RADICE.path_join("pack_plugin_figlio")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("script.vbs"), """Option Explicit
Sub Tavolo1_Init
	Dim F, a, b, c, i
	Set F = CreateObject("b2s.server")
	For i = 1 To 20000
		Set a = F.GetImage("Dig1")
	Next
	Set b = F.GetImage("Dig1")
	Set c = F.GetImage("Dig2")
	a.Visible = False
	c.Visible = True
	Debug.Print "stesso:" & (a Is b) & " diverso:" & (a Is c) & " letto:" & b.Visible & " altro:" & c.Visible
End Sub
""")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	st.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
	_prova("plugin figlio: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("plugin figlio: avvia() vero (nessun limite raggiunto)", st.avvia(), str(st.rapporto()["errori"]))
	var r: Dictionary = st.rapporto()
	_prova("plugin figlio: stesso membro e argomenti = stesso oggetto, argomenti diversi = altro oggetto",
		(r["uscita"] as Array).has("stesso:Vero diverso:Falso letto:Falso altro:Vero") or (r["uscita"] as Array).has("stesso:True diverso:False letto:False altro:True"), str(r["uscita"]))
	_prova("plugin figlio: 3 oggetti muti (radice + 2 figli)", st._plugin.size() == 3, str(st._plugin.size()))


## S2b5: al massimo MAX_OGGETTI_MUTI_PLUGIN (10000) oggetti muti per caricamento; oltre si risponde vuoto e si
## annota UNA volta l'errore «troppi oggetti muti dei plugin».
func _prova_plugin_limite() -> void:
	var pack := RADICE.path_join("pack_plugin_limite")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("script.vbs"), """Option Explicit
Sub Tavolo1_Init
	Dim F, x, i
	Set F = CreateObject("b2s.server")
	For i = 1 To 10050
		x = F.Qualcosa(i) & ""
	Next
	x = F.Altro(1) & ""
	x = F.Altro(1) & ""
End Sub
""")
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	st.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
	_prova("plugin limite: carica() vero", st.carica(motore, pack, []), str(st.rapporto()["errori"]))
	_prova("plugin limite: avvia() falso (errore annotato)", not st.avvia())
	var r: Dictionary = st.rapporto()
	_prova("plugin limite: 10000 oggetti muti al massimo", st._plugin.size() == 10000, str(st._plugin.size()))
	var errori: Array = r["errori"]
	_prova("plugin limite: errore «troppi oggetti muti dei plugin» annotato UNA volta",
		errori.size() == 1 and str(errori[0]) == "troppi oggetti muti dei plugin", str(errori))
	_prova("plugin limite: nessun errore VBScript (oltre il limite risponde vuoto)",
		int(r["errori_script"]) == 0 and int(r["init_chiamate"]) == 1,
		"%s / %s" % [str(r["errori_script"]), str(r["init_chiamate"])])
	# 17/12: F.Qualcosa(i) (argomenti diversi, un figlio per argomento) si conta in qualunque modo lo invii il motore
	var uso_q := 0
	for k in (r["uso"] as Dictionary):
		if str(k).begins_with("plugin.b2s.server.qualcosa:"):
			uso_q += int(r["uso"][k])
	_prova("plugin limite: uso plugin.b2s.server.qualcosa = 10050", uso_q == 10050, str(r["uso"]))


## S2b6: le costanti dell'API di script di VPX (147) sono nomi dell'oggetto globale con il loro valore, in
## permissiva e in severa, e NON si contano in uso; una variabile dello script con lo stesso nome ha la precedenza.
func _prova_costanti_vpx() -> void:
	if not ResourceLoader.exists(ScriptTavoloVPX.PERCORSO_COSTANTI_VPX):
		print("SALTATA costanti: file privato costanti_vpx.gd assente (copia pubblica)")
		return
	_prova("costanti: costanti_vpx() ha 147 voci",
		ScriptTavoloVPX.costanti_vpx().size() == 147,
		str(ScriptTavoloVPX.costanti_vpx().size()))
	var pack := RADICE.path_join("pack_costanti")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("script.vbs"), """Option Explicit
Sub Tavolo1_Init
	Debug.Print SeqRandom
	Debug.Print LightStateBlinking
	Debug.Print LightStateOn
End Sub
""")
	for severo in [false, true]:
		var etichetta := "severa" if severo else "permissiva"
		var motore = ClassDB.instantiate("MotoreVPX")
		var st := ScriptTavoloVPX.new()
		st.plugin_veri = false   # 18/12 (P1d): oggetti MUTI come dove l'ospite non c'è (Android)
		st.severo = severo
		_prova("costanti %s: carica() vero" % etichetta, st.carica(motore, pack, []),
			str(st.rapporto()["errori"]))
		_prova("costanti %s: avvia() vero" % etichetta, st.avvia(), str(st.rapporto()["errori"]))
		var r: Dictionary = st.rapporto()
		_prova("costanti %s: uscita [1003, 2, 1]" % etichetta,
			str(r["uscita"]) == str(["1003", "2", "1"]), str(r["uscita"]))
		_prova("costanti %s: rapporto ok, nessun errore" % etichetta,
			bool(r["ok"]) and (r["errori"] as Array).is_empty(), str(r["errori"]))
		var uso: Dictionary = r["uso"]
		var voci_costanti := ""
		for k in uso:
			if str(k).to_lower().contains("seqrandom") or str(k).to_lower().contains("lightstate"):
				voci_costanti += str(k) + " "
		_prova("costanti %s: nessuna voce di costanti in uso" % etichetta, voci_costanti == "",
			voci_costanti + str(uso))
	# Variabile dello script con lo stesso nome: VBScript la trova prima dell'oggetto globale.
	var pack_var := RADICE.path_join("pack_costanti_var")
	DirAccess.make_dir_recursive_absolute(pack_var.path_join("parts"))
	_scritti(pack_var.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack_var.path_join("script.vbs"), """Option Explicit
Sub Tavolo1_Init
	Dim SeqRandom
	SeqRandom = 5
	Debug.Print SeqRandom
End Sub
""")
	var motore2 = ClassDB.instantiate("MotoreVPX")
	var st2 := ScriptTavoloVPX.new()
	_prova("costanti variabile: carica() vero", st2.carica(motore2, pack_var, []),
		str(st2.rapporto()["errori"]))
	_prova("costanti variabile: avvia() vero", st2.avvia(), str(st2.rapporto()["errori"]))
	var r2: Dictionary = st2.rapporto()
	_prova("costanti variabile: uscita [5] (la variabile dello script vince)", str(r2["uscita"]) == str(["5"]),
		str(r2["uscita"]))
	var toccato := false
	for k in (r2["uso"] as Dictionary):
		if str(k).to_lower().contains("seqrandom"):
			toccato = true
	_prova("costanti variabile: nessuna voce globale.seqrandom in uso", not toccato, str(r2["uso"]))


func _crea_pack() -> String:
	var pack := RADICE.path_join("pack")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	DirAccess.make_dir_recursive_absolute(pack.path_join("collections"))
	_scritti(pack.path_join("table.json"), JSON.stringify({"name": "Tavolo1"}))
	_scritti(pack.path_join("parts").path_join("Light1.json"), JSON.stringify({"$type": "light"}))
	_scritti(pack.path_join("parts").path_join("Kicker1.json"), JSON.stringify({"$type": "kicker"}))
	_scritti(pack.path_join("parts").path_join("Trigger1.json"), JSON.stringify({"$type": "trigger"}))
	_scritti(pack.path_join("collections").path_join("Luci.json"),
		JSON.stringify({"$type": "collection", "parts": ["Light1"]}))
	_scritti(pack.path_join("aiuto.vbs"), "Sub Aiuto : Debug.Print \"aiuto\" : End Sub\n")
	_scritti(pack.path_join("script.vbs"), SCRIPT_VBS)
	return pack


## S2c2a2: cottura finta della forma vera (editor2d.json) per il pack principale: i valori che prima stavano nel
## pack (Light1 timer_interval 50).
func _crea_cottura() -> String:
	var cot := RADICE.path_join("cottura")
	DirAccess.make_dir_recursive_absolute(cot)
	_scritti(cot.path_join("editor2d.json"), JSON.stringify({
		"tavolo": {"proprieta": {"Name": "Tavolo1", "Width": 952.0, "Height": 2115.0}},
		"elementi": [
			{"nome": "Light1", "tipo": "luce", "proprieta": {
				"Name": "Light1", "TimerEnabled": false, "TimerInterval": 50}},
			{"nome": "Kicker1", "tipo": "kicker", "proprieta": {
				"Name": "Kicker1", "TimerEnabled": false, "TimerInterval": 100}},
			{"nome": "Trigger1", "tipo": "sensore", "proprieta": {
				"Name": "Trigger1", "TimerEnabled": false, "TimerInterval": 100}},
		],
	}))
	return cot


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


## 18/12: _script_definisce riconosce una dichiarazione vera (Sub/Function/Dim) e NON un uso dopo i due punti o nel
## commento sulla stessa riga del Dim (prima: GetBalls creduto dichiarato → funzione mancante → errori nei timer).
func _prova_definisce() -> void:
	var casi := [
		["Function GetBalls()\nEnd Function", true],
		["Sub getballs : End Sub", true],
		["Dim a, GetBalls", true],
		["dim str, b, AllBalls : allBalls = getballs", false],
		["Dim x ' qui si usa GetBalls", false],
		["x = GetBalls", false],
		["Dim GetBallsAltro", false],
	]
	for c in casi:
		_prova("definisce getballs: %s" % c[0].replace("\n", " / "), ScriptTavoloVPX._script_definisce(c[0], "getballs") == c[1])


# ------------------------------------------------------------------------------------------------- S3b: tipi COM
var _traccia_vista: Array = []


func _traccia_prova(_nome: String, _tipo: String, _membro: String, _modo: int, _args: Array, r: Array) -> void:
	_traccia_vista.append(r)


## S3b: lo script riceve i valori dei pezzi con lo STESSO tipo COM che l'IDL di VUPIICS dichiara (come VPX):
## float -> Single (VT_R4), long/int/OLE_COLOR -> Long (VT_I4), VARIANT_BOOL -> Boolean, BSTR -> String; VARIANT e
## double restano come oggi. Tabella generata da tools/genera_tipi_idl.py in motore_vpx/tipi_vpx.gd.
func _prova_tipi_com() -> void:
	var tabella: Dictionary = ScriptTavoloVPX.tipi_vpx()
	var conta_r4 := 0
	var totale := 0
	for t in tabella:
		for k in (tabella[t] as Dictionary):
			totale += 1
			if str((tabella[t] as Dictionary)[k]) == "r4":
				conta_r4 += 1
	print("TIPI COM: tipi pezzo %d, voci %d, di cui r4 %d" % [tabella.size(), totale, conta_r4])
	_prova("tipi COM: tabella dall'IDL con almeno 277 voci r4 (%d)" % conta_r4, conta_r4 >= 277, str(conta_r4))
	_prova("tipi COM: ball.velx r4, flipper.currentangle r4, timer.interval i4, ball.visible bool, ball.name str",
		str((tabella.get("ball", {}) as Dictionary).get("velx", "")) == "r4"
		and str((tabella.get("flipper", {}) as Dictionary).get("currentangle", "")) == "r4"
		and str((tabella.get("timer", {}) as Dictionary).get("interval", "")) == "i4"
		and str((tabella.get("ball", {}) as Dictionary).get("visible", "")) == "bool"
		and str((tabella.get("ball", {}) as Dictionary).get("name", "")) == "str", str(tabella.keys()))
	var pack := RADICE.path_join("pack_tipi")
	var cot := RADICE.path_join("cot_tipi")
	DirAccess.make_dir_recursive_absolute(pack.path_join("parts"))
	DirAccess.make_dir_recursive_absolute(cot)
	_scritti(pack.path_join("table.json"), JSON.stringify({"$type": "table", "name": "Tavolo1",
		"parts": ["Flipper1", "Ball1", "Light1", "Timer1", "Muro1", "Superficie1"]}))
	_scritti(pack.path_join("parts").path_join("Flipper1.json"), JSON.stringify({"$type": "flipper"}))
	_scritti(pack.path_join("parts").path_join("Ball1.json"), JSON.stringify({"$type": "ball"}))
	_scritti(pack.path_join("parts").path_join("Light1.json"), JSON.stringify({"$type": "light"}))
	_scritti(pack.path_join("parts").path_join("Timer1.json"), JSON.stringify({"$type": "timer"}))
	_scritti(pack.path_join("parts").path_join("Muro1.json"), JSON.stringify({"$type": "wall"}))
	_scritti(pack.path_join("parts").path_join("Superficie1.json"), JSON.stringify({"$type": "surface"}))
	_scritti(cot.path_join("editor2d.json"), JSON.stringify({
		"tavolo": {"proprieta": {"Name": "Tavolo1", "Width": 952.0, "Height": 2115.0}},
		"elementi": [
			{"nome": "Flipper1", "tipo": "paletta", "proprieta": {"Name": "Flipper1", "CurrentAngle": -45.2118683,
				"StartAngle": 120.0, "TimerEnabled": false, "TimerInterval": 100}},
			{"nome": "Ball1", "tipo": "pallina", "proprieta": {"Name": "PallaProva", "VelX": -45.2118683, "X": 25.0,
				"ID": 3, "Visible": true, "Color": 16777215}},
			{"nome": "Light1", "tipo": "luce", "proprieta": {"Name": "Light1", "X": 25.0}},
			{"nome": "Timer1", "tipo": "timer", "proprieta": {"Name": "Timer1", "Enabled": false, "Interval": 100}},
			{"nome": "Muro1", "tipo": "muro", "proprieta": {"Name": "Muro1", "Elasticity": 0.5}},
			{"nome": "Superficie1", "tipo": "muro", "proprieta": {"Name": "Superficie1", "Elasticity": 0.5}},
		],
	}))
	var script := """Option Explicit
Sub Tavolo1_Init
	Debug.Print "velx=" & TypeName(Ball1.VelX)
	Debug.Print "x=" & TypeName(Ball1.X)
	Debug.Print "id=" & TypeName(Ball1.ID)
	Debug.Print "vis=" & TypeName(Ball1.Visible)
	Debug.Print "name=" & TypeName(Ball1.Name)
	Debug.Print "color=" & TypeName(Ball1.Color)
	Debug.Print "angle=" & TypeName(Flipper1.CurrentAngle)
	Debug.Print "lightx=" & TypeName(Light1.X)
	Debug.Print "interval=" & TypeName(Timer1.Interval)
	Debug.Print "enabled=" & TypeName(Timer1.Enabled)
	Debug.Print "width=" & TypeName(Tavolo1.Width)
	Debug.Print "tabname=" & TypeName(Tavolo1.Name)
	Debug.Print "version=" & TypeName(Version)
	Debug.Print "build=" & TypeName(VPBuildVersion)
	Debug.Print "wall=" & TypeName(Muro1.Elasticity)
	Debug.Print "surface=" & TypeName(Superficie1.Elasticity)
	Debug.Print "quot=" & TypeName(42 / Ball1.VelX)
	Debug.Print "uguale=" & ((42 / Ball1.VelX) = (42 / CSng(-45.2118683)))
	Dim a, b
	a = CDbl(CSng(CSng(-16.0391121) * Abs(42 / Ball1.VelX)))
	b = CDbl(CSng(CSng(-16.0391121) * Abs(42 / CSng(-45.2118683))))
	Debug.Print "sing=" & (a = b)
	b = CDbl(CSng(CSng(-16.0391121) * Abs(42 / CDbl(-45.2118683))))
	Debug.Print "diverso=" & (a <> b)
	Flipper1.Strength = 25
	Debug.Print "scritto=" & TypeName(Flipper1.Strength)
End Sub
"""
	_scritti(pack.path_join("script.vbs"), script)
	var motore = ClassDB.instantiate("MotoreVPX")
	var st := ScriptTavoloVPX.new()
	var caricato: bool = st.carica(motore, pack, [], cot)
	_prova("tipi COM: carica() vero", caricato, str(st.rapporto()["errori"]))
	var avviato: bool = st.avvia()
	_prova("tipi COM: avvia() vero", avviato, str(st.rapporto()["errori"]))
	var r: Dictionary = st.rapporto()
	_prova("tipi COM: nessun errore", (r["errori"] as Array).is_empty()
		and int(r["errori_script"]) == 0, str(r["errori"]) + " " + str(r["errori_script"]))
	var atteso := ["velx=Single", "x=Single", "id=Long", "vis=Boolean", "name=String", "color=Long",
		"angle=Single", "lightx=Single", "interval=Long", "enabled=Boolean", "width=Single", "tabname=String",
		"version=Long", "build=Double", "wall=Single", "surface=Single", "quot=Single", "uguale=True",
		"sing=True", "diverso=True", "scritto=Single"]
	_prova("tipi COM: TypeName di ogni proprietà come l'IDL di VUPIICS", str(r["uscita"]) == str(atteso),
		str(r["uscita"]))
	# La traccia e _chiamata() continuano a vedere il valore semplice; il tipo COM lo mette _chiamata_ponte (il ponte).
	var parte := int(st._per_nome.get("ball1", -1))
	_traccia_vista.clear()
	st.traccia = Callable(self, "_traccia_prova")
	var semplice: Array = st._chiamata(parte, "VelX", 0, [])
	st.traccia = Callable()
	var ponte: Array = st._chiamata_ponte(parte, "VelX", 0, [])
	_prova("tipi COM: _chiamata() dà il valore semplice (-45.2118683)",
		semplice.size() == 2 and (semplice[1] is float) and absf(float(semplice[1]) + 45.2118683) < 1e-9,
		str(semplice))
	_prova("tipi COM: _chiamata_ponte() dà {\"r4\": -45.2118683}",
		ponte.size() == 2 and ponte[1] is Dictionary and absf(float((ponte[1] as Dictionary).get("r4", 0.0))
		+ 45.2118683) < 1e-9, str(ponte))
	_prova("tipi COM: la traccia vede il valore semplice (non il {\"r4\": …})",
		_traccia_vista.size() == 1 and _traccia_vista[0].size() == 2 and (_traccia_vista[0][1] is float),
		str(_traccia_vista))
