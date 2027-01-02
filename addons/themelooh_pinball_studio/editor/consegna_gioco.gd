# SPDX-License-Identifier: GPL-3.0-or-later
## Consegna il gioco esportato in PINBALL_PRONTI: mette crediti e licenze, conserva le modifiche
## fatte a mano in CREDITI.txt e CREDITI_E_LICENZE.txt e sposta nel cestino la consegna precedente.
## Se una consegna fallisce leggi il messaggio (cartella pronta, testo mancante o gioco occupato),
## controlla di poter scrivere nella cartella di user://esportazione.cfg e chiudi il gioco esportato.
## I vecchi crediti a mano sostituiti si salvano in crediti/crediti_vecchi.
extends RefCounted

const CreditiTavolo := preload("res://addons/themelooh_pinball_studio/editor/crediti_tavolo.gd")
const CARTELLA := "CREDITI_E_LICENZE"
const LEGALI := ["LICENSE", "EULA.md", "COPYRIGHT.md", "THIRD_PARTY_LICENSES.md", "LICENZE_GRAFICA_E_MUSICA.md"]
const AVVISO := "# PUOI MODIFICARE QUESTO FILE: aggiungi chi manca e correggi gli errori.\n# Apri col blocco note, cambia, salva: il gioco mostra subito il testo nuovo, senza riesportare.\n# ATTENZIONE: i nomi degli autori e le licenze già scritti qui devono restare per legge.\n# Aggiungi e correggi, ma non cancellarli.\n"
## Cartella di consegna per le prove: se non e' vuota sostituisce quella vera dei giochi pronti.
static var cartella_prova := ""

static func titolo_scelto(cartella_progetto: String) -> String:
	var f := cartella_progetto.path_join("esportazione.json")
	if not FileAccess.file_exists(f):
		return ""
	var dato = JSON.parse_string(FileAccess.get_file_as_string(f))
	return str(dato.get("titolo", "")).strip_edges() if dato is Dictionary else ""

static func cartella_pronti() -> String:
	if cartella_prova != "":
		return cartella_prova
	var cf := ConfigFile.new()
	cf.load("user://esportazione.cfg")
	var c := str(cf.get_value("esportazione", "cartella", "")).strip_edges()
	if c != "":
		return c
	var base := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir().get_base_dir().path_join("PINBALL_PRONTI")
	if DirAccess.dir_exists_absolute(base):
		return base
	return OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join("PINBALL_PRONTI")
static func imposta_cartella_pronti(c: String) -> void:
	var cf := ConfigFile.new()
	cf.load("user://esportazione.cfg")
	cf.set_value("esportazione", "cartella", c)
	cf.save("user://esportazione.cfg")

static func testo_obbligatori(cartella_progetto: String, titolo: String, desc: Dictionary) -> String:
	var f := cartella_progetto.path_join("crediti").path_join("CREDITI_E_LICENZE.txt")
	if FileAccess.file_exists(f):
		return FileAccess.get_file_as_string(f)
	var righe: Array = [titolo, ""]
	var attr = desc.get("attribuzione", {})
	if attr is Dictionary and str(attr.get("nome", "")).strip_edges() != "" and str(attr.get("autori", "")).strip_edges() != "":
		var ver := str(attr.get("versione", "")).strip_edges()
		var mezzo := (" " + ver) if ver != "" else ""
		righe.append("Table based on \"%s\"%s by %s / Tavolo di partenza" % [str(attr["nome"]).strip_edges(), mezzo, str(attr["autori"]).strip_edges()])
	righe.append("Engine: TPS TheMelooh Pinball Studio (GPL-3.0-or-later), Godot Engine (MIT)")
	righe.append("Physics: original code of Visual Pinball X 10.9 (GPL-3.0-or-later), https://github.com/vpinball/vpinball")
	righe.append("Table script: VBScript engine from Wine (LGPL-2.1-or-later), https://www.winehq.org")
	righe.append("Fonts: Noto Sans Display, Noto Serif Display (SIL OFL 1.1)")
	var lic = desc.get("licenze", {})
	if lic is Dictionary:
		var chiavi: Array = lic.keys()
		chiavi.sort()
		for ch in chiavi:
			var v = lic[ch]
			if not v is Dictionary or str(v.get("autore", "")).strip_edges() == "":
				continue
			righe.append("%s - %s - %s - %s" % [str(ch).get_slice(":", 1), str(v["autore"]).strip_edges(), str(v.get("licenza", "")).strip_edges(), str(v.get("url", "")).strip_edges()])
	return "\n".join(righe) + "\n"
