# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA DELLE FIONDE DENTRO IL GIOCO (R14E, 11/12/2026).
## Si accende SOLO con l'argomento --prova_fionde=N (riga di comando, oppure una riga di user://argomenti.txt nel gioco
## esportato: sul telefono è files/argomenti.txt accanto al pacchetto, una riga per argomento — vedi motore/parametri.gd).
## Senza l'argomento questo nodo non viene creato: il gioco normale non cambia e non paga NIENTE per fotogramma.
##
## Cosa fa: ogni OGNI secondi mette una pallina davanti al lato-fionda SINISTRO e poi al DESTRO, a turno, con velocità
## verso la gomma (stessa mira e stessa velocità dei tiri di prova di tools/prova_fionde.gd, dalla stessa sorgente
## motore/fionde_prova.gd). Per ogni colpo salva in user://prova_fionde/ un RITAGLIO della zona della fionda colpita dei
## fotogrammi 0..8 dopo il colpo, più uno a riposo prima del tiro, presi dalla STESSA immagine che va a schermo
## (get_viewport().get_texture().get_image()): <lato>_<giro>_<fotogramma>.png.
## Per ogni foto stampa: FIONDA_FOTO lato=… giro=… fotogramma=… pixel_cambiati_rispetto_a_riposo=N
## (i pixel sono contati sul ritaglio, confrontato con quello a riposo dello stesso giro: |Δr|+|Δg|+|Δb| > 0,06).
## Perché serve: le prove contavano eventi e stati (19/19 sinistra, 18/18 destra), non i PIXEL: un'animazione che parte
## ma non si vede resta invisibile a quei conti.
## Alla fine (dopo N giri) stampa il riepilogo ed esce.
class_name ProvaFiondeGioco
extends Node

const CARTELLA := "user://prova_fionde"
const OGNI := 3.0                 # secondi fra un tiro e il successivo (requisito della prova)
const FOTOGRAMMI := 9             # fotogrammi 0..8 dopo il colpo
const VEL := 900.0                # mm/s della pallina verso la gomma (la stessa dei tiri di prova di tools/prova_fionde.gd)
const DISTANZA := 55.0            # mm davanti al lato-fionda da dove parte la pallina
const ATTESA_COLPO := 1.5         # secondi di gioco per aspettare l'evento «fionda» del colpo
const SOGLIA_PIXEL := 0.06        # |Δr|+|Δg|+|Δb| oltre la quale un pixel conta come cambiato (0..3)

var _main: Node
var _tavolo: TavoloFisico
var _regole
var _giri := 1
## id del pezzo -> quanti eventi «fionda» sono arrivati (per riconoscere il colpo del giro)
var _colpi := {}
## ultima immagine intera presa dallo schermo (per la riga FIONDA_ZONA: da dove è stato ricavato il ritaglio)
var _ultima: Image
## R14E2: millisecondi di blocco subito dopo il colpo (fotogramma lento simulato, --prova_fionde_stallo=MS)
var _stallo_ms := 0

## Avvia la prova: `giri` tiri in tutto (uno ogni OGNI secondi, sinistra/destra a turno).
func avvia(main: Node, giri: int) -> void:
	_main = main
	_tavolo = main.tavolo
	_regole = main.regole
	_giri = maxi(1, giri)
	DirAccess.make_dir_recursive_absolute(CARTELLA)
	_tavolo.evento.connect(_su_evento)
	print("FIONDA_FOTO prova dentro il gioco: giri=%d ogni %.1f s, foto in %s" % [_giri, OGNI, ProjectSettings.globalize_path(CARTELLA)])
	# R14E2 (12/12/2026): --prova_fionde_pose guarda SOLO la posa della molla (lampi additivi, luci degli inserti e regia
	# spenti); --prova_fionde_fps=N fissa i fotogrammi al secondo (per misurare a 30); --prova_fionde_stallo=MS blocca il
	# gioco per MS millisecondi subito dopo il colpo (un fotogramma lento: la posa non deve sparire).
	var vista = _main.get("vista")
	if Parametri.argomenti.has("prova_fionde_pose") and vista != null:
		vista._lampi_n.visible = false
		vista.regia.visible = false
		vista._inserti.visible = false
		vista._luci_alte.visible = false
		print("FIONDA_POSA solo_pose=1 (lampi, luci degli inserti e regia spenti)")
	if Parametri.arg("prova_fionde_fps") != "":
		Engine.max_fps = maxi(1, int(Parametri.arg("prova_fionde_fps")))
		print("FIONDA_POSA fps=%d" % Engine.max_fps)
	if Parametri.arg("prova_fionde_stallo") != "":
		_stallo_ms = maxi(0, int(Parametri.arg("prova_fionde_stallo")))
		print("FIONDA_POSA stallo_ms=%d" % _stallo_ms)
	_giro.call_deferred()

