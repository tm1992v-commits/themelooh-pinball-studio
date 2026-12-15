# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## AVVISO DI COPYRIGHT (GPL-3.0-or-later). Nomi e significato dei campi da Visual Pinball X, Copyright (C) 2000-2026 Visual Pinball development team and contributors, GPL-3.0-or-later
## (https://github.com/vpinball/vpinball, versione 10.9.0):
## src/utils/JSONSerializer.cpp, src/core/ieditable.h; valori predefiniti in dati/predefiniti_vpx.json prodotti da VPX stesso.
## Dettagli: docs/licensing/SOURCE_PROVENANCE.md. Non togliere questo avviso.
## RAPPORTO DI COPERTURA DI UN TAVOLO VPX (Pinball Editor 2D v0.35, 28/11/2026).
## Regola del proprietario: «esporta tutto, uguale per tutti i tavoli»; nessun dato perso in silenzio.
## Per OGNI pezzo del tavolo (pack di VPX: un file JSON per pezzo, scritto da VPX stesso) confronta ogni valore con il
## valore predefinito di VPX (dati/predefiniti_vpx.json, ricavato da VPX con strumenti_privati/predefiniti_vpx.py) e
## dice quali valori l'autore del tavolo ha cambiato e l'editor NON usa ancora. Stesso codice per qualsiasi tavolo:
## nessun nome, posizione o tipo scritto per un tavolo in particolare.
## - tipo di pezzo sconosciuto o campo sconosciuto (VPX più nuovo dei nostri dati) = errore dichiarato, mai ignorato;
## - i campi usati dal convertitore sono in USATI: le prove (tests/test_editor.gd) controllano che ognuno sia davvero
##   letto in importa_vpx.gd e che ogni campo letto lì sia in USATI, così la lista non può restare indietro.
## Solo dati: nessun codice di VPX. Il significato dei campi viene da VPX (GPLv3+, utils/JSONSerializer.cpp).
class_name CoperturaVPX
extends RefCounted

const PREDEFINITI := "res://addons/themelooh_pinball_studio/dati/predefiniti_vpx.json"
const CAMPI := "res://addons/themelooh_pinball_studio/dati/campi_vpx.json"

## Campi del pack che il convertitore (importa_vpx.gd) usa, per tipo di pezzo. «*» = per tutti i tipi.
const USATI := {
	"*": ["surface"],
	# R8A (03/12): anche i dati d'autore e lo sfondo del tabellone (importa_vpx.gd: attribuzione, sfondo, colore_sfondo)
	"table": ["left", "right", "top", "bottom", "table_name", "author", "author_email", "table_version", "release_date",
		"web_site", "blurb", "description", "rules", "notes_text", "date_saved",
		"backdrop_image_0", "backdrop_image_1", "backdrop_image_2", "color_backdrop"],
	"surface": ["collidable", "height_bottom", "height_top", "dragpoints", "slingshot_force"],
	"rubber": ["collidable", "dragpoints", "thickness", "height"],
	"flipper": ["visible", "enabled", "center", "flipper_radius_max", "base_radius", "start_angle", "end_angle"],
	"bumper": ["center", "radius"],
	"kicker": ["center", "radius", "orientation"],
	"hittarget": ["collidable", "visible", "position", "size", "target_type", "rot_z", "part_group"],
	"gate": ["collidable", "center", "rotation", "length"],
	"spinner": ["center", "rotation", "length"],
	# R10C (07/12): il trigger può stare su una superficie (rampa): si leggono la superficie (in «*») e la sua altezza
	"trigger": ["visible", "enabled", "dragpoints", "center", "hit_height"],
	"light": ["dragpoints", "radius", "center", "visible", "color"],
	"ramp": ["collidable", "visible", "dragpoints", "width_bottom", "width_top", "left_wall_height", "right_wall_height",
		"height_bottom", "height_top", "type"],
	"plunger": ["center", "width", "stroke", "park_position"],
}
## v0.35: campi che il convertitore legge e salva nel pezzo («fisica_vpx») ma che il motore NON usa ancora: il rapporto
## li mostra a parte («letti, senza effetto»), così un dato letto e non usato non sembra mai coperto (regola 2 del brief).
const SENZA_EFFETTO := {
	"surface": ["elasticity", "elasticity_falloff", "friction", "scatter", "physics_material", "overwrite_physics", "threshold"],
	"rubber": ["elasticity", "elasticity_falloff", "friction", "scatter", "physics_material", "overwrite_physics", "threshold"],
	"ramp": ["elasticity", "elasticity_falloff", "friction", "scatter", "physics_material", "overwrite_physics", "threshold"],
	"hittarget": ["elasticity", "elasticity_falloff", "friction", "scatter", "physics_material", "overwrite_physics", "threshold"],
}
## Campi che non cambiano il gioco: identità e interfaccia dell'editor di VPX
const NEUTRI := ["$type", "nome", "name", "id", "ui_locked", "ui_visible", "legacy_layer", "named_layer"]

