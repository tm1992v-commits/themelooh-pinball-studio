# SPDX-License-Identifier: GPL-3.0-or-later
## 01/01/2027: prova dei crediti del tavolo: modello, testo, per_gioco, file e comando del menu.
## Uso: godot --headless --path . --script tests/prova_crediti_tavolo.gd
extends SceneTree
const Cred := preload("res://addons/themelooh_pinball_studio/editor/crediti_tavolo.gd")
var ok := 0
var tot := 0
func _prova(nome: String, vero: bool, d = "") -> void:
	tot += 1
	if vero:
		ok += 1
	else:
		print("FALLITO  ", nome, "  ", d)
func _initialize() -> void:
	var m1: String = Cred.modello("Il mio tavolo", "mario")
	_prova("modello con autore", m1.begins_with("IL MIO TAVOLO\n\nUN PINBALL DI MARIO\n\nSCRIPT E MECCANICHE\n" + Cred.SEGNA_SEZIONE), m1)
	for sez in Cred.SEZIONI:
		_prova("sezione " + str(sez), m1.contains(str(sez) + "\n" + Cred.SEGNA_SEZIONE))
	_prova("4 segnaposto di sezione, nessuno per il nome", m1.count(Cred.SEGNA_SEZIONE) == 4 and not m1.contains(Cred.SEGNA_NOME), m1.count(Cred.SEGNA_SEZIONE))
	var m2: String = Cred.modello("Tavolo due", "")
	_prova("modello senza autore", m2.contains("\n\n" + Cred.SEGNA_NOME + "\n\n") and not m2.contains("UN PINBALL DI"), m2)
	_prova("testo assente = modello", Cred.testo({}, "T", "A") == Cred.modello("T", "A"))
	_prova("testo vuoto resta vuoto", Cred.testo({"crediti": ""}, "T", "A") == "")
	_prova("testo scritto resta com'è", Cred.testo({"crediti": "Ciao\nMondo"}, "T", "A") == "Ciao\nMondo")
	var pg: String = Cred.per_gioco(m1)
	_prova("per_gioco toglie segnaposto e sezioni rimaste vuote", pg == "IL MIO TAVOLO\n\nUN PINBALL DI MARIO", pg)
	var scritto := "IL MIO TAVOLO\n\nSCRIPT E MECCANICHE\n(scrivi qui: nome - che cosa ha fatto - licenza - sito)\nMARIO - programmatore\n\n\nNOTA\nALTRA   nota"
	var pg2: String = Cred.per_gioco(scritto)
	_prova("per_gioco tiene i testi, righe vuote mai doppie", pg2 == "IL MIO TAVOLO\n\nSCRIPT E MECCANICHE\nMARIO - programmatore\n\nNOTA\nALTRA   nota", pg2)
	var t := "IL MIO TAVOLO\n\nUN PINBALL DI MARIO\n   testo con spazi   "
	_prova("in_file/da_file andata e ritorno", Cred.da_file(Cred.in_file(t)) == t.strip_edges(), Cred.da_file(Cred.in_file(t)))
	var teste: Array = Array(Cred.in_file(t).split("\n"))
	_prova("in_file: cinque righe di istruzioni col #", str(teste[0]).begins_with("#") and str(teste[4]).begins_with("#") and str(teste[5]) == "", teste)
	_prova("da_file: BOM, \\r e istruzioni", Cred.da_file(char(0xFEFF) + "# ciao\r\n# due\r\n\r\nTesto\r\n") == "Testo")
	# caricato qui: con --script i nomi degli autoload non esistono ancora al momento del preload
	var Prog = load("res://addons/themelooh_pinball_studio/editor/progetto_editor.gd")
	var pe = Prog.new()
	var r1: Dictionary = pe.esegui({"comando": "imposta_menu", "campo": "crediti", "valore": ""})
	_prova("menu: crediti \"\" salva la chiave vuota", bool(r1.get("ok", false)) and pe.desc["menu"].has("crediti") and str(pe.desc["menu"]["crediti"]) == "", pe.desc.get("menu"))
	var r2: Dictionary = pe.esegui({"comando": "imposta_menu", "campo": "crediti", "valore": null})
	_prova("menu: crediti null cancella la chiave", bool(r2.get("ok", false)) and not pe.desc["menu"].has("crediti"), pe.desc.get("menu"))
	var r3: Dictionary = pe.esegui({"comando": "imposta_menu", "campo": "titolo", "valore": ""})
	_prova("menu: titolo \"\" come prima (cancella)", bool(r3.get("ok", false)) and not pe.desc["menu"].has("titolo"), pe.desc.get("menu"))
	if ok == tot:
		print("PROVA CREDITI OK %d/%d" % [ok, tot])
	else:
		print("PROVA CREDITI FALLITI: %d/%d" % [ok, tot])
	quit(0 if ok == tot else 1)
