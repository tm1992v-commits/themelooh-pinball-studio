# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## AVVISO DI COPYRIGHT (GPL-3.0-or-later). Formato dei campi e regola «valori del pezzo o del materiale fisico» riscritti dal
## codice di Visual Pinball X, Copyright (C) 2000-2026 Visual Pinball development team and contributors, GPL-3.0-or-later
## (https://github.com/vpinball/vpinball, versione 10.9.0):
## src/parts/surface.cpp, rubber.cpp, ramp.cpp, hittarget.cpp (SetupHitObject), src/parts/Material.h,
## docs/VPZ File Format.md. Dettagli: docs/licensing/SOURCE_PROVENANCE.md. Non togliere questo avviso.
## CONVERTITORE VPX → PINBALL EDITOR 2D (26/11/2026).
## Legge un tavolo di Visual Pinball X salvato come «pack» (cartella o file .vpz con manifest.json, table.json e
## parts/*.json) e lo trasforma nei pezzi dell'editor. Il formato del pack e il significato dei campi vengono da Visual
## Pinball X (GPLv3+, https://github.com/vpinball/vpinball: docs/VPZ File Format.md, src/parts/*.cpp,
## src/physics/physconst.h); qui non c'è codice copiato, solo la traduzione dei campi.
## Si convertono SOLO forme e posizioni: muri, gomme, paletti, palette, bumper, buche, bersagli, cancelli, spinner,
## sensori, luci piccole, rampe, lancio. NON si prendono oggetti 3D, immagini, suoni e script del tavolo (hanno i loro
## autori e licenze). Le missioni si rifanno a mattoncini.
class_name ImportaVPX

const MM := 0.53975                       # 1 unità di VPX in mm (physconst.h; pallina di 25 unità di raggio = 27 mm di diametro... come la nostra)

## v0.34: la pallina di VPX è alta 50 unità (diametro): un pezzo che comincia più in alto le passa sopra
const SOPRA_PALLINA := 50.0
## v0.34: in VPX le guide sono linee senza spessore e i tavoli sono disegnati così (corsie larghe appena più della
## pallina). Il nostro motore dà alle guide sottili una lamina di sicurezza di 1,5 mm per lato: nelle orbite strette di
## VPX la pallina si incastrava. Per le guide prese da VPX la lamina è sottile (la pallina ha comunque la collisione
## continua, quindi non le attraversa).
const LAMINA_VPX := 0.3

## T1 (20/12/2026): il lettore legge anche i GRUPPI esportati da VUPIICS («Converti in 2D»):
## - una cartella di gruppo o di cottura con `pacchetto.json` e il pack in `tavolo/` si legge dal suo pack;
##   se `pacchetto.json` ha il campo «gruppo» (Export2DGroups.cpp WritePackageManifest) si riportano nome del gruppo,
##   con_grafica, tavolo d'origine e pezzi;
## - un pack PARZIALE (senza table.json: solo parts/, materials/, images/ — come lo scrive la libreria di pezzi di
##   VUPIICS) è un gruppo di soli pezzi: `parziale` = true, `tavola` = {}.
## Restituisce {"ok", "messaggio", "tavola", "pezzi", "materiali", "pack", "nome"} più:
##   "parziale", "gruppo" {nome, con_grafica, tavolo_origine, pezzi}, "nome_gruppo", "con_grafica",
##   "grafica" (cartella con play2d.json, "" se non c'è), "immagini" (nomi dei file in images/),
##   "testi" (il testo ESATTO di ogni file letto: table.json, manifest.json, pacchetto.json, parts/*.json,
##   materials/*.json — regola 16/12: i dati dei pezzi si confrontano testo per testo, mai riscritti).
static func leggi(percorso: String) -> Dictionary:
	var file := {}                        # nome relativo -> testo
	var immagini: Array = []
	var gruppo := {}
	var grafica := ""
	var pacchetto_testo := ""
	var pack := percorso
	if DirAccess.dir_exists_absolute(percorso):
		var fpac := percorso.path_join("pacchetto.json")
		if FileAccess.file_exists(fpac):
			pacchetto_testo = FileAccess.get_file_as_string(fpac)
			var mpac = JSON.parse_string(pacchetto_testo)
			if mpac is Dictionary:
				if mpac.get("gruppo") is Dictionary:
					gruppo = letto_gruppo(mpac["gruppo"])
				# il pack sta nella sottocartella indicata dal manifesto (di solito «tavolo»)
				var sub := str(mpac.get("tavolo", "tavolo")) if str(mpac.get("tavolo", "")) != "" else "tavolo"
				if DirAccess.dir_exists_absolute(percorso.path_join(sub)):
					pack = percorso.path_join(sub)
				if FileAccess.file_exists(percorso.path_join("play2d.json")):
					grafica = percorso
		if not FileAccess.file_exists(pack.path_join("table.json")) and not DirAccess.dir_exists_absolute(pack.path_join("parts")):
			return {"ok": false, "messaggio": "In questa cartella non c'è un tavolo VPX (manca table.json)"}
		if FileAccess.file_exists(pack.path_join("table.json")):
			file["table.json"] = FileAccess.get_file_as_string(pack.path_join("table.json"))
		if FileAccess.file_exists(pack.path_join("manifest.json")):
			file["manifest.json"] = FileAccess.get_file_as_string(pack.path_join("manifest.json"))
		var dp := pack.path_join("parts")
		if DirAccess.dir_exists_absolute(dp):
			for f in DirAccess.get_files_at(dp):
				if f.get_extension() == "json":
					file["parts/" + f] = FileAccess.get_file_as_string(dp.path_join(f))
		var dm := pack.path_join("materials")         # v0.35: materiali (fisica dei pezzi senza valori propri)
		if DirAccess.dir_exists_absolute(dm):
			for f in DirAccess.get_files_at(dm):
				if f.get_extension() == "json":
					file["materials/" + f] = FileAccess.get_file_as_string(dm.path_join(f))
		var di := pack.path_join("images")
		if DirAccess.dir_exists_absolute(di):
			for f in DirAccess.get_files_at(di):
				immagini.append(f)
			immagini.sort()
	elif percorso.get_extension().to_lower() == "vpz" and FileAccess.file_exists(percorso):
		var z := ZIPReader.new()
		if z.open(percorso) != OK:
			return {"ok": false, "messaggio": "Non riesco ad aprire il file .vpz"}
		for f in z.get_files():
			# nel zip il pack può stare dentro una cartella: si tiene il nome dopo l'ultima «parts/» o il nome del file
			var corto := f
			var i := f.rfind("parts/")
			var im := f.rfind("materials/")
			var ii := f.rfind("images/")
			if i >= 0:
				corto = f.substr(i)
			elif im >= 0:
				corto = f.substr(im)
			elif ii >= 0:
				immagini.append(f.substr(ii + 7))
				continue
			else:
				corto = f.get_file()
			if corto == "pacchetto.json":
				pacchetto_testo = z.read_file(f).get_string_from_utf8()
				var mpac = JSON.parse_string(pacchetto_testo)
				if mpac is Dictionary and mpac.get("gruppo") is Dictionary:
					gruppo = letto_gruppo(mpac["gruppo"])
			elif corto in ["table.json", "manifest.json"] or ((corto.begins_with("parts/") or corto.begins_with("materials/")) and corto.ends_with(".json")):
				file[corto] = z.read_file(f).get_string_from_utf8()
		z.close()
		immagini.sort()
	elif percorso.get_extension().to_lower() == "vpx":
		return {"ok": false, "messaggio": "Il file .vpx è nel formato chiuso di Windows: per ora si legge il formato aperto .vpz (in VPX: File → Salva come .vpz)"}
	else:
		return {"ok": false, "messaggio": "Serve una cartella o un file .vpz di Visual Pinball X"}
	var parziale := not file.has("table.json")
	if parziale and not file.keys().any(func(k): return str(k).begins_with("parts/")):
		return {"ok": false, "messaggio": "Manca table.json: non è un tavolo VPX"}
	var tavola = JSON.parse_string(file["table.json"]) if not parziale else {}
	if not tavola is Dictionary:
		return {"ok": false, "messaggio": "table.json non si legge"}
	if pacchetto_testo != "":
		file["pacchetto.json"] = pacchetto_testo
	var man = JSON.parse_string(file.get("manifest.json", "{}"))
	var pezzi: Array = []
	var nomi := file.keys()
	nomi.sort()
	for k in nomi:
		if not str(k).begins_with("parts/"):
			continue
		var p = JSON.parse_string(file[k])
		if p is Dictionary:
			p["nome"] = str(k).get_file().get_basename()
			pezzi.append(p)
	var materiali := {}
	for k in nomi:
		if str(k).begins_with("materials/"):
			var m = JSON.parse_string(file[k])
			if m is Dictionary:
				materiali[str(k).get_file().get_basename()] = m
	var nome := str(man.get("name", "")) if man is Dictionary else ""
	return {"ok": true, "tavola": tavola, "pezzi": pezzi, "materiali": materiali, "pack": pack,
		"nome": nome if nome != "" else percorso.get_file().get_basename(),
		"parziale": parziale, "gruppo": gruppo, "nome_gruppo": str(gruppo.get("nome", "")),
		"con_grafica": bool(gruppo.get("con_grafica", false)), "grafica": grafica, "immagini": immagini, "testi": file}

