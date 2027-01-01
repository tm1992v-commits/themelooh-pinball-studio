# SPDX-License-Identifier: GPL-3.0-or-later
@tool
class_name DocumentoPro
extends RefCounted
## Documento della modalità PRO: un pack VPX (cartella con table.json, parts/, materials/, images/, sounds/,
## collections/, meshes/, script.vbs) aperto in memoria, modificabile con annulla/ripeti e riscrivibile senza
## perdere niente. I file non modificati si ricopiano byte per byte dall'origine; solo i pezzi cambiati si
## riscrivono con EsportaVPX.testo_json.

signal cambiato(nomi: Array)
signal selezione_cambiata
signal risorse_cambiate(tipo: String)

const PREDEFINITI := "res://addons/themelooh_pinball_studio/dati/predefiniti_vpx.json"
const PARTENZA := "res://addons/themelooh_pinball_studio/dati/partenza_pro.json"
const SEGNO := "\u0001"
const MAX_PASSI := 200
const CURVE := ["surface", "rubber", "trigger", "light", "flasher"]
const EXT_IMG := ["png", "jpg", "jpeg", "webp", "hdr"]
const EXT_SUONI := ["wav", "ogg", "mp3"]
const SOSTITUTO_VBS := "' Lo script di questo tavolo e' in GDScript: script.gd\r\n"
const MODELLO_GD := "res://addons/themelooh_pinball_studio/editor_pro/script_nuovo_gd.txt"
## ME2a: i campi del gioco (gioco_tps.json) che si impostano con imposta_gioco.
const GIOCO_TESTI := ["titolo", "come_si_gioca", "missioni", "crediti", "font", "font_titolo"]
const GIOCO_COLORI := ["col_a", "col_b", "col_fondo", "col_pannello", "col_testo"]
## ME2c: tabellone nella fascia in alto. Numeri in percento: x e larghezza sullo schermo, y e altezza
## sulla fascia (CameraPro.FASCIA_ALTO). Precedente = schermo.punteggio [0.2, 0.01, 0.6, 0.0675] con fascia 0.08.
const GIOCO_TABELLE := ["tab_x", "tab_y", "tab_largo", "tab_alto"]
const TAB_PRECEDENTE := {"tab_x": 20.0, "tab_y": 12.5, "tab_largo": 60.0, "tab_alto": 84.375}
const DP_BASE := {
	"auto_texture": true, "center": {"x": 0.0, "y": 0.0}, "position_z": 0.0, "slingshot": false,
	"smooth": false, "texture_coordinate": 0.0, "ui_locked": false, "ui_visible": true,
}

var tavola: Dictionary = {}
var ordine: Array = []
var pezzi: Dictionary = {}
var materiali: Dictionary = {}
var ordine_materiali: Array = []
var ordine_collezioni: Array = []
var collezioni: Dictionary = {}
var immagini: Dictionary = {}
var suoni: Dictionary = {}
var script_vbs: String = ""
var lingua_script: String = "vbs"
var script_gd: String = ""
## ME2a: titolo, colori, regole, missioni, crediti e pagine del gioco (file gioco_tps.json nella cartella del pack).
var gioco: Dictionary = {}
var cartella: String = ""
var modificato: bool = false
var versione: int = 0
var selezione: Array = []

var _origine := ""
var _file_pezzi := {}
var _file_materiali := {}
var _file_collezioni := {}
var _file_renderprobes := {}
var _file_immagini := {}
var _file_suoni := {}
var _renderprobes := {}
var _base_tavola := {}
var _base_pezzi := {}
var _base_materiali := {}
var _base_collezioni := {}
var _base_renderprobes := {}
var _base_immagini := {}
var _base_suoni := {}
var _base_script := ""
var _base_script_gd := ""
var _base_lingua := "vbs"
var _passi: Array = []
var _pos := 0
var _in_gruppo := false
var _gruppo_prima := {}
var _gruppo_dopo := {}
var _senza_registrare := false

var _magazzino_id := ""

## CP5: cartella temporanea dei modelli 3D importati dalle Primitive (user://pro/mesh_nuove/<id>/meshes/*.glb)
var _cartella_mesh := ""

static var _cache_predef := {}
static var _cache_partenza := {}

# ---------------------------------------------------------------- magazzino (copie di sicurezza di immagini e suoni)
# MP17b: ogni immagine/suono messa in prima/dopo ha `src` in user://pro/magazzino/<id>/<md5>.<ext>;
# cosi' un annulla dopo due salvataggi ritrova il file. Si svuota in _azzera e alla distruzione.

func _cartella_magazzino() -> String:
	if _magazzino_id == "":
		_magazzino_id = str(Time.get_ticks_usec() + get_instance_id())
	return "user://pro/magazzino".path_join(_magazzino_id)

func _svuota_magazzino() -> void:
	if _magazzino_id == "":
		return
	var p := "user://pro/magazzino".path_join(_magazzino_id)
	if DirAccess.dir_exists_absolute(p):
		_cancella_cartella(p)

func _al_sicuro(percorso: String) -> String:
	if percorso == "" or not FileAccess.file_exists(percorso):
		return ""
	var h := FileAccess.get_md5(percorso)
	if h == "":
		return ""
	var ext := percorso.get_extension().to_lower()
	var dir := _cartella_magazzino()
	var dst := dir.path_join(h + ("." + ext if ext != "" else ""))
	if FileAccess.file_exists(dst):
		return dst
	DirAccess.make_dir_recursive_absolute(dir)
	if _copia(percorso, dst) != "":
		return ""
	return dst

func _notification(what: int) -> void:
	# qui l'oggetto sta morendo: niente chiamate a metodi di self, solo statiche di DirAccess
	if what == NOTIFICATION_PREDELETE and _magazzino_id != "":
		var p := "user://pro/magazzino".path_join(_magazzino_id)
		if DirAccess.dir_exists_absolute(p):
			for f in DirAccess.get_files_at(p):
				DirAccess.remove_absolute(p.path_join(str(f)))
			DirAccess.remove_absolute(p)

# ---------------------------------------------------------------- apertura

func apri(dove: String) -> String:
	var p := dove.simplify_path()
	if not DirAccess.dir_exists_absolute(p):
		return "La cartella non esiste: " + dove
	if not FileAccess.file_exists(p.path_join("table.json")):
		return "La cartella non è un pack VPX (manca table.json): " + dove
	var t = _leggi_json(p.path_join("table.json"))
	if not (t is Dictionary) or (t as Dictionary).is_empty():
		return "table.json illeggibile: " + dove
	_azzera()
	_origine = p
	tavola = t
	# pezzi, nell'ordine di table.json["parts"]
	var lista_parts: Array = tavola["parts"] if tavola.get("parts") is Array else []
	_carica_gruppo(p.path_join("parts"), lista_parts, pezzi, _file_pezzi, ordine)
	var lista_mat: Array = tavola["materials"] if tavola.get("materials") is Array else []
	var ord_mat: Array = []
	_carica_gruppo(p.path_join("materials"), lista_mat, materiali, _file_materiali, ord_mat)
	ordine_materiali = ord_mat.duplicate()
	var lista_col: Array = tavola["collections"] if tavola.get("collections") is Array else []
	var ord_col: Array = []
	_carica_gruppo(p.path_join("collections"), lista_col, collezioni, _file_collezioni, ord_col)
	ordine_collezioni = ord_col.duplicate()
	var lista_rp: Array = tavola["renderprobes"] if tavola.get("renderprobes") is Array else []
	var ord_rp: Array = []
	_carica_gruppo(p.path_join("renderprobes"), lista_rp, _renderprobes, _file_renderprobes, ord_rp)
	_carica_multimedia(p.path_join("images"), EXT_IMG, immagini, _file_immagini)
	_carica_multimedia(p.path_join("sounds"), EXT_SUONI, suoni, _file_suoni)
	var sp := p.path_join("script.vbs")
	var sg := p.path_join("script.gd")
	if FileAccess.file_exists(sg):
		lingua_script = "gd"
		script_gd = FileAccess.get_file_as_string(sg)
		var spp := p.path_join("script_prima.vbs")
		if FileAccess.file_exists(spp):
			script_vbs = FileAccess.get_file_as_string(spp)
		elif FileAccess.file_exists(sp):
			var sv := FileAccess.get_file_as_string(sp)
			script_vbs = "" if sv == SOSTITUTO_VBS else sv
		else:
			script_vbs = ""
	else:
		lingua_script = "vbs"
		if FileAccess.file_exists(sp):
			script_vbs = FileAccess.get_file_as_string(sp)
		var spg := p.path_join("script_prima.gd")
		if FileAccess.file_exists(spg):
			script_gd = FileAccess.get_file_as_string(spg)
	var fg := p.path_join("gioco_tps.json")
	if FileAccess.file_exists(fg):
		var g = _leggi_json(fg)
		if g is Dictionary:
			gioco = g
	_fissa_basi()
	cartella = p
	modificato = false
	versione += 1
	return ""

func nuovo(modello: String) -> String:
	var r := apri(modello)
	if r != "":
		return r
	cartella = ""
	gioco["nato_qui"] = true
	gioco["codice_tavolo"] = ClassificaTavolo.codice_casuale()
	modificato = false
	return ""

func _azzera() -> void:
	_svuota_magazzino()
	_cartella_mesh = ""
	tavola = {}
	ordine = []
	pezzi = {}
	materiali = {}
	ordine_materiali = []
	ordine_collezioni = []
	collezioni = {}
	immagini = {}
	suoni = {}
	script_vbs = ""
	lingua_script = "vbs"
	script_gd = ""
	gioco = {}
	cartella = ""
	modificato = false
	selezione = []
	_origine = ""
	_file_pezzi = {}
	_file_materiali = {}
	_file_collezioni = {}
	_file_renderprobes = {}
	_file_immagini = {}
	_file_suoni = {}
	_renderprobes = {}
	_passi = []
	_pos = 0
	_in_gruppo = false
	_gruppo_prima = {}
	_gruppo_dopo = {}
	_senza_registrare = false

func _fissa_basi() -> void:
	_base_tavola = tavola.duplicate(true)
	_base_pezzi = pezzi.duplicate(true)
	_base_materiali = materiali.duplicate(true)
	_base_collezioni = collezioni.duplicate(true)
	_base_renderprobes = _renderprobes.duplicate(true)
	_base_immagini = immagini.duplicate(true)
	_base_suoni = suoni.duplicate(true)
	_base_script = script_vbs
	_base_script_gd = script_gd
	_base_lingua = lingua_script