static var _pred := {}
static var _cat := {}

static func _carica() -> bool:
	if _pred.is_empty():
		var a = JSON.parse_string(FileAccess.get_file_as_string(PREDEFINITI)) if FileAccess.file_exists(PREDEFINITI) else null
		var b = JSON.parse_string(FileAccess.get_file_as_string(CAMPI)) if FileAccess.file_exists(CAMPI) else null
		if not a is Dictionary or not b is Dictionary:
			return false
		_pred = a.get("tipi", {})
		_cat = b.get("tipi", {})
	return not _pred.is_empty()

static func usati(tipo: String) -> Array:
	return (USATI.get("*", []) as Array) + (USATI.get(tipo, []) as Array)

## Valori uguali? (i numeri di VPX sono float a 32 bit: si confrontano con tolleranza)
static func uguali(a, b) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return absf(float(a) - float(b)) <= 1e-4 * maxf(1.0, absf(float(b)))
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not uguali(a[k], b[k]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not uguali(a[i], b[i]):
				return false
		return true
	return typeof(a) == typeof(b) and a == b

## Rapporto del tavolo letto (ImportaVPX.leggi). presi = {nome pezzo VPX: true} dei pezzi diventati pezzi dell'editor.
## Restituisce {"ok", "tipi_sconosciuti": {tipo: n}, "campi_sconosciuti": {"tipo.campo": n},
##   "non_usati": {"tipo.campo": n pezzi} (fisica, forma, script: da fare), "solo_grafica": {"tipo.campo": n}
##   (si vede nell'immagine cotta, ma non cambia durante il gioco), "pezzi_saltati": {tipo: n},
##   "campi_saltati": {"tipo.campo": n} (valori propri dei pezzi non convertiti), "pezzi": n, "valori_propri": n}
static func rapporto(letto: Dictionary, presi: Dictionary) -> Dictionary:
	var r := {"ok": _carica(), "tipi_sconosciuti": {}, "campi_sconosciuti": {}, "non_usati": {}, "solo_grafica": {},
		"pezzi_saltati": {}, "campi_saltati": {}, "senza_effetto": {}, "pezzi": 0, "valori_propri": 0}
	if not r["ok"]:
		r["messaggio"] = "mancano i dati di VPX dell'editor (dati/predefiniti_vpx.json)"
		return r
	var conta := func(chiave: String, k: String) -> void:
		r[chiave][k] = int(r[chiave].get(k, 0)) + 1
	var tutti: Array = [{"$type": "table", "nome": "(tavolo)", "_dati": letto.get("tavola", {})}]
	for p in letto.get("pezzi", []):
		tutti.append({"$type": str(p.get("$type", "")), "nome": str(p.get("nome", "")), "_dati": p})
	for x in tutti:
		var tipo: String = x["$type"]
		var dati: Dictionary = x["_dati"]
		r["pezzi"] = int(r["pezzi"]) + 1
		if not _pred.has(tipo):
			conta.call("tipi_sconosciuti", tipo if tipo != "" else "(senza tipo)")
			continue
		var pred: Dictionary = _pred[tipo]
		var cat: Dictionary = _cat.get(tipo, {})
		var preso := tipo == "table" or presi.has(x["nome"])
		if not preso:
			conta.call("pezzi_saltati", tipo)
		var u := usati(tipo)
		for k in dati:
			if k in NEUTRI or (tipo == "table" and k in ["parts", "collections", "materials", "renderprobes"]):
				continue
			# campo conosciuto = nel predefinito di VPX o nell'elenco dei campi del pack (alcuni VPX li scrive solo se non
			# vuoti: punti delle forme, gruppo, modello 3D; senza predefinito ogni valore è proprio del tavolo)
			if not pred.has(k) and not cat.has(k):
				conta.call("campi_sconosciuti", "%s.%s" % [tipo, k])
				continue
			if pred.has(k) and uguali(dati[k], pred[k]):
				continue
			r["valori_propri"] = int(r["valori_propri"]) + 1
			var c := str(cat.get(k, "other"))
			if c in ["identity", "editor-only"]:
				continue
			var nome := "%s.%s" % [tipo, k]
			if not preso:
				conta.call("campi_saltati", nome)
			elif k in u:
				continue
			elif k in (SENZA_EFFETTO.get(tipo, []) as Array):
				conta.call("senza_effetto", nome)
			elif c in ["visual", "light"]:
				conta.call("solo_grafica", nome)
			else:
				conta.call("non_usati", nome)
	return r

## Righe brevi per il messaggio dell'importazione (le prime n voci di ogni gruppo, le più frequenti prima)
static func riassunto(r: Dictionary, n := 6) -> String:
	if not r.get("ok", false):
		return "Copertura: " + str(r.get("messaggio", ""))
	var parti: Array = []
	var elenco := func(titolo: String, d: Dictionary) -> void:
		if d.is_empty():
			return
		var k := d.keys()
		k.sort_custom(func(a, b): return int(d[a]) > int(d[b]))
		var v: Array = []
		for x in k.slice(0, n):
			v.append("%s (%d)" % [x, d[x]])
		parti.append("%s %d: %s%s" % [titolo, d.size(), ", ".join(v), "…" if k.size() > n else ""])
	elenco.call("TIPI SCONOSCIUTI", r["tipi_sconosciuti"])
	elenco.call("CAMPI SCONOSCIUTI", r["campi_sconosciuti"])
	elenco.call("valori del tavolo non ancora usati dall'editor", r["non_usati"])
	elenco.call("letti ma senza effetto nel motore", r["senza_effetto"])
	elenco.call("valori solo nella grafica cotta", r["solo_grafica"])
	elenco.call("pezzi non convertiti", r["pezzi_saltati"])
	return "Copertura VPX: %d pezzi, %d valori propri del tavolo. %s" % [r["pezzi"], r["valori_propri"], " · ".join(parti)]

## Rapporto completo leggibile (Markdown) da salvare accanto al progetto
static func testo(r: Dictionary, titolo: String) -> String:
	var t := "# Copertura VPX – %s\n\n%d pezzi, %d valori diversi dal predefinito di VPX.\n" % [titolo, r.get("pezzi", 0), r.get("valori_propri", 0)]
	for g in [["tipi_sconosciuti", "Tipi di pezzo sconosciuti (aggiornare dati/predefiniti_vpx.json)"],
			["campi_sconosciuti", "Campi sconosciuti (VPX più nuovo dei dati dell'editor)"],
			["non_usati", "Valori propri del tavolo che l'editor NON usa ancora (fisica, forma, script)"],
			["senza_effetto", "Valori letti e salvati nel pezzo, ma il motore non li usa ancora (no-op)"],
			["solo_grafica", "Valori che si vedono solo nella grafica cotta (non cambiano durante il gioco)"],
			["pezzi_saltati", "Pezzi non convertiti, per tipo"],
			["campi_saltati", "Valori propri dei pezzi non convertiti"]]:
		var d: Dictionary = r.get(g[0], {})
		t += "\n## %s (%d)\n\n" % [g[1], d.size()]
		var k := d.keys()
		k.sort_custom(func(a, b): return int(d[a]) > int(d[b]) or (int(d[a]) == int(d[b]) and str(a) < str(b)))
		for x in k:
			t += "- `%s`: %d\n" % [x, d[x]]
	return t
