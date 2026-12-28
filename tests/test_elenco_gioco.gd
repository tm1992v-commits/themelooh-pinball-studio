# SPDX-License-Identifier: GPL-3.0-or-later
## EX2 (28/12/2026): nel gioco esportato entra solo ciò che il gioco usa. Prova dell'elenco dei file del gioco:
## calcola({}) non prende editor/tests/tools/modelli/libreria; con la libreria nei pezzi entra libreria_pezzi/;
## nel_pacchetto legge i pacchetti finti v2 e v3 (in fondo a un finto eseguibile); controlla trova estranei e assenti.
## Avvio: godot --headless --path . res://tests/test_elenco_gioco.tscn
extends Node

const Elenco := preload("res://addons/themelooh_pinball_studio/editor/elenco_gioco.gd")
var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _u32(v: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_u32(0, v)
	return b

func _u64(v: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_u64(0, v)
	return b

func _nome(n: String) -> PackedByteArray:
	var s := n.to_utf8_buffer()
	var lung := s.size()
	while lung % 4 != 0:
		lung += 1
	var b := _u32(lung)
	b.append_array(s)
	for i in (lung - s.size()):
		b.append(0)
	return b

func _voce(nome: String) -> PackedByteArray:
	var b := _nome(nome)
	b.append_array(_u64(0))
	b.append_array(_u64(10))
	var md5 := PackedByteArray()
	md5.resize(16)
	md5.fill(0)
	b.append_array(md5)
	b.append_array(_u32(0))
	return b

func _pacchetto(versione: int, nomi: Array) -> PackedByteArray:
	var testa := "GDPC".to_ascii_buffer()
	testa.append_array(_u32(versione))
	testa.append_array(_u32(4))
	testa.append_array(_u32(7))
	testa.append_array(_u32(2))
	testa.append_array(_u32(0))
	testa.append_array(_u64(0))
	var elenco := _u32(nomi.size())
	for n in nomi:
		elenco.append_array(_voce(str(n)))
	if versione >= 3:
		testa.append_array(_u64(testa.size() + 8))
		return testa + elenco
	var riservati := PackedByteArray()
	riservati.resize(64)
	riservati.fill(0)
	testa.append_array(riservati)
	return testa + elenco

func _con_eseguibile(pacchetto: PackedByteArray) -> PackedByteArray:
	var out := "ELFO FINTO eseguibile di prova".to_ascii_buffer()
	out.append_array(pacchetto)
	out.append_array(_u64(pacchetto.size()))
	out.append_array("GDPC".to_ascii_buffer())
	return out

func _scrivi_bytes(p: String, dati: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_buffer(dati)
	f.close()

func _tutti(files: Array, lista: Array) -> bool:
	for x in lista:
		if not files.has(x):
			return false
	return true

func _prova_calcola() -> void:
	var r: Dictionary = Elenco.calcola({})
	var files: Array = r.get("file", [])
	var tutto := "\n".join(PackedStringArray(files))
	_prova("calcola: piu' di 60 file", files.size() > 60, str(files.size()))
	for vietato in ["/editor/", "/tests/", "/tools/", "tavoli/modelli", "libreria_pezzi/"]:
		_prova("calcola: nessun " + vietato, not tutto.contains(vietato))
	var autoload: Array = []
	for prop in ProjectSettings.get_property_list():
		var n := str(prop.get("name", ""))
		if n.begins_with("autoload/"):
			var v := str(ProjectSettings.get_setting(n, "")).trim_prefix("*")
			if v.begins_with("res://"):
				autoload.append(v)
	var attesi: Array = ["res://addons/themelooh_pinball_studio/scenes/main.tscn", FileTavolo.REGOLE_BASE]
	attesi.append_array(autoload)
	_prova("calcola: main.tscn, 4 autoload, REGOLE_BASE", autoload.size() == 4 and _tutti(files, attesi), str(attesi))
	_prova("calcola: mancanti vuoto", (r.get("mancanti", []) as Array).is_empty(), str(r.get("mancanti", [])))
	_prova("calcola: gioco.cfg mai in elenco", not tutto.contains("config/gioco.cfg"))
	var rl: Dictionary = Elenco.calcola({"bumper": [{"libreria": true}]})
	var lib: Array = (rl.get("file", []) as Array).filter(func(f): return str(f).contains("libreria_pezzi/"))
	# 28/12/2026: senza la libreria base (LibreriaPezzi.ha_base() falso) non entra nessun file di libreria_pezzi/
	var Lib := preload("res://addons/themelooh_pinball_studio/grafica/libreria_pezzi.gd")
	if Lib.ha_base():
		_prova("calcola: con libreria entrano i file di libreria_pezzi/", not lib.is_empty(), str(lib.size()))
	else:
		_prova("calcola: senza libreria base nessun file di libreria_pezzi/ e mancanti vuoto", lib.is_empty() and (rl.get("mancanti", []) as Array).is_empty(), "%s mancanti %s" % [str(lib), str(rl.get("mancanti", []))])

func _prova_pacchetti() -> void:
	var base := ProjectSettings.globalize_path("user://prova_elenco_gioco")
	var p2 := base.path_join("finto_v2.pck")
	_scrivi_bytes(p2, _pacchetto(2, ["scripts/a.gdc", "gioco/tavolo.tavolo.bin", "grafica/x.png.import"]))
	var n2: PackedStringArray = Elenco.nel_pacchetto(p2)
	_prova("nel_pacchetto v2: 3 nomi", n2.size() == 3 and n2.has("scripts/a.gdc") and n2.has("gioco/tavolo.tavolo.bin") and n2.has("grafica/x.png.import"), str(n2))
	var p3 := base.path_join("finto_v3.bin")
	_scrivi_bytes(p3, _con_eseguibile(_pacchetto(3, ["a.gd", "b/c.tscn", "d.png"])))
	var n3: PackedStringArray = Elenco.nel_pacchetto(p3)
	_prova("nel_pacchetto v3 in fondo all'eseguibile: 3 nomi", n3.size() == 3 and n3.has("a.gd") and n3.has("b/c.tscn") and n3.has("d.png"), str(n3))
	var p4 := base.path_join("finto_v4.pck")
	_scrivi_bytes(p4, _pacchetto(4, ["c.gd", "e/f.tscn"]))
	var n4: PackedStringArray = Elenco.nel_pacchetto(p4)
	_prova("nel_pacchetto v4: 2 nomi", n4.size() == 2 and n4.has("c.gd") and n4.has("e/f.tscn"), str(n4))
	var pq := base.path_join("qualunque.txt")
	_scrivi_bytes(pq, "ciao".to_ascii_buffer())
	_prova("nel_pacchetto file qualunque: vuoto", Elenco.nel_pacchetto(pq).is_empty())

func _prova_controlla() -> void:
	var base := ProjectSettings.globalize_path("user://prova_elenco_gioco")
	var cp := base.path_join("controlla.pck")
	_scrivi_bytes(cp, _pacchetto(2, ["a.gdc", "b.gd.remap", "d.png.import", ".godot/x.cfg", "project.binary", "gioco/tavolo.tavolo.bin", "estraneo.txt"]))
	var c: Dictionary = Elenco.controlla(cp, ["res://a.gd", "res://b.gd", "res://d.png", "res://manca.gd"])
	_prova("controlla: estraneo trovato (solo lui)", c.get("estranei", []) == ["estraneo.txt"], str(c))
	_prova("controlla: pacchetto leggibile, illeggibile false", not bool(c.get("illeggibile", true)), str(c))
	var cq: Dictionary = Elenco.controlla(base.path_join("qualunque.txt"), ["res://a.gd"])
	_prova("controlla: pacchetto illeggibile", bool(cq.get("illeggibile", false)), str(cq))
	_prova("controlla: assente trovato (solo lui)", c.get("assenti", []) == ["res://manca.gd"], str(c))
	var icone: Array = [str(ProjectSettings.get_setting("application/config/icon", "")), str(ProjectSettings.get_setting("application/boot_splash/image", ""))]
	var ci: Dictionary = Elenco.controlla(cp, icone)
	_prova("controlla: icona e avvio non assenti", not (ci.get("assenti", []) as Array).has(icone[0]) and not (ci.get("assenti", []) as Array).has(icone[1]), str(ci.get("assenti", [])))

func _pulisci(dir: String) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	da.include_hidden = true
	for sub in da.get_directories():
		_pulisci(dir.path_join(sub))
		DirAccess.remove_absolute(dir.path_join(sub))
	for f in da.get_files():
		DirAccess.remove_absolute(dir.path_join(f))

func _prova_cantiere() -> void:
	var base := ProjectSettings.globalize_path("user://prova_elenco_gioco")
	var dir := base.path_join("cantiere")
	if DirAccess.dir_exists_absolute(dir):
		_pulisci(dir)
		DirAccess.remove_absolute(dir)
	var el: Dictionary = Elenco.calcola({})
	var r: Dictionary = Elenco.cantiere(el["file"], dir)
	_prova("cantiere: creato", bool(r.get("ok", false)), str(r))
	_prova("cantiere: project.godot e main.tscn", FileAccess.file_exists(dir.path_join("project.godot")) and FileAccess.file_exists(dir.path_join("addons/themelooh_pinball_studio/scenes/main.tscn")))
	_prova("cantiere: project.godot abilita solo il plugin di esportazione", FileAccess.get_file_as_string(dir.path_join("project.godot")).contains("PackedStringArray(\"res://addons/esporta_gioco/plugin.cfg\")"))
	var cf := ConfigFile.new()
	_prova("cantiere: export_presets.cfg leggibile", cf.load(dir.path_join("export_presets.cfg")) == OK)
	var preset: Array = (cf.get_sections() as Array).filter(func(s): return str(s).begins_with("preset.") and not str(s).ends_with(".options"))
	_prova("cantiere: un solo preset", preset == ["preset.0"], str(preset))
	_prova("cantiere: esclusioni nel filtro", str(cf.get_value("preset.0", "exclude_filter", "")).contains("addons/esporta_gioco/*") and (DirAccess.dir_exists_absolute(dir.path_join("addons/esporta_gioco")) and FileAccess.file_exists(dir.path_join("addons/esporta_gioco/plugin.gd"))))
	var editore := DirAccess.get_files_at(dir.path_join("addons/themelooh_pinball_studio/editor"))
	_prova("cantiere: editor/ solo esporta_cartelle_vere.gd", editore.size() == 1 and editore.has("esporta_cartelle_vere.gd"), str(editore))
	var gd := FileAccess.get_file_as_string(dir.path_join("addons/themelooh_pinball_studio/motore_vpx/pinball_vpx.gdextension"))
	_prova("cantiere: .gdextension senza windows/android/arm64", gd != "" and not gd.contains("windows") and not gd.contains("android") and not gd.contains("arm64"), gd)
	_prova("cantiere: librerie linux", FileAccess.file_exists(dir.path_join("addons/themelooh_pinball_studio/motore_vpx/bin/libpinball_vpx.linux.template_release.x86_64.so")) and FileAccess.file_exists(dir.path_join("addons/themelooh_pinball_studio/motore_vpx/bin/libwinevbs.so.0")))
	var r2: Dictionary = Elenco.cantiere(el["file"], dir)
	_prova("cantiere: cartella non vuota ok false", not bool(r2.get("ok", true)), str(r2))

## EX4 (28/12/2026): le regole (e le luci) del tavolo scritte in un file fuori da res:// viaggiano dentro il gioco.
func _prova_regole_fuori() -> void:
	var base := ProjectSettings.globalize_path("user://prova_elenco_gioco")
	var dir := base.path_join("regole")
	if DirAccess.dir_exists_absolute(dir):
		_pulisci(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var rm := dir.path_join("regole_mie.gd")
	# un file res:// esistente che calcola({}) non mette nell'elenco (da nominare dentro il file delle regole)
	var files_base: Array = Elenco.calcola({}).get("file", [])
	var nominato := ""
	for cand in ["res://addons/themelooh_pinball_studio/icon.svg", "res://addons/themelooh_pinball_studio/editor/elenco_gioco.gd", "res://addons/themelooh_pinball_studio/editor/progetto_editor.gd"]:
		if FileAccess.file_exists(cand) and not files_base.has(cand):
			nominato = cand
			break
	_prova("regole fuori: c'e' un file res:// da nominare", nominato != "", nominato)
	var f := FileAccess.open(rm, FileAccess.WRITE)
	f.store_string("extends \"%s\"\nconst X := \"%s\"\n" % [FileTavolo.REGOLE_BASE, nominato])
	f.close()
	# regole e luci che non esistono: in mancanti
	var r1: Dictionary = Elenco.calcola({"regole": "res://non_esiste.gd", "luci": "res://non_esiste_2.gd"})
	var m1: Array = r1.get("mancanti", [])
	_prova("regole/luci inesistenti in mancanti", m1.has("res://non_esiste.gd") and m1.has("res://non_esiste_2.gd"), str(m1))
	# tavolo senza regole ne' luci: mancanti vuoto, regole e luci di base nell'elenco
	var r0: Dictionary = Elenco.calcola({})
	var f0: Array = r0.get("file", [])
	_prova("calcola({}): mancanti vuoto e regole/luci di base in elenco", (r0.get("mancanti", []) as Array).is_empty() and f0.has(FileTavolo.REGOLE_BASE) and f0.has(FileTavolo.LUCI_BASE), "%s luci=%s" % [str(r0.get("mancanti", [])), str(f0.has(FileTavolo.LUCI_BASE))])
	# regole in un file fuori da res://: entra cio' che il file nomina, non il percorso assoluto
	var r2: Dictionary = Elenco.calcola({"regole": rm})
	var f2: Array = r2.get("file", [])
	_prova("regole fuori res://: mancanti vuoto", (r2.get("mancanti", []) as Array).is_empty(), str(r2.get("mancanti", [])))
	_prova("regole fuori res://: il file nominato e' nell'elenco", nominato != "" and f2.has(nominato), nominato)
	_prova("regole fuori res://: il percorso assoluto NON e' nell'elenco", not f2.has(rm), rm)
	# prepara_gioco: porta il file delle regole dentro il gioco e il tavolo esportato lo nomina in res://gioco/
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova"})
	p.desc["regole"] = rm
	var out := base.path_join("gioco_prova")
	var pg: Dictionary = Esportazione.prepara_gioco(p, out)
	_prova("prepara_gioco: ok", bool(pg.get("ok", false)), str(pg.get("messaggio", "")))
	_prova("prepara_gioco: regole_mie.gd nel gioco", FileAccess.file_exists(out.path_join("regole_mie.gd")), out)
	_prova("prepara_gioco: p.desc regole invariato", str(p.desc.get("regole", "")) == rm, str(p.desc.get("regole", "")))
	var letto: Dictionary = FileTavolo.leggi(out.path_join(FileTavolo.NOME_BINARIO))
	_prova("prepara_gioco: tavolo esportato con regole in res://gioco/", str(letto.get("regole", "")) == "res://gioco/regole_mie.gd", str(letto.get("regole", "")))
	var p2 := ProgettoEditor.new()
	p2.esegui({"comando": "nuovo", "modello": "base", "nome": "Prova"})
	p2.desc["regole"] = base.path_join("non_esiste_mai.gd")
	var out2 := base.path_join("gioco_prova2")
	var pg2: Dictionary = Esportazione.prepara_gioco(p2, out2)
	_prova("prepara_gioco: regole inesistenti ok false", not bool(pg2.get("ok", true)), str(pg2.get("messaggio", "")))
	# pulizia di cio' che si e' creato
	for d in [dir, out, out2]:
		if DirAccess.dir_exists_absolute(d):
			_pulisci(d)
			DirAccess.remove_absolute(d)

## EX5 (28/12/2026): _copia_cartella dice se riesce, _sostituisci mette il gioco nuovo al posto del vecchio,
## e prepara_gioco porta nel gioco anche le luci scritte in un file fuori da res://.
func _prova_sostituzione() -> void:
	var base := ProjectSettings.globalize_path("user://prova_elenco_gioco")
	var dir := base.path_join("sostituzione")
	if DirAccess.dir_exists_absolute(dir):
		_pulisci(dir)
		DirAccess.remove_absolute(dir)
	var sorgente := dir.path_join("origine")
	DirAccess.make_dir_recursive_absolute(sorgente.path_join("sotto"))
	_scrivi_bytes(sorgente.path_join("file.txt"), "ciao".to_ascii_buffer())
	_scrivi_bytes(sorgente.path_join("sotto/altro.txt"), "altro".to_ascii_buffer())
	var dest := dir.path_join("copia")
	_prova("copia_cartella: vero con file e sottocartella", Esportazione._copia_cartella(sorgente, dest))
	_prova("copia_cartella: i file ci sono", FileAccess.file_exists(dest.path_join("file.txt")) and FileAccess.file_exists(dest.path_join("sotto/altro.txt")))
	_prova("copia_cartella: falso dentro un file", not Esportazione._copia_cartella(sorgente, dest.path_join("file.txt/sotto")))
	# _sostituisci con la cartella vecchia inesistente
	var nuova1 := dir.path_join("nuova1")
	_scrivi_bytes(nuova1.path_join("gioco.bin"), "gioco".to_ascii_buffer())
	var vecchia1 := dir.path_join("vecchia1")
	var r1: bool = Esportazione._sostituisci(nuova1, vecchia1)
	_prova("sostituisci: vecchia inesistente vero", r1 and FileAccess.file_exists(vecchia1.path_join("gioco.bin")) and not DirAccess.dir_exists_absolute(nuova1))
	# _sostituisci con la cartella vecchia vuota
	var nuova2 := dir.path_join("nuova2")
	_scrivi_bytes(nuova2.path_join("gioco.bin"), "gioco2".to_ascii_buffer())
	var vecchia2 := dir.path_join("vecchia2")
	DirAccess.make_dir_recursive_absolute(vecchia2)
	var r2: bool = Esportazione._sostituisci(nuova2, vecchia2)
	_prova("sostituisci: vecchia vuota vero", r2 and FileAccess.file_exists(vecchia2.path_join("gioco.bin")) and not DirAccess.dir_exists_absolute(nuova2))
	# prepara_gioco con le luci in un file esterno
	var dir_luci := dir.path_join("luci")
	DirAccess.make_dir_recursive_absolute(dir_luci)
	var lm := dir_luci.path_join("luci_mie.gd")
	var fl := FileAccess.open(lm, FileAccess.WRITE)
	fl.store_string("extends \"%s\"\n" % FileTavolo.LUCI_BASE)
	fl.close()
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "ProvaLuci"})
	p.desc["luci"] = lm
	var out := dir.path_join("gioco_luci")
	var pg: Dictionary = Esportazione.prepara_gioco(p, out)
	_prova("prepara_gioco: luci fuori ok", bool(pg.get("ok", false)), str(pg.get("messaggio", "")))
	_prova("prepara_gioco: luci_mie.gd nel gioco", FileAccess.file_exists(out.path_join("luci_mie.gd")), out)
	var letto: Dictionary = FileTavolo.leggi(out.path_join(FileTavolo.NOME_BINARIO))
	_prova("prepara_gioco: tavolo esportato con luci in res://gioco/", str(letto.get("luci", "")) == "res://gioco/luci_mie.gd", str(letto.get("luci", "")))
	if DirAccess.dir_exists_absolute(dir):
		_pulisci(dir)
		DirAccess.remove_absolute(dir)

func _ready() -> void:
	_prova_calcola()
	_prova_pacchetti()
	_prova_controlla()
	_prova_cantiere()
	_prova_regole_fuori()
	_prova_sostituzione()
	print("==== ELENCO GIOCO: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(1 if falliti > 0 else 0)
