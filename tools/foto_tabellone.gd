# SPDX-License-Identifier: GPL-3.0-or-later
## R12A (09/12/2026): FOTO AUTOMATICHE DEL TABELLONE CON OGNI STILE (le bozze di `interfaccia/tabellone_stili.gd`).
##
## Per ogni stile prepara un tavolo d'appoggio (quello «base» dell'editor) con quel tabellone, avvia il gioco, mette un
## punteggio, la pallina 2 di 3 e la riga delle missioni, e salva la fascia alta dello schermo (il tabellone) in un PNG:
##   * «…_1_partita»: in partita, con punti, pallina e missioni;
##   * «…_2_messaggio»: con un messaggio grande (che, come in partita, prende il posto delle righe piccole).
## C'è anche la coppia «oggi» senza stile, per vedere che il tabellone di sempre non è cambiato.
## Uso: godot --path . res://tools/foto_tabellone.tscn -- --foto_dir=/tmp/r13a/foto
## Serve la finestra: in headless Godot non produce immagini (motore grafico finto), quindi questo strumento si lancia
## senza --headless (resta automatico: nessuno deve guardare lo schermo).
extends Node

const SCENA := "res://addons/themelooh_pinball_studio/scenes/main.tscn"

func _foto(cartella: String, nome: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("FOTO_TABELLONE: nessuna immagine (serve la finestra)")
		return
	var largo := float(get_viewport().get_visible_rect().size.x)
	var k := float(img.get_width()) / maxf(1.0, largo)
	var alto := clampi(int(150.0 * k), 1, img.get_height())
	img = img.get_region(Rect2i(0, 0, img.get_width(), alto))
	img.save_png(cartella.path_join(nome + ".png"))

func _ready() -> void:
	var cartella := Parametri.arg("foto_dir")
	if cartella == "":
		cartella = "/tmp/r13a/foto"
	DirAccess.make_dir_recursive_absolute(cartella)
	var base: Dictionary = load("res://addons/themelooh_pinball_studio/tavoli/base/layout_base.gd").descrizione()
	# --stili=oggi,matrice (facoltativo): solo questi; «oggi» = il tabellone di sempre, senza stile
	var stili: Array = [""]
	stili.append_array(TabelloneStili.nomi())
	var solo := Parametri.arg("stili")
	if solo != "":
		stili = []
		for s in solo.split(",", false):
			stili.append("" if s == "oggi" else s)
	var fatte := 0
	for nome in stili:
		var d := base.duplicate(true)
		var eti := "oggi" if str(nome) == "" else str(nome)
		if str(nome) != "":
			d["tabellone"] = {"stile": str(nome), "altezza": 150.0}
		var file := cartella.path_join("tavolo_%s.tavolo" % eti)
		if FileTavolo.salva(d, file) != OK:
			print("FOTO_TABELLONE: non riesco a scrivere ", file)
			continue
		Parametri.argomenti["tavolo_file"] = file
		var main = load(SCENA).instantiate()
		add_child(main)
		await get_tree().process_frame
		main.regole.salva_record = false
		main.regole.stato = RegoleBase.GIOCO
		main.regole.punti = 1234560
		main.regole.pallina = 2
		main.regole.palline_max = 3
		main.regole.moltiplicatore = 2
		for i in 3:
			await get_tree().process_frame
		await get_tree().create_timer(0.2).timeout
		await _foto(cartella, eti + "_1_partita")
		fatte += 1
		main.regole.messaggio.emit("MISSIONE IN CORSO", "colpisci i 3 bumper", 60.0)
		for i in 3:
			await get_tree().process_frame
		await get_tree().create_timer(0.1).timeout
		await _foto(cartella, eti + "_2_messaggio")
		fatte += 1
		# R13A: un punteggio a dieci cifre, per vedere che le cifre non arrivano ai due pulsanti rotondi
		main.regole.messaggio.emit("", "", 0.0)
		main.regole.punti = 9876543210
		for i in 3:
			await get_tree().process_frame
		await get_tree().create_timer(0.1).timeout
		await _foto(cartella, eti + "_3_diecicifre")
		fatte += 1
		remove_child(main)
		main.queue_free()
		await get_tree().process_frame
	print("FOTO_TABELLONE %d foto in %s" % [fatte, cartella])
	get_tree().quit(0 if fatte > 0 else 1)