func _carica_gruppo(dir: String, lista: Array, destinazione: Dictionary, mappa_file: Dictionary, ord: Array) -> void:
	for n in lista:
		var nm := str(n)
		if destinazione.has(nm):
			continue
		var fn := EsportaVPX.sanifica_file(nm) + ".json"
		if not FileAccess.file_exists(dir.path_join(fn)):
			continue
		destinazione[nm] = _leggi_json(dir.path_join(fn))
		mappa_file[nm] = fn
		ord.append(nm)
	for fn in _json_ordinati(dir):
		if mappa_file.values().has(fn):
			continue
		var nm2 := str(fn).get_basename()
		if destinazione.has(nm2):
			continue
		destinazione[nm2] = _leggi_json(dir.path_join(fn))
		mappa_file[nm2] = fn
		ord.append(nm2)

func _carica_multimedia(dir: String, exts: Array, dest: Dictionary, mappa: Dictionary) -> void:
	# il file vero è qualunque file con lo stesso nome base e non .json, senza guardare le maiuscole
	var tutti: Array = []
	if DirAccess.dir_exists_absolute(dir):
		for ff in DirAccess.get_files_at(dir):
			tutti.append(str(ff))
		tutti.sort()
	for fn in _json_ordinati(dir):
		var nm := str(fn).get_basename()
		var vero := ""
		for ff in tutti:
			if str(ff) == str(fn) or str(ff).get_extension().to_lower() == "json":
				continue
			if str(ff).get_basename() == nm:
				vero = str(ff)
				break
		dest[nm] = {"json": _leggi_json(dir.path_join(fn)), "file": vero}
		mappa[nm] = fn

func _json_ordinati(dir: String) -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if str(f).ends_with(".json"):
			out.append(f)
	out.sort()
	return out

func _leggi_json(percorso: String) -> Dictionary:
	if not FileAccess.file_exists(percorso):
		return {}
	var testo := FileAccess.get_file_as_string(percorso)
	var v = str_to_var(testo)
	if not (v is Dictionary):
		v = JSON.parse_string(testo)
	if v is Dictionary:
		return v
	return {}

# ---------------------------------------------------------------- salvataggio

## CP6: vero se `p` è una cartella che esiste, si apre e non contiene niente (contando anche i nascosti).
static func _cartella_vuota(p: String) -> bool:
	if not DirAccess.dir_exists_absolute(p):
		return false
	var d := DirAccess.open(p)
	if d == null:
		return false
	d.include_hidden = true
	return d.get_files().is_empty() and d.get_directories().is_empty()

func salva(dove := "") -> String:
	var meta := dove if dove != "" else cartella
	if meta == "":
		return "Non so dove salvare: scegli una cartella"
	meta = meta.simplify_path()
	var vecchia := meta + ".prima"
	var c_esiste := DirAccess.dir_exists_absolute(meta)
	# CP6: una cartella vuota (appena creata da «Salva come…») si può usare: si toglie prima di rinominare
	var c_vuota := false
	if c_esiste:
		if not FileAccess.file_exists(meta.path_join("table.json")):
			if _cartella_vuota(meta):
				c_esiste = false
				c_vuota = true
			else:
				return "La cartella contiene altri file: scegline una vuota o creane una nuova (" + meta + ")"
	if DirAccess.dir_exists_absolute(vecchia) or FileAccess.file_exists(vecchia):
		if not FileAccess.file_exists(vecchia.path_join("table.json")):
			return "Esiste già " + vecchia + " e non è un pack VPX: non tocco niente"
	var tmp := meta + ".tmp"
	if DirAccess.dir_exists_absolute(tmp) or FileAccess.file_exists(tmp):
		if not FileAccess.file_exists(tmp.path_join("table.json")):
			return "Esiste già " + tmp + " e non è un pack VPX: non tocco niente"
		var er2 := _cancella_cartella(tmp)
		if er2 != "":
			return er2
	# CL8: un tavolo con un gioco ha sempre il suo codice; un pack importato senza gioco resta senza
	if not gioco.is_empty() and not ClassificaTavolo.codice_valido(str(gioco.get("codice_tavolo", ""))):
		gioco["codice_tavolo"] = ClassificaTavolo.codice_casuale()
	# si scrive in tmp PRIMA di toccare meta: l'origine resta leggibile per immagini, suoni e mesh
	var r := _scrivi_pack(tmp)
	if r != "":
		_cancella_cartella(tmp)
		return r
	DirAccess.make_dir_recursive_absolute(meta.get_base_dir())
	if DirAccess.dir_exists_absolute(vecchia) or FileAccess.file_exists(vecchia):
		var er3 := _cancella_cartella(vecchia)
		if er3 != "":
			_cancella_cartella(tmp)
			return er3
	if c_esiste:
		var e1 := _rinomina(meta, vecchia)
		if e1 != "":
			_cancella_cartella(tmp)
			return e1
	# CP6: la cartella vuota va tolta di mezzo (remove_absolute riesce solo su cartelle vuote)
	if c_vuota:
		if DirAccess.remove_absolute(meta) != OK:
			_cancella_cartella(tmp)
			return "Non riesco a togliere la cartella vuota " + meta + ": creane una nuova"
	var e2 := _rinomina(tmp, meta)
	if e2 != "":
		if c_esiste:
			_rinomina(vecchia, meta)
		return e2
	cartella = meta
	_origine = meta
	modificato = false
	_fissa_basi()
	return ""

## MP19: scrive una COPIA del pack in `dove` (per la cottura e il gioco della modalità PRO) senza toccare il
## documento: restano come sono `cartella`, `modificato`, `versione`, `_origine` e le basi.
func salva_copia(dove: String) -> String:
	if dove == "":
		return "Non so dove salvare la copia"
	var meta := dove.simplify_path()
	DirAccess.make_dir_recursive_absolute(meta.get_base_dir())
	var tmp := meta + ".tmp"
	if DirAccess.dir_exists_absolute(tmp) or FileAccess.file_exists(tmp):
		if not FileAccess.file_exists(tmp.path_join("table.json")):
			return "Esiste già " + tmp + " e non è un pack VPX: non tocco niente"
		var er := _cancella_cartella(tmp)
		if er != "":
			return er
	# si scrive in tmp PRIMA di toccare meta: l'origine resta leggibile per immagini, suoni e mesh
	var r := _scrivi_pack(tmp)
	if r != "":
		_cancella_cartella(tmp)
		return r
	if DirAccess.dir_exists_absolute(meta) or FileAccess.file_exists(meta):
		if not FileAccess.file_exists(meta.path_join("table.json")):
			# CP6: come in salva: una cartella vuota si usa, una con altri file no
			if not _cartella_vuota(meta):
				_cancella_cartella(tmp)
				return "La cartella contiene altri file: scegline una vuota o creane una nuova (" + meta + ")"
			if DirAccess.remove_absolute(meta) != OK:
				_cancella_cartella(tmp)
				return "Non riesco a togliere la cartella vuota " + meta + ": creane una nuova"
		else:
			var er2 := _cancella_cartella(meta)
			if er2 != "":
				_cancella_cartella(tmp)
				return er2
	var e := _rinomina(tmp, meta)
	if e != "":
		return e
	return ""

func _scrivi_pack(tmp: String) -> String:
	for sub in ["parts", "materials", "collections", "renderprobes", "images", "sounds", "meshes"]:
		DirAccess.make_dir_recursive_absolute(tmp.path_join(sub))
	# table.json
	var t: Dictionary = tavola.duplicate(true)
	var lista_parts: Array = []
	for n in ordine:
		lista_parts.append(str(n))
	t["parts"] = lista_parts
	if t.has("materials") or not materiali.is_empty():
		var lm: Array = []
		for mn in ordine_materiali:
			if materiali.has(mn) and not lm.has(mn):
				lm.append(mn)
		for mn in materiali:
			if not lm.has(mn):
				lm.append(mn)
		t["materials"] = lm
	if t.has("collections") or not collezioni.is_empty():
		var lc: Array = []
		for cn in ordine_collezioni:
			if collezioni.has(cn) and not lc.has(cn):
				lc.append(cn)
		for cn in collezioni:
			if not lc.has(cn):
				lc.append(cn)
		t["collections"] = lc
	if t.has("renderprobes"):
		t["renderprobes"] = _renderprobes.keys()
	tavola = t
	var o_tab := _origine.path_join("table.json")
	if FileAccess.file_exists(o_tab) and t == _base_tavola:
		var e0 := _copia(o_tab, tmp.path_join("table.json"))
		if e0 != "":
			return e0
	else:
		var e1 := _scrivi_testo(tmp.path_join("table.json"), EsportaVPX.testo_json(t))
		if e1 != "":
			return e1
	# pezzi
	for nm in ordine:
		if not pezzi.has(nm):
			continue
		var fn: String = str(_file_pezzi.get(nm, EsportaVPX.sanifica_file(nm) + ".json"))
		var dst := tmp.path_join("parts").path_join(fn)
		var orig := _origine.path_join("parts").path_join(fn)
		if _file_pezzi.has(nm) and FileAccess.file_exists(orig) and pezzi[nm] == _base_pezzi.get(nm):
			var e2 := _copia(orig, dst)
			if e2 != "":
				return e2
		else:
			var e3 := _scrivi_testo(dst, EsportaVPX.testo_json(pezzi[nm]))
			if e3 != "":
				return e3
	# materiali
	for nm in materiali:
		var em := _scrivi_gruppo(tmp.path_join("materials"), nm, materiali[nm],
			_file_materiali, _base_materiali, _origine.path_join("materials"))
		if em != "":
			return em
	for nm in collezioni:
		var ec := _scrivi_gruppo(tmp.path_join("collections"), nm, collezioni[nm],
			_file_collezioni, _base_collezioni, _origine.path_join("collections"))
		if ec != "":
			return ec
	for nm in _renderprobes:
		var erp := _scrivi_gruppo(tmp.path_join("renderprobes"), nm, _renderprobes[nm],
			_file_renderprobes, _base_renderprobes, _origine.path_join("renderprobes"))
		if erp != "":
			return erp
	# immagini e suoni
	var ei := _scrivi_multimedia(tmp.path_join("images"), immagini, _file_immagini, _base_immagini, "images")
	if ei != "":
		return ei
	var es := _scrivi_multimedia(tmp.path_join("sounds"), suoni, _file_suoni, _base_suoni, "sounds")
	if es != "":
		return es
	# script
	var sp := tmp.path_join("script.vbs")
	if lingua_script == "gd":
		var sg := tmp.path_join("script.gd")
		var sgo := _origine.path_join("script.gd")
		if FileAccess.file_exists(sgo) and script_gd == _base_script_gd and _base_lingua == "gd":
			var esg := _copia(sgo, sg)
			if esg != "":
				return esg
		else:
			var esg2 := _scrivi_testo(sg, script_gd)
			if esg2 != "":
				return esg2
		var esv := _scrivi_testo(sp, SOSTITUTO_VBS)
		if esv != "":
			return esv
		if script_vbs != "":
			var espv := _scrivi_testo(tmp.path_join("script_prima.vbs"), script_vbs)
			if espv != "":
				return espv
	else:
		var so := _origine.path_join("script.vbs")
		if FileAccess.file_exists(so) and script_vbs == _base_script and _base_lingua == "vbs":
			var es2 := _copia(so, sp)
			if es2 != "":
				return es2
		else:
			var es3 := _scrivi_testo(sp, script_vbs)
			if es3 != "":
				return es3
		if script_gd != "":
			var esg3 := _scrivi_testo(tmp.path_join("script_prima.gd"), script_gd)
			if esg3 != "":
				return esg3
	# ME2a: il gioco del tavolo (se vuoto il file non si scrive: _da_saltare toglie quello vecchio)
	if not gioco.is_empty():
		var eg := _scrivi_testo(tmp.path_join("gioco_tps.json"), JSON.stringify(gioco, "\t"))
		if eg != "":
			return eg
	# manifest e mesh: copiati come sono
	var mo := _origine.path_join("manifest.json")
	if FileAccess.file_exists(mo):
		var em2 := _copia(mo, tmp.path_join("manifest.json"))
		if em2 != "":
			return em2
	var md := _origine.path_join("meshes")
	if DirAccess.dir_exists_absolute(md):
		var em3 := _copia_cartella(md, tmp.path_join("meshes"))
		if em3 != "":
			return em3
	# CP5: i modelli importati (cartella temporanea) dei pezzi, solo quelli nominati
	if _cartella_mesh != "":
		var gia := {}
		for nm in pezzi:
			var pz = pezzi[nm]
			if not (pz is Dictionary):
				continue
			var rel := str((pz as Dictionary).get("mesh", ""))
			if rel == "" or gia.has(rel):
				continue
			gia[rel] = true
			var srcm := _cartella_mesh.path_join(rel)
			if FileAccess.file_exists(srcm):
				var em4 := _copia(srcm, tmp.path_join(rel))
				if em4 != "":
					return em4
	# tutto il resto dell'origine (file sconosciuti, .mp3, .PNG, user/, scripts/, ...) byte per byte
	if _origine != "" and DirAccess.dir_exists_absolute(_origine):
		var e4 := _copia_resto(_origine, tmp, _origine)
		if e4 != "":
			return e4
	return ""

