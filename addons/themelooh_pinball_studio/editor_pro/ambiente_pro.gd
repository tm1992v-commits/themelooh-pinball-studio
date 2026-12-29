# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## MP13a: l'ambiente PRO — menu in alto, strumenti a sinistra, FoglioPro in mezzo, posti per elenco e proprietà,
## riga di stato in basso. Il pulsante «Modalità: PRO» e il segnale `torna_semplice` sono quelli di MP1.
class_name AmbientePro
extends Control

## Emesso dal pulsante «Modalità: PRO»: l'editor torna alla schermata SEMPLICE.
signal torna_semplice

## 1 VPU = 26.9875 / 50 mm
const VPU_MM := 26.9875 / 50.0
## Scarto dell'incolla, in VPU.
const SCARTO_INCOLLA := 20.0
## Il pack del tavolo nuovo.
const MODELLO := "res://addons/themelooh_pinball_studio/editor_pro/modello"
const Doc := preload("res://addons/themelooh_pinball_studio/editor_pro/documento_pro.gd")
const Elenco := preload("res://addons/themelooh_pinball_studio/editor_pro/elenco_pro.gd")

## [tipo VPX, nome del pulsante]
const STRUMENTI := [
	["surface", "Muro"], ["gate", "Cancello"], ["ramp", "Rampa"], ["flasher", "Flasher"],
	["flipper", "Paletta"], ["plunger", "Molla"], ["ball", "Pallina"], ["bumper", "Bumper"],
	["spinner", "Spinner"], ["timer", "Timer"], ["trigger", "Sensore"], ["light", "Luce"],
	["kicker", "Buca"], ["hittarget", "Bersaglio"], ["decal", "Decalcomania"], ["textbox", "Testo"],
	["dispreel", "Rullo"], ["lightseq", "Sequenza luci"], ["primitive", "Primitiva"], ["rubber", "Gomma"],
]

## [titolo, [[voce, scorciatoia, spunta], ...]]
const MENU := [
	["File", [
		["Nuovo", "", false], ["Apri…", "", false], ["Salva", "Ctrl+S", false],
		["Salva come…", "", false], ["Torna a Semplice", "", false]]],
	["Modifica", [
		["Annulla", "Ctrl+Z", false], ["Ripeti", "Ctrl+Y", false], ["Copia", "Ctrl+C", false],
		["Incolla", "Ctrl+V", false], ["Duplica", "Ctrl+D", false], ["Cancella", "Canc", false],
		["Blocca", "Ctrl+L", false], ["Seleziona tutto", "Ctrl+A", false], ["Trova…", "Ctrl+E", false],
		["Ruota…", "", false], ["Scala…", "", false], ["Specchia orizzontale", "", false],
		["Specchia verticale", "", false], ["Porta davanti", "", false], ["Porta dietro", "", false],
		["Importa modello 3D…", "", false]]],
	["Vista", [
		["Pieno", "", true], ["Contorni", "", true], ["Griglia", "", true],
		["Aggancia alla griglia", "", true], ["Passo della griglia…", "", false],
		["Inquadra tutto", "F", false], ["Fondale", "", true], ["Collisioni", "", true]]],
	["Tavolo", [
		["Cuoci", "", false], ["Gioca", "F5", false], ["Gioca con debug", "", false],
		["Controlla…", "F7", false],
		["Esporta per Linux…", "", false], ["Esporta progetto Godot…", "", false],
		["Suoni", "F2", false], ["Immagini", "F3", false], ["Materiali", "F4", false],
		["Collezioni", "F8", false], ["Script", "F9", false],
		["Menu, regole e crediti", "F10", false],
		["Licenze", "", false],
		["Proprietà del tavolo", "", false]]],
	["Aiuto", [["Guida", "F1", false]]],
]

var documento = null
var _finestra_controlla = null
var ponte: PontePro = null
var foglio: FoglioPro = null
var appunti: Array = []                    # [{nome, pezzo}], resta anche cambiando tavolo
var posto_elenco: VBoxContainer
var elenco: ElencoPro = null
var posto_proprieta: VBoxContainer
var proprieta: ProprietaPro = null
var riga_posizione: Label
var riga_scelta: Label
var riga_messaggi: Label
var pulsante_freccia: Button
var pulsanti_strumento: Dictionary = {}    # tipo VPX → Button
var _gruppo_strumenti: ButtonGroup
var _menu: Dictionary = {}                 # titolo → PopupMenu
var _voci: Dictionary = {}                 # titolo → {id: voce}
var _spunte: Dictionary = {}               # voce → [titolo, indice]
var gestori: GestoriPro = null             # finestra di materiali, immagini e suoni
var _domanda: ConfirmationDialog = null    # la domanda «Salva / Non salvare / Annulla» aperta
var _esci: Callable = func(): get_tree().quit()   # l'uscita vera; le prove la sostituiscono

