# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## LIBRERIA DI PEZZI PRE-RENDERIZZATI (K1 20/12/2026, K3 pezzi fissi 20/12/2026).
## Le immagini stanno in grafica/libreria_pezzi/ (PNG + indice.json), prodotte dalla cottura VUPIICS del nostro
## tavolo-kit. TPS NON disegna il 3D: compone queste immagini seguendo la forma disegnata dall'utente.
## Si accende SOLO se il pezzo o il tavolo la chiedono: `e["libreria"]` (true o nome dello stile) oppure
## `desc["libreria_pezzi"]` (true, nome o dizionario {tipo: stile}). Senza richiesta il disegno di sempre resta uguale.
## Con `true` lo stile si sceglie dai campi del pezzo (es. tipo di cancello, forma del sensore, target_type, colore
## della luce), come le varianti di VUPIICS.
## La striscia della rampa si piega lungo la linea del pezzo (triangoli texturizzati, UV diviso in tratti interi:
## nessuna ripetizione a schermo), con pezzi di inizio/fine, supporti a intervallo dove la rampa è alta e ombra che
## si allunga con la quota.

const BASE := "res://addons/themelooh_pinball_studio/grafica/libreria_pezzi/"
## I (21/12/2026): la quota sposta sullo schermo con la STESSA inclinazione dei pezzi disegnati (VistaCamera: la camera
## della cottura del tavolo o la visuale dei kit), non più con un numero fisso.
const OMBRA := Vector2(0.42, 0.55)       # direzione dell'ombra per mm di quota (come PittorePezzi)
const MM_VPX := 0.53975                  # 1 unita' VPX in mm (per i pezzi senza misura in mm, es. pallina/molla)

## K5 (20/12/2026): STILI dei tavoli (stili/<tavolo>/stile.json, stile realistico coi materiali originali).
## La cartella stili/ sta solo sul PC (fuori da git): se manca si ripiega sulla libreria base e poi sul disegno Godot.
## I nomi delle voci sono «<tavolo>/<voce>» (per la libreria base: «<voce>» oppure «base/<voce>»).
static var cartella_stili := "stili"      # relativa a BASE (le prove la cambiano per simulare l'assenza di stili/)
static var _stili: Dictionary = {}        # tavolo -> voci (stessa struttura di indice.json, file con prefisso stili/<tavolo>/)
static var _stili_letti := false

static var _indice: Dictionary = {}
static var _letto := false
static var _tex := {}                    # percorso relativo -> Texture2D (null se manca)
static var _cap_cache := {}              # K5 rev2: file del bumper -> {ha_cappello, buco_px, w, centro_x_mm, centro_y_mm}; "_sorgente" -> cappello neutro

# ================================================================ indice e immagini
static func indice() -> Dictionary:
	if _letto:
		return _indice
	_letto = true
	var testo := ""
	if FileAccess.file_exists(BASE + "indice.json"):
		testo = FileAccess.get_file_as_string(BASE + "indice.json")
	else:
		var p := ProjectSettings.globalize_path(BASE + "indice.json")
		if FileAccess.file_exists(p):
			testo = FileAccess.get_file_as_string(p)
	if testo != "":
		var j = JSON.parse_string(testo)
		if j is Dictionary:
			_indice = j
	return _indice

## 28/12/2026: vero se la libreria base c'è (indice.json con delle voci). Senza, i pezzi usano il disegno di Godot.
static func ha_base() -> bool:
	var v = indice().get("voci", {})
	return v is Dictionary and not (v as Dictionary).is_empty()

static func texture(rel: String) -> Texture2D:
	if _tex.has(rel):
		return _tex[rel]
	var t: Texture2D = null
	var ruta := BASE + rel
	# prima il PNG sul disco (se c'e': cosi' una PNG rifatta e' subito quella giusta, senza .import vecchi);
	# nel gioco esportato il sorgente non c'e' e si usa la risorsa importata
	var p := ProjectSettings.globalize_path(ruta)
	if FileAccess.file_exists(p):
		var img := Image.new()
		if img.load(p) == OK and not img.is_empty():
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
	if t == null and ResourceLoader.exists(ruta):
		var q = load(ruta)
		if q is Texture2D:
			t = q
	_tex[rel] = t
	return t

## Svuota la cache delle texture (alla chiusura della vista: nessuna risorsa resta a fine programma).
static func svuota_cache() -> void:
	_tex.clear()
	_cap_cache.clear()

# ================================================================ stili dei tavoli (stili/<tavolo>/stile.json)
## Rilegge gli stili dal disco (le prove la usano per simulare stili/ presente o assente).
static func ricarica_stili() -> void:
	_stili = {}
	_stili_letti = false

static func _carica_stili() -> void:
	if _stili_letti:
		return
	_stili_letti = true
	_stili = {}
	var rel := str(cartella_stili).strip_edges()
	while rel.ends_with("/"):
		rel = rel.substr(0, rel.length() - 1)
	if rel == "":
		return
	var radice := BASE + rel
	var disco := ProjectSettings.globalize_path(radice)
	var d: DirAccess = null
	if DirAccess.dir_exists_absolute(disco):
		d = DirAccess.open(disco)
	if d == null and DirAccess.dir_exists_absolute(radice):
		d = DirAccess.open(radice)
	if d == null:
		return
	var tavoli: Array = []
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if not n.begins_with(".") and d.current_is_dir():
			tavoli.append(n)
		n = d.get_next()
	d.list_dir_end()
	tavoli.sort()
	for tv in tavoli:
		var nome := str(tv)
		var j: Dictionary = {}
		for p in [disco.path_join(nome).path_join("stile.json"), radice + "/" + nome + "/stile.json"]:
			if FileAccess.file_exists(p):
				var letto = JSON.parse_string(FileAccess.get_file_as_string(p))
				if letto is Dictionary:
					j = letto
				break
		if j.is_empty():
			continue
		var voci = j.get("voci", null)
		if not voci is Dictionary or (voci as Dictionary).is_empty():
			continue
		_prefissa_file(voci, "%s/%s/" % [rel, nome])
		_stili[nome] = voci

## I percorsi delle PNG negli stili sono relativi alla cartella del tavolo: qui si mette davanti «stili/<tavolo>/».
static func _prefissa_file(d: Dictionary, pref: String) -> void:
	for k in d:
		var v = d[k]
		if k == "file" and v is String:
			if str(v) != "":
				d[k] = pref + str(v)
		elif v is Dictionary:
			_prefissa_file(v, pref)

## Nomi dei tavoli che hanno uno stile (cartelle stili/<tavolo>/stile.json trovate sul disco).
static func tavoli_stile() -> Array:
	_carica_stili()
	var out: Array = _stili.keys()
	out.sort()
	return out

## Il tipo della libreria per un pezzo dell'editor ("" se il pezzo non ha una libreria: es. piani, porte, decorazioni).
static func tipo_di(chiave: String) -> String:
	return _tipo_di(chiave)

## Elenco degli stili disponibili per un tipo di pezzo: «base/<voce>» e «<tavolo>/<voce>».
## `chiave` è il nome del pezzo nell'editor (es. "rampe") oppure il tipo della libreria ("rampa").
static func stili_per_tipo(chiave: String) -> Array:
	var tipo := _tipo_di(chiave)
	if tipo == "":
		tipo = chiave
	var out: Array = []
	for k in _voci_tipo(tipo):
		out.append("base/" + str(k))
	_carica_stili()
	for tv in _stili.keys():
		var voci = _stili[tv]
		var tt = (voci as Dictionary).get(tipo, {}) if voci is Dictionary else {}
		if tt is Dictionary:
			for k in tt:
				var vk = tt[k]
				if vk is Dictionary and bool(vk.get("invisibile", false)):
					continue                  # L: voce solo informativa (rampa non visibile nel pack): non è uno stile
				out.append("%s/%s" % [str(tv), str(k)])
	return out

static func _voce_base(tipo: String, nome: String) -> Dictionary:
	var v = indice().get("voci", {})
	if not v is Dictionary: return {}
	var tt = v.get(tipo, {})
	if not tt is Dictionary: return {}
	var ss = tt.get(nome, {})
	return ss if ss is Dictionary else {}

static func _voce(tipo: String, stile: String) -> Dictionary:
	var s := str(stile).strip_edges()
	if s == "" or s == "godot":
		return {}
	var parti := s.split("/", true, 1)
	if parti.size() > 1:
		var tav := str(parti[0])
		var nome := str(parti[1])
		if tav == "base":
			return _voce_base(tipo, nome)
		_carica_stili()
		# «<tavolo>/» (senza voce): voce COMPOSTA coi materiali dello stile del tavolo (fionde, nastri, …)
		if nome == "":
			return _voce_composta(tav, tipo)
		var voci = _stili.get(tav, null)
		if voci is Dictionary:
			var tt = (voci as Dictionary).get(tipo, null)
			if tt is Dictionary and (tt as Dictionary).has(nome):
				var v = tt[nome]
				return v if v is Dictionary else {}
			# nome di voce del tavolo cercato in tutti i tipi (le voci di uno stile hanno nomi propri)
			for t2 in voci:
				var tt2 = voci[t2]
				if tt2 is Dictionary and (tt2 as Dictionary).has(nome):
					var v2 = tt2[nome]
					if v2 is Dictionary:
						return v2
		return {}
	return _voce_base(tipo, s)

## Vero se la voce è marcata «invisibile» (L: informazione, non si disegna): es. la rampa piatta che nel pack non
## esiste perché il tavolo la disegna con primitive 3D. Chi la chiede ripiega su stile base, poi Godot.
static func _voce_invisibile(tipo: String, st: String) -> bool:
	if st == "":
		return false
	return bool(_voce(tipo, st).get("invisibile", false))

## Tavolo di uno stile composto («<tavolo>/fili_metal» -> "<tavolo>"; «plastica_blu» -> "").
static func _tavolo_di(stile: String) -> String:
	var i := str(stile).find("/")
	return str(stile).substr(0, i) if i >= 0 else ""

## Nome della voce in uno stile composto («<tavolo>/fili_metal» -> "fili_metal").
static func _nome_di(stile: String) -> String:
	var i := str(stile).find("/")
	return str(stile).substr(i + 1) if i >= 0 else str(stile)

## Vero se il valore di e["stile"] è una scelta di stile della libreria (e non il vecchio tipo della rampa «filo» ecc.).
## Con `tipo` (es. "rampa") accetta anche il nome semplice di una voce della libreria base per quel tipo.
static func e_valore_stile(valore, tipo := "") -> bool:
	var s := str(valore).strip_edges()
	if s == "" or s == "filo" or s == "come il tavolo" or s == "tavolo":
		return false
	if s == "godot" or s == "base" or s.find("/") > 0:
		return true
	return tipo != "" and not _voce_base(tipo, s).is_empty()

## Vero se `nome` è una scelta valida per il pezzo (`chiave` dell'editor o tipo): "", "godot" o uno stile esistente.
static func stile_valido(chiave: String, nome: String) -> bool:
	var tipo := _tipo_di(chiave)
	if tipo == "":
		tipo = chiave
	var s := str(nome).strip_edges()
	if s == "" or s == "godot" or s == "base":
		return true
	return _valida_voce(tipo, s) != ""

## Nome di stile canonico se esiste (base -> nome semplice; <tavolo>/<voce> -> com'è). "" se non esiste.
static func _valida_voce(tipo: String, s: String) -> String:
	var parti := s.split("/", true, 1)
	if parti.size() > 1:
		var tav := str(parti[0])
		var nome := str(parti[1])
		if tav == "base":
			var vb := _voce_base(tipo, nome)
			return nome if not vb.is_empty() and not bool(vb.get("invisibile", false)) else ""
		var vv := _voce(tipo, s)
		if vv.is_empty() or bool(vv.get("invisibile", false)):
			return ""
		return "%s/%s" % [tav, nome]
	var vs := _voce_base(tipo, s)
	return s if not vs.is_empty() and not bool(vs.get("invisibile", false)) else ""

static func _voci_tipo(tipo: String) -> Dictionary:
	var v = indice().get("voci", {})
	if not v is Dictionary: return {}
	var tt = v.get(tipo, {})
	return tt if tt is Dictionary else {}

## 28/12/2026: tipi di pezzo riconosciuti senza indice (la libreria base puo' mancare).
const TIPI := ["rampa", "bumper", "palette", "spinner", "cancelli", "bersagli", "sensori", "molla", "inserti", "buche", "elastici", "fionde", "pallina", "nastro", "muri"]

static func _tipo_di(chiave: String) -> String:
	if chiave == "rampe":
		return "rampa"
	if chiave == "nastri":
		return "nastro"
	if chiave in TIPI:
		return chiave
	return ""

static func _stile_predefinito(tipo: String) -> String:
	var tt := _voci_tipo(tipo)
	if not tt.is_empty():
		return str(tt.keys()[0])
	return ""

# ---- stile automatico dai campi del pezzo (le varianti di VUPIICS: tipo cancello, forma sensore, colore luce…)
static func _colore_luce(e: Dictionary) -> String:
	var c = e.get("colore", null)
	if not (c is Color):
		return "bianco"
	var col: Color = c
	if col.s < 0.30:
		return "bianco"
	if col.v < 0.25:
		return "bianco"
	if col.h < 0.06 or col.h >= 0.94:
		return "rosso"
	if col.h < 0.20:
		return "giallo"
	if col.h < 0.50:
		return "blu"
	if col.h < 0.78:
		return "rosso"
	return "giallo"

