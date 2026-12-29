# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA CL1: classifica di 11 posti con nomi fino a 10 caratteri, file JSON, scelta del nome.
extends Node

const CARTELLA := "user://prova_classifica"
const CARTELLA_PROG := "user://prova_classifica_progetto"

var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _pulisci_cartella() -> void:
	var abs := ProjectSettings.globalize_path(CARTELLA)
	if DirAccess.dir_exists_absolute(abs):
		var d := DirAccess.open(abs)
		if d != null:
			for f in d.get_files():
				d.remove(f)
		DirAccess.remove_absolute(abs)

func _voci_e_posti() -> void:
	var cl := ClassificaTavolo.new("prova_vuota", false)
	_prova("A1 11 posti vuoti", ClassificaTavolo.POSTI == 11 and cl.voci.size() == 11 and cl.voci[0] == ["---", 0, "", false, "", 0] and cl.voci[10] == ["---", 0, "", false, "", 0], str(cl.voci[0]))
	_prova("A2 punti <= 0 fuori", cl.posizione(0) == -1 and cl.posizione(-5) == -1 and cl.posizione(1) == 0)
	for i in 11:
		cl.inserisci("P%d" % (i + 1), 1000 * (i + 1))
	_prova("A3 undici voci piene in ordine", cl.voci.size() == 11 and cl.voci[0][1] == 11000 and cl.voci[10][1] == 1000)
	var posto := cl.inserisci("TOP", 25000)
	_prova("A4 il 12° punteggio entra primo e spinge fuori l'ultimo", posto == 0 and cl.voci[0][0] == "TOP" and cl.voci[0][2].length() == 10 and cl.voci[10][1] == 2000 and cl.voci.size() == 11, "posto=%d ultima=%s" % [posto, str(cl.voci[10])])
	_prova("A5 il punteggio più basso resta fuori", cl.inserisci("PICCOLO", 500) == -1 and cl.voci.size() == 11)
	_prova("A6 testo con 11 voci piene: 11 righe", cl.testo().split("\n").size() == 11)
	var pa := ClassificaTavolo.new("prova_pari", false)
	pa.inserisci("AAA", 5000)
	pa.inserisci("BBB", 5000)
	_prova("A7 parità: il vecchio resta sopra", pa.voci[0][0] == "AAA" and pa.voci[1][0] == "BBB" and pa.posizione(5000) == 2, "%s %s" % [pa.voci[0][0], pa.voci[1][0]])
	var pr := pa.primi(3)
	_prova("A8 primi(3)", pr.size() == 3 and pr[0] == ["AAA", 5000] and pr[2] == ["---", 0], str(pr))
	var righe := pa.testo().split("\n")
	_prova("A9 testo minimo 10 righe, nome allargato", righe.size() == 10 and righe[0].begins_with(" 1.  AAA") and righe[9].begins_with("10.  ---"), righe[0])

func _nomi() -> void:
	_prova("B1 pulisci_nome mette maiuscolo", ClassificaTavolo.pulisci_nome("abc") == "ABC")
	_prova("B2 pulisci_nome toglie accenti", ClassificaTavolo.pulisci_nome("più") == "PI" and ClassificaTavolo.pulisci_nome("è") == "---", ClassificaTavolo.pulisci_nome("più"))
	_prova("B3 pulisci_nome toglie virgolette e apostrofi", ClassificaTavolo.pulisci_nome("\"l'aquila\"") == "LAQUILA", ClassificaTavolo.pulisci_nome("\"l'aquila\""))
	_prova("B4 pulisci_nome senza spazi in testa e in fondo", ClassificaTavolo.pulisci_nome("  ciao  ") == "CIAO" and ClassificaTavolo.pulisci_nome("   ") == "---")
	_prova("B5 nome da 10 intero e taglio a 10", ClassificaTavolo.pulisci_nome("0123456789") == "0123456789" and ClassificaTavolo.pulisci_nome("ABCDEFGHIJKLMN") == "ABCDEFGHIJ", ClassificaTavolo.pulisci_nome("ABCDEFGHIJKLMN"))
	var cl := ClassificaTavolo.new("prova_nomi", false)
	cl.inserisci("abcdefghijklmno", 900)
	_prova("B6 inserisci pulisce e taglia a 10", cl.voci[0][0] == "ABCDEFGHIJ" and cl.voci[0][1] == 900, str(cl.voci[0]))

