# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Vista del tavolo nel Pinball Editor 2D (v0.1, 23/11/2026): il tavolo dall'alto in millimetri veri.
## Mouse: clic = seleziona · trascina = sposta (anche i quadratini dei punti) · rotella = zoom · tasto destro o centrale
## trascinato = scorre · doppio clic su un muro selezionato = aggiunge un punto · clic destro su un quadratino = toglie
## il punto. Con un pezzo scelto nella libreria, il clic sul tavolo lo aggiunge (i muri: un clic per punto, Invio o
## doppio clic per finire, Esc per annullare).
## Il disegno qui è SOLO per costruire (lo strumento): il gioco usa la sua grafica, prerenderizzata col BAKE.
class_name VistaTavolo
extends Control
const LibreriaPezzi := preload("res://addons/themelooh_pinball_studio/grafica/libreria_pezzi.gd")

signal pezzo_cliccato(id: String)       # v0.21: ogni clic su un pezzo (anche già scelto): simulatore
signal selezione_cambiata(id: String)
signal posizione_mouse(mm: Vector2)
signal messaggio(testo: String)
signal punto_scelto(indice: int)
## tracciatore (v0.9.5): clic = punto di partenza, trascina = direzione e forza, rilascia = tiro
signal traccia_richiesta(da: Vector2, vel: Vector2)
var _traccia_da := Vector2(-1, -1)
## righello (v0.16): ultima misura fatta (da, a), resta sul tavolo finché non se ne fa un'altra o si cambia strumento
var righello_da := Vector2(-1, -1)
var righello_a := Vector2(-1, -1)
const TRACCIA_K := 6.0
var mostra_collisioni := false        # v0.19: guide delle collisioni (solo nell'editor, mai nel gioco)
const C_COLL := Color(0.2, 1.0, 0.95, 0.9)              # mm/s di forza per ogni mm trascinato

const PRIORITA := ["palette", "captive", "bumper", "torrette", "bersagli", "spinner", "cancelli", "buche", "elastici", "kickback", "sensori", "campi",
	"inserti", "fionde", "lame", "porte", "muri", "rampe", "nastri", "piani", "territori", "decorazioni"]
const C_SFONDO := Color(0.09, 0.09, 0.11)
const C_SEL := Color(1.0, 0.9, 0.2)

## E1 (19/12/2026): il disegno Play2D del tavolo dentro l'editor (PIANO_EDITOR_PLAY2D.md, passo E1). Stesse classi del
## gioco (grafica/play2d/), caricate per percorso come fa vista_2d.gd: Play2DVista = la traduzione di VUPIICS
## Play2D.cpp; Play2DDati = il lettore della cottura (play2d.json); Play2DFonteEditor = lo stato di riposo.
const Play2DDati := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_dati.gd")
const Play2DVista := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_vista.gd")
const Play2DFonteEditor := preload("res://addons/themelooh_pinball_studio/grafica/play2d/play2d_fonte_editor.gd")
## cotture già lette (Play2DDati costa: distanza.bin e trasparenza.bin sono milioni di byte): "cartella|modifica" -> dati
static var _p2d_dati_cache := {}
## Tolleranza (pixel della cottura) con cui si accetta che il tavolo sia visto piatto dall'alto: la stessa di
## ImportaCottura.importa (importa_cottura.gd:50) per i pezzi e le immagini cotte.
const P2D_SCARTO_ALTO := 2.0
const P2D_SCARTO_LARGHEZZA := 0.01

var progetto: ProgettoEditor
var scala := 0.7                       # pixel per mm
var origine := Vector2(40, 20)         # pixel dove sta lo 0,0 del tavolo
var griglia := true
var passo_griglia := 5.0               # mm (aggancio)
var aggancio := true
var mostra_problemi := true
var selezionato := ""                  # pezzo principale scelto (quello del pannello)
var selezionati: Array = []            # tutti i pezzi scelti (Maiusc+clic, rettangolo)
var _rett_da := Vector2(-1, -1)        # selezione a rettangolo (mm), -1 = nessuna
var _rett_aggiungi := false             # v0.32: Ctrl/Maiusc+rettangolo = AGGIUNGE alla scelta (non la sostituisce)
var _rett_fondo := ""                   # v0.32: rettangolo partito sopra l'immagine di fondo (clic corto = la sceglie)
var _centri0 := {}                     # id -> centro all'inizio del trascinamento di gruppo
## EA2: pezzi dello stesso elemento da immagine (stesso `elemento_id`) trascinati insieme al pezzo scelto:
## id -> centro all'inizio del trascinamento.
var _fratelli0 := {}
var _centro_pz0 := Vector2.ZERO
var da_inserire := ""                  # tipo di pezzo scelto nella libreria ("" = selezione)
## v0.29: strumento «varco nel muro» (da_inserire = "varco"): cosa mettere nel varco e quanto è largo (mm)
var varco_metti := "cancelli"
var varco_larghezza := 46.0
var varco_su := "muri"                  # "muri" oppure "piani" (bordo del piano rialzato)
## v0.30: incrocio scelto col clic sul suo segnalino ("" = nessuno)
var incrocio_scelto := ""
var _varco_mouse := Vector2(-9999, -9999)
var problemi: Array = []
var evidenziato := Vector2(-1, -1)     # problema scelto nell'elenco
var _muro_nuovo := PackedVector2Array()
var _muro_nuovo_curvi: Array = []
var punto := -1                        # punto di controllo scelto (muri): per Curvo / Fionda nel pannello
var _trascina := ""                    # "pezzo" | "punto" | "vista"
## v0.29: com'era l'immagine quando è iniziato il trascinamento di una sua maniglia (il cambio di misura o di
## rotazione si calcola rispetto a quel momento, così funziona anche con le maniglie riportate dentro lo schermo).
var _img_avvio := {}
## v0.29: com'era il PEZZO all'inizio del trascinamento di una sua maniglia (copia completa: a ogni movimento si riparte
## da lì, così ruotare e ingrandire non accumulano errori).
var _pz_avvio := {}
var _punto_trascinato := -1
var _ultimo_mm := Vector2.ZERO
var _inizio_trascina := Vector2.ZERO
var _mosso := false
var _font: Font

var _barra_disegno: PanelContainer
var _testo_disegno: Label
var _scorri_x: HScrollBar
var _scorri_y: VScrollBar
var _misura_prima := Vector2.ZERO
## E1: si sta disegnando il tavolo con Play2D (e perché no, se no): vedi _aggiorna_play2d().
var play2d := false                    # true = l'ultimo disegno del tavolo è quello di Play2D
var play2d_motivo := ""                 # perché NON si usa Play2D ("" = si usa, o il tavolo non è cotto / non ha la cottura)
var _p2d = null                         # Play2DVista (null = disegno di sempre)
var _p2d_dati = null                    # Play2DDati della cottura
var _p2d_fonte = null                   # Play2DFonteEditor (posa di riposo)
var _p2d_mappa := {}                    # millimetri del tavolo -> pixel della cottura: {asse_x, asse_y, origine}
var _p2d_firma := "@"                  # tavolo+cottura per cui è stato preparato Play2D (per non rifarlo a ogni fotogramma)
var _sotto: Node2D                      # strato SOTTO il disegno di VistaTavolo (fondo, piano del tavolo, Play2D)
var _p2d_fondo: ColorRect               # fondo dell'editor (C_SFONDO), sotto Play2D
var _p2d_piano: ColorRect               # rettangolo del tavolo, sotto Play2D
var _p2d_ritaglio: Control              # taglia Play2D sul rettangolo del tavolo: la fascia del tabellone resta fuori
## prova --e1_solo_play2d: si disegna SOLO Play2D (nessun pezzo, contorno o scritta dell'editor): serve a misurare
## quanto pesano i disegni dell'editor sopra la cottura
var solo_play2d := false

func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	_font = get_theme_default_font()
	_prepara_sotto()
	# ricostruito, cambiava larghezza e la vista si riadattava da capo. Ora si riadatta solo la prima volta; dopo il
	# punto del tavolo al centro resta al centro.
	resized.connect(_ridimensionata)
	_scorri_x = HScrollBar.new()
	_scorri_y = VScrollBar.new()
	for sb in [_scorri_x, _scorri_y]:
		sb.step = 0.0
		sb.mouse_default_cursor_shape = Control.CURSOR_ARROW
		add_child(sb)
	_scorri_x.anchor_left = 0.0
	_scorri_x.anchor_right = 1.0
	_scorri_x.anchor_top = 1.0
	_scorri_x.anchor_bottom = 1.0
	_scorri_x.offset_top = -14.0
	_scorri_x.offset_right = -14.0
	_scorri_y.anchor_left = 1.0
	_scorri_y.anchor_right = 1.0
	_scorri_y.anchor_top = 0.0
	_scorri_y.anchor_bottom = 1.0
	_scorri_y.offset_left = -14.0
	_scorri_y.offset_bottom = -14.0
	_scorri_x.value_changed.connect(func(v: float):
		origine.x = -v * scala
		queue_redraw())
	_scorri_y.value_changed.connect(func(v: float):
		origine.y = -v * scala
		queue_redraw())
	# per terminare»): pulsanti grandi Fine / Annulla e cosa fare
	_barra_disegno = PanelContainer.new()
	_barra_disegno.position = Vector2(12, 12)
	_barra_disegno.visible = false
	var stile := StyleBoxFlat.new()
	stile.bg_color = Color(0.1, 0.1, 0.14, 0.92)
	stile.border_color = Color(1, 0.9, 0.2)
	stile.set_border_width_all(2)
	stile.set_corner_radius_all(6)
	stile.set_content_margin_all(8)
	_barra_disegno.add_theme_stylebox_override("panel", stile)
	var col := VBoxContainer.new()
	_barra_disegno.add_child(col)
	_testo_disegno = Label.new()
	# v0.28.1: barra stretta e in colonna, così sta nello spazio vuoto a lato del tavolo
	_testo_disegno.autowrap_mode = TextServer.AUTOWRAP_WORD
	_testo_disegno.custom_minimum_size = Vector2(190, 0)
	col.add_child(_testo_disegno)
	var riga := VBoxContainer.new()
	col.add_child(riga)
	var fine := Button.new()
	fine.text = "  ✔  FINE  "
	fine.add_theme_font_size_override("font_size", 18)
	fine.add_theme_color_override("font_color", Color(0.5, 1.0, 0.5))
	fine.focus_mode = Control.FOCUS_NONE
	fine.tooltip_text = "Finisce il disegno (anche: clic destro, Invio, doppio clic)"
	fine.pressed.connect(finisci_muro)
	riga.add_child(fine)
	var no := Button.new()
	no.text = "  ✖  Annulla  "
	no.add_theme_font_size_override("font_size", 18)
	no.add_theme_color_override("font_color", Color(1.0, 0.55, 0.55))
	no.focus_mode = Control.FOCUS_NONE
	no.tooltip_text = "Butta via il disegno in corso (Esc)"
	no.pressed.connect(func(): annulla_disegno(); messaggio.emit("Disegno annullato"))
	riga.add_child(no)
	var togli := Button.new()
	togli.text = "  ↶ Togli l'ultimo punto  "
	togli.focus_mode = Control.FOCUS_NONE
	togli.pressed.connect(func():
		if not _muro_nuovo.is_empty():
			_muro_nuovo.remove_at(_muro_nuovo.size() - 1)
			_muro_nuovo_curvi.pop_back()
			_aggiorna_barra()
			queue_redraw())
	riga.add_child(togli)
	add_child(_barra_disegno)

## Sta disegnando un muro, una rampa o un nastro?
func disegno_in_corso() -> bool:
	return not _muro_nuovo.is_empty()

## Chiude il disegno in corso (se ha almeno 2 punti lo crea, altrimenti lo butta): prima di GIOCA, Salva, ecc.
func chiudi_disegno() -> void:
	if _muro_nuovo.size() >= 2:
		finisci_muro()
	else:
		annulla_disegno()

func annulla_disegno() -> void:
	_muro_nuovo.clear()
	_muro_nuovo_curvi.clear()
	_aggiorna_barra()
	queue_redraw()

func _aggiorna_barra() -> void:
	var era_visibile := _barra_disegno.visible
	_barra_disegno.visible = not _muro_nuovo.is_empty()
	if _barra_disegno.visible and not era_visibile:
		# (v0.28 la faceva scappare dal mouse: impossibile premere FINE, «una palla pazza»)
		_piazza_barra.call_deferred()
	var cosa: String = {"muri": "MURO", "rampe": "RAMPA", "nastri": "NASTRO", "piani": "PIANO RIALZATO"}.get(da_inserire, "FORMA")
	if da_inserire == "rampe":
		_testo_disegno.text = "Stai disegnando: RAMPA · %d punti  (clic = punto; la rampa è sempre morbida)" % _muro_nuovo.size()
	else:
		_testo_disegno.text = "Stai disegnando: %s · %d punti  (clic = punto ad angolo, Maiusc+clic = punto CURVO)" % [cosa, _muro_nuovo.size()]

## v0.28.1: posto FISSO della barra FINE/Annulla: nello spazio vuoto a lato del tavolo (dove ce n'è di più); se il
## tavolo riempie la vista, nell'angolo in basso più lontano dal primo punto. Non si muove mentre disegni.
func _piazza_barra() -> void:
	var dim := _barra_disegno.get_combined_minimum_size()
	_barra_disegno.size = dim
	var mt: Vector2 = progetto.desc.get("dimensioni", Vector2(635, 1240)) if progetto != null else Vector2(635, 1240)
	var sx := px(Vector2.ZERO).x
	var dx := size.x - px(mt).x
	var m := 12.0
	var y := m
	if maxf(sx, dx) >= dim.x + 2.0 * m:
		var x := (sx - dim.x) * 0.5 if sx >= dx else px(mt).x + (dx - dim.x) * 0.5
		_barra_disegno.position = Vector2(maxf(x, m), y)
		return
	var primo := px(_muro_nuovo[0]) if not _muro_nuovo.is_empty() else size * 0.5
	var basso := maxf(size.y - dim.y - m, 0.0)
	var a_sinistra := primo.x > size.x * 0.5
	_barra_disegno.position = Vector2(m if a_sinistra else maxf(size.x - dim.x - m, 0.0), basso)

func _ridimensionata() -> void:
	if _misura_prima == Vector2.ZERO or progetto == null or progetto.desc.is_empty():
		adatta()
	else:
		origine += (size - _misura_prima) * 0.5
		queue_redraw()
	_misura_prima = size

## v0.29: aggiorna le barre di scorrimento con la parte del tavolo che si vede (in mm). Il campo comprende il tavolo
## con un margine di 300 mm e la parte vista adesso, così la barra non salta mai.
func _aggiorna_scorrimento() -> void:
	if _scorri_x == null:
		return
	var vis := progetto != null and not progetto.desc.is_empty()
	_scorri_x.visible = vis
	_scorri_y.visible = vis
	if not vis:
		return
	var dim: Vector2 = progetto.desc.get("dimensioni", Vector2(635, 1240))
	var da := mm(Vector2.ZERO)
	var vista_mm := size / maxf(scala, 0.001)
	var campo := Rect2(Vector2(-300, -300), dim + Vector2(600, 600)).merge(Rect2(da, vista_mm))
	for coppia in [[_scorri_x, 0], [_scorri_y, 1]]:
		var sb: ScrollBar = coppia[0]
		var a: int = coppia[1]
		# E1 (19/12/2026): i segnali delle barre sono per il MOUSE. Cambiare page (e i limiti) fa emettere
		# value_changed da Godot con il valore VECCHIO, che qui rimetterebbe origine indietro: dopo uno zoom (rotella
		# o --zoom) il tavolo saltava via. Si aggiornano i valori con i segnali spenti.
		sb.set_block_signals(true)
		sb.min_value = campo.position[a]
		sb.max_value = campo.end[a]
		sb.page = vista_mm[a]
		sb.set_value_no_signal(da[a])
		sb.set_block_signals(false)