func _scrivi_gruppo(dir: String, nm: String, d: Dictionary, mappa: Dictionary, base: Dictionary, orig_dir: String) -> String:
	var fn: String = str(mappa.get(nm, EsportaVPX.sanifica_file(nm) + ".json"))
	var dst := dir.path_join(fn)
	var orig := orig_dir.path_join(fn)
	if mappa.has(nm) and FileAccess.file_exists(orig) and base.has(nm) and d == base[nm]:
		return _copia(orig, dst)
	return _scrivi_testo(dst, EsportaVPX.testo_json(d))

func _scrivi_multimedia(dir: String, dati: Dictionary, mappa: Dictionary, base: Dictionary, sotto: String) -> String:
	for nm in dati:
		var v: Dictionary = dati[nm]
		var fn: String = str(mappa.get(nm, nm + ".json"))
		var dstj := dir.path_join(fn)
		var origj := _origine.path_join(sotto).path_join(fn)
		var json_v: Dictionary = v.get("json", {})
		var uguale := false
		if mappa.has(nm) and FileAccess.file_exists(origj) and base.has(nm) and json_v == base[nm].get("json", {}):
			uguale = true
		var e: String
		if uguale:
			e = _copia(origj, dstj)
		else:
			e = _scrivi_testo(dstj, EsportaVPX.testo_json(json_v))
		if e != "":
			return e
		var fv := str(v.get("file", ""))
		if fv != "":
			var src := str(v.get("src", ""))
			var da_origine := _origine.path_join(sotto).path_join(fv)
			var o := ""
			if src != "" and FileAccess.file_exists(src):
				o = src
			elif FileAccess.file_exists(da_origine):
				o = da_origine
			if o == "":
				# se nel pack aperto la stessa voce non aveva il file (file vuoto nella base), si salva lo stesso
				var bv = base.get(nm, null)
				var mancava_prima: bool = bv is Dictionary and str((bv as Dictionary).get("file", "")) == ""
				if not mancava_prima:
					return "Manca il file di " + str(nm) + ": " + (src if src != "" else da_origine)
			else:
				var e2 := _copia(o, dir.path_join(fv))
				if e2 != "":
					return e2
	return ""

func _scrivi_testo(p: String, testo: String) -> String:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return "Non riesco a scrivere " + p
	f.store_string(testo)
	f.close()
	return ""

func _copia(src: String, dst: String) -> String:
	DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
	var e := DirAccess.copy_absolute(src, dst)
	if e != OK:
		return "Non riesco a copiare " + src + " in " + dst
	return ""

func _copia_cartella(src: String, dst: String) -> String:
	DirAccess.make_dir_recursive_absolute(dst)
	var d := DirAccess.open(src)
	if d == null:
		return "Non riesco ad aprire " + src
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if n != "." and n != "..":
			var q := src.path_join(n)
			if d.current_is_dir():
				var e := _copia_cartella(q, dst.path_join(n))
				if e != "":
					d.list_dir_end()
					return e
			else:
				var e2 := _copia(q, dst.path_join(n))
				if e2 != "":
					d.list_dir_end()
					return e2
		n = d.get_next()
	d.list_dir_end()
	return ""

## Ricopia byte per byte ogni file dell'origine che non è stato già scritto in tmp. Un .json dentro i
## gruppi (parts/, materials/, collections/, renderprobes/) non si ricopia mai: potrebbe essere di una voce tolta.
func _copia_resto(orig: String, tmp: String, dir: String) -> String:
	var d := DirAccess.open(dir)
	if d == null:
		return "Non riesco ad aprire " + dir
	var rel := "" if dir == orig else dir.substr(orig.length() + 1)
	for f in DirAccess.get_files_at(dir):
		var r := str(f) if rel == "" else rel + "/" + str(f)
		if FileAccess.file_exists(tmp.path_join(r)) or _da_saltare(r):
			continue
		var e := _copia(dir.path_join(f), tmp.path_join(r))
		if e != "":
			return e
	for s in DirAccess.get_directories_at(dir):
		var r2 := str(s) if rel == "" else rel + "/" + str(s)
		DirAccess.make_dir_recursive_absolute(tmp.path_join(r2))
		var e2 := _copia_resto(orig, tmp, dir.path_join(s))
		if e2 != "":
			return e2
	return ""

func _da_saltare(rel: String) -> bool:
	if rel == "script.gd" or rel == "script_prima.gd" or rel == "script_prima.vbs" or rel == "gioco_tps.json":
		return true
	for gr in ["images/", "sounds/"]:
		if rel.begins_with(gr):
			return true
	if not rel.ends_with(".json"):
		return false
	for gr in ["parts/", "materials/", "collections/", "renderprobes/"]:
		if rel.begins_with(gr):
			return true
	return false

func _rinomina(a: String, b: String) -> String:
	DirAccess.make_dir_recursive_absolute(b.get_base_dir())
	var e := DirAccess.rename_absolute(a, b)
	if e != OK:
		return "Non riesco a rinominare " + a + " in " + b
	return ""

func _cancella_cartella(p: String) -> String:
	if DirAccess.dir_exists_absolute(p):
		var d := DirAccess.open(p)
		if d == null:
			return "Non riesco ad aprire " + p
		d.list_dir_begin()
		var n := d.get_next()
		while n != "":
			if n != "." and n != "..":
				var q := p.path_join(n)
				if d.current_is_dir():
					var e := _cancella_cartella(q)
					if e != "":
						d.list_dir_end()
						return e
				else:
					if DirAccess.remove_absolute(q) != OK:
						d.list_dir_end()
						return "Non riesco a togliere " + q
			n = d.get_next()
		d.list_dir_end()
		if DirAccess.remove_absolute(p) != OK:
			return "Non riesco a togliere " + p
	elif FileAccess.file_exists(p):
		if DirAccess.remove_absolute(p) != OK:
			return "Non riesco a togliere " + p
	return ""

# ---------------------------------------------------------------- annulla / ripeti

## Unica porta delle modifiche: prima/dopo = nome -> copia del pezzo (o null se non c'era / non c'è più).
## Chiavi che cominciano con SEGNO: tavola, script, ordine, materiale:<nome>, collezione:<nome>.
func _applica(prima: Dictionary, dopo: Dictionary) -> void:
	var p := prima.duplicate(true)
	var d := dopo.duplicate(true)
	_rendi(d)
	modificato = true
	versione += 1
	var nomi: Array = []
	for k in d:
		var ks := str(k)
		if not ks.begins_with(SEGNO):
			nomi.append(ks)
	if not _senza_registrare:
		if _in_gruppo:
			_accumula(p, d)
		else:
			if _pos < _passi.size():
				_passi.resize(_pos)
			_passi.append({"prima": p, "dopo": d})
			_pos += 1
			while _passi.size() > MAX_PASSI:
				_passi.pop_front()
				_pos -= 1
	cambiato.emit(nomi)
	var visti := {}
	for k in d:
		var tt := _tipo_da_chiave(str(k))
		if tt != "" and not visti.has(tt):
			visti[tt] = true
			risorse_cambiate.emit(tt)

func _tipo_da_chiave(ks: String) -> String:
	if not ks.begins_with(SEGNO):
		return ""
	var c := ks.substr(1)
	if c.begins_with("materiale:") or c == "ordine_materiali":
		return "materiale"
	if c.begins_with("immagine:"):
		return "immagine"
	if c.begins_with("suono:"):
		return "suono"
	if c.begins_with("collezione:") or c == "ordine_collezioni":
		return "collezione"
	return ""

