# SPDX-License-Identifier: GPL-3.0-or-later
## MP18a: una finestra con le schede di materiali, immagini e suoni.
## Elenco con ricerca a sinistra, dettagli a destra; l'anteprima si rifà solo quando cambia un valore.
@tool
class_name GestoriPro
extends Window

const SchedaGioco := preload("res://addons/themelooh_pinball_studio/editor_pro/scheda_gioco_pro.gd")
const SchedaLicenze := preload("res://addons/themelooh_pinball_studio/editor_pro/scheda_licenze_pro.gd")

const CAMPI_MATERIALE := [
	{"chiave": "type", "nome": "Metallo", "tipo": "booleano", "vero": 1, "falso": 0},
	{"chiave": "roughness", "nome": "Lucidità", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001, "inverso": true},
	{"chiave": "is_opacity_active", "nome": "Trasparenza attiva", "tipo": "booleano", "vero": true, "falso": false},
	{"chiave": "opacity", "nome": "Opacità", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001},
	{"chiave": "base_color", "nome": "Colore di base", "tipo": "colore"},
	{"chiave": "glossy_color", "nome": "Colore del riflesso", "tipo": "colore"},
	{"chiave": "clearcoat_color", "nome": "Colore della vernice", "tipo": "colore"},
	{"chiave": "edge", "nome": "Bordo", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001},
	{"chiave": "edge_alpha", "nome": "Opacità del bordo", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001},
	{"chiave": "thickness", "nome": "Spessore", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001},
	{"chiave": "elasticity", "nome": "Elasticità", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001},
	{"chiave": "elasticity_falloff", "nome": "Calo dell'elasticità", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001},
	{"chiave": "friction", "nome": "Attrito", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001},
	{"chiave": "scatter_angle", "nome": "Dispersione", "tipo": "numero", "min": 0.0, "max": 90.0, "step": 1.0, "suffisso": "°"},
	{"chiave": "wrap_lighting", "nome": "Luce avvolgente", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001},
	{"chiave": "glossy_image_lerp", "nome": "Immagine del riflesso", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001},
	{"chiave": "refraction_tint", "nome": "Tinta di rifrazione", "tipo": "colore"},
]

const CAMPI_IMMAGINE := [
	{"chiave": "alpha_test", "nome": "Prova trasparenza", "tipo": "numero", "min": 0.0, "max": 1.0, "step": 0.001},
	{"chiave": "opaque", "nome": "Opaca", "tipo": "booleano", "vero": true, "falso": false},
]

const CAMPI_SUONO := [
	{"chiave": "volume_offset", "nome": "Volume", "tipo": "numero", "min": -100.0, "max": 100.0, "step": 1.0, "suffisso": "%"},
	{"chiave": "left_right_offset", "nome": "Bilanciamento", "tipo": "numero", "min": -100.0, "max": 100.0, "step": 1.0, "suffisso": "%"},
	{"chiave": "rear_front_offset", "nome": "Davanti/dietro", "tipo": "numero", "min": -100.0, "max": 100.0, "step": 1.0, "suffisso": "%"},
	{"chiave": "output_target", "nome": "Uscita", "tipo": "scelta", "voci": [["Playfield", "playfield"], ["Backglass", "backglass"]]},
]

const TIPI := [["materiale", "Materiali"], ["immagine", "Immagini"], ["suono", "Suoni"]]

var documento = null
var schede: Dictionary = {}        # tipo → Scheda
var collezioni_scheda = null       # SchedaCollezioniPro (non è una Scheda)
var script_scheda = null           # SchedaScriptPro (non è una Scheda)
var gioco_scheda = null            # SchedaGiocoPro (non è una Scheda)
var licenze_scheda = null          # SchedaLicenzePro
var _tabs: TabContainer = null
var _radice: VBoxContainer = null
var _collegato := false
var rinnovi: int = 0

func _ready() -> void:
	title = "Materiali, immagini e suoni"
	close_requested.connect(chiudi)

func _campi_di(tipo: String) -> Array:
	match tipo:
		"materiale": return CAMPI_MATERIALE
		"immagine": return CAMPI_IMMAGINE
		"suono": return CAMPI_SUONO
	return []