## Punto del tavolo (mm) al centro della vista: dove nascono gli elementi nuovi.
func centro_vista() -> Vector2:
	return ((size * 0.5 - origine) / maxf(scala, 0.001)).snapped(Vector2(5, 5))

func adatta() -> void:
	if progetto == null or progetto.desc.is_empty():
		return
	var dim: Vector2 = progetto.desc.get("dimensioni", Vector2(635, 1240))
	var tutto := dim + Vector2(0, 70)          # sotto il tavolo: scarico e grembiuli
	if anteprima_tel > 0.0:
		# v0.25: con l'anteprima telefono si inquadra tutto lo schermo del telefono (con il tabellone)
		var rt := _rett_telefono()
		scala = minf((size.x - 30.0) / rt.size.x, (size.y - 40.0) / rt.size.y)
		origine = size * 0.5 - rt.get_center() * scala + Vector2(0, 8)
		queue_redraw()
		return
	scala = minf((size.x - 30.0) / tutto.x, (size.y - 20.0) / tutto.y)
	origine = (size - tutto * scala) * 0.5
	queue_redraw()

func mm(px: Vector2) -> Vector2:
	return (px - origine) / scala

func px(m: Vector2) -> Vector2:
	return origine + m * scala

## lato basso e pallino di rotazione FUORI dallo schermo. Le maniglie si disegnano e si prendono sempre dentro la
## vista (a 14 px dal bordo), nel punto più vicino a dove sarebbero.
func _vis(q: Vector2) -> Vector2:
	# a destra e in basso resta libero il posto delle barre di scorrimento
	return Vector2(clampf(q.x, 14.0, maxf(14.0, size.x - 28.0)), clampf(q.y, 14.0, maxf(14.0, size.y - 28.0)))

## Maniglia dell'immagine in coordinate dello schermo (riportata dentro la vista).
func _pm(q: Vector2) -> Vector2:
	return _vis(px(q))

## v0.29: fotografia dell'immagine all'inizio del trascinamento di una maniglia.
func _foto_immagine(m: Vector2) -> void:
	var mi := _maniglie_immagine()
	if mi.is_empty():
		_img_avvio = {}
		return
	var im: Dictionary = mi[2]["immagine"]
	var vl: Vector2 = (mm(_pm(_punto_maniglia(mi, _maniglia_in(m)))) - Vector2(mi[0])).rotated(-float(mi[6]))
	_img_avvio = {"c": Vector2(mi[0]), "rot": float(mi[6]), "m": m, "v": vl,
		"dim_im": Vector2(im.get("dim", Vector2(40, 40))), "dim_e": Vector2(mi[2].get("dim", Vector2(100, 100))) if mi[5] else Vector2.ZERO}

func _punto_maniglia(mi: Array, man: String) -> Vector2:
	return Vector2(mi[{"ruota": 4, "angolo": 1, "lato_x": 8, "lato_y": 9}.get(man, 0)])

## scrivendo i numeri»): MANIGLIE DEL PEZZO scelto, come quelle delle immagini. Pallino sopra = ruota (Ctrl = 15°),
## quadratino nell'angolo = ingrandisce tutto, maniglia a destra = più largo/stretto, maniglia sotto = più lungo/corto.
## Solo le maniglie che hanno senso per quel pezzo (es. il bumper tondo non ruota). Se il pezzo ha un'immagine
## valgono le maniglie dell'immagine.
## Ritorna {"c", "rot", "mezza", "ruota", "angolo", "lato_x", "lato_y" (posizioni in mm o null), "k", "e"} oppure {}.
const RUOTANO := ["bersagli", "spinner", "cancelli", "captive", "inserti", "muri", "rampe", "nastri", "piani", "porte", "fionde"]
func _maniglie_pezzo() -> Dictionary:
	if selezionato == "" or selezionati.size() > 1 or bloccato(selezionato) or da_inserire != "" or disegno_in_corso():
		return {}
	if not _maniglie_immagine().is_empty():
		return {}
	var t := progetto.trova(selezionato)
	if t.is_empty() or t[0] in ["palette", "lame", "decorazioni"]:
		return {}
	var k: String = t[0]
	var e: Dictionary = progetto.desc[k][t[1]]
	var punti := SchedeEditor.campo_punti(k) != "" and k != "captive"
	var c: Vector2
	var rot := 0.0
	var mezza: Vector2
	if punti:
		var pts := ProgettoEditor.punti_2d(k, e)
		if pts.size() < 2:
			return {}
		var r := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			r = r.expand(q)
		c = r.get_center()
		mezza = r.size * 0.5
	else:
		c = ProgettoEditor.centro(k, e)
		mezza = PittorePezzi.misura_pezzo(k, e) * 0.5
		if k == "inserti":
			rot = float(e.get("angolo_luce", 0.0))
		elif e.has("angolo"):
			rot = float(e["angolo"])
	# un po' fuori dal pezzo, così non coprono i punti dei muri e si prendono bene anche sui pezzi piccoli
	var fuori := 12.0 / maxf(scala, 0.01)
	var mz := mezza + Vector2(fuori, fuori)
	var out := {"c": c, "rot": rot, "mezza": mezza, "k": k, "e": e, "punti": punti, "ruota": null, "angolo": c + mz.rotated(rot), "lato_x": null, "lato_y": null}
	if k in RUOTANO:
		out["ruota"] = c + Vector2(0, -(mz.y + 22.0 / maxf(scala, 0.01))).rotated(rot)
	var allarga := e.get("dim") is Vector2 or e.has("larghezza") or k == "bumper" or punti
	if allarga and (not punti or mezza.x > 1.0):
		out["lato_x"] = c + Vector2(mz.x, 0).rotated(rot)
	if (e.get("dim") is Vector2 or k == "bumper" or punti) and (not punti or mezza.y > 1.0):
		out["lato_y"] = c + Vector2(0, mz.y).rotated(rot)
	return out

## Allunga il pezzo in una sola direzione (fattore f lungo x o y del pezzo) intorno al centro c.
static func stira_misura(k: String, e: Dictionary, in_x: bool, f: float, c: Vector2, rot: float, punti: bool) -> void:
	if punti:
		stira_pezzo(k, e, Vector2(f, 1.0) if in_x else Vector2(1.0, f), c, rot)
	elif e.get("dim") is Vector2:
		var d: Vector2 = e["dim"]
		e["dim"] = (Vector2(maxf(d.x * f, 2.0), d.y) if in_x else Vector2(d.x, maxf(d.y * f, 2.0))).snapped(Vector2(0.5, 0.5))
	elif e.has("larghezza") and in_x:
		e["larghezza"] = snappedf(maxf(float(e["larghezza"]) * f, 4.0), 0.5)
	elif k == "bumper":
		if in_x:
			e["raggio"] = snappedf(maxf(float(e["raggio"]) * f, 4.0), 0.5)
		else:
			e["raggio_y"] = snappedf(maxf(float(e.get("raggio_y", e["raggio"])) * f, 4.0), 0.5)

func _maniglia_pezzo_in(m: Vector2) -> String:
	var mp := _maniglie_pezzo()
	if mp.is_empty():
		return ""
	for nome in ["ruota", "angolo", "lato_x", "lato_y"]:
		if mp[nome] != null and px(m).distance_to(_pm(mp[nome])) < 10.0:
			return "pz_" + nome
	return ""

func _inizia_maniglia_pezzo(nome: String, m: Vector2) -> void:
	var mp := _maniglie_pezzo()
	var e: Dictionary = mp["e"]
	_pz_avvio = {"c": mp["c"], "rot": mp["rot"], "m": m, "k": mp["k"], "punti": mp["punti"], "copia": e.duplicate(true),
		"v": (m - Vector2(mp["c"])).rotated(-float(mp["rot"]))}
	_trascina = nome
	_mosso = false

func _muovi_maniglia_pezzo(m: Vector2, ctrl: bool) -> void:
	var t := progetto.trova(selezionato)
	if t.is_empty() or _pz_avvio.is_empty():
		return
	if not _mosso:
		progetto.inizia_trascinamento()
		_mosso = true
	var k: String = _pz_avvio["k"]
	var e: Dictionary = progetto.desc[t[0]][t[1]]
	e.clear()
	e.merge(Dictionary(_pz_avvio["copia"]).duplicate(true))
	var c: Vector2 = _pz_avvio["c"]
	var rot := float(_pz_avvio["rot"])
	var v: Vector2 = (m - c).rotated(-rot)
	var v0: Vector2 = _pz_avvio["v"]
	match _trascina:
		"pz_ruota":
			var passo := deg_to_rad(15.0 if ctrl else 1.0)
			var giro := wrapf((m - c).angle() - (Vector2(_pz_avvio["m"]) - c).angle(), -PI, PI)
			# per i pezzi con un angolo si arrotonda l'angolo finale (0°, 1°, 2°… o 15°, 30°…)
			var giro_ok := snappedf(rot + giro, passo) - rot if not bool(_pz_avvio["punti"]) else snappedf(giro, passo)
			if absf(giro_ok) > 0.00001:
				ProgettoEditor._ruota_pezzo(k, e, giro_ok)
				if k in ["bersagli", "spinner", "cancelli", "captive"] and e.has("angolo"):
					e["angolo"] = wrapf(float(e["angolo"]), -PI, PI)
				if k == "inserti":
					e["angolo_luce"] = wrapf(float(e["angolo_luce"]), -PI, PI)
		"pz_angolo":
			var f := clampf(maxf(v.length(), 2.0) / maxf(v0.length(), 2.0), 0.05, 20.0)
			ProgettoEditor._scala_pezzo(k, e, f, c)
			for campo in ["raggio", "raggio_y", "larghezza", "lunghezza", "spessore"]:
				if e.has(campo) and (e[campo] is float or e[campo] is int):
					e[campo] = snappedf(maxf(float(e[campo]), 2.0), 0.5)
			if e.get("dim") is Vector2:
				e["dim"] = Vector2(e["dim"]).snapped(Vector2(0.5, 0.5)).max(Vector2(2, 2))
		"pz_lato_x", "pz_lato_y":
			var in_x := _trascina == "pz_lato_x"
			var a := 0 if in_x else 1
			var f2 := clampf(maxf(absf(v[a]), 2.0) / maxf(absf(v0[a]), 2.0), 0.05, 20.0)
			stira_misura(k, e, in_x, f2, c, rot, bool(_pz_avvio["punti"]))
	if k == "muri":
		CurveEditor.rigenera(e)
	elif k == "nastri":
		CurveEditor.genera_nastri(progetto.desc)
	queue_redraw()

## v0.29: rapporto fra la distanza del mouse dal centro (lungo x o y dell'immagine) adesso e all'inizio.
func _rapporto_img(m: Vector2, asse: int) -> float:
	if _img_avvio.is_empty():
		return 1.0
	var v: Vector2 = (m - Vector2(_img_avvio["c"])).rotated(-float(_img_avvio["rot"]))
	var v0: Vector2 = _img_avvio["v"]
	return maxf(absf(v[asse]), 2.0) / maxf(absf(v0[asse]), 2.0)

func centra_su(m: Vector2) -> void:
	origine = size * 0.5 - m * scala
	queue_redraw()

# ================================================================ disegno
## v0.25 ANTEPRIMA TELEFONO: riquadro dello schermo del telefono (20:9 = 720×1600, 16:9 = 720×1280) con il tabellone,
## calcolato come la telecamera del gioco (Vista2D): fuori dal riquadro si scurisce. 0 = spenta.
var anteprima_tel := 0.0

## Lo schermo del telefono in mm del tavolo (come la telecamera del gioco).
func _rett_telefono() -> Rect2:
	var dim: Vector2 = progetto.desc["dimensioni"]
	var hud := Hud.altezza_di(progetto.desc)
	var sp := Vista2D.sporge_di(progetto.desc)
	var M := Vista2D.MARGINE
	var z := minf(720.0 / (dim.x + 2.0 * M), (anteprima_tel - hud) / (dim.y + sp + 2.0 * M))
	var c := Vector2(dim.x * 0.5, (dim.y - sp) * 0.5 - hud * 0.5 / z)
	var mezzo := Vector2(720.0, anteprima_tel) / z * 0.5
	return Rect2(c - mezzo, mezzo * 2.0)

