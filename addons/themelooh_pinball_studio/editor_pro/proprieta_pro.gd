# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## MP13c: il pannello delle proprietà della modalità PRO. Un controllo per ogni campo dei pezzi scelti (da
## `dati/campi_vpx.json`) in sezioni; tipi diversi: solo i campi in comune; niente scelto: i campi di `table`.
class_name ProprietaPro
extends VBoxContainer

const CAMPI := "res://addons/themelooh_pinball_studio/dati/campi_vpx.json"
const NomiScript := preload("res://addons/themelooh_pinball_studio/motore_vpx/nomi_script.gd")

## Campi che il pannello non mostra.
const ESCLUSI := ["$type", "dragpoints"]

## Sezioni, nell'ordine; le categorie non conosciute vanno in «Altro».
const SEZIONI := [
	["identity", "Nome e gruppo"], ["geometry", "Posizione e forma"], ["visual", "Aspetto"],
	["light", "Luce"], ["physics", "Fisica"], ["script", "Script e timer"], ["sound", "Suono"],
]
const SEZIONE_ALTRO := "Altro"

## Nomi in italiano dei campi VPX (file dati/etichette_pro.json, chiave `campi`).
const ETICHETTE_JSON := "res://addons/themelooh_pinball_studio/dati/etichette_pro.json"

## Larghezza in pixel riservata alle etichette dei campi.
const LARGHEZZA_ETICHETTA := 110.0

## Icona della casella spenta, uguale per tutto il pannello.
static var _icona_casella: ImageTexture = null

## Elenchi a scelta per i campi enum, coi nomi delle costanti di `motore_vpx/nomi_script.gd`.
const SCELTE := {
	"shape": {"trigger": ["triggernone", "triggerwirea", "triggerstar", "triggerwireb", "triggerbutton", "triggerwirec", "triggerwired", "triggerinder"]},
	"target_type": {"hittarget": ["droptargetbeveled", "droptargetsimple", "hittargetround", "hittargetrectangle",
		"hitfattargetrectangle", "hitfattargetsquare", "droptargetflatsimple", "hitfattargetslim", "hittargetslim"]},
	"sizing_type": {"decal": ["autosize", "autowidth", "manualsize"]},
	"alignment": {
		"textbox": ["textalignleft", "textaligncenter", "textalignright"],
		"*": ["imagealignworld", "imagealigntopleft", "imagealigncenter"],
	},
	"type": {
		"decal": ["decaltext", "decalimage"],
		"gate": ["gatewirew", "gatewirerectangle", "gateplate", "gatelongplate"],
		"kicker": ["kickerinvisible", "kickerhole", "kickercup", "kickerholesimple", "kickerwilliams",
			"kickergottlieb", "kickercup2"],
		"plunger": ["plungertypemodern", "plungertypeflat", "plungertypecustom"],
		"ramp": ["ramptypeflat", "ramptype4wire", "ramptype2wire", "ramptype3wireleft",
			"ramptype3wireright", "ramptype1wire"],
	},
}

## Campi che VPX scrive come decimali nel file ma che in memoria sono interi: tipo → {campo: [min, max]}.
## Lo spin li limita e li arrotonda, ma nel documento il valore resta float come nel file di VPX.
const INTERI_NEL_FILE_DECIMALI := {"dispreel": {"reel_count": [1, 32], "motor_steps": [1, 100000], "digit_range": [0, 511]}}

# D37: campi con la virgola che VPX accetta solo fra due valori (la pendenza in gioco è lerp(min, max, difficoltà)).
const LIMITI_DECIMALI := {"difficulty": [0.0, 1.0]}
var documento = null
var controlli: Dictionary = {}             # campo → controllo del pannello mostrato
var _tipi: Dictionary = {}                 # tipo VPX → {campo: categoria}
var _predefiniti: Dictionary = {}          # tipo VPX → {campo: valore}
var _esempi: Dictionary = {}               # campo → primo valore non nullo nei predefiniti
var _costanti: Dictionary = {}             # nome costante → numero (nomi_script.gd)
var _etichette: Dictionary = {}            # nome VPX → italiano (etichette_pro.json)
var _pannelli: Dictionary = {}             # chiave → pannello costruito
var _mostrato := ""
var _in_aggiornamento := false
var _scorrimento: ScrollContainer = null
var _contenuto: VBoxContainer = null