## T1: i dati del gruppo scritti da VUPIICS in pacchetto.json (WritePackageManifest): nome, con_grafica, tavolo
## d'origine, pezzi. Campi mancanti = vuoti/falsi: mai inventati.
static func letto_gruppo(g: Dictionary) -> Dictionary:
	var pezzi: Array = []
	if g.get("pezzi") is Array:
		for x in g["pezzi"]:
			pezzi.append(str(x))
	return {"nome": str(g.get("nome", "")), "con_grafica": bool(g.get("con_grafica", false)),
		"tavolo_origine": str(g.get("tavolo_origine", "")), "pezzi": pezzi}

## T2: la tabella dei MATERIALI FISICI del pack (materials/*.json) nella forma di desc["materiali_vpx"]
## (TraduciEditor.materiali_vpx: {nome, elasticity, elasticity_falloff, friction, scatter_angle}). Nomi e unità di
## VUPIICS (src/parts/Material.h); il nome è quello del file. Materiali senza elasticità/attrito = 0 (Material.h).
static func materiali_vpx(materiali: Dictionary) -> Array:
	var out: Array = []
	var chiavi := materiali.keys()
	chiavi.sort()
	for k in chiavi:
		var m = materiali[k]
		if not m is Dictionary:
			continue
		out.append({"nome": str(k), "elasticity": float(m.get("elasticity", 0.0)),
			"elasticity_falloff": float(m.get("elasticity_falloff", 0.0)),
			"friction": float(m.get("friction", 0.0)), "scatter_angle": float(m.get("scatter_angle", 0.0))})
	return out

## T2: i campi fisici del TAVOLO del pack (table.json) con i nomi e le unità di VUPIICS, per desc["tavola_fisica_vpx"]
## (TraduciEditor.tavola_fisica_vpx). Solo i campi presenti nel table.json: gli altri restano i predefiniti di VUPIICS.
const CAMPI_FISICA_TAVOLO := ["override_physics", "physic_profile", "override_physics_flipper", "gravity", "friction",
	"elasticity", "elasticity_falloff", "scatter", "default_scatter", "nudge_time", "physics_max_loops",
	"angle_tilt_min", "angle_tilt_max", "difficulty", "glass_top_height", "glass_bottom_height"]
static func tavola_fisica_vpx(letto: Dictionary) -> Dictionary:
	var t = letto.get("tavola", {})
	var out := {}
	if not t is Dictionary:
		return out
	for k in CAMPI_FISICA_TAVOLO:
		if (t as Dictionary).has(k):
			out[k] = t[k]
	return out

# ================================================================ T2 (20/12/2026): CAMPI NATIVI DEL PEZZO
## I campi del pezzo JSON di VUPIICS che l'editor NON copia nel pezzo: tipo, nome del file, forma (i punti li tiene
## l'editor nei suoi campi: controllo/punti) e posizione/misura (stessa ragione: si muovono con i comandi dell'editor).
const NATIVI_ESCLUSI := ["$type", "name", "nome", "dragpoints", "center", "position", "size"]
## Copia nel pezzo dell'editor i campi nativi del suo pezzo JSON (nomi e unità di VUPIICS) che l'editor non ha già:
## è così che la fisica del pezzo importato è quella del suo JSON (TraduciEditor legge elasticity, friction, scatter,
## threshold, physics_material, overwrite_physics, hitEvent, angle_min/max, mass, strength… dal dizionario stesso,
## come per i pezzi disegnati: E12). Regola generale per ogni pack, nessun caso per tavolo.
static func campi_nativi(dati: Dictionary, e: Dictionary) -> void:
	for k in dati:
		var nome := str(k)
		if nome in NATIVI_ESCLUSI or e.has(nome):
			continue
		e[nome] = dati[k]
	# Campi che TraduciEditor chiama con un altro nome (E12):
	# - bersaglio: ScaleY/ScaleZ e Position_Z del JSON (size.y/z, position.z) → size_y/size_z/position_z
	var tipo := str(dati.get("$type", ""))
	if tipo == "hittarget":
		var sz = dati.get("size", {})
		if sz is Dictionary:
			if not e.has("size_y") and (sz as Dictionary).has("y"):
				e["size_y"] = float(sz["y"])
			if not e.has("size_z") and (sz as Dictionary).has("z"):
				e["size_z"] = float(sz["z"])
		var ps = dati.get("position", {})
		if ps is Dictionary and not e.has("position_z") and (ps as Dictionary).has("z"):
			e["position_z"] = float(ps["z"])
	# - buca/kickback: LegacyMode → `legacy`, KickerType (`type`) → `kicker_type`
	elif tipo == "kicker":
		if not e.has("legacy") and dati.has("legacy_mode"):
			e["legacy"] = bool(dati["legacy_mode"])
		if not e.has("kicker_type") and dati.has("type"):
			e["kicker_type"] = int(dati["type"])
	# - bumper: Force di VPX (VPU/VPT) → `forza` in mm/s del pezzo dell'editor (inverso esatto di TraduciEditor
	#   `_forza_bumper`: mm/s × VPT / MM = VPU/VPT; 1 VPU/VPT = MM/VPT mm/s = 53,975 mm/s)
	elif tipo == "bumper":
		if not e.has("forza") and dati.has("force"):
			e["forza"] = float(dati["force"]) * MM / 0.01
	# - gomma: il JSON di VUPIICS scrive height_top; l'editor la chiama `altezza` in mm e `_pezzo` la legge per
	#   l'altezza di disegno della gomma
	if tipo == "rubber" and not e.has("altezza") and dati.has("height_top"):
		e["altezza"] = float(dati["height_top"]) * MM

# ================================================================ R8A (03/12/2026): DATI D'AUTORE E SFONDO DEL TABELLONE
## Le immagini di un pack di VPX stanno in `<pack>/images/`: ogni immagine è un file (`<nome>.<est>`) con accanto un
## `<nome>.json` che ne descrive il contenuto. Il tavolo (`table.json`) le nomina SENZA estensione e senza badare alle
## maiuscole (misurato sui pack veri: `backdrop_image_0 = "backdrop"` col file `Backdrop.png` o `backdrop.webp`;
## `"_earthshaker"` col file `_EarthShaker.png`). Per questo si confronta il nome del file senza estensione, in minuscolo.
const EST_IMMAGINE := ["png", "webp", "jpg", "jpeg", "bmp"]
## Campi di table.json con l'immagine di sfondo del tavolo (VPX: le prime due schermate del backglass + quella «night»)
const CAMPI_SFONDO := ["backdrop_image_0", "backdrop_image_1", "backdrop_image_2"]

## Un valore di VPX scritto come stringa: vuoto, «<None>» (così VPX scrive un campo che non punta a niente) e simili
## valgono «non c'è». Mai inventare un testo al posto di un campo vuoto.
static func _pieno(v) -> String:
	var s := str(v).strip_edges()
	if s.to_lower() in ["", "none", "<none>", "null"]:
		return ""
	return s

## R8G (06/12/2026): TESTO LIBERO SCRITTO DALL'AUTORE (table.json: description, rules, blurb, notes_text). Arriva come
## testo qualunque, ma gli autori ci incollano di tutto: righe di Windows (\r\n), testo RTF preso da un elaboratore di testi
## («{\rtf1\ansi … \par …}»), pezzi di HTML («<b>…</b><br>»). Qui si tiene il TESTO e si buttano i comandi: dentro il
## tavolo non entra mai un comando grezzo. Righe vuote in più si riducono a una sola e gli spazi in fondo riga si tolgono
## (le rientranze in testa restano). Vale per tutti i tavoli: qui non c'è nessun testo scritto a mano.
static func testo_pulito(v) -> String:
	var s := str(v).replace("\r\n", "\n").replace("\r", "\n")      # righe di Windows e dei Mac vecchi → righe di oggi
	if s.strip_edges() == "":
		return ""
	if s.contains("\\rtf"):
		s = _rtf_a_testo(s)
	if _ha_tag_html(s):
		s = _html_a_testo(s)
	var righe := PackedStringArray()
	for r in s.replace("\t", " ").split("\n"):
		righe.append(str(r).strip_edges(false, true))
	s = "\n".join(righe)
	while s.contains("\n\n\n"):
		s = s.replace("\n\n\n", "\n\n")
	return s.strip_edges()