func _disegna_telefono() -> void:
	if anteprima_tel <= 0.0 or progetto.desc.is_empty():
		return
	var hud := Hud.altezza_di(progetto.desc)
	var rm := _rett_telefono()
	var z := 720.0 / rm.size.x
	var r := Rect2(px(rm.position), rm.size * scala)
	var buio := Color(0, 0, 0, 0.55)
	var tutto := get_rect().size
	draw_rect(Rect2(0, 0, tutto.x, r.position.y), buio)
	draw_rect(Rect2(0, r.end.y, tutto.x, tutto.y - r.end.y), buio)
	draw_rect(Rect2(0, r.position.y, r.position.x, r.size.y), buio)
	draw_rect(Rect2(r.end.x, r.position.y, tutto.x - r.end.x, r.size.y), buio)
	var banda := Rect2(r.position, Vector2(r.size.x, hud / z * scala))
	draw_rect(banda, Color(0.05, 0.05, 0.08, 0.85))
	draw_string(_font, banda.get_center() + Vector2(-60, 5), "TABELLONE (punti)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.6, 0.85, 1.0))
	draw_rect(r.grow(6.0), Color(0.85, 0.85, 0.9), false, 6.0)
	draw_string(_font, r.position + Vector2(4, -10), "📱 telefono %s" % ("20:9" if anteprima_tel > 1500.0 else "16:9"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.85, 0.9))

# ================================================================ E1 (19/12/2026): disegno Play2D nell'editor
## Lo strato che sta SOTTO il disegno di VistaTavolo (show_behind_parent): fondo dell'editor, rettangolo del tavolo e il
## disegno Play2D dentro un riquadro che lo taglia sul tavolo (la fascia del tabellone e i margini della cottura non si
## disegnano). Sopra resta tutto quello che disegna VistaTavolo: griglia, contorni, maniglie, selezioni, scritte.
func _prepara_sotto() -> void:
	if _sotto != null:
		return
	_sotto = Node2D.new()
	_sotto.name = "SottoPlay2D"
	_sotto.show_behind_parent = true
	_sotto.visible = false
	add_child(_sotto)
	_p2d_fondo = ColorRect.new()
	_p2d_fondo.name = "FondoEditor"
	_p2d_fondo.color = C_SFONDO
	_p2d_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sotto.add_child(_p2d_fondo)
	_p2d_piano = ColorRect.new()
	_p2d_piano.name = "PianoTavolo"
	_p2d_piano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sotto.add_child(_p2d_piano)
	_p2d_ritaglio = Control.new()
	_p2d_ritaglio.name = "RitaglioTavolo"
	_p2d_ritaglio.clip_contents = true
	_p2d_ritaglio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sotto.add_child(_p2d_ritaglio)


## Il tavolo si disegna con Play2D? (per le prove e per chi guarda da fuori)
func usa_play2d() -> bool:
	return play2d


## Il Play2DVista in uso (null se il tavolo si disegna col disegno di sempre): per le prove e la diagnosi.
func play2d_vista():
	return _p2d if play2d else null


func _process(_delta: float) -> void:
	# E1: il disegno Play2D si prepara/rifà qui (mai dentro _draw: lì non si aggiungono nodi) e si tiene allineato a
	# zoom e scorrimento. Play2D NON ridisegna a ogni fotogramma (ridisegna_ogni_fotogramma = false).
	_aggiorna_play2d()


## E1: guarda se il tavolo aperto ha una cottura con play2d.json da mostrare con Play2DVista e, se sì, la prepara.
## Rifà il lavoro solo quando cambiano il tavolo o la cottura (firma); se la cottura non c'è, o non si può allineare ai
## pezzi dell'editor, il tavolo si disegna come sempre e il motivo resta in play2d_motivo.
func _aggiorna_play2d() -> void:
	var d: Dictionary = progetto.desc if progetto != null else {}
	var cartella := PercorsiVPX.percorso_vpx(d, "vpx_cottura", progetto.cartella if progetto != null else "") if bool(d.get("grafica_cotta", false)) else ""
	var firma := "%s|%s|%s" % [cartella, str(d.get("vpx_tavolo", Vector2.ZERO)), str(d.get("dimensioni", Vector2.ZERO))]
	if firma == _p2d_firma:
		if play2d:
			_disponi_play2d()
		return
	_p2d_firma = firma
	_smonta_play2d()
	play2d = false
	play2d_motivo = ""
	if cartella == "":
		return                          # tavolo non cotto, o cotto senza la cartella della cottura: tutto come oggi
	if not FileAccess.file_exists(cartella.path_join("play2d.json")):
		play2d_motivo = "la cottura «%s» non ha play2d.json" % cartella
		return
	var dati = _p2d_dati_di(cartella)
	if dati == null or not dati.pronto:
		play2d_motivo = "la cottura «%s» non è leggibile (play2d.json / fondo.png)" % cartella
		return
	var dim: Vector2 = d.get("dimensioni", Vector2.ZERO)
	if not dati.ha_vp:
		play2d_motivo = "la cottura «%s» non ha la telecamera (servono camera, inv_vp e distanza.bin)" % cartella
		return
	var tv: Vector2 = Vector2(d.get("vpx_tavolo", dim / ImportaVPX.MM))
	var mappa := mappa_cottura(dati, tv)
	if mappa.is_empty():
		play2d_motivo = "la cottura non è vista piatta dall'alto (prospettiva o tavolo girato): Play2D non si può allineare ai pezzi dell'editor"
		return
	_p2d_dati = dati
	_p2d_mappa = mappa
	_p2d_fonte = Play2DFonteEditor.new(dati)
	_p2d = Play2DVista.new(dati, _p2d_fonte)
	_p2d.name = "Play2D"
	_p2d.adatta_da_sola = false            # l'inquadratura la dà l'editor: millimetri del tavolo, zoom e scorrimento
	_p2d.alfa_finale = false               # il passaggio dell'alfa finale è del gioco a schermo intero (coprirebbe l'editor)
	_p2d.ridisegna_ogni_fotogramma = false # si ridisegna solo quando cambia la vista o il tavolo, non a ogni fotogramma
	# le immagini del tavolo per i flasher vivi (come vista_2d.gd: desc["vpx_immagini"], poi il pack dello script)
	_p2d.cartella_immagini = PercorsiVPX.percorso_vpx(d, "vpx_immagini", progetto.cartella if progetto != null else "")
	_p2d_ritaglio.add_child(_p2d)
	play2d = true
	_disponi_play2d()
	_p2d.queue_redraw()
	queue_redraw()                         # il disegno di VistaTavolo cambia: sotto c'è Play2D, i pezzi non si rifanno


## E1: toglie il disegno Play2D (tavolo chiuso, non cotto o cottura diversa).
func _smonta_play2d() -> void:
	if _p2d != null:
		if _p2d.get_parent() != null:
			_p2d.get_parent().remove_child(_p2d)
		_p2d.queue_free()
	_p2d = null
	_p2d_dati = null
	_p2d_fonte = null
	_p2d_mappa = {}
	if _sotto != null:
		_sotto.visible = false


## E1: allinea Play2D ai millimetri del tavolo con la scala e lo scorrimento di adesso (px(mm)).
## Play2DVista disegna in pixel della cottura: la trasformazione del nodo è l'inverso di mappa_cottura (pixel della
## cottura -> mm del tavolo) seguito da quella dell'editor (mm -> pixel dello schermo).
func _disponi_play2d() -> void:
	if _sotto == null:
		return
	_sotto.visible = play2d
	if not play2d:
		return
	var d: Dictionary = progetto.desc
	var dim: Vector2 = d.get("dimensioni", Vector2(635, 1240))
	var col: Dictionary = d.get("colori", {}) if d.get("colori", {}) is Dictionary else {}
	var piano: Color = col.get("piano", Color(0.15, 0.15, 0.18))
	_p2d_fondo.position = Vector2.ZERO
	_p2d_fondo.size = size
	_p2d_piano.color = piano.lightened(0.05)
	_p2d_piano.position = px(Vector2.ZERO)
	_p2d_piano.size = dim * scala
	_p2d_ritaglio.position = px(Vector2.ZERO)
	_p2d_ritaglio.size = dim * scala
	if _p2d == null:
		return
	var da_cottura := Transform2D(_p2d_mappa["asse_x"], _p2d_mappa["asse_y"], _p2d_mappa["origine"]).affine_inverse()
	var t := Transform2D(0.0, Vector2(scala, scala), 0.0, Vector2.ZERO) * da_cottura
	if t != _p2d.transform:
		_p2d.transform = t
		_p2d.queue_redraw()             # la scala è cambiata: si ridisegna (non a ogni fotogramma)


## E1: la cottura già letta (Play2DDati) di una cartella, o null. Si rilegge se play2d.json è cambiato.
static func _p2d_dati_di(cartella: String):
	var chiave := "%s|%d" % [cartella, FileAccess.get_modified_time(cartella.path_join("play2d.json"))]
	if _p2d_dati_cache.has(chiave):
		return _p2d_dati_cache[chiave]
	var d = Play2DDati.carica(cartella)
	_p2d_dati_cache[chiave] = d
	return d


## E1: millimetri del tavolo -> pixel della cottura: {asse_x, asse_y (pixel per mm lungo x e y), origine (angolo (0,0)
## del tavolo nell'immagine), mm (misura del tavolo in mm)}. Ricavata dalla telecamera della cottura (Play2DDati.vp =
## inversa di inv_vp di play2d.json) proiettando gli angoli del tavolo sul piano z = 0, come fa ImportaCottura.importa
## (importa_cottura.gd:44-55). I millimetri sono quelli dei pezzi dell'editor: pos_mm = pos_vpx * ImportaVPX.MM, quindi
## la misura esatta del tavolo è vpx_tavolo * MM (NON le «dimensioni» arrotondate al millimetro: con quelle la cottura
## sarebbe stirata di qualche centesimo di millimetro e l'allineamento non sarebbe esatto).
## {} se la cottura non è vista piatta dall'alto (in prospettiva, girata o senza telecamera): lì Play2D non si può
## allineare ai pezzi dell'editor e resta il disegno di sempre.
static func mappa_cottura(dati, t_vpx: Vector2) -> Dictionary:
	if dati == null or not dati.ha_vp or t_vpx.x <= 0.0 or t_vpx.y <= 0.0:
		return {}
	var W := float(dati.baked_w)
	var H := float(dati.baked_h)
	var vp: PackedFloat64Array = dati.vp
	var p00 := _proietta_piano(vp, W, H, Vector2.ZERO)
	var p10 := _proietta_piano(vp, W, H, Vector2(t_vpx.x, 0.0))
	var p01 := _proietta_piano(vp, W, H, Vector2(0.0, t_vpx.y))
	var p11 := _proietta_piano(vp, W, H, t_vpx)
	if is_inf(p00.x) or is_inf(p10.x) or is_inf(p01.x) or is_inf(p11.x):
		return {}
	var largo_su := p10.x - p00.x
	var largo_giu := p11.x - p01.x
	if absf(largo_su) < 1e-6 or absf(largo_giu / largo_su - 1.0) > P2D_SCARTO_LARGHEZZA \
			or absf(p10.y - p00.y) > P2D_SCARTO_ALTO or absf(p01.x - p00.x) > P2D_SCARTO_ALTO:
		return {}
	var mm := t_vpx * ImportaVPX.MM
	return {"asse_x": (p10 - p00) / mm.x, "asse_y": (p01 - p00) / mm.y, "origine": p00, "mm": mm}


## E1: un punto del piano del tavolo (unità VPX, z = 0) in pixel della cottura. Stessa formula di
## ImportaCottura._px (importa_cottura.gd:1157-1163) e di Play2DVista._proietta_bake_pixel: q = p * vp, poi clip -> pixel.
## La convenzione del pixel è quella di Play2D (bordo dell'immagine: clip -1 -> 0, clip +1 -> larghezza).
static func _proietta_piano(vp: PackedFloat64Array, W: float, H: float, p: Vector2) -> Vector2:
	if vp.size() != 16:
		return Vector2(INF, INF)
	var q0 := p.x * vp[0] + p.y * vp[4] + vp[12]
	var q1 := p.x * vp[1] + p.y * vp[5] + vp[13]
	var q3 := p.x * vp[3] + p.y * vp[7] + vp[15]
	if absf(q3) < 1e-12:
		return Vector2(INF, INF)
	return Vector2((q0 / q3 + 1.0) * 0.5 * W, (1.0 - q1 / q3) * 0.5 * H)


## E1 (19/12/2026, correzione): con Play2D acceso la grafica del tavolo la fa SOLO Play2D (come nel gioco): nessun
## pezzo si ridisegna pieno sopra la cottura. VistaTavolo disegna ogni pezzo come CONTORNO trasparente (lo stesso stile
## dei pezzi «solo fisica» in modalità editor; tratteggiato per i pezzi invisibili). Vale per ogni tipo di pezzo:
## palette, bumper, bersagli, spinner, cancelli, muri, rampe, piani, buche, fionde, elastici, kickback.
func _contorno_pezzo(chiave: String, e, d: Dictionary, base: Transform2D) -> void:
	if not e is Dictionary:
		return
	draw_set_transform_matrix(base)
	if PittorePezzi.invisibile(e):
		PittorePezzi.contorno_invisibile(self, chiave, e, d)
	else:
		PittorePezzi.contorno_fisica(self, chiave, e, d)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## E1: contorno di una luce del piano (inserti): con Play2D non si riempie, si mostra solo la sagoma
func _contorno_luce(i: Dictionary) -> void:
	var f := PittorePezzi.forma_luce(i)
	if f.size() < 3:
		return
	var g := PackedVector2Array(f)
	g.append(f[0])
	draw_polyline(g, Color(1.0, 0.9, 0.4, 0.8), 1.0, true)


func _draw() -> void:
	_aggiorna_scorrimento()
	_disponi_play2d()
	if not play2d:
		draw_rect(Rect2(Vector2.ZERO, size), C_SFONDO)
	if progetto == null or progetto.desc.is_empty():
		draw_string(_font, Vector2(30, 60), "Nessun tavolo aperto: premi NUOVO o APRI", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.8, 0.8, 0.8))
		return
	if solo_play2d:
		PittorePezzi.editor = false
		return
	PittorePezzi.editor = true            # v0.34: i pezzi «solo fisica» si vedono come contorno
	var d := _desc_visibile()
	PittorePezzi.prepara(d)               # I: inclinazione della vista dalla camera di VUPIICS (cottura o kit)
	var dim: Vector2 = d.get("dimensioni", Vector2(635, 1240))
	var col: Dictionary = d.get("colori", {}) if d.get("colori", {}) is Dictionary else {}
	var piano: Color = col.get("piano", Color(0.15, 0.15, 0.18))
	if not play2d:
		draw_rect(Rect2(px(Vector2.ZERO), dim * scala), piano.lightened(0.05))
	var base := Transform2D(0.0, Vector2(scala, scala), 0.0, origine)
	# v0.6: fondo dipinto e immagini sul piano (sotto tutti i pezzi). E1: con Play2D il fondo e le immagini del piano
	# (decorazioni) sono già dentro il disegno di Play2D (fondo cotto + pezzi): qui non si rifanno.
	if not play2d:
		if PittorePezzi.fondo(self, d, base):
			draw_set_transform_matrix(Transform2D.IDENTITY)
		for de in d.get("decorazioni", []):
			if not bool(de.get("sopra", false)):
				_disegna_decorazione(de, d, base)
	if not play2d:
		PittorePezzi.ambiente_sul_piano(self, d, base)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if griglia:
		_disegna_griglia(dim)
	for p in d.get("passaggi", []):
		_linea_tratteggiata(p.get("percorso", PackedVector2Array()), Color(0.7, 0.4, 1.0, 0.6), 2.0)
	for c in d.get("campi", []):
		var cpos: Vector2 = c["pos"]
		draw_arc(px(cpos), float(c["raggio"]) * scala, 0, TAU, 40, Color(0.75, 0.4, 1.0, 0.7), 1.5)
		draw_circle(px(cpos), 5.0 * scala, Color(0.75, 0.4, 1.0))
	# v0.31: territori (zona tratteggiata con nome e luci: nessuna collisione) e torrette (piede + canna nei due angoli)
	for te in d.get("territori", []):
		var tc: Vector2 = te["pos"]
		var tdim: Vector2 = te.get("dim", Vector2(130, 90))
		var tang := float(te.get("angolo", 0.0))
		var tp := PackedVector2Array()
		for i in 41:
			var ta := TAU * i / 40.0
			tp.append(px(tc + Vector2(cos(ta) * tdim.x * 0.5, sin(ta) * tdim.y * 0.5).rotated(tang)))
		for i in range(0, 40, 2):
			draw_line(tp[i], tp[i + 1], Color(1.0, 0.3, 0.6, 0.85), 2.0)
		var nl := clampi(int(te.get("luci", 3)), 1, 8)
		for i in nl:
			draw_circle(px(tc + Vector2((i - (nl - 1) * 0.5) * 15.0, tdim.y * 0.5 - 12.0).rotated(tang)), 4.5 * scala, Color(1.0, 0.3, 0.6, 0.8))
		draw_string(ThemeDB.fallback_font, px(tc) + Vector2(-40, 4), str(te.get("nome", te["id"])), HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color(1, 0.75, 0.88))
	for to in d.get("torrette", []):
		var opos: Vector2 = to["pos"]
		draw_circle(px(opos), float(to.get("raggio", 13.0)) * scala, Color(0.4, 0.85, 1.0, 0.85))
		for kk in ["angolo_a", "angolo_b"]:
			draw_line(px(opos), px(opos + Vector2.RIGHT.rotated(float(to.get(kk, 0.0))) * float(to.get("canna", 34.0))), Color(0.4, 0.85, 1.0), 2.0)
	# luci del piano: la forma vera (v0.8), mezze accese per vederne il colore
	for i in d.get("inserti", []):
		draw_set_transform_matrix(base)
		if play2d:
			_contorno_luce(i)
		elif not LibreriaPezzi.disegna_luce(self, i, d, base, 0.7):
			PittorePezzi.luce(self, i, d, 0.7)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for s in d.get("sensori", []):
		# R10C: un sensore invisibile (nel formato del pezzo: `visible: false`) si vede come CONTORNO TRATTEGGIATO solo qui
		# nell'editor; in partita non si disegna (non si vedeva neanche nel tavolo di origine, ma contava la pallina).
		if not play2d and not bool(s.get("invisibile", false)) and LibreriaPezzi.disegna_pezzo(self, "sensori", s, d, base, {}):
			continue
		if bool(s.get("invisibile", false)):
			_rettangolo_tratteggiato(s["pos"], s["dim"], 0.0, Color(0.95, 0.75, 1.0, 0.9))
		else:
			_rettangolo(s["pos"], s["dim"], 0.0, Color(0.4, 1.0, 0.5), false)
	for k in d.get("kickback", []):
		if play2d:
			_contorno_pezzo("kickback", k, d, base)
		else:
			PittorePezzi.disegna(self, "kickback", k, d, base)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for nn in d.get("nastri", []):
		if CurveEditor.nastro_alto(nn):
			continue                    # i nastri sollevati si disegnano dopo i pezzi del piano (sono sopra)
		if play2d:
			_contorno_nastro(nn)
		else:
			CurveEditor.disegna_nastro(self, nn, px, scala, progetto.desc)
	for r in d.get("rampe", []):
		_disegna_rampa(r)
	for m in d.get("muri", []):
		if not m.has("da_nastro") and not m.has("da_piano"):
			_disegna_muro(m, d, base)
	# v0.9: piani rialzati (sopra i pezzi del tavolo, sotto i pezzi che stanno sul piano)
	for pr in d.get("piani", []):
		if play2d:
			_contorno_pezzo("piani", pr, d, base)
		else:
			PittorePezzi.disegna(self, "piani", pr, d, base)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for po in d.get("porte", []):
		# G6-F: sul tavolo con la grafica cotta la porta è già nel fondo: non si ridisegna sopra
		if PittorePezzi.porta_visibile(po, d):
			_disegna_porta(po)
	# v0.15: deviatori sul piano: posizione di partenza piena, l'altra tratteggiata, arco del movimento
	for la in d.get("lame", []):
		var pp: Vector2 = la["perno"]
		var lun := float(la.get("lunghezza", 55.0))
		var in_b := str(la.get("posizione", "a")) == "b"
		var pa := pp + Vector2(lun, 0).rotated(float(la.get("angolo_a", 0.0)))
		var pb := pp + Vector2(lun, 0).rotated(float(la.get("angolo_b", 0.0)))
		_linea_tratteggiata(PackedVector2Array([pp, pb if not in_b else pa]), Color(0.8, 0.85, 0.95, 0.6), 2.0)
		draw_line(px(pp), px(pa if not in_b else pb), Color(0.85, 0.87, 0.95), maxf(2.0, 4.0 * scala))
		draw_circle(px(pp), maxf(3.0, 4.5 * scala), Color(0.95, 0.75, 0.3))
		if scala > 0.5:
			draw_string(_font, px(pp) + Vector2(-8, -10), "A" if not in_b else "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.8))
	# v0.17.2: pallina prigioniera (il canale è un muro generato, disegnato con i muri): pallina e bersaglio in fondo
	for cb in d.get("captive", []):
		if not cb.has("bersaglio"):
			continue
		var bz: Vector2 = cb["bersaglio"]
		var dz: Vector2 = (bz - Vector2(cb["casa"])).normalized()
		draw_line(px(bz - dz.orthogonal() * 13.0), px(bz + dz.orthogonal() * 13.0), Color(1.0, 0.85, 0.3), maxf(2.0, 5.0 * scala))
		draw_circle(px(Vector2(cb["casa"])), 13.5 * scala, Color(0.78, 0.8, 0.85))
		draw_circle(px(Vector2(cb["casa"]) + Vector2(-4, -4)), 4.0 * scala, Color(1, 1, 1, 0.8))
	# pezzi col disegno del gioco (PittorePezzi: piatto o effetto 3D, colore proprio o del tavolo)
	# E1: con Play2D acceso la grafica la fa Play2D: qui solo il CONTORNO, nessun riempimento sopra la cottura
	for chiave in ["buche", "fionde", "bumper", "elastici", "bersagli", "spinner", "cancelli", "palette"]:
		for e in d.get(chiave, []):
			if play2d:
				_contorno_pezzo(chiave, e, d, base)
			else:
				PittorePezzi.disegna(self, chiave, e, d, base)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# cancelletti: freccia del verso in cui passa la pallina (solo nell'editor)
	for cg in d.get("cancelli", []):
		var dirc := Vector2(0, -1).rotated(float(cg.get("angolo", 0.0)))
		var pc: Vector2 = cg["pos"]
		draw_line(px(pc + dirc * 6.0), px(pc + dirc * 26.0), Color(0.5, 1.0, 0.6), 2.0)
		var pu := px(pc + dirc * 30.0)
		var lat := dirc.orthogonal() * 6.0 * scala
		draw_colored_polygon(PackedVector2Array([pu, pu - dirc * 9.0 * scala + lat, pu - dirc * 9.0 * scala - lat]), Color(0.5, 1.0, 0.6))
	for nn in d.get("nastri", []):
		if not CurveEditor.nastro_alto(nn):
			continue
		if play2d:
			_contorno_nastro(nn)
		else:
			CurveEditor.disegna_nastro(self, nn, px, scala, progetto.desc)
		# v0.5: il nastro sollevato si vede più in alto (vista 3D): qui la sua «pianta» sul piano, dove stanno i punti
		if not PittorePezzi.piatto(nn, d):
			var eb := CurveEditor.espandi_nastro(nn)
			var bb := CurveEditor.bordi_nastro(eb[0], eb[1])
			_linea_tratteggiata(bb[0], Color(1, 1, 1, 0.35), 1.0)
			_linea_tratteggiata(bb[1], Color(1, 1, 1, 0.35), 1.0)
	# E1: le decorazioni del piano (cotto_sopra, flasher, pezzi dello script) sono già nella cottura: con Play2D non si
	# ridisegnano
	if not play2d:
		for de in d.get("decorazioni", []):
			if bool(de.get("sopra", false)):
				_disegna_decorazione(de, d, base)
	_disegna_lancio(d)
	_disegna_collisioni(d)
	_disegna_selezione()
	if not _muro_nuovo.is_empty():
		_disegna_anteprima()
	_disegna_traccia()
	_disegna_righello()
	if mostra_problemi:
		_disegna_problemi()
	_disegna_telefono()
	PittorePezzi.editor = false

## v0.19 (elementi da immagine): forma VERA di collisione dei pezzi, in azzurro. Sempre per i pezzi con l'immagine
## «al posto del disegno» (lì l'immagine non dice dove sbatte la pallina); per tutti con «Collisioni» acceso.
func _disegna_collisioni(d: Dictionary) -> void:
	var w := maxf(1.0, 1.5 * scala)
	for chiave in ["bumper", "elastici", "buche"]:
		for e in d.get(chiave, []):
			if not mostra_collisioni and not PittorePezzi.sostituisce(e):
				continue
			var c: Vector2 = e["pos"]
			var r := float(e.get("raggio", 10.0))
			var ry := float(e.get("raggio_y", r)) if chiave == "bumper" else r
			var rot := float(e.get("angolo_coll", 0.0)) if chiave == "bumper" else 0.0
			var pts := PackedVector2Array()
			for i in 41:
				var a := TAU * i / 40.0
				pts.append(px(c + Vector2(cos(a) * r, sin(a) * ry).rotated(rot)))
			draw_polyline(pts, C_COLL, w)
	for chiave in ["bersagli", "kickback"]:
		for e in d.get(chiave, []):
			if not mostra_collisioni and not PittorePezzi.sostituisce(e):
				continue
			var h: Vector2 = Vector2(e.get("dim", Vector2(24, 8))) * 0.5
			var ang := float(e.get("angolo", 0.0))
			var c2: Vector2 = e["pos"]
			var q := PackedVector2Array()
			for v in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y), Vector2(-h.x, -h.y)]:
				q.append(px(c2 + v.rotated(ang)))
			draw_polyline(q, C_COLL, w)
	for e in d.get("muri", []):
		if not (mostra_collisioni or PittorePezzi.sostituisce(e)) or e.has("da_nastro") or e.has("da_piano"):
			continue
		var pm: Array = Array(e.get("punti", []))
		if bool(e.get("chiuso", false)) and pm.size() > 2:
			pm.append(pm[0])
		_polilinea(pm, C_COLL, w)
	for f in d.get("fionde", []):
		if not (mostra_collisioni or PittorePezzi.sostituisce(f)):
			continue
		var pf: Array = Array(f["punti"])
		pf.append(pf[0])
		_polilinea(pf, C_COLL, w)

