# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA IN PARTITA DEL MATTONCINO «RENDI ATTRAVERSABILE» E DEGLI EVENTI IN ATTESA (G6-D, 03/12/2026).
## Tavolo di prova NOSTRO (nessun contenuto di terzi): una barra solida, un sensore sopra di lei e una MISSIONE che, al
## passaggio sul sensore, rende la barra attraversabile per 2000 ms.
## FASE 1 — tiro SUBITO dopo l'inizio pallina (dentro la pausa di 1,5 s in cui nessuna missione è armata): l'evento del
##          sensore NON deve perdersi → la barra si apre lo stesso (difetto chiuso in G6-D).
## FASE 2 — con la missione armata: UN SOLO passaggio sul sensore apre la barra e la pallina PASSA.
## FASE 3 — passata la durata la barra è chiusa e la pallina NON passa (si ferma sopra la barra).
## Uso: godot --path . res://tools/prova_azione_solido.tscn -- [--foto_dir=DIR] [--vel=400]
## Esce con 1 se una delle tre fasi non si comporta come deve.
extends Node

const MURO_Y := 800.0
const SENS_Y := 600.0
const PARTENZA_Y := 500.0

var _foto := 0

func _ready() -> void:
	var vel := float(Parametri.arg("vel")) if Parametri.arg("vel") != "" else 400.0
	var foto_dir := Parametri.arg("foto_dir")
	if foto_dir != "":
		DirAccess.make_dir_recursive_absolute(foto_dir)
	var desc := _tavolo()
	var temp := OS.get_temp_dir().path_join("prova_azione_solido.tavolo")
	FileTavolo.salva(desc, temp)
	Parametri.argomenti["tavolo_file"] = temp
	var main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var t: TavoloFisico = main.tavolo
	main.regole.salva_record = false
	t.autoplay = false
	main.regole.nuova_partita()
	await get_tree().physics_frame
	print("=== PROVA AZIONE «RENDI ATTRAVERSABILE» (motore: %s)" % t.descrizione_motore())
	print("    barra y=%.0f mm, sensore y=%.0f mm, missione: attraversabile per 2000 ms, pallina da y=%.0f a %.0f mm/s" % [
		MURO_Y, SENS_Y, PARTENZA_Y, vel])
	# ---------------- FASE 1: l'evento arriva DURANTE la pausa di inizio pallina.
	# Qui NON si misura la barra (la regola «mai cambiare addosso a una pallina» la tiene chiusa finché la pallina è lì:
	# è giusto così). Si misura che l'evento NON sia andato perso: la missione deve risultare completata.
	t.togli_tutte()
	t.genera_pallina(Vector2(300, PARTENZA_Y), Vector2(0, vel))
	var t0 := t.t_gioco
	var fase1 := false
	var i1 := 0
	while t.t_gioco - t0 < 5.0 and i1 < 4000:
		await get_tree().physics_frame
		i1 += 1
		if main.regole.missioni.completate.has("m_solido"):
			fase1 = true
			break
	var dopo1 := t.t_gioco - t0
	print("  FASE 1 (tiro subito dopo l'inizio pallina, evento durante la pausa): missione %s dopo %.2f s → %s" % [
		"COMPLETATA" if fase1 else "non completata", dopo1,
		"l'evento del sensore non si è perso" if fase1 else "EVENTO PERSO"])
	# si toglie la pallina e si aspetta: la barra (aperta dalla missione) deve tornare com'era dopo la sua durata
	t.togli_tutte()
	await _attendi_gioco(t, 2.5)
	await _attendi_gioco(t, 1.6)          # pausa di inizio pallina: la missione si arma di nuovo
	# ---------------- FASE 2: missione armata, UN passaggio sul sensore deve aprire la barra e far passare la pallina
	t.togli_tutte()
	var b2 := t.genera_pallina(Vector2(300, PARTENZA_Y), Vector2(0, vel))
	var t2 := t.t_gioco
	var max2 := PARTENZA_Y
	var aperta2 := false
	var t_apertura := -1.0
	var i2 := 0
	while t.t_gioco - t2 < 2.5 and i2 < 4000:
		await get_tree().physics_frame
		i2 += 1
		if is_instance_valid(b2):
			max2 = maxf(max2, b2.global_position.y)
		if not aperta2 and not t.solido_acceso("muro_prova"):
			aperta2 = true
			t_apertura = t.t_gioco - t2
		if foto_dir != "" and i2 == 20:
			await _foto_adesso(foto_dir, "fase2")
	var fase2 := aperta2 and max2 > MURO_Y + 20.0
	print("  FASE 2 (missione armata): barra %s dopo %.2f s, y massima della pallina %.0f mm → %s" % [
		"APERTA" if aperta2 else "CHIUSA", t_apertura, max2, "PASSA" if max2 > MURO_Y + 20.0 else "NON passa"])
	# ---------------- FASE 3: passata la durata (2000 ms) la barra è chiusa: la pallina non passa
	var t3 := t.t_gioco
	while not t.solido_acceso("muro_prova") and t.t_gioco - t3 < 12.0:
		await get_tree().physics_frame
	var dopo3 := t.t_gioco - t3
	t.togli_tutte()
	var b3 := t.genera_pallina(Vector2(300, PARTENZA_Y), Vector2(0, vel))
	var max3 := PARTENZA_Y
	var i3 := 0
	while t.t_gioco - t3 < dopo3 + 1.5 and i3 < 4000:
		await get_tree().physics_frame
		i3 += 1
		if is_instance_valid(b3):
			max3 = maxf(max3, b3.global_position.y)
	var fase3 := max3 < MURO_Y - 5.0
	print("  FASE 3 (dopo la finestra, barra richiusa %.2f s dopo): y massima %.0f mm → %s" % [
		dopo3, max3, "NON passa" if fase3 else "PASSA (sbagliato)"])
	if foto_dir != "":
		await _foto_adesso(foto_dir, "fase3")
	var ok := fase1 and fase2 and fase3
	print("PROVA AZIONE: %s (%s)" % ["RIUSCITA" if ok else "FALLITA",
		"evento in attesa contato, un passaggio apre la barra, la pallina passa dentro la finestra e non dopo" if ok else "una fase non è quella attesa"])
	get_tree().quit(0 if ok else 1)