static func _file_crediti(esportata: String) -> String:
	if esportata == "":
		return ""
	for p in [esportata.path_join(CARTELLA).path_join("CREDITI.txt"), esportata.path_join("CREDITI.txt")]:
		if FileAccess.file_exists(str(p)):
			return str(p)
	return ""

static func scegli_crediti(cartella_progetto: String, testo_tavolo: String, esportata: String) -> Dictionary:
	var t: String = CreditiTavolo.per_gioco(testo_tavolo)
	var base := cartella_progetto.path_join("crediti")
	var f_file := _file_crediti(esportata)
	var json := base.path_join("ultima_esportazione.json")
	if f_file == "" or not FileAccess.file_exists(json):
		return {"testo": t, "ripreso": false}
	var dato = JSON.parse_string(FileAccess.get_file_as_string(json))
	if not dato is Dictionary:
		return {"testo": t, "ripreso": false}
	var f: String = CreditiTavolo.da_file(FileAccess.get_file_as_string(f_file))
	var ultimo_file := str(dato.get("file", ""))
	var ultimo_tavolo := str(dato.get("tavolo", ""))
	if f == ultimo_file:
		if t == ultimo_tavolo:
			return {"testo": f, "ripreso": f != t}
		if f == ultimo_tavolo:
			return {"testo": t, "ripreso": false}
	if t == ultimo_tavolo or t == ultimo_file:
		return {"testo": f, "ripreso": true}
	var quando := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var vecchi := base.path_join("crediti_vecchi")
	DirAccess.make_dir_recursive_absolute(vecchi)
	_scrivi(vecchi.path_join("CREDITI_" + quando + ".txt"), f)
	return {"testo": t, "ripreso": false}
static func _file_obbligatori(esportata: String) -> String:
	if esportata == "":
		return ""
	for p in [esportata.path_join(CARTELLA).path_join("CREDITI_E_LICENZE.txt"), esportata.path_join("CREDITI_E_LICENZE.txt")]:
		if FileAccess.file_exists(str(p)):
			return str(p)
	return ""
static func scegli_obbligatori(cartella_progetto: String, testo_obbl: String, esportata: String) -> String:
	var pulito := AVVISO + testo_obbl
	var f_ob := _file_obbligatori(esportata)
	var json := cartella_progetto.path_join("crediti").path_join("ultima_esportazione.json")
	if f_ob == "" or not FileAccess.file_exists(json):
		return pulito
	var dato = JSON.parse_string(FileAccess.get_file_as_string(json))
	if not dato is Dictionary:
		return pulito
	var testo := FileAccess.get_file_as_string(f_ob).replace("\r", "")
	if testo.length() > 0 and testo.unicode_at(0) == 0xFEFF:
		testo = testo.substr(1)
	var gen := str(dato.get("obbligatori_generati", ""))
	if testo.strip_edges() == (AVVISO + gen).strip_edges():
		return pulito
	if not testo.begins_with("# PUOI MODIFICARE QUESTO FILE"):
		testo = AVVISO + testo
	if not testo.ends_with("\n"):
		testo += "\n"
	var presenti: Array = []
	for riga in testo.split("\n"):
		presenti.append(str(riga).strip_edges())
	var prima: Array = []
	for riga in gen.replace("\r", "").split("\n"):
		prima.append(str(riga).strip_edges())
	for riga in testo_obbl.replace("\r", "").split("\n"):
		var r := str(riga).strip_edges()
		if r != "" and not prima.has(r) and not presenti.has(r):
			testo += r + "\n"
	return testo

## 02/01/2027: dove finisce il gioco esportato in PINBALL_PRONTI (cartella `nome` per linux, `nome_piattaforma`
## per le altre). Stessa regola usata da consegna() e dall'avviso "Il gioco esiste già" nell'editor.
static func destinazione(nome: String, piattaforma: String, pronti := "") -> String:
	var dove := pronti.strip_edges() if pronti.strip_edges() != "" else cartella_pronti()
	return dove.path_join(nome if piattaforma == "linux" else nome + "_" + piattaforma)