func _disco() -> void:
	var percorso := CARTELLA.path_join("salva_prova.json")
	var cl := ClassificaTavolo.new("salva_prova", true, "Tavolo Prova")
	cl.inserisci("ABC", 5000)
	cl.inserisci("XYZ", 9000)
	_prova("C1 JSON scritto nella cartella di prova", FileAccess.file_exists(percorso))
	var dati = JSON.parse_string(FileAccess.get_file_as_string(percorso))
	_prova("C2 JSON leggibile da un altro programma", dati is Dictionary and int(dati.get("versione", 0)) == 1
		and str(dati.get("id", "")) == "salva_prova" and str(dati.get("titolo", "")) == "Tavolo Prova"
		and dati.get("voci", null) is Array and dati["voci"].size() == 11
		and str(dati["voci"][0]["nome"]) == "XYZ" and int(dati["voci"][0]["punti"]) == 9000
		and str(dati["voci"][0]["data"]).length() == 10 and bool(dati["voci"][0]["predefinita"]) == false, str(dati).substr(0, 80))
	var c2 := ClassificaTavolo.new("salva_prova", true, "Tavolo Prova")
	_prova("C3 rilettura da disco", c2.voci[0][0] == "XYZ" and c2.voci[0][1] == 9000 and c2.voci[1][0] == "ABC" and c2.voci[1][1] == 5000 and c2.voci[2][1] == 0 and c2.voci.size() == 11, str(c2.voci[0]))
	var cs := ClassificaTavolo.new("non_salva", false)
	cs.inserisci("AAA", 100)
	_prova("C4 salva=false non crea file", not FileAccess.file_exists(CARTELLA.path_join("non_salva.json")))
	var c3 := ClassificaTavolo.new("salva_prova", false)
	_prova("C5 salva=false non legge il disco", c3.voci[0][0] == "---" and c3.voci[0][1] == 0, str(c3.voci[0]))

func _rotta_e_bak() -> void:
	var cl := ClassificaTavolo.new("bak_prova", true)
	cl.inserisci("AAA", 1000)
	cl.inserisci("ZZZ", 9000)
	var percorso := CARTELLA.path_join("bak_prova.json")
	_prova("D1 .bak creato", FileAccess.file_exists(percorso + ".bak"))
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	f.store_string("{ questo non è json")
	f.close()
	var c2 := ClassificaTavolo.new("bak_prova", true)
	_prova("D2 JSON rotto -> usa .bak", c2.voci[0][0] == "AAA" and c2.voci[0][1] == 1000 and c2.voci[1][1] == 0, str(c2.voci[0]))
	var f2 := FileAccess.open(percorso + ".bak", FileAccess.WRITE)
	f2.store_string("rotto")
	f2.close()
	var c3 := ClassificaTavolo.new("bak_prova", true)
	_prova("D3 rotto anche .bak -> resta vuota", c3.voci.size() == 11 and c3.voci[0][0] == "---" and c3.posizione(100) == 0)

