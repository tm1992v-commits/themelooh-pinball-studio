# SPDX-License-Identifier: GPL-3.0-or-later
## PROVA DELLA COLLISIONE COMANDATA (G6, 03/12/2026, passo a-3): un tiro VERO attraverso un pezzo, con la collisione
## ACCESA, poi SPENTA, poi RIACCESA, e infine SPENTA CON DURATA (400 ms), nei DUE motori (`--motore=editor|vpx`).
## Per un muro o una porta misura se la pallina rimbalza o passa; per una rampa se la pallina ci sale (entra nel binario).
## Le soglie sono dichiarate qui sotto e stampate: niente «a occhio». Salva 2 foto per caso in --foto_dir.
## Uso: godot --path . res://tools/prova_collisione.tscn -- --tavolo_file=F --pezzo=ID [--motore=editor|vpx]
##        [--foto_dir=DIR] [--vel=600] [--secondi=2]
## Esce con 1 se un caso non si comporta come deve, 2 se il pezzo non è comandabile col motore scelto.
extends Node

const PASSATO_MM := 2.0          # «passa»: la pallina supera la linea del pezzo di almeno 2 mm oltre il proprio raggio
const RIMBALZO_MM_S := 50.0      # «rimbalza»: dopo l'incontro va via dal pezzo a più di 50 mm/s
const RAGGIO := 13.5             # mm (solo per la soglia: il raggio vero lo dà il tavolo)
const MM := 0.53975              # mm per unità VPX (per stampare le quote della pallina)

var _foto := 0
var _cartella := ""
var _falliti: Array = []
var _ok := 0

func _ready() -> void:
	var desc := {}
	if Parametri.argomenti.has("tavolo_editor"):
		desc = _tavolo_prova()
	else:
		desc = FileTavolo.leggi(Parametri.arg("tavolo_file"))
	var pezzo := Parametri.arg("pezzo")
	if desc.is_empty() or pezzo == "":
		print("PROVA COLLISIONE: servono --tavolo_file=FILE --pezzo=ID")
		get_tree().quit(2)
		return
	var motore := Parametri.arg("motore")
	if motore == "":
		motore = "vpx" if str(desc.get("motore_fisico", "")) == "vpx" else "editor"
	var vel := float(Parametri.arg("vel")) if Parametri.arg("vel") != "" else 600.0
	var max_s := float(Parametri.arg("secondi")) if Parametri.arg("secondi") != "" else 2.0
	_cartella = Parametri.arg("foto_dir")
	if _cartella != "":
		DirAccess.make_dir_recursive_absolute(_cartella)
	# geometria del pezzo: per un muro/porta la linea, per una rampa l'imbocco
	var geo := _geometria(desc, pezzo)
	if geo.is_empty():
		print("PROVA COLLISIONE: pezzo «%s» non trovato nel tavolo (muri, rampe, porte)" % pezzo)
		get_tree().quit(2)
		return
	print("=== PROVA COLLISIONE: pezzo «%s», motore %s, velocità %.0f mm/s" % [pezzo, motore, vel])
	print("    soglie: passa = %.1f mm oltre il raggio, rimbalza = %.0f mm/s via dal pezzo" % [PASSATO_MM, RIMBALZO_MM_S])
	# motore: si forza quello chiesto in una COPIA del tavolo (il progetto vero non si tocca)
	desc["motore_fisico"] = "vpx" if motore == "vpx" else ""
	Parametri.argomenti.erase("motore_vpx")
	if not Parametri.argomenti.has("partita"):
		Parametri.argomenti["partita"] = ""
	var temp := OS.get_temp_dir().path_join("prova_collisione.tavolo")
	FileTavolo.salva(desc, temp)
	Parametri.argomenti["tavolo_file"] = temp
	var main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var t: TavoloFisico = main.tavolo
	if main.regole.has_method("salva_record"):
		main.regole.salva_record = false
	t.autoplay = false
	main.regole.nuova_partita()
	await get_tree().physics_frame
	print("    motore in uso: %s" % t.descrizione_motore())
	if not t.solidi.has(pezzo):
		print("PROVA COLLISIONE: «%s» non è un pezzo con collisione comandabile in questo motore (porte e rampe lo sono sempre; i muri che la pallina attraversa per altezza no)" % pezzo)
		get_tree().quit(2)
		return
	print("    collisione all'avvio: %s" % ("ACCESA" if t.solido_acceso(pezzo) else "SPENTA"))
	# lo stato iniziale è quello del tavolo (wallLoop e RcrocoUP partono spenti, Rsaveball e Ramp007 accesi): i casi
	# verificano che il gioco segua il COMANDO, qualunque sia il punto di partenza
	var iniziale: bool = t.solido_acceso(pezzo)
	var v_rampa := vel
	if geo["tipo"] == "rampa" and Parametri.arg("vel") == "":
		v_rampa = 1100.0          # velocità di prova per una rampa (gravità: ~0,65 m/s per 3 cm di salita)
		print("    rampa: velocità di prova %.0f mm/s" % v_rampa)
	# A) com'è all'avvio
	await _caso(t, geo, pezzo, "A stato iniziale (%s)" % ("acceso" if iniziale else "spento"), "", v_rampa, max_s, iniziale)
	# B) cambiato
	t.imposta_solido(pezzo, not iniziale)
	await _attendi_collisione(t, pezzo)
	await _caso(t, geo, pezzo, "B cambiato (%s)" % ("acceso" if not iniziale else "spento"), "", v_rampa, max_s, not iniziale)
	# C) tornato com'era
	t.imposta_solido(pezzo, iniziale)
	await _attendi_collisione(t, pezzo)
	await _caso(t, geo, pezzo, "C tornato (%s)" % ("acceso" if iniziale else "spento"), "", v_rampa, max_s, iniziale)
	# D) cambiato per 400 ms: il primo tiro passa, il secondo (dopo la scadenza) torna allo stato iniziale
	t.imposta_solido(pezzo, not iniziale, 400)
	await _caso(t, geo, pezzo, "D cambiato 400 ms (tiro subito)", "", v_rampa, max_s, not iniziale)
	await get_tree().create_timer(0.6).timeout
	await _caso(t, geo, pezzo, "D dopo 600 ms (il tempo è scaduto)", "", v_rampa, max_s, iniziale)
	print("")
	print("PROVA COLLISIONE: %d casi giusti, %d sbagliati%s" % [_ok, _falliti.size(), ("" if _falliti.is_empty() else " — " + str(_falliti))])
	get_tree().quit(0 if _falliti.is_empty() else 1)

