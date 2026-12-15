# SPDX-License-Identifier: GPL-3.0-or-later
## Foto di una PARTITA AUTOMATICA vera (02/12/2026): una foto della finestra ogni --ogni secondi (0,2) quando almeno una pallina sta nella
## zona scelta (--zona=alta = metà alta del tavolo, bassa = fascia in fondo (y > 0,78 dell'altezza, l'apron con le scritte),
## tutta = sempre), fino a --n foto (40). Serve a guardare con gli occhi come si vede la pallina
## sotto dischi, rampe e coperture. Salva anche un elenco (foto.txt) con la posizione delle palline in ogni foto.
## Uso: godot --path . res://tools/foto_partita.tscn -- --tavolo_file=F --foto_dir=CARTELLA [--n=40] [--ogni=0.2] [--zona=alta] [--max_secondi=300]
extends Node

## true se la pallina è nella zona chiesta: alta (metà alta), bassa (fascia dell'apron, in fondo) o tutta.
func _in_zona(b: Node2D, zona: String, dim: Vector2) -> bool:
	match zona:
		"tutta":
			return true
		"bassa":
			return b.global_position.y > dim.y * 0.78
		_:
			return b.global_position.y < dim.y * 0.5

func _ready() -> void:
	var main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var t: TavoloFisico = main.tavolo
	main.regole.salva_record = false
	t.autoplay = true
	main.regole.nuova_partita()
	var dim: Vector2 = main.desc["dimensioni"]
	var cartella := Parametri.arg("foto_dir")
	DirAccess.make_dir_recursive_absolute(cartella)
	var n_max := int(Parametri.arg("n")) if Parametri.arg("n") != "" else 40
	var ogni := float(Parametri.arg("ogni")) if Parametri.arg("ogni") != "" else 0.2
	var zona := Parametri.arg("zona") if Parametri.arg("zona") != "" else "alta"
	var max_s := float(Parametri.arg("max_secondi")) if Parametri.arg("max_secondi") != "" else 300.0
	var elenco := ""
	var fatte := 0
	var t0 := Time.get_ticks_msec()
	var ultima := -99.0
	while fatte < n_max and (Time.get_ticks_msec() - t0) / 1000.0 < max_s:
		await get_tree().process_frame
		var ora := (Time.get_ticks_msec() - t0) / 1000.0
		if ora - ultima < ogni:
			continue
		var dentro: Array = []
		if int(ora) != int(ora - 0.05) and Parametri.argomenti.has("traccia"):
			print("FOTO_TRACCIA t=%.0f palline=%s" % [ora, str(t.palline.map(func(b): return b.global_position.round()))])
		for b in t.palline:
			if is_instance_valid(b) and _in_zona(b, zona, dim) and b.global_position.y > 0.0:
				dentro.append(b.global_position.round())
		if dentro.is_empty():
			continue
		ultima = ora
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(cartella.path_join("foto_%03d.png" % fatte))
		elenco += "foto_%03d t=%.1f palline=%s\n" % [fatte, ora, str(dentro)]
		fatte += 1
	var f := FileAccess.open(cartella.path_join("foto.txt"), FileAccess.WRITE)
	f.store_string(elenco)
	f.close()
	print("FOTO_PARTITA %d foto in %s" % [fatte, cartella])
	get_tree().quit(0 if fatte >= n_max else 1)