## R8G: righe di un testo in RTF → testo semplice. Si buttano i gruppi che non sono testo ( Fonttbl, colortbl, stylesheet,
## info, pict, gruppi «\*…» ignorabili), i comandi di formattazione, e si tengono le parole: \par e \line diventano righe
## nuove, \tab uno spazio, \{ \} \\ i caratteri veri, \'hh un carattere della tabella ANSI, \uNNNN un carattere Unicode.
static func _rtf_a_testo(s: String) -> String:
	var t := s
	for gruppo in ["fonttbl", "colortbl", "stylesheet", "info", "pict", "header", "footer", "footnote", "fldinst",
			"themedata", "colorschememapping", "datastore", "latentstyles", "listtable", "listoverridetable"]:
		t = _togli_gruppo(t, "\\" + gruppo)
	t = _togli_gruppo(t, "\\*")
	t = t.replace("\\\\", "\u0001").replace("\\{", "\u0002").replace("\\}", "\u0003")
	t = t.replace("\\par", "\n").replace("\\line", "\n").replace("\\row", "\n").replace("\\tab", " ")
	for coppia in [["\\emdash", "—"], ["\\endash", "–"], ["\\lquote", "'"], ["\\rquote", "'"], ["\\ldblquote", "\""],
			["\\rdblquote", "\""], ["\\bullet", "·"], ["\\~", " "], ["\\_", "-"]]:
		t = t.replace(coppia[0], coppia[1])
	var re_ansi := RegEx.create_from_string("\\\\'([0-9a-fA-F]{2})")
	while true:
		var m := re_ansi.search(t)
		if m == null:
			break
		t = t.substr(0, m.get_start()) + String.chr(m.get_string(1).hex_to_int()) + t.substr(m.get_end())
	var re_uni := RegEx.create_from_string("\\\\u(-?[0-9]+)\\s?\\??")
	while true:
		var m2 := re_uni.search(t)
		if m2 == null:
			break
		var cod := int(m2.get_string(1))
		if cod < 0:
			cod += 65536
		t = t.substr(0, m2.get_start()) + String.chr(cod) + t.substr(m2.get_end())
	t = RegEx.create_from_string("\\\\[a-zA-Z]+-?[0-9]*\\s?").sub(t, "", true)      # comandi rimasti (grassetto, corpo, …)
	t = t.replace("{", "").replace("}", "")
	return t.replace("\u0001", "\\").replace("\u0002", "{").replace("\u0003", "}")

## R8G: toglie da un testo RTF il gruppo che comincia con la parola di controllo `parola` (parentesi comprese, anche se
## dentro ci sono altri gruppi). Se la parola non c'è il testo resta com'è.
static func _togli_gruppo(t: String, parola: String) -> String:
	var da := 0
	while true:
		var i := t.find("{" + parola, da)
		if i < 0:
			return t
		var liv := 0
		var fine := -1
		for k in range(i, t.length()):
			if t[k] == "{":
				liv += 1
			elif t[k] == "}":
				liv -= 1
				if liv == 0:
					fine = k
					break
		if fine < 0:
			return t                          # gruppo senza chiusura: non si tocca (testo rovinato: meglio tardi che perdere)
		t = t.substr(0, i) + t.substr(fine + 1)
		da = i
	return t

## R8G: il testo ha dei veri tag HTML? (un «<» da solo, come in «meno di 100 < 200», non è un tag e non si tocca)
static func _ha_tag_html(s: String) -> bool:
	return RegEx.create_from_string("(?i)</?(?:b|i|u|s|p|br|div|span|font|h[1-6]|ul|ol|li|table|tr|td|th|center|strong|em|small|big|sub|sup|body|html|a)\\b[^>]*>").search(s) != null

## R8G: testo con tag HTML → testo semplice: <br> e fine paragrafo diventano righe nuove, i tag si tolgono, le entità
## scritte (&amp; &lt; &gt; &nbsp; …) tornano caratteri normali.
static func _html_a_testo(s: String) -> String:
	var t := RegEx.create_from_string("(?i)<\\s*(?:br|/p|/div|/tr|/li|/h[1-6])\\s*/?>").sub(s, "\n", true)
	t = RegEx.create_from_string("<[^>]*>").sub(t, "", true)
	for coppia in [["&nbsp;", " "], ["&amp;", "&"], ["&lt;", "<"], ["&gt;", ">"], ["&quot;", "\""], ["&apos;", "'"],
			["&#39;", "'"], ["&hellip;", "…"], ["&ndash;", "–"], ["&mdash;", "—"]]:
		t = t.replace(coppia[0], coppia[1])
	return t

## R8G: i nomi dei testi dell'autore che sono stati RIPULITI (RTF o tag HTML) importandoli: servono al diario
## dell'importazione per dirlo («testo ripulito da comandi RTF/HTML: regole»), mai in silenzio.
static func testi_ripuliti(t: Dictionary, a: Dictionary) -> Array:
	var out: Array = []
	for c in [["descrizione", "description"], ["regole", "rules"], ["blurb", "blurb"], ["note", "notes_text"]]:
		var grezzo := str(t.get(c[1], ""))
		if str(a.get(c[0], "")) == "":
			continue
		if grezzo.contains("\\rtf") or _ha_tag_html(grezzo):
			out.append(str(c[0]))
	return out

## R8G: RIQUADRI DI TESTO di VPX (tipo «textbox»): non si convertono (il nostro tabellone scrive da sé). Quel che conta è
## se il riquadro ha un testo suo o se lo riempie lo script del tavolo durante la partita (text vuoto): nel diario
## dell'importazione i due casi si contano a parte. (Il campo «text» non è in CoperturaVPX.USATI: il pezzo è saltato, e il
## rapporto di copertura i valori dei pezzi saltati li elenca già in «campi_saltati».)
static func _testo_riquadro(pezzo: Dictionary) -> String:
	return _pieno(pezzo.get("text", ""))

## R8A: SEZIONE DI ATTRIBUZIONE di un tavolo VPX (dati d'autore del tavolo). Regola del proprietario (R3): l'importazione
## deve portare tutto il tavolo, e i dati d'autore non si perdono. Restituisce {} se il tavolo non ha nessun dato d'autore
## (un elenco di soli campo vuoti non è una sezione): niente testo inventato, i campi vuoti non entrano.
## `riga` = la frase pronta per i crediti e il diario (vedi riga_attribuzione).
static func attribuzione(t: Dictionary, origine: String) -> Dictionary:
	var a := {}
	# letture letterali dei campi di table.json (la prova di copertura confronta questi campi con CoperturaVPX.USATI)
	var campi := [["nome", t.get("table_name", "")], ["autori", t.get("author", "")],
		["versione", t.get("table_version", "")], ["data", t.get("release_date", "")],
		["email", t.get("author_email", "")], ["sito", t.get("web_site", "")],
		["blurb", t.get("blurb", "")], ["descrizione", t.get("description", "")],
		["regole", t.get("rules", "")], ["note", t.get("notes_text", "")], ["salvato", t.get("date_saved", "")]]
	# R8G: i TESTI LUNGHI dell'autore (descrizione, regole, blurb, note) si salvano PULITI (testo_pulito: righe di Windows,
	# comandi RTF, tag HTML); i campi da una riga sola (nome, autori, versione, data, e-mail, sito) restano come sono.
	var lunghi := ["blurb", "descrizione", "regole", "note"]
	for c in campi:
		var s := testo_pulito(c[1]) if str(c[0]) in lunghi else _pieno(c[1])
		if s != "":
			a[str(c[0])] = s
	var file := str(origine).strip_edges().trim_suffix("/").trim_suffix("\\").get_file()
	if file != "":
		a["file"] = file
	# la sezione esiste solo se il tavolo dice qualcosa di sé (il solo «date_saved», che VPX scrive sempre, non basta)
	var essentiali := ["nome", "autori", "versione", "data", "email", "sito", "blurb", "descrizione", "regole", "note"]
	var ha := false
	for k in essentiali:
		if a.has(k):
			ha = true
			break
	if not ha:
		return {}
	a["riga"] = riga_attribuzione(a)
	return a

## R8A: la frase di attribuzione, uguale dappertutto (diario dell'importazione, proprietà del tavolo nell'editor, crediti
## del gioco): «Tavolo originale: <nome> di <autori> (v<versione>)». I pezzi che mancano si saltano (mai un testo vuoto o
## inventato); se non resta né nome né autore la frase è vuota.
static func riga_attribuzione(a: Dictionary) -> String:
	if not a is Dictionary:
		return ""
	var nome := str(a.get("nome", "")).strip_edges()
	if nome == "":
		nome = str(a.get("file", "")).strip_edges()          # senza nome del tavolo si usa il nome del file d'origine
	var autori := str(a.get("autori", "")).strip_edges()
	var ver := str(a.get("versione", "")).strip_edges()
	if nome == "" and autori == "":
		return ""
	var s := "Tavolo originale"
	if nome != "":
		s += ": " + nome
	if autori != "":
		s += " di " + autori
	if ver != "":
		s += " (v" + ver + ")"
	return s

## R8A: riga per il diario dell'importazione: la frase di attribuzione più i dati che non ci stanno dentro
## («e-mail», «sito», file d'origine). "" se il tavolo non ha dati d'autore.
static func riga_diario(a: Dictionary) -> String:
	var s := riga_attribuzione(a)
	if s == "":
		return ""
	var parti: Array = [s]
	var data := str(a.get("data", "")).strip_edges()
	if data != "":
		parti.append("uscito il " + data)
	if str(a.get("email", "")).strip_edges() != "":
		parti.append("e-mail " + str(a["email"]).strip_edges())
	if str(a.get("sito", "")).strip_edges() != "":
		parti.append("sito " + str(a["sito"]).strip_edges())
	if str(a.get("file", "")).strip_edges() != "":
		parti.append("file " + str(a["file"]).strip_edges())
	return " · ".join(parti)