func _rendi(dopo: Dictionary) -> void:
	for k in dopo:
		var v = dopo[k]
		var ks := str(k)
		if ks.begins_with(SEGNO):
			var che := ks.substr(1)
			if che == "ordine":
				ordine = (v as Array).duplicate()
			elif che == "tavola":
				tavola = (v as Dictionary).duplicate(true)
			elif che == "script":
				script_vbs = str(v)
			elif che == "script_gd":
				script_gd = str(v)
			elif che == "lingua_script":
				lingua_script = str(v)
			elif che == "gioco":
				# il codice del tavolo non si annulla: nato al primo salvataggio, se sparisse la classifica ripartirebbe da zero
				var cod := str(gioco.get("codice_tavolo", ""))
				gioco = (v as Dictionary).duplicate(true)
				if cod != "":
					gioco["codice_tavolo"] = cod
			elif che.begins_with("materiale:"):
				var nm := che.substr(10)
				if v == null:
					materiali.erase(nm)
				else:
					materiali[nm] = (v as Dictionary).duplicate(true)
			elif che.begins_with("collezione:"):
				var nmc := che.substr(11)
				if v == null:
					collezioni.erase(nmc)
				else:
					collezioni[nmc] = (v as Dictionary).duplicate(true)
			elif che.begins_with("immagine:"):
				var nmi := che.substr(9)
				if v == null:
					immagini.erase(nmi)
				else:
					immagini[nmi] = (v as Dictionary).duplicate(true)
			elif che.begins_with("suono:"):
				var nms := che.substr(6)
				if v == null:
					suoni.erase(nms)
				else:
					suoni[nms] = (v as Dictionary).duplicate(true)
			elif che == "ordine_materiali":
				ordine_materiali = (v as Array).duplicate()
			elif che == "ordine_collezioni":
				ordine_collezioni = (v as Array).duplicate()
		else:
			if v == null:
				pezzi.erase(ks)
				ordine.erase(ks)
			else:
				pezzi[ks] = (v as Dictionary).duplicate(true)
				if not ordine.has(ks):
					ordine.append(ks)

func _accumula(p: Dictionary, d: Dictionary) -> void:
	for k in p:
		if not _gruppo_prima.has(k):
			_gruppo_prima[k] = p[k]
	for k in d:
		_gruppo_dopo[k] = d[k]

func inizia_gruppo() -> void:
	_in_gruppo = true
	_gruppo_prima = {}
	_gruppo_dopo = {}

func fine_gruppo() -> void:
	_in_gruppo = false
	if _gruppo_prima.is_empty() and _gruppo_dopo.is_empty():
		return
	if _pos < _passi.size():
		_passi.resize(_pos)
	_passi.append({"prima": _gruppo_prima, "dopo": _gruppo_dopo})
	_pos += 1
	while _passi.size() > MAX_PASSI:
		_passi.pop_front()
		_pos -= 1
	_gruppo_prima = {}
	_gruppo_dopo = {}

func annulla() -> bool:
	if _in_gruppo or _pos <= 0:
		return false
	_pos -= 1
	var s: Dictionary = _passi[_pos]
	_senza_registrare = true
	_applica(s["dopo"], s["prima"])
	_senza_registrare = false
	return true

func ripeti() -> bool:
	if _in_gruppo or _pos >= _passi.size():
		return false
	var s: Dictionary = _passi[_pos]
	_pos += 1
	_senza_registrare = true
	_applica(s["prima"], s["dopo"])
	_senza_registrare = false
	return true

# ---------------------------------------------------------------- modifiche

## D22: tiene il tipo di prima (int resta int, float resta float) quando il numero e' compatibile.
static func _stesso_tipo(prima, dopo):
	if prima is int and dopo is float:
		if dopo == floorf(dopo) and absf(dopo) < 9.0e15:
			return int(dopo)
		return dopo
	if prima is float and dopo is int:
		return float(dopo)
	return dopo

func _metti(d, parti: PackedStringArray, i: int, valore) -> bool:
	if i >= parti.size():
		return false
	var p := parti[i]
	if d is Dictionary:
		if not (d as Dictionary).has(p):
			return false
		if i == parti.size() - 1:
			d[p] = _stesso_tipo(d[p], valore)
			return true
		return _metti(d[p], parti, i + 1, valore)
	if d is Array:
		if not p.is_valid_int():
			return false
		var idx := int(p)
		if idx < 0 or idx >= (d as Array).size():
			return false
		if i == parti.size() - 1:
			d[idx] = _stesso_tipo(d[idx], valore)
			return true
		return _metti(d[idx], parti, i + 1, valore)
	return false

func imposta(nomi: Array, chiave: String, valore) -> void:
	var parti := chiave.split(".")
	var prima := {}
	var dopo := {}
	for n in nomi:
		var nm := str(n)
		if not pezzi.has(nm):
			continue
		var copia: Dictionary = (pezzi[nm] as Dictionary).duplicate(true)
		var ok := _metti(copia, parti, 0, valore)
		if not ok and parti.size() == 1:
			var k := str(parti[0])
			if not copia.has(k) and (k == "part_group" or _campo_nei_predefiniti(str(copia.get("$type", "")), k)):
				var pd = _valore_predefinito(str(copia.get("$type", "")), k)
				copia[k] = valore if pd == null else _stesso_tipo(pd, valore)
				ok = true
		if ok and str(copia.get("$type", "")) == "dispreel" \
				and chiave in ["reel_count", "width", "height", "reel_spacing"]:
			var va = copia.get("v1")
			var vb = copia.get("v2")
			if va is Dictionary and vb is Dictionary \
					and (va as Dictionary).has("x") and (va as Dictionary).has("y") \
					and (vb as Dictionary).has("x") and (vb as Dictionary).has("y"):
				var m := _misura_rullo(copia)
				vb["x"] = float(va["x"]) + m.x
				vb["y"] = float(va["y"]) + m.y
		if ok and copia != pezzi[nm]:
			prima[nm] = pezzi[nm]
			dopo[nm] = copia
	if dopo.is_empty():
		return
	_applica(prima, dopo)

func _campo_nei_predefiniti(tipo: String, campo: String) -> bool:
	var tipi = _predefiniti().get("tipi", {})
	if not (tipi is Dictionary) or not (tipi as Dictionary).has(tipo):
		return false
	var d = (tipi as Dictionary)[tipo]
	return d is Dictionary and (d as Dictionary).has(campo)

func _valore_predefinito(tipo: String, campo: String):
	var tipi = _predefiniti().get("tipi", {})
	if not (tipi is Dictionary) or not (tipi as Dictionary).has(tipo):
		return null
	var d = (tipi as Dictionary)[tipo]
	if d is Dictionary and (d as Dictionary).has(campo):
		return (d as Dictionary)[campo]
	return null

func _predefiniti() -> Dictionary:
	if _cache_predef.is_empty():
		_cache_predef = _leggi_json(PREDEFINITI)
	return _cache_predef

func _partenza() -> Dictionary:
	if _cache_partenza.is_empty():
		_cache_partenza = _leggi_json(PARTENZA)
	return _cache_partenza

static func _misura_rullo(pz) -> Vector2:
	var n := float(pz.get("reel_count", 0.0))
	var w := float(pz.get("width", 0.0))
	var h := float(pz.get("height", 0.0))
	var s := float(pz.get("reel_spacing", 0.0))
	return Vector2(n * w + n * s + s, h + 2.0 * s)

func _prefisso(tipo: String) -> String:
	match tipo:
		"surface":
			return "Wall"
		"hittarget":
			return "Target"
		"partgroup":
			return "Group"
	return tipo.substr(0, 1).to_upper() + tipo.substr(1)

func _nome_libero(prefisso: String) -> String:
	var i := 1
	while i < 1000000:
		var n := "%s%03d" % [prefisso, i]
		if not pezzi.has(n) and not ordine.has(n):
			return n
		i += 1
	return prefisso + "001"

func aggiungi(tipo: String, pos: Vector2) -> String:
	var tipi: Dictionary = _predefiniti().get("tipi", {})
	if not tipi.has(tipo) or not (tipi[tipo] is Dictionary):
		return ""
	var pezzo: Dictionary = (tipi[tipo] as Dictionary).duplicate(true)
	var part: Dictionary = _partenza().get("tipi", {})
	if part.get(tipo) is Dictionary:
		var valori: Dictionary = part[tipo]
		for campo in valori:
			if pezzo.has(campo):
				pezzo[campo] = valori[campo]
	var nome := _nome_libero(_prefisso(tipo))
	if pezzo.get("center") is Dictionary:
		pezzo["center"]["x"] = pos.x
		pezzo["center"]["y"] = pos.y
	elif pezzo.get("position") is Dictionary:
		pezzo["position"]["x"] = pos.x
		pezzo["position"]["y"] = pos.y
	elif tipo in ["textbox", "dispreel"]:
		# questi due hanno v1 e v2 invece di center: v1 è il punto cliccato, v2 si sposta con la stessa misura
		var va = pezzo.get("v1")
		var vb = pezzo.get("v2")
		if va is Dictionary and vb is Dictionary \
				and (va as Dictionary).has("x") and (va as Dictionary).has("y") \
				and (vb as Dictionary).has("x") and (vb as Dictionary).has("y"):
			var dx := float(vb["x"]) - float(va["x"])
			var dy := float(vb["y"]) - float(va["y"])
			va["x"] = pos.x
			va["y"] = pos.y
			if dx == 0.0 and dy == 0.0:
				if tipo == "textbox":
					dx = 100.0
					dy = 50.0
				elif tipo == "dispreel":
					var m := _misura_rullo(pezzo)
					dx = m.x
					dy = m.y
			vb["x"] = pos.x + dx
			vb["y"] = pos.y + dy
	if tipo in CURVE:
		var modello: Dictionary = DP_BASE
		if pezzo.get("dragpoints") is Array and not (pezzo["dragpoints"] as Array).is_empty():
			modello = pezzo["dragpoints"][0]
		var dps: Array = []
		for o in [Vector2(-50, -50), Vector2(50, -50), Vector2(50, 50), Vector2(-50, 50)]:
			var dp: Dictionary = modello.duplicate(true)
			if not (dp.get("center") is Dictionary):
				dp["center"] = {"x": 0.0, "y": 0.0}
			dp["center"]["x"] = pos.x + o.x
			dp["center"]["y"] = pos.y + o.y
			dps.append(dp)
		pezzo["dragpoints"] = dps
	elif tipo == "ramp":
		var dps2: Array = []
		for o2 in [Vector2(0, -100), Vector2(0, 100)]:
			var dp2: Dictionary = DP_BASE.duplicate(true)
			dp2["center"]["x"] = pos.x + o2.x
			dp2["center"]["y"] = pos.y + o2.y
			dps2.append(dp2)
		pezzo["dragpoints"] = dps2
	_file_pezzi[nome] = EsportaVPX.sanifica_file(nome) + ".json"
	_applica({nome: null}, {nome: pezzo})
	return nome

