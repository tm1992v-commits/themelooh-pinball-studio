# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Barra di caricamento (autoload "Caricamento", l'ultimo): mentre gli autoload partono e si carica main.tscn mostra
## l'immagine di avvio con sotto una barra che avanza. In quel momento il viewport della finestra non è ancora attivo:
## si disegna in un viewport proprio con RenderingServer e si presenta col force_draw. I tempi veri si misurano con
## Time.get_ticks_msec() e si ricordano in user://caricamento.json: l'apertura successiva segue i tempi del tavolo.
## Tutto statico: si usa con preload(...) e Barra.passo("nome"). Da spenta (editor, headless, web, prove con --script,
## --senza_barra...) ogni chiamata non fa nulla.
extends Node

const IMMAGINE := "res://addons/themelooh_pinball_studio/interfaccia/caricamento.png"
const FILE_TEMPI := "user://caricamento.json"
## Tempi di riferimento quando non c'è ancora nessuna misura: durata totale dell'apertura e della fase scena (ms).
const PREDEFINITE := {"totale": 9500.0, "passi": {"scena": 4800.0}}

static var accesa := false
static var scena := ""
static var chiave := "gioco"
static var vp := RID()
static var tela := RID()
static var oggetto := RID()
static var texture := RID()
static var picture: Texture2D = null
static var binario: StyleBoxFlat = null
static var pieno: StyleBoxFlat = null
static var vsync_prima := -1
static var dim_finestra := Vector2i.ZERO
static var totale_rif := 9500.0
static var passi_rif: Dictionary = {"scena": 4800.0}
static var misure: Dictionary = {}
static var tempi: Dictionary = {}
static var ripetuti: Dictionary = {}
static var ultimo_disegno := -100000
static var f_attuale := 0.0
static var f_disegnato := 0.0
static var disegni := 0
static var salto := 0.0
static var scena_pronta: Resource = null
static var cartella_foto := ""
static var foto_fatte := 0

func _init() -> void:
	if Engine.is_editor_hint():
		return
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("web") or OS.has_feature("mobile"):
		return
	var ml := Engine.get_main_loop()
	if not (ml is SceneTree):
		return
	if (ml as Object).get_script() != null:
		return
	var utenti := OS.get_cmdline_user_args()
	if "--senza_barra" in utenti:
		return
	# la scena che si sta per caricare: il primo .tscn della riga di comando, altrimenti quella principale
	scena = ""
	for a in OS.get_cmdline_args():
		if a.ends_with(".tscn"):
			scena = a
			break
	if scena == "":
		scena = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if not scena.ends_with("scenes/main.tscn"):
		return
	chiave = "gioco"
	for a in utenti:
		if a.begins_with("--tavolo_file="):
			chiave = a.substr("--tavolo_file=".length())
		if a.begins_with("--barra_foto="):
			cartella_foto = a.substr("--barra_foto=".length())
	_legge_memoria()
	accendi()
	# fase scena: si carica main.tscn in un thread e intanto la barra avanza fino alla quota del passo «scena»
	var esito := ResourceLoader.load_threaded_request(scena)
	if esito != OK:
		spegni()
		return
	while true:
		var stato := ResourceLoader.load_threaded_get_status(scena)
		if stato == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var adesso := Time.get_ticks_msec()
			var f := min(float(adesso) / totale_rif, float(passi_rif.get("scena", 0.0)) / totale_rif)
			f = max(f, f_attuale)
			# la finestra nasce piccola e diventa a schermo intero mentre si aspetta: senza leggere gli eventi
			# window_get_size() resta quella vecchia e la pagina si vede spostata (mini PC, 29/12/2026).
			# Solo qui, prima che la scena esista: dopo, gli eventi li legge il motore.
			DisplayServer.process_events()
			_disegna(f)
			OS.delay_msec(12)
		elif stato == ResourceLoader.THREAD_LOAD_LOADED:
			# la risorsa resta tenuta qui: il motore la ritrova in cache quando parte la scena
			scena_pronta = ResourceLoader.load_threaded_get(scena)
			passo("scena")
			return
		else:
			spegni()
			return