## R8A: immagine di sfondo del tabellone del tavolo VPX: `backdrop_image_0`, poi `_1` e `_2` come riserva (in quest'ordine).
## Cerca il file in `<pack>/images/` (cartella del pack) oppure dentro il .vpz, senza badare alle maiuscole.
## Restituisce {"ok", "campo", "nome", "file", "img": Image (null se non c'è), "cercati": [nomi], "messaggio"}.
## Funziona uguale per ogni tavolo: nessun nome di file scritto qui dentro.
static func sfondo(pack: String, t: Dictionary) -> Dictionary:
	var r := {"ok": false, "campo": "", "nome": "", "file": "", "img": null, "cercati": [], "messaggio": ""}
	# letture letterali: i campi del backglass in table.json (la prova di copertura li confronta con CoperturaVPX.USATI)
	var valori := [t.get("backdrop_image_0", ""), t.get("backdrop_image_1", ""), t.get("backdrop_image_2", "")]
	var voluti := {}
	for i in CAMPI_SFONDO.size():
		var n := _pieno(valori[i])
		if n == "":
			continue
		if not r["cercati"].has(n):
			r["cercati"].append(n)
		if not voluti.has(n.to_lower()):
			voluti[n.to_lower()] = CAMPI_SFONDO[i]
	if voluti.is_empty():
		r["messaggio"] = "il tavolo non ha un'immagine di sfondo (backdrop_image_0/1/2 vuoti)"
		return r
	if DirAccess.dir_exists_absolute(pack):
		var dir := pack.path_join("images")
		if not DirAccess.dir_exists_absolute(dir):
			r["messaggio"] = "il pack non ha la cartella images/: sfondo non importato"
			return r
		var files := DirAccess.get_files_at(dir)
		for campo in CAMPI_SFONDO:
			var n := _pieno(valori[CAMPI_SFONDO.find(campo)])
			if n == "":
				continue
			for f in files:
				if f.get_basename().to_lower() != n.to_lower() or not (f.get_extension().to_lower() in EST_IMMAGINE):
					continue
				var img := Image.load_from_file(dir.path_join(f))
				if img == null or img.is_empty():
					continue
				r["ok"] = true
				r["campo"] = campo
				r["nome"] = n
				r["file"] = f
				r["img"] = img
				r["messaggio"] = "sfondo del tabellone: «%s» (%d×%d px, campo %s)" % [f, img.get_width(), img.get_height(), campo]
				return r
		r["messaggio"] = "backdrop_image_0/1/2 nominano %s ma in images/ non c'è nessun file con quel nome" % str(r["cercati"])
		return r
	if pack.get_extension().to_lower() == "vpz" and FileAccess.file_exists(pack):
		var z := ZIPReader.new()
		if z.open(pack) != OK:
			r["messaggio"] = "non riesco ad aprire il file .vpz per prendere lo sfondo"
			return r
		for f in z.get_files():
			var base := f.get_file().get_basename().to_lower()
			if not voluti.has(base):
				continue
			var img := image_from_bytes(z.read_file(f))
			if img == null:
				continue
			r["ok"] = true
			r["campo"] = str(voluti[base])
			r["nome"] = f.get_file().get_basename()
			r["file"] = f.get_file()
			r["img"] = img
			r["messaggio"] = "sfondo del tabellone: «%s» (%d×%d px) da dentro il .vpz" % [f.get_file(), img.get_width(), img.get_height()]
			z.close()
			return r
		z.close()
		r["messaggio"] = "backdrop_image_0/1/2 nominano %s ma nel .vpz non c'è nessuna immagine con quel nome" % str(r["cercati"])
	return r

## R8A: immagine da byte di file (PNG, WEBP, JPG, BMP: i formati con cui VPX salva le immagini del pack). null = illeggibile.
static func image_from_bytes(dati: PackedByteArray) -> Image:
	if dati.is_empty():
		return null
	var img := Image.new()
	for carica in [img.load_png_from_buffer, img.load_webp_from_buffer, img.load_jpg_from_buffer, img.load_bmp_from_buffer]:
		if carica.call(dati) == OK and not img.is_empty():
			return img
	return null

## R8A: colore di sfondo del tavolo di VPX (`color_backdrop`, COLORREF) quando non c'è un'immagine di backdrop.
## Nero (0) = nessun colore: il tabellone resta quello di sempre (è il caso del tavolo pilota). null se non c'è.
static func colore_sfondo(t: Dictionary):
	var n := int(t.get("color_backdrop", 0))
	if n == 0:
		return null
	return _colore(n)

## v0.35 (28/11): FISICA PROPRIA DI UN PEZZO (muro, gomma, rampa, bersaglio), uguale per tutti i tavoli. Regola di VPX
## (GPLv3+, src/parts/surface.cpp, rubber.cpp, ramp.cpp, hittarget.cpp: SetupHitObject; riscritta qui): con
## «overwrite_physics» vero valgono i valori del pezzo, altrimenti quelli del suo materiale fisico; un materiale senza
## nome o mancante vale 0 per tutto (materiale vuoto di VPX, parts/Material.h). Valori di VPX, senza conversioni:
## elasticità e calo (numeri puri), attrito (numero puro), dispersione in gradi, soglia dell'evento di colpo.
static func fisica_pezzo(p: Dictionary, materiali: Dictionary) -> Dictionary:
	var proprio := bool(p.get("overwrite_physics", true))
	var mat: Dictionary = _materiale(materiali, str(p.get("physics_material", "")))
	var f := {"da": "pezzo" if proprio else ("materiale " + str(p.get("physics_material", ""))).strip_edges(),
		"soglia": float(p.get("threshold", 2.0))}
	if proprio:
		f["elasticita"] = float(p.get("elasticity", 0.3))
		f["calo"] = float(p.get("elasticity_falloff", 0.0))
		f["attrito"] = float(p.get("friction", 0.3))
		f["dispersione_gradi"] = float(p.get("scatter", 0.0))
	else:
		f["elasticita"] = float(mat.get("elasticity", 0.0))
		f["calo"] = float(mat.get("elasticity_falloff", 0.0))
		f["attrito"] = maxf(float(mat.get("friction", 0.0)), 0.0)   # VPX: l'attrito non può essere negativo
		f["dispersione_gradi"] = float(mat.get("scatter_angle", 0.0))
	return f

## T2: materiale del pack per nome come PinTable::GetMaterial di VUPIICS: senza badare alle maiuscole (i nomi dei
## file materials/ e il campo physics_material dei pezzi possono differire per maiuscole). Vuoto/mancante = {} (dummy).
static func _materiale(materiali: Dictionary, nome: String) -> Dictionary:
	if nome == "":
		return {}
	if materiali.has(nome):
		return materiali[nome]
	var n := nome.to_lower()
	for k in materiali:
		if str(k).to_lower() == n:
			return materiali[k]
	return {}

static func _v(c) -> Vector2:
	return Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0))) * MM if c is Dictionary else Vector2.ZERO