func _disegna_righello() -> void:
	if da_inserire != "righello" or righello_da.x < 0.0:
		return
	var a := px(righello_da)
	var b := px(righello_a)
	var col := Color(1.0, 0.85, 0.2)
	draw_line(a, b, Color(0, 0, 0, 0.6), 4.0)
	draw_line(a, b, col, 2.0)
	var lun := righello_da.distance_to(righello_a)
	if lun > 1.0:
		var dir := (righello_a - righello_da) / lun
		var nrm := dir.orthogonal()
		var k := 10.0
		while k < lun:
			var q := righello_da + dir * k
			var lung_t := 6.0 if int(k) % 50 == 0 else 3.0
			draw_line(px(q - nrm * lung_t), px(q + nrm * lung_t), col, 1.0)
			k += 10.0
	for q in [a, b]:
		draw_circle(q, 4.0, col)
	draw_string(_font, b + Vector2(10, -8), "%.0f mm · %.0f°" % [lun, rad_to_deg((righello_a - righello_da).angle())], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)

## Velocità del tiro dal trascinamento: verso = dove trascini, forza = lunghezza × 6 (100-3200 mm/s);
## un clic senza trascinare = dritto in alto a 1500 mm/s.
static func vel_traccia(da: Vector2, a: Vector2) -> Vector2:
	var d := a - da
	if d.length() < 5.0:
		return Vector2(0, -1500)
	return d.normalized() * clampf(d.length() * TRACCIA_K, 100.0, 3200.0)

static func colore_velocita(v: float) -> Color:
	return Color.from_hsv(lerpf(0.62, 0.0, clampf(v / 2600.0, 0.0, 1.0)), 0.85, 1.0)

## Freccia del tiro mentre trascini e percorsi dell'ultimo tiro (colore = velocità: blu lento → rosso veloce;
## tratteggio = sopra una rampa; pallini bianchi = colpi, con il nome; croce = dove è finita).
func _disegna_traccia() -> void:
	if _trascina == "traccia":
		var v := vel_traccia(_traccia_da, _ultimo_mm)
		var a := px(_traccia_da)
		var b := a + v.normalized() * maxf(30.0, v.length() / TRACCIA_K * scala)
		draw_circle(a, 13.5 * scala, Color(0.9, 0.9, 0.95, 0.8))
		draw_line(a, b, colore_velocita(v.length()), 3.0)
		var lat := v.normalized().orthogonal() * 7.0
		draw_colored_polygon(PackedVector2Array([b + v.normalized() * 10.0, b + lat, b - lat]), colore_velocita(v.length()))
		draw_string(_font, b + Vector2(10, -6), "%.0f mm/s" % v.length(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	var tr: Dictionary = progetto.ultima_traccia if progetto else {}
	if tr.is_empty() or not bool(tr.get("ok", false)) or da_inserire != "traccia":
		return
	# v0.16: mappa di calore (quadretti di 20 mm: più passaggi = più caldo)
	if tr.has("calore"):
		var cal: Dictionary = tr["calore"]
		var mx := 1.0
		for k in cal:
			mx = maxf(mx, float(cal[k]))
		var lato := float(tr.get("cella", 20.0))
		for k in cal:
			var xy: PackedStringArray = str(k).split(",")
			var f := sqrt(float(cal[k]) / mx)
			var col := Color.from_hsv(lerpf(0.62, 0.0, f), 0.9, 1.0, 0.25 + 0.5 * f)
			draw_rect(Rect2(px(Vector2(float(xy[0]), float(xy[1])) * lato), Vector2(lato, lato) * scala), col)
		return
	if not tr.has("ventaglio"):
		draw_circle(px(tr["da"]), 13.5 * scala, Color(0.9, 0.9, 0.95, 0.5))
	for t in tr.get("tiri", []):
		var pts: Array = t.get("punti", [])
		for i in range(1, pts.size()):
			var p0: Array = pts[i - 1]
			var p1: Array = pts[i]
			var alta := float(p1[3]) > 1.0
			if alta and i % 3 == 0:
				continue
			draw_line(px(Vector2(p0[0], p0[1])), px(Vector2(p1[0], p1[1])), colore_velocita(float(p1[2])), 2.5 if not alta else 4.0)
		for e in t.get("eventi", []):
			var q := px(Vector2(e[3], e[4]))
			draw_circle(q, 5.0, Color.WHITE)
			if scala > 0.5:
				draw_string(_font, q + Vector2(7, 4), str(e[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.85))
		if not pts.is_empty():
			var f := px(Vector2(pts[-1][0], pts[-1][1]))
			var col_f := Color(1, 0.3, 0.3) if str(t["fine"]) in ["ferma", "fuori"] else Color(1, 1, 1)
			draw_line(f + Vector2(-6, -6), f + Vector2(6, 6), col_f, 2.5)
			draw_line(f + Vector2(-6, 6), f + Vector2(6, -6), col_f, 2.5)

## Linea che si sta disegnando, GIÀ con le curve (24/11: prima era sempre dritta e Maiusc+clic sembrava non fare
## niente): punto curvo = cerchio, punto ad angolo = quadratino; il punto sotto il mouse è curvo se si tiene Maiusc.
func _disegna_anteprima() -> void:
	var ctrl := _muro_nuovo.duplicate()
	var curvi: Array = _muro_nuovo_curvi.duplicate()
	ctrl.append(_ultimo_mm)
	curvi.append(Input.is_key_pressed(KEY_SHIFT))
	var linea := PackedVector2Array()
	if da_inserire == "rampe":
		# la rampa è sempre morbida (il motore la leviga): si mostra come sarà
		var grezzi: Array = []
		for q in ctrl:
			grezzi.append(Vector3(q.x, q.y, 0.0))
		for q in Binario.levigato(grezzi):
			linea.append(Vector2(q.x, q.y))
	else:
		var m := {"controllo": ctrl, "curvi": curvi, "chiuso": da_inserire == "piani" and ctrl.size() >= 3}
		CurveEditor.rigenera(m)
		linea = m["punti"]
	_polilinea(linea, C_SEL, 3.0)
	for i in _muro_nuovo.size():
		var q := px(_muro_nuovo[i])
		if da_inserire != "rampe" and i < _muro_nuovo_curvi.size() and bool(_muro_nuovo_curvi[i]):
			draw_arc(q, 6.0, 0, TAU, 16, C_SEL, 2.5)
		else:
			draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), C_SEL)

## Immagine sul piano; senza immagine, un riquadro tratteggiato con la scritta (si sceglie l'immagine a destra).
func _disegna_decorazione(de: Dictionary, d: Dictionary, base: Transform2D) -> void:
	if not PittorePezzi.decorazione(self, de, d, base):
		var dimd: Vector2 = de.get("dim", Vector2(100, 100))
		draw_set_transform_matrix(base * Transform2D(float(de.get("angolo", 0.0)), de["pos"]))
		draw_rect(Rect2(-dimd * 0.5, dimd), Color(0.6, 0.9, 0.6, 0.12))
		draw_rect(Rect2(-dimd * 0.5, dimd), Color(0.6, 0.9, 0.6, 0.8), false, 1.0 / scala)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_string(_font, px(de["pos"]) + Vector2(-40, 4), "scegli l'immagine", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 0.95, 0.7))
	draw_set_transform_matrix(Transform2D.IDENTITY)

## E1: contorno di un nastro (due bordi): con Play2D il nastro non si riempie
func _contorno_nastro(n: Dictionary) -> void:
	var e := CurveEditor.espandi_nastro(n)
	if (e[0] as PackedVector2Array).size() < 2:
		return
	var b := CurveEditor.bordi_nastro(e[0], e[1])
	_polilinea(b[0], Color(0.65, 0.85, 1.0, 0.75), 1.2)
	_polilinea(b[1], Color(0.65, 0.85, 1.0, 0.75), 1.2)


func _disegna_griglia(dim: Vector2) -> void:
	var passo := 10.0 if scala > 1.2 else 50.0
	var c := Color(1, 1, 1, 0.05)
	var x := 0.0
	while x <= dim.x:
		draw_line(px(Vector2(x, 0)), px(Vector2(x, dim.y)), Color(1, 1, 1, 0.1) if fmod(x, 100.0) < 0.1 else c)
		x += passo
	var y := 0.0
	while y <= dim.y:
		draw_line(px(Vector2(0, y)), px(Vector2(dim.x, y)), Color(1, 1, 1, 0.1) if fmod(y, 100.0) < 0.1 else c)
		y += passo