func _ready() -> void:
	if _scorrimento == null:
		_scorrimento = ScrollContainer.new()
		_scorrimento.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_scorrimento.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(_scorrimento)
		_contenuto = VBoxContainer.new()
		_contenuto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_contenuto.add_theme_constant_override("separation", 4)
		_scorrimento.add_child(_contenuto)

## Collega il pannello al documento: legge i campi VPX e si aggiorna a ogni cambio di selezione o di dati.
func imposta_documento(d) -> void:
	if documento != null:
		if documento.selezione_cambiata.is_connected(_aggiorna):
			documento.selezione_cambiata.disconnect(_aggiorna)
		if documento.cambiato.is_connected(_su_cambiato):
			documento.cambiato.disconnect(_su_cambiato)
	documento = d
	_pannelli.clear()
	_mostrato = ""
	controlli = {}
	if _ready_necessario():
		_ready()
	if _contenuto != null:
		for c in _contenuto.get_children():
			c.queue_free()
	if documento == null:
		return
	_carica()
	documento.selezione_cambiata.connect(_aggiorna)
	documento.cambiato.connect(_su_cambiato)
	_aggiorna()

func _ready_necessario() -> bool:
	return _scorrimento == null

func _carica() -> void:
	if _tipi.is_empty():
		var f := FileAccess.open(CAMPI, FileAccess.READ)
		if f != null:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary:
				_tipi = (j as Dictionary).get("tipi", {})
		var pre = documento._predefiniti()
		if pre is Dictionary:
			_predefiniti = (pre as Dictionary).get("tipi", {})
		_costanti = NomiScript.costanti()
		var fe := FileAccess.open(ETICHETTE_JSON, FileAccess.READ)
		if fe != null:
			var je = JSON.parse_string(fe.get_as_text())
			if je is Dictionary:
				_etichette = (je as Dictionary).get("campi", {})

func _su_cambiato(_nomi: Array) -> void:
	_aggiorna()

## Il controllo del campo indicato nel pannello mostrato (null se assente).
func controllo(chiave: String) -> Control:
	return controlli.get(chiave, null)

func _nomi_scelti() -> Array:
	var out: Array = []
	if documento == null:
		return out
	for n in documento.selezione:
		var nm := str(n)
		if (documento.pezzi as Dictionary).has(nm):
			out.append(nm)
	return out

func _chiave_pannello(nomi: Array) -> String:
	if nomi.is_empty():
		return "table"
	var tipi: Array = []
	for nm in nomi:
		var pz: Dictionary = documento.pezzi[nm]
		var t := str(pz.get("$type", ""))
		if t != "" and not tipi.has(t):
			tipi.append(t)
	tipi.sort()
	return "+".join(tipi)

func _aggiorna() -> void:
	if documento == null or _tipi.is_empty() or _contenuto == null:
		return
	_in_aggiornamento = true
	var nomi := _nomi_scelti()
	var chiave := _chiave_pannello(nomi)
	var p: Dictionary = _prendi_pannello(chiave, nomi)
	if _mostrato != chiave:
		for k in _pannelli:
			(_pannelli[k]["nodo"] as Control).visible = (k == chiave)
		_mostrato = chiave
		controlli = p["controlli"]
	for campo in p["campi"]:
		var riga: Dictionary = p["righe"][campo]
		if str(riga["spec"]) == "nome":
			var le: LineEdit = riga["nodo"]
			var nt := str(nomi[0]) if nomi.size() == 1 else ("—" if nomi.size() > 1 else "")
			if le.text != nt:
				le.text = nt
			le.set_meta("diverso", nomi.size() != 1)
			continue
		var vals: Array = []
		if nomi.is_empty():
			vals.append((documento.tavola as Dictionary).get(campo, null))
		else:
			for nm in nomi:
				vals.append((documento.pezzi[nm] as Dictionary).get(campo, null))
		var diverso := false
		for i in range(1, vals.size()):
			if vals[i] != vals[0]:
				diverso = true
				break
		_mostra_valore(riga, vals[0], diverso)
	_in_aggiornamento = false

