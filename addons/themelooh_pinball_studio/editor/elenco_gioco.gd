# SPDX-License-Identifier: GPL-3.0-or-later
## 28/12/2026: elenco dei file che il gioco usa davvero. Si parte dalle scene, dagli autoload, dalle regole,
## dai menu, dal motore VPX e dalle cartelle che il codice legge a mano; si seguono i res:// e i class_name;
## le musiche entrano solo se il loro nome compare nel tavolo. Vale per tutti i tavoli (D-029).
class_name ElencoGioco
extends RefCounted

const B := "res://addons/themelooh_pinball_studio/"
const IGNORATI := ["res://gioco/", "res://tests/", "res://tools/"]
## gioco.cfg e' la configurazione dell'EDITOR (non del gioco): i giochi non lo contengono e non deve entrarci.
const ESCLUSI := ["res://addons/themelooh_pinball_studio/config/gioco.cfg"]
const TESTI := ["gd", "tscn", "tres", "gdshader", "gdshaderinc"]

static func _ignorato(percorso: String) -> bool:
	if percorso in ESCLUSI:
		return true
	for p in IGNORATI:
		if percorso.begins_with(p):
			return true
	return false

static func _testo(file: String) -> bool:
	return file.get_extension().to_lower() in TESTI

static func _vero(v) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is String:
		return v != ""
	if v is Array:
		return not (v as Array).is_empty()
	if v is Dictionary:
		return not (v as Dictionary).is_empty()
	if v is int or v is float:
		return v != 0
	return true

static func usa_libreria(desc: Dictionary) -> bool:
	if _vero(desc.get("libreria_pezzi", null)):
		return true
	for lista in FileTavolo.LISTE:
		var v = desc.get(lista, null)
		if not (v is Array):
			continue
		for pezzo in v:
			if pezzo is Dictionary and _vero((pezzo as Dictionary).get("libreria", null)):
				return true
	return false

static func _aggiungi(stato: Dictionary, percorso: String) -> bool:
	if percorso == "" or percorso.ends_with("/") or percorso.contains("%s") or _ignorato(percorso):
		return false
	var elenco: Dictionary = stato["elenco"]
	if elenco.has(percorso):
		return false
	if not FileAccess.file_exists(percorso):
		return false
	elenco[percorso] = true
	if _testo(percorso):
		stato["coda"].append(percorso)
	return true