func cancella(nomi: Array) -> void:
	var prima := {}
	var dopo := {}
	var ord_prima: Array = ordine.duplicate()
	var ord_dopo: Array = ordine.duplicate()
	var tolti: Array = []
	for n in nomi:
		var nm := str(n)
		if not pezzi.has(nm):
			continue
		if bool((pezzi[nm] as Dictionary).get("ui_locked", false)):
			continue
		prima[nm] = pezzi[nm]
		dopo[nm] = null
		ord_dopo.erase(nm)
		tolti.append(nm)
	if dopo.is_empty():
		return
	for cn in collezioni:
		var col: Dictionary = collezioni[cn]
		if not (col.get("parts") is Array):
			continue
		var np: Array = []
		for x in col["parts"]:
			if not tolti.has(str(x)):
				np.append(x)
		if np.size() == (col["parts"] as Array).size():
			continue
		var nc: Dictionary = col.duplicate(true)
		if np.is_empty():
			nc.erase("parts")
		else:
			nc["parts"] = np
		var kc := SEGNO + "collezione:" + str(cn)
		prima[kc] = col
		dopo[kc] = nc
	prima[SEGNO + "ordine"] = ord_prima
	dopo[SEGNO + "ordine"] = ord_dopo
	_applica(prima, dopo)

func imposta_tavola(chiave: String, valore) -> void:
	var t: Dictionary = tavola.duplicate(true)
	if not _metti(t, chiave.split("."), 0, valore) or t == tavola:
		return
	var k := SEGNO + "tavola"
	_applica({k: tavola}, {k: t})

func script() -> String:
	return script_gd if lingua_script == "gd" else script_vbs

func imposta_script(testo: String) -> void:
	if testo == script():
		return
	if lingua_script == "gd":
		var kg := SEGNO + "script_gd"
		_applica({kg: script_gd}, {kg: testo})
	else:
		var k := SEGNO + "script"
		_applica({k: script_vbs}, {k: testo})

## Cambia la lingua dello script; passando a GDScript con script_gd vuoto ci mette il modello nuovo.
func imposta_lingua_script(l: String) -> void:
	var lingua := "gd" if str(l) == "gd" else "vbs"
	if lingua == lingua_script:
		return
	var kl := SEGNO + "lingua_script"
	var prima := {kl: lingua_script}
	var dopo := {kl: lingua}
	if lingua == "gd" and script_gd == "":
		var modello := ""
		if FileAccess.file_exists(MODELLO_GD):
			modello = FileAccess.get_file_as_string(MODELLO_GD)
		if modello != "":
			var kg := SEGNO + "script_gd"
			prima[kg] = script_gd
			dopo[kg] = modello
	_applica(prima, dopo)

## ME2a: imposta un campo del gioco (testi, colori esadecimali, pagine). Ritorna "" se va bene, altrimenti
## l'errore. Valore vuoto = campo tolto; valore uguale = nessun passo in piu'. `nato_qui` non si tocca.
func imposta_gioco(campo: String, valore) -> String:
	var nuovo: Dictionary = gioco.duplicate(true)
	if campo == "pagine":
		if valore == null or (valore is String and valore == "") or (valore is Array and (valore as Array).is_empty()):
			nuovo.erase("pagine")
		elif not valore is Array:
			return "Pagine del gioco non valide: serve un elenco di {titolo, testo}"
		else:
			var pag: Array = []
			var elenco: Array = valore
			for i in elenco.size():
				var e = elenco[i]
				if not e is Dictionary:
					return "Pagina %d del gioco non valida: serve {titolo, testo}" % (i + 1)
				pag.append({"titolo": str((e as Dictionary).get("titolo", "")), "testo": str((e as Dictionary).get("testo", ""))})
			nuovo["pagine"] = pag
	elif campo in GIOCO_TESTI:
		if campo == "crediti":
			if valore == null:
				nuovo.erase(campo)
			else:
				nuovo[campo] = str(valore)
		elif valore == null or str(valore) == "":
			nuovo.erase(campo)
		else:
			nuovo[campo] = str(valore)
	elif campo in GIOCO_COLORI:
		if valore == null or str(valore) == "":
			nuovo.erase(campo)
		elif not valore is String or not Color.html_is_valid(str(valore)):
			return "Colore non valido per %s: %s (serve un colore esadecimale come #rrggbb)" % [campo, str(valore)]
		else:
			nuovo[campo] = Color.html(str(valore)).to_html()
	elif campo == "tab_immagine" or campo == "sfondo_immagine":
		if valore == null or str(valore) == "":
			nuovo.erase(campo)
		else:
			var ki := _chiave_esatta("immagine", str(valore))
			if ki == "":
				var cosa := "del tabellone" if campo == "tab_immagine" else "dello sfondo"
				return "Immagine %s non trovata: %s" % [cosa, str(valore)]
			nuovo[campo] = ki
	elif campo in GIOCO_TABELLE:
		if valore == null or (valore is String and str(valore).strip_edges() == ""):
			nuovo.erase(campo)
		elif not _e_numero(valore):
			return "Valore non numerico per %s: %s (serve un numero da 0 a 100)" % [campo, str(valore)]
		else:
			var n := float(valore)
			if n < 0.0 or n > 100.0:
				return "Valore di %s fuori dai limiti (0-100): %s" % [campo, str(valore)]
			nuovo[campo] = n
			var eff := {}
			for k in GIOCO_TABELLE:
				eff[k] = float(nuovo.get(k, TAB_PRECEDENTE[k]))
			if eff["tab_largo"] < 5.0:
				return "Larghezza del tabellone troppo piccola (almeno 5): " + str(eff["tab_largo"])
			if eff["tab_alto"] < 5.0:
				return "Altezza del tabellone troppo piccola (almeno 5): " + str(eff["tab_alto"])
			if eff["tab_x"] + eff["tab_largo"] > 100.0 + 0.000001 or eff["tab_y"] + eff["tab_alto"] > 100.0 + 0.000001:
				return "Il tabellone esce dalla fascia: sinistra %.2f + larghezza %.2f, alto %.2f + altezza %.2f (massimo 100)" % [
					eff["tab_x"], eff["tab_largo"], eff["tab_y"], eff["tab_alto"]]
	elif campo == "licenze":
		if valore == null or (valore is Dictionary and (valore as Dictionary).is_empty()):
			nuovo.erase("licenze")
		elif not valore is Dictionary:
			return "Licenze non valide: serve un elenco {chiave: {autore, fonte, licenza, modifiche}}"
		else:
			nuovo["licenze"] = (valore as Dictionary).duplicate(true)
	else:
		return "Campo del gioco sconosciuto: " + campo
	if nuovo == gioco:
		return ""
	var k := SEGNO + "gioco"
	_applica({k: gioco.duplicate(true)}, {k: nuovo})
	return ""

func imposta_materiale(nome: String, chiave: String, valore) -> void:
	if not materiali.has(nome):
		return
	var m: Dictionary = (materiali[nome] as Dictionary).duplicate(true)
	if not _metti(m, chiave.split("."), 0, valore) or m == materiali[nome]:
		return
	var k := SEGNO + "materiale:" + nome
	_applica({k: materiali[nome]}, {k: m})

# ---------------------------------------------------------------- trasformazioni, copia, rinomina

const CAMPI_ANGOLO := ["rotation", "orientation", "rot_z", "rotation_z", "prim_rot1_z"]

func _e_numero(v) -> bool:
	return v is float or v is int

## Riferimenti ai dizionari punto del pezzo (center, position, dragpoints[].center).
func _punti_pezzo(pz: Dictionary) -> Array:
	var out: Array = []
	for k in ["center", "position", "v1", "v2"]:
		if pz.get(k) is Dictionary and (pz[k] as Dictionary).has("x") and (pz[k] as Dictionary).has("y"):
			out.append(pz[k])
	if pz.get("dragpoints") is Array:
		for dp in pz["dragpoints"]:
			if dp is Dictionary and (dp as Dictionary).get("center") is Dictionary \
					and (dp["center"] as Dictionary).has("x") and (dp["center"] as Dictionary).has("y"):
				out.append(dp["center"])
	return out

## Campi angolo del pezzo: per il flipper start_angle ed end_angle, altrimenti il primo che ha.
func _campi_angolo(pz: Dictionary) -> Array:
	var tipo := str(pz.get("$type", ""))
	# VPX: queste curve/pezzi si girano solo coi punti (RotatePoints), non con un campo angolo.
	if tipo in ["rubber", "flasher", "surface", "ramp", "light"]:
		return []
	if tipo == "flipper":
		var fl: Array = []
		for k in ["start_angle", "end_angle"]:
			if _e_numero(pz.get(k)):
				fl.append(k)
		return fl
	for k in CAMPI_ANGOLO:
		if _e_numero(pz.get(k)):
			return [k]
	return []

func sposta(nomi: Array, scarto: Vector2) -> void:
	var prima := {}
	var dopo := {}
	for n in nomi:
		var nm := str(n)
		if not pezzi.has(nm):
			continue
		var pz: Dictionary = pezzi[nm]
		if bool(pz.get("ui_locked", false)):
			continue
		var copia: Dictionary = pz.duplicate(true)
		for pt in _punti_pezzo(copia):
			pt["x"] = float(pt["x"]) + scarto.x
			pt["y"] = float(pt["y"]) + scarto.y
		if copia != pz:
			prima[nm] = pz
			dopo[nm] = copia
	if dopo.is_empty():
		return
	_applica(prima, dopo)

func ruota(nomi: Array, gradi: float, centro: Vector2) -> void:
	var rad := deg_to_rad(gradi)
	var prima := {}
	var dopo := {}
	for n in nomi:
		var nm := str(n)
		if not pezzi.has(nm):
			continue
		var pz: Dictionary = pezzi[nm]
		if bool(pz.get("ui_locked", false)):
			continue
		var copia: Dictionary = pz.duplicate(true)
		for pt in _punti_pezzo(copia):
			var v := centro + (Vector2(float(pt["x"]), float(pt["y"])) - centro).rotated(rad)
			pt["x"] = v.x
			pt["y"] = v.y
		for k in _campi_angolo(copia):
			copia[k] = float(copia[k]) + gradi
		if copia != pz:
			prima[nm] = pz
			dopo[nm] = copia
	if dopo.is_empty():
		return
	_applica(prima, dopo)

func _scala_componenti(v, s: float):
	if v is Dictionary:
		var d: Dictionary = v
		for k in d:
			if _e_numero(d[k]):
				d[k] = float(d[k]) * s
		return d
	if v is Array:
		var a: Array = v
		for i in a.size():
			if _e_numero(a[i]):
				a[i] = float(a[i]) * s
		return a
	if _e_numero(v):
		return float(v) * s
	return v