func _vecchio_cfg() -> void:
	var vecchio := "user://classifica_prova_vecchia.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("classifica", "voci", [["OLD", 7000], ["AAA", 3000], ["BBB", 1000], ["---", 0], ["---", 0], ["---", 0], ["---", 0], ["---", 0], ["---", 0], ["---", 0]])
	cfg.save(vecchio)
	var json := CARTELLA.path_join("prova_vecchia.json")
	_prova("E0 il JSON non esiste ancora", not FileAccess.file_exists(json))
	var cl := ClassificaTavolo.new("prova vecchia", true)
	_prova("E1 import del vecchio .cfg", cl.id == "prova_vecchia" and cl.voci[0][0] == "OLD" and cl.voci[0][1] == 7000 and cl.voci[1][0] == "AAA" and cl.voci[2][0] == "BBB" and cl.voci[3][1] == 0 and cl.voci.size() == 11, "%s %s" % [cl.id, str(cl.voci[0])])
	_prova("E2 import salvato in JSON", FileAccess.file_exists(json))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(vecchio))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(json))
	_prova("E3 file di prova cancellati", not FileAccess.file_exists(vecchio) and not FileAccess.file_exists(json))
	# CL7: il vecchio .cfg si importa anche quando il tavolo ha un codice
	cfg.save(vecchio)
	var cod := ClassificaTavolo.codice_casuale()
	var cl2 := ClassificaTavolo.new("prova vecchia", true, "", cod)
	var json_cod := CARTELLA.path_join(cod + ".json")
	_prova("E4 .cfg vecchio importato anche con il codice", cl2.id == cod and cl2.voci[0][0] == "OLD" and cl2.voci[0][1] == 7000 and FileAccess.file_exists(json_cod), cl2.id)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(vecchio))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(json_cod))

func _predefinite() -> void:
	var cl := ClassificaTavolo.new("predef_prova", false)
	cl.importa_predefinite([["mario", 5000], ["LUCA", 8000], ["vuoto", 0]])
	_prova("F1 predefinite ordinate, predefinita=true, data vuota, senza codice", cl.voci[0] == ["LUCA", 8000, "", true, "", 0] and cl.voci[1] == ["MARIO", 5000, "", true, "", 0] and cl.voci[2][1] == 0, str(cl.voci[0]))
	cl.importa_predefinite([["NOPE", 99999]])
	var nomi: Array = []
	for v in cl.voci:
		nomi.append(v[0])
	_prova("F2 predefinite solo su classifica vuota", not nomi.has("NOPE") and cl.voci[0][0] == "LUCA")