func _costruisci() -> void:
	_radice = VBoxContainer.new()
	_radice.name = "Radice"
	_radice.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radice.add_theme_constant_override("separation", 4)
	add_child(_radice)
	_tabs = TabContainer.new()
	_tabs.name = "Schede"
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_radice.add_child(_tabs)
	for d in TIPI:
		var s := Scheda.new()
		s.tipo = str(d[0])
		s.doc = documento
		s.gestore = self
		s.campi = _campi_di(s.tipo)
		s.costruisci()
		schede[s.tipo] = s
		_aggiungi_scheda(str(d[1]), s)
	var cs := SchedaCollezioniPro.new()
	cs.name = "Collezioni"
	cs.doc = documento
	cs.costruisci()
	collezioni_scheda = cs
	_aggiungi_scheda("Collezioni", cs)
	var ss := SchedaScriptPro.new()
	ss.name = "Script"
	script_scheda = ss
	_aggiungi_scheda("Script", ss)
	var gs := SchedaGioco.new()
	gs.name = "Gioco"
	gioco_scheda = gs
	_aggiungi_scheda("Gioco", gs)
	var ls := SchedaLicenze.new()
	ls.name = "Licenze"
	licenze_scheda = ls
	_aggiungi_scheda("Licenze", ls)
	_tabs.tab_changed.connect(_su_cambio_scheda)

## Cambiando scheda si consegna lo script scritto finora.
func _su_cambio_scheda(_i: int) -> void:
	if script_scheda != null and is_instance_valid(script_scheda) \
			and _tabs.get_current_tab_control() != script_scheda:
		script_scheda.consegna()
	if gioco_scheda != null and is_instance_valid(gioco_scheda) \
			and _tabs.get_current_tab_control() != gioco_scheda:
		gioco_scheda.consegna()
	if licenze_scheda != null and is_instance_valid(licenze_scheda) \
			and _tabs.get_current_tab_control() != licenze_scheda:
		licenze_scheda.consegna()
	if licenze_scheda != null and is_instance_valid(licenze_scheda) \
			and _tabs.get_current_tab_control() == licenze_scheda:
		licenze_scheda.aggiorna()

## Aggiunge una scheda alla finestra e ne rende l'indice.
func _aggiungi_scheda(nome: String, controllo: Control) -> int:
	_tabs.add_child(controllo)
	var i := _tabs.get_tab_count() - 1
	_tabs.set_tab_title(i, nome)
	return i

func apri(doc, tipo := "materiale") -> void:
	documento = doc
	if _radice == null:
		_costruisci()
	if not _collegato and documento != null:
		_collegato = true
		documento.risorse_cambiate.connect(_su_risorse_cambiate)
		documento.cambiato.connect(_su_cambiato)
	for t in schede:
		var s = schede[t]
		s.doc = documento
		s.aggiorna_lista()
		if s.sel != "" and s.ha_risorsa(s.sel):
			s.scegli(s.sel)
		else:
			s.sel = ""
			s.carica_campi()
	if collezioni_scheda != null:
		collezioni_scheda.doc = documento
		collezioni_scheda.aggiorna()
	if script_scheda != null and is_instance_valid(script_scheda):
		script_scheda.imposta_documento(documento)
	if gioco_scheda != null and is_instance_valid(gioco_scheda):
		gioco_scheda.imposta_documento(documento)
	if licenze_scheda != null and is_instance_valid(licenze_scheda):
		licenze_scheda.imposta_documento(documento)
	if schede.has(tipo):
		_tabs.current_tab = (schede[tipo] as Scheda).get_index()
	elif tipo == "collezione" and collezioni_scheda != null:
		_tabs.current_tab = collezioni_scheda.get_index()
	elif tipo == "script" and script_scheda != null:
		_tabs.current_tab = script_scheda.get_index()
	elif tipo == "gioco" and gioco_scheda != null:
		_tabs.current_tab = gioco_scheda.get_index()
	elif tipo == "licenza" and licenze_scheda != null:
		_tabs.current_tab = licenze_scheda.get_index()
	visible = true
	popup_centered(Vector2i(940, 600))