func _ready() -> void:
	if not Engine.is_editor_hint():
		get_tree().auto_accept_quit = false
	documento = Doc.new()
	ponte = PontePro.new()
	ponte.name = "PontePro"
	add_child(ponte)
	ponte.stato.connect(_messaggio)
	ponte.finito.connect(_su_finito_ponte)
	_costruisci()
	documento.selezione_cambiata.connect(_su_selezione)
	documento.cambiato.connect(_su_cambiato)
	_nuovo()

func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	var albero := get_tree()
	if albero != null:
		albero.auto_accept_quit = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_chiudi_tps()

## Chiusura della finestra: se c'è già una domanda aperta non ne apre un'altra.
func _chiudi_tps() -> void:
	if _domanda != null and is_instance_valid(_domanda):
		return
	_con_modifiche(_esci)

# ---------------------------------------------------------------- ambiente

func _costruisci() -> void:
	var sfondo := ColorRect.new()
	sfondo.color = Color(0.13, 0.13, 0.15)
	sfondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sfondo)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 4)
	add_child(col)
	# --- barra in alto: pulsante di modalità e menu
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 4)
	col.add_child(barra)
	var b := Button.new()
	b.text = "Modalità: PRO"
	b.tooltip_text = "Torna alla modalità SEMPLICE"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(voce.bind("Torna a Semplice"))
	barra.add_child(b)
	var barra_menu := MenuBar.new()
	barra.add_child(barra_menu)
	for m in MENU:
		var titolo := str(m[0])
		var pm := PopupMenu.new()
		pm.name = titolo
		var voci: Dictionary = {}
		var elenco: Array = m[1]
		for i in elenco.size():
			var v: Array = elenco[i]
			var testo := str(v[0])
			if bool(v[2]):
				pm.add_check_item(testo, i)
				_spunte[testo] = [titolo, i]
			else:
				pm.add_item(testo, i)
			if str(v[1]) != "":
				pm.set_item_accelerator(i, _tasto_breve(str(v[1])))
			voci[i] = testo
		pm.id_pressed.connect(_su_voce_menu.bind(pm))
		barra_menu.add_child(pm)
		_menu[titolo] = pm
		_voci[titolo] = voci
	# --- corpo: a sinistra strumenti ed elenco, in mezzo il foglio, a destra le proprietà
	var corpo := HBoxContainer.new()
	corpo.add_theme_constant_override("separation", 4)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(corpo)
	var sinistra := VBoxContainer.new()
	sinistra.add_theme_constant_override("separation", 4)
	sinistra.custom_minimum_size = Vector2(250, 0)
	corpo.add_child(sinistra)
	_gruppo_strumenti = ButtonGroup.new()
	var freccia := Button.new()
	freccia.text = "Freccia"
	freccia.tooltip_text = "Scegli e sposta i pezzi"
	freccia.focus_mode = Control.FOCUS_NONE
	freccia.toggle_mode = true
	freccia.button_group = _gruppo_strumenti
	freccia.button_pressed = true
	freccia.pressed.connect(_strumento.bind(""))
	sinistra.add_child(freccia)
	pulsante_freccia = freccia
	var griglia := GridContainer.new()
	griglia.columns = 2
	griglia.add_theme_constant_override("h_separation", 4)
	griglia.add_theme_constant_override("v_separation", 4)
	sinistra.add_child(griglia)
	for st in STRUMENTI:
		var tb := Button.new()
		tb.text = str(st[1])
		tb.tooltip_text = str(st[0])
		tb.focus_mode = Control.FOCUS_NONE
		tb.toggle_mode = true
		tb.button_group = _gruppo_strumenti
		tb.pressed.connect(_strumento.bind(str(st[0])))
		griglia.add_child(tb)
		pulsanti_strumento[str(st[0])] = tb
	posto_elenco = VBoxContainer.new()
	posto_elenco.add_theme_constant_override("separation", 4)
	posto_elenco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	posto_elenco.custom_minimum_size = Vector2(250, 120)
	sinistra.add_child(posto_elenco)
	elenco = Elenco.new()
	elenco.name = "ElencoPro"
	posto_elenco.add_child(elenco)
	foglio = FoglioPro.new()
	foglio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foglio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corpo.add_child(foglio)
	foglio.posizione.connect(mostra_posizione)
	foglio.creato.connect(_su_creato)
	foglio.strumento_finito.connect(_su_strumento_finito)
	foglio.menu_richiesto.connect(_su_menu_richiesto)
	var destra := VBoxContainer.new()
	destra.add_theme_constant_override("separation", 4)
	destra.custom_minimum_size = Vector2(320, 0)
	corpo.add_child(destra)
	posto_proprieta = VBoxContainer.new()
	posto_proprieta.add_theme_constant_override("separation", 4)
	posto_proprieta.size_flags_vertical = Control.SIZE_EXPAND_FILL
	destra.add_child(posto_proprieta)
	proprieta = ProprietaPro.new()
	proprieta.name = "ProprietaPro"
	proprieta.size_flags_vertical = Control.SIZE_EXPAND_FILL
	posto_proprieta.add_child(proprieta)
	# --- riga di stato in basso: posizione, scelta, messaggi
	var stato := HBoxContainer.new()
	stato.add_theme_constant_override("separation", 4)
	col.add_child(stato)
	riga_posizione = Label.new()
	riga_posizione.text = "Posizione: —"
	riga_posizione.custom_minimum_size = Vector2(420, 0)
	stato.add_child(riga_posizione)
	riga_scelta = Label.new()
	riga_scelta.text = "Nessun pezzo scelto"
	riga_scelta.clip_text = true
	riga_scelta.custom_minimum_size = Vector2(320, 0)
	stato.add_child(riga_scelta)
	riga_messaggi = Label.new()
	riga_messaggi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga_messaggi.clip_text = true
	stato.add_child(riga_messaggi)
	_aggiorna_spunte()