## CL7: codice fisso del tavolo, versione delle regole, codice unico di ogni punteggio.
func _codici() -> void:
	var c := ClassificaTavolo.codice_casuale()
	_prova("I1 codice_casuale: 16 cifre hex valide", ClassificaTavolo.codice_valido(c) and c.length() == 16, c)
	_prova("I2 codice_valido rifiuta vuoto, corto, maiuscolo, altro", not ClassificaTavolo.codice_valido("") and not ClassificaTavolo.codice_valido("abc") and not ClassificaTavolo.codice_valido("0123456789ABCDEF") and not ClassificaTavolo.codice_valido("0123456789abcdeg"))
	var cod := "0123456789abcdef"
	var alt := "fedcba9876543210"
	var cl := ClassificaTavolo.new("nome_tavolo", false, "", cod, 3)
	_prova("I3 id = codice se valido, nome_vecchio = nome, versione regole", cl.id == cod and cl.file.ends_with(cod + ".json") and cl.nome_vecchio == "nome_tavolo" and cl.versione_regole == 3, cl.id)
	var cn := ClassificaTavolo.new("nome tavolo", false, "", "non_valido")
	_prova("I4 id = nome se codice vuoto o non valido", cn.id == "nome_tavolo" and ClassificaTavolo.new("nome tavolo", false, "", "").id == "nome_tavolo", cn.id)
	_prova("I5 versione regole minimo 1", ClassificaTavolo.new("nome", false, "", "", 0).versione_regole == 1 and ClassificaTavolo.new("nome", false, "", "", -4).versione_regole == 1)
	var a := ClassificaTavolo.new("stesso_nome", true, "", cod, 3)
	a.inserisci("AAA", 4000)
	var b := ClassificaTavolo.new("stesso_nome", true, "", alt)
	b.inserisci("BBB", 5000)
	_prova("I6 stesso nome e codici diversi -> file diversi", a.file != b.file and FileAccess.file_exists(a.file) and FileAccess.file_exists(b.file) and a.voci[0][0] == "AAA" and b.voci[0][0] == "BBB", "%s %s" % [a.file, b.file])
	var dati = JSON.parse_string(FileAccess.get_file_as_string(a.file))
	_prova("I10 JSON: regole in testa, codice e regole in ogni voce", dati is Dictionary and int(dati.get("regole", 0)) == 3 and ClassificaTavolo.codice_valido(str(dati["voci"][0].get("codice", ""))) and int(dati["voci"][0].get("regole", -1)) == 3 and str(dati["voci"][1].get("codice", "x")) == "" and int(dati["voci"][1].get("regole", -1)) == 0, str(dati).substr(0, 120))
	var rinom := ClassificaTavolo.new("nome_nuovo", true, "", cod, 3)
	_prova("I7 stesso codice e nome cambiato -> stesso file, punteggi ancora li'", rinom.file == a.file and rinom.voci[0][0] == "AAA" and rinom.voci[0][1] == 4000, rinom.file)
	var v0 := str(rinom.voci[0][4])
	rinom.inserisci("CCC", 3000)
	var v1 := str(rinom.voci[1][4])
	_prova("I8 inserimento: codice valido e diverso, regole del tavolo", ClassificaTavolo.codice_valido(v0) and ClassificaTavolo.codice_valido(v1) and v0 != v1 and int(rinom.voci[0][5]) == 3, "%s %s" % [v0, v1])
	var rileggi := ClassificaTavolo.new("nome_nuovo", true, "", cod, 3)
	_prova("I9 codici e regole restano uguali dopo la rilettura da disco", str(rileggi.voci[0][4]) == v0 and str(rileggi.voci[1][4]) == v1 and int(rileggi.voci[1][5]) == 3, str(rileggi.voci[0]))
	var senza := CARTELLA.path_join("senza_campi.json")
	var f := FileAccess.open(senza, FileAccess.WRITE)
	f.store_string(JSON.stringify({"versione": 1, "id": "senza_campi", "titolo": "Vecchio", "voci": [{"nome": "ZZZ", "punti": 8000, "data": "2026-01-01", "predefinita": false}]}))
	f.close()
	var sc := ClassificaTavolo.new("senza_campi", true)
	_prova("I11 file senza i campi nuovi si legge", sc.voci[0][0] == "ZZZ" and sc.voci[0][1] == 8000 and str(sc.voci[0][4]) == "" and int(sc.voci[0][5]) == 0 and sc.voci[1][0] == "---", str(sc.voci[0]))

## CL7: ProgettoEditor da' un codice a ogni tavolo nuovo e lo tiene risalvando.
func _pulisci_prog() -> void:
	var abs_proj := ProjectSettings.globalize_path(CARTELLA_PROG.path_join("tavolo_prova.pinproj"))
	if DirAccess.dir_exists_absolute(abs_proj):
		var d := DirAccess.open(abs_proj)
		if d != null:
			for f in d.get_files():
				d.remove(f)
		DirAccess.remove_absolute(abs_proj)
	var abs := ProjectSettings.globalize_path(CARTELLA_PROG)
	if DirAccess.dir_exists_absolute(abs):
		DirAccess.remove_absolute(abs)

