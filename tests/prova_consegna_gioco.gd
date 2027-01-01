# SPDX-License-Identifier: GPL-3.0-or-later
## 01/01/2027: prova di consegna_gioco con cartelle finte in cache (mai la cartella vera dei tavoli pronti).
extends SceneTree

const Cred := preload("res://addons/themelooh_pinball_studio/editor/crediti_tavolo.gd")
const CG := preload("res://addons/themelooh_pinball_studio/editor/consegna_gioco.gd")

var ok := 0
var tot := 0

func _v(c: bool, msg: String) -> void:
	tot += 1
	if c:
		ok += 1
	else:
		print("FALLITA: " + msg)

func _vivi(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for s in DirAccess.get_directories_at(dir):
		_vivi(dir.path_join(s))
	DirAccess.remove_absolute(dir)

func _fai_gioco(base: String, nome_file: String, con_license := false) -> String:
	var dir := base.path_join("esportato")
	_vivi(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join(nome_file), FileAccess.WRITE)
	f.store_string("finto programma")
	f.close()
	if con_license:
		var l := FileAccess.open(dir.path_join("LICENSE"), FileAccess.WRITE)
		l.store_string("licenza di prova")
		l.close()
	return dir.path_join(nome_file)

func _init() -> void:
	var base := OS.get_cache_dir().path_join("prova_consegna_gioco")
	_vivi(base)
	DirAccess.make_dir_recursive_absolute(base)
	var proj := base.path_join("tavolo.pinproj")
	DirAccess.make_dir_recursive_absolute(proj.path_join("crediti"))
	var pronti := base.path_join("pronti")
	var desc := {"menu": {"crediti": "IL MIO TAVOLO\n\nUN PINBALL DI MARIO"}, "gioco_info": {"autore": "Mario"},
		"attribuzione": {"nome": "Tavolo Di Esempio", "autori": "Autore VPX", "versione": "1.0"},
		"licenze": {"immagine:fondo.png": {"autore": "Pinco", "licenza": "CC-BY-4.0", "url": "https://esempio.invalid"}}}
	var fj := FileAccess.open(proj.path_join("esportazione.json"), FileAccess.WRITE)
	fj.store_string('{"titolo": "Titolo Scelto"}')
	fj.close()
	_v(CG.titolo_scelto(proj) == "Titolo Scelto", "titolo_scelto")
	var r1: Dictionary = CG.consegna(proj, _fai_gioco(base, "Prova.x86_64", true), "linux", "Il Mio Tavolo", desc, pronti)
	var g1 := pronti.path_join("Prova")
	var sub1 := g1.path_join("CREDITI_E_LICENZE")
	_v(bool(r1.get("ok", false)) and FileAccess.file_exists(g1.path_join("Prova.x86_64")), "prima consegna")
	_v(FileAccess.file_exists(sub1.path_join("CREDITI.txt")), "CREDITI.txt nella sottocartella")
	_v(FileAccess.file_exists(sub1.path_join("LICENSE")) and not FileAccess.file_exists(g1.path_join("LICENSE")), "file legali spostati")
	var ob := FileAccess.get_file_as_string(sub1.path_join("CREDITI_E_LICENZE.txt"))
	_v(ob.find("Table based on \"Tavolo Di Esempio\" 1.0 by Autore VPX / Tavolo di partenza") >= 0 and ob.find("Pinco") >= 0 and ob.find("GPL-3.0-or-later") >= 0, "testo obbligatori generato")
	_v(Cred.da_file(FileAccess.get_file_as_string(sub1.path_join("CREDITI.txt"))) == Cred.per_gioco("IL MIO TAVOLO\n\nUN PINBALL DI MARIO"), "crediti TPS")
	_v(DirAccess.get_files_at(sub1.path_join("LICENZE")).size() > 0, "LICENZE piene")
	_v(ob.begins_with("# PUOI MODIFICARE QUESTO FILE") and ob.count("# PUOI MODIFICARE QUESTO FILE") == 1, "avviso in testa una volta")
	var fob := FileAccess.open(sub1.path_join("CREDITI_E_LICENZE.txt"), FileAccess.WRITE)
	fob.store_string(ob + "Aggiunto a mano: Mario Rossi\n")
	fob.close()
	_v(FileAccess.get_file_as_string(pronti.path_join("ELENCO.txt")).find("IL MIO TAVOLO") >= 0, "ELENCO prima consegna")
	var fc := FileAccess.open(sub1.path_join("CREDITI.txt"), FileAccess.WRITE)
	fc.store_string("TESTI CAMBIATI A MANO")
	fc.close()
	var fm := FileAccess.open(sub1.path_join("LICENZE").path_join("mio.txt"), FileAccess.WRITE)
	fm.store_string("licenza aggiunta a mano")
	fm.close()
	var r2: Dictionary = CG.consegna(proj, _fai_gioco(base, "Prova.x86_64"), "linux", "Il Mio Tavolo", desc, pronti)
	_v(bool(r2.get("ok", false)) and bool(r2.get("testo_ripreso", false)) and Cred.da_file(FileAccess.get_file_as_string(sub1.path_join("CREDITI.txt"))) == "TESTI CAMBIATI A MANO", "cambio a mano resta (2)")
	_v(FileAccess.file_exists(sub1.path_join("LICENZE").path_join("mio.txt")), "licenza a mano tenuta")
	var ob2 := FileAccess.get_file_as_string(sub1.path_join("CREDITI_E_LICENZE.txt"))
	_v(ob2.find("Aggiunto a mano: Mario Rossi") >= 0 and ob2.count("# PUOI MODIFICARE QUESTO FILE") == 1, "obbligatori: riga a mano resta (1)")
	var r3: Dictionary = CG.consegna(proj, _fai_gioco(base, "Prova.x86_64"), "linux", "Il Mio Tavolo", desc, pronti)
	_v(bool(r3.get("ok", false)) and Cred.da_file(FileAccess.get_file_as_string(sub1.path_join("CREDITI.txt"))) == "TESTI CAMBIATI A MANO", "cambio a mano resta (3)")
	var ob3 := FileAccess.get_file_as_string(sub1.path_join("CREDITI_E_LICENZE.txt"))
	_v(ob3.find("Aggiunto a mano: Mario Rossi") >= 0 and ob3.count("# PUOI MODIFICARE QUESTO FILE") == 1, "obbligatori: riga a mano resta dopo due consegne")
	var r3b: Dictionary = CG.consegna(proj, _fai_gioco(base, "Prova.x86_64"), "linux", "Il Mio Tavolo", desc, pronti)
	_v(bool(r3b.get("ok", false)) and bool(r3b.get("testo_ripreso", false)) and Cred.da_file(FileAccess.get_file_as_string(sub1.path_join("CREDITI.txt"))) == "TESTI CAMBIATI A MANO", "cambio a mano resta (4)")
	var desc5: Dictionary = desc.duplicate(true)
	desc5["licenze"]["suono:nuovo.ogg"] = {"autore": "Nuovo Autore", "licenza": "CC-BY-4.0", "url": "https://esempio.invalid"}
	var r7: Dictionary = CG.consegna(proj, _fai_gioco(base, "Prova.x86_64"), "linux", "Il Mio Tavolo", desc5, pronti)
	var ob5 := FileAccess.get_file_as_string(sub1.path_join("CREDITI_E_LICENZE.txt"))
	_v(bool(r7.get("ok", false)) and ob5.find("nuovo.ogg - Nuovo Autore - CC-BY-4.0") >= 0 and ob5.find("Aggiunto a mano: Mario Rossi") >= 0 and ob5.count("# PUOI MODIFICARE QUESTO FILE") == 1, "obbligatori: risorsa nuova aggiunta")
	var fc2 := FileAccess.open(sub1.path_join("CREDITI.txt"), FileAccess.WRITE)
	fc2.store_string("ALTRO CAMBIO A MANO")
	fc2.close()
	var desc2: Dictionary = desc.duplicate(true)
	desc2["menu"]["crediti"] = "TESTO NUOVO TPS\n\nUN PINBALL DI MARIO"
	var r4: Dictionary = CG.consegna(proj, _fai_gioco(base, "Prova.x86_64"), "linux", "Il Mio Tavolo", desc2, pronti)
	var vecchi := DirAccess.get_files_at(proj.path_join("crediti").path_join("crediti_vecchi"))
	_v(bool(r4.get("ok", false)) and not bool(r4.get("testo_ripreso", true)) and Cred.da_file(FileAccess.get_file_as_string(sub1.path_join("CREDITI.txt"))) == "TESTO NUOVO TPS\n\nUN PINBALL DI MARIO" and vecchi.size() >= 1 and FileAccess.get_file_as_string(proj.path_join("crediti").path_join("crediti_vecchi").path_join(str(vecchi[0]))) == "ALTRO CAMBIO A MANO", "cambiati tutti e due")
	var desc3: Dictionary = desc.duplicate(true)
	desc3["menu"]["crediti"] = ""
	var r5: Dictionary = CG.consegna(proj, _fai_gioco(base, "Prova.x86_64"), "linux", "Il Mio Tavolo", desc3, pronti)
	_v(bool(r5.get("ok", false)) and FileAccess.file_exists(sub1.path_join("CREDITI.txt")) and Cred.da_file(FileAccess.get_file_as_string(sub1.path_join("CREDITI.txt"))) == "", "testo vuoto permesso")
	DirAccess.remove_absolute(sub1.path_join("CREDITI.txt"))
	var r8: Dictionary = CG.consegna(proj, _fai_gioco(base, "Prova.x86_64"), "linux", "Il Mio Tavolo", desc, pronti)
	_v(bool(r8.get("ok", false)) and FileAccess.file_exists(sub1.path_join("CREDITI.txt")) and Cred.da_file(FileAccess.get_file_as_string(sub1.path_join("CREDITI.txt"))) == Cred.per_gioco("IL MIO TAVOLO\n\nUN PINBALL DI MARIO"), "CREDITI.txt cancellato: torna il testo di TPS")
	var desc4: Dictionary = desc.duplicate(true)
	desc4["menu"]["crediti"] = "SECONDO TAVOLO\n\nTESTI"
	var r6: Dictionary = CG.consegna(proj, _fai_gioco(base, "Altro.x86_64"), "linux", "Secondo Tavolo", desc4, pronti)
	var el := FileAccess.get_file_as_string(pronti.path_join("ELENCO.txt"))
	_v(bool(r6.get("ok", false)) and el.find("  cartella: Prova") >= 0 and el.find("  cartella: Altro") >= 0 and el.find("esportato: ") >= 0 and el.find("peso: ") >= 0 and el.find("Per cambiare i crediti apri la cartella CREDITI_E_LICENZE del tavolo.") >= 0, "ELENCO due giochi")
	var proj2 := base.path_join("terzo.pinproj")
	DirAccess.make_dir_recursive_absolute(proj2.path_join("crediti").path_join("LICENZE"))
	var f_obp := FileAccess.open(proj2.path_join("crediti").path_join("CREDITI_E_LICENZE.txt"), FileAccess.WRITE)
	f_obp.store_string("OBBLIGATORI MIEI DEL PROGETTO\n")
	f_obp.close()
	var f_lp := FileAccess.open(proj2.path_join("crediti").path_join("LICENZE").path_join("a.txt"), FileAccess.WRITE)
	f_lp.store_string("licenza mia a mano")
	f_lp.close()
	var f_md := FileAccess.open(proj2.path_join("crediti").path_join("LICENZE_GRAFICA_E_MUSICA.md"), FileAccess.WRITE)
	f_md.store_string("GRAFICA E MUSICA MIE\n")
	f_md.close()
	var r9: Dictionary = CG.consegna(proj2, _fai_gioco(base, "Terzo.x86_64"), "linux", "Terzo Tavolo", desc, pronti)
	var g9 := pronti.path_join("Terzo")
	var sub9 := g9.path_join("CREDITI_E_LICENZE")
	var ob9 := FileAccess.get_file_as_string(sub9.path_join("CREDITI_E_LICENZE.txt"))
	var md9 := FileAccess.get_file_as_string(sub9.path_join("LICENZE_GRAFICA_E_MUSICA.md"))
	_v(bool(r9.get("ok", false)) and ob9.find("OBBLIGATORI MIEI DEL PROGETTO") >= 0 and FileAccess.file_exists(sub9.path_join("LICENZE").path_join("a.txt")) and md9 == "GRAFICA E MUSICA MIE\n", "crediti del progetto nella cartella unica")
	_v(not FileAccess.file_exists(g9.path_join("CREDITI_E_LICENZE.txt")) and not FileAccess.file_exists(g9.path_join("LICENZE_GRAFICA_E_MUSICA.md")) and not DirAccess.dir_exists_absolute(g9.path_join("LICENZE")), "niente crediti accanto al programma")
	if ok == tot:
		print("PROVA CONSEGNA OK %d/%d" % [ok, tot])
	else:
		print("PROVA CONSEGNA FALLITI: %d/%d" % [ok, tot])
	quit(0 if ok == tot else 1)