func _tasto_breve(s: String) -> int:
	match s:
		"Ctrl+S": return KEY_MASK_CTRL | KEY_S
		"Ctrl+Z": return KEY_MASK_CTRL | KEY_Z
		"Ctrl+Y": return KEY_MASK_CTRL | KEY_Y
		"Ctrl+C": return KEY_MASK_CTRL | KEY_C
		"Ctrl+V": return KEY_MASK_CTRL | KEY_V
		"Ctrl+D": return KEY_MASK_CTRL | KEY_D
		"Ctrl+L": return KEY_MASK_CTRL | KEY_L
		"Ctrl+A": return KEY_MASK_CTRL | KEY_A
		"Ctrl+E": return KEY_MASK_CTRL | KEY_E
		"Canc": return KEY_DELETE
		"F": return KEY_F
		"F2": return KEY_F2
		"F3": return KEY_F3
		"F4": return KEY_F4
		"F5": return KEY_F5
		"F7": return KEY_F7
		"F8": return KEY_F8
		"F9": return KEY_F9
		"F10": return KEY_F10
		"F1": return KEY_F1
	if s != "":
		push_warning("tasto breve sconosciuto: " + s)
	return 0

func _su_voce_menu(id: int, pm: PopupMenu) -> void:
	var m: Dictionary = _voci.get(str(pm.name), {})
	var nome := str(m.get(id, ""))
	if nome != "":
		voce(nome)

## Le voci di tutti i menu, nell'ordine in cui compaiono.
func voci_menu() -> Array:
	var out: Array = []
	for m in MENU:
		for v in m[1]:
			out.append(str(v[0]))
	return out

func _e_spuntata(nome: String) -> bool:
	if foglio == null:
		return false
	match nome:
		"Pieno": return foglio.solido
		"Contorni": return not foglio.solido
		"Griglia": return foglio.griglia
		"Aggancia alla griglia": return foglio.aggancia_griglia
		"Fondale": return foglio.fondale
		"Collisioni": return foglio.collisioni
	return false

func _aggiorna_spunte() -> void:
	if foglio == null:
		return
	for nome in _spunte:
		var d: Array = _spunte[nome]
		var pm: PopupMenu = _menu.get(str(d[0]))
		if pm != null:
			pm.set_item_checked(int(d[1]), _e_spuntata(str(nome)))

func _messaggio(t: String) -> void:
	if riga_messaggi != null:
		riga_messaggi.text = t

func _aggiorna_pulsanti() -> void:
	var t: String = foglio.strumento if foglio != null else ""
	for k in pulsanti_strumento:
		(pulsanti_strumento[k] as Button).set_pressed_no_signal(str(k) == t)
	if pulsante_freccia != null:
		pulsante_freccia.set_pressed_no_signal(t == "")


func _su_strumento_finito() -> void:
	_strumento("")


func _strumento(tipo: String) -> void:
	if foglio == null:
		return
	foglio.strumento = tipo
	_aggiorna_pulsanti()
	if tipo == "":
		_messaggio("Freccia: scegli e sposta")
	else:
		_messaggio("Strumento: %s — clicca sul foglio" % _nome_tipo(tipo))