static func consegna(cartella_progetto: String, file_gioco: String, piattaforma: String, titolo: String, desc: Dictionary, pronti := "") -> Dictionary:
	var dove := pronti.strip_edges() if pronti.strip_edges() != "" else cartella_pronti()
	var gioco := file_gioco.get_base_dir()
	var nome := file_gioco.get_file().get_basename()
	var dest := destinazione(nome, piattaforma, pronti)
	var menu = desc.get("menu", {})
	var gi: Dictionary = desc.get("gioco_info", {}) if desc.get("gioco_info") is Dictionary else {}
	var testo_tavolo: String = CreditiTavolo.testo(menu if menu is Dictionary else {}, titolo, str(gi.get("autore", "")))
	var scelta: Dictionary = scegli_crediti(cartella_progetto, testo_tavolo, dest)
	var t: String = str(scelta.get("testo", ""))
	var ripreso := bool(scelta.get("ripreso", false))
	var sub := gioco.path_join(CARTELLA)
	var lic := sub.path_join("LICENZE")
	DirAccess.make_dir_recursive_absolute(lic)
	var ok_cr := _scrivi(sub.path_join("CREDITI.txt"), CreditiTavolo.in_file(t))
	var testo_obbl := testo_obbligatori(cartella_progetto, titolo, desc)
	var testo_ob := scegli_obbligatori(cartella_progetto, testo_obbl, dest)
	var ok_ob := _scrivi(sub.path_join("CREDITI_E_LICENZE.txt"), testo_ob)
	var quanti := 0
	var da_progetto := cartella_progetto.path_join("crediti").path_join("LICENZE")
	if _ha_txt(da_progetto):
		quanti = _copia_txt(da_progetto, lic)
	if quanti == 0:
		quanti = _copia_txt("res://LICENSES", lic)
	for vecchia in [dest.path_join(CARTELLA).path_join("LICENZE"), dest.path_join("LICENZE")]:
		var sorg := str(vecchia)
		if not DirAccess.dir_exists_absolute(sorg):
			continue
		for f in DirAccess.get_files_at(sorg):
			var nomef := str(f)
			if nomef.to_lower().ends_with(".txt") and not FileAccess.file_exists(lic.path_join(nomef)) and DirAccess.copy_absolute(sorg.path_join(nomef), lic.path_join(nomef)) == OK:
				quanti += 1
	for leg in LEGALI:
		var da := gioco.path_join(str(leg))
		var da_mio := cartella_progetto.path_join("crediti").path_join(str(leg))
		if str(leg) == "LICENZE_GRAFICA_E_MUSICA.md" and FileAccess.file_exists(da_mio):
			DirAccess.copy_absolute(da_mio, sub.path_join(str(leg)))
			if FileAccess.file_exists(da):
				DirAccess.remove_absolute(da)
		elif FileAccess.file_exists(da):
			if DirAccess.rename_absolute(da, sub.path_join(str(leg))) != OK:
				DirAccess.copy_absolute(da, sub.path_join(str(leg)))
				DirAccess.remove_absolute(da)
	if not ok_cr or not FileAccess.file_exists(sub.path_join("CREDITI.txt")):
		return {"ok": false, "messaggio": "Crediti del tavolo non scritti nella cartella del gioco", "file": "", "testo_ripreso": ripreso, "testo_crediti": t}
	if not ok_ob or testo_obbl.strip_edges() == "":
		return {"ok": false, "messaggio": "CREDITI_E_LICENZE.txt non scritto o vuoto", "file": "", "testo_ripreso": ripreso, "testo_crediti": t}
	if not _ha_txt(lic):
		return {"ok": false, "messaggio": "Nessun testo di licenza (LICENZE) nel gioco", "file": "", "testo_ripreso": ripreso, "testo_crediti": t}
	DirAccess.make_dir_recursive_absolute(dove)
	if (DirAccess.dir_exists_absolute(dest) or FileAccess.file_exists(dest)) and OS.move_to_trash(dest) != OK:
		return {"ok": false, "messaggio": "Non riesco a spostare nel cestino la consegna vecchia: " + dest, "file": "", "testo_ripreso": ripreso, "testo_crediti": t}
	var nuovo_file := dest.path_join(file_gioco.get_file())
	if DirAccess.rename_absolute(gioco, dest) != OK:
		var contati := _copia_ricorsiva(gioco, dest)
		if contati < 0 or contati != _conta_file(gioco):
			return {"ok": false, "messaggio": "Copia del gioco nella cartella pronta non riuscita: " + dest, "file": "", "testo_ripreso": ripreso, "testo_crediti": t}
		FileAccess.set_unix_permissions(nuovo_file, 493)   # 0o755
		_rimuovi(gioco)
	var base := cartella_progetto.path_join("crediti")
	DirAccess.make_dir_recursive_absolute(base)
	_scrivi(base.path_join("ultima_esportazione.json"), JSON.stringify({"tavolo": CreditiTavolo.per_gioco(testo_tavolo), "file": t, "obbligatori_file": testo_ob, "obbligatori_generati": testo_obbl}, "  "))
	scrivi_elenco(dove)
	return {"ok": true, "messaggio": dest, "file": nuovo_file, "testo_ripreso": ripreso, "testo_crediti": t}