## Stile che corrisponde ai campi del pezzo nella famiglia `tipo` ("" se la famiglia non ha varianti automatiche).
static func _stile_automatico(tipo: String, e: Dictionary) -> String:
	if not (e is Dictionary):
		e = {}
	var tt := _voci_tipo(tipo)
	var scelto := ""
	match tipo:
		"cancelli":
			scelto = {1: "filo_w", 2: "filo_rett", 3: "piastra", 4: "piastra_lunga"}.get(int(e.get("type", 1)), "")
		"bersagli":
			var m := {1: "a_cadere_smussato", 2: "a_cadere_semplice", 3: "fisso_tondo", 4: "fisso_rettangolare",
				5: "fisso_grosso_rett", 6: "fisso_grosso_quadro", 7: "a_cadere_piatto", 8: "fisso_grosso_sottile",
				9: "fisso_sottile"}
			var t := int(e.get("target_type", -1))
			if m.has(t):
				scelto = m[t]
			elif bool(e.get("abbattibile", false)):
				scelto = "a_cadere_semplice"
			else:
				scelto = "fisso_rettangolare"
		"sensori":
			scelto = {1: "filo_a", 2: "stella", 3: "filo_b", 4: "bottone", 5: "filo_c", 6: "filo_d", 7: "inder"}.get(int(e.get("shape", 1)), "")
		"buche":
			scelto = {1: "buca", 2: "coppa", 3: "buca_semplice", 6: "coppa2"}.get(int(e.get("kicker_type", 1)), "")
		"inserti":
			scelto = "inserto_" + _colore_luce(e)
		"elastici":
			scelto = "gomma"
		"palette":
			scelto = "gomma"
		"spinner":
			scelto = "metallo"
		"fionde":
			scelto = "standard"
		"molla":
			scelto = "moderna"
		"bumper":
			scelto = "blu"
		"pallina":
			scelto = "standard"
		"rampa":
			# tipo di rampa di VUPIICS (RampType): 1=4 fili, 2=2 fili, 3=3 fili sinistro, 4=3 fili destro, 5=1 filo;
			# 0 (o assente) = plastica, scelta dal colore del pezzo (predefinito blu)
			var tp := int(e.get("type", 0))
			if tp == 1: scelto = "fili_4"
			elif tp == 2: scelto = "fili_metallo"
			elif tp == 3: scelto = "fili_3_sx"
			elif tp == 4: scelto = "fili_3_dx"
			elif tp == 5: scelto = "filo_1"
			elif _e_filo(e): scelto = "fili_metallo"
			else:
				var cc = e.get("colore", null)
				if cc is Color:
					var c0: Color = cc
					if c0.s < 0.22:
						scelto = "plastica_bianca"
					elif c0.h < 0.06 or c0.h >= 0.92: scelto = "plastica_rossa"
					elif c0.h < 0.22: scelto = "plastica_rossa"
					elif c0.h < 0.47: scelto = "plastica_verde"
					else: scelto = "plastica_blu"
				else:
					scelto = "plastica_blu"
		"muri":
			scelto = {"legno": "legno", "gomma": "gomma", "metallo": "metallo"}.get(str(e.get("tipo", "metallo")), "metallo")
		"nastro":
			scelto = "standard"
	if scelto != "" and tt.has(scelto):
		return scelto
	return ""

## Vero se la rampa (o il nastro sollevato) è a fili: vecchio campo e["stile"] = "filo", tipo VPX 1..5,
## oppure voce di stile della libreria a fili scelta sul pezzo. Vale per tutti i tavoli.
static func _e_filo(e: Dictionary) -> bool:
	if not (e is Dictionary):
		return false
	if str(e.get("stile", "")).strip_edges() == "filo":
		return true
	if int(e.get("type", 0)) >= 1:
		return true
	var st := str(e.get("stile", "")).strip_edges()
	if e_valore_stile(st) and not _voce("rampa", st).is_empty():
		var nm := _nome_di(st).to_lower()
		if nm.begins_with("fili") or nm.begins_with("filo"):
			return true
		if int(_sorgente(_voce("rampa", st)).get("vpx_type", 0)) >= 1:
			return true
	return false

## Uguale a _e_filo, pubblico: lo usano vista_2d e gli incroci per decidere il disegno/percorso a fili.
static func rampa_e_filo(e: Dictionary) -> bool:
	return _e_filo(e)

static func _sorgente(v: Dictionary) -> Dictionary:
	var s = v.get("sorgente", null) if v is Dictionary else null
	return s if s is Dictionary else {}

## Testo (nome + sorgente) di una voce di uno stile, in minuscolo: serve alla scelta automatica.
## «esempio» (il nome del pezzo VPX da cui viene la cottura) si ignora: non è il materiale (es. una voce muro_metal ha
## esempio «RubberPin8» ma è metallo).
static func _testo_voce(nome: String, v: Dictionary) -> String:
	var parti: Array = [str(nome).to_lower()]
	var s := _sorgente(v)
	for k in s:
		if str(k).to_lower() == "esempio":
			continue
		parti.append(str(k).to_lower() + " " + str(s[k]).to_lower())
	return " ".join(PackedStringArray(parti))

## Parole di colore (italiano/inglese) che descrivono un colore del pezzo ("" se non è un colore).
static func _token_colore(c) -> String:
	if not (c is Color):
		return ""
	var col: Color = c
	if col.v < 0.36 and col.s < 0.55:
		return "nero black"
	if col.s < 0.18:
		return "bianco white grigio grey silver metal metallo"
	if col.h < 0.055 or col.h >= 0.94:
		return "rosso red"
	if col.h < 0.12:
		return "arancio arancione orange"
	if col.h < 0.22:
		return "giallo yellow"
	if col.h < 0.46:
		return "verde green"
	if col.h < 0.72:
		return "blu blue"
	if col.h < 0.87:
		return "viola violet purple"
	return "rosso red"

static func _contiene_token(testo: String, tok: String) -> bool:
	if tok == "":
		return false
	var t := testo.to_lower()
	for parola in tok.split(" ", false):
		if t.contains(parola):
			return true
	return false

## Colore (RGB) di una voce di luci dello stile: da sorgente.colore_originale (0xRRGGBB) o dal suffisso esadecimale
## del nome (es. inserto_8fc5ff). Color(0,0,0,-1) se la voce non dichiara un colore.
static func _colore_voce(nome: String, v: Dictionary) -> Color:
	var s := _sorgente(v)
	if s.has("colore_originale"):
		var n := int(s["colore_originale"])
		if n > 0:
			return Color(float((n >> 16) & 255) / 255.0, float((n >> 8) & 255) / 255.0, float(n & 255) / 255.0)
	var i := str(nome).rfind("_")
	if i >= 0:
		var es := str(nome).substr(i + 1)
		if es.length() == 6 and es.is_valid_hex_number():
			return Color.html(es)
	return Color(0, 0, 0, -1)

## Divide le voci «muri» di uno stile in gomma / legno / plastica / metallo (dal nome e dal materiale cotto).
static func _classifica_muri(tt: Dictionary) -> Dictionary:
	var out := {"gomma": [], "legno": [], "plastica": [], "metallo": []}
	for k in tt:
		var v: Dictionary = tt[k] if tt[k] is Dictionary else {}
		var nm := str(k).to_lower()
		var txt := _testo_voce(nm, v)
		# K2c: i materiali del piano (playfield) o delle decorazioni (apron/backdrop) non sono muri
		if txt.contains("playfield") or txt.contains("apron") or txt.contains("backdrop"):
			continue
		if nm.begins_with("gomma") or txt.contains("rubber") or txt.contains("gomma"):
			(out["gomma"] as Array).append(str(k))
		elif txt.contains("wood") or txt.contains("legno"):
			(out["legno"] as Array).append(str(k))
		elif nm.begins_with("plastica") or txt.contains("plastic") or txt.contains("trans"):
			(out["plastica"] as Array).append(str(k))
		else:
			(out["metallo"] as Array).append(str(k))
	return out

## Materiale di plastica dello stile del tavolo (per i pezzi che si compongono: fionde, nastri che non ce l'hanno):
## prima i muri di plastica (preferendo la plastica piena alla trasparente), poi i flipper di plastica, poi le rampe.
static func _materiale_plastica(voci: Dictionary) -> Dictionary:
	var muri = voci.get("muri", {})
	if muri is Dictionary:
		var cls := _classifica_muri(muri)
		for passi in ["plastic", "trans"]:
			for n in (cls["plastica"] as Array):
				var mv: Dictionary = muri[n] if muri[n] is Dictionary else {}
				var txt := _testo_voce(str(n), mv)
				if passi == "plastic" and txt.contains("trans") and not txt.contains("plastic"):
					continue
				var st: Dictionary = mv.get("striscia", {}) if mv.get("striscia") is Dictionary else {}
				if str(st.get("file", "")) != "":
					return {"file": str(st.get("file", "")), "larghezza_mm": float(st.get("larghezza_mm", 40.0)),
						"altezza_mm": float(st.get("altezza_mm", 20.0))}
	var pal = voci.get("palette", {})
	if pal is Dictionary:
		for n in pal:
			var pv: Dictionary = pal[n] if pal[n] is Dictionary else {}
			if _testo_voce(str(n), pv).contains("plastic"):
				var imm = pv.get("immagini", {})
				var im: Dictionary = imm.get("riposo", {}) if imm is Dictionary else {}
				if str(im.get("file", "")) != "":
					return {"file": str(im.get("file", "")), "larghezza_mm": float(im.get("larghezza_mm", 40.0)),
						"altezza_mm": float(im.get("altezza_mm", 20.0))}
	var rampe = voci.get("rampa", {})
	if rampe is Dictionary:
		for n in rampe:
			var rv: Dictionary = rampe[n] if rampe[n] is Dictionary else {}
			if _testo_voce(str(n), rv).contains("plastic"):
				var st3: Dictionary = rv.get("striscia", {}) if rv.get("striscia") is Dictionary else {}
				if str(st3.get("file", "")) != "":
					return {"file": str(st3.get("file", "")), "larghezza_mm": float(st3.get("larghezza_mm", 40.0)),
						"altezza_mm": float(st3.get("altezza_mm", 20.0))}
	return {}

## Voce COMPOSTA coi materiali dello stile del tavolo per i tipi che lo stile non ha: fionde (plastica + gomma del
## tavolo) e nastri (pavimento di gomma del tavolo). Chiamata da _voce() con il nome «<tavolo>/» (voce vuota).
static func _voce_composta(tav: String, tipo: String) -> Dictionary:
	_carica_stili()
	var voci = _stili.get(tav, null)
	if not voci is Dictionary:
		return {}
	if tipo == "fionde":
		var muri = (voci as Dictionary).get("muri", {})
		if not muri is Dictionary:
			return {}
		var cls := _classifica_muri(muri)
		var out := {}
		var gomme: Dictionary = {}
		for n in (cls["gomma"] as Array):
			var mv: Dictionary = muri[n] if muri[n] is Dictionary else {}
			var st: Dictionary = mv.get("striscia", {}) if mv.get("striscia") is Dictionary else {}
			if str(st.get("file", "")) == "":
				continue
			# _disegna_fionda moltiplica per MM_VPX le misure della gomma della libreria base: qui si divide, così
			# spessore e tratto restano i millimetri veri della striscia cotta del tavolo
			var g := {"file": str(st.get("file", "")),
				"altezza_mm": float(st.get("altezza_mm", 9.0)) / MM_VPX,
				"lunghezza_tratto_mm": float(st.get("lunghezza_tratto_mm", 100.0)) / MM_VPX}
			gomme[str(n)] = g
			if not out.has("gomma"):
				out["gomma"] = g
		if not out.has("gomma"):
			return {}
		out["gomme"] = gomme
		var pl := _materiale_plastica(voci as Dictionary)
		if pl.is_empty():
			return {}
		out["plastica"] = pl
		return out
	if tipo == "nastri" or tipo == "nastro":
		var muri2 = (voci as Dictionary).get("muri", {})
		if not muri2 is Dictionary:
			return {}
		var cls2 := _classifica_muri(muri2)
		var scelto := ""
		# pavimento della corsia: la gomma del tavolo (meglio nera), altrimenti plastica, altrimenti metallo
		for n in (cls2["gomma"] as Array):
			var nm := str(n).to_lower()
			if nm.contains("black") or nm.contains("nero"):
				scelto = str(n)
				break
		if scelto == "" and not (cls2["gomma"] as Array).is_empty():
			scelto = str((cls2["gomma"] as Array)[0])
		if scelto == "" and not (cls2["plastica"] as Array).is_empty():
			scelto = str((cls2["plastica"] as Array)[0])
		if scelto == "" and not (cls2["metallo"] as Array).is_empty():
			scelto = str((cls2["metallo"] as Array)[0])
		if scelto == "":
			return {}
		var mv2: Dictionary = muri2[scelto] if muri2[scelto] is Dictionary else {}
		var st2: Dictionary = mv2.get("striscia", {}) if mv2.get("striscia") is Dictionary else {}
		if str(st2.get("file", "")) == "":
			return {}
		return {"striscia": st2}
	return {}

## Vero se lo stile del tavolo può comporre questo tipo coi suoi materiali (fionde, nastri).
static func _puo_comporre(tav: String, tipo: String) -> bool:
	if tipo in ["fionde", "nastri", "nastro"]:
		return not _voce_composta(tav, tipo).is_empty()
	return false