func _prendi_pannello(chiave: String, nomi: Array) -> Dictionary:
	if _pannelli.has(chiave):
		return _pannelli[chiave]
	var p: Dictionary = _costruisci_pannello(chiave, nomi)
	_pannelli[chiave] = p
	(_contenuto as VBoxContainer).add_child(p["nodo"])
	for l in (p["nodo"] as Node).find_children("*", "Label", true, false):
		if (l as Label).custom_minimum_size.x > 0.0:
			_adatta_etichetta(l as Label)
	return p

func _tipi_della_chiave(chiave: String) -> Array:
	if chiave == "table":
		return ["table"]
	return chiave.split("+", false)

func _campi_della_chiave(tipi: Array) -> Array:
	var out: Array = []
	if tipi.is_empty() or not _tipi.has(tipi[0]):
		return out
	var primo: Dictionary = _tipi[tipi[0]]
	for campo in primo:
		if ESCLUSI.has(campo):
			continue
		var in_tutti := true
		for i in range(1, tipi.size()):
			if not (_tipi[tipi[i]] as Dictionary).has(campo):
				in_tutti = false
				break
		if in_tutti:
			out.append(campo)
	return out

func _categoria(tipi: Array, campo: String) -> String:
	for t in tipi:
		var d: Dictionary = _tipi.get(t, {})
		if d.has(campo):
			return str(d[campo])
	return "other"

func _campione(tipi: Array, campo: String, nomi: Array):
	if tipi[0] == "table":
		return (documento.tavola as Dictionary).get(campo, null)
	for nm in nomi:
		var pz: Dictionary = documento.pezzi.get(nm, {})
		var t := str(pz.get("$type", ""))
		if not tipi.has(t):
			continue
		var v = pz.get(campo, null)
		if v != null:
			return v
	return null

func _esempio(campo: String):
	if _esempi.has(campo):
		return _esempi[campo]
	var v = null
	for t in _predefiniti:
		var d = _predefiniti[t]
		if d is Dictionary and (d as Dictionary).has(campo):
			var x = (d as Dictionary)[campo]
			if x != null:
				v = x
				break
	_esempi[campo] = v
	return v

func _costruisci_pannello(chiave: String, nomi: Array) -> Dictionary:
	var tipi := _tipi_della_chiave(chiave)
	var campi := _campi_della_chiave(tipi)
	var tipo_rif := str(tipi[0]) if not tipi.is_empty() else ""
	var nodo := VBoxContainer.new()
	nodo.name = "Pannello_" + chiave.replace("+", "_")
	nodo.add_theme_constant_override("separation", 3)
	nodo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var campi_mostrati: Array = []
	for campo in campi:
		if _campo_esiste(str(campo), tipi, nomi):
			campi_mostrati.append(campo)
	var p: Dictionary = {"nodo": nodo, "campi": campi_mostrati, "righe": {}, "controlli": {}}
	# sezioni, nell'ordine; le altre categorie in «Altro»
	var per_sezione: Dictionary = {}
	for campo in campi_mostrati:
		var cat := _categoria(tipi, campo)
		var titolo := SEZIONE_ALTRO
		for s in SEZIONI:
			if str(s[0]) == cat:
				titolo = str(s[1])
				break
		if not per_sezione.has(titolo):
			per_sezione[titolo] = []
		(per_sezione[titolo] as Array).append(campo)
	var ordine: Array = []
	for s in SEZIONI:
		ordine.append(str(s[1]))
	ordine.append(SEZIONE_ALTRO)
	for titolo in ordine:
		if not per_sezione.has(titolo):
			continue
		var lab := Label.new()
		lab.text = titolo
		lab.add_theme_font_size_override("font_size", 13)
		lab.tooltip_text = titolo
		nodo.add_child(lab)
		for campo in per_sezione[titolo]:
			var riga := _crea_riga(tipo_rif, str(campo), tipi, nomi)
			var cn: Control = riga["nodo"]
			cn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cn.name = "c_" + str(campo)
			if str(riga["spec"]) == "punto":
				nodo.add_child(cn)
			else:
				var contenitore := HBoxContainer.new()
				contenitore.add_theme_constant_override("separation", 4)
				var et := Label.new()
				et.text = _etichetta(str(campo))
				et.tooltip_text = str(campo)
				et.custom_minimum_size = Vector2(LARGHEZZA_ETICHETTA, 0)
				et.clip_text = true
				contenitore.add_child(et)
				contenitore.add_child(cn)
				nodo.add_child(contenitore)
			(p["righe"] as Dictionary)[campo] = riga
			(p["controlli"] as Dictionary)[campo] = cn
	return p