func _nome_tipo(tipo: String) -> String:
	for st in STRUMENTI:
		if str(st[0]) == tipo:
			return str(st[1])
	return tipo

# ---------------------------------------------------------------- riga di stato

## Mostra nella riga in basso una posizione del foglio: in VPU e in mm (1 VPU = 26.9875/50 mm).
func mostra_posizione(p: Vector2) -> void:
	if riga_posizione == null:
		return
	riga_posizione.text = "Posizione: x %s VPU = %s mm, y %s VPU = %s mm" % [
		_vpu(p.x), _mm(p.x), _vpu(p.y), _mm(p.y)]

func _vpu(v: float) -> String:
	if absf(v - roundf(v)) < 0.0005:
		return "%d" % int(roundf(v))
	return ("%.2f" % v).replace(".", ",")

func _mm(v: float) -> String:
	return ("%.3f" % (v * VPU_MM)).replace(".", ",")

func _su_selezione() -> void:
	if riga_scelta == null or documento == null:
		return
	var sel: Array = documento.selezione
	if sel.is_empty():
		riga_scelta.text = "Nessun pezzo scelto"
		return
	if sel.size() > 3:
		riga_scelta.text = "Scelti: %d pezzi" % sel.size()
		return
	var nomi: Array = []
	for n in sel:
		var nm := str(n)
		var pz: Dictionary = documento.pezzi.get(nm, {}) as Dictionary
		nomi.append("%s (%s)" % [nm, str(pz.get("$type", "?"))])
	riga_scelta.text = "Scelto: " + ", ".join(nomi)

func _su_cambiato(_nomi: Array) -> void:
	_aggiorna_spunte()
	_su_selezione()

func _su_creato(nome: String) -> void:
	if documento == null or not documento.pezzi.has(nome):
		return
	var pz: Dictionary = documento.pezzi[nome]
	var tipo := str(pz.get("$type", ""))
	# i pezzi del fondale (Testo, Rullo, sfondi) si vedono solo con la vista Fondale
	foglio.fondale = tipo == "textbox" or tipo == "dispreel" or bool(pz.get("desktop_backdrop", false))
	_aggiorna_spunte()
	_su_selezione()
	_aggiorna_pulsanti()
	_messaggio("Creato %s (%s)" % [nome, tipo])

# ---------------------------------------------------------------- menu

## Esegue la voce di menu indicata (col suo nome, es. «Nuovo», «Copia», «Inquadra tutto»).
func voce(nome: String) -> void:
	match nome:
		"Nuovo": _con_modifiche(_nuovo)
		"Apri…": _con_modifiche(_apri)
		"Salva": _salva()
		"Salva come…": _salva_come()
		"Torna a Semplice": torna_semplice.emit()
		"Annulla":
			consegna_script()
			if documento.annulla():
				_messaggio("Annullato")
		"Ripeti":
			consegna_script()
			if documento.ripeti():
				_messaggio("Ripetuto")
		"Copia": _copia()
		"Incolla": _incolla()
		"Duplica": _duplica()
		"Cancella": _cancella()
		"Blocca": _blocca()
		"Seleziona tutto":
			documento.seleziona(documento.ordine.duplicate())
			_messaggio("Scelti tutti i pezzi")
		"Trova…": _finestra_trova()
		"Ruota…": _finestra_ruota()
		"Scala…": _finestra_scala()
		"Specchia orizzontale": _specchia(true)
		"Specchia verticale": _specchia(false)
		"Porta davanti": _porta(true)
		"Porta dietro": _porta(false)
		"Importa modello 3D…": _importa_modello()
		"Pieno":
			foglio.solido = true
			_aggiorna_spunte()
		"Contorni":
			foglio.solido = false
			_aggiorna_spunte()
		"Griglia":
			foglio.griglia = not foglio.griglia
			_aggiorna_spunte()
		"Aggancia alla griglia":
			foglio.aggancia_griglia = not foglio.aggancia_griglia
			_aggiorna_spunte()
		"Passo della griglia…": _finestra_passo()
		"Inquadra tutto": foglio.inquadra_tutto()
		"Fondale":
			foglio.fondale = not foglio.fondale
			_aggiorna_spunte()
		"Collisioni":
			foglio.collisioni = not foglio.collisioni
			_aggiorna_spunte()
		"Cuoci": _cuoci()
		"Gioca": _gioca(false)
		"Gioca con debug": _gioca(true)
		"Controlla…": _controlla()
		"Esporta per Linux…": _esporta("linux")
		"Esporta progetto Godot…": _esporta("godot")
		"Suoni": _apri_gestori("suono")
		"Immagini": _apri_gestori("immagine")
		"Materiali": _apri_gestori("materiale")
		"Collezioni": _apri_gestori("collezione")
		"Script": _apri_gestori("script")
		"Menu, regole e crediti": _apri_gestori("gioco")
		"Licenze": _apri_gestori("licenza")
		"Proprietà del tavolo": _finestra_proprieta_tavolo()
		"Guida": _apri_guida()