func scala(nomi: Array, sx: float, sy: float, centro: Vector2) -> void:
	var prima := {}
	var dopo := {}
	var uguali := sx == sy
	for n in nomi:
		var nm := str(n)
		if not pezzi.has(nm):
			continue
		var pz: Dictionary = pezzi[nm]
		if bool(pz.get("ui_locked", false)):
			continue
		var copia: Dictionary = pz.duplicate(true)
		for pt in _punti_pezzo(copia):
			pt["x"] = centro.x + (float(pt["x"]) - centro.x) * sx
			pt["y"] = centro.y + (float(pt["y"]) - centro.y) * sy
		if uguali:
			for k in ["radius", "length", "mesh_radius"]:
				if _e_numero(copia.get(k)):
					copia[k] = float(copia[k]) * sx
			if copia.has("size"):
				copia["size"] = _scala_componenti(copia["size"], sx)
		if copia != pz:
			prima[nm] = pz
			dopo[nm] = copia
	if dopo.is_empty():
		return
	_applica(prima, dopo)

func _angolo_360(v: float) -> float:
	while v > 360.0:
		v -= 360.0
	while v < -360.0:
		v += 360.0
	return v

func specchia(nomi: Array, asse_x: bool, centro: Vector2) -> void:
	var prima := {}
	var dopo := {}
	for n in nomi:
		var nm := str(n)
		if not pezzi.has(nm):
			continue
		var pz: Dictionary = pezzi[nm]
		if bool(pz.get("ui_locked", false)):
			continue
		var copia: Dictionary = pz.duplicate(true)
		var tipo := str(copia.get("$type", ""))
		for pt in _punti_pezzo(copia):
			if asse_x:
				pt["x"] = 2.0 * centro.x - float(pt["x"])
			else:
				pt["y"] = 2.0 * centro.y - float(pt["y"])
		if copia.get("dragpoints") is Array:
			var dps: Array = copia["dragpoints"]
			var sl_old: Array = []
			if tipo in CURVE:
				for dp in dps:
					if dp is Dictionary:
						sl_old.append((dp as Dictionary).get("slingshot"))
					else:
						sl_old.append(null)
			dps.reverse()
			if tipo in CURVE and sl_old.size() == dps.size():
				var n_p := dps.size()
				for j in n_p:
					var da: int = (n_p - 2 - j + n_p) % n_p
					if dps[j] is Dictionary and sl_old[da] != null:
						dps[j]["slingshot"] = sl_old[da]
		if tipo in ["textbox", "dispreel"] and copia.get("v1") is Dictionary and copia.get("v2") is Dictionary:
			var va: Dictionary = copia["v1"]
			var vb: Dictionary = copia["v2"]
			var x1 := minf(float(va["x"]), float(vb["x"]))
			var y1 := minf(float(va["y"]), float(vb["y"]))
			var x2 := maxf(float(va["x"]), float(vb["x"]))
			var y2 := maxf(float(va["y"]), float(vb["y"]))
			va["x"] = x1
			va["y"] = y1
			vb["x"] = x2
			vb["y"] = y2
		for k in _campi_angolo(copia):
			if asse_x:
				copia[k] = -float(copia[k])
			else:
				copia[k] = _angolo_360(180.0 - float(copia[k]))
		if copia != pz:
			prima[nm] = pz
			dopo[nm] = copia
	if dopo.is_empty():
		return
	_applica(prima, dopo)

func _base_copia(nm: String) -> String:
	var i := nm.length()
	while i > 0 and nm[i - 1] >= "0" and nm[i - 1] <= "9":
		i -= 1
	var b := nm.substr(0, i)
	return b if b != "" else "Part"

func _nome_usato(n: String, extra := {}) -> bool:
	var nl := n.to_lower()
	for k in pezzi:
		if str(k).to_lower() == nl:
			return true
	for k in ordine:
		if str(k).to_lower() == nl:
			return true
	for k in extra:
		if not str(k).begins_with(SEGNO) and str(k).to_lower() == nl:
			return true
	return false

func duplica(nomi: Array, scarto: Vector2) -> Array:
	var prima := {}
	var dopo := {}
	var nuovi: Array = []
	for n in nomi:
		var nm := str(n)
		if not pezzi.has(nm):
			continue
		var base := _base_copia(nm)
		var nuovo := ""
		var i := 1
		while i < 1000000:
			var cand := "%s%03d" % [base, i]
			if not _nome_usato(cand, dopo):
				nuovo = cand
				break
			i += 1
		if nuovo == "":
			continue
		var copia: Dictionary = (pezzi[nm] as Dictionary).duplicate(true)
		for pt in _punti_pezzo(copia):
			pt["x"] = float(pt["x"]) + scarto.x
			pt["y"] = float(pt["y"]) + scarto.y
		prima[nuovo] = null
		dopo[nuovo] = copia
		_file_pezzi[nuovo] = EsportaVPX.sanifica_file(nuovo) + ".json"
		nuovi.append(nuovo)
	if dopo.is_empty():
		return nuovi
	_applica(prima, dopo)
	return nuovi