static func _cartella(stato: Dictionary, dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if f.begins_with(".") or f.ends_with(".import") or f.ends_with(".uid"):
			continue
		_aggiungi(stato, dir.path_join(f))
	for sub in da.get_directories():
		if sub.begins_with("."):
			continue
		_cartella(stato, dir.path_join(sub))

## Toglie i commenti da un .gd: da un # a inizio riga o preceduto da spazio (i colori "#rrggbb" restano).
static func _togli_commenti(testo: String) -> String:
	var righe := testo.split("\n")
	var out := PackedStringArray()
	for riga in righe:
		var i := 0
		var taglia := riga.length()
		while i < riga.length():
			var p := riga.find("#", i)
			if p < 0:
				break
			if p == 0 or riga[p - 1] == " " or riga[p - 1] == "\t":
				taglia = p
				break
			i = p + 1
		out.append(riga.substr(0, taglia))
	return "\n".join(out)

static func _re(espressione: String) -> RegEx:
	var r := RegEx.new()
	if r.compile(espressione) != OK:
		return null
	return r

static func _classi_progetto() -> Dictionary:
	var mappa := {}
	for c in ProjectSettings.get_global_class_list():
		var nome := str(c.get("class", ""))
		var percorso := str(c.get("path", ""))
		if nome == "" or percorso == "" or _ignorato(percorso) or not FileAccess.file_exists(percorso):
			continue
		mappa[nome] = percorso
	return mappa

static func _re_classi(mappa: Dictionary) -> RegEx:
	var nomi: Array = mappa.keys()
	if nomi.is_empty():
		return null
	nomi.sort_custom(func(a, b): return str(a).length() > str(b).length())
	return _re("\\b(" + "|".join(PackedStringArray(nomi)) + ")\\b")

static func _visita(stato: Dictionary, file: String) -> void:
	var testo := FileAccess.get_file_as_string(file)
	if testo == "":
		return
	if file.get_extension().to_lower() == "gd":
		testo = _togli_commenti(testo)
	var re_res: RegEx = stato["re_res"]
	if re_res != null:
		for m in re_res.search_all(testo):
			_aggiungi(stato, m.get_string(1))
	var re_pre: RegEx = stato["re_preload"]
	if re_pre != null:
		for m in re_pre.search_all(testo):
			var p := m.get_string(1)
			if p.contains("%s") or p.get_extension() == "":
				continue
			if not FileAccess.file_exists(p) and not DirAccess.dir_exists_absolute(p):
				stato["mancanti"][p] = true
	# percorso_cursore (01/01/2027): un preload/load con percorso relativo non entra nel gioco esportato (si cercano solo res://):
	# meglio fermare l'esportazione e dirlo
	var re_carica: RegEx = stato["re_carica_rel"]
	if re_carica != null:
		for riga in testo.split("\n"):
			if riga.strip_edges().begins_with("#"):
				continue
			for m in re_carica.search_all(riga):
				var p := m.get_string(1)
				if p.begins_with("res://") or p.begins_with("user://") or p.begins_with("uid://") or p.begins_with("/"):
					continue
				if p.get_extension().to_lower() in ["gd", "tscn", "tres", "gdshader"]:
					stato["mancanti"]["percorso relativo in " + file + ": " + p] = true
	var re_cl: RegEx = stato["re_classi"]
	if re_cl != null:
		var mappa: Dictionary = stato["classi"]
		for m in re_cl.search_all(testo):
			var n := m.get_string(1)
			if mappa.has(n):
				_aggiungi(stato, str(mappa[n]))

static func calcola(desc: Dictionary) -> Dictionary:
	var stato := {"elenco": {}, "coda": [], "mancanti": {}, "re_res": _re("\"(res://[^\"]+)\""),
		"re_preload": _re("preload\\s*\\(\\s*\"(res://[^\"]+)\""),
		"re_carica_rel": _re("\\b(?:preload|load)\\s*\\(\\s*\"([^\"]+)\"")}
	var classi := _classi_progetto()
	stato["classi"] = classi
	stato["re_classi"] = _re_classi(classi)
	# scene, icona, immagine di avvio e autoload del progetto
	for chiave in ["application/run/main_scene", "application/config/icon", "application/boot_splash/image"]:
		var v := str(ProjectSettings.get_setting(chiave, ""))
		if v.begins_with("res://"):
			_aggiungi(stato, v)
	for prop in ProjectSettings.get_property_list():
		var nome := str(prop.get("name", ""))
		if not nome.begins_with("autoload/"):
			continue
		var v := str(ProjectSettings.get_setting(nome, "")).trim_prefix("*")
		if v.begins_with("res://"):
			_aggiungi(stato, v)
	# regole e luci del tavolo (EX4, 28/12/2026): il gioco usa sempre le regole e le luci di base come riserva
	_aggiungi(stato, FileTavolo.REGOLE_BASE)
	_aggiungi(stato, FileTavolo.LUCI_BASE)
	for chiave in ["regole", "luci"]:
		var percorso := str(desc.get(chiave, ""))
		if percorso == "":
			continue
		if not FileAccess.file_exists(percorso):
			stato["mancanti"][percorso] = true
			continue
		if percorso.begins_with("res://"):
			_aggiungi(stato, percorso)
		else:
			# fuori da res://: il file non entra nel gioco, ma entra ciò che il file nomina (il file stesso lo copia
			# l'esportazione dentro gioco/ e il tavolo esportato lo nomina in res://gioco/)
			_visita(stato, percorso)
	# testi del menu del tavolo
	var nome_tav := str(desc.get("nome", ""))
	if nome_tav != "":
		var tm := B + "tavoli/" + nome_tav + "/testi_menu.gd"
		if FileAccess.file_exists(tm):
			_aggiungi(stato, tm)
	# motore VPX: si mette il .gdextension, non si legge (le librerie le mette Godot)
	_aggiungi(stato, B + "motore_vpx/pinball_vpx.gdextension")
	# cartelle lette a mano dal codice: si prendono intere
	_cartella(stato, B + "audio/effects")
	var cg := str(desc.get("cartella_grafica", ""))
	if cg.begins_with("res://") and DirAccess.dir_exists_absolute(cg):
		_cartella(stato, cg)
	if usa_libreria(desc):
		_cartella(stato, B + "grafica/libreria_pezzi")
	# musiche: solo quelle il cui nome compare nel tavolo (senza le chiavi pesanti)
	var senza := desc.duplicate(false)
	senza.erase("immagini")
	senza.erase("vpx_motore")
	var js := JSON.stringify(senza)
	var dirm := B + "audio/music"
	if js != "" and DirAccess.dir_exists_absolute(dirm):
		var da := DirAccess.open(dirm)
		if da != null:
			for f in da.get_files():
				if f.begins_with(".") or f.ends_with(".import") or f.ends_with(".uid"):
					continue
				if js.contains(f.get_basename()):
					_aggiungi(stato, dirm.path_join(f))
	# visita dei testi raggiunti (la coda cresce mentre si legge)
	var i := 0
	while i < stato["coda"].size():
		var f: String = stato["coda"][i]
		i += 1
		_visita(stato, f)
	var file: Array = stato["elenco"].keys()
	file.sort()
	var mancanti: Array = stato["mancanti"].keys()
	mancanti.sort()
	return {"file": file, "mancanti": mancanti}

## Nomi dei file dentro un gioco esportato (formato .pck di Godot 4, little endian), senza res://.
static func nel_pacchetto(file: String) -> PackedStringArray:
	var vuoto := PackedStringArray()
	if not FileAccess.file_exists(file):
		return vuoto
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null:
		return vuoto
	var dimensione := f.get_length()
	if dimensione < 12:
		return vuoto
	var inizio := 0
	var fine := dimensione
	f.seek(0)
	if f.get_buffer(4).get_string_from_ascii() != "GDPC":
		# il pacchetto sta in fondo all'eseguibile: ultimi 12 byte = lunghezza (u64) + GDPC
		f.seek(dimensione - 4)
		if f.get_buffer(4).get_string_from_ascii() != "GDPC":
			return vuoto
		f.seek(dimensione - 12)
		var lunghezza := f.get_64()
		if lunghezza <= 0 or lunghezza + 12 > dimensione:
			return vuoto
		inizio = dimensione - 12 - lunghezza
		fine = inizio + lunghezza
		f.seek(inizio)
		if f.get_buffer(4).get_string_from_ascii() != "GDPC":
			return vuoto
	f.seek(inizio + 4)
	var versione := f.get_32()
	if versione < 2 or versione > 4:
		return vuoto
	f.seek(inizio + 24)
	var _base := f.get_64()
	var pos_elenco := 96
	if versione >= 3:
		pos_elenco = f.get_64()
	var dir_pos := inizio + pos_elenco
	if dir_pos < inizio + 32 or dir_pos + 4 > fine:
		return vuoto
	f.seek(dir_pos)
	var quanti := f.get_32()
	if quanti > 100000:
		return vuoto
	var nomi := PackedStringArray()
	for i in quanti:
		if f.get_position() + 4 > fine:
			break
		var n := f.get_32()
		if n == 0 or n > 4096 or f.get_position() + n + 36 > fine:
			break
		var grezzo := f.get_buffer(n)
		var k := grezzo.find(0)
		var nome := (grezzo.slice(0, k) if k >= 0 else grezzo).get_string_from_utf8()
		if nome.begins_with("res://"):
			nome = nome.trim_prefix("res://")
		nomi.append(nome)
		f.seek(f.get_position() + 36)
	return nomi

static func controlla(file_gioco: String, elenco: Array) -> Dictionary:
	var nomi := nel_pacchetto(file_gioco)
	var nel := {}
	for n in nomi:
		nel[str(n)] = true
	var icona := str(ProjectSettings.get_setting("application/config/icon", "")).trim_prefix("res://")
	var avvio := str(ProjectSettings.get_setting("application/boot_splash/image", "")).trim_prefix("res://")
	var previsti := {}
	var assenti: Array = []
	for e in elenco:
		var rel := str(e).trim_prefix("res://")
		var forme := [rel]
		if rel.ends_with(".gd"):
			forme.append(rel.trim_suffix(".gd") + ".gdc")
		forme.append(rel + ".remap")
		forme.append(rel + ".import")
		var c_e := false
		for fo in forme:
			previsti[fo] = true
			if nel.has(fo):
				c_e = true
		if not c_e and rel != icona and rel != avvio:
			assenti.append(str(e))
	var estranei: Array = []
	for n in nomi:
		var s := str(n)
		if s.begins_with(".godot/") or s.begins_with("project.binary") or s.begins_with("gioco/") or s.begins_with("config/"):
			continue
		if not previsti.has(s):
			estranei.append(s)
	estranei.sort()
	assenti.sort()
	return {"estranei": estranei, "assenti": assenti, "illeggibile": nomi.is_empty()}

static func _scrivi_testo(destinazione: String, testo: String) -> bool:
	DirAccess.make_dir_recursive_absolute(destinazione.get_base_dir())
	var f := FileAccess.open(destinazione, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(testo)
	f.close()
	return true

static func _copia_file(origine: String, destinazione: String) -> bool:
	var da := ProjectSettings.globalize_path(origine) if origine.begins_with("res://") else origine
	if not FileAccess.file_exists(da):
		return false
	DirAccess.make_dir_recursive_absolute(destinazione.get_base_dir())
	return DirAccess.copy_absolute(da, destinazione) == OK

static func _copia_albero(da: String, a: String) -> String:
	if not DirAccess.dir_exists_absolute(da):
		return ""
	DirAccess.make_dir_recursive_absolute(a)
	for f in DirAccess.get_files_at(da):
		if DirAccess.copy_absolute(da.path_join(f), a.path_join(f)) != OK:
			return da.path_join(f)
	for sub in DirAccess.get_directories_at(da):
		var e := _copia_albero(da.path_join(sub), a.path_join(sub))
		if e != "":
			return e
	return ""

## Copia il .gdextension lasciando solo Linux x86_64 (via le righe windows./android./arm64 e il blocco
## android.arm64 = { ... } intero).
static func _gdextension_linux(origine: String, destinazione: String) -> bool:
	var testo := FileAccess.get_file_as_string(origine)
	if testo == "":
		return false
	var fuori := PackedStringArray()
	var blocco := false
	for riga in testo.split("\n"):
		var s := riga.strip_edges()
		if blocco:
			if s.begins_with("}"):
				blocco = false
			continue
		if s.begins_with("windows.") or s.begins_with("android.") or s.contains("arm64"):
			if s.ends_with("{"):
				blocco = true
			continue
		fuori.append(riga)
	return _scrivi_testo(destinazione, "\n".join(fuori))

## Testo di project.godot con l'importazione di un file alla volta (Godot 4.7.2 va in crash con più file insieme).
static func _un_file_alla_volta(testo: String) -> String:
	var righe := testo.split("\n")
	var fuori := PackedStringArray()
	var riga_nuova := "import/use_multiple_threads=false"
	var trovato := false
	var i := 0
	while i < righe.size():
		if righe[i].strip_edges() == "[editor]":
			trovato = true
			fuori.append(righe[i])
			fuori.append(riga_nuova)
			i += 1
			while i < righe.size() and not righe[i].strip_edges().begins_with("["):
				if not righe[i].strip_edges().begins_with("import/use_multiple_threads="):
					fuori.append(righe[i])
				i += 1
			continue
		fuori.append(righe[i])
		i += 1
	if not trovato:
		fuori.append("")
		fuori.append("[editor]")
		fuori.append("")
		fuori.append(riga_nuova)
	return "\n".join(fuori)

## project.godot copiato con il solo plugin di esportazione abilitato.
static func _project_godot(destinazione: String) -> bool:
	var testo := FileAccess.get_file_as_string("res://project.godot")
	if testo == "":
		return false
	var righe := testo.split("\n")
	var fuori := PackedStringArray()
	var trovato := false
	var i := 0
	while i < righe.size():
		if righe[i].strip_edges() == "[editor_plugins]":
			trovato = true
			fuori.append(righe[i])
			fuori.append("")
			fuori.append("enabled=PackedStringArray(\"res://addons/esporta_gioco/plugin.cfg\")")
			i += 1
			while i < righe.size() and not righe[i].strip_edges().begins_with("["):
				i += 1
			continue
		fuori.append(righe[i])
		i += 1
	if not trovato:
		fuori.append("")
		fuori.append("[editor_plugins]")
		fuori.append("")
		fuori.append("enabled=PackedStringArray(\"res://addons/esporta_gioco/plugin.cfg\")")
	return _scrivi_testo(destinazione, _un_file_alla_volta("\n".join(fuori)))

## export_presets.cfg con il solo preset Linux x86_64 e le esclusioni dei file che servono a esportare.
static func _export_presets(destinazione: String, esclusi: Array) -> bool:
	var cf := ConfigFile.new()
	if cf.load("res://export_presets.cfg") != OK:
		return false
	var scelto := -1
	for s in cf.get_sections():
		if s.begins_with("preset.") and not s.ends_with(".options"):
			if str(cf.get_value(s, "name", "")) == "Linux x86_64":
				scelto = int(s.trim_prefix("preset."))
				break
	if scelto < 0:
		return false
	var nuovo := ConfigFile.new()
	var da := "preset.%d" % scelto
	for chiave in cf.get_section_keys(da):
		nuovo.set_value("preset.0", chiave, cf.get_value(da, chiave))
	if cf.has_section(da + ".options"):
		for chiave in cf.get_section_keys(da + ".options"):
			nuovo.set_value("preset.0.options", chiave, cf.get_value(da + ".options", chiave))
	var filtri := PackedStringArray()
	for x in str(nuovo.get_value("preset.0", "exclude_filter", "")).split(",", false):
		var t := x.strip_edges()
		if t != "" and not filtri.has(t):
			filtri.append(t)
	for x in esclusi:
		if not filtri.has(str(x)):
			filtri.append(str(x))
	nuovo.set_value("preset.0", "exclude_filter", ", ".join(filtri))
	return nuovo.save(destinazione) == OK

const _PLUGIN_CFG := """[plugin]

name="Esporta gioco"
description="Copiazza le cartelle vere accanto all'eseguibile e le toglie dal pacchetto"
author="TheMelooh Pinball Studio"
version="1.0"
script="plugin.gd"
"""

const _PLUGIN_GD := """# SPDX-License-Identifier: GPL-3.0-or-later
## Plugin del cantiere di esportazione: registra solo il filtro delle cartelle vere (esporta_cartelle_vere.gd).
@tool
extends EditorPlugin

const CARTELLE_VERE := preload("res://addons/themelooh_pinball_studio/editor/esporta_cartelle_vere.gd")

var _cartelle_vere: EditorExportPlugin = null

func _enter_tree() -> void:
	_cartelle_vere = CARTELLE_VERE.new()
	add_export_plugin(_cartelle_vere)

func _exit_tree() -> void:
	if _cartelle_vere != null:
		remove_export_plugin(_cartelle_vere)
		_cartelle_vere = null
"""

## Crea in `dir` (assoluto, vuoto o inesistente) un progetto Godot con solo i file dell'elenco, le librerie Linux
## del motore VPX, il filtro di esportazione (addons/esporta_gioco/), scripts/, project.godot e il preset Linux.
static func cantiere(elenco: Array, dir: String) -> Dictionary:
	if dir == "" or not dir.is_absolute_path():
		return {"ok": false, "messaggio": "Cartella del cantiere non valida: " + dir}
	if DirAccess.dir_exists_absolute(dir):
		var da := DirAccess.open(dir)
		if da == null:
			return {"ok": false, "messaggio": "Cartella del cantiere illeggibile: " + dir}
		da.include_hidden = true
		if not da.get_files().is_empty() or not da.get_directories().is_empty():
			return {"ok": false, "messaggio": "La cartella del cantiere non è vuota: " + dir}
	DirAccess.make_dir_recursive_absolute(dir)
	for f in elenco:
		var percorso := str(f)
		var rel := percorso.trim_prefix("res://")
		var destinazione := dir.path_join(rel)
		if not _copia_file(percorso, destinazione):
			return {"ok": false, "messaggio": "Copia non riuscita: " + percorso}
		for suff in [".import", ".uid"]:
			if FileAccess.file_exists(percorso + suff):
				if not _copia_file(percorso + suff, destinazione + suff):
					return {"ok": false, "messaggio": "Copia non riuscita: " + percorso + suff}
		if rel == B.trim_prefix("res://") + "motore_vpx/pinball_vpx.gdextension":
			var motore := destinazione.get_base_dir()
			for lib in ["bin/libpinball_vpx.linux.template_release.x86_64.so", "bin/libwinevbs.so.0"]:
				if not _copia_file(percorso.get_base_dir().path_join(lib), motore.path_join(lib)):
					return {"ok": false, "messaggio": "Copia non riuscita: " + lib}
			if not _gdextension_linux(percorso, destinazione):
				return {"ok": false, "messaggio": "Copia non riuscita: " + percorso}
	# quello che serve a esportare e non deve entrare nel gioco
	var esclusi := ["addons/esporta_gioco/*",
		B.trim_prefix("res://") + "editor/esporta_cartelle_vere.gd",
		B.trim_prefix("res://") + "editor/elenco_gioco.gd"]
	var filtri := "res://addons/esporta_gioco/"
	for f in ["plugin.cfg", "plugin.gd"]:
		if not _scrivi_testo(dir.path_join(filtri.trim_prefix("res://") + f), _PLUGIN_CFG if f == "plugin.cfg" else _PLUGIN_GD):
			return {"ok": false, "messaggio": "Scrittura non riuscita: " + f}
	if not _copia_file(B + "editor/esporta_cartelle_vere.gd", dir.path_join(B.trim_prefix("res://") + "editor/esporta_cartelle_vere.gd")):
		return {"ok": false, "messaggio": "Copia non riuscita: " + B + "editor/esporta_cartelle_vere.gd"}
	var errore := _copia_albero(ProjectSettings.globalize_path("res://scripts"), dir.path_join("scripts"))
	if errore != "":
		return {"ok": false, "messaggio": "Copia non riuscita: " + errore}
	if not _project_godot(dir.path_join("project.godot")):
		return {"ok": false, "messaggio": "Scrittura non riuscita: project.godot"}
	if not _export_presets(dir.path_join("export_presets.cfg"), esclusi):
		return {"ok": false, "messaggio": "Scrittura non riuscita: export_presets.cfg"}
	return {"ok": true, "messaggio": "Cantiere pronto: " + dir}