## CP10d: apre (una volta sola) la finestra «Controlla il tavolo».
func _controlla() -> void:
	if documento == null:
		return
	consegna_script()
	if _finestra_controlla == null or not is_instance_valid(_finestra_controlla):
		_finestra_controlla = FinestraControllaPro.new()
		_finestra_controlla.scelto.connect(_su_controlla_scelto)
		add_child(_finestra_controlla)
	_finestra_controlla.apri(documento)

## Una voce scelta nella finestra: si seleziona e si centra il foglio.
## Nota: foglio_pro.gd non ha una funzione per centrare un punto nudo; inquadra(nomi)
## inquadra il rettangolo dei pezzi, che è il centro utile per la voce scelta.
func _su_controlla_scelto(nomi: Array, _pos: Vector2) -> void:
	if documento != null and not nomi.is_empty():
		documento.seleziona(nomi)
	if foglio != null and is_instance_valid(foglio) and not nomi.is_empty():
		foglio.inquadra(nomi)

func _apri_gestori(tipo: String) -> void:
	if documento == null:
		return
	if gestori == null or not is_instance_valid(gestori):
		gestori = GestoriPro.new()
		add_child(gestori)
	gestori.apri(documento, tipo)

## Consegna alla scheda Script ciò che l'utente ha scritto (se la scheda esiste).
func consegna_script() -> void:
	if gestori != null and is_instance_valid(gestori) and gestori.script_scheda != null \
			and is_instance_valid(gestori.script_scheda):
		gestori.script_scheda.consegna()

func _cuoci() -> void:
	consegna_script()
	ponte.prepara(documento)

func _gioca(debug: bool) -> void:
	consegna_script()
	ponte.gioca(documento, debug)

func _esporta(piattaforma: String) -> void:
	consegna_script()
	ponte.esporta(documento, piattaforma)

func _su_finito_ponte(r: Dictionary) -> void:
	_messaggio(("✔ " if bool(r.get("ok", false)) else "✖ ") + str(r.get("messaggio", "")))

# ---------------------------------------------------------------- documento

func _cartella_iniziale() -> String:
	if documento != null and documento.cartella != "":
		return documento.cartella
	return ProjectSettings.globalize_path("res://")

func _nuovo() -> void:
	if DirAccess.dir_exists_absolute(MODELLO) and FileAccess.file_exists(MODELLO.path_join("table.json")):
		var r: String = documento.nuovo(MODELLO)
		if r == "":
			_dopo_carica("Nuovo tavolo dal modello")
			return
		_messaggio("Nuovo: " + r)
	_tavolo_vuoto()
	_dopo_carica("Nuovo tavolo vuoto")

## Se manca il modello: tavolo senza pezzi coi valori `table` dei predefiniti VPX.
func _tavolo_vuoto() -> void:
	documento._azzera()
	var pre: Dictionary = documento._predefiniti()
	var tipi = pre.get("tipi", {})
	var t = (tipi as Dictionary).get("table", {}) if tipi is Dictionary else {}
	documento.tavola = (t as Dictionary).duplicate(true) if t is Dictionary else {}
	documento._fissa_basi()

func _dopo_carica(testo: String) -> void:
	foglio.fondale = false
	foglio.imposta_documento(documento)
	foglio.inquadra_tutto()
	if elenco != null:
		elenco.imposta_documento(documento)
	if proprieta != null:
		proprieta.imposta_documento(documento)
	_aggiorna_spunte()
	_su_selezione()
	_messaggio(testo)

## Apre un pack VPX nella cartella indicata e lo mostra nel foglio.
func apri_tavolo(dove: String) -> String:
	var r: String = documento.apri(dove)
	if r == "":
		_dopo_carica("Aperto: " + dove)
	else:
		_messaggio("Apri: " + r)
	return r

func _apri() -> void:
	var fd := _scegli_cartella("Apri un tavolo (cartella di un pack VPX)")
	fd.dir_selected.connect(func(p: String):
		fd.queue_free()
		apri_tavolo(p))