static func _punti(p: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for d in p.get("dragpoints", []):
		out.append(_v(d.get("center")))
	return out

static func _box(pv: PackedVector2Array) -> Rect2:
	if pv.is_empty():
		return Rect2()
	var r := Rect2(pv[0], Vector2.ZERO)
	for q in pv:
		r = r.expand(q)
	return r

static func _colore(c) -> Color:
	var n := int(c)                       # COLORREF di Windows: 0x00BBGGRR
	return Color8(n & 255, (n >> 8) & 255, (n >> 16) & 255)

## R10C (07/12/2026): QUOTA (mm) della superficie che un pezzo ha sotto, e se quella superficie è una rampa.
## Regola di VPX, riscritta qui (GPLv3+, src/parts/trigger.cpp `Trigger::PhysicSetup`: `m_ptable->GetSurfaceHeight(
## m_d.m_szSurface, x, y)`; `src/parts/ramp.cpp`: la rampa va da height_bottom a height_top lungo il suo percorso):
## - superficie = rampa → quota interpolata lungo la rampa nel punto del pezzo (frazione di lunghezza, la stessa usata
##   per costruire i punti della rampa qui sopra);
## - superficie = muro/piano → quota = height_top del muro (il pezzo appoggia in cima al muro, come in VPX);
## - pezzo non trovato → «trovata» falso, quota 0 (piano).
## Nessun nome di pezzo: vale per tutti i tavoli.
static func quota_superficie(superfici: Dictionary, nome: String, punto: Vector2) -> Dictionary:
	var p = superfici.get(nome)
	if not p is Dictionary:
		return {"trovata": false, "quota": 0.0, "rampa": ""}
	var tipo := str(p.get("$type", ""))
	if tipo == "ramp":
		var punti := _punti(p)
		var f := _frazione_lungo(punti, punto)
		return {"trovata": true, "rampa": nome,
			"quota": lerpf(float(p.get("height_bottom", 0.0)), float(p.get("height_top", 50.0)), f) * MM,
			"cima": float(p.get("height_top", 50.0)) * MM}
	return {"trovata": true, "rampa": "", "quota": float(p.get("height_top", p.get("height_bottom", 0.0))) * MM,
		"cima": float(p.get("height_top", 0.0)) * MM}

## Frazione (0 = primo punto, 1 = ultimo) del punto della polilinea `punti` più vicino a `p`.
static func _frazione_lungo(punti: PackedVector2Array, p: Vector2) -> float:
	if punti.size() < 2:
		return 0.0
	var acc := 0.0
	var meglio := 0.0
	var migliore := INF
	for i in range(1, punti.size()):
		var a := punti[i - 1]
		var b := punti[i]
		var seg := a.distance_to(b)
		var t := 0.0 if seg <= 0.001 else clampf((p - a).dot(b - a) / (seg * seg), 0.0, 1.0)
		var dd := a.lerp(b, t).distance_to(p)
		if dd < migliore:
			migliore = dd
			meglio = acc + t * seg
		acc += seg
	return 0.0 if acc <= 0.001 else meglio / acc

## v0.34 (28/11): mezza larghezza della rampa come in VPX, dall'imbocco (width_bottom) alla fine (width_top): prima era
## fissa (quella dell'imbocco) e dove la rampa vera si stringe le pareti finte creavano tasche dove la pallina si fermava.
static func mezze_rampa(p: Dictionary) -> Array:
	var a := clampf(float(p.get("width_bottom", 75.0)) * MM * 0.5, 15.0, 80.0)
	var b := clampf(float(p.get("width_top", p.get("width_bottom", 60.0))) * MM * 0.5, 15.0, 80.0)
	return [[0.0, a], [1.0, b]]

## Per i tavoli già importati: rilegge dal tavolo VPX (cartella pack) la larghezza vera di ogni rampa.
static func aggiorna_mezze(desc: Dictionary) -> int:
	var dp := PercorsiVPX.percorso_vpx(desc, "vpx_pack").path_join("parts")
	if not DirAccess.dir_exists_absolute(dp):
		return 0
	var n := 0
	for r in desc.get("rampe", []):
		var nome := str(r.get("vpx", ""))
		var f := dp.path_join(nome + ".json")
		if nome == "" or not FileAccess.file_exists(f):
			continue
		var p = JSON.parse_string(FileAccess.get_file_as_string(f))
		if p is Dictionary:
			r["mezze"] = mezze_rampa(p)
			n += 1
	return n

static func _id(nome: String, usati: Dictionary) -> String:
	var base := nome.to_lower().validate_filename().replace(" ", "_").replace("-", "_")
	if base == "":
		base = "pezzo"
	var id := base
	var k := 2
	while usati.has(id):
		id = "%s_%d" % [base, k]
		k += 1
	usati[id] = true
	return id

## Trasforma il pack letto in un tavolo dell'editor partendo da `d` (un tavolo «base» nuovo).
## Restituisce il rapporto {"presi": {tipo: n}, "saltati": {motivo: n}, "riquadri_script": n, "riquadri_scritti": n}.
## R8G: «riquadri_script» = riquadri di testo che riempie lo script del tavolo (non si importano, si contano nel diario).
static func converti(letto: Dictionary, d: Dictionary, sponda := true, cancello_lancio := true) -> Dictionary:
	var t: Dictionary = letto["tavola"]
	var w := (float(t.get("right", 952.0)) - float(t.get("left", 0.0))) * MM
	var h := (float(t.get("bottom", 2162.0)) - float(t.get("top", 0.0))) * MM
	var presi := {}
	var saltati := {}
	var riquadri_script := 0               # R8G: riquadri di testo che riempie lo script del tavolo (text vuoto)
	var riquadri_scritti := 0              # R8G: riquadri di testo con un testo fisso loro
	var usati := {}
	var nomi := {}                         # v0.35: pezzi VPX diventati pezzi dell'editor (rapporto di copertura)
	var corrente := {"nome": "", "dati": {}}   # v0.34: nome del pezzo in VPX (per la grafica cotta); T2: il suo JSON
	var saltati_pezzi := {}                # R10C: nome VPX -> motivo (per la dichiarazione «IMPORT_VPX non importato pezzo=…»)
	var note: Array = []                   # R10C: dichiarazioni che non sono «non importato» (pezzo preso ma con un limite)
	var salta := func(motivo: String) -> void:
		saltati[motivo] = int(saltati.get(motivo, 0)) + 1
		if str(corrente["nome"]) != "":
			saltati_pezzi[str(corrente["nome"])] = motivo
	var prendi := func(tipo: String, e: Dictionary) -> void:
		if str(corrente["nome"]) != "":
			e["vpx"] = corrente["nome"]
			nomi[str(corrente["nome"])] = true
			campi_nativi(corrente["dati"], e)       # T2: i campi nativi del pezzo JSON (fisica di VUPIICS)
		if not d.get(tipo) is Array:
			d[tipo] = []
		d[tipo].append(e)
		presi[tipo] = int(presi.get(tipo, 0)) + 1
	for k in ["muri", "fionde", "palette", "porte", "bumper", "bersagli", "buche", "passaggi", "rampe", "deviatori",
			"spinner", "captive", "elastici", "kickback", "campi", "inserti", "cancelli", "sensori", "nastri", "piani",
			"lame", "decorazioni"]:
		d[k] = []
	d.erase("forma")                      # la forma non è più quella generata: si tiene quella del tavolo VPX
	d["dimensioni"] = Vector2(roundf(w), roundf(h))
	d["vpx_tavolo"] = Vector2(w, h) / MM     # v0.34: misura esatta in unità VPX (allinea la grafica cotta)
	# v0.34: in VPX le rampe non hanno spessore: la pallina (50 unità = 27 mm) passa sotto dove la rampa è più alta di lei
	d["libero_sotto_rampa"] = 28.0
	# la sponda: in VPX i bordi del tavolo fermano la pallina; qui resta aperto solo il fondo (scarico). T2: quando si
	# convertono i pezzi di un GRUPPO da inserire in un altro tavolo (sponda = false) la sponda non è un pezzo del gruppo.
	if sponda:
		d["muri"].append({"id": "sponda", "tipo": "legno", "altezza": 55.0, "chiuso": false, "senso_unico": false,
			"forza_fionda": 680.0, "controllo": PackedVector2Array([Vector2(0, h + 60), Vector2(0, 0), Vector2(w, 0), Vector2(w, h + 60)]),
			"curvi": [false, false, false, false], "fionda": [false, false, false, false]})
		usati["sponda"] = true
	corrente["nome"] = ""
	var plunger := {}
	var mat_t: Dictionary = letto.get("materiali", {})
	var sospese: Array = []                # v0.34: [nome, rampa] tutte sopra la pallina, da collegare o saltare
	var gate_lancio := {}
	# G6 (a-5, 03/12): i pezzi che all'avvio sono SPENTI o INVISIBILI ma che lo script accende (collisione) vanno
	# importati lo stesso: senza pezzo non c'è niente da accendere in partita. `solido_iniziale` = stato di VPX all'avvio,
	# così all'avvio non collida niente di nuovo. I nomi toccati vengono dallo stesso riconoscitore dell'importazione.
	var toccati := {}
	var ritorno_nomi := {}
	var ritorno_vpx_nomi := {}
	if str(letto.get("pack", "")) != "":
		var analisi := ScriptVPX.analizza(str(letto["pack"]))
		ritorno_nomi = analisi.get("ritorni", {})
		# R8B: di un ritorno servono TUTTE E DUE le buche: quella che distrugge (chiave) e quella che crea (destinazione)
		for chi in ritorno_nomi:
			ritorno_vpx_nomi[str(chi).to_lower()] = true
			ritorno_vpx_nomi[str((ritorno_nomi[chi] as Dictionary).get("a", "")).to_lower()] = true
		for e in analisi.get("stati_pezzi", []):
			if str(e.get("cosa", "")) in ["solido", "abbassato"]:
				toccati[str(e.get("vpx_id", ""))] = true
	var acceso_da_script := func(n: String) -> bool: return toccati.has(n.to_lower())
	var ritorno_vpx := func(n: String) -> bool: return ritorno_vpx_nomi.has(n.to_lower())
	# R10C (07/12/2026): la QUOTA della superficie di un pezzo (campo «surface» del pack, cioè la rampa o il muro che ha
	# sotto). Regola di VPX (GPLv3+, src/parts/trigger.cpp: Trigger::PhysicSetup, «GetSurfaceHeight»): un trigger sta sulla
	# superficie indicata e il suo volume va da quella quota a quota + hit_height. Si calcola la stessa quota qui, così i
	# sensori che stanno su una rampa arrivano nel tavolo con la loro altezza (e contano la pallina IN QUOTA, non quella
	# che passa sotto sul piano). Vale per tutti i tavoli: niente nomi di pezzi scritti qui dentro.
	var superfici := {}
	for p in letto["pezzi"]:
		superfici[str(p.get("nome", ""))] = p
	for p in letto["pezzi"]:
		var tipo := str(p.get("$type", ""))
		var nome := str(p.get("nome", tipo))
		corrente["nome"] = nome
		corrente["dati"] = p
		var sopra := str(p.get("surface", ""))
		# R10C: i «trigger» sono l'unico tipo che SA stare su una superficie diversa dal piano (i sensori): gli altri
		# (buche, luci) sul piano rialzato di un'altra forma non si sanno ancora mettere, e restano dichiarati qui sotto.
		if sopra != "" and tipo != "plunger" and tipo != "trigger" and not ritorno_vpx.call(nome):
			salta.call("sopra un altro muro (piano rialzato: da rifare a mano)")
			continue
		match tipo:
			"surface":
				if not bool(p.get("collidable", true)) and not acceso_da_script.call(nome):
					salta.call("muri decorativi senza urti")
					continue
				if float(p.get("height_bottom", 0.0)) >= SOPRA_PALLINA:
					# v0.34: muro sospeso (es. grembiule, coperture): in VPX la pallina sul piano ci passa sotto
					salta.call("muri sospesi sopra la pallina")
					continue
				var pv := _punti(p)
				if pv.size() < 3:
					salta.call("forme con meno di 3 punti")
					continue
				var dp: Array = p["dragpoints"]
				# «pieno»: in VPX un muro è un blocco con la forma esatta; con le lamine da 1,5 mm del nostro motore le corsie
				# strette di VPX (29 mm per una pallina da 27) diventavano troppo strette e la pallina si incastrava
				prendi.call("muri", {"id": _id(nome, usati), "tipo": "metallo", "chiuso": true, "pieno": true, "senso_unico": false,
					"altezza": clampf(float(p.get("height_top", 50.0)) * MM, 5.0, 60.0), "controllo": pv,
					"solido_iniziale": bool(p.get("collidable", true)),
					"curvi": dp.map(func(x): return bool(x.get("smooth", false))),
					"fionda": dp.map(func(x): return bool(x.get("slingshot", false))),
					"forza_fionda": clampf(float(p.get("slingshot_force", 80.0)) * MM * 15.0, 200.0, 1500.0),
					"fisica_vpx": fisica_pezzo(p, mat_t)})
			"rubber":
				if not bool(p.get("collidable", true)):
					salta.call("gomme senza urti (pose della fionda)")
					continue
				var pv := _punti(p)
				var b := _box(pv)
				if pv.size() >= 3 and maxf(b.size.x, b.size.y) < 20.0:
					prendi.call("elastici", {"id": _id(nome, usati), "pos": b.get_center(),
						"raggio": maxf(4.0, maxf(b.size.x, b.size.y) * 0.5 + float(p.get("thickness", 8)) * MM * 0.5),
						"fisica_vpx": fisica_pezzo(p, mat_t)})
					continue
				if pv.size() < 2:
					salta.call("forme con meno di 3 punti")
					continue
				var dp: Array = p["dragpoints"]
				prendi.call("muri", {"id": _id(nome, usati), "tipo": "gomma", "chiuso": pv.size() >= 3, "senso_unico": false,
					"altezza": clampf(float(p.get("height", 25.0)) * MM, 5.0, 60.0), "controllo": pv,
					"curvi": dp.map(func(x): return bool(x.get("smooth", false))),
					"fionda": dp.map(func(_x): return false), "forza_fionda": 680.0, "lamina": LAMINA_VPX,
					"fisica_vpx": fisica_pezzo(p, mat_t)})
			"flipper":
				if not bool(p.get("visible", true)) and not bool(p.get("enabled", true)):
					# v0.34: palette invisibili e spente = meccanismi che lo script usa come motorino (es. una rampa che
					# sale: l'angolo della paletta dà l'altezza). Non sono palette da gioco: prima finivano «sx».
					salta.call("palette nascoste e spente (meccanismi dello script)")
					continue
				var c := _v(p.get("center"))
				var sx := c.x < w * 0.5
				prendi.call("palette", {"id": _id(nome, usati), "perno": c, "verso": 1.0 if sx else -1.0,
					"lunghezza": clampf(float(p.get("flipper_radius_max", 130.0)) * MM, 30.0, 110.0),
					"spessore": clampf(float(p.get("base_radius", 21.5)) * MM, 6.0, 16.0),
					"comando": "paletta_sx" if sx else "paletta_dx",
					# v0.34: angoli di VPX (gradi): riposo e alzata, per mettere in ordine le immagini cotte
					"vpx_angoli": Vector2(float(p.get("start_angle", 121.0)), float(p.get("end_angle", 70.0)))})
			"bumper":
				prendi.call("bumper", {"id": _id(nome, usati), "pos": _v(p.get("center")),
					"raggio": clampf(float(p.get("radius", 45.0)) * MM, 12.0, 45.0), "zona": "bumper"})
			"kicker":
				var n := nome.to_lower()
				if "drain" in n:
					# lo scarico di VPX: qui una buca «scarico» (la pallina è persa)
					prendi.call("buche", {"id": _id(nome, usati), "pos": _v(p.get("center")), "raggio": 18.0, "tipo": "scarico",
						"tempo": 1.0, "uscita_dir": Vector2(0, 1), "uscita_vel": 650.0, "uscita": _v(p.get("center"))})
					continue
				if ("release" in n or "trough" in n) and not ritorno_vpx.call(nome):
					salta.call("buche di servizio (rilascio della pallina)")
					continue
				var a := deg_to_rad(float(p.get("orientation", 0.0)))
				# R8B: una buca importata SOLO perché è un ritorno (prima era scartata: stava su una rampa o era
				# release/trough) resta un PEZZO del tavolo e il ritorno resta salvato, ma il motore dell'editor non le
				# crea l'area di cattura: in partita si comporta esattamente come prima finché non saprà gestirla sulla rampa.
				var solo_ritorno: bool = ritorno_vpx.call(nome) and (sopra != "" or "release" in n or "trough" in n)
				# R14F (12/12/2026): la QUOTA della buca, con la stessa regola dei trigger (R10C): la buca di VPX sta sulla
				# superficie scritta nel suo campo «surface» (`Kicker::PhysicSetup` usa la quota di quella superficie) e il
				# suo cilindro va da quella quota a quota + hit_height. Senza questo dato la buca sembrava sul piano: chi
				# metteva una pallina «nella buca» la metteva 17 cm sotto (una buca su un piano rialzato non si poteva
				# prendere, e la partita guidata non ci arrivava mai).
				var qb := quota_superficie(superfici, sopra, _v(p.get("center"))) if sopra != "" else {}
				var buca := {"id": _id(nome, usati), "pos": _v(p.get("center")),
					"raggio": clampf(float(p.get("radius", 25.0)) * MM, 8.0, 30.0), "tipo": "tiene", "tempo": 1.0,
					"uscita_dir": Vector2(sin(a), -cos(a)), "uscita_vel": 650.0, "uscita": _v(p.get("center")),
					"solo_ritorno": solo_ritorno}
				if bool(qb.get("trovata", false)) and float(qb.get("quota", 0.0)) > 0.5:
					buca["quota"] = snappedf(float(qb["quota"]), 0.1)
					buca["quota_alta"] = snappedf(maxf(float(p.get("hit_height", 50.0)) * MM, 1.0), 0.1)
				prendi.call("buche", buca)
			"hittarget":
				# R10C (07/12/2026): la regola di VPX (GPLv3+, src/parts/hittarget.cpp: `m_visible` cambia solo il disegno,
				# `m_collidable` decide se il bersaglio c'è; `m_hitEvent` se manda l'evento). Un bersaglio INVISIBILE ma
				# collidabile genera gli stessi colpi di uno visibile: prima si buttava via («bersagli invisibili») e lo
				# script restava senza il suo pezzo. Adesso arriva come bersaglio invisibile ma attivo (campo «invisibile»:
				# in gioco non si disegna, nell'editor si vede come contorno tratteggiato).
				if not bool(p.get("collidable", true)):
					salta.call("bersagli senza urti")
					continue
				var pos := _v(p.get("position"))
				var sz := _v(p.get("size"))
				var tt := int(p.get("target_type", 1))
				prendi.call("bersagli", {"id": _id(nome, usati), "pos": pos, "angolo": deg_to_rad(float(p.get("rot_z", 0.0))),
					"dim": Vector2(clampf(sz.x, 12.0, 40.0), 8.0), "abbattibile": tt in [1, 2, 3, 7, 8],
					"molla": false, "molla_verso": Vector2(w * 0.5, h * 0.25), "gruppo": str(p.get("part_group", "")).to_lower(),
					"invisibile": not bool(p.get("visible", true)),
					"fisica_vpx": fisica_pezzo(p, mat_t)})
			"gate":
				if not bool(p.get("collidable", true)):
					salta.call("cancelli senza urti")
					continue
				var c := _v(p.get("center"))
				var e := {"id": _id(nome, usati), "pos": c, "angolo": deg_to_rad(float(p.get("rotation", 0.0))),
					"larghezza": clampf(float(p.get("length", 100.0)) * MM, 20.0, 80.0)}
				if cancello_lancio and c.x > w - 70.0 and c.y < h * 0.3:
					gate_lancio = e              # il cancelletto in cima alla corsia di lancio
				prendi.call("cancelli", e)
			"spinner":
				prendi.call("spinner", {"id": _id(nome, usati), "pos": _v(p.get("center")),
					"angolo": deg_to_rad(float(p.get("rotation", 0.0))), "larghezza": clampf(float(p.get("length", 80.0)) * MM, 20.0, 70.0)})
			"trigger":
				if not bool(p.get("visible", true)) and not bool(p.get("enabled", true)):
					salta.call("sensori spenti")
					continue
				var b := _box(_punti(p))
				if b.size == Vector2.ZERO:
					b = Rect2(_v(p.get("center")) - Vector2(12, 4), Vector2(24, 8))
				# G6-E (03/12): un trigger di VPX non ha un verso: il suo evento «colpito» arriva quando la pallina
				# entra, da qualunque parte (nel .vbs la pallina che sale nella corsia di lancio fa aprire il passaggio
				# «Rampopen» passando su «openexit»). Prima qui si scriveva dir = (0,1) — «conta solo in giù» — e i
				# sensori IMPORTATI contavano metà passaggi: la pallina non usciva più dalla corsia di lancio.
				# Senza «dir» il sensore conta da tutte e due le parti (come VPX); il verso resta una scelta dei tavoli
				# disegnati nell'editor (schede.gd: «Verso che conta»).
				var sn := {"id": _id(nome, usati), "pos": b.get_center(),
					"dim": Vector2(clampf(b.size.x, 8.0, 120.0), clampf(b.size.y, 4.0, 120.0)), "gruppo": "",
					"invisibile": not bool(p.get("visible", true))}
				# R10C: il trigger sta SU una superficie (rampa o muro): si salva la quota (mm) e il volume del trigger
				# (hit_height di VPX, come Trigger::PhysicSetup). Il motore dell'editor lo fa contare solo con la pallina
				# che passa a QUOTA (mai quella che passa sotto sul piano); col motore VPX l'evento lo manda il motore
				# vero, che ha già la sua quota.
				if sopra != "":
					var q := quota_superficie(superfici, sopra, b.get_center())
					if bool(q.get("trovata", false)):
						sn["quota"] = snappedf(float(q["quota"]), 0.1)
						sn["quota_alta"] = snappedf(maxf(float(p.get("hit_height", 50.0)) * MM, 1.0), 0.1)
						if str(q.get("rampa", "")) != "":
							sn["rampa_vpx"] = str(q["rampa"])     # sciolto in id dell'editor dopo aver preso le rampe
					else:
						# la superficie non esiste nel pack: il trigger resta un sensore sul piano, ma lo si dice
						saltati_pezzi[nome] = "sta sulla superficie «%s» che nel pack non c'è" % sopra
				prendi.call("sensori", sn)
			"light":
				var b := _box(_punti(p))
				var r := float(p.get("radius", 25.0)) * MM
				if b.size == Vector2.ZERO:
					b = Rect2(_v(p.get("center")) - Vector2(r, r), Vector2(r, r) * 2.0)
				if maxf(b.size.x, b.size.y) > 70.0 or not bool(p.get("visible", true)):
					salta.call("luci grandi d'ambiente (GI)")
					continue
				prendi.call("inserti", {"id": _id(nome, usati), "pos": b.get_center(), "forma": "tondo",
					"dim": Vector2(clampf(b.size.x, 8.0, 60.0), clampf(b.size.y, 8.0, 60.0)), "angolo_luce": 0.0,
					"dir": Vector2(0, -1), "colore": _colore(p.get("color", 255))})
			"ramp":
				if (not bool(p.get("collidable", true)) or not bool(p.get("visible", true))) and not acceso_da_script.call(nome):
					salta.call("rampe decorative senza urti")
					continue
				var pv := _punti(p)
				if pv.size() < 2:
					salta.call("forme con meno di 3 punti")
					continue
				# v0.34: rampa più STRETTA della pallina = in VPX è un trucco per fare una guida sottile (le sue sponde) o
				# una decorazione (strisce di LED). Prima diventava una rampa larga 34 mm che invadeva le corsie.
				if maxf(float(p.get("width_bottom", 75.0)), float(p.get("width_top", 60.0))) < SOPRA_PALLINA:
					var hw := maxf(float(p.get("left_wall_height", 0.0)), float(p.get("right_wall_height", 0.0)))
					if minf(float(p.get("height_bottom", 0.0)), float(p.get("height_top", 0.0))) < SOPRA_PALLINA and hw > 0.0:
						var dpr: Array = p["dragpoints"]
						prendi.call("muri", {"id": _id(nome, usati), "tipo": "metallo", "chiuso": false, "senso_unico": false,
							"altezza": clampf(hw * MM, 5.0, 60.0), "controllo": pv,
							"solido_iniziale": bool(p.get("collidable", true)),
							"curvi": dpr.map(func(x): return bool(x.get("smooth", false))),
							"fionda": dpr.map(func(_x): return false), "forza_fionda": 680.0, "lamina": LAMINA_VPX,
							"fisica_vpx": fisica_pezzo(p, mat_t)})
					else:
						salta.call("rampe più strette della pallina (decorazioni)")
					continue
				var sospesa := minf(float(p.get("height_bottom", 0.0)), float(p.get("height_top", 0.0))) >= SOPRA_PALLINA
				var hb := float(p.get("height_bottom", 0.0)) * MM
				var ht := float(p.get("height_top", 50.0)) * MM
				var tot := 0.0
				for i in range(1, pv.size()):
					tot += pv[i].distance_to(pv[i - 1])
				var acc := 0.0
				var pts: Array = []
				for i in pv.size():
					if i > 0:
						acc += pv[i].distance_to(pv[i - 1])
					pts.append(Vector3(pv[i].x, pv[i].y, snappedf(lerpf(hb, ht, acc / maxf(tot, 1.0)), 1.0)))
				var filo := int(p.get("type", 0)) != 0
				var er := {"id": "", "nome": nome, "punti": pts, "stile": "filo" if filo else "",
					"frecce": false, "larghezza": clampf(float(p.get("width_bottom", 75.0)) * MM, 34.0, 160.0), "mezze": mezze_rampa(p),
					"solida": true, "solido_iniziale": bool(p.get("collidable", true)),
					"z_inizio_prop": snappedf(hb, 1.0),
					"fisica_vpx": fisica_pezzo(p, mat_t)}
				if sospesa:
					# v0.34: rampa tutta sopra la pallina: dal piano non ci si sale. Si tiene solo se continua un'altra
					# rampa (comincia dove quella finisce): l'editor poi le collega da solo. Si decide alla fine.
					# G6 (a-5): se lo script ne accende/spegne la collisione si tiene comunque: è un pezzo che in partita
					# cambia (spenta all'avvio), non una decorazione.
					sospese.append([nome, er, p])
					continue
				er["id"] = _id(nome, usati)
				prendi.call("rampe", er)
			"plunger":
				plunger = p
			"textbox":
				# R8G: i riquadri di testo non si convertono. Se il loro testo è VUOTO lo riempie lo script del tavolo
				# durante la partita (punteggio, messaggi): si conta e lo si dice nel diario, non si importa.
				if _testo_riquadro(p) == "":
					riquadri_script += 1
				else:
					riquadri_scritti += 1
				continue
			"primitive", "decal", "flasher", "timer", "partgroup", "lightseq", "dispreel", "ball":
				salta.call("oggetti 3D, immagini e timer (non si convertono)")
			_:
				salta.call("altri pezzi (%s)" % tipo)
	# v0.34: rampe sospese che continuano un'altra rampa (inizio a meno di 30 mm dalla sua fine, altezza simile)
	var cambiato := true
	while cambiato and not sospese.is_empty():
		cambiato = false
		for x in sospese.duplicate():
			var p0: Vector3 = x[1]["punti"][0]
			var pn: Vector3 = x[1]["punti"][x[1]["punti"].size() - 1]
			for r in d["rampe"]:
				var fine: Vector3 = r["punti"][r["punti"].size() - 1]
				var inizio: Vector3 = r["punti"][0]
				var unita := false
				if Vector2(fine.x, fine.y).distance_to(Vector2(p0.x, p0.y)) < 30.0 and absf(fine.z - p0.z) < 15.0:
					unita = true
				elif Vector2(fine.x, fine.y).distance_to(Vector2(pn.x, pn.y)) < 30.0 and absf(fine.z - pn.z) < 15.0:
					x[1]["punti"].reverse()       # disegnata al contrario in VPX: si gira
					unita = true
				elif Vector2(inizio.x, inizio.y).distance_to(Vector2(pn.x, pn.y)) < 30.0 and absf(inizio.z - pn.z) < 15.0:
					unita = true                  # questa porta nell'altra
				if unita:
					corrente["nome"] = x[0]
					corrente["dati"] = x[2]
					x[1]["id"] = _id(str(x[0]), usati)
					prendi.call("rampe", x[1])
					sospese.erase(x)
					cambiato = true
					break
	for _x in sospese.duplicate():
		# G6 (a-5): una rampa sospesa che lo script accende/spegne si tiene lo stesso (spenta all'avvio: non collide),
		# altrimenti in partita non ci sarebbe niente da accendere
		if acceso_da_script.call(str(_x[0])):
			corrente["nome"] = _x[0]
			corrente["dati"] = _x[2]
			_x[1]["id"] = _id(str(_x[0]), usati)
			prendi.call("rampe", _x[1])
			sospese.erase(_x)
	for _x in sospese:
		corrente["nome"] = str(_x[0])
		salta.call("rampe sospese, senza imbocco dal piano né da un'altra rampa")
	corrente["nome"] = ""
	# R10C: i sensori che stanno su una RAMPA prendono l'id della rampa nel nostro tavolo (campo «rampa»: serve al
	# motore dell'editor per contare la pallina che passa SULLA rampa, non quella che passa sotto sul piano). Se la rampa
	# non è arrivata nel tavolo (sospesa, decorativa…) il sensore resta con la sua QUOTA: conta lo stesso la pallina in
	# quota e lo si dichiara nel diario.
	var id_rampe := {}
	for r in d["rampe"]:
		if r is Dictionary and str(r.get("vpx", "")) != "":
			id_rampe[str(r["vpx"]).to_lower()] = str(r.get("id", ""))
	for sn in d["sensori"]:
		var rv := str(sn.get("rampa_vpx", ""))
		if rv == "":
			continue
		sn.erase("rampa_vpx")
		var idr := str(id_rampe.get(rv.to_lower(), ""))
		if idr != "":
			sn["rampa"] = idr
		else:
			# R13B: la rampa non è arrivata nel tavolo (di solito è un pezzo 3D, che non si converte). Il sensore tiene la
			# sua quota, ma il NOME della rampa resta scritto qui: così l'editor può dire «su una rampa non importata»
			# invece di far credere che sia un piano rialzato. Vale per tutti i tavoli: nessun nome di pezzo qui dentro.
			sn["rampa_mancante"] = rv
			note.append("IMPORT_VPX sensore senza la rampa nel tavolo pezzo=%s motivo=la rampa «%s» non è arrivata (resta la quota %.0f mm)" % [
				str(sn.get("id", "")), rv, float(sn.get("quota", 0.0))])
	# G6-G: `z_inizio_prop` è la quota MISURATA del PUNTO D'INIZIO (height_bottom del pezzo in VPX): deve sempre
	# combaciare con `punti[0]`. Se una rampa è stata girata qui sopra (`punti.reverse()`, disegnata al contrario in VPX)
	# il suo inizio è l'altro capo, alla quota di height_top: senza questa riga la misura resterebbe quella del vecchio
	# primo punto e a ogni rigenerazione l'editor riporterebbe la rampa 17-22 mm più in basso, staccandola dalla rampa
	for r in d["rampe"]:
		if r is Dictionary and r.has("z_inizio_prop") and r.get("punti", []).size() >= 2:
			r["z_inizio_prop"] = snappedf(float(r["punti"][0].z), 1.0)
	corrente["nome"] = ""
	# palette: il motore vuole «sx» e «dx» come le due principali (le più basse a sinistra e a destra)
	var pal: Array = d["palette"]
	pal.sort_custom(func(a, b): return a["perno"].y > b["perno"].y)
	for lato in [["sx", 1.0], ["dx", -1.0]]:
		for e in pal:
			if e["verso"] == lato[1]:
				usati.erase(e["id"])
				e["id"] = lato[0]
				break
	# lancio: dove sta la molla di VPX; la corsia di lancio è tutto ciò che sta a destra della sua sponda
	if not plunger.is_empty():
		var pc := _v(plunger.get("center"))
		var lw := float(plunger.get("width", 25.0)) * MM
		# in VPX «center» è il fondo della molla: la punta a riposo sta più su di corsa × (1 − park_position)
		var punta := pc.y - float(plunger.get("stroke", 80.0)) * MM * (1.0 - float(plunger.get("park_position", 0.0)))
		d["lancio"] = {"pos": Vector2(pc.x, punta - 14.5), "corsia_x": pc.x - lw - 6.0}
		# T2: i campi nativi del Plunger viaggiano nel tavolo (TraduciEditor.lancio_vpx li legge: larghezza, altezza,
		# corsa, velocità di rilascio, posizione di riposo, forza meccanica… così il lancio è quello di VUPIICS).
		for k in ["width", "height", "stroke", "park_position", "speed_fire", "speed_pull", "mech_strength",
				"momentum_transfer", "scatter_velocity", "auto_plunger", "mech_plunger", "type", "z_adjust", "visible", "surface"]:
			if plunger.has(k):
				d["lancio"][k] = plunger[k]
		nomi[str(plunger.get("nome", ""))] = true
	else:
		d["lancio"] = {"pos": Vector2(w - 15.0, h - 40.0), "corsia_x": w - 30.0}
		saltati["manca la molla di lancio: messa in basso a destra"] = 1
	d["campo"] = float(d["lancio"]["corsia_x"])
	var cx := w * 0.5
	if pal.size() >= 2:
		cx = 0.0
		for e in pal.slice(0, 2):
			cx += e["perno"].x * 0.5
	d["centro_x"] = cx
	if not gate_lancio.is_empty():
		var g: Vector2 = gate_lancio["pos"]
		var a := float(gate_lancio["angolo"])
		var mezzo := Vector2(cos(a), sin(a)) * float(gate_lancio["larghezza"]) * 0.5
		d["cancello"] = [g - mezzo, g + mezzo]
		d["cancelli"].erase(gate_lancio)
		presi["cancelli"] = int(presi.get("cancelli", 1)) - 1
	else:
		d["cancello"] = [Vector2(-60, -60), Vector2(-59, -60)]   # nessun cancelletto di lancio: fuori dal tavolo
	# R10C: le dichiarazioni per pezzo. Un pezzo reso invisibile da VPX che però genera eventi o collisioni
	# (`collidable`/`enabled`/`hitEvent`) e che NON è arrivato nel nostro tavolo si dice con il suo nome e il motivo
	# («IMPORT_VPX non importato pezzo=… motivo=…»): mai buttato via in silenzio.
	var dichiarati: Array = note.duplicate()
	var pezzi_per_nome := {}
	for p in letto["pezzi"]:
		pezzi_per_nome[str(p.get("nome", "")).to_lower()] = p
	for n in saltati_pezzi:
		var pz = pezzi_per_nome.get(str(n).to_lower(), null)
		if not pz is Dictionary:
			continue
		var invisibile := not bool(pz.get("visible", true))
		var attivo := bool(pz.get("collidable", false)) or bool(pz.get("enabled", false)) or bool(pz.get("hitEvent", false))
		# R10C: si dichiara anche un pezzo invisibile di un tipo che IN VPX genera eventi quando è acceso (trigger,
		# bersaglio) pure se nel pack è spento: chi progetta deve sapere che quel sensore/bersaglio esisteva.
		if invisibile and (attivo or str(pz.get("$type", "")) in ["trigger", "hittarget"]):
			dichiarati.append("IMPORT_VPX non importato pezzo=%s motivo=%s" % [str(n), str(saltati_pezzi[n])])
	return {"presi": presi, "saltati": saltati, "nomi": nomi, "riquadri_script": riquadri_script,
		"riquadri_scritti": riquadri_scritti, "dichiarati": dichiarati}

# ================================================================ T4 (20/12/2026): SALVARE UN PACK COME FILE .vpz
## Tutti i file di una cartella pack, con il loro nome relativo (per `scrivi_vpz`).
static func _file_ricorsivi(dir: String, pref := "") -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	var files := d.get_files()
	files.sort()
	for f in files:
		out.append([pref + f, dir.path_join(f)])
	var cartelle := d.get_directories()
	cartelle.sort()
	for c in cartelle:
		out.append_array(_file_ricorsivi(dir.path_join(c), pref + c + "/"))
	return out

## Copia un pack (cartella: manifest.json + table.json + parts/ + materials/ + images/…) in un file `.vpz` (lo stesso
## formato aperto che `leggi` rilegge: uno zip col pack dentro). Serve alla libreria «I miei elementi» per i gruppi:
## il file .vpz è anche ciò che la libreria di pezzi di VUPIICS sa importare. Vero se scritto.
static func scrivi_vpz(pack: String, uscita: String) -> bool:
	if not DirAccess.dir_exists_absolute(pack):
		return false
	var z := ZIPPacker.new()
	if z.open(uscita) != OK:
		return false
	for f in _file_ricorsivi(pack):
		if z.start_file(str(f[0])) != OK:
			z.close()
			return false
		var dati := FileAccess.get_file_as_bytes(str(f[1]))
		z.write_file(dati)
		z.close_file()
	z.close()
	return true