func _campo_esiste(campo: String, tipi: Array, nomi: Array) -> bool:
	if campo == "name" or campo == "part_group":
		return true
	if not tipi.is_empty() and str(tipi[0]) == "table":
		if (documento.tavola as Dictionary).has(campo):
			return true
	for t in tipi:
		if _predefiniti.has(t) and _predefiniti[t] is Dictionary and (_predefiniti[t] as Dictionary).has(campo):
			return true
	for nm in nomi:
		var pz: Dictionary = (documento.pezzi as Dictionary).get(nm, {})
		if pz.has(campo):
			return true
	return false

func _etichetta(campo: String) -> String:
	if _etichette.has(campo):
		return str(_etichette[campo])
	var parti := campo.split("_", false)
	if parti.is_empty():
		return campo
	var out: PackedStringArray = []
	for i in parti.size():
		var w := str(parti[i])
		if i == 0:
			out.append(w.substr(0, 1).to_upper() + w.substr(1))
		else:
			out.append(w)
	return " ".join(out)

# ---------------------------------------------------------------- scelta del controllo

func _e_colore(campo: String) -> bool:
	return campo == "color" or campo == "color2" or campo == "color_backdrop" or campo.ends_with("_color")

func _opzioni_enum(tipo: String, campo: String):
	if not SCELTE.has(campo):
		return null
	var tab: Dictionary = SCELTE[campo]
	var nomi: Array = tab.get(tipo, tab.get("*", [])) as Array
	if (nomi as Array).is_empty():
		return null
	var valori: Array = []
	var etichette: Array = []
	for n in nomi:
		if _costanti.has(n):
			valori.append(int(_costanti[n]))
			etichette.append(str(n).capitalize())
	if valori.is_empty():
		return null
	return [valori, etichette]

func _opzioni_elenco(campo: String):
	var out: Array = []
	if campo.contains("material"):
		out = (documento.materiali as Dictionary).keys()
	elif campo.begins_with("image") or campo.ends_with("_image"):
		out = (documento.immagini as Dictionary).keys()
	elif campo == "surface":
		for s in documento.superfici():
			if s is Dictionary:
				out.append(str((s as Dictionary).get("name", "")))
	elif campo == "part_group":
		for nm in documento.ordine:
			var pz = documento.pezzi.get(str(nm), null)
			if pz is Dictionary and str((pz as Dictionary).get("$type", "")) == "partgroup":
				out.append(str(nm))
	else:
		return null
	out.sort()
	if not out.has(""):
		out.push_front("")
	return out