func _attendi_gioco(t: TavoloFisico, secondi: float) -> void:
	var t0 := t.t_gioco
	var i := 0
	while t.t_gioco - t0 < secondi and i < 4000:
		await get_tree().physics_frame
		i += 1

func _foto_adesso(cartella: String, nome: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(cartella.path_join("%02d_%s.png" % [_foto, nome]))
	_foto += 1

func _tavolo() -> Dictionary:
	var d := {}
	d["nome"] = "prova_azione_solido"
	d["titolo"] = "PROVA AZIONE SOLIDO"
	d["dimensioni"] = Vector2(600, 1000)
	d["campo"] = 590.0
	d["centro_x"] = 300.0
	d["raggio_pallina"] = 13.5
	d["colori"] = {}
	d["immagini"] = {}
	d["cartella_grafica"] = "res://addons/themelooh_pinball_studio/grafica/"
	d["muri"] = [
		{"id": "sponda", "tipo": "legno", "punti": PackedVector2Array([Vector2(0, 1060), Vector2(0, 0), Vector2(600, 0), Vector2(600, 1060)]), "livello": 0},
		{"id": "muro_prova", "tipo": "metallo", "punti": PackedVector2Array([Vector2(100, MURO_Y), Vector2(500, MURO_Y)]), "livello": 0},
	]
	d["sensori"] = [{"id": "s1", "pos": Vector2(300, SENS_Y), "dim": Vector2(300, 30), "dir": Vector2(0, 1), "gruppo": ""}]
	d["missioni"] = [{"id": "m_solido", "nome": "Apri la barra", "attiva": true,
		"fasi": [{"quando": {"tipo": "sensore"}, "volte": 1}],
		"premio": {"punti": 0, "solido_pezzo": "muro_prova", "solido_acceso": false, "solido_ms": 2000}}]
	d["lancio"] = {"pos": Vector2(598, 2000), "corsia_x": 597.0}
	d["cancello"] = [Vector2(595, 0), Vector2(595, 1)]
	d["bocca_rampa"] = 40.0
	d["paletta_angoli"] = Vector2(0.5, -0.5)
	for k in ["palette", "fionde", "bumper", "bersagli", "bersagli_mobili", "buche", "passaggi", "deviatori", "spinner",
			"captive", "elastici", "kickback", "campi", "inserti", "cancelli", "decorazioni", "lame", "nastri", "piani",
			"territori", "torrette", "mobili", "rampe", "porte"]:
		d[k] = []
	d["livelli"] = {}
	d["fisica"] = {}
	return d