## Chiude la finestra: ferma i suoni e libera le anteprime.
func chiudi() -> void:
	if script_scheda != null and is_instance_valid(script_scheda):
		script_scheda.consegna()
	if gioco_scheda != null and is_instance_valid(gioco_scheda):
		gioco_scheda.consegna()
	if licenze_scheda != null and is_instance_valid(licenze_scheda):
		licenze_scheda.consegna()
	for t in schede:
		var s = schede[t]
		if s != null and is_instance_valid(s):
			s.svuota()
	visible = false

func anteprime_attive() -> int:
	var n := 0
	for t in schede:
		var s = schede[t]
		if s != null and is_instance_valid(s) and s.anteprima != null and s.anteprima.occupata():
			n += 1
	return n

func suoni_attivi() -> int:
	var n := 0
	for t in schede:
		var s = schede[t]
		if s != null and is_instance_valid(s) and s.suonando():
			n += 1
	return n

func _su_risorse_cambiate(tipo: String) -> void:
	_rinnovare(tipo)

func _su_cambiato(_nomi: Array) -> void:
	if not visible:
		return
	for t in schede:
		var s = schede[t]
		if s != null and is_instance_valid(s):
			s.aggiorna_usato_da()

func _rinnovare(tipo := "") -> void:
	if not visible or documento == null:
		return
	rinnovi += 1
	for t in schede:
		if tipo != "" and t != tipo:
			continue
		var s = schede[t]
		if s == null or not is_instance_valid(s):
			continue
		var era: String = s.sel
		s.aggiorna_lista()
		if era != "" and not s.ha_risorsa(era):
			s.sel = ""
			s.svuota_anteprima()
			s.aggiorna_lista()
		s.carica_campi()
		if s.sel != "":
			s.aggiorna_anteprima()
		s.aggiorna_usato_da()
	if collezioni_scheda != null and is_instance_valid(collezioni_scheda) and (tipo == "" or tipo == "collezione"):
		collezioni_scheda.aggiorna()

# ---------------------------------------------------------------- scheda