static func scrivi_elenco(pronti: String) -> void:
	var righe: Array = ["Ogni cartella è un tavolo completo: copiala intera.",
		"Per cambiare i crediti apri la cartella CREDITI_E_LICENZE del tavolo.", ""]
	var nomi: Array = Array(DirAccess.get_directories_at(pronti))
	nomi.sort()
	for n in nomi:
		var sub := pronti.path_join(str(n))
		var cr := _file_crediti(sub)
		if cr == "":
			continue
		righe.append(_titolo_di(cr, str(n)))
		righe.append("  cartella: " + str(n))
		righe.append("  esportato: " + _data_programma(sub))
		righe.append("  peso: %.0f MB" % (float(_peso_byte(sub)) / 1048576.0))
		righe.append("")
	_scrivi(pronti.path_join("ELENCO.txt"), "\n".join(righe))
static func _titolo_di(file: String, altrimenti: String) -> String:
	var c := FileAccess.get_file_as_string(file)
	if c.length() > 0 and c.unicode_at(0) == 0xFEFF:
		c = c.substr(1)
	for riga in c.replace("\r", "").split("\n"):
		var s := str(riga).strip_edges()
		if s != "" and not s.begins_with("#"):
			return s
	return altrimenti
static func _data_programma(sub: String) -> String:
	for f in DirAccess.get_files_at(sub):
		var nomef := str(f)
		if nomef.ends_with(".x86_64") or nomef.ends_with(".arm64") or nomef.ends_with(".exe"):
			var t := int(FileAccess.get_modified_time(sub.path_join(nomef)))
			var dt: Dictionary = Time.get_datetime_dict_from_unix_time(t + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
			return "%02d/%02d/%04d %02d:%02d" % [int(dt["day"]), int(dt["month"]), int(dt["year"]), int(dt["hour"]), int(dt["minute"])]
	return ""
static func _peso_byte(dir: String) -> int:
	var byte := 0
	for f in DirAccess.get_files_at(dir):
		var fa := FileAccess.open(dir.path_join(str(f)), FileAccess.READ)
		if fa != null:
			byte += fa.get_length()
			fa.close()
	for s in DirAccess.get_directories_at(dir):
		byte += _peso_byte(dir.path_join(str(s)))
	return byte
static func _ha_txt(dir: String) -> bool:
	return DirAccess.dir_exists_absolute(dir) and Array(DirAccess.get_files_at(dir)).any(func(f): return str(f).to_lower().ends_with(".txt"))
static func _copia_txt(da: String, a: String) -> int:
	var n := 0
	if not DirAccess.dir_exists_absolute(da):
		return 0
	for f in DirAccess.get_files_at(da):
		if str(f).to_lower().ends_with(".txt") and DirAccess.copy_absolute(da.path_join(str(f)), a.path_join(str(f))) == OK:
			n += 1
	return n
static func _conta_file(dir: String) -> int:
	var n := DirAccess.get_files_at(dir).size()
	for s in DirAccess.get_directories_at(dir):
		n += _conta_file(dir.path_join(str(s)))
	return n
static func _copia_ricorsiva(da: String, a: String) -> int:
	DirAccess.make_dir_recursive_absolute(a)
	var n := 0
	for f in DirAccess.get_files_at(da):
		if DirAccess.copy_absolute(da.path_join(str(f)), a.path_join(str(f))) != OK:
			return -1
		n += 1
	for s in DirAccess.get_directories_at(da):
		var k := _copia_ricorsiva(da.path_join(str(s)), a.path_join(str(s)))
		if k < 0:
			return -1
		n += k
	return n
static func _rimuovi(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(str(f)))
	for s in DirAccess.get_directories_at(dir):
		_rimuovi(dir.path_join(str(s)))
	DirAccess.remove_absolute(dir)
static func _scrivi(percorso: String, testo: String) -> bool:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(testo)
	f.close()
	return true