func _crea_riga(tipo: String, campo: String, tipi: Array, nomi: Array) -> Dictionary:
	var v = _campione(tipi, campo, nomi)
	if campo == "name" and tipo != "table":
		var le := LineEdit.new()
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.text_submitted.connect(_su_rinomina_invio.bind(le))
		le.focus_exited.connect(_su_rinomina_uscita.bind(le))
		return {"spec": "nome", "nodo": le}
	var en = _opzioni_enum(tipo, campo)
	if en != null:
		return _crea_scelta(campo, en[0], en[1])
	if v == null or v is String:
		var el = _opzioni_elenco(campo)
		if el != null:
			return _crea_scelta(campo, el, el)
	var camp = v
	if camp == null:
		camp = _esempio(campo)
	if camp == null:
		match NomiScript.tipo_di(tipo, campo):
			"bool": camp = false
			"i4": camp = 0
			"r4": camp = 0.0
			"str": camp = ""
	if _e_colore(campo) and (camp is int or camp is float):
		var cp := ColorPickerButton.new()
		cp.edit_alpha = false
		cp.clip_text = true
		cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cp.pressed.connect(_inizia_colore)
		cp.popup_closed.connect(_fine_colore)
		cp.color_changed.connect(_su_colore.bind(campo))
		return {"spec": "colore", "nodo": cp}
	if camp is bool:
		var cb := CheckBox.new()
		var ic := _icona_unchecked()
		cb.add_theme_icon_override("unchecked", ic)
		cb.add_theme_icon_override("unchecked_disabled", ic)
		cb.toggled.connect(_su_bool.bind(campo))
		return {"spec": "bool", "nodo": cb}
	if camp is int or camp is float:
		var intero := camp is int
		var limiti = (INTERI_NEL_FILE_DECIMALI.get(tipo, {}) as Dictionary).get(campo, null)
		var sb: SpinBox
		if limiti is Array and (limiti as Array).size() == 2:
			sb = _nuovo_spin(true)
			sb.min_value = float((limiti as Array)[0])
			sb.max_value = float((limiti as Array)[1])
			sb.allow_lesser = false
			sb.allow_greater = false
			sb.value_changed.connect(_su_numero.bind(campo, false))
			sb.get_line_edit().text_submitted.connect(_su_numero_testo.bind(campo, false, sb))
		else:
			sb = _nuovo_spin(intero)
			if LIMITI_DECIMALI.has(campo):
				sb.min_value = float(LIMITI_DECIMALI[campo][0])
				sb.max_value = float(LIMITI_DECIMALI[campo][1])
				sb.allow_lesser = false
				sb.allow_greater = false
				sb.tooltip_text = "Da 0 a 1 (in Visual Pinball si legge da 0 a 100)"
			sb.value_changed.connect(_su_numero.bind(campo, intero))
			sb.get_line_edit().text_submitted.connect(_su_numero_testo.bind(campo, intero, sb))
		return {"spec": "numero", "nodo": sb, "intero": intero}
	if camp is Dictionary:
		var d: Dictionary = camp
		var solo_numeri := not d.is_empty()
		for k in d:
			if not (d[k] is int or d[k] is float):
				solo_numeri = false
				break
		if solo_numeri and d.has("x") and d.has("y"):
			var vb := VBoxContainer.new()
			vb.add_theme_constant_override("separation", 2)
			var campi_spin: Dictionary = {}
			var interi: Dictionary = {}
			var base := _etichetta(campo)
			for k in d:
				var comp := str(k)
				var intero_c := d[k] is int
				var riga_h := HBoxContainer.new()
				riga_h.add_theme_constant_override("separation", 4)
				var lab := Label.new()
				lab.text = base + " " + comp
				lab.tooltip_text = campo + "." + comp
				lab.custom_minimum_size = Vector2(LARGHEZZA_ETICHETTA, 0)
				lab.clip_text = true
				riga_h.add_child(lab)
				var sb2 := _nuovo_spin(intero_c)
				sb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				sb2.value_changed.connect(_su_punto.bind(campo, comp, intero_c))
				sb2.get_line_edit().text_submitted.connect(_su_punto_testo.bind(campo, comp, intero_c, sb2))
				riga_h.add_child(sb2)
				vb.add_child(riga_h)
				campi_spin[comp] = sb2
				interi[comp] = intero_c
			return {"spec": "punto", "nodo": vb, "campi": campi_spin, "interi": interi}
	var le2 := LineEdit.new()
	le2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le2.text_submitted.connect(_su_testo_invio.bind(campo, le2))
	le2.focus_exited.connect(_su_testo_uscita.bind(campo, le2))
	return {"spec": "testo", "nodo": le2}

## Riduce la scritta dell'etichetta se non entra in 110 px (mai sotto 11); a 11 la manda a capo.
func _adatta_etichetta(l: Label) -> void:
	var f: Font = l.get_theme_font("font")
	var orig: int = l.get_theme_font_size("font_size")
	var fs := orig
	while fs > 11 and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > LARGHEZZA_ETICHETTA:
		fs -= 1
	var entra := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= LARGHEZZA_ETICHETTA
	if fs < orig:
		l.add_theme_font_size_override("font_size", fs)
	if not entra:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.clip_text = false