func _progetto() -> void:
	_pulisci_prog()
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova Codice"})
	var c1 := str(p.desc.get("codice_tavolo", ""))
	_prova("J1 nuovo: codice valido e versione regole 1", ClassificaTavolo.codice_valido(c1) and int(p.desc.get("versione_regole", 0)) == 1, c1)
	var q := ProgettoEditor.new()
	q.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova Codice"})
	var c2 := str(q.desc.get("codice_tavolo", ""))
	_prova("J2 due nuovi: codici diversi", ClassificaTavolo.codice_valido(c2) and c1 != c2, "%s %s" % [c1, c2])
	var dir := CARTELLA_PROG.path_join("tavolo_prova.pinproj")
	p.esegui({"comando": "salva", "cartella": dir})
	var su_disco := str(FileTavolo.leggi(dir.path_join("tavolo.tavolo")).get("codice_tavolo", ""))
	_prova("J3 salva: il tavolo sul disco ha il codice", su_disco == c1, su_disco)
	p.desc.erase("codice_tavolo")
	p.esegui({"comando": "salva", "cartella": dir})
	var ripreso := str(p.desc.get("codice_tavolo", ""))
	_prova("J4 salva senza codice nella stessa cartella -> stesso codice", ripreso == c1 and str(FileTavolo.leggi(dir.path_join("tavolo.tavolo")).get("codice_tavolo", "")) == c1, ripreso)
	p.esegui({"comando": "identita", "nuovo_codice": true})
	var c3 := str(p.desc.get("codice_tavolo", ""))
	_prova("J5 identita nuovo_codice lo cambia", ClassificaTavolo.codice_valido(c3) and c3 != c1, c3)
	p.esegui({"comando": "identita", "versione_regole": 2})
	_prova("J6 identita versione_regole la imposta", int(p.desc.get("versione_regole", 0)) == 2)
	p.esegui({"comando": "identita", "versione_regole": 0})
	_prova("J7 identita versione_regole minimo 1", int(p.desc.get("versione_regole", 0)) == 1)
	_pulisci_prog()

func _scrittura_nome() -> void:
	var s := ScritturaNome.new(5000, 3)
	_prova("G1 punti e posto", s.punti == 5000 and s.posto == 3 and s.nome == "" and not s.finita)
	var t := s.tasti()
	_prova("G2 nome vuoto: LETTERE senza spazio + FINE", t.size() == 39 and not t.has(" ") and t[0] == "A" and t[t.size() - 1] == ScritturaNome.FINE and not t.has(ScritturaNome.CANCELLA), str(t.size()))
	_prova("G3 vicini circolari", s.vicini(1) == [ScritturaNome.FINE, "A", "B"], str(s.vicini(1)))
	s.cambia(-1)
	_prova("G4 da A, un colpo di sinistra = FINE", s.scelto() == ScritturaNome.FINE)
	_prova("G5 nome vuoto -> GIOCATORE, FINE chiude", s.conferma() and s.finita and s.nome_finale() == "GIOCATORE")
	s.cambia(1)
	_prova("G6 finita: cambia non muove e conferma è falso", not s.conferma() and s.scelto() == ScritturaNome.FINE and s.finita)
	var w := ScritturaNome.new(7000, 0)
	for c in ["T", "P", "S"]:
		for k in 60:
			if w.scelto() == c:
				break
			w.cambia(1)
		w.conferma()
	_prova("G7 nome TPS scritto", w.nome == "TPS" and w.scelto() == "A", "%s [%s]" % [w.nome, w.scelto()])
	var con_cancella: Array = w.tasti()
	_prova("G8 con nome: LETTERE + CANCELLA + FINE", con_cancella.size() == 41 and con_cancella.has(" ") and con_cancella[39] == ScritturaNome.CANCELLA and con_cancella[40] == ScritturaNome.FINE, str(con_cancella.size()))
	for k in 60:
		if w.scelto() == ScritturaNome.FINE:
			break
		w.cambia(1)
	_prova("G9 START su FINE finisce", w.conferma() and w.finita and w.nome_finale() == "TPS")
	var d := ScritturaNome.new(100, 0)
	d.nome = "TP"
	for k in 60:
		if d.scelto() == ScritturaNome.CANCELLA:
			break
		d.cambia(1)
	d.conferma()
	_prova("G10 CANCELLA toglie l'ultima e torna su A", d.nome == "T" and d.scelto() == "A" and not d.finita, "%s [%s]" % [d.nome, d.scelto()])
	var p := ScritturaNome.new(100, 0)
	var bersaglio := "ABCDEFGHIJ"
	for i in 10:
		for k in 60:
			if p.scelto() == bersaglio[i]:
				break
			p.cambia(1)
		p.conferma()
	_prova("G11 a 10 caratteri: FINE primo e CANCELLA", p.nome == "ABCDEFGHIJ" and p.tasti() == [ScritturaNome.FINE, ScritturaNome.CANCELLA] and p.scelto() == ScritturaNome.FINE, "%s %s" % [p.nome, str(p.tasti())])
	_prova("G12 nome pieno: START conferma subito FINE", p.conferma() and p.finita and p.nome_finale() == "ABCDEFGHIJ")
	var q := ScritturaNome.new(0, 0)
	q.nome = " "
	_prova("G13 solo spazi -> GIOCATORE", q.nome_finale() == "GIOCATORE")
	q.nome = "tps"
	_prova("G14 nome finale pulito", q.nome_finale() == "TPS")

