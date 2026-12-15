# SPDX-License-Identifier: GPL-3.0-or-later
## Prova della molla di lancio (02/12/2026): partita vera (senza giocatore automatico) sul tavolo dato; tiene premuta la molla
## e scrive, a intervalli, quanto è carica (tavolo.carica), quale immagine cotta della molla si disegna (indice dei fotogrammi) e dove sta la
## molla del motore VPX; poi la lascia e segue la pallina. Con --foto_dir=CARTELLA salva anche le foto della zona della molla.
## Uso: godot --path . res://tools/prova_molla.tscn -- --tavolo_file=F --partita [--foto_dir=CARTELLA]
extends Node

var main: Node

func _ready() -> void:
	main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(2.0).timeout
	var t: TavoloFisico = main.tavolo
	var desc: Dictionary = main.desc
	var cotto_ok := Cotto.ha(desc["lancio"])
	print("MOLLA motore=%s cotto=%s immagini=%d f=%s" % [t.descrizione_motore(), cotto_ok, (desc["lancio"].get("cotto", {}).get("img", []) as Array).size(), str(desc["lancio"].get("cotto", {}).get("f", []))])
	print("MOLLA aspetta_molla=%s pallina_in_corsia=%s" % [t.aspetta_molla(), t.pallina_in_corsia != null])
	if t.pallina_in_corsia == null:
		main.regole.nuova_partita()
		await get_tree().create_timer(1.5).timeout
		print("MOLLA dopo nuova partita: aspetta_molla=%s" % t.aspetta_molla())
	var cartella := Parametri.arg("foto_dir")
	await _passo(t, desc, cartella, "riposo")
	t.inizia_carica()
	for i in 6:
		await get_tree().create_timer(0.2).timeout
		await _passo(t, desc, cartella, "carica_%d" % i)
	t.rilascia_carica()
	for i in 4:
		await get_tree().create_timer(0.1).timeout
		await _passo(t, desc, cartella, "dopo_%d" % i)
	get_tree().quit()

func _passo(t: TavoloFisico, desc: Dictionary, cartella: String, nome: String) -> void:
	var idx := Cotto.indice(desc["lancio"], t.carica) if Cotto.ha(desc["lancio"]) else -1
	var extra := ""
	if t is TavoloVPX and (t as TavoloVPX)._molla != null:
		var m = (t as TavoloVPX)._molla
		extra = " | molla del motore pos=%.1f (riposo %.1f)" % [m.pos, m.frame_end + m.rest_pos * m.frame_len]
	print("MOLLA %-10s carica=%.2f caricando=%s immagine=%d%s" % [nome, t.carica, t.caricando, idx, extra])
	if cartella != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(cartella.path_join(nome + ".png"))
