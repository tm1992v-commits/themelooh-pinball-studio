# SPDX-License-Identifier: GPL-3.0-or-later
## FOTO PRIMA/DOPO DELL'INCLINAZIONE (compito I, 21/12/2026).
## Disegna il bumper di t3_complesso nello stile Godot (PittorePezzi) due volte, alla stessa scala e con lo stesso
## inquadramento, su fondo trasparente:
##  - PRIMA: inclinazione forzata a (0, -0.45) mm/mm (il vecchio K scelto a mano, 24°);
##  - DOPO: inclinazione dalla camera di VUPIICS (VistaCamera: per t3, senza cottura, la visuale dei kit 12°).
## Serve al foglio strumenti_privati/compiti/foto_I/bumper.png (con il bumper di VUPIICS in gioco accanto).
## Uso: godot --path . res://tools/foto_inclinazione.tscn -- --uscita=CARTELLA [--scala=3]
## (finestra: rasterizza in SubViewport; le immagini si salvano in <uscita>/prima.png e <uscita>/dopo.png)
extends Node

const PittorePezzi := preload("res://addons/themelooh_pinball_studio/grafica/pittore_pezzi.gd")
const LATO := Vector2i(400, 380)
const BASE := Vector2(200.0, 270.0)      # dove sta il centro della base del bumper nel riquadro (pixel)

class Tela extends Node2D:
	var lavoro: Callable
	func _draw() -> void:
		if lavoro.is_valid():
			lavoro.call(self)

func _arg(nome: String, dif := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + nome + "="):
			return a.substr(nome.length() + 3)
	return dif

func _foto(pezzo: Dictionary, desc: Dictionary, scala: float) -> Image:
	var vp := SubViewport.new()
	vp.size = LATO
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var tela := Tela.new()
	tela.lavoro = func(t):
		PittorePezzi.disegna(t, "bumper", pezzo, desc, Transform2D(0.0, Vector2(scala, scala), 0.0, BASE))
	vp.add_child(tela)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	return img

func _ready() -> void:
	await get_tree().process_frame
	var uscita := _arg("uscita", "/tmp/foto_I")
	DirAccess.make_dir_recursive_absolute(uscita)
	var scala := float(_arg("scala", "3"))
	var desc: Dictionary = FileTavolo.leggi("res://addons/themelooh_pinball_studio/tavoli/benchmark/t3_complesso.tavolo")
	var pezzo: Dictionary = (desc["bumper"][0] as Dictionary).duplicate(true)
	pezzo["pos"] = Vector2.ZERO             # la base del bumper al centro del riquadro (BASE)
	print("bumper di t3: %s raggio %.1f altezza 3d %.1f mm" % [str(pezzo["id"]), float(pezzo["raggio"]), PittorePezzi.altezza("bumper", pezzo)])
	# PRIMA: il vecchio numero a mano (K = 0.45 mm di cima per mm di altezza)
	VistaCamera.forza(Vector2(0.0, -0.45))
	var prima := await _foto(pezzo, desc, scala)
	print("PRIMA: inclinazione forzata K = 0.45 -> su(34 mm) = %s mm = %s px (scala %.1f)" % [
		str(PittorePezzi.su(34.0)), str(PittorePezzi.su(34.0) * scala), scala])
	prima.save_png(uscita.path_join("prima.png"))
	# DOPO: l'inclinazione dalla camera di VUPIICS (per t3: visuale dei kit)
	VistaCamera.togli_forzatura()
	var dopo := await _foto(pezzo, desc, scala)
	print("DOPO: dalla camera di VUPIICS -> inclinazione %s mm/mm, su(34 mm) = %s mm = %s px" % [
		str(VistaCamera.vettore(desc)), str(PittorePezzi.su(34.0)), str(PittorePezzi.su(34.0) * scala)])
	dopo.save_png(uscita.path_join("dopo.png"))
	print("FOTO_INCLINAZIONE: scritte %s/prima.png e dopo.png (%dx%d, base a %s, %.1f px/mm)" % [
		uscita, LATO.x, LATO.y, str(BASE), scala])
	get_tree().quit(0)