## Aspetta che un cambio di collisione in attesa venga applicato (mai addosso a una pallina): al massimo 2 s.
func _attendi_collisione(t: TavoloFisico, pezzo: String) -> void:
	for i in 120:
		if not t.solidi_in_attesa().has(pezzo):
			return
		await get_tree().physics_frame

## Un caso: si toglie tutto, si spara la pallina verso il pezzo, si misura e si fotografa.
func _caso(t: TavoloFisico, geo: Dictionary, pezzo: String, nome: String, _x: String, vel: float, max_s: float, atteso_collisione: bool) -> void:
	t.togli_tutte()
	await get_tree().physics_frame
	var partenza: Vector2 = geo["partenza"]
	var verso: Vector2 = geo["verso"]
	await _foto_adesso("%s_0" % nome.replace(" ", "_"))       # foto PRIMA del tiro (non sposta la misura)
	var b = t.genera_pallina(partenza, verso * vel)
	if b == null:
		print("  %-38s PALLINA NON CREATA" % nome)
		_falliti.append(nome)
		return
	var inizio: float = _distanza(geo, b.global_position)
	var minimo := inizio
	var min_seg := 1e9
	var massimo_vel := 0.0
	var salita := false
	var passata := false
	var quota_max := 0.0
	var passi := int(max_s * 60.0)
	for i in passi:
		await get_tree().physics_frame
		if not is_instance_valid(b):
			break
		var d := _distanza(geo, b.global_position)
		minimo = minf(minimo, d)
		if Parametri.argomenti.has("traccia") and i % 5 == 0:
			var sul: String = "-"
			var qr := 0.0
			if b.sul_binario() and b.binario != null:
				sul = b.binario.nome
				qr = b.binario.altezza(clampf(b.posizione_binario(), 0.0, b.binario.lunghezza))
			print("      t=%4d ms pos=%s quota_pallina=%.1f mm binario=%s quota_rampa=%.1f mm vel=%s" % [
				i * 16, str(b.global_position.round()), float(b.altezza) * 1000.0, sul, qr, str(b.linear_velocity.round())])
		var ds := Geometry2D.get_closest_point_to_segment(b.global_position, geo["a"], geo["b"]).distance_to(b.global_position)
		min_seg = minf(min_seg, ds)
		# «passa» = è andata DALL'ALTRA PARTE dello spigolo mentre era ADDOSSO al pezzo (non un tiro che sbaglia di lato)
		if geo["tipo"] != "rampa" and d < -(RAGGIO + PASSATO_MM) and ds < 3.0 * RAGGIO:
			passata = true
		if geo["tipo"] == "rampa":
			var q = b.get("quota_vpx")
			if q != null:
				quota_max = maxf(quota_max, float(q))         # motore VPX: la pallina sale = la sua z cresce
			if b.sul_binario() and b.binario != null and b.binario.nome == pezzo:
				salita = true                                 # motore dell'editor: è entrata nel binario della rampa
		massimo_vel = maxf(massimo_vel, b.linear_velocity.dot(-verso))
	if quota_max > 40.0:
		salita = true          # z da 25 a oltre 40 unità VPX (≈8 mm in su): è salita sulla rampa
	var uscita := 0.0
	if is_instance_valid(b):
		uscita = b.linear_velocity.dot(-verso)
	await _foto_adesso("%s_1" % nome.replace(" ", "_"))
	var esito := ""
	var giusto := false
	if geo["tipo"] == "rampa":
		esito = "SALE sulla rampa" if salita else "NON sale (l'attraversa)"
		giusto = salita == atteso_collisione
		print("  %-38s %-26s misurato: sale %s | altezza massima raggiunta %.1f mm | velocità di ritorno %.0f mm/s" % [
			nome, esito, "sì" if salita else "no", quota_max * MM, massimo_vel])
	else:
		var toccato: bool = min_seg <= RAGGIO + 4.0
		if not toccato:
			esito = "NON INCONTRA IL PEZZO (prova non valida)"
			giusto = false
		else:
			esito = "PASSA" if passata else ("RIMBALZA" if uscita > RIMBALZO_MM_S else "SI FERMA addosso")
			giusto = passata != atteso_collisione
		print("  %-38s %-26s misurato: distanza minima dal pezzo %.1f mm (partiva da %.1f) | oltre la linea %.1f mm | velocità di ritorno %.0f mm/s" % [
			nome, esito, min_seg, inizio, minimo, uscita])
	if giusto:
		_ok += 1
		print("  %-38s OK (atteso: %s)" % ["", "collisione accesa" if atteso_collisione else "attraversabile"])
	else:
		_falliti.append(nome)
		print("  %-38s SBAGLIATO (atteso: %s)" % ["", "collisione accesa" if atteso_collisione else "attraversabile"])