func _importa_modello() -> void:
	if documento == null:
		return
	var sel: Array = documento.selezione
	if sel.size() != 1:
		_messaggio("Scegli prima una Primitiva")
		return
	var nome := str(sel[0])
	if not documento.pezzi.has(nome) or str((documento.pezzi[nome] as Dictionary).get("$type", "")) != "primitive":
		_messaggio("Scegli prima una Primitiva")
		return
	var fd := FileDialog.new()
	fd.title = "Importa modello 3D"
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.obj, *.glb ; Modelli 3D"])
	fd.add_option("Misure del file OBJ", PackedStringArray(["Unità VPX", "Metri (Blender)"]), 0)
	fd.current_dir = _cartella_iniziale()
	fd.canceled.connect(func(): fd.queue_free())
	fd.file_selected.connect(func(p: String):
		var in_metri: bool = int(fd.get_selected_options().get("Misure del file OBJ", 0)) == 1
		fd.queue_free()
		var r: String = documento.importa_mesh(nome, p, in_metri)
		if r != "":
			_messaggio("Importa modello 3D: " + r)
		else:
			_messaggio("Modello importato in " + nome))
	add_child(fd)
	fd.popup_centered(Vector2i(900, 600))

func _scegli_cartella(titolo: String) -> FileDialog:
	var fd := FileDialog.new()
	fd.title = titolo
	fd.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.current_dir = _cartella_iniziale()
	fd.canceled.connect(func(): fd.queue_free())
	add_child(fd)
	fd.popup_centered(Vector2i(900, 600))
	return fd

func _salva(dopo := Callable()) -> void:
	consegna_script()
	if documento.cartella == "":
		_salva_come(dopo)
		return
	var r: String = documento.salva()
	if r != "":
		_messaggio("Salva: " + r)
		return
	_messaggio("Salvato: " + documento.cartella)
	if dopo.is_valid():
		dopo.call()

func _salva_come(dopo := Callable()) -> void:
	consegna_script()
	var fd := _scegli_cartella("Salva il tavolo in una cartella")
	fd.dir_selected.connect(func(p: String):
		fd.queue_free()
		var r: String = documento.salva(p)
		if r != "":
			_messaggio("Salva: " + r)
			return
		_messaggio("Salvato: " + documento.cartella)
		if dopo.is_valid():
			dopo.call())

func _con_modifiche(azione: Callable) -> void:
	consegna_script()
	if documento != null and documento.modificato:
		_chiedi_salva(azione)
		return
	azione.call()

func _chiedi_salva(azione: Callable) -> void:
	var d := ConfirmationDialog.new()
	d.title = "Modifiche non salvate"
	d.dialog_text = "Il tavolo ha modifiche non salvate."
	d.ok_button_text = "Salva"
	d.cancel_button_text = "Annulla"
	d.add_button("Non salvare", false, "scarta")
	_domanda = d
	d.tree_exiting.connect(func():
		if is_same(_domanda, d):
			_domanda = null)
	d.confirmed.connect(func():
		_domanda = null
		d.queue_free()
		_salva(azione))
	d.canceled.connect(func():
		_domanda = null
		d.queue_free())
	d.custom_action.connect(func(a: StringName):
		if str(a) == "scarta":
			_domanda = null
			d.queue_free()
			azione.call())
	add_child(d)
	d.popup_centered()

# ---------------------------------------------------------------- modifica

func _copia() -> void:
	appunti.clear()
	for n in documento.selezione:
		var nm := str(n)
		if documento.pezzi.has(nm):
			appunti.append({"nome": nm, "pezzo": (documento.pezzi[nm] as Dictionary).duplicate(true)})
	_messaggio("Copiati %d pezzi" % appunti.size())

## Incolla i pezzi degli appunti con nomi nuovi, spostati di 20 VPU, in un solo annulla.
func _incolla() -> void:
	if appunti.is_empty():
		_messaggio("Appunti vuoti")
		return
	var prima := {}
	var dopo := {}
	var nuovi: Array = []
	for a in appunti:
		if not (a is Dictionary) or not ((a as Dictionary).get("pezzo") is Dictionary):
			continue
		var vecchio := str((a as Dictionary).get("nome", "Part"))
		var base: String = documento._base_copia(vecchio)
		var nuovo := ""
		var i := 1
		while i < 1000000:
			var cand := "%s%03d" % [base, i]
			if not documento._nome_usato(cand, dopo):
				nuovo = cand
				break
			i += 1
		if nuovo == "":
			continue
		var copia: Dictionary = ((a as Dictionary)["pezzo"] as Dictionary).duplicate(true)
		for pt in documento._punti_pezzo(copia):
			pt["x"] = float(pt["x"]) + SCARTO_INCOLLA
			pt["y"] = float(pt["y"]) + SCARTO_INCOLLA
		prima[nuovo] = null
		dopo[nuovo] = copia
		documento._file_pezzi[nuovo] = EsportaVPX.sanifica_file(nuovo) + ".json"
		nuovi.append(nuovo)
	if dopo.is_empty():
		return
	documento._applica(prima, dopo)
	documento.seleziona(nuovi)
	_messaggio("Incollati %d pezzi (spostati di 20 VPU)" % nuovi.size())