## Scelta automatica della voce di uno stile del tavolo per un pezzo (regole generiche, nessun nome di tavolo).
static func _scelta_tavolo(tipo: String, tt: Dictionary, e: Dictionary) -> String:
	if tt.is_empty():
		return ""
	var chiavi: Array = tt.keys()
	match tipo:
		"rampa":
			var tp := int(e.get("type", 0))
			var filo := _e_filo(e)
			var cand: Array = []
			for k in chiavi:
				var v: Dictionary = tt[k] if tt[k] is Dictionary else {}
				if bool(v.get("invisibile", false)):
					continue                  # L: le rampe invisibili non si scelgono (si ripiega su base/Godot)
				var nm := str(k).to_lower()
				var vt := int(_sorgente(v).get("vpx_type", -1))
				var e_filo := nm.begins_with("fili") or nm.begins_with("filo") or vt >= 1
				if e_filo == filo:
					cand.append([str(k), vt, v])
			if cand.is_empty():
				return ""
			var tp_ok := maxi(tp, 0)
			if filo:
				if tp_ok >= 1:
					for c in cand:
						if int(c[1]) == tp_ok:
							return str(c[0])
				# filo generico: prima il metallo (come la libreria base)
				for c in cand:
					if _contiene_token(_testo_voce(str(c[0]), c[2]), "metal metallo"):
						return str(c[0])
				return str(cand[0][0])
			# plastica: prima il colore del pezzo se una voce lo nomina, poi la prima di tipo 0
			var tok := _token_colore(e.get("colore", null))
			if tok != "":
				for c in cand:
					if _contiene_token(_testo_voce(str(c[0]), c[2]), tok):
						return str(c[0])
			for c in cand:
				if int(c[1]) == 0:
					return str(c[0])
			return str(cand[0][0])
		"muri":
			var ttipo := str(e.get("tipo", "metallo")).to_lower()
			var cls := _classifica_muri(tt)
			var gomme: Array = cls["gomma"]
			var metalli: Array = cls["metallo"]
			var plastiche: Array = cls["plastica"]
			var legni: Array = cls["legno"]
			# K5 rev2: se lo stile non ha il sotto-materiale chiesto si usa un ALTRO materiale dello stile (mai il
			# pastello della libreria base: es. uno stile senza legno -> la sponda prende il metallo del tavolo)
			if ttipo == "gomma" and not gomme.is_empty():
				var tok := _token_colore(e.get("colore", null))
				if tok != "":
					for k in gomme:
						var vg: Dictionary = tt[k] if tt[k] is Dictionary else {}
						if _contiene_token(_testo_voce(str(k), vg), tok):
							return str(k)
				return str(gomme[0])
			if ttipo == "legno" and not legni.is_empty():
				return str(legni[0])
			if not metalli.is_empty():
				return str(metalli[0])
			if not plastiche.is_empty():
				return str(plastiche[0])
			if not legni.is_empty():
				return str(legni[0])
			if not gomme.is_empty():
				return str(gomme[0])
			return str(chiavi[0])
		"inserti":
			# come la libreria base: l'inserto; il colore più vicino a quello del pezzo
			var col: Color = e["colore"] if e.get("colore") is Color else Color(1, 1, 1)
			var scelta := ""
			var migliore := 1e12
			for k in chiavi:
				var v: Dictionary = tt[k] if tt[k] is Dictionary else {}
				var modo := str(v.get("modo", _sorgente(v).get("modo", ""))).to_lower()
				if modo == "lampadina":
					continue
				var c2 := _colore_voce(str(k), v)
				if c2.a < 0.0:
					continue
				var d := (c2.r - col.r) * (c2.r - col.r) + (c2.g - col.g) * (c2.g - col.g) + (c2.b - col.b) * (c2.b - col.b)
				if d < migliore:
					migliore = d
					scelta = str(k)
			return scelta if scelta != "" else str(chiavi[0])
		"cancelli":
			var t_c := int(e.get("type", 1))
			for k in chiavi:
				var v: Dictionary = tt[k] if tt[k] is Dictionary else {}
				if int(_sorgente(v).get("tipo_vpx", -1)) == t_c:
					return str(k)
			return str(chiavi[0])
		"bersagli":
			var t_b := int(e.get("target_type", -1))
			if t_b >= 0:
				for k in chiavi:
					var v: Dictionary = tt[k] if tt[k] is Dictionary else {}
					if int(_sorgente(v).get("target_type", -1)) == t_b:
						return str(k)
			return str(chiavi[0])
		"sensori":
			var sh := int(e.get("shape", 1))
			for k in chiavi:
				var v: Dictionary = tt[k] if tt[k] is Dictionary else {}
				if int(_sorgente(v).get("shape", -1)) == sh:
					return str(k)
			return str(chiavi[0])
		"buche":
			var kt := int(e.get("kicker_type", 1))
			for k in chiavi:
				var v: Dictionary = tt[k] if tt[k] is Dictionary else {}
				if int(v.get("kicker_type", _sorgente(v).get("kicker_type", -1))) == kt:
					return str(k)
			return str(chiavi[0])
		"palette", "elastici":
			var tok := _token_colore(e.get("colore", null))
			if tok != "":
				for k in chiavi:
					var v: Dictionary = tt[k] if tt[k] is Dictionary else {}
					if _contiene_token(_testo_voce(str(k), v), tok):
						return str(k)
			return str(chiavi[0])
		_:
			return str(chiavi[0])

## Voce di uno stile del tavolo per questo pezzo: «<tavolo>/<voce>» oppure "" se il tavolo-stile non ha quel tipo.
static func _stile_del_tavolo(tipo: String, tavolo: String, e: Dictionary) -> String:
	_carica_stili()
	var voci = _stili.get(tavolo, null)
	if not voci is Dictionary:
		return ""
	var tt = (voci as Dictionary).get(tipo, null)
	if not tt is Dictionary or (tt as Dictionary).is_empty():
		return ""
	var nome := _scelta_tavolo(tipo, tt, e)
	if nome == "" or not (tt as Dictionary).has(nome):
		return ""
	return "%s/%s" % [tavolo, nome]

## Stile automatico della libreria base; se il tipo non ha varianti automatiche, la prima voce del tipo.
static func _stile_auto_base(tipo: String, e: Dictionary) -> String:
	var s := _stile_automatico(tipo, e)
	if s == "":
		s = _stile_predefinito(tipo)
	var vb := _voce_base(tipo, s)
	return s if not vb.is_empty() and not bool(vb.get("invisibile", false)) else ""

## Vecchi campi e["libreria"] / desc["libreria_pezzi"]: true/false, nome di voce oppure {tipo: voce}.
static func _stile_da_richiesta(tipo: String, richiesta, e: Dictionary) -> String:
	if richiesta == null:
		return ""
	if richiesta is bool:
		return _stile_automatico(tipo, e) if richiesta else ""
	var s := str(richiesta).strip_edges()
	if s == "" or s == "no" or s == "nessuna":
		return ""
	return _valida_voce(tipo, s)

## Scelta di stile del singolo pezzo in e["stile"]: restituisce il nome canonico, "" se chiede Godot,
## "?" se il valore non è una scelta di stile (es. «filo» delle rampe): allora vale la scelta del tavolo.
static func _da_stile_pezzo(tipo: String, scelta: String, e: Dictionary) -> String:
	var s := str(scelta).strip_edges()
	if s == "" or s == "come il tavolo" or s == "tavolo" or s == "filo":
		return "?"
	if s == "godot" or s == "no" or s == "nessuna":
		return ""
	if s == "base":
		return _stile_auto_base(tipo, e)
	var r := _valida_voce(tipo, s)
	return r if r != "" else ""

## Stile della libreria chiesto dal pezzo o dal tavolo ("" = non si usa la libreria, si disegna come sempre).
## Ordine: e["stile"] (godot · base/<voce> · <tavolo>/<voce>) → e["libreria"] (vecchio) →
## desc["stile_grafico"] ("godot" predefinito · "base" · <tavolo>) → desc["libreria_pezzi"] (vecchio).
static func stile(chiave: String, e: Dictionary, desc: Dictionary) -> String:
	var tipo := _tipo_di(chiave)
	if tipo == "": return ""
	if not (e is Dictionary):
		e = {}
	if e.has("stile"):
		var rp := _da_stile_pezzo(tipo, str(e.get("stile", "")), e)
		if rp != "?":
			if rp == "" or not _voce_invisibile(tipo, rp):
				return rp
			# voce invisibile: come se il pezzo non l'avesse chiesta (vale la scelta del tavolo)
	if e.has("libreria"):
		return _stile_da_richiesta(tipo, e["libreria"], e)
	if desc is Dictionary and desc.has("stile_grafico"):
		var sg := str(desc.get("stile_grafico", "")).strip_edges()
		if sg == "" or sg == "godot":
			return ""
		if sg == "base":
			return _stile_auto_base(tipo, e)
		var st := _stile_del_tavolo(tipo, sg, e)
		if st != "" and not _voce_invisibile(tipo, st):
			return st
		# K5 rev2: il tavolo-stile non ha questo tipo ma lo si può comporre coi SUOI materiali (fionde, nastri):
		# voce sintetica «<tavolo>/» — mai il pastello della libreria base
		if _puo_comporre(sg, tipo):
			return "%s/" % sg
		# nemmeno componibile: libreria base, e se nemmeno c'è → Godot
		return _stile_auto_base(tipo, e)
	if desc is Dictionary and desc.has("libreria_pezzi"):
		var lt = desc["libreria_pezzi"]
		if lt is Dictionary:
			return _stile_da_richiesta(tipo, lt.get(tipo, lt.get(chiave, null)), e)
		return _stile_da_richiesta(tipo, lt, e)
	return ""

## Vero se il pezzo chiede la libreria e la voce esiste.
## (N, 22/12: via il ramo «disegno vivo» delle fionde di L: la fionda cotta in vista_2d._cuoci ora ha le mipmap e si
## disegna con filtro lineare CON MIPMAP, quindi resta l'immagine cotta come per gli altri pezzi.)
static func usa(chiave: String, e: Dictionary, desc: Dictionary) -> bool:
	return stile(chiave, e, desc) != ""

# ================================================================ disegno di una immagine della libreria
## Disegna l'immagine `im` centrata sul punto `ancora_mm` (in mm del pezzo, dal punto del pezzo) ruotata di `ang`,
## con scala `scala`. Se `flip_x` l'immagine è specchiata su X (paletta di destra).
static func _disegna_im(ci: CanvasItem, base: Transform2D, im: Dictionary, pos: Vector2, ang: float, scala: float, flip_x := false) -> bool:
	var tex := texture(str(im.get("file", "")))
	if tex == null:
		return false
	# Revisione 2: filtro lineare CON MIPMAP (le PNG sono 5-10 volte piu' grandi di come si vedono in gioco:
	# senza mipmap si campiona 1 pixel su 10 e i bordi diventano seghettati / "pixel fuori posto")
	ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var w := float(im.get("larghezza_mm", 40.0)) * scala
	var h := float(im.get("altezza_mm", 40.0)) * scala
	var anc: Array = im.get("ancora", [0.5, 0.5])
	var ax := float(anc[0]) if anc.size() > 0 else 0.5
	var ay := float(anc[1]) if anc.size() > 1 else 0.5
	# specchiando su X (paletta di destra) l'ancora resta la stessa: il punto del pezzo va in 0,0
	ci.draw_set_transform_matrix(base * Transform2D(ang, pos) * Transform2D(0.0, Vector2(-1.0 if flip_x else 1.0, 1.0), 0.0, Vector2.ZERO))
	ci.draw_texture_rect(tex, Rect2(Vector2(-ax * w, -ay * h), Vector2(w, h)), false, Color.WHITE)
	ci.draw_set_transform_matrix(base)
	return true

## Quanto e' 1 pixel dello schermo in unita' del disegno (mm), con la trasformazione di disegno corrente (`base`).
## Serve all'antialias dei bordi TAGLIATI DALLA GEOMETRIA (fionde, strisce di rampe/muri/guide, nastri): le PNG
## cotte hanno bordi morbidi, ma un triangolo/poligono senza sfumatura resta a scalini di pixel.
static func _px_mm(ci: CanvasItem, base := Transform2D.IDENTITY) -> float:
	# trasformazione fino ai pixel VERI dello schermo: canvas (camera/zoom) * base del disegno * scala della finestra
	var g := ci.get_viewport().get_final_transform() * ci.get_global_transform_with_canvas() * base
	var sc := g.get_scale()
	var s := maxf(maxf(absf(sc.x), absf(sc.y)), 1e-6)
	return 1.0 / s

## UV del poligono fionda (riquadro mn..mn+siz), limitate all'immagine (i vertici della frangia stanno fuori).
static func _uv_poligono(q: Vector2, mn: Vector2, siz: Vector2) -> Vector2:
	return Vector2(clampf((q.x - mn.x) / siz.x, 0.0, 1.0), clampf((q.y - mn.y) / siz.y, 0.0, 1.0))

## Antialias di un poligono riempito con texture: frangia esterna di 1 pixel (alpha 1 -> 0) lungo ogni lato, con la
## STESSA texture e le stesse UV del poligono (nessun colore inventato). Va chiamata dopo il riempimento.
static func _frangia_poligono(ci: CanvasItem, poly: PackedVector2Array, mn: Vector2, siz: Vector2, tex: Texture2D,
		f: float) -> void:
	if tex == null or f <= 0.0 or poly.size() < 3:
		return
	var area := 0.0
	for i in poly.size():
		var q0 := poly[i]
		var q1 := poly[(i + 1) % poly.size()]
		area += q0.x * q1.y - q1.x * q0.y
	var verso := 1.0 if area > 0.0 else -1.0
	var p := PackedVector2Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var d := b - a
		if d.length() < 0.0001:
			continue
		var nrm := Vector2(d.y, -d.x).normalized() * verso
		var ao := a + nrm * f
		var bo := b + nrm * f
		var bi := p.size()
		p.append(a); u.append(_uv_poligono(a, mn, siz)); c.append(Color.WHITE)
		p.append(ao); u.append(_uv_poligono(ao, mn, siz)); c.append(Color(1, 1, 1, 0))
		p.append(bo); u.append(_uv_poligono(bo, mn, siz)); c.append(Color(1, 1, 1, 0))
		p.append(b); u.append(_uv_poligono(b, mn, siz)); c.append(Color.WHITE)
		idx.append_array(PackedInt32Array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3]))
	if p.size() >= 4:
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, p, c, u,
			PackedInt32Array(), PackedFloat32Array(), tex.get_rid())