## Geometria del pezzo: {"tipo": "muro"|"rampa", "a","b" (linea) oppure "partenza","verso" (rampa), "n" normale}
func _geometria(desc: Dictionary, id: String) -> Dictionary:
	for k in ["muri", "porte"]:
		for e in desc.get(k, []):
			if not e is Dictionary or str(e.get("id", "")) != id:
				continue
			var punti: PackedVector2Array = e.get("controllo", e.get("punti", PackedVector2Array()))
			if punti.size() < 2:
				return {}
			# il tratto più lungo: la pallina ci arriva di traverso, dal lato del piano (normale verso l'alto)
			var migliore := 0
			for i in range(1, punti.size()):
				if punti[i].distance_to(punti[i - 1]) > punti[migliore + 1].distance_to(punti[migliore]):
					migliore = i - 1
			var a: Vector2 = punti[migliore]
			var b: Vector2 = punti[migliore + 1]
			var n := (b - a).normalized().orthogonal()
			if n.y > 0.0:
				n = -n                              # verso il "sopra" del tavolo (il tavolo si guarda dall'alto in giù)
			var mezzo := (a + b) * 0.5
			return {"tipo": "muro", "a": a, "b": b, "n": n, "partenza": mezzo + n * maxf(30.0, 2.2 * RAGGIO), "verso": -n}
	for e in desc.get("rampe", []):
		if not e is Dictionary or str(e.get("id", "")) != id:
			continue
		var pts: Array = e.get("punti", [])
		if pts.size() < 2:
			return {}
		var p0: Vector2 = Vector2(pts[0].x, pts[0].y)
		var p1: Vector2 = Vector2(pts[1].x, pts[1].y)
		var d := (p1 - p0).normalized()
		return {"tipo": "rampa", "a": p0, "b": p0, "n": d, "partenza": p0 - d * 45.0, "verso": d}
	return {}