func _duplica() -> void:
	if documento.selezione.is_empty():
		_messaggio("Nessun pezzo scelto")
		return
	var nuovi: Array = documento.duplica(documento.selezione, Vector2(SCARTO_INCOLLA, SCARTO_INCOLLA))
	if not nuovi.is_empty():
		documento.seleziona(nuovi)
		_messaggio("Duplicati %d pezzi" % nuovi.size())

func _cancella() -> void:
	if documento.selezione.is_empty():
		_messaggio("Nessun pezzo scelto")
		return
	documento.cancella(documento.selezione)
	_messaggio("Cancellati i pezzi scelti (i bloccati restano)")

func _blocca() -> void:
	if documento.selezione.is_empty():
		_messaggio("Nessun pezzo scelto")
		return
	var tutti := true
	for n in documento.selezione:
		var nm := str(n)
		if documento.pezzi.has(nm) and not bool((documento.pezzi[nm] as Dictionary).get("ui_locked", false)):
			tutti = false
	documento.imposta(documento.selezione.duplicate(), "ui_locked", not tutti)
	_messaggio("Sbloccati i pezzi scelti" if tutti else "Bloccati i pezzi scelti")

func _specchia(asse_x: bool) -> void:
	if documento.selezione.is_empty():
		_messaggio("Nessun pezzo scelto")
		return
	var sel: Array = documento.selezione.duplicate()
	documento.specchia(sel, asse_x, _centro(sel))
	_messaggio("Specchiati i pezzi scelti" if asse_x else "Specchiati in verticale")

func _porta(davanti: bool) -> void:
	var sel: Array = []
	for n in documento.selezione:
		if documento.pezzi.has(str(n)):
			sel.append(str(n))
	if sel.is_empty():
		_messaggio("Nessun pezzo scelto")
		return
	var prima: Array = documento.ordine.duplicate()
	var dopo: Array = []
	for n in prima:
		if not sel.has(str(n)):
			dopo.append(str(n))
	if davanti:
		for n in prima:
			if sel.has(str(n)):
				dopo.append(str(n))
	else:
		var testa: Array = []
		for n in prima:
			if sel.has(str(n)):
				testa.append(str(n))
		dopo = testa + dopo
	if dopo == prima:
		return
	var chiave := str(documento.SEGNO) + "ordine"
	documento._applica({chiave: prima}, {chiave: dopo})
	_messaggio("Portati davanti i pezzi scelti" if davanti else "Portati dietro i pezzi scelti")

func _centro(sel: Array) -> Vector2:
	var mn := Vector2.INF
	var mx := -Vector2.INF
	for n in sel:
		var nm := str(n)
		if not documento.pezzi.has(nm):
			continue
		for pt in documento._punti_pezzo(documento.pezzi[nm]):
			var p := Vector2(float(pt["x"]), float(pt["y"]))
			mn = mn.min(p)
			mx = mx.max(p)
	if mn == Vector2.INF:
		return Vector2.ZERO
	return (mn + mx) * 0.5

# ---------------------------------------------------------------- finestre

func _finestra(titolo: String, testo: String) -> ConfirmationDialog:
	var d := ConfirmationDialog.new()
	d.title = titolo
	d.dialog_text = testo
	d.ok_button_text = "OK"
	d.cancel_button_text = "Annulla"
	add_child(d)
	return d

func _finestra_trova() -> void:
	var d := _finestra("Trova", "Nome del pezzo da cercare:")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var e := LineEdit.new()
	e.placeholder_text = "nome"
	box.add_child(e)
	d.add_child(box)
	d.confirmed.connect(func():
		d.queue_free()
		var cercato := e.text.strip_edges().to_lower()
		if cercato == "":
			return
		for n in documento.ordine:
			if str(n).to_lower() == cercato:
				documento.seleziona([str(n)])
				_messaggio("Trovato: " + str(n))
				return
		for n in documento.ordine:
			if str(n).to_lower().contains(cercato):
				documento.seleziona([str(n)])
				_messaggio("Trovato: " + str(n))
				return
		_messaggio("Nessun pezzo chiamato «%s»" % e.text.strip_edges()))
	d.canceled.connect(func(): d.queue_free())
	d.popup_centered()