static func _scala(im: Dictionary, v: Dictionary, campo: float, riferimento: float, mm_per_unita := 0.0) -> float:
	if riferimento > 0.001 and campo > 0.0:
		return campo / riferimento
	if mm_per_unita > 0.0:
		return mm_per_unita
	return 1.0

# ---- cappello neutro del bumper (K5 rev2): alcune cotture dei tavoli non hanno il cappello (al centro il PNG e'
# trasparente, si vede solo l'anello). In quel caso si mette un cappello NEUTRO (dalla libreria base o da uno stile
# che ce l'ha) col colore del materiale del tavolo: mai un anello vuoto.
## J (21/12/2026): il buco non e' centrato sull'ancora (la base del bumper sta piu' in basso: nella vista inclinata
## il buco, che e' in cima al bumper, si proietta piu' in alto). Qui si misura il buco trasparente CHIUSO che
## contiene l'ancora: centro (mm rispetto all'ancora) e raggio esterno (pixel), cosi' il cappello si disegna nel buco.
static func _info_bumper(im: Dictionary) -> Dictionary:
	var file := str(im.get("file", ""))
	var anc: Array = im.get("ancora", [0.5, 0.5])
	# il risultato dipende anche da ancora e misura in mm: chiave completa (lo stesso PNG puo' essere usato con
	# ancore diverse, es. un'immagine rifatta)
	var chiave := "%s|%s|%s|%s" % [file, str(anc), str(im.get("larghezza_mm", 0.0)), str(im.get("altezza_mm", 0.0))]
	if _cap_cache.has(chiave):
		return _cap_cache[chiave]
	var out := {"ha_cappello": true, "buco_px": 0.0, "w": 1.0, "centro_x_mm": 0.0, "centro_y_mm": 0.0}
	var tex := texture(file)
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		_cap_cache[chiave] = out
		return out
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	out["w"] = float(maxi(w, 1))
	var cx := (float(anc[0]) if anc.size() > 0 else 0.5) * float(w)
	var cy := (float(anc[1]) if anc.size() > 1 else 0.5) * float(h)
	var dati := img.get_data()
	var x0 := clampi(int(cx), 0, w - 1)
	var y0 := clampi(int(cy), 0, h - 1)
	if int(dati[(y0 * w + x0) * 4 + 3]) >= 128:
		_cap_cache[chiave] = out
		return out
	# buco = componente di pixel trasparenti (alpha < 0.5) collegata all'ancora. Se tocca il bordo dell'immagine,
	# l'ancora e' fuori dal pezzo (sfondo trasparente): non e' un buco del cappello.
	var visto := PackedByteArray()
	visto.resize(w * h)
	var coda := PackedInt32Array()
	coda.append(y0 * w + x0)
	visto[y0 * w + x0] = 1
	var testa := 0
	var somma_x := 0.0
	var somma_y := 0.0
	var conta := 0
	var tocca_bordo := false
	while testa < coda.size():
		var i := coda[testa]
		testa += 1
		var py := i / w
		var px := i - py * w
		somma_x += float(px)
		somma_y += float(py)
		conta += 1
		if px == 0 or py == 0 or px == w - 1 or py == h - 1:
			tocca_bordo = true
		if px > 0:
			var j1 := i - 1
			if visto[j1] == 0 and int(dati[j1 * 4 + 3]) < 128:
				visto[j1] = 1
				coda.append(j1)
		if px < w - 1:
			var j2 := i + 1
			if visto[j2] == 0 and int(dati[j2 * 4 + 3]) < 128:
				visto[j2] = 1
				coda.append(j2)
		if py > 0:
			var j3 := i - w
			if visto[j3] == 0 and int(dati[j3 * 4 + 3]) < 128:
				visto[j3] = 1
				coda.append(j3)
		if py < h - 1:
			var j4 := i + w
			if visto[j4] == 0 and int(dati[j4 * 4 + 3]) < 128:
				visto[j4] = 1
				coda.append(j4)
	if tocca_bordo or conta <= 0:
		_cap_cache[chiave] = out
		return out
	out["ha_cappello"] = false
	# centro del buco: media dei pixel del componente (coordinate continue: il centro del pixel i e' i + 0.5)
	var buco_x := somma_x / float(conta) + 0.5
	var buco_y := somma_y / float(conta) + 0.5
	out["centro_x_mm"] = (buco_x - cx) * float(im.get("larghezza_mm", 40.0)) / float(maxi(w, 1))
	out["centro_y_mm"] = (buco_y - cy) * float(im.get("altezza_mm", 40.0)) / float(maxi(h, 1))
	# raggio del buco: raggio esterno (99° percentile delle distanze dal centro: i ritagli interni dell'anello non
	# lo accorciano, a differenza dei raggi misurati da un punto qualsiasi)
	var bordi := maxi(w, h) + 2
	var ist := PackedInt32Array()
	ist.resize(bordi)
	for k in coda.size():
		var idx := coda[k]
		var py := idx / w
		var px := idx - py * w
		var dx := float(px) + 0.5 - buco_x
		var dy := float(py) + 0.5 - buco_y
		var r := mini(int(sqrt(dx * dx + dy * dy)), bordi - 1)
		ist[r] = ist[r] + 1
	var soglia := int(ceil(float(conta) * 0.99))
	var somma := 0
	var rb := 0
	while rb < bordi and somma < soglia:
		somma += ist[rb]
		if somma >= soglia:
			break
		rb += 1
	out["buco_px"] = float(mini(rb, bordi - 1)) + 0.5
	_cap_cache[chiave] = out
	return out

## Primo cappello neutro disponibile: libreria base (kit nostro, senza scritte), poi gli stili dei tavoli presenti.
static func _cappello_neutro() -> Dictionary:
	if _cap_cache.has("_sorgente"):
		return _cap_cache["_sorgente"]
	var cand: Array = []
	for n in _voci_tipo("bumper"):
		cand.append(["base/" + str(n), _voce_base("bumper", str(n))])
	_carica_stili()
	for tv in _stili.keys():
		var voci = _stili[tv]
		var tt = (voci as Dictionary).get("bumper", {}) if voci is Dictionary else {}
		if tt is Dictionary:
			for n in tt:
				cand.append(["%s/%s" % [str(tv), str(n)], tt[n]])
	var ord: Array = []
	for passi in ["neutro", "altro"]:
		for c in cand:
			var nm := str(c[0]).to_lower()
			var neutro := nm.contains("bianco") or nm.contains("white") or nm.contains("neutral") or nm.contains("std")
			if (passi == "neutro") == neutro:
				ord.append(c)
	var scelto := {}
	for c in ord:
		var v = c[1]
		if not (v is Dictionary) or (v as Dictionary).is_empty():
			continue
		var ims = (v as Dictionary).get("immagini", {})
		var im: Dictionary = ims.get("riposo", {}) if ims is Dictionary else {}
		if im.is_empty():
			continue
		if bool(_info_bumper(im).get("ha_cappello", true)):
			scelto = {"nome": c[0], "immagine": im}
			break
	_cap_cache["_sorgente"] = scelto
	return scelto

## Colore dal nome di un materiale (italiano/inglese). Color(0,0,0,-1) se il nome non nomina un colore.
static func _colore_da_testo(t: String) -> Color:
	var s := str(t).to_lower()
	for coppia in [["black", Color(0.18, 0.18, 0.20)], ["nero", Color(0.18, 0.18, 0.20)],
			["red", Color(0.78, 0.16, 0.14)], ["rosso", Color(0.78, 0.16, 0.14)],
			["orange", Color(0.88, 0.45, 0.14)], ["arancione", Color(0.88, 0.45, 0.14)], ["arancio", Color(0.88, 0.45, 0.14)],
			["gold", Color(0.80, 0.65, 0.22)], ["oro", Color(0.80, 0.65, 0.22)],
			["yellow", Color(0.85, 0.72, 0.20)], ["giallo", Color(0.85, 0.72, 0.20)],
			["green", Color(0.25, 0.55, 0.26)], ["verde", Color(0.25, 0.55, 0.26)],
			["blue", Color(0.20, 0.38, 0.68)], ["blu", Color(0.20, 0.38, 0.68)],
			["white", Color(0.88, 0.87, 0.82)], ["bianco", Color(0.88, 0.87, 0.82)],
			["silver", Color(0.72, 0.72, 0.74)], ["chrome", Color(0.72, 0.72, 0.74)],
			["grey", Color(0.62, 0.62, 0.64)], ["gray", Color(0.62, 0.62, 0.64)], ["grigio", Color(0.62, 0.62, 0.64)],
			["metal", Color(0.60, 0.60, 0.62)], ["metallo", Color(0.60, 0.60, 0.62)]]:
		if s.contains(str(coppia[0])):
			return coppia[1]
	return Color(0, 0, 0, -1)

## Colore del materiale del bumper dello stile (dalla «gonna» in giù): es. «Metal Red» -> rosso.
static func _colore_materiale_bumper(v: Dictionary) -> Color:
	var s := _sorgente(v)
	var testi: Array = []
	for k in ["gonna", "materiale", "base", "anello"]:
		if s.has(k):
			testi.append(str(s[k]))
	for k in s:
		if not str(k) in ["gonna", "materiale", "base", "anello", "esempio"]:
			testi.append(str(s[k]))
	for t in testi:
		var c := _colore_da_testo(str(t))
		if c.a >= 0.0:
			return c
	return Color(0.78, 0.77, 0.73)

## Disegna il disco del cappello (poligono tondo con la parte centrale dell'immagine del bumper sorgente), tinto col
## colore del materiale del tavolo.
static func _disegna_cappello(ci: CanvasItem, base: Transform2D, pos: Vector2, r_mm: float, sorgente: Dictionary, tinta: Color) -> void:
	var im: Dictionary = sorgente.get("immagine", {}) if sorgente is Dictionary else {}
	var tex := texture(str(im.get("file", "")))
	if tex == null or r_mm <= 0.2:
		return
	ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var w := float(im.get("larghezza_mm", 40.0))
	var h := float(im.get("altezza_mm", 40.0))
	var anc: Array = im.get("ancora", [0.5, 0.5])
	var ax := float(anc[0]) if anc.size() > 0 else 0.5
	var ay := float(anc[1]) if anc.size() > 1 else 0.5
	# il cappello del bumper sorgente e' il disco centrale (raggio ~0,195 della larghezza dell'immagine)
	var frazione := 0.195
	var n := 40
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(Vector2(cos(a), sin(a)) * r_mm)
		uvs.append(Vector2(ax + cos(a) * frazione, ay + sin(a) * frazione * w / maxf(h, 0.001)))
	ci.draw_set_transform_matrix(base * Transform2D(0.0, pos))
	ci.draw_colored_polygon(pts, tinta, uvs, tex)
	ci.draw_set_transform_matrix(base)