## Distanza con segno dalla linea del pezzo (positiva = lato da cui arriva la pallina).
func _distanza(geo: Dictionary, p: Vector2) -> float:
	return (p - (geo["a"] as Vector2)).dot(geo["n"])

func _foto_adesso(nome: String) -> void:
	if _cartella == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_cartella.path_join("collisione_%03d_%s.png" % [_foto, nome]))
	_foto += 1

## TAVOLO DI PROVA NOSTRO (nessun contenuto di terzi): un muro, una porta e una rampa, per provare la collisione
## comandata nel motore dell'editor. Stesso formato dei tavoli dell'editor.
func _tavolo_prova() -> Dictionary:
	var d := {}
	d["nome"] = "prova_collisione"
	d["titolo"] = "PROVA COLLISIONE"
	d["dimensioni"] = Vector2(600, 1000)
	d["campo"] = 590.0
	d["centro_x"] = 300.0
	d["raggio_pallina"] = 13.5
	d["colori"] = {}
	d["immagini"] = {}
	d["cartella_grafica"] = "res://addons/themelooh_pinball_studio/grafica/"
	d["muri"] = [
		# sponde (il tavolo è aperto in basso: lo scarico)
		{"id": "sponda", "tipo": "legno", "punti": PackedVector2Array([Vector2(0, 1060), Vector2(0, 0), Vector2(600, 0), Vector2(600, 1060)]), "livello": 0},
		# il muro da provare: una barra orizzontale a metà tavolo
		{"id": "muro_prova", "tipo": "metallo", "punti": PackedVector2Array([Vector2(150, 500), Vector2(450, 500)]), "livello": 0},
	]
	d["porte"] = [{"id": "porta_prova", "punti": PackedVector2Array([Vector2(150, 800), Vector2(450, 800)]), "livello": 0}]
	# la rampa da provare: sale da y=700 (quota 0) a y=560 (quota 45 mm), dritta verso l'alto
	d["rampe"] = [{"id": "rampa_prova", "punti": [Vector3(300, 700, 0), Vector3(300, 630, 20), Vector3(300, 560, 45)],
		"larghezza": 60.0, "mezze": [[0.0, 30.0], [1.0, 30.0]], "solida": true, "livello": 0, "livello_fine": 0}]
	d["rampe_solide"] = false
	d["lancio"] = {"pos": Vector2(598, 2000), "corsia_x": 597.0}
	d["cancello"] = [Vector2(595, 0), Vector2(595, 1)]
	d["bocca_rampa"] = 40.0
	d["palette"] = []
	d["paletta_angoli"] = Vector2(0.5, -0.5)
	d["fionde"] = []
	d["bumper"] = []
	d["bersagli"] = []
	d["bersagli_mobili"] = []
	d["buche"] = []
	d["passaggi"] = []
	d["deviatori"] = []
	d["spinner"] = []
	d["captive"] = []
	d["sensori"] = []
	d["elastici"] = []
	d["kickback"] = []
	d["campi"] = []
	d["inserti"] = []
	d["cancelli"] = []
	d["decorazioni"] = []
	d["lame"] = []
	d["nastri"] = []
	d["piani"] = []
	d["territori"] = []
	d["torrette"] = []
	d["mobili"] = []
	d["livelli"] = {}
	d["fisica"] = {}
	return d
