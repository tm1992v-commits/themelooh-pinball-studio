# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DEI SUONI DELLE REGOLE E DEL RAPPORTO DI COPERTURA DELLO SCRIPT (R13F, 12/12/2026).
## Gli script provati qui sono SCRITTI DA NOI apposta (If/ElseIf/Else, Select Case con numeri ripetuti, DMD con la voce
## nell'ultimo argomento, Sub chiamata da Sub, Select su RND): nessuno script di terzi entra nel progetto.
## Si provano: la lettura (quali voci, con quali condizioni, cosa resta muto e perché), il filtro dei doppioni con i suoni
## dei pezzi (`gia`), la VALUTAZIONE delle condizioni a partita in corso (luci, multiball, tilt, numero dei blocchi, RND),
## il far partire le voci (canale «Voci» con taglio, niente doppioni ravvicinati, file mancante dichiarato) e il rapporto
## di copertura (giocata / in parte / non giocata, con il motivo).
## Uso: godot --headless --path . res://tests/test_suoni_regole.tscn
extends Node

const SU := preload("res://addons/themelooh_pinball_studio/editor/suoni_regole_vpx.gd")
const RP := preload("res://addons/themelooh_pinball_studio/editor/rapporto_script_vpx.gd")

var ok := 0
var falliti := 0
var base := "user://prova_suoni_regole"
var desc_tiro := {}          # i dati letti con la variabile del tiro abilità dichiarata (prove R13F3)


func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)