func _disegna_muro(m: Dictionary, d: Dictionary, base: Transform2D) -> void:
	if play2d:
		_contorno_pezzo("muri", m, d, base)
	else:
		PittorePezzi.disegna(self, "muri", m, d, base)
		PittorePezzi.gomme_tratti(self, m, PittorePezzi.piatto(m, d))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if bool(m.get("senso_unico", false)):
		_linea_tratteggiata(m["punti"], Color(0.5, 1.0, 1.0), 2.0)

func _disegna_rampa(r: Dictionary) -> void:
	if r.has("da_nastro"):
		return                      # nastro sollevato: già disegnato come nastro (con ombra e fianchi)
	if r["punti"].size() < 2:
		return
	# K1: kit di immagini pre-renderizzate (solo se la rampa chiede la libreria)
	if not play2d and LibreriaPezzi.disegna_rampa(self, r, progetto.desc, Transform2D(0.0, Vector2(scala, scala), 0.0, origine)):
		return
	# v0.19: rampa da immagine: si vede l'immagine; sopra resta solo la linea del percorso (guida dell'editor)
	# v0.34: rampa «solo fisica» (la grafica è nel fondo cotto): solo la linea del percorso e i bordi
	if play2d or PittorePezzi.ha_immagine(r) or PittorePezzi.solo_fisica(r):
		if PittorePezzi.ha_immagine(r) and not play2d:
			var base := Transform2D(0.0, Vector2(scala, scala), 0.0, origine)
			PittorePezzi.disegna_immagine(self, r, progetto.desc, PittorePezzi.ancora("rampe", r, progetto.desc), base)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		if play2d or PittorePezzi.sostituisce(r) or PittorePezzi.solo_fisica(r):
			_linea_tratteggiata(_linea_rampa(r), Color(0.2, 1.0, 0.95, 0.9), 2.0)
			var mz := float(r.get("larghezza", 38.0)) * 0.5
			for lato in [1.0, -1.0]:
				var bordo: Array = []
				var lr := _linea_rampa(r)
				for i in lr.size():
					var dd: Vector2 = (lr[mini(i + 1, lr.size() - 1)] - lr[maxi(i - 1, 0)]).normalized()
					bordo.append(lr[i] + dd.orthogonal() * mz * lato)
				_polilinea(bordo, Color(0.2, 1.0, 0.95, 0.5), 1.0)
			return
	# 24/11: la stessa linea morbida del gioco (prima qui era a spigoli), col colore e l'imbocco della rampa
	var linea := _linea_rampa(r)
	var pts := PackedVector2Array()
	for q in linea:
		pts.append(px(q))
	var col: Color = PittorePezzi.colore("rampe", r, progetto.desc)
	draw_polyline(pts, Color(col, 0.25), maxf(3.0, 34.0 * scala))
	if r.has("invito") and pts.size() > 1:
		var d0 := (pts[1] - pts[0]).normalized()
		var n0 := Vector2(-d0.y, d0.x) * float(r["invito"]) * scala
		draw_line(pts[0] + n0, pts[0] + n0 * 0.76 + d0 * 30.0 * scala, Color(col, 0.8), 2.0)
		draw_line(pts[0] - n0, pts[0] - n0 * 0.76 + d0 * 30.0 * scala, Color(col, 0.8), 2.0)
	draw_polyline(pts, col, 2.0)
	if bool(r.get("frecce", false)):
		var acc := 0.0
		for i in range(1, linea.size()):
			acc += linea[i].distance_to(linea[i - 1])
			if acc >= 60.0:
				acc = 0.0
				var dz := (pts[i] - pts[i - 1]).normalized()
				var lat := Vector2(-dz.y, dz.x) * 6.0 * scala
				draw_colored_polygon(PackedVector2Array([pts[i] + dz * 7.0 * scala, pts[i] - dz * 4.0 * scala + lat, pts[i] - dz * 4.0 * scala - lat]), Color(1, 1, 1, 0.8))
	var fine: Vector2 = pts[pts.size() - 1]
	draw_circle(fine, 4.0, col)
	if scala > 0.5:
		draw_string(_font, pts[0] + Vector2(6, -6), str(r.get("nome", r["id"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col.lightened(0.3))

## Linea della rampa come la fa il motore (morbida, Binario.levigato).
func _linea_rampa(r: Dictionary) -> PackedVector2Array:
	var grezzi: Array = []
	for q in r["punti"]:
		grezzi.append(Vector3(q.x, q.y, q.z))
	var out := PackedVector2Array()
	for q in Binario.levigato(grezzi):
		out.append(Vector2(q.x, q.y))
	return out

func _disegna_lancio(d: Dictionary) -> void:
	var l: Dictionary = d.get("lancio", {})
	if l.has("pos"):
		var lp: Vector2 = l["pos"]
		if play2d:
			draw_arc(px(lp), 13.5 * scala, 0.0, TAU, 24, Color(0.75, 0.75, 0.8, 0.9), 1.5)
		else:
			draw_circle(px(lp), 13.5 * scala, Color(0.75, 0.75, 0.8))
		if scala > 0.5:
			draw_string(_font, px(lp) + Vector2(-20, 30), "lancio", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 0.7, 0.75))

## v0.7: maniglie dell'IMMAGINE del pezzo scelto: rombo azzurro al centro (sposta), quadratino nell'angolo (grandezza,
## proporzioni mantenute). v0.27: anche per le immagini sul piano, più il pallino di ROTAZIONE sopra l'immagine.
## Non per la paletta (l'immagine gira con lei).
## Ritorna [centro, angolo, pezzo, ancora, pallino_rotazione, è_sul_piano, rotazione, chiave] oppure [].
func _maniglie_immagine() -> Array:
	if selezionato == "" or selezionati.size() > 1 or bloccato(selezionato):
		return []
	var t := progetto.trova(selezionato)
	if t.is_empty() or t[0] == "palette" or not (t[0] in PittorePezzi.TIPI or t[0] == "decorazioni"):
		return []
	var e: Dictionary = progetto.desc[t[0]][t[1]]
	if not PittorePezzi.ha_immagine(e):
		return []
	var im: Dictionary = e["immagine"]
	var deco: bool = t[0] == "decorazioni"
	var anc: Vector2 = Vector2(e["pos"]) if deco else PittorePezzi.ancora(t[0], e, progetto.desc)
	var c: Vector2 = anc if deco else anc + Vector2(im.get("pos", Vector2.ZERO))
	var rot := float(e.get("angolo", 0.0)) if deco else float(im.get("rot", 0.0))
	var mezza: Vector2 = Vector2(e.get("dim", Vector2(100, 100)) if deco else im.get("dim", Vector2(40, 40))) * 0.5
	var p_rot: Vector2 = c + Vector2(0, -(mezza.y + 28.0 / maxf(scala, 0.01))).rotated(rot)
	# v0.28: [8] lato destro (solo larghezza), [9] lato basso (solo altezza)
	return [c, c + mezza.rotated(rot), e, anc, p_rot, deco, rot, t[0], c + Vector2(mezza.x, 0).rotated(rot), c + Vector2(0, mezza.y).rotated(rot)]

## v0.28: allunga un pezzo «nato da un'immagine» in una sola direzione (fv = fattori lungo i lati dell'immagine,
## girata di `rot`), intorno al centro `c`: immagine, misure e punti della collisione insieme. Le collisioni rotonde
## (raggio) non si possono deformare: lì cambia solo l'immagine.
static func stira_pezzo(k: String, e: Dictionary, fv: Vector2, c: Vector2, rot: float) -> void:
	var tr := func(q: Vector2) -> Vector2: return c + ((q - c).rotated(-rot) * fv).rotated(rot)
	if e.get("immagine") is Dictionary:
		var im: Dictionary = e["immagine"]
		im["dim"] = (Vector2(im.get("dim", Vector2(40, 40))) * fv).snapped(Vector2(0.5, 0.5))
		im["pos"] = (Vector2(im.get("pos", Vector2.ZERO)).rotated(-rot) * fv).rotated(rot)
	var cp := SchedeEditor.campo_pos(k)
	if cp != "" and e.has(cp) and e[cp] is Vector2:
		e[cp] = tr.call(Vector2(e[cp]))
	for chiave in ["controllo", "punti", "percorso"]:
		if e.has(chiave) and (chiave != "punti" or SchedeEditor.campo_punti(k) == "punti"):
			var pts = e[chiave]
			for i in pts.size():
				var nq: Vector2 = tr.call(Vector2(pts[i].x, pts[i].y))
				pts[i] = Vector3(nq.x, nq.y, pts[i].z) if pts[i] is Vector3 else nq
			e[chiave] = pts

## v0.27: angolo del pallino di rotazione con il mouse in `m` (passi di 1°, con Ctrl di 15°).
static func angolo_rotazione(centro_img: Vector2, m: Vector2, a_passi_grandi: bool) -> float:
	var a := (m - centro_img).angle() + PI / 2.0
	var passo := deg_to_rad(15.0 if a_passi_grandi else 1.0)
	return wrapf(snappedf(a, passo), -PI, PI)

## v0.9: maniglie della BUCA scelta: freccia verde = direzione d'uscita (trascinala), mirino viola = dove riappare la
## pallina quando la buca «la manda in un altro punto» (anche su un piano rialzato).
func _maniglie_buca() -> Dictionary:
	if selezionato == "" or selezionati.size() > 1 or bloccato(selezionato):
		return {}
	var t := progetto.trova(selezionato)
	if t.is_empty() or t[0] != "buche":
		return {}
	var e: Dictionary = progetto.desc["buche"][t[1]]
	var out := {"e": e, "freccia": Vector2(e["pos"]) + Vector2(e.get("uscita_dir", Vector2(0, 1))).normalized() * (float(e.get("raggio", 14.0)) + 26.0)}
	if str(e.get("tipo", "")) == "passaggio" and e.get("uscita") is Vector2:
		out["uscita"] = e["uscita"]
	return out

func _maniglia_in(m: Vector2) -> String:
	var mb := _maniglie_buca()
	if mb.has("uscita") and px(m).distance_to(px(mb["uscita"])) < 10.0:
		return "uscita"
	if mb.has("freccia") and px(m).distance_to(px(mb["freccia"])) < 9.0:
		return "freccia"
	var mi := _maniglie_immagine()
	if mi.is_empty():
		return ""
	if px(m).distance_to(_pm(mi[4])) < 10.0:
		return "ruota"
	if px(m).distance_to(_pm(mi[1])) < 9.0:
		return "angolo"
	if px(m).distance_to(_pm(mi[8])) < 9.0:
		return "lato_x"
	if px(m).distance_to(_pm(mi[9])) < 9.0:
		return "lato_y"
	if px(m).distance_to(_pm(mi[0])) < 9.0:
		return "centro"
	return ""

func _disegna_maniglie_pezzo() -> void:
	var mp := _maniglie_pezzo()
	if mp.is_empty():
		return
	var col := Color(1.0, 0.85, 0.25)
	var rot := float(mp["rot"])
	var c := px(mp["c"])
	var mz: Vector2 = Vector2(mp["mezza"]) * scala + Vector2(12, 12)
	draw_set_transform_matrix(Transform2D(rot, c))
	draw_rect(Rect2(-mz, mz * 2.0), Color(col, 0.45), false, 1.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if mp["ruota"] != null:
		var pr := _pm(mp["ruota"])
		draw_line(_vis(c + Vector2(0, -mz.y).rotated(rot)), pr, Color(col, 0.8), 1.5)
		draw_circle(pr, 7.0, col)
		draw_arc(pr, 4.0, 0.3, 4.8, 10, Color(0.15, 0.1, 0.0), 1.5)
		if _trascina == "pz_ruota":
			var gradi := rad_to_deg(float(mp["e"].get("angolo_luce" if mp["k"] == "inserti" else "angolo", 0.0)))
			draw_string(_font, pr + Vector2(12, -6), "%.0f°" % gradi, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	var pa := _pm(mp["angolo"])
	draw_rect(Rect2(pa - Vector2(5, 5), Vector2(10, 10)), col)
	draw_rect(Rect2(pa - Vector2(5, 5), Vector2(10, 10)), Color(0.15, 0.1, 0.0), false, 1.0)
	for nome in ["lato_x", "lato_y"]:
		if mp[nome] == null:
			continue
		var q := _pm(mp[nome])
		var lungo := Vector2(3.5, 8.0) if nome == "lato_x" else Vector2(8.0, 3.5)
		draw_set_transform_matrix(Transform2D(rot, q))
		draw_rect(Rect2(-lungo, lungo * 2.0), Color.WHITE)
		draw_rect(Rect2(-lungo, lungo * 2.0), col, false, 1.5)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if _trascina in ["pz_angolo", "pz_lato_x", "pz_lato_y"]:
		var mis: Vector2 = Vector2(mp["mezza"]) * 2.0
		draw_string(_font, pa + Vector2(-70, -14), "%.0f × %.0f mm" % [mis.x, mis.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

## v0.29: il muro più vicino al punto (entro 12 px), con dove cadrebbe il varco. {} se non c'è.
func varco_sotto(m: Vector2) -> Dictionary:
	var meglio := {}
	for e in progetto.desc.get(varco_su, []):
		if _non_sceglibile(varco_su, e) or not e.has("controllo"):
			continue
		var v := ProgettoEditor.trova_varco_piano(e, m, varco_larghezza) if varco_su == "piani" else ProgettoEditor.trova_varco(e, m, varco_larghezza)
		if not v.is_empty() and float(v["dist"]) * scala < 12.0 and (meglio.is_empty() or float(v["dist"]) < float(meglio["dist"])):
			v["id"] = e["id"]
			meglio = v
	return meglio

func _fai_varco(m: Vector2) -> void:
	var v := varco_sotto(m)
	if v.is_empty():
		messaggio.emit("✂ Clicca SOPRA %s (la parte rossa è quella che si toglie). Esc per smettere." % ("il bordo di un piano" if varco_su == "piani" else "un muro"))
		return
	var r := progetto.esegui({"comando": "varco", "id": v["id"], "pos": m, "larghezza": varco_larghezza, "metti": varco_metti})
	messaggio.emit(r["messaggio"])
	if r.get("ok", false):
		da_inserire = ""
		_varco_mouse = Vector2(-9999, -9999)
		var nuovo := str(r.get("id", ""))
		seleziona(nuovo if nuovo != "" else (str(r["muri"][0]) if not r.get("muri", []).is_empty() else str(r.get("piano", ""))))
		selezione_cambiata.emit(selezionato)
	queue_redraw()

func _disegna_varco() -> void:
	if da_inserire != "varco" or _varco_mouse.x < -9000:
		return
	var v := varco_sotto(_varco_mouse)
	if v.is_empty():
		return
	var linea: PackedVector2Array = v["linea"]
	var lp := PackedVector2Array()
	for q in linea:
		lp.append(px(q))
	if lp.size() >= 2:
		draw_polyline(lp, Color(1.0, 0.2, 0.2, 0.9), 7.0)
	var a := px(v["a"])
	var b := px(v["b"])
	for q in [a, b]:
		draw_circle(q, 4.0, Color.WHITE)
	if varco_metti != "" and varco_su == "muri":
		draw_line(a, b, Color(0.4, 1.0, 0.5), 2.0)
	if varco_metti != "" and varco_su == "piani" and v.has("fuori"):
		# anteprima del pezzo attaccato: freccia verde verso fuori (scende) o verso dentro (sale)
		var mm0: Vector2 = (Vector2(v["a"]) + Vector2(v["b"])) * 0.5
		var fu: Vector2 = v["fuori"]
		var p0 := px(mm0 - fu * 25.0)
		var p1 := px(mm0 + fu * 170.0)
		draw_line(p0, p1, Color(0.4, 1.0, 0.5, 0.8), 3.0)
		var punta := p1 if varco_metti.ends_with("_giu") else p0
		var dirp := (p1 - p0).normalized() * (1.0 if varco_metti.ends_with("_giu") else -1.0)
		draw_colored_polygon(PackedVector2Array([punta + dirp * 10.0, punta + dirp.orthogonal() * 7.0, punta - dirp.orthogonal() * 7.0]), Color(0.4, 1.0, 0.5))
	draw_string(_font, (a + b) * 0.5 + Vector2(10, -10), "%.0f mm" % Vector2(v["a"]).distance_to(v["b"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

## v0.30: SEGNALINI DEGLI INCROCI. ⬆ = uno passa sopra l'altro (ponte), ✚ = stessa altezza, ! = conflitto da decidere,
## ? = nessuna regola (altezze come disegnate). Bordo giallo = scelta a mano; arancio = bloccato.
func incrocio_in(m: Vector2) -> String:
	for v in progetto.desc.get("_incroci", []):
		if px(m).distance_to(px(v["pos"])) < 11.0:
			return str(v["chiave"])
	return ""

func _disegna_incroci() -> void:
	for v in progetto.desc.get("_incroci", []):
		var c := px(v["pos"])
		var modo := str(v.get("modo", ""))
		var confl := str(v.get("conflitto", "")) != ""
		var fondo := Color(0.85, 0.2, 0.2) if confl else (Color(0.35, 0.35, 0.4) if modo == "" else (Color(0.2, 0.55, 0.95) if not modo in ["stesso", "unito"] else (Color(0.2, 0.75, 0.45) if modo == "stesso" else Color(0.75, 0.4, 0.95))))
		var scelto := str(v["chiave"]) == incrocio_scelto
		draw_circle(c, 10.0 if scelto else 8.5, fondo)
		var bordo := Color(1.0, 0.6, 0.15) if bool(v.get("bloccato", false)) else (Color(1.0, 0.9, 0.2) if str(v.get("da", "")) == "incrocio" else Color(1, 1, 1, 0.85))
		draw_arc(c, 10.0 if scelto else 8.5, 0, TAU, 24, bordo, 2.5 if scelto else 1.5)
		var w := Color.WHITE
		if confl:
			draw_line(c + Vector2(0, -5), c + Vector2(0, 1.5), w, 2.0)
			draw_circle(c + Vector2(0, 4.5), 1.3, w)
		elif modo == "unito":
			draw_line(c + Vector2(-5, -2), c + Vector2(5, -2), w, 1.5)
			draw_line(c + Vector2(5, -2), c + Vector2(2, -5), w, 1.5)
			draw_line(c + Vector2(-5, 2), c + Vector2(5, 2), w, 1.5)
			draw_line(c + Vector2(-5, 2), c + Vector2(-2, 5), w, 1.5)
		elif modo == "stesso":
			draw_line(c + Vector2(-5, 0), c + Vector2(5, 0), w, 2.0)
			draw_line(c + Vector2(0, -5), c + Vector2(0, 5), w, 2.0)
		elif modo != "":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(5, 1), c + Vector2(-5, 1)]), w)
			draw_line(c + Vector2(-5, 4), c + Vector2(5, 4), w, 1.5)
		else:
			draw_string(_font, c + Vector2(-3.5, 4.5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, w)

func _disegna_selezione() -> void:
	_disegna_incroci()
	_disegna_varco()
	var mb := _maniglie_buca()
	if not mb.is_empty():
		var cb := px(mb["e"]["pos"])
		var fr := px(mb["freccia"])
		draw_line(cb, fr, Color(0.5, 1.0, 0.6), 2.0)
		var dirf := (fr - cb).normalized()
		draw_colored_polygon(PackedVector2Array([fr + dirf * 9.0, fr + dirf.orthogonal() * 6.0, fr - dirf.orthogonal() * 6.0]), Color(0.5, 1.0, 0.6))
		if mb.has("uscita"):
			var u := px(mb["uscita"])
			_linea_tratteggiata(PackedVector2Array([mb["e"]["pos"], mb["uscita"]]), Color(0.8, 0.5, 1.0, 0.8), 1.5)
			draw_arc(u, 9.0, 0, TAU, 20, Color(0.8, 0.5, 1.0), 2.0)
			draw_line(u - Vector2(12, 0), u + Vector2(12, 0), Color(0.8, 0.5, 1.0), 1.5)
			draw_line(u - Vector2(0, 12), u + Vector2(0, 12), Color(0.8, 0.5, 1.0), 1.5)
	_disegna_maniglie_pezzo()
	var mi := _maniglie_immagine()
	if not mi.is_empty():
		var c0 := _pm(mi[0])
		# v0.27: contorno dell'immagine e pallino di rotazione (trascinalo in cerchio; Ctrl = scatti di 15°)
		var dim_i: Vector2 = Vector2(mi[2].get("dim", Vector2(100, 100)) if mi[5] else mi[2]["immagine"].get("dim", Vector2(40, 40)))
		draw_set_transform_matrix(Transform2D(float(mi[6]), px(mi[0])))
		draw_rect(Rect2(-dim_i * 0.5 * scala, dim_i * scala), Color(0.3, 0.85, 1.0, 0.6), false, 1.0)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var pr := _pm(mi[4])
		var cima := _vis(px(Vector2(mi[0]) + Vector2(0, -dim_i.y * 0.5).rotated(float(mi[6]))))
		draw_line(cima, pr, Color(0.3, 0.85, 1.0, 0.8), 1.5)
		draw_circle(pr, 7.0, Color(0.3, 0.85, 1.0))
		draw_arc(pr, 4.0, 0.3, 4.8, 10, Color(0.05, 0.1, 0.2), 1.5)
		if _trascina == "img_ruota":
			draw_string(_font, pr + Vector2(12, -6), "%.0f°" % rad_to_deg(float(mi[6])), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
		draw_colored_polygon(PackedVector2Array([c0 + Vector2(0, -7), c0 + Vector2(7, 0), c0 + Vector2(0, 7), c0 + Vector2(-7, 0)]), Color(0.3, 0.85, 1.0))
		draw_rect(Rect2(_pm(mi[1]) - Vector2(5, 5), Vector2(10, 10)), Color(0.3, 0.85, 1.0))
		# v0.28: maniglie sui lati = allunga solo in larghezza (destra) o solo in altezza (sotto)
		for j in [8, 9]:
			var q := _pm(mi[j])
			var lungo := Vector2(3.5, 8.0) if j == 8 else Vector2(8.0, 3.5)
			draw_set_transform_matrix(Transform2D(float(mi[6]), q))
			draw_rect(Rect2(-lungo, lungo * 2.0), Color(1.0, 1.0, 1.0))
			draw_rect(Rect2(-lungo, lungo * 2.0), Color(0.3, 0.85, 1.0), false, 1.5)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		if _trascina in ["img_lato_x", "img_lato_y", "img_stira_x", "img_stira_y"]:
			draw_string(_font, _pm(mi[1]) + Vector2(-60, -14), "%.0f × %.0f mm" % [dim_i.x, dim_i.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
		draw_line(c0, _pm(mi[1]), Color(0.3, 0.85, 1.0, 0.5), 1.0)
	if _rett_da.x >= 0.0:
		var r := Rect2(px(_rett_da), px(_ultimo_mm) - px(_rett_da)).abs()
		draw_rect(r, Color(1, 0.9, 0.2, 0.12))
		draw_rect(r, C_SEL, false, 1.5)
	if selezionati.size() > 1:
		for sid in selezionati:
			var ts := progetto.trova(str(sid))
			if ts.is_empty():
				continue
			var es: Dictionary = progetto.desc[ts[0]][ts[1]]
			var cs := ProgettoEditor.centro(ts[0], es)
			draw_arc(px(cs), maxf(12.0, _raggio_presa(ts[0], es) * scala + 6.0), 0, TAU, 32, C_SEL, 2.0)
			var pts_s := ProgettoEditor.punti_2d(ts[0], es)
			if not pts_s.is_empty():
				_polilinea(pts_s, C_SEL, 2.0)
		return
	if selezionato == "":
		return
	var t := progetto.trova(selezionato)
	if t.is_empty():
		return
	var e: Dictionary = progetto.desc[t[0]][t[1]]
	var pts := ProgettoEditor.punti_2d(t[0], e)
	if not pts.is_empty():
		if t[0] == "nastri":
			var en2 := CurveEditor.espandi_nastro(e)
			_polilinea(en2[0], C_SEL, 2.0)
		else:
			_polilinea(e["punti"] if t[0] in ["muri", "piani"] else (_linea_rampa(e) if t[0] == "rampe" else pts), C_SEL, 2.0)
		var curvi: Array = e.get("curvi", [])
		for i in pts.size():
			var col_p := Color.WHITE if (i == _punto_trascinato or i == punto) else C_SEL
			if i < curvi.size() and bool(curvi[i]):
				draw_arc(px(pts[i]), 6.0, 0, TAU, 16, col_p, 2.0)
			else:
				draw_rect(Rect2(px(pts[i]) - Vector2(5, 5), Vector2(10, 10)), col_p, false, 2.0)
			if i == punto:
				draw_arc(px(pts[i]), 11.0, 0, TAU, 20, Color.WHITE, 1.5)
			if t[0] == "nastri":
				draw_string(_font, px(pts[i]) + Vector2(8, -8), "%.0f mm%s" % [float(e["larghezze"][i]), (" · h %.0f" % float(e["altezze"][i])) if float(e["altezze"][i]) > 0.5 else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.88, 1.0))
			if t[0] == "rampe":
				var zq: float = e["punti"][i].z
				draw_string(_font, px(pts[i]) + Vector2(8, -8), "%.0f mm" % zq, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.88, 1.0))
	else:
		var c := ProgettoEditor.centro(t[0], e)
		draw_arc(px(c), maxf(12.0, _raggio_presa(t[0], e) * scala + 6.0), 0, TAU, 32, C_SEL, 2.0)

func _disegna_problemi() -> void:
	for p in problemi:
		var pos: Vector2 = p["pos"]
		if pos.x < -900.0:
			continue                    # problema senza posto sul tavolo (es. una missione)
		var c := Color(1.0, 0.2, 0.2) if p["livello"] == "errore" else (Color(0.4, 0.75, 1.0) if p["livello"] == "info" else Color(1.0, 0.55, 0.1))
		if p.has("a"):
			draw_line(px(p["a"]), px(p["b"]), c, 3.0)
		draw_arc(px(pos), 9.0, 0, TAU, 20, c, 2.5)
		if pos.distance_to(evidenziato) < 0.5:
			draw_arc(px(pos), 18.0, 0, TAU, 24, Color.WHITE, 2.0)

## v0.32: porta o BARRA MOBILE: punto verde = inizio, rosso = fine; per la barra la cerniera (pallino oro), la posizione
## aperta tratteggiata e, se si apre per la pallina, una freccia dal lato da cui la pallina può passare.
func _disegna_porta(po: Dictionary) -> void:
	var pts: Array = po["punti"]
	var p0: Vector2 = pts[0]
	var p1: Vector2 = pts[pts.size() - 1]
	var sx := (p1 - p0).normalized().orthogonal()
	if str(po.get("stile", "porta")) == "barra":
		var a := p0 if str(po.get("cerniera", "inizio")) == "inizio" else p1
		var b := p1 if a == p0 else p0
		var giro := deg_to_rad(float(po.get("angolo_apertura", 75.0)))
		var dir := b - a
		var s1 := dir.rotated(giro)
		var aperta := a + (s1 if (s1 - dir).dot(sx) * (1.0 if str(po.get("verso_apertura", "sinistra")) == "sinistra" else -1.0) >= 0.0 else dir.rotated(-giro))
		_linea_tratteggiata(PackedVector2Array([a, aperta]), Color(0.85, 0.87, 0.95, 0.6), 2.0)
		draw_line(px(a), px(b), Color(0.8, 0.82, 0.88), maxf(2.0, 4.0 * scala))
		draw_circle(px(a), maxf(3.0, 5.0 * scala), Color(0.95, 0.78, 0.3))
	else:
		_polilinea(pts, Color(0.95, 0.45, 0.45), 4.0)
	draw_circle(px(p0), maxf(2.0, 3.0 * scala), Color(0.3, 0.95, 0.4))
	draw_circle(px(p1), maxf(2.0, 3.0 * scala), Color(1.0, 0.3, 0.3))
	if str(po.get("apre_con", "missioni")) == "pallina":
		var m := (p0 + p1) * 0.5
		var lato := str(po.get("lato_pallina", "tutti"))
		for verso in ([1.0, -1.0] if lato == "tutti" else [1.0 if lato == "sinistra" else -1.0]):
			var da: Vector2 = m + sx * 34.0 * float(verso)
			draw_line(px(da), px(m + sx * 10.0 * verso), Color(0.4, 1.0, 0.5), maxf(1.5, 2.5 * scala))
			var punta: Vector2 = px(m + sx * 10.0 * float(verso))
			var ind: Vector2 = (px(da) - punta).normalized() * maxf(5.0, 8.0 * scala)
			draw_line(punta, punta + ind.rotated(0.5), Color(0.4, 1.0, 0.5), maxf(1.5, 2.5 * scala))
			draw_line(punta, punta + ind.rotated(-0.5), Color(0.4, 1.0, 0.5), maxf(1.5, 2.5 * scala))

func _polilinea(punti, c: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for q in punti:
		pts.append(px(Vector2(q.x, q.y)))
	if pts.size() >= 2:
		draw_polyline(pts, c, w)

func _linea_tratteggiata(punti, c: Color, w: float) -> void:
	for i in range(punti.size() - 1):
		if i % 2 == 0:
			draw_line(px(punti[i]), px(punti[i + 1]), c, w)

func _rettangolo(pos: Vector2, dim: Vector2, ang: float, c: Color, pieno: bool) -> void:
	var h := dim * 0.5
	var pts := PackedVector2Array()
	for v in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]:
		pts.append(px(pos + v.rotated(ang)))
	if pieno:
		draw_colored_polygon(pts, Color(c, 0.85))
	pts.append(pts[0])
	draw_polyline(pts, c, 2.0)

## R10C: riquadro a TRATTEGGIO (pezzi invisibili ma attivi: si vedono solo in modifica, mai in gioco).
func _rettangolo_tratteggiato(pos: Vector2, dim: Vector2, ang: float, c: Color) -> void:
	var h := dim * 0.5
	var pts := PackedVector2Array()
	for v in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]:
		pts.append(px(pos + v.rotated(ang)))
	pts.append(pts[0])
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var lung := a.distance_to(b)
		if lung <= 0.001:
			continue
		var dir := (b - a) / lung
		var s := 0.0
		var pieno := true
		while s < lung:
			var fine := minf(s + 3.0, lung)
			if pieno:
				draw_line(a + dir * s, a + dir * fine, c, 2.0)
			pieno = not pieno
			s = fine

# ================================================================ ricerca col mouse
func _raggio_presa(chiave: String, e: Dictionary) -> float:
	if e.has("raggio"):
		return float(e["raggio"])
	if e.has("dim"):
		var dd: Vector2 = e["dim"]
		return maxf(dd.x, dd.y) * 0.5
	if e.has("larghezza"):
		return float(e["larghezza"]) * 0.5
	if chiave == "palette":
		return 14.0
	if chiave == "lame":
		return 18.0
	return 10.0

## v0.9.4: il tavolo SENZA i pezzi dei livelli nascosti (copia leggera: le liste filtrate, i pezzi sono gli stessi).
func _desc_visibile() -> Dictionary:
	var d := progetto.desc
	var ev = d.get("editor_livelli", {})
	var nascosti := {}
	if ev is Dictionary:
		for n in ev:
			if progetto.livello_nascosto(int(n)):
				nascosti[int(n)] = true
	if nascosti.is_empty():
		return d
	var out := d.duplicate(false)
	for k in d:
		if d[k] is Array and k in ProgettoEditor.LISTE:
			out[k] = d[k].filter(func(e): return not (e is Dictionary and nascosti.has(ProgettoEditor.livello_di(k, e))))
	return out

## Pezzo che non si può scegliere: bloccato da solo o nel suo livello (nascosto o col lucchetto).
## v0.28: `anche_bloccati` = conta anche i pezzi col lucchetto (si riselezionano per sbloccarli, ma non si spostano).
func _non_sceglibile(k: String, e, anche_bloccati := false) -> bool:
	return not e is Dictionary or not e.has("id") or e.has("da_nastro") or e.has("da_captive") or (bool(e.get("bloccato", false)) and not anche_bloccati) \
		or progetto.livello_bloccato(ProgettoEditor.livello_di(k, e))

## v0.21: immagine e collisione sono un pezzo solo? (pezzo nato da un'immagine, o immagine «al posto del disegno»)
func unito(id: String) -> bool:
	var t := progetto.trova(id)
	if t.is_empty() or t[0] == "palette":
		return false
	var e: Dictionary = progetto.desc[t[0]][t[1]]
	return PittorePezzi.ha_immagine(e) and (e.has("da_immagine") or str(e["immagine"].get("modo", "")) == "sostituisce")

## v0.21: pezzo con immagine sotto il punto: basta cliccare DENTRO l'immagine (non solo sulla collisione).
func _pezzo_immagine_in(m: Vector2, anche_bloccati := false) -> String:
	for k in PRIORITA:
		var lista = progetto.desc.get(k, [])
		if not lista is Array or k == "palette":
			continue
		for i in range(lista.size() - 1, -1, -1):
			var e = lista[i]
			if _non_sceglibile(k, e, anche_bloccati) or not PittorePezzi.ha_immagine(e):
				continue
			var im: Dictionary = e["immagine"]
			var deco: bool = k == "decorazioni"
			var c: Vector2 = Vector2(e["pos"]) if deco else PittorePezzi.ancora(k, e, progetto.desc) + Vector2(im.get("pos", Vector2.ZERO))
			var loc: Vector2 = (m - c).rotated(-float(e.get("angolo", 0.0) if deco else im.get("rot", 0.0)))
			# v0.29: per l'immagine sul piano conta la misura DISEGNATA (dim del pezzo), non quella salvata nell'immagine
			var mz: Vector2 = Vector2(e.get("dim", Vector2(100, 100)) if deco else im.get("dim", Vector2(40, 40))) * 0.5
			if absf(loc.x) <= mz.x and absf(loc.y) <= mz.y:
				return e["id"]
	return ""

## Id del pezzo sotto il punto (mm), "" se nessuno.
func pezzo_in(m: Vector2) -> String:
	var di := _pezzo_in_forme(m)
	if di == "":
		di = _pezzo_immagine_in(m)
	if di == "":
		di = _pezzo_in_forme(m, true)
	if di == "":
		di = _pezzo_immagine_in(m, true)
	return di

## v0.32: immagine sul piano GRANDE (più di un terzo del tavolo): è il fondo, si tratta con riguardo nella selezione.
func fondo(id: String) -> bool:
	var t := progetto.trova(id)
	if t.is_empty() or t[0] != "decorazioni":
		return false
	var dm: Vector2 = Vector2(progetto.desc["decorazioni"][t[1]].get("dim", Vector2(100, 100)))
	var tv: Vector2 = Vector2(progetto.desc.get("dimensioni", Vector2(635, 1240)))
	return dm.x * dm.y >= tv.x * tv.y / 3.0

## v0.32: l'immagine sul piano sta tutta dentro il rettangolo (i 4 angoli, anche ruotata)?
func _tutta_dentro(e: Dictionary, r: Rect2) -> bool:
	var c: Vector2 = Vector2(e.get("pos", Vector2.ZERO))
	var mz: Vector2 = Vector2(e.get("dim", Vector2(100, 100))) * 0.5
	var a := float(e.get("angolo", 0.0))
	for q in [Vector2(-mz.x, -mz.y), Vector2(mz.x, -mz.y), Vector2(mz.x, mz.y), Vector2(-mz.x, mz.y)]:
		if not r.has_point(c + q.rotated(a)):
			return false
	return true

## v0.28: il pezzo ha il lucchetto (si sceglie ma non si sposta, né col mouse né con le maniglie)?
func bloccato(id: String) -> bool:
	return id != "" and bool(progetto.pezzo(id).get("bloccato", false))

func _pezzo_in_forme(m: Vector2, anche_bloccati := false) -> String:
	var tolleranza := 7.0 / scala
	for k in PRIORITA:
		var lista = progetto.desc.get(k, [])
		if not lista is Array:
			continue
		for i in range(lista.size() - 1, -1, -1):
			var e = lista[i]
			if _non_sceglibile(k, e, anche_bloccati):
				continue
			if k == "nastri":
				var en := CurveEditor.espandi_nastro(e)
				var cn: PackedVector2Array = en[0]
				for j in range(cn.size() - 1):
					if Geometry2D.get_closest_point_to_segment(m, cn[j], cn[j + 1]).distance_to(m) < float(en[1][j]) * 0.5 + tolleranza:
						return e["id"]
				continue
			if k == "palette":
				var perno: Vector2 = e["perno"]
				var verso := float(e.get("verso", 1.0))
				var ang: Vector2 = progetto.desc.get("paletta_angoli", Vector2(0.5, -0.5))
				var fine: Vector2 = perno + Vector2(verso, 0).rotated(ang.x if verso > 0 else -ang.x) * float(e["lunghezza"])
				if Geometry2D.get_closest_point_to_segment(m, perno, fine).distance_to(m) < 8.0 + tolleranza:
					return e["id"]
				continue
			var pts := ProgettoEditor.punti_2d(k, e)
			if not pts.is_empty():
				if k in ["fionde", "piani"] and Geometry2D.is_point_in_polygon(m, pts if k == "fionde" else PackedVector2Array(e.get("punti", pts))):
					return e["id"]
				for j in range(pts.size() - 1):
					if Geometry2D.get_closest_point_to_segment(m, pts[j], pts[j + 1]).distance_to(m) < tolleranza + 3.0:
						return e["id"]
				continue
			var c := ProgettoEditor.centro(k, e)
			if c.distance_to(m) < _raggio_presa(k, e) + tolleranza:
				return e["id"]
	return ""

func _punto_in(m: Vector2) -> int:
	if selezionato == "" or bloccato(selezionato):
		return -1
	var t := progetto.trova(selezionato)
	if t.is_empty():
		return -1
	var pts := ProgettoEditor.punti_2d(t[0], progetto.desc[t[0]][t[1]])
	for i in pts.size():
		if pts[i].distance_to(m) < 8.0 / scala:
			return i
	return -1

func _aggancia(m: Vector2) -> Vector2:
	if aggancio and passo_griglia > 0.0:
		return (m / passo_griglia).round() * passo_griglia
	return m

## Aggiunge o toglie un pezzo dalla scelta (Maiusc+clic).
func alterna(id: String) -> void:
	if id == "":
		return
	if id in selezionati:
		selezionati.erase(id)
	else:
		selezionati.append(id)
	selezionato = selezionati[-1] if not selezionati.is_empty() else ""
	punto = -1
	selezione_cambiata.emit(selezionato)
	queue_redraw()

func scegli_tutti(ids: Array) -> void:
	selezionati = ids.duplicate()
	selezionato = selezionati[-1] if not selezionati.is_empty() else ""
	punto = -1
	selezione_cambiata.emit(selezionato)
	queue_redraw()

func seleziona(id: String) -> void:
	selezionati = [id] if id != "" else []
	if id != selezionato:
		selezionato = id
		punto = -1
		_punto_trascinato = -1
		selezione_cambiata.emit(id)
	queue_redraw()

# ================================================================ mouse e tastiera
func _gui_input(ev: InputEvent) -> void:
	if progetto == null or progetto.desc.is_empty():
		return
	if ev is InputEventKey and ev.pressed and disegno_in_corso():
		if ev.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			finisci_muro()
			accept_event()
			return
		if ev.keycode == KEY_ESCAPE:
			annulla_disegno()
			messaggio.emit("Disegno annullato")
			accept_event()
			return
	if ev is InputEventKey and ev.keycode == KEY_SHIFT and disegno_in_corso():
		queue_redraw()                  # l'anteprima mostra subito il punto curvo
	if ev is InputEventMouseMotion:
		var m := mm(ev.position)
		posizione_mouse.emit(m)
		if da_inserire == "varco":
			_varco_mouse = m
			queue_redraw()
		if _trascina == "vista":
			origine += ev.relative
			queue_redraw()
		elif _trascina == "gruppo":
			if not _mosso:
				progetto.inizia_trascinamento()
				_mosso = true
			var dd := _aggancia(m - _inizio_trascina)
			for gid in _centri0:
				var tg := progetto.trova(str(gid))
				if not tg.is_empty():
					var eg: Dictionary = progetto.desc[tg[0]][tg[1]]
					ProgettoEditor.trasla(tg[0], eg, Vector2(_centri0[gid]) + dd - ProgettoEditor.centro(tg[0], eg))
					if tg[0] == "muri":
						CurveEditor.rigenera(eg)
			if _mosso:
				CurveEditor.genera_nastri(progetto.desc)
			queue_redraw()
		elif _trascina == "righello":
			righello_a = _aggancia(m)
			queue_redraw()
		elif _trascina in ["rettangolo", "traccia"]:
			_ultimo_mm = m
			queue_redraw()
		elif _trascina == "pezzo":
			var t := progetto.trova(selezionato)
			if not t.is_empty():
				if not _mosso:
					progetto.inizia_trascinamento()
					_mosso = true
				var e: Dictionary = progetto.desc[t[0]][t[1]]
				var nuovo_centro := _aggancia(m - _inizio_trascina)
				ProgettoEditor.trasla(t[0], e, nuovo_centro - ProgettoEditor.centro(t[0], e))
				# EA2: gli altri pezzi dello stesso elemento da immagine (es. la corsia) vanno insieme
				var d_el := nuovo_centro - _centro_pz0
				for fid in _fratelli0:
					var tf := progetto.trova(str(fid))
					if tf.is_empty():
						continue
					var ef: Dictionary = progetto.desc[tf[0]][tf[1]]
					ProgettoEditor.trasla(tf[0], ef, Vector2(_fratelli0[fid]) + d_el - ProgettoEditor.centro(tf[0], ef))
					if tf[0] == "muri":
						CurveEditor.rigenera(ef)
				if t[0] == "muri":
					CurveEditor.rigenera(e)
				elif t[0] == "nastri":
					CurveEditor.genera_nastri(progetto.desc)
				queue_redraw()
		elif _trascina.begins_with("pz_"):
			_muovi_maniglia_pezzo(m, ev.ctrl_pressed)
		elif _trascina in ["img_freccia", "img_uscita"]:
			var mb2 := _maniglie_buca()
			if not mb2.is_empty():
				if not _mosso:
					progetto.inizia_trascinamento()
					_mosso = true
				var eb: Dictionary = mb2["e"]
				if _trascina == "img_freccia":
					var dv := m - Vector2(eb["pos"])
					if dv.length() > 3.0:
						eb["uscita_dir"] = dv.normalized().snapped(Vector2(0.01, 0.01))
				else:
					eb["uscita"] = _aggancia(m)
				queue_redraw()
		elif _trascina.begins_with("img_"):
			var mi := _maniglie_immagine()
			if not mi.is_empty():
				if not _mosso:
					progetto.inizia_trascinamento()
					_mosso = true
				var im: Dictionary = mi[2]["immagine"]
				if _trascina == "img_ruota":
					var nuovo := angolo_rotazione(mi[0], m, ev.ctrl_pressed)
					if not _img_avvio.is_empty():
						# v0.29: gira di quanto è girato il mouse intorno al centro (anche se il pallino era riportato dentro)
						var cc0: Vector2 = _img_avvio["c"]
						var giro := (m - cc0).angle() - (Vector2(_img_avvio["m"]) - cc0).angle()
						var passo_r := deg_to_rad(15.0 if ev.ctrl_pressed else 1.0)
						nuovo = wrapf(snappedf(float(_img_avvio["rot"]) + giro, passo_r), -PI, PI)
					var delta := wrapf(nuovo - float(mi[6]), -PI, PI)
					if absf(delta) > 0.0001:
						if mi[5]:
							mi[2]["angolo"] = nuovo
						elif unito(selezionato):
							# immagine e collisione sono una cosa sola: gira tutto il pezzo
							ProgettoEditor._ruota_pezzo(mi[7], mi[2], delta)
							if mi[7] == "muri":
								CurveEditor.rigenera(mi[2])
						else:
							im["rot"] = nuovo
				elif _trascina == "img_tutto":
					var tt := progetto.trova(selezionato)
					var dimt: Vector2 = im.get("dim", Vector2(40, 40))
					var vt: Vector2 = (m - Vector2(mi[0])).rotated(-float(mi[6]))
					var ft := clampf(maxf(absf(vt.x) * 2.0, 6.0) / maxf(dimt.x, 0.1), 0.8, 1.25)
					if not _img_avvio.is_empty():
						var d0t: Vector2 = _img_avvio["dim_e"] if mi[5] else _img_avvio["dim_im"]
						var dnt: Vector2 = Vector2(mi[2].get("dim", dimt)) if mi[5] else dimt
						ft = clampf(d0t.x * _rapporto_img(m, 0) / maxf(dnt.x, 0.1), 0.8, 1.25)
					if absf(ft - 1.0) > 0.002:
						ProgettoEditor._scala_pezzo(tt[0], mi[2], ft, ProgettoEditor.centro(tt[0], mi[2]))
						if mi[5]:
							# immagine sul piano: misura del pezzo e dell'immagine sempre uguali
							mi[2]["dim"] = Vector2(mi[2]["dim"]).snapped(Vector2(0.5, 0.5))
							im["dim"] = mi[2]["dim"]
						if tt[0] == "muri":
							CurveEditor.rigenera(mi[2])
				elif _trascina in ["img_lato_x", "img_lato_y", "img_stira_x", "img_stira_y"]:
					# v0.28: allunga in UNA sola direzione (larghezza o altezza), il centro resta fermo
					var in_x := _trascina.ends_with("_x")
					var dims: Vector2 = Vector2(mi[2].get("dim", Vector2(100, 100))) if mi[5] else Vector2(im.get("dim", Vector2(40, 40)))
					var vl: Vector2 = (m - Vector2(mi[0])).rotated(-float(mi[6]))
					var nuova := maxf((absf(vl.x) if in_x else absf(vl.y)) * 2.0, 4.0)
					if not _img_avvio.is_empty():
						var d0l: Vector2 = _img_avvio["dim_e"] if mi[5] else _img_avvio["dim_im"]
						nuova = maxf((d0l.x if in_x else d0l.y) * _rapporto_img(m, 0 if in_x else 1), 4.0)
					var fl := nuova / maxf(dims.x if in_x else dims.y, 0.1)
					if absf(fl - 1.0) > 0.002:
						var fv := Vector2(fl, 1.0) if in_x else Vector2(1.0, fl)
						if _trascina.begins_with("img_stira"):
							var ts2 := progetto.trova(selezionato)
							stira_pezzo(ts2[0], mi[2], fv, Vector2(mi[0]), float(mi[6]))
							if ts2[0] == "muri":
								CurveEditor.rigenera(mi[2])
						else:
							im["dim"] = (Vector2(im.get("dim", Vector2(40, 40))) * fv).snapped(Vector2(0.5, 0.5))
						if mi[5]:
							mi[2]["dim"] = (dims * fv).snapped(Vector2(0.5, 0.5))
							im["dim"] = mi[2]["dim"]
				elif _trascina == "img_centro":
					im["pos"] = (_aggancia(m) - Vector2(mi[3])).snapped(Vector2(0.5, 0.5))
				else:
					var dim0: Vector2 = im.get("dim", Vector2(40, 40))
					var verso: Vector2 = (m - Vector2(mi[0])).rotated(-float(mi[6]))
					# l'angolo segue il mouse in orizzontale; l'altezza segue (proporzioni mantenute)
					var f := maxf(absf(verso.x) * 2.0, 4.0) / maxf(dim0.x, 0.1)
					if not _img_avvio.is_empty():
						f = maxf(Vector2(_img_avvio["dim_im"]).x * _rapporto_img(m, 0), 4.0) / maxf(dim0.x, 0.1)
					im["dim"] = (dim0 * f).snapped(Vector2(0.5, 0.5))
				queue_redraw()
		elif _trascina == "punto":
			var t2 := progetto.trova(selezionato)
			if not t2.is_empty():
				if not _mosso:
					progetto.inizia_trascinamento()
					_mosso = true
				ProgettoEditor.imposta_punto(t2[0], progetto.desc[t2[0]][t2[1]], _punto_trascinato, _aggancia(m))
				if t2[0] == "muri":
					CurveEditor.rigenera(progetto.desc[t2[0]][t2[1]])
				elif t2[0] == "nastri":
					CurveEditor.genera_nastri(progetto.desc)
				queue_redraw()
		_ultimo_mm = _aggancia(m)
		if not _muro_nuovo.is_empty():
			queue_redraw()
	elif ev is InputEventMouseButton:
		var m2 := mm(ev.position)
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if ev.pressed:
				var k := 1.15 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15
				scala = clampf(scala * k, 0.2, 8.0)
				origine = ev.position - m2 * scala
				queue_redraw()
			return
		if ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed and disegno_in_corso():
			finisci_muro()
			return
		if ev.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			if ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				var ip := _punto_in(m2)
				if ip >= 0:
					var r := progetto.esegui({"comando": "togli_punto", "id": selezionato, "indice": ip})
					messaggio.emit(r["messaggio"])
					return
			_trascina = "vista" if ev.pressed else ""
			return
		if ev.button_index != MOUSE_BUTTON_LEFT:
			return
		grab_focus()
		if ev.pressed:
			if da_inserire == "righello":
				righello_da = _aggancia(m2)
				righello_a = righello_da
				_trascina = "righello"
				return
			if da_inserire == "traccia":
				_traccia_da = m2
				_ultimo_mm = m2
				_trascina = "traccia"
				return
			if da_inserire == "varco":
				_fai_varco(m2)
				return
			if da_inserire != "":
				_inserisci(_aggancia(m2), ev.double_click, ev.shift_pressed)
				return
			if ev.double_click and selezionato != "":
				var t3 := progetto.trova(selezionato)
				if not t3.is_empty() and t3[0] in ["muri", "porte", "rampe"]:
					var pts := ProgettoEditor.punti_2d(t3[0], progetto.desc[t3[0]][t3[1]])
					var migliore := 0
					var dist := INF
					for j in range(pts.size() - 1):
						var dd := Geometry2D.get_closest_point_to_segment(m2, pts[j], pts[j + 1]).distance_to(m2)
						if dd < dist:
							dist = dd
							migliore = j
					if dist < 12.0 / scala:
						var r2 := progetto.esegui({"comando": "aggiungi_punto", "id": selezionato, "dopo": migliore, "pos": _aggancia(m2)})
						messaggio.emit(r2["messaggio"])
						return
			# v0.30: clic su un segnalino d'incrocio = si apre il suo pannello
			var inc_cl := incrocio_in(m2) if da_inserire == "" else ""
			if inc_cl != "":
				incrocio_scelto = inc_cl
				selezionati = []
				selezionato = ""
				selezione_cambiata.emit("")
				queue_redraw()
				return
			if incrocio_scelto != "":
				incrocio_scelto = ""
			# AGGIUNGE. Con Ctrl contano solo le forme vere dei pezzi: l'immagine di fondo non viene mai presa.
			if ev.ctrl_pressed or ev.meta_pressed:
				var idc := _pezzo_in_forme(m2)
				if idc == "":
					idc = _pezzo_in_forme(m2, true)
				if fondo(idc):
					idc = ""
				if idc != "":
					alterna(idc)
					messaggio.emit("%d pezzi scelti (Ctrl+clic = aggiungi/togli, Ctrl+trascina = rettangolo che aggiunge)" % selezionati.size())
					return
				_rett_da = m2
				_ultimo_mm = m2
				_rett_aggiungi = true
				_rett_fondo = ""
				_trascina = "rettangolo"
				return
			var man_pz := _maniglia_pezzo_in(m2) if not ev.shift_pressed else ""
			if man_pz != "":
				_inizia_maniglia_pezzo(man_pz, m2)
				return
			var man := _maniglia_in(m2)
			if man in ["ruota", "angolo", "lato_x", "lato_y"]:
				_foto_immagine(m2)
			if man == "ruota":
				_trascina = "img_ruota"
				_mosso = false
				return
			if man != "" and not ev.shift_pressed:
				# v0.21: pezzo NATO da un'immagine (o con l'immagine «al posto del disegno»): immagine e collisione
				# sono una cosa sola. Il rombo sposta tutto, il quadratino ingrandisce tutto. Alt = solo l'immagine.
				if unito(selezionato) and not ev.alt_pressed:
					if man == "centro":
						var tu := progetto.trova(selezionato)
						_inizio_trascina = m2 - ProgettoEditor.centro(tu[0], progetto.desc[tu[0]][tu[1]])
						_trascina = "pezzo"
						_mosso = false
						return
					if man == "angolo":
						_trascina = "img_tutto"
						_mosso = false
						return
					if man in ["lato_x", "lato_y"]:
						_trascina = "img_stira_" + man.right(1)
						_mosso = false
						return
				_trascina = "img_" + man
				_mosso = false
				return
			var ip2 := _punto_in(m2) if selezionati.size() <= 1 else -1
			if ip2 >= 0 and not ev.shift_pressed:
				punto = ip2
				punto_scelto.emit(ip2)
				_punto_trascinato = ip2
				_trascina = "punto"
				_mosso = false
				return
			var id := pezzo_in(m2)
			if id != "":
				pezzo_cliccato.emit(id)
			if ev.shift_pressed:
				alterna(id)
				return
			# v0.16: un pezzo di un gruppo con nome sceglie tutto il gruppo (Alt+clic = solo quel pezzo)
			var gn := progetto.gruppo_di(id) if id != "" and not ev.alt_pressed else ""
			if gn != "" and not (id in selezionati and selezionati.size() > 1):
				scegli_tutti(progetto.gruppi_editor()[gn])
				messaggio.emit("Gruppo «%s» (Alt+clic per un pezzo solo)" % gn)
			# v0.32: l'IMMAGINE DI FONDO (immagine sul piano grande) non si sposta per sbaglio: se non è già scelta, il
			# trascinamento che parte sopra di lei è un rettangolo di selezione; un clic corto la sceglie.
			if id != "" and not id in selezionati and fondo(id):
				_rett_da = m2
				_ultimo_mm = m2
				_rett_aggiungi = false
				_rett_fondo = id
				_trascina = "rettangolo"
				return
			if id != "" and id in selezionati and selezionati.size() > 1:
				_centri0.clear()
				for gid in selezionati:
					var tg2 := progetto.trova(str(gid))
					if not tg2.is_empty():
						_centri0[gid] = ProgettoEditor.centro(tg2[0], progetto.desc[tg2[0]][tg2[1]])
				# EA2: anche gli altri pezzi dello stesso elemento da immagine (es. guida, sensore, luce della corsia)
				for gid in _centri0.keys():
					var tg3 := progetto.trova(str(gid))
					if tg3.is_empty():
						continue
					for pr in ProgettoEditor.fratelli_elemento(progetto.desc, str(gid)):
						if not _centri0.has(str(pr[1].get("id", ""))):
							_centri0[str(pr[1]["id"])] = ProgettoEditor.centro(pr[0], pr[1])
				_inizio_trascina = m2
				_trascina = "gruppo"
				_mosso = false
				return
			seleziona(id)
			if id == "":
				_rett_da = m2
				_ultimo_mm = m2
				_rett_aggiungi = false
				_rett_fondo = ""
				_trascina = "rettangolo"
				return
			if bloccato(id):
				messaggio.emit("🔒 «%s» è bloccato: non si sposta. Per modificarlo premi «🔓 Sblocca» nel pannello." % id)
				return
			if id != "":
				var t4 := progetto.trova(id)
				_centro_pz0 = ProgettoEditor.centro(t4[0], progetto.desc[t4[0]][t4[1]])
				_inizio_trascina = m2 - _centro_pz0
				# EA2: gli altri pezzi dello stesso elemento da immagine si muovono con lui
				_fratelli0.clear()
				for pr in ProgettoEditor.fratelli_elemento(progetto.desc, id):
					_fratelli0[str(pr[1]["id"])] = ProgettoEditor.centro(pr[0], pr[1])
				_trascina = "pezzo"
				_mosso = false
		else:
			if _trascina == "righello":
				_trascina = ""
				messaggio.emit("Righello: %.0f mm (orizzontale %.0f, verticale %.0f), angolo %.0f°" % [righello_da.distance_to(righello_a), absf(righello_a.x - righello_da.x), absf(righello_a.y - righello_da.y), rad_to_deg((righello_a - righello_da).angle())])
				return
			if _trascina == "traccia":
				_trascina = ""
				traccia_richiesta.emit(_traccia_da, vel_traccia(_traccia_da, m2))
				queue_redraw()
				return
			if _trascina == "rettangolo":
				var r := Rect2(_rett_da, m2 - _rett_da).abs()
				_rett_da = Vector2(-1, -1)
				_trascina = ""
				if r.size.length() > 4.0 / scala:
					var dentro: Array = selezionati.duplicate() if _rett_aggiungi else []
					for k in PRIORITA:
						for e in progetto.desc.get(k, []):
							if _non_sceglibile(k, e) or e["id"] in dentro:
								continue
							# v0.32: le immagini sul piano entrano solo se sono TUTTE dentro il rettangolo (il fondo mai per sbaglio)
							if k == "decorazioni" and not _tutta_dentro(e, r):
								continue
							if r.has_point(ProgettoEditor.centro(k, e)):
								dentro.append(e["id"])
					scegli_tutti(dentro)
					messaggio.emit("%d pezzi scelti%s" % [dentro.size(), " (Ctrl+clic su un pezzo per toglierlo)" if dentro.size() > 1 else ""])
				elif _rett_fondo != "":
					seleziona(_rett_fondo)
					messaggio.emit("Immagine di fondo scelta: ora si può trascinare. Consiglio: 🔒 Blocca, così non la prendi più per sbaglio")
				_rett_aggiungi = false
				_rett_fondo = ""
				queue_redraw()
				return
			if _trascina == "gruppo" and _mosso:
				progetto.fine_trascinamento()
				messaggio.emit("%d pezzi spostati" % _centri0.size())
			if _trascina.begins_with("img_") and _mosso:
				progetto.fine_trascinamento()
				messaggio.emit({"img_tutto": "Elemento ridimensionato (immagine e collisione insieme)", "img_centro": "Solo l'immagine spostata", "img_angolo": "Immagine ridimensionata", "img_ruota": "Immagine ruotata (Ctrl = scatti di 15°)", "img_lato_x": "Immagine allargata/stretta", "img_lato_y": "Immagine allungata/accorciata", "img_stira_x": "Elemento allargato/stretto (immagine e collisione)", "img_stira_y": "Elemento allungato/accorciato (immagine e collisione)", "img_freccia": "Direzione d'uscita cambiata", "img_uscita": "Punto d'uscita spostato"}.get(_trascina, "Fatto"))
				selezione_cambiata.emit(selezionato)
			if _trascina.begins_with("pz_") and _mosso:
				progetto.fine_trascinamento()
				messaggio.emit({"pz_ruota": "Pezzo ruotato (Ctrl = scatti di 15°)", "pz_angolo": "Pezzo ingrandito/rimpicciolito", "pz_lato_x": "Pezzo allargato/stretto", "pz_lato_y": "Pezzo allungato/accorciato"}.get(_trascina, "Fatto"))
				selezione_cambiata.emit(selezionato)
			if _trascina in ["pezzo", "punto"] and _mosso:
				progetto.fine_trascinamento()
				messaggio.emit("Spostato")
				selezione_cambiata.emit(selezionato)       # il pannello mostra la posizione nuova
			_trascina = ""
			_punto_trascinato = -1
			_fratelli0.clear()
			queue_redraw()

func _inserisci(m: Vector2, doppio: bool, maiusc := false) -> void:
	if da_inserire.begins_with("preset:"):
		var r0 := progetto.esegui({"comando": "aggiungi", "tipo": "muri", "preset": da_inserire.trim_prefix("preset:"), "pos": m})
		messaggio.emit(r0["messaggio"])
		if r0.get("ok", false):
			seleziona(r0["id"])
		return
	if da_inserire.begins_with("composto:"):
		var rc := progetto.esegui({"comando": "aggiungi_composto", "nome": da_inserire.trim_prefix("composto:"), "pos": m})
		messaggio.emit(rc["messaggio"])
		return
	if da_inserire in ["muri", "rampe", "nastri", "piani"]:
		if doppio:
			finisci_muro()
			return
		_muro_nuovo.append(m)
		_muro_nuovo_curvi.append(maiusc)
		_aggiorna_barra()
		if da_inserire == "nastri":
			messaggio.emit("Nastro: punto %d (il primo è l'ingresso). Clic = punto ad angolo, Maiusc+clic = CURVO. Invio o doppio clic per finire." % _muro_nuovo.size())
		elif da_inserire == "piani":
			messaggio.emit("Piano rialzato: punto %d. DOPPIO CLIC SUBITO = forma pronta; oppure clic per i punti della forma (Maiusc+clic = curvo) e Invio." % _muro_nuovo.size())
		elif da_inserire == "rampe":
			messaggio.emit("Rampa: punto %d. Il primo è l'IMBOCCO (a terra). Clic per i punti del percorso; Invio o doppio clic per finire, Esc per annullare." % _muro_nuovo.size())
		else:
			messaggio.emit("Muro: punto %d%s. Clic = punto ad angolo, Maiusc+clic = punto CURVO. Invio o doppio clic per finire, Esc per annullare." % [_muro_nuovo.size(), " (curvo)" if maiusc else ""])
		queue_redraw()
		return
	var r := progetto.esegui({"comando": "aggiungi", "tipo": da_inserire, "pos": m})
	messaggio.emit(r["messaggio"])
	if r.get("ok", false):
		seleziona(r["id"])

func finisci_muro() -> void:
	if da_inserire == "piani" and _muro_nuovo.size() in [1, 2]:
		# piano rialzato con un doppio clic: forma pronta (rettangolo con gli angoli curvi) intorno al punto
		var rp := progetto.esegui({"comando": "aggiungi", "tipo": "piani", "pos": _muro_nuovo[0]})
		messaggio.emit(rp["messaggio"] + " (forma pronta: trascina i quadratini per cambiarla)")
		if rp.get("ok", false):
			seleziona(rp["id"])
	elif _muro_nuovo.size() >= 2:
		var r := progetto.esegui({"comando": "aggiungi", "tipo": da_inserire, "punti": Array(_muro_nuovo), "curvi": _muro_nuovo_curvi.duplicate()})
		messaggio.emit(r["messaggio"])
		if r.get("ok", false):
			seleziona(r["id"])
	else:
		messaggio.emit("Servono almeno 2 punti")
	_muro_nuovo.clear()
	_muro_nuovo_curvi.clear()
	_aggiorna_barra()
	queue_redraw()

func annulla_inserimento() -> void:
	_muro_nuovo.clear()
	_muro_nuovo_curvi.clear()
	if _barra_disegno:
		_aggiorna_barra()
	da_inserire = ""
	queue_redraw()