## Quadrato 16×16 vuoto col bordo grigio di 1 pixel, fatto una volta sola.
static func _icona_unchecked() -> ImageTexture:
	if _icona_casella == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var c := Color(0.62, 0.64, 0.68)
		for i in 16:
			img.set_pixel(i, 0, c)
			img.set_pixel(i, 15, c)
			img.set_pixel(0, i, c)
			img.set_pixel(15, i, c)
		_icona_casella = ImageTexture.create_from_image(img)
	return _icona_casella

func _nuovo_spin(intero: bool) -> SpinBox:
	var sb := SpinBox.new()
	sb.min_value = -1000000000.0
	sb.max_value = 1000000000.0
	sb.allow_greater = true
	sb.allow_lesser = true
	sb.step = 1.0 if intero else 0.001
	sb.rounded = intero
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sb

func _crea_scelta(campo: String, valori: Array, etichette: Array) -> Dictionary:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 2)
	var menu := OptionButton.new()
	menu.clip_text = true
	menu.fit_to_longest_item = false
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.get_popup().allow_search = true
	for i in valori.size():
		menu.add_item(str(etichette[i]))
	hb.add_child(menu)
	var riga: Dictionary = {"spec": "scelta", "nodo": hb, "menu": menu, "campo": campo,
		"valori": valori, "etichette": etichette, "mostrati": valori.duplicate()}
	menu.item_selected.connect(_su_scelta.bind(campo, riga))
	return riga

func _aggiorna_opzioni(riga: Dictionary, campo: String) -> void:
	if campo == "":
		return
	var nuove = _opzioni_elenco(campo)
	if nuove == null:
		return
	if nuove == riga["valori"]:
		return
	var menu: OptionButton = riga["menu"]
	menu.clear()
	for et in nuove:
		menu.add_item(str(et))
	riga["valori"] = nuove
	riga["etichette"] = nuove
	riga["mostrati"] = nuove.duplicate()

# ---------------------------------------------------------------- aggiornamento dei valori

func _mostra_valore(riga: Dictionary, v, diverso: bool) -> void:
	var nodo: Control = riga["nodo"]
	nodo.set_meta("diverso", diverso)
	match str(riga["spec"]):
		"bool":
			var cb: CheckBox = nodo
			if diverso:
				cb.set_pressed_no_signal(false)
				cb.text = "—"
			else:
				cb.set_pressed_no_signal(bool(v) if v != null else false)
				cb.text = ""
		"numero":
			var sb: SpinBox = nodo
			if diverso:
				sb.set_value_no_signal(0.0)
				sb.get_line_edit().text = "—"
			else:
				var n := float(v) if (v is int or v is float) else 0.0
				sb.set_value_no_signal(n)
				if sb.get_line_edit().text == "—":
					sb.get_line_edit().text = str(int(roundf(n))) if bool(riga.get("intero", false)) else String.num(n, 3)
		"testo":
			var le: LineEdit = nodo
			var t := "—" if diverso else (str(v) if v != null else "")
			if le.text != t:
				le.text = t
			le.set_meta("mostrato", t)
		"colore":
			var cp: ColorPickerButton = nodo
			if diverso:
				cp.tooltip_text = "—"
				cp.text = "—"
			else:
				cp.tooltip_text = ""
				cp.text = ""
				cp.color = _da_bbggrr(int(v) if (v is int or v is float) else 0)
		"punto":
			var d: Dictionary = v if v is Dictionary else {}
			var campi_spin: Dictionary = riga["campi"]
			for comp in campi_spin:
				var sb2: SpinBox = campi_spin[comp]
				sb2.set_meta("diverso", diverso)
				if diverso:
					sb2.set_value_no_signal(0.0)
					sb2.get_line_edit().text = "—"
				else:
					var cv = d.get(comp, 0)
					var cn := float(cv) if (cv is int or cv is float) else 0.0
					sb2.set_value_no_signal(cn)
					if sb2.get_line_edit().text == "—":
						sb2.get_line_edit().text = str(int(roundf(cn))) if bool(riga["interi"].get(comp, false)) else String.num(cn, 3)
		"scelta":
			var menu: OptionButton = riga["menu"]
			_aggiorna_opzioni(riga, str(riga.get("campo", "")))
			if diverso:
				menu.select(-1)
				menu.text = "—"
			else:
				var idx := (riga["valori"] as Array).find(v)
				if idx >= 0:
					menu.select(idx)
				else:
					menu.select(-1)
					menu.text = str(v) if v != null else ""