class Scheda extends HBoxContainer:
	const Ant := preload("res://addons/themelooh_pinball_studio/editor_pro/anteprima_pro.gd")

	var tipo := ""
	var doc = null
	var gestore = null
	var campi: Array = []
	var nomi: Array = []
	var sel := ""
	var filtro: LineEdit = null
	var lista: ItemList = null
	var dettagli: VBoxContainer = null
	var anteprima = null
	var misure: Label = null
	var usato_da: Label = null
	var player: AudioStreamPlayer = null
	var _timer_usi: Timer = null
	var btns: Dictionary = {}
	var controlli: Dictionary = {}
	var conferma: ConfirmationDialog = null
	var in_riproduzione := false
	var _campi_pronti := false
	var _aggiornando := false
	var _cache_tex: Dictionary = {}

	func costruisci() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_theme_constant_override("separation", 6)
		var sinistra := VBoxContainer.new()
		sinistra.custom_minimum_size = Vector2(230, 0)
		sinistra.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(sinistra)
		filtro = LineEdit.new()
		filtro.name = "filtro"
		filtro.placeholder_text = "Cerca…"
		filtro.text_changed.connect(func(_t: String): aggiorna_lista())
		sinistra.add_child(filtro)
		lista = ItemList.new()
		lista.name = "lista"
		lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lista.item_selected.connect(func(i: int):
			if i >= 0 and i < nomi.size():
				scegli(nomi[i]))
		sinistra.add_child(lista)
		var destra := VBoxContainer.new()
		destra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		destra.size_flags_vertical = Control.SIZE_EXPAND_FILL
		destra.add_theme_constant_override("separation", 6)
		add_child(destra)
		if tipo == "materiale" or tipo == "immagine":
			anteprima = Ant.new()
			anteprima.name = "anteprima"
			destra.add_child(anteprima)
		if tipo == "suono":
			player = AudioStreamPlayer.new()
			player.name = "Player"
			add_child(player)
		var scorri := ScrollContainer.new()
		scorri.name = "scorri"
		scorri.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scorri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		destra.add_child(scorri)
		dettagli = VBoxContainer.new()
		dettagli.name = "dettagli"
		dettagli.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scorri.add_child(dettagli)
		usato_da = Label.new()
		usato_da.name = "usato_da"
		usato_da.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		destra.add_child(usato_da)
		_timer_usi = Timer.new()
		_timer_usi.one_shot = true
		_timer_usi.wait_time = 0.2
		_timer_usi.timeout.connect(_calcola_usato_da)
		add_child(_timer_usi)
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 4)
		_pulsante(riga, "Aggiungi", premi_aggiungi)
		_pulsante(riga, "Duplica", premi_duplica)
		_pulsante(riga, "Rinomina", premi_rinomina)
		_pulsante(riga, "Togli", premi_togli)
		if tipo == "suono":
			_pulsante(riga, "Ascolta", premi_ascolta)
			_pulsante(riga, "Ferma", premi_ferma)
		if tipo == "immagine" or tipo == "suono":
			_pulsante(riga, "Sostituisci file…", premi_sostituisci)
		destra.add_child(riga)
		aggiorna_lista()

	func _pulsante(dove: Control, testo: String, cb: Callable) -> Button:
		var b := Button.new()
		b.name = "btn_" + testo.to_lower().replace(" ", "_").replace("…", "")
		b.text = testo
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(cb)
		dove.add_child(b)
		btns[testo] = b
		return b

	# --- elenco

	func tutti_i_nomi() -> Array:
		var out: Array = []
		if doc == null:
			return out
		match tipo:
			"materiale":
				out = doc.ordine_materiali.duplicate()
				for n in doc.materiali:
					if not out.has(str(n)):
						out.append(str(n))
			"immagine":
				out = doc.immagini.keys()
				out.sort()
			"suono":
				out = doc.suoni.keys()
				out.sort()
		return out

	func ha_risorsa(nome: String) -> bool:
		if doc == null or nome == "":
			return false
		match tipo:
			"materiale": return doc.materiali.has(nome)
			"immagine": return doc.immagini.has(nome)
			"suono": return doc.suoni.has(nome)
		return false

	func aggiorna_lista() -> void:
		if lista == null:
			return
		var f := ""
		if filtro != null:
			f = filtro.text.strip_edges().to_lower()
		nomi.clear()
		for n in tutti_i_nomi():
			if f == "" or str(n).to_lower().contains(f):
				nomi.append(str(n))
		lista.clear()
		var scelto := -1
		for i in nomi.size():
			lista.add_item(nomi[i])
			if nomi[i] == sel:
				scelto = i
		if scelto >= 0:
			lista.select(scelto)
		elif sel != "" and not nomi.has(sel):
			sel = ""

	func scegli(nome: String) -> void:
		if not ha_risorsa(nome):
			return
		sel = nome
		if not _campi_pronti:
			costruisci_campi()
		carica_campi()
		aggiorna_anteprima()
		aggiorna_usato_da()

	# --- campi

	func costruisci_campi() -> void:
		controlli.clear()
		for c in dettagli.get_children():
			dettagli.remove_child(c)
			c.queue_free()
		misure = null
		if tipo == "immagine":
			misure = Label.new()
			misure.name = "misura"
			dettagli.add_child(misure)
		var griglia := GridContainer.new()
		griglia.name = "griglia"
		griglia.columns = 2
		dettagli.add_child(griglia)
		for spec in campi:
			var l := Label.new()
			l.text = str(spec.get("nome", spec["chiave"]))
			griglia.add_child(l)
			var ctl := _nuovo_controllo(spec)
			ctl.name = "campo_" + str(spec["chiave"])
			griglia.add_child(ctl)
			controlli[str(spec["chiave"])] = ctl
		_campi_pronti = true

	func _predefinito(spec: Dictionary):
		match str(spec["tipo"]):
			"numero": return float(spec.get("min", 0.0))
			"booleano": return spec.get("falso", false)
			"colore": return 0xFFFFFF
			"scelta":
				var voci: Array = spec.get("voci", [])
				return voci[0][1] if voci.size() > 0 else ""
		return null

	func _nuovo_controllo(spec: Dictionary) -> Control:
		var ch := str(spec["chiave"])
		match str(spec["tipo"]):
			"numero":
				var sp := SpinBox.new()
				sp.min_value = float(spec.get("min", 0.0))
				sp.max_value = float(spec.get("max", 1.0))
				sp.step = float(spec.get("step", 0.01))
				sp.allow_greater = true
				sp.allow_lesser = true
				sp.suffix = str(spec.get("suffisso", ""))
				var st := float(spec.get("step", 0.01))
				sp.value_changed.connect(func(v: float): _scrivi(ch, snappedf(v, st)))
				return sp
			"booleano":
				var cb := CheckBox.new()
				var ic := ProprietaPro._icona_unchecked()
				cb.add_theme_icon_override("unchecked", ic)
				cb.add_theme_icon_override("unchecked_disabled", ic)
				var vero = spec.get("vero", true)
				var falso = spec.get("falso", false)
				cb.toggled.connect(func(on: bool): _scrivi(ch, vero if on else falso))
				return cb
			"colore":
				var cp := ColorPickerButton.new()
				cp.edit_alpha = false
				cp.color_changed.connect(func(col: Color): _scrivi(ch, _in_intero(col)))
				cp.pressed.connect(func():
					if doc != null:
						doc.inizia_gruppo())
				cp.popup_closed.connect(func():
					if doc != null:
						doc.fine_gruppo())
				return cp
			"scelta":
				var ob := OptionButton.new()
				var voci: Array = spec.get("voci", [])
				for v in voci:
					ob.add_item(str(v[0]))
				ob.item_selected.connect(func(i: int):
					if i >= 0 and i < voci.size():
						_scrivi(ch, voci[i][1]))
				return ob
		return Label.new()

	func _entry(nome: String) -> Dictionary:
		if doc == null or nome == "":
			return {}
		match tipo:
			"materiale": return doc.materiali.get(nome, {})
			"immagine": return doc.immagini.get(nome, {})
			"suono": return doc.suoni.get(nome, {})
		return {}

	func _leggi(chiave: String, predef = null):
		var e := _entry(sel)
		if tipo == "materiale":
			if e.has(chiave):
				return e[chiave]
			return predef
		var j: Dictionary = e.get("json", {})
		if j.has(chiave):
			return j[chiave]
		return predef

	func _spec(chiave: String) -> Dictionary:
		for spec in campi:
			if str(spec["chiave"]) == chiave:
				return spec
		return {}

	func _valore_campo(spec: Dictionary):
		var v = _leggi(str(spec["chiave"]), _predefinito(spec))
		if bool(spec.get("inverso", false)):
			return 1.0 - float(v)
		return v

	func carica_campi() -> void:
		if not _campi_pronti or controlli.is_empty():
			return
		_aggiornando = true
		if sel != "":
			if misure != null:
				var j: Dictionary = _entry(sel).get("json", {})
				misure.text = "Misura: %d × %d" % [int(j.get("width", 0)), int(j.get("height", 0))]
			for spec in campi:
				var ctl = controlli.get(str(spec["chiave"]))
				if ctl == null:
					continue
				var v = _valore_campo(spec)
				match str(spec["tipo"]):
					"numero":
						(ctl as SpinBox).set_value_no_signal(snappedf(float(v), float(spec.get("step", 0.01))))
					"booleano":
						(ctl as CheckBox).set_pressed_no_signal(bool(v))
					"colore":
						(ctl as ColorPickerButton).color = _da_intero(int(v))
					"scelta":
						var ob := ctl as OptionButton
						var voci: Array = spec.get("voci", [])
						var idx := 0
						for i in voci.size():
							if str(voci[i][1]) == str(v):
								idx = i
						ob.select(idx)
		_aggiornando = false

	func _scrivi(chiave: String, valore) -> void:
		if _aggiornando or sel == "" or doc == null:
			return
		var spec := _spec(chiave)
		if spec.is_empty():
			return
		var prima = _leggi(chiave)
		var v = valore
		if bool(spec.get("inverso", false)):
			v = 1.0 - float(valore)
		if prima is int:
			v = int(round(float(v)))
		doc.imposta_risorsa(tipo, sel, chiave, v)

	static func _in_intero(col: Color) -> int:
		return ProprietaPro._a_bbggrr(col)

	static func _da_intero(v: int) -> Color:
		return ProprietaPro._da_bbggrr(v)

	# --- anteprima

	func percorso_file(nome: String) -> String:
		var e := _entry(nome)
		var src := str(e.get("src", ""))
		if src != "" and FileAccess.file_exists(src):
			return src
		var fv := str(e.get("file", ""))
		if fv == "" or doc == null:
			return ""
		var sotto := "images" if tipo == "immagine" else "sounds"
		var p: String = doc.origine().path_join(sotto).path_join(fv)
		if FileAccess.file_exists(p):
			return p
		return ""

	func _texture(percorso: String) -> Texture2D:
		if _cache_tex.has(percorso):
			return _cache_tex[percorso]
		var img := Image.new()
		if img.load(percorso) != OK:
			return null
		var t := ImageTexture.create_from_image(img)
		_cache_tex[percorso] = t
		return t

	func aggiorna_anteprima() -> void:
		if anteprima == null or sel == "":
			return
		if tipo == "materiale":
			anteprima.mostra_materiale(_entry(sel))
		elif tipo == "immagine":
			var p := percorso_file(sel)
			if p == "":
				anteprima.svuota()
			else:
				anteprima.mostra_immagine(_texture(p))

	func svuota_anteprima() -> void:
		if anteprima != null:
			anteprima.svuota()
		_cache_tex.clear()

	## «Usato da» si calcola fra 0,2 s: passando in fretta fra le righe non si spreca tempo.
	func aggiorna_usato_da() -> void:
		if usato_da == null:
			return
		if sel == "" or doc == null:
			if _timer_usi != null:
				_timer_usi.stop()
			usato_da.text = ""
			return
		usato_da.text = "Usato da: …"
		if _timer_usi != null:
			_timer_usi.start()

	func _calcola_usato_da() -> void:
		if usato_da == null or sel == "" or doc == null:
			return
		var usi: Array = doc.usi(tipo, sel)
		if usi.is_empty():
			usato_da.text = "Non usata da nessuno"
		else:
			var mostrati: Array = usi.slice(0, 8)
			var testo := ", ".join(mostrati)
			if usi.size() > mostrati.size():
				testo += "…"
			usato_da.text = "Usato da %d: %s" % [usi.size(), testo]

	# --- suono

	func _stream_da_file(percorso: String) -> AudioStream:
		match percorso.get_extension().to_lower():
			"wav": return AudioStreamWAV.load_from_file(percorso)
			"ogg": return AudioStreamOggVorbis.load_from_file(percorso)
			"mp3": return AudioStreamMP3.load_from_file(percorso)
		return null

	func suonando() -> bool:
		if player == null:
			return false
		return in_riproduzione or player.playing

	func premi_ascolta() -> void:
		if sel == "" or player == null:
			return
		var p := percorso_file(sel)
		if p == "":
			return
		var st := _stream_da_file(p)
		if st == null:
			return
		player.stream = st
		player.volume_db = linear_to_db(clampf(1.0 + float(_leggi("volume_offset", 0.0)) / 100.0, 0.0, 2.0))
		player.play()
		in_riproduzione = true

	func premi_ferma() -> void:
		in_riproduzione = false
		if player != null:
			player.stop()
			player.stream = null

	# --- pulsanti

	func premi_aggiungi() -> void:
		if doc == null:
			return
		if tipo == "materiale":
			var n: String = doc.aggiungi_risorsa("materiale", "Nuovo materiale")
			if n != "":
				sel = n
				aggiorna_lista()
				scegli(n)
			return
		var fd := FileDialog.new()
		fd.title = "Scegli un file" if tipo == "immagine" else "Scegli un suono"
		fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		fd.access = FileDialog.ACCESS_FILESYSTEM
		fd.filters = ["*.png, *.jpg, *.jpeg, *.webp ; Immagini"] if tipo == "immagine" else ["*.wav, *.ogg, *.mp3 ; Suoni"]
		fd.file_selected.connect(func(p: String):
			fd.queue_free()
			var n2: String = doc.aggiungi_risorsa(tipo, p.get_file().get_basename(), p)
			if n2 != "":
				sel = n2
				aggiorna_lista()
				scegli(n2))
		fd.canceled.connect(func(): fd.queue_free())
		add_child(fd)
		fd.popup_centered(Vector2i(800, 520))

	func premi_duplica() -> void:
		if sel == "" or doc == null:
			return
		var n: String = doc.duplica_risorsa(tipo, sel)
		if n != "":
			sel = n
			aggiorna_lista()
			scegli(n)

	func premi_rinomina() -> void:
		if sel == "" or doc == null:
			return
		_chiedi_testo("Rinomina", "Nuovo nome per «%s»:" % sel, sel, func(nuovo: String):
			if nuovo == "" or nuovo == sel:
				return
			var r: String = doc.rinomina_risorsa(tipo, sel, nuovo)
			if r == "":
				sel = nuovo
				aggiorna_lista()
				scegli(nuovo))

	func premi_togli() -> void:
		if sel == "" or doc == null:
			return
		var usi: Array = doc.usi(tipo, sel)
		if usi.is_empty():
			var n := sel
			sel = ""
			doc.togli_risorsa(tipo, n)
			return
		if conferma != null and is_instance_valid(conferma):
			conferma.queue_free()
		var nome := sel
		var elenco: Array = usi.slice(0, 6)
		var testo := "«%s» è usata da %d pezzi:\n%s" % [nome, usi.size(), ", ".join(elenco)]
		if usi.size() > elenco.size():
			testo += "…"
		testo += "\nToglierla lo stesso?"
		conferma = ConfirmationDialog.new()
		conferma.name = "conferma"
		conferma.title = "Togliere la risorsa?"
		conferma.dialog_text = testo
		conferma.ok_button_text = "Togli"
		conferma.cancel_button_text = "Annulla"
		conferma.confirmed.connect(func():
			sel = ""
			doc.togli_risorsa(tipo, nome)
			if conferma != null and is_instance_valid(conferma):
				conferma.queue_free())
		conferma.canceled.connect(func():
			if conferma != null and is_instance_valid(conferma):
				conferma.queue_free())
		add_child(conferma)
		conferma.popup_centered()

	func premi_sostituisci() -> void:
		if sel == "" or doc == null:
			return
		var fd := FileDialog.new()
		fd.title = "Sostituisci file"
		fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		fd.access = FileDialog.ACCESS_FILESYSTEM
		fd.filters = ["*.png, *.jpg, *.jpeg, *.webp ; Immagini"] if tipo == "immagine" else ["*.wav, *.ogg, *.mp3 ; Suoni"]
		fd.file_selected.connect(func(p: String):
			fd.queue_free()
			_cache_tex.clear()
			if doc.sostituisci_file(tipo, sel, p):
				carica_campi()
				aggiorna_anteprima())
		fd.canceled.connect(func(): fd.queue_free())
		add_child(fd)
		fd.popup_centered(Vector2i(800, 520))

	func _chiedi_testo(titolo: String, testo: String, iniziale: String, cb: Callable) -> void:
		var d := ConfirmationDialog.new()
		d.title = titolo
		d.dialog_text = testo
		d.ok_button_text = "OK"
		d.cancel_button_text = "Annulla"
		var box := VBoxContainer.new()
		var e := LineEdit.new()
		e.text = iniziale
		box.add_child(e)
		d.add_child(box)
		d.confirmed.connect(func():
			var v := e.text.strip_edges()
			d.queue_free()
			cb.call(v))
		d.canceled.connect(func(): d.queue_free())
		add_child(d)
		d.popup_centered()

	# --- pulizia

	func svuota() -> void:
		premi_ferma()
		if _timer_usi != null:
			_timer_usi.stop()
		svuota_anteprima()
		sel = ""
		_campi_pronti = false
		controlli.clear()
		misure = null
		if dettagli != null:
			for c in dettagli.get_children():
				dettagli.remove_child(c)
				c.queue_free()
		if usato_da != null:
			usato_da.text = ""
		if lista != null:
			lista.deselect_all()
		if conferma != null and is_instance_valid(conferma):
			conferma.queue_free()
			conferma = null