func _su_evento(tipo: String, id: String, _pos: Vector2) -> void:
	if tipo != "fionda":
		return
	var pz := Vista2D.pezzo_evento(id)
	_colpi[pz] = int(_colpi.get(pz, 0)) + 1

func _giro() -> void:
	var bersagli := FiondeProva.bersagli(_tavolo)
	if bersagli.is_empty():
		print("FIONDA_FOTO nessuna fionda in questo tavolo: niente da fotografare")
		get_tree().quit(0)
		return
	var lati: Dictionary = FiondeProva.per_lato(bersagli)
	if Vector2(lati["sinistra"]["p"]).is_equal_approx(Vector2(lati["destra"]["p"])):
		print("FIONDA_FOTO il tavolo ha UNA sola fionda: la prova la colpisce a turno come se fossero due lati")
	var presi := 0
	var mancati := 0
	for g in range(1, _giri + 1):
		var t0 := Time.get_ticks_msec()
		var lato := "sinistra" if g % 2 == 1 else "destra"
		var f: Dictionary = lati[lato]
		# partita in corso: se la pallina precedente è finita (o il gioco è in attesa) si riparte, altrimenti le foto
		# sarebbero coperte dal menu d'attesa
		if _regole.stato != RegoleBase.GIOCO:
			_regole.nuova_partita()
		_tavolo.togli_tutte()
		await _due_fotogrammi()
		var riposo := await _scatta(f, lato, g, "riposo", null)
		var p: Vector2 = Vector2(f["p"]) + Vector2(f["n"]) * DISTANZA
		var v: Vector2 = -Vector2(f["n"]) * VEL
		var prima := int(_colpi.get(str(f["id"]), 0))
		_tavolo.genera_pallina(p, v)
		print("FIONDA_FOTO tiro lato=%s giro=%d id=%s da=%s verso la gomma a %.0f mm/s" % [lato, g, str(f["id"]),
			str(p.round()), VEL])
		if not await _aspetta_colpo(str(f["id"]), prima):
			mancati += 1
			print("FIONDA_FOTO lato=%s giro=%d fotogramma=- pixel_cambiati_rispetto_a_riposo=0 (colpo non arrivato in %.1f s)" % [lato, g, ATTESA_COLPO])
		else:
			presi += 1
			if _stallo_ms > 0:
				OS.delay_msec(_stallo_ms)          # R14E2: un fotogramma lento subito dopo il colpo
			# R14E2: per ogni posa della molla, quanti fotogrammi DISEGNATI è stata a schermo (deve essere almeno 3)
			var vis: Dictionary = {}
			for nome in _pose_del_pezzo(str(f["id"])):
				vis[nome] = 0
			# i fotogrammi si PRENDONO di seguito (uno per fotogramma disegnato: è il tempo che conta per una posa di
			# 20 ms) e SOLO DOPO si salvano e si confrontano: salvare e contare dentro il ciclo rallentava la presa
			# fino a perdere la posa della gomma (misurato: dopo 2 fotogrammi non cambiava più niente).
			var prese: Array[Image] = []
			for fotogramma in FOTOGRAMMI:
				prese.append(await _cattura(f))
				for nome in vis:
					if _posa_visibile(nome):
						vis[nome] = int(vis[nome]) + 1
			for nome in vis:
				print("FIONDA_POSA lato=%s giro=%d nome=%s fotogrammi_visibili=%d di %d" % [lato, g, nome, int(vis[nome]), FOTOGRAMMI])
			for fotogramma in FOTOGRAMMI:
				_salva(prese[fotogramma], lato, g, str(fotogramma), riposo)
		# il tiro successivo parte OGNI secondi dopo l'inizio di questo
		var resto := OGNI - (Time.get_ticks_msec() - t0) / 1000.0
		if resto > 0.0:
			await get_tree().create_timer(resto).timeout
	print("FIONDA_FOTO riepilogo giri=%d colpi_presi=%d colpi_mancati=%d cartella=%s" % [_giri, presi, mancati,
		ProjectSettings.globalize_path(CARTELLA)])
	get_tree().quit(0)

## Aspetta l'evento «fionda» del pezzo `id` (più di quelli già arrivati), al massimo ATTESA_COLPO secondi di gioco.
func _aspetta_colpo(id: String, prima: int) -> bool:
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	for i in int(maxf(1.0, ATTESA_COLPO / dt)):
		await get_tree().physics_frame
		if int(_colpi.get(id, 0)) > prima:
			return true
	return false

func _due_fotogrammi() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

## R14E2: i nomi delle pose «appare» che reagiscono a questo pezzo (le immagini della molla disegnate dallo script).
func _pose_del_pezzo(id: String) -> Array:
	var out: Array = []
	var vista = _main.get("vista")
	if vista == null:
		return out
	for g in vista._giochi:
		var de: Dictionary = g[1]
		if str(de.get("anim", "")) != "appare":
			continue
		for i in str(de.get("reagisce_id", "")).split(","):
			if str(i).get_slice("#", 0) == id:
				out.append(str(de.get("nome", "")))
				break
	return out