# ================================================================ pezzi fissi (un'immagine per posa)
## Disegna un pezzo fisso con l'immagine della libreria (bumper, bersagli, buche, cancelli, sensori, elastici,
## fionde, spinner, palette). Falso se il pezzo non la chiede o se il tipo si disegna con una funzione sua.
static func disegna_pezzo(ci: CanvasItem, chiave: String, e: Dictionary, desc: Dictionary, base := Transform2D.IDENTITY, stato := {}) -> bool:
	if not (e is Dictionary) or chiave == "palette":
		# la paletta ha bisogno della trasformazione del perno: vedi disegna_paletta (chiamata da vista_2d / editor)
		if chiave == "palette":
			return false
		return false
	var st := stile(chiave, e, desc)
	if st == "":
		return false
	var tipo := _tipo_di(chiave)
	var v := _voce(tipo, st)
	if tipo == "fionde":
		return _disegna_fionda(ci, base, v, e, stato)
	if tipo == "muri":
		return _disegna_muro(ci, base, v, e, desc)
	var immagini = v.get("immagini", null)
	if not immagini is Dictionary or (immagini as Dictionary).is_empty():
		return false
	var pos: Vector2 = e.get("pos", Vector2.ZERO)
	var ang := float(e.get("angolo", 0.0))
	var fl := clampf(float(stato.get("flash", 0.0)), 0.0, 1.0)
	var img: Dictionary = {}
	match tipo:
		"bumper":
			var nome := "riposo"
			if (fl > 0.05 or bool(e.get("acceso", false))) and immagini.has("acceso"):
				nome = "acceso"
			img = immagini.get(nome, immagini.get("riposo", {}))
			if img.is_empty(): return false
			var k := _scala(img, v, float(e.get("raggio", 26.0)), float(v.get("raggio_pezzo_mm", 0.0)))
			if not _disegna_im(ci, base, img, pos, 0.0, k):
				return false
			if fl > 0.05 and immagini.has("acceso") and str(img.get("file", "")) != str(immagini["acceso"].get("file", "")):
				# lampo del colpo: si somma l'immagine accesa
				var ta := texture(str(immagini["acceso"].get("file", "")))
				if ta != null:
					var w := float(immagini["acceso"].get("larghezza_mm", 40.0)) * k
					var h := float(immagini["acceso"].get("altezza_mm", 40.0)) * k
					var anc2: Array = immagini["acceso"].get("ancora", [0.5, 0.5])
					ci.draw_set_transform_matrix(base * Transform2D(0.0, pos))
					ci.draw_texture_rect(ta, Rect2(Vector2(-float(anc2[0]) * w, -float(anc2[1]) * h), Vector2(w, h)), false, Color(1, 1, 1, fl * 0.55))
					ci.draw_set_transform_matrix(base)
			# K5 rev2: cottura senza cappello (buco trasparente al centro) -> cappello neutro col colore del materiale.
			# J: il buco e' piu' in alto dell'ancora (bumper alto, vista inclinata): centro misurato in _info_bumper.
			var cap_info := _info_bumper(img)
			if not bool(cap_info.get("ha_cappello", true)):
				var w_cap_mm := float(img.get("larghezza_mm", 40.0))
				var r_cap := (float(cap_info.get("buco_px", 0.0)) / maxf(float(cap_info.get("w", 1.0)), 1.0)) * w_cap_mm * k * 1.04
				var centro_buco := Vector2(float(cap_info.get("centro_x_mm", 0.0)), float(cap_info.get("centro_y_mm", 0.0))) * k
				var sorg_cap := _cappello_neutro()
				if not sorg_cap.is_empty():
					var tinta_cap := _colore_materiale_bumper(v)
					if fl > 0.05:
						tinta_cap = tinta_cap.lerp(Color.WHITE, clampf(fl, 0.0, 1.0) * 0.6)
					_disegna_cappello(ci, base, pos + centro_buco, r_cap, sorg_cap, tinta_cap)
			return true
		"bersagli":
			var nome2 := "su"
			if bool(stato.get("giu", false)) and immagini.has("giu"):
				nome2 = "giu"
			elif fl > 0.05 and immagini.has("colpito"):
				nome2 = "colpito"
			img = immagini.get(nome2, immagini.get("su", immagini.values()[0] if (immagini as Dictionary).size() > 0 else {}))
			if img.is_empty(): return false
			var dim: Vector2 = e.get("dim", Vector2(24, 8))
			var k2 := _scala(img, v, dim.x, float(v.get("larghezza_pezzo_mm", 0.0)))
			return _disegna_im(ci, base, img, pos, ang, k2)
		"buche":
			img = immagini.get("riposo", {})
			if img.is_empty(): return false
			var k3 := _scala(img, v, float(e.get("raggio", 14.0)), float(v.get("raggio_pezzo_mm", 0.0)))
			return _disegna_im(ci, base, img, pos, 0.0, k3)
		"cancelli":
			# 5 fotogrammi cotti (0 = chiuso, 90 = aperto): il piu' vicino all'apertura viva
			var ap := clampf(float(stato.get("apertura", 0.0)), 0.0, 1.0)
			var best := ""
			var best_d := 1e9
			for k in immagini:
				var im_c: Dictionary = immagini[k]
				var d_c := absf(float(im_c.get("apertura", 0.0)) - ap)
				if d_c < best_d:
					best_d = d_c
					best = str(k)
			img = immagini.get(best, {})
			if img.is_empty(): return false
			var k4 := _scala(img, v, float(e.get("larghezza", 46.0)), float(v.get("larghezza_pezzo_mm", 0.0)))
			return _disegna_im(ci, base, img, pos, ang, k4)
		"sensori":
			var nome4 := "premuto" if bool(stato.get("premuto", false)) else "riposo"
			img = immagini.get(nome4, immagini.get("riposo", {}))
			if img.is_empty(): return false
			var dim2: Vector2 = e.get("dim", Vector2(36, 8))
			# il pezzo chiede dim (lunghezza x larghezza): si scala il lato PIU' LUNGO del pezzo (core, senza i margini
			# d'ombra della PNG: larghezza_pezzo_mm dell'indice) sul lato piu' lungo di dim. Cosi' filo_a (dim 40) e'
			# lungo 40 mm, la stella (dim 30) 30 mm, e il fotogramma premuto ha la stessa scala del riposo.
			var dim_max := maxf(dim2.x, dim2.y)
			var k5 := dim_max / maxf(float(v.get("larghezza_pezzo_mm", 1.0)), 0.001)
			var rot := float(e.get("rotation", 0.0))
			return _disegna_im(ci, base, img, pos, deg_to_rad(rot), k5)
		"elastici":
			img = immagini.get("riposo", {})
			if img.is_empty(): return false
			var k6 := _scala(img, v, float(e.get("raggio", 6.0)) + 2.0, float(v.get("raggio_pezzo_mm", 0.0)))
			return _disegna_im(ci, base, img, pos, 0.0, k6)
		"fionde":
			return _disegna_fionda(ci, base, v, e, stato)
		"spinner":
			# lo spinner (staffe + piastra) lo compone PittorePezzi.disegna / vista_2d.disegna_spinner
			return false
		"pallina":
			return false
		"inserti":
			return false
		"molla":
			return false
	return false

# ---- fionda: plastica come poligono texturizzato sui punti del pezzo + gomma come STRISCIA lungo i lati (dentro)
static func _disegna_fionda(ci: CanvasItem, base: Transform2D, v: Dictionary, e: Dictionary, stato := {}) -> bool:
	var im_g = v.get("gomma", null)
	# voce composta da uno stile del tavolo: può avere più gomme (rossa/nera); si sceglie col colore del pezzo
	if v.get("gomme") is Dictionary:
		var tok_g := _token_colore(e.get("colore", null))
		if tok_g != "":
			for k in v["gomme"]:
				var gg = v["gomme"][k]
				if gg is Dictionary and _contiene_token(str(k).to_lower() + " " + _testo_voce(str(k), gg), tok_g):
					im_g = gg
					break
	var im_p = v.get("plastica", null)
	if not (im_g is Dictionary) or not (im_p is Dictionary):
		return false
	var tg := texture(str((im_g as Dictionary).get("file", "")))
	var tp := texture(str((im_p as Dictionary).get("file", "")))
	if tg == null or tp == null:
		return false
	ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var punti = e.get("punti", null)
	if punti == null or punti.size() < 3:
		return false
	var n: int = int(punti.size())
	var T0 := Vector2(float(punti[0].x), float(punti[0].y))
	var T1 := Vector2(float(punti[n / 2].x), float(punti[n / 2].y))
	var T2 := Vector2(float(punti[n - 1].x), float(punti[n - 1].y))
	var cen := (T0 + T1 + T2) / 3.0
	var colpita := float(stato.get("flash", 0.0)) > 0.05
	var bordo: Array = [T0, T1, T2]
	if colpita:
		var mid := (T0 + T2) * 0.5
		bordo = [T0, T1, T2, mid.lerp(cen, 0.22)]
	ci.draw_set_transform_matrix(base)
	var fr := _px_mm(ci, base)              # 1 pixel dello schermo in mm: frangia antialias dei bordi
	# ---- plastica: poligono con la texture cotta (un po' dentro il bordo, cosi' la gomma resta sopra)
	var poly := PackedVector2Array()
	for q in bordo:
		poly.append(cen + (q - cen) * 0.93)
	if poly.size() >= 3 and Geometry2D.triangulate_polygon(poly).size() > 0:
		var mn := poly[0]
		var mx := poly[0]
		for q in poly:
			mn = Vector2(minf(mn.x, q.x), minf(mn.y, q.y))
			mx = Vector2(maxf(mx.x, q.x), maxf(mx.y, q.y))
		var siz := Vector2(maxf(mx.x - mn.x, 1.0), maxf(mx.y - mn.y, 1.0))
		var uv := PackedVector2Array()
		for q in poly:
			uv.append(Vector2((q.x - mn.x) / siz.x, (q.y - mn.y) / siz.y))
		ci.draw_colored_polygon(poly, Color.WHITE, uv, tp)
		_frangia_poligono(ci, poly, mn, siz, tp, fr)
	# ---- gomma: striscia lungo i lati, tasselli interi, verso l'interno del triangolo
	var w_g := maxf(float((im_g as Dictionary).get("altezza_mm", 9.0)) * MM_VPX, 2.0)
	var tile := maxf(float((im_g as Dictionary).get("lunghezza_tratto_mm", 110.0)) * MM_VPX, 4.0)
	# bordo interno del poligono (spostato di w_g verso il centro): le strisce stanno fra bordo e bordo interno,
	# cosi' non escono dal triangolo nemmeno negli angoli stretti
	var dentro_p := _poligono_inset(bordo, cen, w_g)
	for k in bordo.size():
		var a: Vector2 = bordo[k]
		var b: Vector2 = bordo[(k + 1) % bordo.size()]
		var ia: Vector2 = dentro_p[k]
		var ib: Vector2 = dentro_p[(k + 1) % bordo.size()]
		_gomma_tratto(ci, a, b, ia, ib, tile, tg, fr)
	ci.draw_set_transform_matrix(base)
	return true

## Poligono spostato verso `cen` di `w` (i vertici sono l'incrocio delle parallele ai lati).
static func _poligono_inset(poly: Array, cen: Vector2, w: float) -> Array:
	var n := poly.size()
	var out: Array = []
	for i in n:
		var a: Vector2 = poly[(i + n - 1) % n]
		var b: Vector2 = poly[i]
		var c: Vector2 = poly[(i + 1) % n]
		var d1 := (b - a).normalized()
		var d2 := (c - b).normalized()
		var n1 := Vector2(-d1.y, d1.x)
		if n1.dot(cen - a) < 0.0: n1 = -n1
		var n2 := Vector2(-d2.y, d2.x)
		if n2.dot(cen - b) < 0.0: n2 = -n2
		var p1 := a + n1 * w
		var p2 := b + n2 * w
		var den := d1.x * d2.y - d2.x * d1.y
		if absf(den) < 0.05:
			out.append(b + n1 * w)
		else:
			var t := ((p2.x - p1.x) * d2.y - d2.x * (p2.y - p1.y)) / den
			out.append(p1 + d1 * t)
	return out

## Un tratto di gomma: striscia texturizzata tassellata (tasselli interi, come le rampe di K1) fra il lato a-b e
## il suo bordo interno ia-ib, texture `tex` lunga `tile` mm.
static func _gomma_tratto(ci: CanvasItem, a: Vector2, b: Vector2, ia: Vector2, ib: Vector2, tile: float, tex: Texture2D,
		f := 0.0) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.01:
		return
	var dir := d / L
	var tile_mm := maxf(tile, 1.0)
	var nt := maxi(1, int(ceil(L / tile_mm)))
	var seg := L / float(nt)
	var puntos := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for k in nt:
		var t0 := float(k) / float(nt)
		var t1 := float(k + 1) / float(nt)
		var p0 := a.lerp(b, t0)
		var p1 := a.lerp(b, t1)
		var i0 := ia.lerp(ib, t0)
		var i1 := ia.lerp(ib, t1)
		var frac := minf((t1 - t0) * L / tile_mm, 1.0)
		var bi := puntos.size()
		puntos.append(p0); uvs.append(Vector2(0.0, 0.0))
		puntos.append(p1); uvs.append(Vector2(frac, 0.0))
		puntos.append(i1); uvs.append(Vector2(frac, 1.0))
		puntos.append(i0); uvs.append(Vector2(0.0, 1.0))
		for q in 4:
			cols.append(Color.WHITE)
		idx.append_array(PackedInt32Array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3]))
		if f > 0.0:
			# frangia antialias (L): 1 pixel FUORI dai due lati lunghi (esterno verso il piano, interno verso la
			# plastica), alpha 1 sul bordo -> 0 fuori; il tratto resta pieno fino al bordo vero
			for lato in [0, 1]:
				var e0: Vector2 = p0 if lato == 0 else i0
				var e1: Vector2 = p1 if lato == 0 else i1
				var o0: Vector2 = (p0 - i0) if lato == 0 else (i0 - p0)
				var o1: Vector2 = (p1 - i1) if lato == 0 else (i1 - p1)
				if o0.length() < 0.001 and o1.length() < 0.001:
					continue
				if o0.length() < 0.001:
					o0 = o1
				if o1.length() < 0.001:
					o1 = o0
				var fa := e0 + o0.normalized() * f
				var fb := e1 + o1.normalized() * f
				var vv := 0.0 if lato == 0 else 1.0
				var bj := puntos.size()
				puntos.append(e0); uvs.append(Vector2(0.0, vv))
				puntos.append(fa); uvs.append(Vector2(0.0, vv))
				puntos.append(fb); uvs.append(Vector2(frac, vv))
				puntos.append(e1); uvs.append(Vector2(frac, vv))
				cols.append(Color.WHITE)
				cols.append(Color(1, 1, 1, 0))
				cols.append(Color(1, 1, 1, 0))
				cols.append(Color.WHITE)
				idx.append_array(PackedInt32Array([bj, bj + 1, bj + 2, bj, bj + 2, bj + 3]))
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, puntos, cols, uvs,
		PackedInt32Array(), PackedFloat32Array(), tex.get_rid())

# ---- paletta (flipper): una immagine a riposo che ruota col pezzo (sinistra: verso +1, destra: verso -1)
## `t` = trasformazione della paletta (perno in origine, rotazione = angolo attuale). Falso se non usa la libreria.
static func disegna_paletta(ci: CanvasItem, e: Dictionary, desc: Dictionary, base: Transform2D, t: Transform2D) -> bool:
	var st := stile("palette", e, desc)
	if st == "":
		return false
	var v := _voce("palette", st)
	var immagini = v.get("immagini", null)
	if not immagini is Dictionary or (immagini as Dictionary).is_empty():
		return false
	var img: Dictionary = immagini.get("riposo", {})
	if img.is_empty():
		return false
	var k := _scala(img, v, float(e.get("lunghezza", 60.0)), float(v.get("lunghezza_pezzo_mm", 0.0)))
	var verso := -1.0 if float(e.get("verso", 1.0)) < 0.0 else 1.0
	return _disegna_im(ci, base * t, img, Vector2.ZERO, 0.0, k, verso < 0.0)