func _finestra_ruota() -> void:
	var d := _finestra("Ruota", "Gradi di rotazione:")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var sp := SpinBox.new()
	sp.min_value = -360.0
	sp.max_value = 360.0
	sp.step = 1.0
	sp.value = 90.0
	box.add_child(sp)
	d.add_child(box)
	d.confirmed.connect(func():
		d.queue_free()
		if documento.selezione.is_empty():
			_messaggio("Nessun pezzo scelto")
			return
		var sel: Array = documento.selezione.duplicate()
		documento.ruota(sel, sp.value, _centro(sel))
		_messaggio("Ruotati i pezzi scelti di %s gradi" % _vpu(sp.value)))
	d.canceled.connect(func(): d.queue_free())
	d.popup_centered()

func _finestra_scala() -> void:
	var d := _finestra("Scala", "Fattori di scala (orizzontale e verticale):")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var sx := SpinBox.new()
	sx.min_value = 0.01
	sx.max_value = 100.0
	sx.step = 0.01
	sx.value = 2.0
	box.add_child(sx)
	var sy := SpinBox.new()
	sy.min_value = 0.01
	sy.max_value = 100.0
	sy.step = 0.01
	sy.value = 2.0
	box.add_child(sy)
	d.add_child(box)
	d.confirmed.connect(func():
		d.queue_free()
		if documento.selezione.is_empty():
			_messaggio("Nessun pezzo scelto")
			return
		var sel: Array = documento.selezione.duplicate()
		documento.scala(sel, sx.value, sy.value, _centro(sel))
		_messaggio("Scalati i pezzi scelti"))
	d.canceled.connect(func(): d.queue_free())
	d.popup_centered()

func _finestra_passo() -> void:
	var d := _finestra("Passo della griglia", "Passo in VPU:")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var sp := SpinBox.new()
	sp.min_value = 1.0
	sp.max_value = 1000.0
	sp.step = 1.0
	sp.value = foglio.passo_griglia
	box.add_child(sp)
	d.add_child(box)
	d.confirmed.connect(func():
		d.queue_free()
		foglio.passo_griglia = sp.value
		_messaggio("Passo della griglia: %s VPU" % _vpu(sp.value)))
	d.canceled.connect(func(): d.queue_free())
	d.popup_centered()

func _finestra_proprieta_tavolo() -> void:
	var t: Dictionary = documento.tavola
	var righe := [
		"Nome: %s" % str(t.get("name", "")),
		"Autore: %s" % str(t.get("author", "")),
		"Misura: left %s, top %s, right %s, bottom %s" % [
			str(t.get("left", "")), str(t.get("top", "")), str(t.get("right", "")), str(t.get("bottom", ""))],
		"Pezzi: %d" % documento.pezzi.size(),
	]
	var d := _finestra("Proprietà del tavolo", "\n".join(righe))
	d.confirmed.connect(func(): d.queue_free())
	d.canceled.connect(func(): d.queue_free())
	d.popup_centered()

# ---------------------------------------------------------------- menu del foglio

func _su_menu_richiesto(nomi: Array, dove: Vector2) -> void:
	if nomi.is_empty():
		return
	var pm := PopupMenu.new()
	for i in nomi.size():
		pm.add_item(str(nomi[i]), i)
	pm.id_pressed.connect(func(id: int):
		foglio.menu_scegli(str(nomi[id])))
	pm.popup_hide.connect(func(): pm.queue_free())
	add_child(pm)
	pm.position = Vector2i(foglio.get_screen_position() + dove)
	pm.popup()


# ---------------------------------------------------------------- guida (CP13)

var _guida: GuidaEditor

## Apre la guida della modalità PRO; con un pezzo solo scelto cerca il nome italiano del suo tipo.
func _apri_guida() -> void:
	if _guida == null or not is_instance_valid(_guida):
		_guida = GuidaEditor.new()
		add_child(_guida)
	_guida.usa("res://addons/themelooh_pinball_studio/editor_pro/GUIDA_PRO.md", "❓ Guida della modalità PRO")
	var argomento := ""
	if documento != null and documento.selezione.size() == 1:
		var pz: Dictionary = documento.pezzi.get(str(documento.selezione[0]), {}) as Dictionary
		if not pz.is_empty():
			argomento = _nome_tipo(str(pz.get("$type", "")))
	_guida.apri(argomento)
	if argomento != "" and _guida._indice.item_count == 0:
		_guida.apri("")