## R14E2: la posa con questo nome è a schermo in questo fotogramma disegnato?
func _posa_visibile(nome: String) -> bool:
	var vista = _main.get("vista")
	if vista == null:
		return false
	for g in vista._giochi:
		var de: Dictionary = g[1]
		if str(de.get("nome", "")) != nome:
			continue
		var sp: Sprite2D = g[0]
		return sp.is_visible_in_tree()
	return false

## Ritaglio della fionda preso dall'immagine che va a schermo (un fotogramma disegnato).
func _cattura(f: Dictionary) -> Image:
	await RenderingServer.frame_post_draw
	_ultima = get_viewport().get_texture().get_image()
	var r := _zona_px(f["zona"], _ultima)
	return _ultima.get_region(r) if r.size.x > 0 and r.size.y > 0 else _ultima

## Foto del ritaglio della fionda: la salva, conta i pixel cambiati rispetto a quella a riposo e stampa la riga.
func _scatta(f: Dictionary, lato: String, giro: int, quale: String, riposo: Image) -> Image:
	var rit := await _cattura(f)
	if quale == "riposo":
		# da dove viene il ritaglio: zona sul tavolo, pixel dell'immagine a schermo, finestra e zoom (per il rapporto)
		print("FIONDA_ZONA lato=%s giro=%d id=%s mm=%s ritaglio_px=%s immagine=%s visibile=%s finestra=%s zoom=%.3f" % [
			lato, giro, str(f["id"]), str(f["zona"]), str(_zona_px(f["zona"], _ultima)), str(_ultima.get_size()),
			str(get_viewport().get_visible_rect().size), str(DisplayServer.window_get_size()),
			get_viewport().get_canvas_transform().get_scale().x])
	_salva(rit, lato, giro, quale, riposo)
	return rit

## Salva il ritaglio in user://prova_fionde e stampa «FIONDA_FOTO … pixel_cambiati_rispetto_a_riposo=N».
func _salva(rit: Image, lato: String, giro: int, quale: String, riposo: Image) -> void:
	rit.save_png(CARTELLA.path_join("%s_%d_%s.png" % [lato, giro, quale]))
	var cambi := 0 if riposo == null else _pixel_cambiati(rit, riposo)
	print("FIONDA_FOTO lato=%s giro=%d fotogramma=%s pixel_cambiati_rispetto_a_riposo=%d" % [lato, giro, quale, cambi])

## Riquadro (mm) della zona → pixel dell'immagine: la stessa conversione di tools/prova_ordine_disegno.gd (la foto può
## essere più grande o più piccola della finestra: con --risoluzione=720 la finestra logica è 720 di larghezza).
func _zona_px(zona: Rect2, img: Image) -> Rect2i:
	var vis := get_viewport().get_visible_rect().size
	if vis.x <= 0.0 or img == null:
		return Rect2i()
	var k := float(img.get_width()) / vis.x
	var xf := get_viewport().get_canvas_transform()
	var a: Vector2 = xf * zona.position * k
	var b: Vector2 = xf * (zona.position + zona.size) * k
	var r := Rect2(a, b - a).abs()
	var x0 := clampi(int(floor(r.position.x)), 0, img.get_width() - 1)
	var y0 := clampi(int(floor(r.position.y)), 0, img.get_height() - 1)
	var x1 := clampi(int(ceil(r.position.x + r.size.x)), x0 + 1, img.get_width())
	var y1 := clampi(int(ceil(r.position.y + r.size.y)), y0 + 1, img.get_height())
	return Rect2i(x0, y0, x1 - x0, y1 - y0)

## Quanti pixel del ritaglio sono cambiati rispetto a quello a riposo (|Δr|+|Δg|+|Δb| > SOGLIA_PIXEL).
func _pixel_cambiati(a: Image, b: Image) -> int:
	if a == null or b == null or a.get_size() != b.get_size():
		return 0
	var ia := a
	var ib := b
	if ia.get_format() != Image.FORMAT_RGBA8:
		ia = a.duplicate()
		ia.convert(Image.FORMAT_RGBA8)
	if ib.get_format() != Image.FORMAT_RGBA8:
		ib = b.duplicate()
		ib.convert(Image.FORMAT_RGBA8)
	var da := ia.get_data()
	var db := ib.get_data()
	if da.size() != db.size():
		return 0
	var soglia := int(round(SOGLIA_PIXEL * 255.0))
	var n := 0
	var i := 0
	while i + 3 < da.size():
		if absi(da[i] - db[i]) + absi(da[i + 1] - db[i + 1]) + absi(da[i + 2] - db[i + 2]) > soglia:
			n += 1
		i += 4
	return n