# ---- spinner: fotogrammi di rotazione (piastra piatta schiacciata: 90 = vista piena, 0 = di taglio)
## `ang_tps` = angolo dello spinner in TPS (0 = piastra piena). Falso se non usa la libreria.
static func disegna_spinner(ci: CanvasItem, e: Dictionary, desc: Dictionary, base: Transform2D, ang_tps: float) -> bool:
	var st := stile("spinner", e, desc)
	if st == "":
		return false
	var v := _voce("spinner", st)
	var immagini = v.get("immagini", null)
	if not immagini is Dictionary or (immagini as Dictionary).is_empty():
		return false
	var s := absf(cos(ang_tps))          # 1 = piastra piena, 0 = di taglio (stessa convenzione del disegno di sempre)
	var miglior := ""
	var migliore_d := 1e9
	for k in immagini:
		var im: Dictionary = immagini[k]
		var g := float(im.get("angolo_gradi", 90.0))
		var d := absf(sin(deg_to_rad(g)) - s)
		if d < migliore_d:
			migliore_d = d
			miglior = str(k)
	if miglior == "":
		return false
	var img: Dictionary = immagini[miglior]
	var kk := _scala(img, v, float(e.get("larghezza", 38.0)), float(v.get("larghezza_pezzo_mm", 0.0)))
	return _disegna_im(ci, base, img, e.get("pos", Vector2.ZERO), float(e.get("angolo", 0.0)), kk)

# ---- luci: due sprite (base spenta + alone acceso con BLEND_MODE_ADD) per la regia delle luci del gioco.
## Restituisce [Sprite2D acceso, Color.WHITE, Sprite2D spento] come `_ins` di vista_2d, oppure [] se il pezzo non
## chiede la libreria. L'accensione (0..1) la fa `accendi`: modulate dell'acceso = accensione (il colore e' cotto).
static func crea_luce_nodo(padre: Node2D, e: Dictionary, desc: Dictionary) -> Array:
	var st := stile("inserti", e, desc)
	if st == "":
		return []
	var v := _voce("inserti", st)
	var immagini = v.get("immagini", null)
	if not immagini is Dictionary or (immagini as Dictionary).is_empty():
		return []
	var dim: Vector2 = e.get("dim", Vector2(20, 20))
	var k := _scala({}, v, maxf(dim.x, 0.001), float(v.get("larghezza_pezzo_mm", 0.0)))
	var pos: Vector2 = e.get("pos", Vector2.ZERO)
	var nodi: Array = []
	for chiave in ["spento", "acceso"]:
		var im = immagini.get(chiave, {})
		var t := texture(str(im.get("file", ""))) if im is Dictionary and not (im as Dictionary).is_empty() else null
		var sp := Sprite2D.new()
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if t != null:
			var w := float(im.get("larghezza_mm", 40.0)) * k
			var h := float(im.get("altezza_mm", 40.0)) * k
			var anc: Array = im.get("ancora", [0.5, 0.5])
			sp.texture = t
			sp.scale = Vector2(w / float(t.get_width()), h / float(t.get_height()))
			sp.position = pos - Vector2(float(anc[0]) * w, float(anc[1]) * h)
			if chiave == "acceso":
				var m := CanvasItemMaterial.new()
				m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
				sp.material = m
				sp.modulate = Color(0, 0, 0, 0)
				sp.visible = false
		padre.add_child(sp)
		nodi.append(sp)
	if nodi.size() < 2:
		return []
	return [nodi[1], Color.WHITE, nodi[0]]

# ---- luci: inserto/lampadina. Disegna la base (lente o bulbo) + l'alone additivo secondo `accensione` (0..1).
## Falso se il pezzo non usa la libreria. `acc` = accensione 0..1.
static func disegna_luce(ci: CanvasItem, e: Dictionary, desc: Dictionary, base: Transform2D, acc: float, come_nodo := false, padre: Node2D = null) -> bool:
	var st := stile("inserti", e, desc)
	if st == "":
		return false
	var v := _voce("inserti", st)
	var immagini = v.get("immagini", null)
	if not immagini is Dictionary or (immagini as Dictionary).is_empty():
		return false
	var pos: Vector2 = e.get("pos", Vector2.ZERO)
	var dim: Vector2 = e.get("dim", Vector2(20, 20))
	var k := _scala({}, v, maxf(dim.x, 0.001), float(v.get("larghezza_pezzo_mm", 0.0)))
	if not come_nodo:
		var b: Dictionary = immagini.get("spento", {})
		if not b.is_empty():
			_disegna_im(ci, base, b, pos, 0.0, k)
		var a: Dictionary = immagini.get("acceso", {})
		if not a.is_empty() and acc > 0.004:
			var tex := texture(str(a.get("file", "")))
			if tex != null:
				var w := float(a.get("larghezza_mm", 40.0)) * k
				var h := float(a.get("altezza_mm", 40.0)) * k
				var anc: Array = a.get("ancora", [0.5, 0.5])
				ci.draw_set_transform_matrix(base * Transform2D(0.0, pos))
				ci.draw_texture_rect(tex, Rect2(Vector2(-float(anc[0]) * w, -float(anc[1]) * h), Vector2(w, h)), false, Color(1, 1, 1, clampf(acc, 0.0, 1.0)))
				ci.draw_set_transform_matrix(base)
		return true
	return false

# ---- molla (lanciatore): pose di tiro dal fondo della corsia verso la punta.
## `lancio` = desc["lancio"] (pos, corsia_x), `carica` 0..1 (0 = a riposo, 1 = tutta tirata);
## `fondo_y` e `larghezza_tavolo` danno la corsia (lunghezza disponibile e larghezza).
static func disegna_molla(ci: CanvasItem, lancio: Dictionary, desc: Dictionary, base: Transform2D, carica: float, fondo_y: float, larghezza_tavolo := 0.0) -> bool:
	var st := stile("molla", lancio, desc)
	if st == "":
		return false
	var v := _voce("molla", st)
	var immagini = v.get("immagini", null)
	if not immagini is Dictionary or (immagini as Dictionary).is_empty():
		return false
	# posa più vicina alla carica (0 = riposo, 100 = tirata)
	var miglior := ""
	var migliore_d := 1e9
	for k in immagini:
		var im: Dictionary = immagini[k]
		var d := absf(float(im.get("tirata", 0.0)) - clampf(carica, 0.0, 1.0))
		if d < migliore_d:
			migliore_d = d
			miglior = str(k)
	if miglior == "":
		# chiavi non numeriche: prima
		for k in immagini:
			miglior = str(k); break
	var img: Dictionary = immagini[miglior]
	var lp: Vector2 = lancio.get("pos", Vector2.ZERO)
	# la corsia disponibile: dalla punta a riposo (lp + 14.5, come importa_vpx) al fondo del tavolo
	var disponibile := maxf(fondo_y - (lp.y + 14.5), 4.0)
	var altezza_riposo := float(v.get("altezza_riposo_mm", 100.0))
	var larghezza_riposo := float(v.get("larghezza_riposo_mm", 20.0))
	# scala dalla corsia del tavolo: in lunghezza (punta -> fondo) e in larghezza (corsia_x -> sponda destra)
	var k_len := disponibile / maxf(altezza_riposo, 0.001)
	var k := k_len
	if larghezza_tavolo > 0.0:
		var corsia_x := float(lancio.get("corsia_x", 0.0))
		var lane_w := maxf(larghezza_tavolo - corsia_x, 8.0)
		var k_lar := lane_w * 0.85 / maxf(larghezza_riposo, 0.001)
		k = minf(k_len, k_lar)
	return _disegna_im(ci, base, img, Vector2(lp.x, fondo_y - 2.0), 0.0, k)

# ---- pallina: immagine cotta della pallina (se il tavolo chiede la libreria per «pallina»)
static func raggio_pallina(desc: Dictionary, raggio_tps := 13.5) -> float:
	if stile("pallina", {}, desc) == "":
		return 0.0
	return raggio_tps

static func disegna_pallina(ci: CanvasItem, pos: Vector2, raggio: float, desc: Dictionary, base := Transform2D.IDENTITY) -> bool:
	var st := stile("pallina", {}, desc)
	if st == "":
		return false
	var v := _voce("pallina", st)
	var immagini = v.get("immagini", null)
	if not immagini is Dictionary or (immagini as Dictionary).is_empty():
		return false
	var img: Dictionary = immagini.get("riposo", {})
	if img.is_empty():
		return false
	# 20/12 (Opus): larghezza_mm e' GIA' in mm (128 px / 5,09 px per mm = 25,1 mm, la pallina vera e' 27 mm): prima si
	var diam := raggio * 2.0
	var kk := diam / maxf(float(img.get("larghezza_mm", 27.0)), 0.001)
	return _disegna_im(ci, base, img, pos, 0.0, kk)

# ================================================================ kit a forma libera: STRISCE
static func _v3(q) -> Vector3:
	if q is Vector3: return q
	if q is Vector2: return Vector3(q.x, q.y, 0.0)
	if q is Array and q.size() >= 2: return Vector3(float(q[0]), float(q[1]), float(q[2]) if q.size() > 2 else 0.0)
	return Vector3.ZERO

static func _piatto(e: Dictionary, desc: Dictionary) -> bool:
	var a := str(e.get("aspetto", ""))
	if a == "": a = str(desc.get("aspetto", "3d")) if desc is Dictionary else "3d"
	return a == "piatto"

## Normali con raccordo (miter) di una polilinea: per ogni vertice la normale e' la bisettrice delle normali dei tratti,
## con fattore 1/cos(meta' angolo) (fino a 2.2): negli angoli e nelle curve la striscia resta larga uguale, senza fessure.
## Torna [[normale, miter], …]. Convenzione: y in giu'; la normale e' il lato destro del verso di percorrenza.
static func _normali(pts: Array, chiuso: bool) -> Array:
	var n := pts.size()
	var out: Array = []
	if n < 2:
		for i in n: out.append([Vector2(0, 1), 1.0])
		return out
	var nd: Array = []
	var nseg := n if chiuso else n - 1
	for i in nseg:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var d := b - a
		if d.length() < 0.00001:
			nd.append(Vector2(0, 1))
		else:
			nd.append(Vector2(-d.y, d.x).normalized())
	for i in n:
		var na: Vector2
		var nb: Vector2
		if chiuso:
			na = nd[(i - 1 + nseg) % nseg]
			nb = nd[i % nseg]
		else:
			na = nd[maxi(i - 1, 0)]
			nb = nd[mini(i, nseg - 1)]
		var bis := na + nb
		if bis.length() < 0.05:
			out.append([nb, 1.7])
			continue
		bis = bis.normalized()
		var cosm := clampf(bis.dot(na), 0.45, 1.0)
		out.append([bis, clampf(1.0 / cosm, 1.0, 1.7)])
	return out

## Emette una striscia texturizzata lungo la polilinea (mm): UV a tratti interi di `lun_tratto` (le PNG delle strisce
## sono periodiche: nessuna giuntura), colore per vertice, texture diversa per tratto (varianti di luce).
## `offs[i]` = scostamento dal centro al bordo v=0 (PNG in alto = lato sinistro/orario del verso); il bordo v=1 e' -offs.
## `chiuso`: giro chiuso (gomme ad anello) con i tratti allineati al giro.
static func _emetti(ci: CanvasItem, centri: Array, s_len: Array, off0: Array, off1: Array, lun_tratto: float, tex_piano: Texture2D, tex_seg: Array, cols: Array, chiuso := false,
		base := Transform2D.IDENTITY) -> void:
	var n := centri.size()
	if n < 2 or tex_piano == null:
		return
	ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var f := _px_mm(ci, base)               # frangia antialias di 1 pixel lungo i due lati della striscia
	var nseg := n if chiuso else n - 1
	if chiuso:
		var a0: Vector2 = centri[n - 1]
		var b0: Vector2 = centri[0]
		var s_tot: float = float(s_len[n - 1]) + a0.distance_to(b0)
		var nt := maxf(1.0, round(s_tot / maxf(lun_tratto, 1.0)))
		lun_tratto = s_tot / nt
	lun_tratto = maxf(lun_tratto, 1.0)
	var gruppi := {}
	for i in nseg:
		var ia := i
		var ib := (i + 1) % n
		var ca: Vector2 = centri[ia]
		var cb: Vector2 = centri[ib]
		var seg := ca.distance_to(cb)
		if seg < 0.0001:
			continue
		var t_tex := tex_piano
		if i < tex_seg.size() and tex_seg[i] != null:
			t_tex = tex_seg[i]
		var rid := t_tex.get_rid()
		if not gruppi.has(rid):
			gruppi[rid] = [PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array(), t_tex]
		var g: Array = gruppi[rid]
		var s0: float = float(s_len[ia])
		var s1: float = s0 + seg
		var oa0: Vector2 = off0[ia]
		var ob0: Vector2 = off0[ib]
		var oa1: Vector2 = off1[ia]
		var ob1: Vector2 = off1[ib]
		var col_a: Color = cols[ia] if ia < cols.size() else Color.WHITE
		var col_b: Color = cols[ib] if ib < cols.size() else Color.WHITE
		var sa := s0
		var guardia := 0
		while sa < s1 - 0.00001 and guardia < 8192:
			guardia += 1
			var k_tile: float = floorf(sa / lun_tratto)
			var confine: float = (k_tile + 1.0) * lun_tratto
			var sb: float = minf(s1, confine)
			if sb <= sa + 0.00001:
				sb = minf(s1, sa + lun_tratto)
			var ta: float = (sa - s0) / seg
			var tb: float = (sb - s0) / seg
			var pa := ca.lerp(cb, ta)
			var pb := ca.lerp(cb, tb)
			var oa := oa0.lerp(ob0, ta)
			var ob := oa0.lerp(ob0, tb)
			var oa_b := oa1.lerp(ob1, ta)
			var ob_b := oa1.lerp(ob1, tb)
			var ua: float = (sa - k_tile * lun_tratto) / lun_tratto
			var ub: float = (sb - k_tile * lun_tratto) / lun_tratto
			var p_arr: PackedVector2Array = g[0]; var u_arr: PackedVector2Array = g[1]
			var c_arr: PackedColorArray = g[2]; var i_arr: PackedInt32Array = g[3]
			var cola := col_a.lerp(col_b, ta)
			var colb := col_a.lerp(col_b, tb)
			# v=0 (cima della PNG) sul lato -normale (distanza off0); v=1 sul lato +normale (distanza off1)
			var e0a := pa - oa; var e0b := pb - ob       # bordi veri (v=0 e v=1)
			var e1a := pa + oa_b; var e1b := pb + ob_b
			var bi := p_arr.size()
			p_arr.append(e0a); u_arr.append(Vector2(ua, 0.0))
			p_arr.append(e1a); u_arr.append(Vector2(ua, 1.0))
			p_arr.append(e1b); u_arr.append(Vector2(ub, 1.0))
			p_arr.append(e0b); u_arr.append(Vector2(ub, 0.0))
			c_arr.append(cola); c_arr.append(cola); c_arr.append(colb); c_arr.append(colb)
			i_arr.append_array(PackedInt32Array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3]))
			# antialias (L): frangia esterna di 1 pixel sui due lati lunghi (alpha 1 sul bordo, 0 fuori), stessa
			# texture e stesse UV: il bordo non cambia posizione e la PNG (anche semitrasparente) non si scurisce
			if f > 0.0:
				for lato in [0, 1]:
					var e_a: Vector2 = e0a if lato == 0 else e1a
					var e_b: Vector2 = e0b if lato == 0 else e1b
					var d_a: Vector2 = -oa if lato == 0 else oa_b
					var d_b: Vector2 = -ob if lato == 0 else ob_b
					if d_a.length() < 0.001 and d_b.length() < 0.001:
						continue
					if d_a.length() < 0.001:
						d_a = d_b
					if d_b.length() < 0.001:
						d_b = d_a
					var fa2 := e_a + d_a.normalized() * f
					var fb2 := e_b + d_b.normalized() * f
					var vv := 0.0 if lato == 0 else 1.0
					var bj := p_arr.size()
					p_arr.append(e_a); u_arr.append(Vector2(ua, vv))
					p_arr.append(fa2); u_arr.append(Vector2(ua, vv))
					p_arr.append(fb2); u_arr.append(Vector2(ub, vv))
					p_arr.append(e_b); u_arr.append(Vector2(ub, vv))
					c_arr.append(cola); c_arr.append(Color(cola.r, cola.g, cola.b, 0.0))
					c_arr.append(Color(colb.r, colb.g, colb.b, 0.0)); c_arr.append(colb)
					i_arr.append_array(PackedInt32Array([bj, bj + 1, bj + 2, bj, bj + 2, bj + 3]))
			g[0] = p_arr; g[1] = u_arr; g[2] = c_arr; g[3] = i_arr
			sa = sb
	for rid in gruppi:
		var g: Array = gruppi[rid]
		if (g[0] as PackedVector2Array).size() >= 4:
			RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), g[3], g[0], g[2], g[1],
				PackedInt32Array(), PackedFloat32Array(), (g[4] as Texture2D).get_rid())