# ---------------------------------------------------------------- modifiche al documento

func _applica(campo: String, valore) -> void:
	if _in_aggiornamento or documento == null:
		return
	var nomi := _nomi_scelti()
	if nomi.is_empty():
		documento.imposta_tavola(campo, valore)
	else:
		documento.imposta(nomi, campo, valore)

func _su_bool(attivo: bool, campo: String) -> void:
	if _in_aggiornamento:
		return
	_applica(campo, attivo)

func _su_numero(v: float, campo: String, intero: bool) -> void:
	if _in_aggiornamento:
		return
	_applica(campo, int(roundf(v)) if intero else float(v))

func _su_punto(v: float, campo: String, comp: String, intero: bool) -> void:
	if _in_aggiornamento:
		return
	_applica(campo + "." + comp, int(roundf(v)) if intero else float(v))

func _su_testo_invio(_t: String, campo: String, le: LineEdit) -> void:
	_su_testo_da_campo(campo, le)

func _su_testo_uscita(campo: String, le: LineEdit) -> void:
	_su_testo_da_campo(campo, le)

func _su_testo_da_campo(campo: String, le: LineEdit) -> void:
	if _in_aggiornamento or documento == null:
		return
	var t := le.text
	if t == "—":
		return
	if not bool(le.get_meta("diverso", false)) and t == str(le.get_meta("mostrato", "")):
		return
	_applica(campo, t)

func _su_numero_testo(testo: String, campo: String, intero: bool, sb: SpinBox) -> void:
	if _in_aggiornamento or documento == null:
		return
	if not bool(sb.get_meta("diverso", false)):
		return
	var t := testo.strip_edges().replace(",", ".")
	if not t.is_valid_float():
		return
	var v := float(t)
	_applica(campo, int(roundf(v)) if intero else v)

func _su_punto_testo(testo: String, campo: String, comp: String, intero: bool, sb: SpinBox) -> void:
	if _in_aggiornamento or documento == null:
		return
	if not bool(sb.get_meta("diverso", false)):
		return
	var t := testo.strip_edges().replace(",", ".")
	if not t.is_valid_float():
		return
	var v := float(t)
	_applica(campo + "." + comp, int(roundf(v)) if intero else v)

func _inizia_colore() -> void:
	if documento != null:
		documento.inizia_gruppo()

func _fine_colore() -> void:
	if documento != null:
		documento.fine_gruppo()

func _su_colore(c: Color, campo: String) -> void:
	if _in_aggiornamento:
		return
	_applica(campo, _a_bbggrr(c))

func _su_scelta(idx: int, campo: String, riga: Dictionary) -> void:
	if _in_aggiornamento or idx < 0:
		return
	var mostrati: Array = riga["mostrati"]
	if idx >= mostrati.size():
		return
	_applica(campo, mostrati[idx])

func _su_rinomina_invio(_t: String, le: LineEdit) -> void:
	_rinomina_da(le)

func _su_rinomina_uscita(le: LineEdit) -> void:
	_rinomina_da(le)

func _rinomina_da(le: LineEdit) -> void:
	if _in_aggiornamento or documento == null:
		return
	var nomi := _nomi_scelti()
	if nomi.size() != 1:
		return
	var vecchio := str(nomi[0])
	var nuovo := le.text.strip_edges()
	if nuovo == "" or nuovo == vecchio:
		le.text = vecchio
		return
	var esito: String = documento.rinomina(vecchio, nuovo)
	if esito != "":
		le.tooltip_text = esito
		le.text = vecchio

static func _da_bbggrr(v: int) -> Color:
	return Color(float(v & 255) / 255.0, float((v >> 8) & 255) / 255.0, float((v >> 16) & 255) / 255.0)

static func _a_bbggrr(c: Color) -> int:
	return (int(roundf(c.b * 255.0)) << 16) | (int(roundf(c.g * 255.0)) << 8) | int(roundf(c.r * 255.0))