## Accende il viewport proprio della barra e spegne (finché dura) quello della finestra e il vsync.
static func accendi() -> void:
	if accesa:
		return
	var w := DisplayServer.window_get_size()
	if w.x < 1:
		w.x = 1
	if w.y < 1:
		w.y = 1
	dim_finestra = w
	vp = RenderingServer.viewport_create()
	RenderingServer.viewport_set_size(vp, w.x, w.y)
	RenderingServer.viewport_set_active(vp, true)
	RenderingServer.viewport_attach_to_screen(vp, Rect2(0, 0, w.x, w.y), 0)
	RenderingServer.viewport_set_update_mode(vp, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	RenderingServer.viewport_set_clear_mode(vp, RenderingServer.VIEWPORT_CLEAR_ALWAYS)
	tela = RenderingServer.canvas_create()
	RenderingServer.viewport_attach_canvas(vp, tela)
	oggetto = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(oggetto, tela)
	var radice := (Engine.get_main_loop() as SceneTree).root
	RenderingServer.viewport_set_active(radice.get_viewport_rid(), false)
	# senza vsync ogni force_draw non aspetta i 16 ms del fotogramma
	vsync_prima = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# immagine di avvio, caricata una volta sola
	picture = null
	texture = RID()
	if ResourceLoader.exists(IMMAGINE):
		picture = load(IMMAGINE) as Texture2D      # load e non Image: nel gioco esportato il PNG c'e' solo come risorsa
		if picture != null:
			texture = picture.get_rid()
	# stili della barra: binario e pieno con gli angoli tondi (raggio 7)
	binario = StyleBoxFlat.new()
	binario.bg_color = Color(0.16, 0.16, 0.19)
	binario.set_corner_radius_all(7)
	pieno = StyleBoxFlat.new()
	pieno.bg_color = Color(1.0, 0.6, 0.16)
	pieno.set_corner_radius_all(7)
	accesa = true

## Spegne la barra: riattiva la finestra, stacca e libera il viewport proprio e rimette il vsync di prima.
static func spegni() -> void:
	if not accesa:
		return
	accesa = false
	var ml := Engine.get_main_loop()
	if ml is SceneTree and (ml as SceneTree).root != null:
		RenderingServer.viewport_set_active((ml as SceneTree).root.get_viewport_rid(), true)
	if oggetto != RID():
		RenderingServer.free_rid(oggetto)
	if tela != RID():
		RenderingServer.free_rid(tela)
	if vp != RID():
		RenderingServer.free_rid(vp)
	oggetto = RID()
	tela = RID()
	vp = RID()
	texture = RID()
	if vsync_prima >= 0:
		DisplayServer.window_set_vsync_mode(vsync_prima)
		vsync_prima = -1

## Avanza la barra a un passo dell'apertura: nome uguale più volte diventa nome#2, nome#3...
static func passo(nome: String) -> void:
	if not accesa:
		return
	var adesso := Time.get_ticks_msec()
	if nome == "avvio":
		# la scena è partita: non serve più tenere la risorsa qui
		scena_pronta = null
	var n := int(ripetuti.get(nome, 0)) + 1
	ripetuti[nome] = n
	var nome_passo := nome if n == 1 else "%s#%d" % [nome, n]
	tempi[nome_passo] = adesso          # il momento, contato dall'avvio del motore (non la durata del passo)
	var f: float
	if nome_passo == "pronto":
		f = 1.0
	elif passi_rif.has(nome_passo):
		f = float(passi_rif[nome_passo]) / totale_rif
	else:
		f = min(float(adesso) / totale_rif, 0.97)
	f = clampf(f, f_attuale, 1.0)
	f_attuale = f
	var subito := nome == "scena" or nome_passo == "pronto"
	if subito or adesso - ultimo_disegno >= 60:
		_disegna(f, subito)

## Disegna la barra: sfondo, immagine di avvio e barra di avanzamento (f fra 0 e 1).
static func _disegna(f: float, foto_subito := false) -> void:
	if vp == RID():
		return
	f = clampf(f, f_attuale, 1.0)
	salto = maxf(salto, f - f_disegnato)
	f_disegnato = f
	f_attuale = f
	ultimo_disegno = Time.get_ticks_msec()
	disegni += 1
	var w := float(dim_finestra.x)
	var h := float(dim_finestra.y)
	var d := DisplayServer.window_get_size()
	if d.x >= 1 and d.y >= 1 and d != dim_finestra:
		dim_finestra = d
		w = float(d.x)
		h = float(d.y)
		RenderingServer.viewport_set_size(vp, d.x, d.y)
		RenderingServer.viewport_attach_to_screen(vp, Rect2(0, 0, d.x, d.y), 0)
	RenderingServer.canvas_item_clear(oggetto)
	RenderingServer.canvas_item_add_rect(oggetto, Rect2(0, 0, w, h), Color(0.03, 0.03, 0.04))
	# immagine di avvio come nel boot splash: centrata a grandezza naturale, rimpicciolita solo se più larga
	var centro := Vector2(w * 0.5, h * 0.5)
	if picture != null and texture != RID():
		var iw := float(picture.get_width())
		var ih := float(picture.get_height())
		var scala := 1.0
		if iw > w:
			scala = w / maxf(iw, 1.0)
		var dim_img := Vector2(iw, ih) * scala
		var riquadro := Rect2(centro - dim_img * 0.5, dim_img)
		RenderingServer.canvas_item_add_texture_rect(oggetto, riquadro, texture, false)
		centro = riquadro.position + dim_img * 0.5
	# barra: larga min(390, w-60), alta 14, centrata, 78 px sotto il centro dell'immagine
	var larga := minf(390.0, w - 60.0)
	if larga < 14.0:
		larga = 14.0
	var alto := 14.0
	var barra := Rect2(w * 0.5 - larga * 0.5, centro.y + 78.0 - alto * 0.5, larga, alto)
	if binario != null:
		binario.draw(oggetto, barra)
	var larga_piena := clampf(larga * f, minf(14.0, larga), larga)
	if pieno != null:
		pieno.draw(oggetto, Rect2(barra.position, Vector2(larga_piena, alto)))
	# la finestra resta spenta finché la barra è accesa
	var ml := Engine.get_main_loop()
	if ml is SceneTree and (ml as SceneTree).root != null:
		RenderingServer.viewport_set_active((ml as SceneTree).root.get_viewport_rid(), false)
	RenderingServer.force_draw(true, 0.0)
	if cartella_foto != "" and (foto_subito or disegni % 10 == 0):
		_foto()

## Fine dell'apertura: barra piena, salva i tempi veri, spegne il viewport e stampa il riassunto.
static func fine() -> void:
	if not accesa:
		return
	passo("pronto")
	var adesso := Time.get_ticks_msec()
	var dati := {"totale": adesso, "passi": tempi.duplicate()}
	misure[chiave] = dati
	misure["ultimo"] = dati.duplicate(true)
	_salva_memoria()
	spegni()
	print("BARRA totale %d ms, passi %d, disegni %d, salto massimo %.0f%%" % [adesso, tempi.size(), disegni, salto * 100.0])

## Legge user://caricamento.json: riferimento = tempi del tavolo, poi «ultimo», poi le PREDEFINITE.
static func _legge_memoria() -> void:
	misure = {}
	if FileAccess.file_exists(FILE_TEMPI):
		var f := FileAccess.open(FILE_TEMPI, FileAccess.READ)
		if f != null:
			var testo := f.get_as_text()
			f.close()
			var letto = JSON.parse_string(testo)
			if letto is Dictionary:
				misure = letto
	var rif = misure.get(chiave)
	if not _valida(rif):
		rif = misure.get("ultimo")
	if not _valida(rif):
		rif = PREDEFINITE
	totale_rif = float(rif.get("totale", 9500.0))
	if totale_rif <= 0.0:
		totale_rif = 9500.0
	passi_rif = {}
	var p = rif.get("passi", {})
	if p is Dictionary:
		for k in p:
			passi_rif[str(k)] = float(p[k])

static func _valida(x) -> bool:
	return x is Dictionary and float(x.get("totale", 0.0)) > 0.0 and x.get("passi") is Dictionary \
		and float((x["passi"] as Dictionary).get("scena", 0.0)) > 0.0

static func _salva_memoria() -> void:
	var f := FileAccess.open(FILE_TEMPI, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(misure))
	f.close()

## Salva la foto del viewport della barra (--barra_foto=CARTELLA, per le prove).
static func _foto() -> void:
	if vp == RID() or cartella_foto == "":
		return
	var rid := RenderingServer.viewport_get_texture(vp)
	if rid == RID():
		return
	var img := RenderingServer.texture_2d_get(rid)
	if img == null:
		return
	foto_fatte += 1
	var cartella := ProjectSettings.globalize_path(cartella_foto)
	DirAccess.make_dir_recursive_absolute(cartella)
	img.save_png(cartella.path_join("barra_%03d.png" % foto_fatte))