## Scostamenti per `_emetti` di una striscia con PNG alta `png_h` mm il cui punto d'aggancio (ancora_v) e' a
## `anc` dall'alto: il bordo v=0 sta a anc*png_h sul lato -normale, il bordo v=1 a (1-anc)*png_h sull'altro.
## Torna [off0, off1]: distanza dal centro al bordo v=0 (cima PNG, ancora `anc` dall'alto) e al bordo v=1
## (1 - anc). Con ancora 0.5 sono simmetrici; con ancora diversa (es. 0.56 delle rampe a 3/4 fili, 0.70 dei muri)
## la striscia sta sul percorso con il punto d'aggancio giusto e l'altezza totale e' png_h (non 2*anc*png_h).
static func _scostamenti(m: Array, png_h: float, anc: float) -> Array:
	var o0: Array = []
	var o1: Array = []
	for q in m:
		var nn: Vector2 = q[0]
		var mit: float = q[1]
		o0.append(nn * (mit * png_h * anc))
		o1.append(nn * (mit * png_h * (1.0 - anc)))
	return [o0, o1]

## Sfasamenti per una striscia simmetrica (larghezza `hw` per lato, senza ancora): v=0 e v=1 a +-hw.
static func _scostamenti_sim(m: Array, hw: float) -> Array:
	var o0: Array = []
	var o1: Array = []
	for q in m:
		var nn: Vector2 = q[0]
		var mit: float = q[1]
		o0.append(nn * (mit * hw))
		o1.append(nn * (mit * hw))
	return [o0, o1]

## Disegna una rampa con il kit (striscia piegata + inizio + fine + supporti/staffe + ombra). Falso se non chiede la
## libreria. La striscia usa la variante di luce cotta per la pendenza del tratto (salita/piano/discesa), si schiarisce
## con la quota; l'ombra e' la stessa striscia in nero, spostata e allungata con la quota.
static func disegna_rampa(ci: CanvasItem, e: Dictionary, desc: Dictionary, base := Transform2D.IDENTITY) -> bool:
	if not (e is Dictionary):
		return false
	var st := stile("rampe", e, desc)
	if st == "":
		return false
	var v := _voce("rampa", st)
	if v.is_empty() or not v.has("striscia") or bool(v.get("invisibile", false)):
		return false
	var sorgente = e.get("punti_gioco", null)
	if not (sorgente is Array) or (sorgente as Array).is_empty():
		sorgente = e.get("punti", [])
	if not (sorgente is Array) or (sorgente as Array).size() < 2:
		return false
	var grezzi: Array = []
	for q in sorgente:
		grezzi.append(_v3(q))
	var pts: Array = Binario.levigato(grezzi)
	if pts.size() < 2:
		return false
	var piatto := _piatto(e, desc)
	var striscia: Dictionary = v["striscia"]
	var inizio: Dictionary = v.get("inizio", {})
	var fine: Dictionary = v.get("fine", {})
	var supporto: Dictionary = v.get("supporto", {})
	var staffa: Dictionary = v.get("staffa", {})
	var larghezza := float(e.get("larghezza", v.get("larghezza_mm", 60.0)))
	# il corridoio della striscia (tra le rotaie / pareti di base) e' quello che corrisponde alla larghezza chiesta
	var vis := float(striscia.get("larghezza_visiva_mm", striscia.get("altezza_mm", v.get("larghezza_mm", 60.0))))
	var scala := larghezza / maxf(vis, 0.001)
	var png_h := float(striscia.get("altezza_mm", vis)) * scala
	var anc := float(striscia.get("ancora_v", 0.5))
	var tex_s := texture(str(striscia.get("file", "")))
	var tex_i := texture(str(inizio.get("file", ""))) if not inizio.is_empty() else null
	var tex_f := texture(str(fine.get("file", ""))) if not fine.is_empty() else null
	var tex_sup := texture(str(supporto.get("file", ""))) if not supporto.is_empty() else null
	var tex_st := texture(str(staffa.get("file", ""))) if not staffa.is_empty() else null
	if tex_s == null:
		return false
	ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# varianti di luce cotte per pendenza (salita / piano / discesa)
	var var_tex := {"piano": tex_s}
	var varianti = v.get("varianti", null)
	if varianti is Dictionary:
		for nome_v in ["salita", "discesa"]:
			if varianti.has(nome_v) and varianti[nome_v] is Dictionary:
				var t := texture(str((varianti[nome_v] as Dictionary).get("file", "")))
				if t != null:
					var_tex[nome_v] = t
	# ---- punti della linea: centro (mm), normale, quota
	var vista := VistaCamera.vettore(desc)     # I: inclinazione della vista (mm del piano per mm di quota)
	var n := pts.size()
	var c: Array = []
	var nor: Array = []
	var zs: Array = []
	var s_len: Array = [0.0]
	for i in n:
		var prima: Vector3 = pts[maxi(i - 1, 0)]
		var dopo: Vector3 = pts[mini(i + 1, n - 1)]
		var d := Vector2(dopo.x - prima.x, dopo.y - prima.y)
		if d.length() > 0.0001:
			d = d.normalized()
		else:
			d = Vector2.UP
		var z: float = maxf(float(pts[i].z), 0.0)
		var pos := Vector2(pts[i].x, pts[i].y)
		if not piatto:
			pos += vista * z
		c.append(pos)
		nor.append(Vector2(-d.y, d.x))
		zs.append(z)
		if i > 0:
			s_len.append(float(s_len[i - 1]) + (c[i] as Vector2).distance_to(c[i - 1]))
	ci.draw_set_transform_matrix(base)
	var m := _normali(c, false)
	var offs := _scostamenti(m, png_h, anc)
	var cols: Array = []
	for i in n:
		var z: float = zs[i]
		var t_luce := clampf(1.0 - z / 45.0, 0.0, 1.0)      # luce per quota: piu' in basso un po' in ombra
		cols.append(Color.WHITE.lerp(Color(0.90, 0.90, 0.92), t_luce * 0.55))
	var lun_tratto := maxf(float(striscia.get("lunghezza_tratto_mm", striscia.get("altezza_mm", 100.0))) * scala, 1.0)
	# K2c: stile con immagine originale stesa su tutta la rampa (VUPIICS ramp.cpp, image_alignment Wrap: U
	# trasversale, V = 1 - distanza/lunghezza totale): la PNG cotta si stira su tutto il percorso, non si ripete.
	var stira := bool(striscia.get("stira", false))
	if stira:
		lun_tratto = maxf(float(s_len[n - 1]), 1.0)
	# L: gli stili dei tavoli usano UNA sola immagine lungo la rampa, come VUPIICS (la luce per pendenza e' una
	# approssimazione della cottura: cambiando variante a ogni tratto si vedeva uno stacco netto di tono).
	# Le varianti salita/piano/discesa restano solo per la libreria base (kit K4).
	var varianti_per_tratto := (not stira) and (_tavolo_di(st) == "" or _tavolo_di(st) == "base")
	# ---- supporti a intervallo lungo il percorso (ogni 70 mm, dal primo a 45 mm) dove la quota supera 12:
	#      staffa trasversale per i kit fili, palo per il kit plastica. Disegnati PRIMA della striscia: le punte
	#      della staffa escono ai lati, il resto non sporca il fondo della rampa.
	if not piatto and (tex_st != null or tex_sup != null):
		var dim_sup := Vector2(float(supporto.get("larghezza_mm", 16.0)), float(supporto.get("altezza_mm", 16.0))) * scala
		var dim_st := Vector2(float(staffa.get("larghezza_mm", 70.0)), float(staffa.get("altezza_mm", 7.0))) * scala
		var lung_tot: float = float(s_len[n - 1])
		var prossima := 45.0
		var j := 1
		while prossima <= lung_tot and j < n:
			while j < n - 1 and float(s_len[j]) < prossima:
				j += 1
			var seg := float(s_len[j]) - float(s_len[j - 1])
			var t := clampf((prossima - float(s_len[j - 1])) / maxf(seg, 0.0001), 0.0, 1.0)
			var z := lerpf(float(zs[j - 1]), float(zs[j]), t)
			if z > 12.0:
				var cpos: Vector2 = (c[j - 1] as Vector2).lerp(c[j], t)
				var nn: Vector2 = (nor[j - 1] as Vector2).lerp(nor[j], t)
				if nn.length() > 0.001:
					nn = nn.normalized()
				if tex_st != null:
					ci.draw_set_transform_matrix(base * Transform2D(nn.angle(), cpos))
					ci.draw_texture_rect(tex_st, Rect2(-dim_st * 0.5, dim_st), false, Color.WHITE)
					ci.draw_set_transform_matrix(base)
				else:
					ci.draw_set_transform_matrix(base * Transform2D(0.0, cpos))
					ci.draw_texture_rect(tex_sup, Rect2(-dim_sup * 0.5, dim_sup), false, Color.WHITE)
					ci.draw_set_transform_matrix(base)
			prossima += 70.0
	# ---- striscia: texture per tratto secondo la pendenza (salita / piano / discesa). Nessuna ombra finta sotto:
	#      nel riferimento di VUPIICS in gioco il fondo semitrasparente lascia vedere il piano tale e quale (l'ombra
	#      sotto avrebbe cambiato la trasparenza del fondo).
	var tex_seg: Array = []
	if varianti_per_tratto:
		for i in range(1, n):
			var ds: float = (c[i] as Vector2).distance_to(c[i - 1])
			var dz: float = float(zs[i]) - float(zs[i - 1])
			var pend := dz / maxf(ds, 0.001)
			var nome_v := "salita" if pend > 0.06 else ("discesa" if pend < -0.06 else "piano")
			tex_seg.append(var_tex.get(nome_v, tex_s))
	_emetti(ci, c, s_len, offs[0], offs[1], lun_tratto, tex_s, tex_seg, cols, false, base)
	# ---- pezzi di inizio e fine (lato largo verso l'esterno; ancora e scala propri della PNG del capo).
	#      Con l'immagine stesa su tutta la rampa (stira) i capi non si disegnano: l'immagine li copre gia'.
	if not stira:
		var cap_i_off := (0.5 - float(inizio.get("ancora_v", anc))) * float(inizio.get("altezza_mm", png_h / maxf(scala, 0.001))) * scala
		var cap_f_off := (0.5 - float(fine.get("ancora_v", anc))) * float(fine.get("altezza_mm", png_h / maxf(scala, 0.001))) * scala
		_disegna_capo(ci, base, tex_i, inizio, (c[0] as Vector2) + (m[0][0] as Vector2) * cap_i_off,
			-((c[1] as Vector2) - (c[0] as Vector2)).normalized() if n >= 2 else Vector2.UP, scala)
		_disegna_capo(ci, base, tex_f, fine, (c[n - 1] as Vector2) + (m[n - 1][0] as Vector2) * cap_f_off,
			((c[n - 1] as Vector2) - (c[n - 2] as Vector2)).normalized() if n >= 2 else Vector2.DOWN, scala)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	return true