func _e_lettera(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z")

func rinomina(vecchio: String, nuovo: String) -> String:
	if not pezzi.has(vecchio):
		return "Il pezzo non esiste: " + vecchio
	if nuovo == "":
		return "Il nome non può essere vuoto"
	if nuovo.length() > 31:
		return "Il nome è troppo lungo (massimo 31 caratteri)"
	if not _e_lettera(nuovo[0]):
		return "Il nome deve cominciare con una lettera"
	for i in nuovo.length():
		var c := nuovo[i]
		if not (_e_lettera(c) or (c >= "0" and c <= "9") or c == "_"):
			return "Il nome può avere solo lettere, cifre e _"
	if nuovo == vecchio:
		return ""
	var nl := nuovo.to_lower()
	for k in pezzi:
		if str(k) != vecchio and str(k).to_lower() == nl:
			return "Esiste già un pezzo chiamato " + nuovo
	for k in ordine:
		if str(k) != vecchio and str(k).to_lower() == nl:
			return "Esiste già un pezzo chiamato " + nuovo
	var prima := {}
	var dopo := {}
	var pz_old: Dictionary = pezzi[vecchio]
	prima[vecchio] = pz_old
	dopo[vecchio] = null
	var copia: Dictionary = pz_old.duplicate(true)
	if copia.has("surface") and str(copia["surface"]) == vecchio:
		copia["surface"] = nuovo
	if copia.has("part_group") and str(copia["part_group"]) == vecchio:
		copia["part_group"] = nuovo
	prima[nuovo] = null
	dopo[nuovo] = copia
	for nm in ordine:
		if nm == vecchio or not pezzi.has(nm):
			continue
		var pz: Dictionary = pezzi[nm]
		var c2: Dictionary = pz.duplicate(true)
		var tocca := false
		if c2.has("surface") and str(c2["surface"]) == vecchio:
			c2["surface"] = nuovo
			tocca = true
		if c2.has("part_group") and str(c2["part_group"]) == vecchio:
			c2["part_group"] = nuovo
			tocca = true
		if tocca:
			prima[nm] = pz
			dopo[nm] = c2
	for cn in collezioni:
		var col: Dictionary = collezioni[cn]
		if not (col.get("parts") is Array) or not (col["parts"] as Array).has(vecchio):
			continue
		var nc: Dictionary = col.duplicate(true)
		var np: Array = []
		for x in nc["parts"]:
			np.append(nuovo if str(x) == vecchio else x)
		nc["parts"] = np
		var kc := SEGNO + "collezione:" + str(cn)
		prima[kc] = col
		dopo[kc] = nc
	var ord_prima: Array = ordine.duplicate()
	var ord_dopo: Array = []
	for x in ordine:
		ord_dopo.append(nuovo if str(x) == vecchio else x)
	prima[SEGNO + "ordine"] = ord_prima
	dopo[SEGNO + "ordine"] = ord_dopo
	_file_pezzi[nuovo] = EsportaVPX.sanifica_file(nuovo) + ".json"
	if selezione.has(vecchio):
		var sel_nuova: Array = []
		for x in selezione:
			sel_nuova.append(nuovo if str(x) == vecchio else x)
		selezione = sel_nuova
		selezione_cambiata.emit()
	_applica(prima, dopo)
	return ""

# ---------------------------------------------------------------- selezione e letture

func seleziona(nomi: Array, aggiungi := false) -> void:
	if not aggiungi:
		selezione = nomi.duplicate()
	else:
		for n in nomi:
			if not selezione.has(n):
				selezione.append(n)
	selezione_cambiata.emit()

func superfici() -> Array:
	var out: Array = []
	for nm in ordine:
		if not pezzi.has(nm):
			continue
		var pz: Dictionary = pezzi[nm]
		var t := str(pz.get("$type", ""))
		if t == "surface" or t == "ramp":
			var copia: Dictionary = pz.duplicate(true)
			copia["name"] = str(nm)
			out.append(copia)
	return out

## CP5: la cartella da cui leggere `pezzo.mesh`: quella temporanea se lì il file esiste, altrimenti l'origine.
func cartella_mesh(pezzo: Dictionary) -> String:
	var rel := str(pezzo.get("mesh", ""))
	if _cartella_mesh != "" and rel != "" and FileAccess.file_exists(_cartella_mesh.path_join(rel)):
		return _cartella_mesh
	return _origine

func _prepara_cartella_mesh() -> String:
	if _cartella_mesh == "":
		_cartella_mesh = "user://pro/mesh_nuove".path_join(
			"%d_%d" % [Time.get_ticks_usec(), get_instance_id()]).simplify_path()
	DirAccess.make_dir_recursive_absolute(_cartella_mesh.path_join("meshes"))
	return _cartella_mesh

## CP5: importa un modello OBJ o GLB in una Primitiva (in_metri vale per i soli OBJ in metri).
## "" = riuscito, altrimenti il motivo.
func importa_mesh(nome: String, file: String, in_metri := false) -> String:
	if not pezzi.has(nome):
		return "Il pezzo non esiste: " + nome
	var pz: Dictionary = pezzi[nome]
	if str(pz.get("$type", "")) != "primitive":
		return "Il pezzo non è una Primitiva: " + nome
	var ext := file.get_extension().to_lower()
	if ext != "obj" and ext != "glb":
		return "Formato non supportato (solo .obj o .glb): " + file.get_file()
	if not FileAccess.file_exists(file):
		return "File mancante: " + file
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null:
		return "File illeggibile: " + file
	f.close()
	var temp := _prepara_cartella_mesh()
	# nome file ripulito, con _2, _3... se esiste già in temporanea o nell'origine
	var base := MeshPro._sanitize_file_name(nome)
	var cand := base + ".glb"
	var n := 2
	while FileAccess.file_exists(temp.path_join("meshes").path_join(cand)) \
			or (_origine != "" and FileAccess.file_exists(_origine.path_join("meshes").path_join(cand))):
		cand = "%s_%d.glb" % [base, n]
		n += 1
	var dst := temp.path_join("meshes").path_join(cand)
	if ext == "obj":
		var m: Dictionary = MeshPro.da_obj(file, in_metri)
		if m.is_empty() or not (m.get("indici", null) is PackedInt32Array) \
				or (m["indici"] as PackedInt32Array).is_empty():
			return "Il file OBJ non contiene triangoli: " + file
		if not MeshPro.scrivi(dst, m):
			if FileAccess.file_exists(dst):
				DirAccess.remove_absolute(dst)
			return "Non riesco a scrivere il modello: " + dst
	else:
		var e := _copia(file, dst)
		if e != "":
			return e
		var m2: Dictionary = MeshPro.leggi(temp, {"mesh": "meshes/" + cand})
		if m2.is_empty() or not (m2.get("indici", null) is PackedInt32Array) \
				or (m2["indici"] as PackedInt32Array).is_empty():
			DirAccess.remove_absolute(dst)
			return "Il file GLB non si legge o non contiene triangoli: " + file
	# un solo passo di annulla
	var prima: Dictionary = pz.duplicate(true)
	var dopo: Dictionary = pz.duplicate(true)
	dopo["use_mesh"] = true
	dopo["mesh"] = "meshes/" + cand
	if not bool(pz.get("use_mesh", false)):
		var sz: Dictionary = {}
		if pz.get("size") is Dictionary:
			sz = (pz["size"] as Dictionary).duplicate(true)
		sz["x"] = 1.0
		sz["y"] = 1.0
		sz["z"] = 1.0
		dopo["size"] = sz
	inizia_gruppo()
	_applica({nome: prima}, {nome: dopo})
	fine_gruppo()
	return ""

func origine() -> String:
	return _origine

func per_geometria() -> Dictionary:
	var mats: Array = []
	for nm in materiali:
		var m: Dictionary = (materiali[nm] as Dictionary).duplicate(true)
		m["name"] = nm
		mats.append(m)
	return {
		"left": tavola.get("left", 0.0),
		"top": tavola.get("top", 0.0),
		"right": tavola.get("right", 0.0),
		"bottom": tavola.get("bottom", 0.0),
		"materiali": mats,
		"immagini": immagini.keys(),
		"superfici": superfici(),
	}

# ---------------------------------------------------------------- risorse (materiali, immagini, suoni, collezioni)

const MATERIALE_BASE := {
	"$type": "material", "type": 0, "wrap_lighting": 0.5, "roughness": 0.5,
	"glossy_image_lerp": 1.0, "thickness": 0.05, "edge": 1.0, "edge_alpha": 1.0,
	"opacity": 1.0, "base_color": 0xFFFFFF, "glossy_color": 0xFFFFFF,
	"clearcoat_color": 0xFFFFFF, "refraction_tint": 16777215,
	"is_opacity_active": false, "elasticity": 0.0, "elasticity_falloff": 0.0,
	"friction": 0.0, "scatter_angle": 0.0,
}
const COLLEZIONE_BASE := {
	"$type": "collection", "fire_events": false, "stop_single_events": false, "group_elements": true,
}

func _chiave_segno(tipo: String, nome: String) -> String:
	match tipo:
		"materiale": return SEGNO + "materiale:" + nome
		"immagine": return SEGNO + "immagine:" + nome
		"suono": return SEGNO + "suono:" + nome
		"collezione": return SEGNO + "collezione:" + nome
	return ""

func _sotto_risorsa(tipo: String) -> String:
	match tipo:
		"materiale": return "material"
		"immagine": return "image"
		"suono": return "sound"
	return ""

func _chiave_esatta(tipo: String, nome: String) -> String:
	var d: Dictionary = {}
	match tipo:
		"materiale": d = materiali
		"immagine": d = immagini
		"suono": d = suoni
		"collezione": d = collezioni
		_: return ""
	if d.has(nome):
		return nome
	var nl := nome.to_lower()
	for k in d:
		if str(k).to_lower() == nl:
			return str(k)
	return ""

func _risorsa_esiste(tipo: String, nome: String) -> bool:
	return _chiave_esatta(tipo, nome) != ""

func _risorsa_grezza(tipo: String, nome: String) -> Dictionary:
	match tipo:
		"materiale": return materiali[nome]
		"immagine": return immagini[nome]
		"suono": return suoni[nome]
		"collezione": return collezioni[nome]
	return {}

func _nome_risorsa_libero(tipo: String, base: String) -> String:
	var b := base.strip_edges()
	if b == "":
		match tipo:
			"materiale": b = "Materiale"
			"immagine": b = "Immagine"
			"suono": b = "Suono"
			"collezione": b = "Collezione"
	if not _risorsa_esiste(tipo, b):
		return b
	var i := 2
	while i < 1000000:
		var c := "%s%d" % [b, i]
		if not _risorsa_esiste(tipo, c):
			return c
		i += 1
	return b + "_2"

func _risorsa_aggiungi(tipo: String, nome: String, valore: Dictionary) -> void:
	var k := _chiave_segno(tipo, nome)
	var prima := {k: null}
	var dopo := {k: valore.duplicate(true)}
	if tipo == "materiale":
		prima[SEGNO + "ordine_materiali"] = ordine_materiali.duplicate()
		var om: Array = ordine_materiali.duplicate()
		om.append(nome)
		dopo[SEGNO + "ordine_materiali"] = om
	elif tipo == "collezione":
		prima[SEGNO + "ordine_collezioni"] = ordine_collezioni.duplicate()
		var oc: Array = ordine_collezioni.duplicate()
		oc.append(nome)
		dopo[SEGNO + "ordine_collezioni"] = oc
	_applica(prima, dopo)

func _percorso_file_risorsa(tipo: String, entry: Dictionary) -> String:
	var src := str(entry.get("src", ""))
	if src != "" and FileAccess.file_exists(src):
		return src
	var fv := str(entry.get("file", ""))
	if fv == "":
		return ""
	var sotto := "images" if tipo == "immagine" else "sounds"
	var p := _origine.path_join(sotto).path_join(fv)
	if FileAccess.file_exists(p):
		return p
	return ""

func _sostituisci_campi(v, sotto: String, vecchio: String, nuovo: String, dentro := false) -> Array:
	if v is Dictionary:
		var d: Dictionary = (v as Dictionary).duplicate(true)
		var tocca := false
		for k in d:
			var r = _sostituisci_campi(d[k], sotto, vecchio, nuovo, dentro or str(k).findn(sotto) >= 0)
			if r[0]:
				d[k] = r[1]
				tocca = true
		return [tocca, d]
	if v is Array:
		var a: Array = []
		var tocca2 := false
		for x in v:
			var r2 = _sostituisci_campi(x, sotto, vecchio, nuovo, dentro)
			if r2[0]:
				tocca2 = true
			a.append(r2[1])
		return [tocca2, a]
	if dentro and v is String and str(v) == vecchio:
		return [true, nuovo]
	return [false, v]

func _campi_citano(v, sotto: String, nome: String, dentro := false) -> bool:
	if v is Dictionary:
		for k in v:
			if _campi_citano(v[k], sotto, nome, dentro or str(k).findn(sotto) >= 0):
				return true
		return false
	if v is Array:
		for x in v:
			if _campi_citano(x, sotto, nome, dentro):
				return true
		return false
	return dentro and v is String and str(v) == nome

func aggiungi_risorsa(tipo: String, nome: String, file := "") -> String:
	if not ["materiale", "immagine", "suono", "collezione"].has(tipo):
		return ""
	var nm := _nome_risorsa_libero(tipo, nome)
	match tipo:
		"materiale":
			_risorsa_aggiungi(tipo, nm, MATERIALE_BASE)
			return nm
		"collezione":
			_risorsa_aggiungi(tipo, nm, COLLEZIONE_BASE)
			return nm
		"immagine":
			if file == "" or not FileAccess.file_exists(file):
				return ""
			var ext := file.get_extension().to_lower()
			if not ["png", "jpg", "jpeg", "webp"].has(ext):
				return ""
			var img := Image.new()
			if img.load(file) != OK:
				return ""
			var sic := _al_sicuro(file)
			if sic == "":
				return ""
			var fn := EsportaVPX.sanifica_file(nm) + "." + ext
			var j := {
				"$type": "image", "import_path": fn, "width": img.get_width(),
				"height": img.get_height(), "alpha_test": 1.0,
				"opaque": img.detect_alpha() == Image.ALPHA_NONE,
			}
			_file_immagini[nm] = EsportaVPX.sanifica_file(nm) + ".json"
			_risorsa_aggiungi(tipo, nm, {"json": j, "file": fn, "src": sic})
			return nm
		"suono":
			if file == "" or not FileAccess.file_exists(file):
				return ""
			var ext2 := file.get_extension().to_lower()
			if not ["wav", "ogg", "mp3"].has(ext2):
				return ""
			var fa := FileAccess.open(file, FileAccess.READ)
			if fa == null:
				return ""
			fa.close()
			var sic2 := _al_sicuro(file)
			if sic2 == "":
				return ""
			var fn2 := EsportaVPX.sanifica_file(nm) + "." + ext2
			var j2 := {
				"$type": "sound", "import_path": fn2, "output_target": "playfield",
				"volume_offset": 0, "left_right_offset": 0, "rear_front_offset": 0,
			}
			_file_suoni[nm] = EsportaVPX.sanifica_file(nm) + ".json"
			_risorsa_aggiungi(tipo, nm, {"json": j2, "file": fn2, "src": sic2})
			return nm
	return ""

func togli_risorsa(tipo: String, nome: String) -> void:
	var kv := _chiave_esatta(tipo, nome)
	if kv == "":
		return
	var ks := _chiave_segno(tipo, kv)
	var grezza: Dictionary = _risorsa_grezza(tipo, kv).duplicate(true)
	if tipo == "immagine" or tipo == "suono":
		var pp := _percorso_file_risorsa(tipo, grezza)
		var sic := _al_sicuro(pp) if pp != "" else ""
		if sic != "":
			grezza["src"] = sic
	var prima := {ks: grezza}
	var dopo := {ks: null}
	if tipo == "materiale":
		prima[SEGNO + "ordine_materiali"] = ordine_materiali.duplicate()
		var om: Array = ordine_materiali.duplicate()
		om.erase(kv)
		dopo[SEGNO + "ordine_materiali"] = om
	elif tipo == "collezione":
		prima[SEGNO + "ordine_collezioni"] = ordine_collezioni.duplicate()
		var oc: Array = ordine_collezioni.duplicate()
		oc.erase(kv)
		dopo[SEGNO + "ordine_collezioni"] = oc
	if tipo == "immagine":
		var g_tab: Dictionary = gioco.duplicate(true)
		var g_cambia := false
		for campo in ["tab_immagine", "sfondo_immagine"]:
			if str(g_tab.get(campo, "")) == kv:
				g_tab.erase(campo)
				g_cambia = true
		if g_cambia:
			prima[SEGNO + "gioco"] = gioco.duplicate(true)
			dopo[SEGNO + "gioco"] = g_tab
	_applica(prima, dopo)

func rinomina_risorsa(tipo: String, nome: String, nuovo: String) -> String:
	if not ["materiale", "immagine", "suono", "collezione"].has(tipo):
		return "Tipo di risorsa sconosciuto: " + tipo
	var kv := _chiave_esatta(tipo, nome)
	if kv == "":
		return "La risorsa non esiste: " + nome
	var nn := nuovo.strip_edges()
	if nn == "":
		return "Il nome non può essere vuoto"
	if nn == kv:
		return ""
	var nl := nn.to_lower()
	if nl != kv.to_lower() and _risorsa_esiste(tipo, nn):
		return "Esiste già una risorsa chiamata " + nn
	var prima := {}
	var dopo := {}
	var ks_v := _chiave_segno(tipo, kv)
	var ks_n := _chiave_segno(tipo, nn)
	var grezza: Dictionary = _risorsa_grezza(tipo, kv).duplicate(true)
	prima[ks_v] = _risorsa_grezza(tipo, kv)
	dopo[ks_v] = null
	prima[ks_n] = null
	if tipo == "materiale":
		prima[SEGNO + "ordine_materiali"] = ordine_materiali.duplicate()
		var om: Array = []
		for x in ordine_materiali:
			om.append(nn if str(x) == kv else x)
		dopo[SEGNO + "ordine_materiali"] = om
	elif tipo == "collezione":
		prima[SEGNO + "ordine_collezioni"] = ordine_collezioni.duplicate()
		var oc: Array = []
		for x in ordine_collezioni:
			oc.append(nn if str(x) == kv else x)
		dopo[SEGNO + "ordine_collezioni"] = oc
	else:
		var old_file := str(grezza.get("file", ""))
		var ext := old_file.get_extension().to_lower()
		var src := _percorso_file_risorsa(tipo, grezza)
		if ext == "":
			ext = src.get_extension().to_lower()
		var sic := _al_sicuro(src) if src != "" else ""
		var new_file := EsportaVPX.sanifica_file(nn) + ("." + ext if ext != "" else "")
		var jj: Dictionary = grezza.get("json", {}).duplicate(true)
		jj["import_path"] = new_file
		var vecchia := _risorsa_grezza(tipo, kv).duplicate(true)
		if sic != "":
			vecchia["src"] = sic
		prima[ks_v] = vecchia
		var entry := {"json": jj, "file": new_file}
		if sic != "":
			entry["src"] = sic
		grezza = entry
		if tipo == "immagine":
			_file_immagini[nn] = EsportaVPX.sanifica_file(nn) + ".json"
		else:
			_file_suoni[nn] = EsportaVPX.sanifica_file(nn) + ".json"
	dopo[ks_n] = grezza
	var sotto := _sotto_risorsa(tipo)
	if sotto != "":
		for nm in pezzi:
			var r = _sostituisci_campi(pezzi[nm], sotto, kv, nn)
			if r[0]:
				prima[nm] = pezzi[nm]
				dopo[nm] = r[1]
		var rt = _sostituisci_campi(tavola, sotto, kv, nn)
		if rt[0]:
			prima[SEGNO + "tavola"] = tavola
			dopo[SEGNO + "tavola"] = rt[1]
		for mn in materiali:
			if tipo == "materiale" and str(mn) == kv:
				continue
			var rm = _sostituisci_campi(materiali[mn], sotto, kv, nn)
			if rm[0]:
				var km := _chiave_segno("materiale", str(mn))
				prima[km] = materiali[mn]
				dopo[km] = rm[1]
	if tipo == "immagine":
		var g_tab: Dictionary = gioco.duplicate(true)
		var g_cambia := false
		for campo in ["tab_immagine", "sfondo_immagine"]:
			if str(g_tab.get(campo, "")) == kv:
				g_tab[campo] = nn
				g_cambia = true
		if g_cambia:
			prima[SEGNO + "gioco"] = gioco.duplicate(true)
			dopo[SEGNO + "gioco"] = g_tab
	_applica(prima, dopo)
	return ""

func duplica_risorsa(tipo: String, nome: String) -> String:
	if not ["materiale", "immagine", "suono", "collezione"].has(tipo):
		return ""
	var kv := _chiave_esatta(tipo, nome)
	if kv == "":
		return ""
	var nn := _nome_risorsa_libero(tipo, kv)
	var grezza: Dictionary = _risorsa_grezza(tipo, kv).duplicate(true)
	match tipo:
		"materiale":
			_risorsa_aggiungi(tipo, nn, grezza)
		"collezione":
			_risorsa_aggiungi(tipo, nn, grezza)
		"immagine", "suono":
			var old_file := str(grezza.get("file", ""))
			var ext := old_file.get_extension().to_lower()
			var src := _percorso_file_risorsa(tipo, grezza)
			if ext == "" and src != "":
				ext = src.get_extension().to_lower()
			var sic := _al_sicuro(src) if src != "" else ""
			var new_file := EsportaVPX.sanifica_file(nn) + ("." + ext if ext != "" else "")
			var jj: Dictionary = grezza.get("json", {}).duplicate(true)
			jj["import_path"] = new_file
			var entry := {"json": jj, "file": new_file}
			if sic != "":
				entry["src"] = sic
			if tipo == "immagine":
				_file_immagini[nn] = EsportaVPX.sanifica_file(nn) + ".json"
			else:
				_file_suoni[nn] = EsportaVPX.sanifica_file(nn) + ".json"
			_risorsa_aggiungi(tipo, nn, entry)
	return nn

func sostituisci_file(tipo: String, nome: String, file: String) -> bool:
	if tipo != "immagine" and tipo != "suono":
		return false
	var kv := _chiave_esatta(tipo, nome)
	if kv == "":
		return false
	if file == "" or not FileAccess.file_exists(file):
		return false
	var ext := file.get_extension().to_lower()
	var ext_ok: Array = ["png", "jpg", "jpeg", "webp"] if tipo == "immagine" else ["wav", "ogg", "mp3"]
	if not ext_ok.has(ext):
		return false
	var vecchia: Dictionary = (immagini[kv] if tipo == "immagine" else suoni[kv]).duplicate(true)
	var vecchio_p := _percorso_file_risorsa(tipo, vecchia)
	var vecchio_s := _al_sicuro(vecchio_p) if vecchio_p != "" else ""
	if vecchio_s != "":
		vecchia["src"] = vecchio_s
	var entry: Dictionary = vecchia.duplicate(true)
	var jj: Dictionary = (entry.get("json", {}) as Dictionary).duplicate(true)
	if tipo == "immagine":
		var img := Image.new()
		if img.load(file) != OK:
			return false
		jj["width"] = img.get_width()
		jj["height"] = img.get_height()
		jj["opaque"] = img.detect_alpha() == Image.ALPHA_NONE
	else:
		var fa := FileAccess.open(file, FileAccess.READ)
		if fa == null:
			return false
		fa.close()
	var sic := _al_sicuro(file)
	if sic == "":
		return false
	var nf := EsportaVPX.sanifica_file(kv) + "." + ext
	jj["import_path"] = nf
	entry["json"] = jj
	entry["file"] = nf
	entry["src"] = sic
	var ks := _chiave_segno(tipo, kv)
	_applica({ks: vecchia}, {ks: entry})
	return true

func imposta_risorsa(tipo: String, nome: String, chiave: String, valore) -> void:
	if not ["materiale", "immagine", "suono", "collezione"].has(tipo):
		return
	var kv := _chiave_esatta(tipo, nome)
	if kv == "":
		return
	var parti := chiave.split(".")
	var ks := _chiave_segno(tipo, kv)
	var vecchia: Dictionary = _risorsa_grezza(tipo, kv)
	var nuova: Dictionary = vecchia.duplicate(true)
	var chiaro: Dictionary
	if tipo == "immagine" or tipo == "suono":
		chiaro = (nuova.get("json", {}) as Dictionary).duplicate(true)
		var ok := _metti(chiaro, parti, 0, valore)
		if not ok and parti.size() == 1 and not chiaro.has(str(parti[0])):
			chiaro[str(parti[0])] = valore
			ok = true
		if not ok or chiaro == nuova.get("json", {}):
			return
		nuova["json"] = chiaro
	else:
		var ok2 := _metti(nuova, parti, 0, valore)
		if not ok2 and parti.size() == 1 and not nuova.has(str(parti[0])):
			nuova[str(parti[0])] = valore
			ok2 = true
		if not ok2 or nuova == vecchia:
			return
	_applica({ks: vecchia}, {ks: nuova})

func usi(tipo: String, nome: String) -> Array:
	var out: Array = []
	var sotto := _sotto_risorsa(tipo)
	if sotto == "":
		return out
	for nm in ordine:
		if pezzi.has(nm) and not out.has(str(nm)) and _campi_citano(pezzi[nm], sotto, nome):
			out.append(str(nm))
	for nm in pezzi:
		if not out.has(str(nm)) and _campi_citano(pezzi[nm], sotto, nome):
			out.append(str(nm))
	var tt: Dictionary = tavola.duplicate(true)
	for k in ["parts", "materials", "collections", "renderprobes", "images", "sounds"]:
		tt.erase(k)
	if _campi_citano(tt, sotto, nome):
		out.append("table")
	if tipo == "immagine" or tipo == "suono":
		if script().to_lower().contains("\"" + nome.to_lower() + "\""):
			out.append("script")
	return out

func collezione_membri(nome: String) -> Array:
	var kv := _chiave_esatta("collezione", nome)
	if kv == "":
		return []
	var c: Dictionary = collezioni[kv]
	if not (c.get("parts") is Array):
		return []
	return (c["parts"] as Array).duplicate()

func imposta_collezione_membri(nome: String, membri: Array) -> void:
	var kv := _chiave_esatta("collezione", nome)
	if kv == "":
		return
	var c: Dictionary = collezioni[kv]
	var np: Array = []
	for x in membri:
		np.append(str(x))
	var nc: Dictionary = c.duplicate(true)
	if np.is_empty():
		nc.erase("parts")
	else:
		nc["parts"] = np
	if nc == c:
		return
	var ks := _chiave_segno("collezione", kv)
	_applica({ks: c}, {ks: nc})