# ================================================================ attrezzi: un pack finto con script e suoni
func _i16(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.append(n & 0xFF)
	b.append((n >> 8) & 0xFF)
	return b


func _i32(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.append(n & 0xFF)
	b.append((n >> 8) & 0xFF)
	b.append((n >> 16) & 0xFF)
	b.append((n >> 24) & 0xFF)
	return b


## Un WAV vero e proprio (1 canale, 16 bit, 22050 Hz, un decimo di secondo di silenzio): così `Audio.suona_voce` lo apre.
func _wav() -> PackedByteArray:
	var campioni := 2205
	var b := PackedByteArray()
	b.append_array("RIFF".to_ascii_buffer())
	b.append_array(_i32(36 + campioni * 2))
	b.append_array("WAVEfmt ".to_ascii_buffer())
	b.append_array(_i32(16))
	b.append_array(_i16(1))
	b.append_array(_i16(1))
	b.append_array(_i32(22050))
	b.append_array(_i32(44100))
	b.append_array(_i16(2))
	b.append_array(_i16(16))
	b.append_array("data".to_ascii_buffer())
	b.append_array(_i32(campioni * 2))
	for _i in campioni:
		b.append_array(_i16(0))
	return b


func _scrivi(percorso: String, dati: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(percorso.get_base_dir())
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f != null:
		f.store_buffer(dati)
		f.close()


## Il pack di prova: uno script con i costrutti che ci servono e i suoni che nomina.
func _prepara_pack() -> String:
	var pack := base
	DirAccess.make_dir_recursive_absolute(pack.path_join("sounds"))
	var w := _wav()
	for n in ["fx_uno", "fx_tre", "fx_quattro", "fx_cinque", "fx_sei", "fx_sette", "fx_aiuto", "fx_dentro", "vo_due"]:
		_scrivi(pack.path_join("sounds").path_join(n + ".wav"), w)
	# volume scritto da VPX nel .json accanto al suono (volume_offset in centesimi)
	_scrivi(pack.path_join("sounds").path_join("fx_cinque.json"),
		JSON.stringify({"volume_offset": -50}).to_utf8_buffer())
	var script := """Option Explicit
Dim Numero

Sub ProvaIf
    PlaySound "fx_uno"
    If light1.State = 1 Then
        DMD "_", "TESTO", "_", "vo_due"
        PlaySound "fx_tre"
    Else
        PlaySound "fx_quattro"
    End If
    Select Case Numero
        Case 1: PlaySound "fx_cinque"
        Case 2: PlaySound "fx_sei"
        Case 2: PlaySound "fx_sette"
    End Select
End Sub

Sub Aiuto
    PlaySound "fx_aiuto"
End Sub

Sub RegolaConAiuto
    Aiuto
    If light2.State = 2 Then PlaySound "fx_dentro"
End Sub

Sub A_Caso
    Dim tmp
    tmp = INT(RND * 2)
    Select Case tmp
        Case 0: PlaySound "fx_cinque"
        Case 1: PlaySound "fx_sei"
    End Select
End Sub

Sub Blocco_Hit
    PlaySound "fx_uno"
    If locklight.State = 1 Then
        Select Case BallsInLock(CurrentPlayer)
            Case 1: PlaySound "fx_cinque"
            Case 2: PlaySound "fx_sei"
            Case 3: PlaySound "fx_sette"
        End Select
    End If
End Sub

Sub MultiballEAltro
    PlaySound "fx_aiuto"
    If (bMultiballMode = TRUE) AND (Tilted = FALSE) Then PlaySound "fx_dentro"
End Sub

Sub Bumper1_Hit
    PlaySoundAtBall "fx_uno"
End Sub

Sub PremioDelTiro
    PlaySound "fx_sei"
End Sub

Sub BersaglioConTiro_Hit
    PlaySound "fx_uno"
    If bTiroPronto Then
        PremioDelTiro
        Exit Sub
    End If
    PlaySound "fx_tre"
End Sub

Sub DoppioFile
    PlaySound "fx_aiuto"
    Aiuto
End Sub

Sub RoutineMaiUsata
    PlaySound "fx_tre"
End Sub
"""
	_scrivi(pack.path_join("script.vbs"), script.to_utf8_buffer())
	return pack


func _luci_prova() -> Array:
	return [{"id": "L1", "vpx": "Light1"}, {"id": "L2", "vpx": "Light2"}, {"id": "LOCK", "vpx": "LockLight"}]


## I dati del tavolo come li salva l'importazione (suoni dei pezzi compresi: serve al filtro dei doppioni).
func _dati(pack: String, gia := {}) -> Dictionary:
	var r := SU.analizza(pack, _luci_prova(), 0.5, "bmultiballmode", "tilted", gia)
	var desc := {}
	if not r.is_empty():
		desc[SU.CHIAVE] = r
	return desc


## La voce di una Sub nei dati (come la legge il gioco: `desc["suoni_regole"]["sub"][nome]`).
func _voce(desc: Dictionary, sub: String) -> Dictionary:
	var r = desc.get(SU.CHIAVE, {})
	if not r is Dictionary:
		return {}
	var v = (r.get("sub", {}) as Dictionary).get(sub.to_lower(), {})
	return v if v is Dictionary else {}


func _voci(desc: Dictionary, sub: String) -> Array:
	return (_voce(desc, sub).get("voci", []) as Array)


func _file_voci(desc: Dictionary, sub: String) -> Array:
	var out: Array = []
	for e in _voci(desc, sub):
		out.append(str(e.get("file", "")))
	return out


## Il contesto di valutazione come lo prepara `SuoniRegole.suona` (senza audio: si provano solo le condizioni).
func _cx(desc: Dictionary, numero := -1, luci := {}, multiball := false, tilt := false, regole = null) -> Dictionary:
	var r: Dictionary = desc.get(SU.CHIAVE, {})
	return {"regole": regole, "numero": numero, "luci": luci, "multiball": multiball, "tilt": tilt,
		"flag_multiball": str(r.get("flag_multiball", "")), "flag_tilt": str(r.get("flag_tilt", "")),
		"flag_tiro": str(r.get("flag_tiro", "")),
		"mappa_luci": r.get("luci", {}), "clausole": r.get("clausole", []), "memo": {}}


## Le clausole di una voce (per file): [] se quella voce non c'è.
func _cond(desc: Dictionary, sub: String, file: String) -> Array:
	for e in _voci(desc, sub):
		if str(e.get("file", "")) == file:
			return e.get("cond", [])
	return []


class FintoTiro:
	var pronto := false
	var multiball := false
	var tavolo = null
	func tiro_abilita_prendibile() -> bool:
		return pronto
	func stato_luce_gioco(_id: String) -> int:
		return -1


class Finto:
	var multiball := false
	var tavolo = null
	var luci := {}
	func stato_luce_gioco(id: String) -> int:
		return int(luci.get(id, -1))


# ================================================================ 1) la lettura dello script
func _prove_lettura(desc: Dictionary) -> void:
	var v := _voci(desc, "provaif")
	_prova("R13F If/Else: il suono senza condizione c'è", _file_voci(desc, "provaif").has("fx_uno.wav"))
	_prova("R13F If/Else: la voce del DMD (ultimo argomento) è un suono", _file_voci(desc, "provaif").has("vo_due.wav"),
		str(_file_voci(desc, "provaif")))
	_prova("R13F If/Else: il suono del ramo «Then» c'è", _file_voci(desc, "provaif").has("fx_tre.wav"))
	_prova("R13F If/Else: il suono dell'«Else» c'è", _file_voci(desc, "provaif").has("fx_quattro.wav"))
	var cond_tre := _cond(desc, "provaif", "fx_tre.wav")
	var cond_quattro := _cond(desc, "provaif", "fx_quattro.wav")
	_prova("R13F If/Else: il ramo «Then» ha la sua condizione e l'«Else» la negazione della stessa",
		cond_tre.size() == 1 and cond_quattro.size() == 1, "%s / %s" % [str(cond_tre), str(cond_quattro)])
	var c_tre: Dictionary = ((desc[SU.CHIAVE] as Dictionary)["clausole"] as Array)[int(cond_tre[0])]
	_prova("R13F If/Else: la condizione è «light1.State = 1» sul nostro id L1",
		str(c_tre.get("tipo", "")) == "espr" and bool(c_tre.get("vero", false)), str(c_tre))
	_prova("R13F Select Case: i tre casi numerici ci sono",
		_file_voci(desc, "provaif").has("fx_cinque.wav") and _file_voci(desc, "provaif").has("fx_sei.wav")
		and _file_voci(desc, "provaif").has("fx_sette.wav"))
	var c_sei := _cond(desc, "provaif", "fx_sei.wav")
	var c_sette := _cond(desc, "provaif", "fx_sette.wav")
	var ultimo_sei: Dictionary = ((desc[SU.CHIAVE] as Dictionary)["clausole"] as Array)[int(c_sei[c_sei.size() - 1])]
	var ultimo_sette: Dictionary = ((desc[SU.CHIAVE] as Dictionary)["clausole"] as Array)[int(c_sette[c_sette.size() - 1])]
	_prova("R13F Select Case: il primo «Case 2» suona, il secondo (ripetuto) no",
		bool(ultimo_sei.get("primo", false)) and not bool(ultimo_sette.get("primo", true)),
		"%s / %s" % [str(ultimo_sei), str(ultimo_sette)])
	_prova("R13F volume: il .json accanto al suono dà il guadagno (0,5 tavolo × (1 − 0,50))",
		_guadagno(desc, "provaif", "fx_cinque.wav") > 0.24 and _guadagno(desc, "provaif", "fx_cinque.wav") < 0.26,
		str(_guadagno(desc, "provaif", "fx_cinque.wav")))
	# Sub chiamata da Sub: i suoni della Sub d'aiuto entrano nella chiamante
	_prova("R13F Sub chiamata da Sub: il suono dell'aiuto entra nella Sub chiamante",
		_file_voci(desc, "regolaconaiuto").has("fx_aiuto.wav"))
	_prova("R13F Sub chiamata da Sub: il suono dentro un If resta condizionato",
		_cond(desc, "regolaconaiuto", "fx_dentro.wav").size() == 1)
	_prova("R13F Sub chiamata da Sub: l'elenco degli aiuti è scritto", (_voce(desc, "regolaconaiuto").get("aiuti", []) as Array).has("aiuto"))
	# il filtro dei doppioni: quello che il pezzo suona già non si ripete
	var gia := {"bumper1": {"bumper": {"da": "bumper1_hit", "suoni": [{"file": "fx_uno.wav", "gain": 1.0}]}}}
	var con_gia := _dati(base, gia)
	_prova("R13F niente doppioni: il file che il pezzo suona già si scarta",
		not _file_voci(con_gia, "bumper1_hit").has("fx_uno.wav") and (_voce(con_gia, "bumper1_hit").get("gia", []) as Array).has("fx_uno.wav"),
		str(_voce(con_gia, "bumper1_hit")))
	# R13F3: un suono DENTRO una Sub chiamata da un `If` che il gioco non sa leggere NON suona e si dichiara (era il
	# difetto della fanfara: diventava incondizionata)
	_prova("R13F3 If non leggibile: il suono della Sub chiamata NON diventa incondizionato",
		not _file_voci(desc, "bersagliocontiro_hit").has("fx_sei.wav"), str(_file_voci(desc, "bersagliocontiro_hit")))
	_prova("R13F3 If non leggibile: la voce muta è DICHIARATA con la riga e il motivo",
		(_voce(desc, "bersagliocontiro_hit").get("non_lette", []) as Array).size() > 0
		and " ".join(PackedStringArray((_voce(desc, "bersagliocontiro_hit").get("non_lette", []) as Array))).contains("fx_sei"))
	_prova("R13F3 If non leggibile: il resto della Sub (i suoni senza condizione) resta",
		_file_voci(desc, "bersagliocontiro_hit").has("fx_uno.wav") and _file_voci(desc, "bersagliocontiro_hit").has("fx_tre.wav"))
	# R13F3: se la variabile è uno stato che il nostro gioco conosce (qui la passiamo come «flag del tiro abilità»), la
	# condizione si sa valutare: il suono si lega a quello stato e suona solo quando è vero
	var r_tiro := SU.analizza(base, _luci_prova(), 0.5, "bmultiballmode", "tilted", {}, "btiropronto")
	desc_tiro = {SU.CHIAVE: r_tiro}
	_prova("R13F3 flag del tiro abilità: la Sub chiamata dentro `If bTiroPronto` ora ha il suono con la condizione",
		_file_voci(desc_tiro, "bersagliocontiro_hit").has("fx_sei.wav"))
	var c_tiro := _cond(desc_tiro, "bersagliocontiro_hit", "fx_sei.wav")
	_prova("R13F3 flag del tiro abilità: la condizione è quella variabile", c_tiro.size() == 1)
	# il Select su un numero che decide il gioco (i blocchi)
	var c_blocco := _cond(desc, "blocco_hit", "fx_sei.wav")
	_prova("R13F blocco: i suoni del «Select Case» portano il numero del caso", c_blocco.size() == 2, str(c_blocco))


func _guadagno(desc: Dictionary, sub: String, file: String) -> float:
	for e in _voci(desc, sub):
		if str(e.get("file", "")) == file:
			return float(e.get("gain", 0.0))
	return -1.0


# ================================================================ 2) il valutare le condizioni a partita in corso
func _prove_valutazione(desc: Dictionary) -> void:
	var c_tre := _cond(desc, "provaif", "fx_tre.wav")
	var c_quattro := _cond(desc, "provaif", "fx_quattro.wav")
	_prova("R13F condizione: luce accesa → il ramo «Then» vale",
		SuoniRegole._vale(c_tre, _cx(desc, -1, {"L1": 1})))
	_prova("R13F condizione: luce spenta → il ramo «Then» non vale",
		not SuoniRegole._vale(c_tre, _cx(desc, -1, {"L1": 0})))
	_prova("R13F condizione: luce spenta → vale l'«Else»",
		SuoniRegole._vale(c_quattro, _cx(desc, -1, {"L1": 0})))
	_prova("R13F condizione: luce accesa → l'«Else» non vale",
		not SuoniRegole._vale(c_quattro, _cx(desc, -1, {"L1": 1})))
	# la luce che il gioco non conosce: la condizione non si sa, il suono NON parte
	var finto := Finto.new()
	finto.luci = {"L1": -1}
	_prova("R13F condizione: luce di cui il gioco non sa lo stato → non suona (mai a caso)",
		not SuoniRegole._vale(c_tre, _cx(desc, -1, {}, false, false, finto)))
	# il numero dei blocchi: Case 1/2/3
	var c_cinque := _cond(desc, "blocco_hit", "fx_cinque.wav")
	var c_sei := _cond(desc, "blocco_hit", "fx_sei.wav")
	_prova("R13F blocco: con 2 palline bloccate suona il caso 2 (e non il caso 1)",
		SuoniRegole._vale(c_sei, _cx(desc, 2, {"LOCK": 1})) and not SuoniRegole._vale(c_cinque, _cx(desc, 2, {"LOCK": 1})))
	_prova("R13F blocco: con 1 pallina bloccata suona il caso 1", SuoniRegole._vale(c_cinque, _cx(desc, 1, {"LOCK": 1})))
	_prova("R13F blocco: se la luce del blocco è spenta non suona niente",
		not SuoniRegole._vale(c_sei, _cx(desc, 2, {"LOCK": 0})))
	# multiball e tilt (le due variabili del tavolo che il nostro gioco sa leggere)
	var c_mb := _cond(desc, "multiballealtro", "fx_dentro.wav")
	_prova("R13F multiball: la voce suona quando il gioco è in multiball e non in tilt",
		SuoniRegole._vale(c_mb, _cx(desc, -1, {}, true, false)))
	_prova("R13F multiball: in tilt non suona", not SuoniRegole._vale(c_mb, _cx(desc, -1, {}, true, true)))
	_prova("R13F multiball: fuori dal multiball non suona", not SuoniRegole._vale(c_mb, _cx(desc, -1, {}, false, false)))
	# R13F3: la condizione «tiro abilità aperto» si valuta con lo stato che il gioco conosce
	var c_tiro2 := _cond(desc_tiro, "bersagliocontiro_hit", "fx_sei.wav")
	var fino := FintoTiro.new()
	fino.pronto = false
	_prova("R13F3 flag del tiro abilità: col tiro CHIUSO il suono non parte",
		not SuoniRegole._vale(c_tiro2, _cx(desc_tiro, -1, {}, false, false, fino)))
	fino.pronto = true
	_prova("R13F3 flag del tiro abilità: col tiro APERTO il suono parte",
		SuoniRegole._vale(c_tiro2, _cx(desc_tiro, -1, {}, false, false, fino)))
	# Select su RND: si tira il dado una volta sola, e vince UN caso (nello script è il primo che corrisponde)
	var c_rand0 := _cond(desc, "a_caso", "fx_cinque.wav")
	var c_rand1 := _cond(desc, "a_caso", "fx_sei.wav")
	var quanti := [0, 0, 0]        # [solo il caso 0, solo il caso 1, nessuno/entrambi]
	for _i in 40:
		var cx := _cx(desc)
		var a := SuoniRegole._vale(c_rand0, cx)
		var b := SuoniRegole._vale(c_rand1, cx)
		if a and not b:
			quanti[0] += 1
		elif b and not a:
			quanti[1] += 1
		else:
			quanti[2] += 1
	_prova("R13F Select su RND: vince sempre uno e un solo caso (come il dado dello script)",
		int(quanti[2]) == 0 and int(quanti[0]) > 0 and int(quanti[1]) > 0, str(quanti))


# ================================================================ 3) il far partire le voci (audio vero)
func _prove_riproduzione(desc: Dictionary) -> void:
	SuoniRegole.cartella = base.path_join("sounds")
	SuoniRegole.azzera()
	var finto := Finto.new()
	var n := SuoniRegole.suona(finto, desc, "provaif", {"numero": 1, "luci": {"L1": 1}, "causa": "prova"})
	# senza condizione: fx_uno; ramo Then: vo_due + fx_tre; Select Case 1: fx_cinque (il primo «Case 2» non vale col numero 1)
	_prova("R13F riproduzione: partono i suoni del ramo giusto (4 voci)", n == 4, "partite=%d" % n)
	_prova("R13F riproduzione: il contatore dice 4 voci partite", SuoniRegole.partiti == 4, str(SuoniRegole.partiti))
	_prova("R13F riproduzione: nessun file mancante", SuoniRegole.mancanti == 0, str(SuoniRegole.mancanti))
	_prova("R13F riproduzione: l'ultima voce è quella del Select Case 1", Audio.voce_in_corso().ends_with("fx_cinque.wav"),
		Audio.voce_in_corso())
	# niente doppioni ravvicinati: la stessa voce non si ripete subito
	var n2 := SuoniRegole.suona(finto, desc, "provaif", {"numero": 1, "luci": {"L1": 1}, "causa": "prova"})
	_prova("R13F riproduzione: la stessa voce non si ripete subito (niente doppioni)", n2 == 0, "partite=%d" % n2)
	# un file che non c'è: dichiarato, non suonato
	SuoniRegole.azzera()
	var desc2 := desc.duplicate(true)
	for e in (_voce(desc2, "provaif").get("voci", []) as Array):
		e["file"] = "non_esiste.wav"
	var n3 := SuoniRegole.suona(finto, desc2, "provaif", {"numero": 1, "luci": {"L1": 1}})
	_prova("R13F riproduzione: file mancante → niente suono e ogni voce mancante è contata",
		n3 == 0 and SuoniRegole.mancanti == 4, "partite=%d mancanti=%d" % [n3, SuoniRegole.mancanti])
	# una voce alla volta: la nuova taglia la precedente (lo script non ha coda)
	var voce_prima := Audio.voce_in_corso()
	SuoniRegole.azzera()
	SuoniRegole.suona(finto, desc, "regolaconaiuto", {"luci": {"L2": 2}, "causa": "prova"})
	_prova("R13F sovrapposizione: una voce alla volta (la nuova taglia quella in corso)",
		voce_prima != Audio.voce_in_corso() and Audio.voce_in_corso() != "", "%s → %s" % [voce_prima, Audio.voce_in_corso()])
	# R13F2: UN EVENTO SUONA UNA VOLTA SOLA PER FILE (la Sub chiamante e quella chiamata non si sommano)
	SuoniRegole.azzera()
	var n4 := SuoniRegole.suona(finto, desc, "doppiofile", {"causa": "prova"})
	_prova("R13F2 niente suoni doppi: lo stesso file chiesto da due Sub dello stesso evento suona una volta",
		n4 == 1 and SuoniRegole.partiti == 1, "partite=%d" % n4)
	_prova("R13F riproduzione: la riga di registro ha Sub e file",
		SuoniRegole.riga_log("provaif", "suoni/fx_uno.wav", 12, "prova", false).contains("sub=provaif")
		and SuoniRegole.riga_log("provaif", "suoni/fx_uno.wav", 12, "prova", false).contains("file=fx_uno.wav"))


# ================================================================ 4) il rapporto di copertura
func _prove_rapporto(desc: Dictionary) -> void:
	var tavolo := desc.duplicate(true)
	# una regola importata che nomina «provaif» (come fanno i dati veri: regole_vpx.multiball.blocco.sub)
	tavolo["regole_vpx"] = {"multiball": {"blocco": {"sub": "ProvaIf", "luce": "L1"}}}
	tavolo["bumper"] = [{"id": "bumper1", "vpx": "Bumper1", "lista": "bumper"}]
	tavolo["inserti"] = [{"id": "L1", "vpx": "Light1"}, {"id": "L2", "vpx": "Light2"}]
	var r := RP.analizza(base, tavolo)
	tavolo[RP.CHIAVE] = r          # come fa l'importazione: il rapporto finisce nel tavolo
	_prova("R13F rapporto: si legge (una voce per Sub)", not (r.get("sub", {}) as Dictionary).is_empty())
	var subs: Dictionary = r.get("sub", {})
	_prova("R13F rapporto: la Sub che una regola importata nomina è «giocata»",
		str((subs.get("provaif", {}) as Dictionary).get("stato", "")) == "giocata", str(subs.get("provaif", {})))
	_prova("R13F rapporto: la Sub di un evento di un pezzo è «in parte» (il corpo non si esegue)",
		str((subs.get("bumper1_hit", {}) as Dictionary).get("stato", "")) == "in_parte", str(subs.get("bumper1_hit", {})))
	_prova("R13F rapporto: una Sub che nessuno usa è «non giocata» col motivo",
		str((subs.get("routinemaiusata", {}) as Dictionary).get("stato", "")) == "non_giocata"
		and str((subs.get("routinemaiusata", {}) as Dictionary).get("motivo", "")).length() > 10,
		str(subs.get("routinemaiusata", {})))
	var chi: Array = (subs.get("aiuto", {}) as Dictionary).get("chiamata_da", [])
	_prova("R13F rapporto: chi chiama una Sub d'aiuto è scritto", chi.size() > 0 and " ".join(PackedStringArray(chi)).contains("regolaconaiuto"),
		str(chi))
	var contiene: Dictionary = (subs.get("provaif", {}) as Dictionary).get("contiene", {})
	_prova("R13F rapporto: cosa contiene (suoni e DMD contati)",
		int(contiene.get("suoni", 0)) >= 4 and int(contiene.get("dmd", 0)) >= 1, str(contiene))
	var righe := RP.righe(tavolo, "giocata")
	_prova("R13F rapporto: le righe stampabili hanno nome, stato e motivo",
		not righe.is_empty() and str(righe[0]).begins_with("SCRIPT_SUB") and str(righe[0]).contains("stato=giocata"))
	_prova("R13F rapporto: la riga del diario dice i numeri",
		RP.riassunto(tavolo).contains("giocate") and RP.riassunto(tavolo).contains("non giocate"))


func _ready() -> void:
	print("================================================================")
	print("PROVE SUONI DELLE REGOLE E RAPPORTO DI COPERTURA (R13F)")
	var pack := _prepara_pack()
	var desc := _dati(pack)
	if (desc.get(SU.CHIAVE, {}) as Dictionary).is_empty():
		_prova("R13F la lettura dello script funziona", false, "nessun dato: lo script di prova non è stato letto")
	else:
		_prove_lettura(desc)
		_prove_valutazione(desc)
		_prove_riproduzione(desc)
		_prove_rapporto(desc)
	print("==== SUONIREGOLE: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)