static func _disegna_capo(ci: CanvasItem, base: Transform2D, tex: Texture2D, dati: Dictionary, attacco: Vector2, verso_esterno: Vector2, scala: float) -> void:
	if tex == null or dati.is_empty():
		return
	var w_mm := float(dati.get("larghezza_mm", 25.0)) * scala
	var h_mm := float(dati.get("altezza_mm", 70.0)) * scala
	var largo_locale := Vector2(1.0, 0.0) if str(dati.get("largo_in", "destra")) == "destra" else Vector2(-1.0, 0.0)
	var ang := verso_esterno.angle() - largo_locale.angle()
	var centro := attacco + verso_esterno * (w_mm * 0.5)
	var dim := Vector2(w_mm, h_mm)
	ci.draw_set_transform_matrix(base * Transform2D(ang, centro))
	ci.draw_texture_rect(tex, Rect2(-dim * 0.5, dim), false, Color.WHITE)
	ci.draw_set_transform_matrix(base)

# ---- MURI / GUIDE / GOMME: striscia lungo la linea (con raccordi miter), blocchi chiusi col piano texturizzato
static func _disegna_muro(ci: CanvasItem, base: Transform2D, v: Dictionary, e: Dictionary, desc: Dictionary) -> bool:
	var st := stile("muri", e, desc)
	if st == "":
		return false
	var striscia: Dictionary = v.get("striscia", {})
	var tex_s := texture(str(striscia.get("file", "")))
	if tex_s == null:
		return false
	ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var punti = e.get("punti", null)
	if punti == null:
		return false
	var pts: Array = []
	for q in punti:
		pts.append(Vector2(q.x, q.y))
	if pts.size() < 2:
		return false
	var chiuso := bool(e.get("chiuso", false))
	var nm := _nome_di(st)
	var tav := _tavolo_di(st)
	var txt := _testo_voce(nm, v)
	var gomma := nm.begins_with("gomma") or txt.contains("rubber") or txt.contains("gomma")
	var tint := Color.WHITE
	# la plastica trasparente della libreria base si tinge col colore del pezzo; gli stili dei tavoli sono già cotti
	if (tav == "" or tav == "base") and (nm == "plastica_sopra" or nm == "plastica_trasparente"):
		var cc = e.get("colore", null)
		if cc is Color:
			tint = cc
		else:
			tint = Color(0.35, 0.65, 0.95)
	ci.draw_set_transform_matrix(base)
	if chiuso and not gomma:
		return _disegna_blocco(ci, base, v, pts, tint, float(e.get("altezza", 24.0)), VistaCamera.vettore(desc))
	var png_h := float(striscia.get("altezza_mm", 8.0))
	var anc := float(striscia.get("ancora_v", 0.5))
	if gomma:
		# striscia di gomma: la PNG (alta circa 9) e' centrata sul percorso; il giro chiuso e' una gomma ad anello
		anc = float(striscia.get("ancora_v", 0.5))
	var m := _normali(pts, chiuso)
	var offs := _scostamenti(m, png_h, anc)
	var n := pts.size()
	var s_len: Array = [0.0]
	for i in range(1, n):
		s_len.append(float(s_len[i - 1]) + (pts[i] as Vector2).distance_to(pts[i - 1]))
	var cols: Array = []
	for i in n:
		cols.append(tint)
	var lun_tratto := maxf(float(striscia.get("lunghezza_tratto_mm", striscia.get("altezza_mm", 100.0))), 1.0)
	_emetti(ci, pts, s_len, offs[0], offs[1], lun_tratto, tex_s, [], cols, chiuso, base)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	return true

## Blocco chiuso (isola / riempimento): la cima e' riempita con la texture "piano" della libreria, i fianchi visibili
## (lati rivolti in basso nello schermo) con il colore del fianco cotto nella striscia.
static func _colore_cima_striscia(tex_s: Texture2D) -> Color:
	if tex_s == null:
		return Color(0.62, 0.62, 0.62)
	var img := tex_s.get_image()
	if img == null or img.is_empty():
		return Color(0.62, 0.62, 0.62)
	var w := img.get_width()
	var h := img.get_height()
	var somma := Color(0, 0, 0, 0)
	var n := 0
	for k in 24:
		var x := clampi(int((float(k) + 0.5) / 24.0 * float(w)), 0, w - 1)
		var c := img.get_pixel(x, clampi(h / 6, 0, h - 1))
		if c.a > 0.1:
			somma += c
			n += 1
	if n == 0:
		return Color(0.62, 0.62, 0.62)
	return Color(somma.r / float(n), somma.g / float(n), somma.b / float(n))

static func _disegna_blocco(ci: CanvasItem, base: Transform2D, v: Dictionary, pts: Array, tint: Color, e_h := 24.0,
		vista := Vector2.ZERO) -> bool:
	var piano: Dictionary = v.get("piano", {}) if v.get("piano") is Dictionary else {}
	var tex_p := texture(str(piano.get("file", ""))) if not piano.is_empty() else null
	var striscia: Dictionary = v.get("striscia", {})
	var tex_s := texture(str(striscia.get("file", "")))
	if tex_p == null and tex_s == null:
		return false
	var h := clampf(float(e_h), 4.0, 60.0)
	var su := vista * h                 # I: la cima sta dove la vede la camera di VUPIICS
	var mn: Vector2 = pts[0]
	var mx: Vector2 = pts[0]
	for q in pts:
		mn = Vector2(minf(mn.x, q.x), minf(mn.y, q.y))
		mx = Vector2(maxf(mx.x, q.x), maxf(mx.y, q.y))
	var siz := Vector2(maxf(mx.x - mn.x, 1.0), maxf(mx.y - mn.y, 1.0))
	var cen := Vector2.ZERO
	for q in pts:
		cen += q
	cen /= float(maxi(1, pts.size()))
	var lato_col := Color(0.62, 0.58, 0.48)
	if tex_s != null:
		var img := tex_s.get_image()
		if img != null and img.get_height() > 0:
			lato_col = img.get_pixel(img.get_width() / 2, mini(img.get_height() - 1, int(img.get_height() * 0.92)))
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var d := b - a
		if d.length() < 0.001:
			continue
		var nn := Vector2(-d.y, d.x)
		var mid := (a + b) * 0.5
		if nn.dot(mid - cen) < 0.0:
			nn = -nn
		if nn.y <= 0.05:
			continue
		ci.draw_colored_polygon(PackedVector2Array([a, b, b + su, a + su]), lato_col.darkened(0.12))
	var pol := PackedVector2Array()
	var uv := PackedVector2Array()
	for q in pts:
		pol.append(q + su)
		uv.append(Vector2((q.x - mn.x) / siz.x, (q.y - mn.y) / siz.y))
	if Geometry2D.triangulate_polygon(pol).size() > 0:
		if tex_p != null:
			ci.draw_colored_polygon(pol, tint, uv, tex_p)
		else:
			# K5 rev2: lo stile del tavolo non ha il «piano» per il blocco chiuso: la cima prende il colore del
			# materiale della sua striscia (metallo/plastica/gomma del tavolo), i fianchi restano quelli cotati
			ci.draw_colored_polygon(pol, _colore_cima_striscia(tex_s))
	ci.draw_polyline(_chiudi(pol), Color(0.05, 0.05, 0.07, 0.55), 1.0, true)
	return true

static func _chiudi(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(pts)
	if out.size() >= 2:
		out.append(out[0])
	return out

## Voce «muri» dello stile del tavolo per un materiale (metallo / gomma / legno); se il materiale non c'è, un altro
## muro dello stile (mai il pastello della libreria base).
static func _muro_del_tavolo(tav: String, materiale: String) -> String:
	_carica_stili()
	var voci = _stili.get(tav, null)
	if not voci is Dictionary:
		return ""
	var muri = (voci as Dictionary).get("muri", null)
	if not muri is Dictionary or (muri as Dictionary).is_empty():
		return ""
	var nome := _scelta_tavolo("muri", muri, {"tipo": materiale})
	if nome == "":
		return ""
	return "%s/%s" % [tav, nome]

# ---- NASTRO / PERCORSO di TPS: pavimento col colore del nastro (texture bianca tinta) + pareti della libreria.
## `centri`, `larg` (larghezza), `alt` (quota) sono le linee espanse di CurveEditor.espandi_nastro.
static func disegna_nastro(ci: CanvasItem, n: Dictionary, desc: Dictionary, base: Transform2D, centri: PackedVector2Array, larg: PackedFloat32Array, alt: PackedFloat32Array) -> bool:
	var st := stile("nastri", n, desc)
	if st == "":
		return false
	var tav := _tavolo_di(st)
	var stile_tavolo := tav != "" and tav != "base"
	var v := _voce("nastro", st)
	var striscia: Dictionary = v.get("striscia", {})
	var tex_f := texture(str(striscia.get("file", "")))
	if tex_f == null:
		return false
	ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := centri.size()
	if m < 2:
		return false
	var piatto := _piatto(n, desc)
	# con lo stile del tavolo il pavimento è il materiale cotto del tavolo (es. gomma nera): nessuna tinta pastello
	var col: Color = n.get("colore", Color(0.1, 0.45, 1.0)) if n.get("colore") is Color else Color(0.1, 0.45, 1.0)
	if stile_tavolo:
		col = Color.WHITE
	var h_par := float(n.get("altezza_pareti", 25.0))
	var lun_tratto := maxf(float(striscia.get("lunghezza_tratto_mm", striscia.get("altezza_mm", 100.0))), 1.0)
	var vista := VistaCamera.vettore(desc)     # I: inclinazione della vista (mm del piano per mm di quota)
	ci.draw_set_transform_matrix(base)
	# punti in mm con la quota (la cima si sposta come la vede la camera di VUPIICS)
	var c: Array = []
	var zs: Array = []
	var hws: Array = []
	for i in m:
		var z := float(alt[i]) if i < alt.size() else 0.0
		var p := Vector2(centri[i].x, centri[i].y)
		if not piatto:
			p += vista * z
		c.append(p)
		zs.append(z)
		hws.append((float(larg[i]) if i < larg.size() else 46.0) * 0.5)
	var mm := _normali(c, false)
	var s_len: Array = [0.0]
	for i in range(1, m):
		s_len.append(float(s_len[i - 1]) + (c[i] as Vector2).distance_to(c[i - 1]))
	# pavimento del nastro (texture bianca * colore del nastro); niente ombra finta sotto (come il riferimento VUPIICS)
	var offs: Array = []
	for i in m:
		offs.append(mm[i][0] * (mm[i][1] * hws[i]))
	var cols: Array = []
	for i in m:
		cols.append(col)
	_emetti(ci, c, s_len, offs, offs, lun_tratto, tex_f, [], cols, false, base)
	# pareti: striscia della libreria lungo il bordo (metallo/legno/gomma/plastica trasparente tinta col colore)
	var mat := str(n.get("materiale", "metallo"))
	var tinta := Color.WHITE
	var vm: Dictionary = {}
	if stile_tavolo:
		# K5 rev2: con lo stile del tavolo anche le pareti (guide sottili) sono del materiale del tavolo
		vm = _voce("muri", _muro_del_tavolo(tav, mat))
	else:
		var stile_muro := "metallo"
		match mat:
			"legno":
				stile_muro = "legno"
			"gomma":
				stile_muro = "gomma_nera"
			_:
				# come il disegno di sempre: pareti di plastica trasparente colorata del colore del nastro
				stile_muro = "plastica_sopra"
				tinta = col
		vm = _voce("muri", stile_muro)
	var sm: Dictionary = vm.get("striscia", {}) if vm is Dictionary else {}
	var tex_m := texture(str(sm.get("file", "")))
	if tex_m != null:
		var png_h := float(sm.get("altezza_mm", 8.0))
		var anc_m := float(sm.get("ancora_v", 0.5))
		var lun_m := maxf(float(sm.get("lunghezza_tratto_mm", 100.0)), 1.0)
		for lato in [1.0, -1.0]:
			if lato > 0.0:
				if not bool(n.get("pareti_sx", true)):
					continue
			elif not bool(n.get("pareti_dx", true)):
				continue
			var bordo: Array = []
			for i in m:
				bordo.append((c[i] as Vector2) + (mm[i][0] as Vector2) * (float(mm[i][1]) * hws[i] * lato))
			var mb := _normali(bordo, false)
			var offb := _scostamenti(mb, png_h, anc_m)
			var sb: Array = [0.0]
			for i in range(1, m):
				sb.append(float(sb[i - 1]) + (bordo[i] as Vector2).distance_to(bordo[i - 1]))
			var colb: Array = []
			for i in m:
				colb.append(tinta)
			_emetti(ci, bordo, sb, offb[0], offb[1], lun_m, tex_m, [], colb, false, base)
	# sostegni (paletti della libreria) dove il nastro e' alto, ogni 70 mm
	var tex_sup := texture("comune/supporto.png")
	if not piatto and tex_sup != null:
		var acc := 45.0
		for i in range(1, m):
			acc += (c[i] as Vector2).distance_to(c[i - 1])
			if acc >= 70.0 and float(zs[i]) > 12.0:
				acc = 0.0
				var dim := Vector2(16.0, 16.0)
				ci.draw_set_transform_matrix(base * Transform2D(0.0, c[i]))
				ci.draw_texture_rect(tex_sup, Rect2(-dim * 0.5, dim), false, Color.WHITE)
				ci.draw_set_transform_matrix(base)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	return true