## CL4: più punteggi di fila in una partita: i nomi si scrivono uno dopo l'altro, in coda.
func _coda_nomi() -> void:
	var tavolo := TavoloFisico.new({})
	var regole := RegoleBase.new()
	regole.tavolo = tavolo
	regole.classifica = ClassificaTavolo.new("prova_coda", false)
	var posti: Array = []
	regole.nome_registrato.connect(func(nome: String, posto: int): posti.append([nome, posto]))
	_prova("H1 primo nome chiesto", regole.chiedi_nome(5000) and regole.scrittura != null and regole.scrittura.punti == 5000)
	_prova("H2 secondo e terzo in coda", regole.chiedi_nome(300) and regole.chiedi_nome(9000) and regole.scrittura.punti == 5000 and regole._coda_nomi == [300, 9000], str(regole._coda_nomi))
	regole.scrittura.nome = "AAA"
	regole.registra_nome()
	_prova("H3 dopo il primo parte il secondo dalla coda", regole.scrittura != null and regole.scrittura.punti == 300 and regole._coda_nomi == [9000], str(regole._coda_nomi))
	regole.scrittura.nome = "BBB"
	regole.registra_nome()
	_prova("H4 poi il terzo", regole.scrittura != null and regole.scrittura.punti == 9000 and regole._coda_nomi.is_empty())
	regole.scrittura.nome = "CCC"
	regole.registra_nome()
	_prova("H5 coda finita: nessuna scrittura in corso", regole.scrittura == null and not regole._nome_in_corso)
	_prova("H6 classifica in ordine 9000, 5000, 300", regole.classifica.voci[0][0] == "CCC" and regole.classifica.voci[0][1] == 9000 and regole.classifica.voci[1][0] == "AAA" and regole.classifica.voci[1][1] == 5000 and regole.classifica.voci[2][0] == "BBB" and regole.classifica.voci[2][1] == 300, str(regole.classifica.voci.slice(0, 3)))
	_prova("H7 nome_registrato 3 volte col posto giusto", posti == [["AAA", 0], ["BBB", 1], ["CCC", 0]], str(posti))
	regole.chiedi_nome(7000)
	regole.chiedi_nome(1000)
	_prova("H8 un punteggio in coda prima della partita nuova", regole._coda_nomi == [1000], str(regole._coda_nomi))
	regole.nuova_partita()
	_prova("H9 nuova_partita svuota la coda", regole._coda_nomi.is_empty() and not regole._nome_in_corso and regole.scrittura == null, str(regole._coda_nomi))
	tavolo.free()
	regole.free()

func _ready() -> void:
	ClassificaTavolo.cartella_di_prova = CARTELLA
	_pulisci_cartella()
	_voci_e_posti()
	_nomi()
	_disco()
	_rotta_e_bak()
	_vecchio_cfg()
	_predefinite()
	_codici()
	_progetto()
	_scrittura_nome()
	_coda_nomi()
	ClassificaTavolo.cartella_di_prova = ""
	_pulisci_cartella()
	_prova("Z1 cartella di prova pulita", not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(CARTELLA)))
	print("==== CLASSIFICA: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
