# SPDX-License-Identifier: GPL-3.0-or-later
## della libreria controlla che
##   1) si CREI (comando «aggiungi», lo stesso del clic nell'editor);
##   2) si VEDA davvero, nell'EDITOR e nel GIOCO (disegnato in una finestra vera: si contano i pixel cambiati rispetto
##      al tavolo senza il pezzo), in 3D e piatto, e che ogni BORDO (semplice, rilievo, neon) e l'intensità cambino il
##      disegno; anche la LUCE AMBIENTALE del tavolo;
##   3) FUNZIONI nel motore: una pallina tirata contro il pezzo produce l'effetto giusto (evento, rimbalzo, attrazione,
##      oppure passa sopra senza toccarlo per le immagini e le luci);
##      (aperta e chiusa davvero), senza errori e con il valore applicato.
## Ogni errore è segnalato con il nome del pezzo e la prova. Serve una finestra (non --headless):
##   godot --path . res://tests/test_collaudo.tscn
extends Node

var ok := 0
var falliti: Array[String] = []
var eventi: Array = []
var _img_prova := ""

const POS := Vector2(300, 520)
const StiliDiProva := preload("res://tests/stili_di_prova.gd")

## K5 revisione 2: nodo di prova che disegna dentro _draw (per misurare i pixel veri dei pezzi composti).
class TelaK5 extends Node2D:
	var lavoro: Callable
	func _draw() -> void:
		if lavoro.is_valid():
			lavoro.call(self)

func _render_k5(f: Callable, lato := 200) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(lato, lato)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var t := TelaK5.new()
	t.lavoro = f
	vp.add_child(t)
	t.queue_redraw()
	for i in 3:
		await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	vp.queue_free()
	return im

func _ready() -> void:
	_esegui.call_deferred()

func _prova(cond: bool, nome: String) -> void:
	if cond:
		ok += 1
		print("OK       ", nome)
	else:
		falliti.append(nome)
		print("FALLITO  ", nome)

func _esegui() -> void:
	await get_tree().process_frame
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.9, 0.2, 0.8))
	_img_prova = ProjectSettings.globalize_path("user://collaudo_immagine.png")
	img.save_png(_img_prova)
	# v0.30: SOLO_INCROCI=1 → solo le prove degli incroci (per lavorarci senza rifare tutto il collaudo)
	if OS.get_environment("SOLO_INCROCI") == "1":
		await _incroci_gioco()
		print("\n==== COLLAUDO: %d OK, %d FALLITI ====" % [ok, falliti.size()])
		get_tree().quit(0 if falliti.is_empty() else 1)
		return
	await _creazione_e_vista()
	await _giocattoli()
	await _bordi_e_luci()
	await _funzioni()
	await _varchi_piano()
	await _barra_mobile()
	await _incroci_gioco()
	await _pannello()
	await _schede_editor()
	await _luci_attesa()
	await _prova_dmd_shader()
	print("\n==== COLLAUDO: %d OK, %d FALLITI ====" % [ok, falliti.size()])
	for f in falliti:
		print("  FALLITO: ", f)
	get_tree().quit(0 if falliti.is_empty() else 1)

# ================================================================ R13B: le schede dell'editor
## R13B (10/12/2026): la scheda «Missioni» dell'editor era una STRISCIA: il riquadro delle schede restava al minimo di
## 150 px (scheda utile 119) e il suo contenuto era largo 1132 px contro 878 disponibili, quindi barra orizzontale e righe
## tagliate a destra. Ora il riquadro parte a circa il 40% del pannello e la tendina dei modelli si taglia. Qui si misura
## la finestra vera (l'editor si prende 1600x960 da solo).
func _schede_editor() -> void:
	# R13B: si misura a 1600x960, la misura con cui l'editor si apre da solo (la finestra della prova è 450x800 e
	# `DisplayServer.window_set_size` qui non viene applicata): l'editor, che è un Control, si mette dentro un riquadro
	# di 1600x960 e prende quella misura (segue il genitore, come la finestra vera).
	var riquadro := Control.new()
	riquadro.size = Vector2(1600, 960)
	add_child(riquadro)
	var e = load("res://addons/themelooh_pinball_studio/editor/editor.tscn").instantiate()
	riquadro.add_child(e)
	for i in 30:
		await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	var schede: TabContainer = e._schede
	var tab: Control = null
	for c in schede.get_children():
		if str(c.name) == "Missioni":
			tab = c
	if tab == null:
		_prova(false, "R13B schede: la scheda «Missioni» esiste")
		riquadro.queue_free()
		return
	schede.current_tab = tab.get_index()
	for i in 12:
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	var sc := tab as ScrollContainer
	var lista: Control = sc.get_child(0) as Control if sc != null else null
	_prova(schede.size.y >= 300.0, "R13B schede: il riquadro delle schede usa l'altezza del pannello (%.0f px, prima 150; finestra %s)" % [
		schede.size.y, str(riquadro.size)])
	_prova(tab.size.y >= 300.0, "R13B schede: la scheda Missioni è alta (%.0f px, prima 119)" % tab.size.y)
	_prova(lista != null and lista.size.x <= tab.size.x + 1.0,
		"R13B schede: il contenuto della scheda Missioni sta nella larghezza (%.0f px di contenuto, %.0f px di scheda; prima 1132 contro 878)" % [
			lista.size.x if lista != null else -1.0, tab.size.x])
	_prova(sc != null and sc.get_v_scroll_bar().visible, "R13B schede: la scheda Missioni ha la barra di scorrimento verticale")
	_prova(sc != null and not sc.get_h_scroll_bar().visible, "R13B schede: niente barra orizzontale (le righe non sono più larghe della scheda)")
	riquadro.queue_free()
	await get_tree().process_frame

# ================================================================ R13B: le luci in attesa sono identiche
## R13B (10/12/2026): la regia delle luci ora ricalcola SOLO le luci i cui ingressi sono cambiati (prima, con un effetto
## vivo — e in attesa lo spettacolo «spazzata» lo è quasi sempre — le ricalcolava tutte a ogni giro). La prova: si gioca
## in ATTESA con il controllo acceso (`_verifica`), che a ogni aggiornamento ricalcola TUTTE le luci da zero e confronta
## accensione e colore con quello che ha scritto l'aggiornamento per luce. Se si salta una luce che cambiava, il numero
## dei «diversi» sale: deve restare 0.
func _luci_attesa() -> void:
	# R13B: il tavolo di questa prova è costruito qui, con luci VERE del piano (inserti con il motore delle luci di VPX,
	# come quelli dei tavoli importati: raggio, colore, schema) sparse sul piano: il tavolo «base» da solo non ne ha
	# nessuna, e la prova non controllava niente (0 luci del piano).
	var q := ProgettoEditor.new()
	q.esegui({"comando": "nuovo", "modello": "base", "nome": "Luci in attesa"})
	var dim: Vector2 = q.desc.get("dimensioni", Vector2(634, 1240))
	for i in 12:
		q.esegui({"comando": "aggiungi", "tipo": "inserti", "pos": [dim.x * (0.2 + 0.6 * float(i % 4) / 3.0), dim.y * (0.15 + 0.7 * float(int(i / 4)) / 2.0)]})
	for ins in (q.desc.get("inserti", []) as Array):
		ins["luce_vpx"] = {"raggio": 60.0, "colore": 16711680, "intensita": 128.0, "fader": 1, "su": 0.05, "giu": 0.05,
			"schema": "", "intervallo": 0}
	var f := ProjectSettings.globalize_path("user://collaudo_luci.tavolo")
	if FileTavolo.salva(q.desc, f) != OK:
		_prova(false, "R13B luci in attesa: non riesco a scrivere il tavolo di prova")
		return
	Parametri.argomenti["tavolo_file"] = f
	Parametri.argomenti["verifica_luci"] = "1"
	var m = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(m)
	for i in 30:
		await get_tree().process_frame
	var regia = m.vista.regia if m.vista != null else null
	var piano := int((regia._lampade_piano as Array).size()) if regia != null else -1
	var nomi: Array = []
	var prima: Array = []
	if regia != null:
		for l in (regia._lampade_piano as Array):
			nomi.append(str(l["nome"]))
			prima.append(float(regia.accensione(str(l["nome"]))))
	# 6 s di attesa (lo spettacolo «spazzata» del tavolo): a ogni passo si guarda quante luci sono cambiate davvero, e la
	# regia, col controllo acceso, confronta il suo aggiornamento per luce col ricalcolo completo di tutte le luci.
	var mosse := 0
	for giro in 9:
		await get_tree().create_timer(0.7).timeout
		for k in nomi.size():
			var a := float(regia.accensione(str(nomi[k])))
			if absf(a - float(prima[k])) > 0.02:
				mosse += 1
			prima[k] = a
	var diversi := int(regia.diversi_luci) if regia != null else -1
	var controlli := int(regia.verifiche_luci) if regia != null else 0
	_prova(regia != null and piano >= 12 and controlli > 50 and mosse > 0 and diversi == 0,
		"R13B luci in attesa: aggiornamento per luce identico al ricalcolo completo (%d controlli, %d luci del piano, %d cambi visti, %d diversi)" % [
			controlli, piano, mosse, diversi])
	m.queue_free()
	await get_tree().process_frame

# ================================================================ aiuti
## Progetto nuovo con un solo pezzo del tipo dato (al centro). Restituisce [progetto, id] (id "" se non creato).
func _progetto_con(k: String, extra := {}) -> Array:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Collaudo"})
	if k == "":
		return [p, ""]
	var c := {"comando": "aggiungi", "tipo": k, "pos": [POS.x, POS.y]}
	match k:
		"muri":
			c["punti"] = [[POS.x - 100, POS.y], [POS.x + 100, POS.y]]
		"rampe":
			c["punti"] = [[POS.x, POS.y + 180], [POS.x, POS.y], [POS.x, POS.y - 150]]
		"nastri":
			c["punti"] = [[POS.x - 30, POS.y + 150], [POS.x - 30, POS.y - 100]]
		"decorazioni":
			c["file"] = _img_prova
	var r := p.esegui(c)
	if not r.get("ok", false):
		return [p, ""]
	for campo in extra:
		p.esegui({"comando": "imposta", "id": r["id"], "campo": campo, "valore": extra[campo]})
	return [p, str(r["id"])]

## Disegno dell'EDITOR in una finestra vera (400 × 800 px, tavolo intero).
func _foto_editor(p: ProgettoEditor) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(400, 800)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var v := VistaTavolo.new()
	v.progetto = p
	v.size = Vector2(400, 800)
	vp.add_child(v)
	v.griglia = false
	v.adatta()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	vp.queue_free()
	return im

## Disegno del GIOCO (stessa strada di GIOCA: file di prova → motore + regole + grafica), in una finestra vera.
func _foto_gioco(p: ProgettoEditor) -> Image:
	var f := ProjectSettings.globalize_path("user://collaudo.tavolo")
	p.salva_prova(f)
	var d := FileTavolo.leggi(f)
	d["luci"] = FileTavolo.LUCI_BASE
	var vp := SubViewport.new()
	vp.size = Vector2i(360, 760)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var t := TavoloFisico.new(d)
	vp.add_child(t)
	var r: RegoleBase = load(str(d.get("regole", FileTavolo.REGOLE_BASE))).new()
	vp.add_child(r)
	r.salva_record = false
	r.collega(t)
	var vista := Vista2D.new()
	vp.add_child(vista)
	vista.prepara(d, t, r)
	for i in 12:
		await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	vp.queue_free()
	return im

## v0.18.1: GIOCATTOLI. Un'immagine che reagisce al bumper e una che gira sempre, nel gioco vero.
func _giocattoli() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Giocattoli"})
	var rb := p.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [317, 300]})
	var r1 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [200, 500]})
	var r2 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [430, 500]})
	for r in [r1, r2]:
		p.esegui({"comando": "immagine", "id": r["id"], "file": _img_prova})
	p.esegui({"comando": "imposta", "id": r1["id"], "campo": "reagisce", "valore": "bumper"})
	p.esegui({"comando": "imposta", "id": r1["id"], "campo": "anim", "valore": "salta"})
	p.esegui({"comando": "imposta", "id": r2["id"], "campo": "sempre", "valore": "gira"})
	# 0.37 (catalogo B2/B3): una nascosta finché non c'è il multiball, una che ruota di 90° al bumper e resta,
	# una che si sposta di 40 mm alla fionda e torna dopo 0,3 s
	var r3 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [200, 650]})
	var r4 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [430, 650]})
	var r5 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [317, 750]})
	var r6 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [317, 850]})
	# R5 (03/12): un'immagine legata a UN pezzo (reagisce_id). Le fionde dei muri il motore le segnala come
	# «<id muro>#<n>» (un muro ha più tratti-fionda): la grafica deve riconoscere il pezzo anche con il «#n».
	var r7 := p.esegui({"comando": "aggiungi", "tipo": "decorazioni", "pos": [317, 950]})
	for r in [r3, r4, r5, r6, r7]:
		p.esegui({"comando": "immagine", "id": r["id"], "file": _img_prova})
	p.esegui({"comando": "imposta", "id": r3["id"], "campo": "mostra_modo", "valore": "multiball"})
	for kv in [["reagisce", "bumper"], ["anim", "ruota"], ["muovi_angolo", PI / 2.0], ["muovi_tempo", 0.2], ["muovi_resta", 0.0]]:
		p.esegui({"comando": "imposta", "id": r4["id"], "campo": kv[0], "valore": kv[1]})
	for kv in [["reagisce", "fionda"], ["anim", "sposta"], ["muovi_spost", [40, 0]], ["muovi_tempo", 0.1], ["muovi_resta", 0.3]]:
		p.esegui({"comando": "imposta", "id": r5["id"], "campo": kv[0], "valore": kv[1]})
	# 0.37 (IMP-001): appare per un momento, 0,2 s dopo il bumper, per 0,3 s (come un lampo o una posa della fionda)
	for kv in [["reagisce", "bumper"], ["anim", "appare"], ["muovi_ritardo", 0.2], ["muovi_tempo", 0.3]]:
		p.esegui({"comando": "imposta", "id": r6["id"], "campo": kv[0], "valore": kv[1]})
	# R5: legata alla fionda «muroprova» (il motore la segnala come «muroprova#0»): si sposta di 30 mm
	for kv in [["reagisce", "fionda"], ["reagisce_id", "muroprova"], ["anim", "sposta"], ["muovi_spost", [30, 0]],
			["muovi_tempo", 0.1], ["muovi_resta", 0.3]]:
		p.esegui({"comando": "imposta", "id": r7["id"], "campo": kv[0], "valore": kv[1]})
	var f := ProjectSettings.globalize_path("user://collaudo_giochi.tavolo")
	p.salva_prova(f)
	var d := FileTavolo.leggi(f)
	d["luci"] = FileTavolo.LUCI_BASE
	var vp := SubViewport.new()
	vp.size = Vector2i(360, 760)
	add_child(vp)
	var t := TavoloFisico.new(d)
	vp.add_child(t)
	var r: RegoleBase = load(str(d.get("regole", FileTavolo.REGOLE_BASE))).new()
	vp.add_child(r)
	r.salva_record = false
	r.collega(t)
	var vista := Vista2D.new()
	vp.add_child(vista)
	vista.prepara(d, t, r)
	await get_tree().process_frame
	_prova(vista._giochi.size() == 7, "giocattoli: sette immagini che si muovono nel gioco")
	var g6: Array = vista._giochi[5]
	_prova(not g6[0].visible, "immagini: «appare per un momento» è nascosta prima del colpo")
	var rot0: float = vista._giochi[1][0].rotation
	await get_tree().create_timer(0.3).timeout
	_prova(absf(vista._giochi[1][0].rotation - rot0) > 0.1, "giocattoli: quello «gira piano» gira")
	t.evento.emit("bumper", str(rb["id"]), Vector2(317, 300))
	await get_tree().process_frame
	_prova(vista.giocattoli_in_moto() == 3, "giocattoli: colpito il bumper, reagiscono solo i tre che aspettano il bumper")
	_prova(not g6[0].visible, "immagini: subito dopo il colpo non appare ancora (aspetta 0,2 s)")
	await get_tree().create_timer(0.3).timeout
	_prova(g6[0].visible, "immagini: dopo 0,3 s si vede")
	await get_tree().create_timer(0.4).timeout
	_prova(not g6[0].visible, "immagini: dopo il suo momento sparisce")
	var g3: Array = vista._giochi[2]
	var g4: Array = vista._giochi[3]
	var g5: Array = vista._giochi[4]
	_prova(not g3[0].visible, "immagini: quella «durante il multiball» è nascosta senza multiball")
	r.multiball = true                    # la partita lo ricalcola ogni fotogramma: si controlla subito
	vista._muovi_giocattoli(0.0)
	_prova(g3[0].visible, "immagini: col multiball si vede")
	r.multiball = false
	await get_tree().create_timer(0.4).timeout
	_prova(absf(g4[0].rotation - PI / 2.0) < 0.05, "immagini: al bumper ruota di 90° e resta (%.2f rad)" % g4[0].rotation)
	t.evento.emit("bumper", str(rb["id"]), Vector2(317, 300))
	await get_tree().create_timer(0.4).timeout
	_prova(absf(g4[0].rotation) < 0.05, "immagini: il bumper dopo la riporta indietro")
	var x0: float = g5[0].position.x
	t.evento.emit("fionda", "", Vector2(200, 900))
	await get_tree().create_timer(0.2).timeout
	_prova(absf(g5[0].position.x - x0 - 40.0) < 1.0, "immagini: alla fionda si sposta di 40 mm")
	await get_tree().create_timer(0.5).timeout
	_prova(absf(g5[0].position.x - x0) < 1.0, "immagini: dopo 0,3 s torna al suo posto")
	# R5: l'evento di un tratto-fionda arriva come «<pezzo>#<n>»: il giocattolo legato al pezzo deve reagire, e uno
	# legato a un ALTRO pezzo no (prima nessuno dei due: il confronto era sull'id intero, «muroprova#0» ≠ «muroprova»)
	var g7: Array = vista._giochi[6]
	var x7: float = g7[0].position.x
	t.evento.emit("fionda", "unaltromuro#0", Vector2(300, 950))
	await get_tree().create_timer(0.15).timeout
	_prova(absf(g7[0].position.x - x7) < 1.0, "immagini: la fionda di un ALTRO muro non muove quella legata a «muroprova»")
	t.evento.emit("fionda", "muroprova#0", Vector2(317, 950))
	await get_tree().create_timer(0.2).timeout
	_prova(absf(g7[0].position.x - x7 - 30.0) < 1.5, "immagini: la fionda del muro «muroprova#0» muove quella legata a «muroprova»")
	await get_tree().create_timer(0.4).timeout
	vp.queue_free()

## Quanti pixel sono diversi tra due immagini (differenza sensibile in un canale qualsiasi).
func _diversi(a: Image, b: Image) -> int:
	if a == null or b == null or a.get_size() != b.get_size():
		return -1
	var n := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.08:
				n += 1
	return n

# ================================================================ 1 e 2: si crea e si vede
func _creazione_e_vista() -> void:
	var vuoto: ProgettoEditor = _progetto_con("")[0]
	var ed0 := await _foto_editor(vuoto)
	var gi0 := await _foto_gioco(vuoto)
	for k in SchedeEditor.ORDINE:
		var pi := _progetto_con(k)
		var p: ProgettoEditor = pi[0]
		var id: String = pi[1]
		_prova(id != "" and p.trova(id).size() == 2, "%s: si crea" % k)
		if id == "":
			continue
		var de := _diversi(ed0, await _foto_editor(p))
		_prova(de > 6, "%s: si vede nell'editor (%d punti cambiati)" % [k, de])
		var dg := _diversi(gi0, await _foto_gioco(p))
		if k == "sensori":
			_prova(dg >= 0, "%s: nel gioco è invisibile (interruttore sotto il piano), %d punti" % [k, dg])
		else:
			_prova(dg > 6, "%s: si vede nel gioco (%d punti cambiati)" % [k, dg])
		if k in PittorePezzi.TIPI:
			var piatto := _progetto_con(k, {"aspetto": "piatto"})
			var dp := _diversi(await _foto_editor(p), await _foto_editor(piatto[0]))
			_prova(dp > 3, "%s: 3D e piatto si vedono diversi (%d punti)" % [k, dp])

# ================================================================ bordi, intensità, luce ambientale
func _bordi_e_luci() -> void:
	for k in PittorePezzi.TIPI:
		var base_img := await _foto_editor(_progetto_con(k)[0])
		for b in ["semplice", "rilievo", "neon"]:
			var pb := _progetto_con(k, {"bordo": b})
			var e: Dictionary = pb[0].pezzo(pb[1])
			var d := _diversi(base_img, await _foto_editor(pb[0]))
			_prova(str(e.get("bordo", "")) == b and d > 3, "%s: bordo «%s» impostato e visibile (%d punti)" % [k, b, d])
		var n1 := await _foto_editor(_progetto_con(k, {"bordo": "neon"})[0])
		var n2 := await _foto_editor(_progetto_con(k, {"bordo": "neon", "intensita_bordo": 2.5, "colore_bordo": [1, 0.1, 0.1, 1]})[0])
		_prova(_diversi(n1, n2) > 3, "%s: neon, colore e intensità cambiano il disegno" % k)
		var tolto := _progetto_con(k, {"bordo": "neon"})
		tolto[0].esegui({"comando": "imposta", "id": tolto[1], "campo": "bordo", "valore": ""})
		_prova(not tolto[0].pezzo(tolto[1]).has("bordo"), "%s: bordo tolto («nessuno»)" % k)
	# neon lungo la sponda (la parete laterale del flipper), anche nel gioco
	var ps := _progetto_con("")
	var g0 := await _foto_gioco(ps[0])
	ps[0].esegui({"comando": "imposta", "id": "sponda", "campo": "bordo", "valore": "neon"})
	ps[0].esegui({"comando": "imposta", "id": "sponda", "campo": "colore_bordo", "valore": [0.1, 1.0, 0.9, 1]})
	var dn := _diversi(g0, await _foto_gioco(ps[0]))
	_prova(dn > 50, "sponda: striscia neon lungo la parete, visibile nel gioco (%d punti)" % dn)
	# luce ambientale
	var pl := _progetto_con("bumper")
	var e0 := await _foto_editor(pl[0])
	var l0 := await _foto_gioco(pl[0])
	for da in ["alto", "basso", "lati", "ovunque"]:
		pl[0].esegui({"comando": "imposta_tavolo", "campo": "luce_da", "valore": da})
		pl[0].esegui({"comando": "imposta_tavolo", "campo": "luce_colore", "valore": [1.0, 0.3, 0.8, 1]})
		pl[0].esegui({"comando": "imposta_tavolo", "campo": "luce_intensita", "valore": 0.8})
		var de := _diversi(e0, await _foto_editor(pl[0]))
		var dg := _diversi(l0, await _foto_gioco(pl[0]))
		_prova(de > 50 and dg > 50, "luce ambientale «%s»: visibile nell'editor (%d) e nel gioco (%d)" % [da, de, dg])
	pl[0].esegui({"comando": "imposta_tavolo", "campo": "luce_da", "valore": "spenta"})
	_prova(PittorePezzi.luce_ambiente(pl[0].desc).is_empty(), "luce ambientale: si spegne")
	var r_err: Dictionary = pl[0].esegui({"comando": "imposta_tavolo", "campo": "luce_da", "valore": "sbagliato"})
	_prova(not r_err["ok"], "luce ambientale: valore sbagliato rifiutato con un messaggio")
	# luci del piano: ogni forma ha la sua sagoma e si vede diversa dal tondo
	var tondo := await _foto_editor(_progetto_con("inserti", {"dim": [30, 30]})[0])
	for fo in PittorePezzi.FORME_LUCE:
		if fo == "tondo":
			continue
		var df := _diversi(tondo, await _foto_editor(_progetto_con("inserti", {"dim": [30, 30], "forma": fo})[0]))
		_prova(df > 3, "luce «%s»: forma visibile e diversa dal tondo (%d punti)" % [fo, df])

# ================================================================ 3: funziona nel motore
func _funzioni() -> void:
	for k in SchedeEditor.ORDINE:
		var pi := _progetto_con(k)
		if pi[1] == "":
			continue
		var p: ProgettoEditor = pi[0]
		var e: Dictionary = p.pezzo(pi[1])
		var f := ProjectSettings.globalize_path("user://collaudo_f.tavolo")
		p.salva_prova(f)
		var d := FileTavolo.leggi(f)
		var t := TavoloFisico.new(d)
		add_child(t)
		eventi.clear()
		t.evento.connect(func(tipo, id, _q): eventi.append(tipo + ":" + id))
		await get_tree().physics_frame
		var esito := ""
		match k:
			"bumper", "elastici", "bersagli", "spinner", "cancelli":
				t.genera_pallina(POS + Vector2(0, 70), Vector2(0, -1000))
				var nome_ev: String = {"bumper": "bumper", "elastici": "elastico", "bersagli": "bersaglio", "spinner": "spinner", "cancelli": "cancello"}[k]
				esito = "evento «%s»" % nome_ev if await _aspetta(nome_ev + ":" + pi[1]) else "NESSUN evento «%s»" % nome_ev
				_prova(esito.begins_with("evento"), "%s: la pallina lo colpisce → %s" % [k, esito])
			"buche":
				t.genera_pallina(POS + Vector2(0, 40), Vector2(0, -250))
				var presa := await _aspetta("buca:" + pi[1])
				_prova(presa, "buche: la pallina entra nella buca")
			"sensori":
				t.genera_pallina(POS + Vector2(0, -60), Vector2(0, 700))
				_prova(await _aspetta("sensore:" + pi[1]), "sensori: la pallina che passa viene contata")
			"kickback":
				t.genera_pallina(POS + Vector2(0, -60), Vector2(0, 700))
				_prova(await _aspetta("kickback:" + pi[1]), "kickback: la pallina viene rimandata su")
			"fionde":
				var pts: Array = e["punti"]
				var a: Vector2 = pts[0]
				var b: Vector2 = pts[pts.size() - 1]
				var cen := (Vector2(pts[0]) + Vector2(pts[1]) + Vector2(pts[2])) / 3.0
				var nrm := (b - a).orthogonal().normalized()
				if nrm.dot((a + b) * 0.5 - cen) < 0.0:
					nrm = -nrm
				t.genera_pallina((a + b) * 0.5 + nrm * 45.0, -nrm * 900.0)
				_prova(await _aspetta("fionda:" + pi[1]), "fionde: la faccia di gomma spara la pallina")
			"muri":
				var bm := t.genera_pallina(POS + Vector2(0, 70), Vector2(0, -1000))
				await _passi(60)
				_prova(bm.global_position.y > POS.y, "muri: la pallina rimbalza (non passa)")
			"rampe":
				t.genera_pallina(POS + Vector2(0, 230), Vector2(0, -1700))
				_prova(await _aspetta("rampa_entrata:" + pi[1]), "rampe: la pallina entra nella rampa")
				t.queue_free()
				await _scenari_rampe_collegate()
				continue
			"nastri":
				var pareti: Array = d["muri"].filter(func(m): return str(m.get("da_nastro", "")) == pi[1])
				_prova(pareti.size() == 2, "nastri: il nastro a terra ha le sue due pareti nel motore")
			"campi":
				var bc := t.genera_pallina(POS + Vector2(45, 30), Vector2(0, -150))
				await _passi(60)
				_prova(bc.global_position.x < POS.x + 40.0, "campi: il pozzo attira la pallina")
			"palette":
				_prova(t.palette.has(pi[1]), "palette: la paletta esiste nel motore")
			"piani":
				t.queue_free()
				await _scenari_piano(p, pi[1])
				continue
			"inserti", "decorazioni":
				var bp := t.genera_pallina(POS + Vector2(0, 70), Vector2(0, -900))
				await _passi(30)
				_prova(bp.global_position.y < POS.y - 20.0, "%s: la pallina ci passa sopra (non tocca la fisica)" % k)
		t.queue_free()
		await get_tree().physics_frame

## Rampe collegate (v0.9.2): una prosegue nell'altra; due che partono dallo stesso punto = deviatore che alterna.
func _scenari_rampe_collegate() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Rampe"})
	var r1 := p.esegui({"comando": "aggiungi", "tipo": "rampe", "punti": [[300, 900], [300, 700], [300, 500]], "resta_alta": true})
	var r2 := p.esegui({"comando": "aggiungi", "tipo": "rampe", "punti": [[300, 500], [220, 420], [140, 600]]})
	_prova(p.pezzo(r1["id"]).get("prosegue_in", "") == r2["id"] and float(p.pezzo(r2["id"])["punti"][0].z) > 5.0, "rampe collegate: la seconda prosegue la prima (parte in alto)")
	var r3 := p.esegui({"comando": "aggiungi", "tipo": "rampe", "punti": [[300, 500], [380, 420], [460, 600]]})
	_prova(p.desc.get("deviatori", []).size() == 1 and not p.pezzo(r1["id"]).has("prosegue_in"), "rampe collegate: con due rampe nasce il deviatore")
	var f := ProjectSettings.globalize_path("user://collaudo_rampe.tavolo")
	p.salva_prova(f)
	var t := TavoloFisico.new(FileTavolo.leggi(f))
	add_child(t)
	eventi.clear()
	t.evento.connect(func(tipo, eid, _q): eventi.append(tipo + ":" + eid))
	await get_tree().physics_frame
	t.genera_pallina(Vector2(300, 950), Vector2(0, -2300))
	var prima := await _aspetta("rampa:" + r2["id"], 4.0) or await _aspetta("rampa:" + r3["id"], 0.1)
	var strada1 := "r2" if eventi.has("rampa:" + r2["id"]) else "r3"
	t.togli_tutte()
	eventi.clear()
	await _passi(5)
	t.genera_pallina(Vector2(300, 950), Vector2(0, -2300))
	var seconda := await _aspetta("rampa:" + r2["id"], 4.0) or await _aspetta("rampa:" + r3["id"], 0.1)
	var strada2 := "r2" if eventi.has("rampa:" + r2["id"]) else "r3"
	_prova(prima and seconda and strada1 != strada2, "rampe collegate: il deviatore manda la pallina una volta per strada (%s poi %s)" % [strada1, strada2])
	t.queue_free()
	await get_tree().physics_frame
	p.esegui({"comando": "sposta", "id": r3["id"], "di": [0, 200]})
	_prova(p.desc.get("deviatori", []).is_empty() and p.pezzo(r1["id"]).get("prosegue_in", "") == r2["id"] and float(p.pezzo(r3["id"])["punti"][0].z) == 0.0, "rampe collegate: spostando via una rampa il deviatore sparisce e lei torna a terra")

func _scenari_piano(p: ProgettoEditor, id: String) -> void:
	var n := int(p.pezzo(id).get("livello", 0))
	_prova(n > 0 and p.desc.get("livelli", {}).has(n), "piani: il piano diventa un livello del motore (livello %d)" % n)
	# pezzi dentro la forma: sul piano da soli; fuori: sul tavolo
	var rb := p.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [POS.x - 50, POS.y]})
	var rf := p.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [POS.x, POS.y + 300]})
	_prova(int(p.pezzo(rb["id"]).get("livello", 0)) == n and int(p.pezzo(rf["id"]).get("livello", 0)) == 0, "piani: il bumper dentro il piano ci sale da solo, quello fuori resta sul tavolo")
	p.esegui({"comando": "sposta", "id": rb["id"], "pos": [POS.x - 50, POS.y + 250]})
	_prova(int(p.pezzo(rb["id"]).get("livello", 0)) == 0, "piani: spostato fuori dal piano, il bumper torna sul tavolo")
	p.esegui({"comando": "sposta", "id": rb["id"], "pos": [POS.x - 50, POS.y]})
	# rampa che finisce sul piano, buca che manda su, buca sul piano che manda giù
	var rr := p.esegui({"comando": "aggiungi", "tipo": "rampe", "punti": [[POS.x + 60, POS.y + 420], [POS.x + 60, POS.y + 200], [POS.x + 60, POS.y + 30]]})
	var bs := p.esegui({"comando": "aggiungi", "tipo": "buche", "pos": [POS.x - 150, POS.y + 330], "valori": {"tipo": "passaggio", "uscita": [POS.x + 30, POS.y - 20], "uscita_dir": [0, -1], "uscita_vel": 200}})
	var bg := p.esegui({"comando": "aggiungi", "tipo": "buche", "pos": [POS.x + 50, POS.y - 40], "valori": {"tipo": "passaggio", "uscita": [POS.x - 150, POS.y + 380], "uscita_dir": [0, 1], "uscita_vel": 200}})
	_prova(int(p.pezzo(rr["id"]).get("livello_fine", 0)) == n, "piani: la rampa che finisce dentro il piano porta sul piano")
	_prova(int(p.pezzo(bg["id"]).get("livello", 0)) == n, "piani: la buca dentro il piano è sul piano")
	var f := ProjectSettings.globalize_path("user://collaudo_piano.tavolo")
	p.salva_prova(f)
	var d := FileTavolo.leggi(f)
	var t := TavoloFisico.new(d)
	add_child(t)
	eventi.clear()
	t.evento.connect(func(tipo, eid, _q): eventi.append(tipo + ":" + eid))
	await get_tree().physics_frame
	# 1) su dalla rampa
	var b1 := t.genera_pallina(Vector2(POS.x + 60, POS.y + 470), Vector2(0, -2200))
	await _passi(150)
	_prova(b1.livello == n, "piani: la pallina sale dalla RAMPA e arriva sul piano")
	t.togli_tutte()
	await _passi(3)
	# 2) sul piano colpisce il bumper del piano; un bumper del tavolo sotto non lo tocca
	var b2 := t.genera_pallina(Vector2(POS.x - 50, POS.y + 50), Vector2(0, -600))
	b2.imposta_livello(n, t.quota_livello(n))
	_prova(await _aspetta("bumper:" + rb["id"]), "piani: sul piano la pallina colpisce il bumper del piano")
	t.togli_tutte()
	await _passi(3)
	# 3) su dalla buca
	var b3 := t.genera_pallina(Vector2(POS.x - 150, POS.y + 300), Vector2(0, 150))
	var entrata := await _aspetta("passaggio_entrata:" + bs["id"], 2.0)
	var uscita := await _aspetta("passaggio_uscita:" + bs["id"] + "@via", 2.0)
	await _passi(3)
	_prova(entrata and uscita and b3.livello == n, "piani: la pallina sale dalla BUCA e riappare sul piano")
	t.togli_tutte()
	await _passi(3)
	# 4) giù dalla buca del piano
	var b4 := t.genera_pallina(Vector2(POS.x + 50, POS.y - 10), Vector2(0, -150))
	b4.imposta_livello(n, t.quota_livello(n))
	var giu := await _aspetta("passaggio_uscita:" + bg["id"] + "@via", 2.5)
	await _passi(3)
	_prova(giu and b4.livello == 0, "piani: dalla buca del piano la pallina scende sul tavolo")
	t.togli_tutte()
	await _passi(3)
	# 5) bordo chiuso: resta sul piano
	var b5 := t.genera_pallina(Vector2(POS.x - 60, POS.y + 40), Vector2(-900, 300))
	b5.imposta_livello(n, t.quota_livello(n))
	await _passi(90)
	_prova(b5.livello == n and Geometry2D.is_point_in_polygon(b5.global_position, PackedVector2Array(d["livelli"][n]["zona"])), "piani: col bordo chiuso la pallina resta sul piano")
	t.queue_free()
	await get_tree().physics_frame
	# 6) bordo aperto: cade giù
	p.esegui({"comando": "imposta", "id": id, "campo": "bordo_aperto", "valore": true})
	p.salva_prova(f)
	var d2 := FileTavolo.leggi(f)
	var t2 := TavoloFisico.new(d2)
	add_child(t2)
	eventi.clear()
	t2.evento.connect(func(tipo, eid, _q): eventi.append(tipo + ":" + eid))
	await get_tree().physics_frame
	var b6 := t2.genera_pallina(Vector2(POS.x - 60, POS.y + 40), Vector2(-900, 300))
	b6.imposta_livello(n, t2.quota_livello(n))
	await _passi(90)
	_prova(b6.livello == 0 and eventi.any(func(x): return str(x).begins_with("caduta_piano")), "piani: col bordo aperto la pallina cade giù sul tavolo")
	t2.queue_free()
	await get_tree().physics_frame

## v0.29: VARCHI nel bordo del piano, nel gioco vero: dal varco la pallina scende; dal lato chiuso no; con la rampa
## attaccata in discesa la pallina la prende; con quella in salita arriva sul piano.
func _tavolo_prova(p: ProgettoEditor, nome: String) -> TavoloFisico:
	var f := ProjectSettings.globalize_path("user://collaudo_%s.tavolo" % nome)
	p.salva_prova(f)
	var t := TavoloFisico.new(FileTavolo.leggi(f))
	add_child(t)
	eventi.clear()
	t.evento.connect(func(tipo, eid, _q): eventi.append(tipo + ":" + eid))
	await get_tree().physics_frame
	return t

func _varchi_piano() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Varchi"})
	var rp := p.esegui({"comando": "aggiungi", "tipo": "piani", "pos": [300, 400]})
	var id: String = rp["id"]
	var n := int(p.pezzo(id).get("livello", 0))
	var rv := p.esegui({"comando": "varco", "id": id, "pos": [200, 400], "larghezza": 50, "metti": ""})
	var pezzi: Array = p.desc["muri"].filter(func(m): return str(m.get("id", "")).begins_with(id + "@bordo"))
	_prova(rv.get("ok", false) and pezzi.size() == 1 and (p.desc["livelli"][n]["varchi"] as Array).size() == 1, "varco piano: il bordo si apre (un pezzo di bordo, un varco nel motore)")
	var t := await _tavolo_prova(p, "varco1")
	var b1 := t.genera_pallina(Vector2(260, 400), Vector2(-700, 0))
	b1.imposta_livello(n, t.quota_livello(n))
	await _passi(90)
	_prova(b1.livello == 0 and eventi.any(func(x): return str(x).begins_with("caduta_piano")), "varco piano: dal varco la pallina cade giù sul tavolo")
	t.togli_tutte()
	await _passi(3)
	var b2 := t.genera_pallina(Vector2(340, 400), Vector2(700, 0))
	b2.imposta_livello(n, t.quota_livello(n))
	await _passi(90)
	_prova(b2.livello == n, "varco piano: dal lato chiuso la pallina resta sul piano")
	t.queue_free()
	await get_tree().physics_frame
	# rampa che SCENDE attaccata al varco
	p.esegui({"comando": "chiudi_varco", "id": id, "indice": 0})
	var rg := p.esegui({"comando": "varco", "id": id, "pos": [200, 400], "larghezza": 50, "metti": "rampa_giu"})
	var rampa := p.pezzo(str(rg.get("id", "")))
	_prova(not rampa.is_empty() and int(rampa.get("livello", 0)) == n, "varco piano: la rampa in discesa parte dal piano")
	t = await _tavolo_prova(p, "varco2")
	var b3 := t.genera_pallina(Vector2(270, 400), Vector2(-900, 0))
	b3.imposta_livello(n, t.quota_livello(n))
	var entra := await _aspetta("rampa_entrata:" + str(rg["id"]), 1.5)
	await _passi(150)
	_prova(entra and b3.livello == 0, "varco piano: la pallina prende la rampa dal varco e scende sul tavolo")
	t.queue_free()
	await get_tree().physics_frame
	# rampa che SALE sul piano dal varco in basso
	var rs := p.esegui({"comando": "varco", "id": id, "pos": [300, 475], "larghezza": 50, "metti": "rampa_su"})
	var rampa2 := p.pezzo(str(rs.get("id", "")))
	_prova(not rampa2.is_empty() and int(rampa2.get("livello_fine", 0)) == n, "varco piano: la rampa in salita finisce sul piano")
	var inizio: Vector3 = rampa2["punti"][0]
	var verso := (Vector2(rampa2["punti"][1].x, rampa2["punti"][1].y) - Vector2(inizio.x, inizio.y)).normalized()
	t = await _tavolo_prova(p, "varco3")
	var b4 := t.genera_pallina(Vector2(inizio.x, inizio.y) - verso * 50.0, verso * 2200.0)
	await _passi(150)
	_prova(b4.livello == n, "varco piano: dalla rampa in salita la pallina arriva sul piano")
	t.queue_free()
	await get_tree().physics_frame
	p.esegui({"comando": "annulla"})
	_prova((p.pezzo(id).get("varchi", []) as Array).size() == 1 and p.pezzo(str(rs["id"])).is_empty(), "varco piano: un solo «annulla» toglie varco e rampa insieme")

## v0.30: INCROCI nel gioco vero. Test 1: un binario attraversa un nastro basso: senza regola la parte bassa della
## rampa (solida) chiude il nastro; con «passa sopra» la pallina passa sotto sul nastro E percorre la rampa fino in fondo.
## Test 2: una rampa passa sotto un'altra: la pallina la percorre tutta.
func _nastro_passa(p: ProgettoEditor, nome: String) -> bool:
	var t := await _tavolo_prova(p, nome)
	var b := t.genera_pallina(Vector2(140, 560), Vector2(1100, 0))
	var passato := false
	var max_x := 0.0
	for i in 150:
		await get_tree().physics_frame
		max_x = maxf(max_x, b.global_position.x)
		if b.global_position.x > 420.0:
			passato = true
			break
	print("   [%s] pallina sul nastro arriva a x = %.0f; pareti della rampa: %s" % [nome, max_x, str(t.pareti_rampe.map(func(pr): return [pr[0], pr[1], pr[2].map(func(l): return [Vector2(l[0]).round(), Vector2(l[l.size() - 1]).round()])]))])
	t.queue_free()
	await get_tree().physics_frame
	return passato

func _rampa_percorsa(p: ProgettoEditor, nome: String, id: String, da: Vector2, vel: Vector2) -> bool:
	var t := await _tavolo_prova(p, nome)
	t.genera_pallina(da, vel)
	var ok := await _aspetta("rampa:" + id, 3.0)
	t.queue_free()
	await get_tree().physics_frame
	return ok

func _incroci_gioco() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "IncrociGioco"})
	# nastro piatto orizzontale (corsia con due pareti) e binario a fili che lo attraversa, basso nell'incrocio
	p.esegui({"comando": "aggiungi", "id": "corsia", "tipo": "nastri", "punti": [[110, 560], [470, 560]], "larghezza": 46})
	p.esegui({"comando": "aggiungi", "id": "filo", "tipo": "rampe", "punti": [[320, 900], [320, 700], [320, 330]], "altezza_max": 30})
	p.esegui({"comando": "imposta", "id": "filo", "campo": "stile", "valore": "filo"})
	var chiave := ""
	for v in p.desc.get("_incroci", []):
		chiave = str(v["chiave"])
	_prova(chiave == "corsia|filo#0", "incroci gioco: il binario e il nastro piatto si incrociano (%s)" % chiave)
	var senza := await _nastro_passa(p, "inc0")
	p.esegui({"comando": "incroci_regola", "id": "filo", "modo": "sopra"})
	var z := 0.0
	for v in p.desc.get("_incroci", []):
		z = float(v["zb_gioco"])
	var con := await _nastro_passa(p, "inc1")
	_prova(not senza and con, "incroci gioco (test 1): con il binario basso il nastro è chiuso; «passa sopra» (%.0f mm) lo apre e la pallina passa sotto" % z)
	_prova(await _rampa_percorsa(p, "inc2", "filo", Vector2(320, 950), Vector2(0, -2300)), "incroci gioco (test 1): la pallina percorre il binario rialzato fino in fondo")
	# test 2: rampa che passa SOTTO un'altra rampa alta
	var q := ProgettoEditor.new()
	q.esegui({"comando": "nuovo", "modello": "base", "nome": "Sotto"})
	q.esegui({"comando": "aggiungi", "id": "alta", "tipo": "rampe", "punti": [[120, 520], [320, 520], [540, 520]], "altezza_max": 70})
	q.esegui({"comando": "aggiungi", "id": "bassa", "tipo": "rampe", "punti": [[320, 900], [320, 700], [320, 330]], "altezza_max": 50})
	q.esegui({"comando": "incroci_regola", "id": "bassa", "modo": "sotto"})
	var zz: Array = []
	for v in q.desc.get("_incroci", []):
		zz = [float(v["za_gioco"]), float(v["zb_gioco"]), str(v["conflitto"])]
	_prova(zz.size() == 3 and zz[2] == "" and zz[1] <= zz[0] - 31.5, "incroci gioco (test 2): la rampa bassa scende sotto quella alta (%s)" % str(zz))
	_prova(await _rampa_percorsa(q, "inc3", "bassa", Vector2(320, 950), Vector2(0, -2300)), "incroci gioco (test 2): la pallina percorre tutta la rampa che passa sotto")
	_prova(await _rampa_percorsa(q, "inc4", "alta", Vector2(70, 520), Vector2(2300, 0)), "incroci gioco (test 2): e anche quella che passa sopra")
	# test 3 e 4: due rampe alla STESSA ALTEZZA. X = ognuna resta sulla sua strada; comunicanti = deviatore
	var x := ProgettoEditor.new()
	x.esegui({"comando": "nuovo", "modello": "base", "nome": "Stessa"})
	x.esegui({"comando": "aggiungi", "id": "ra", "tipo": "rampe", "punti": [[120, 760], [320, 520], [520, 280]], "altezza_max": 45})
	x.esegui({"comando": "aggiungi", "id": "rb", "tipo": "rampe", "punti": [[520, 760], [320, 520], [120, 280]], "altezza_max": 45})
	x.esegui({"comando": "incrocio", "chiave": "ra|rb#0", "modo": "stesso"})
	var dir_a := (Vector2(320, 520) - Vector2(120, 760)).normalized()
	var parte := Vector2(120, 760) - dir_a * 45.0
	_prova(await _dove_finisce(x, "inc5", parte, dir_a * 2300.0) == "ra", "incroci gioco (test 3): incrocio a X, la pallina resta sulla sua rampa")
	x.esegui({"comando": "incrocio", "chiave": "ra|rb#0", "modo": "unito", "devia": "sempre"})
	_prova(not x.desc.get("innesti", []).is_empty(), "incroci gioco (test 4): l'incrocio comunicante diventa un innesto nel motore")
	_prova(await _dove_finisce(x, "inc6", parte, dir_a * 2300.0) == "rb", "incroci gioco (test 4): comunicanti, deviatore «sempre»: la pallina cambia strada")
	x.esegui({"comando": "incrocio", "chiave": "ra|rb#0", "devia": "alterna"})
	var t := await _tavolo_prova(x, "inc7")
	var finiti: Array = []
	for giro in 2:
		eventi.clear()
		t.genera_pallina(parte, dir_a * 2300.0)
		for i in 360:
			await get_tree().physics_frame
			if eventi.has("rampa:ra") or eventi.has("rampa:rb"):
				break
		finiti.append("ra" if eventi.has("rampa:ra") else ("rb" if eventi.has("rampa:rb") else "?"))
		t.togli_tutte()
		await _passi(5)
	t.queue_free()
	await get_tree().physics_frame
	_prova(finiti == ["ra", "rb"], "incroci gioco (test 4): deviatore «alterna»: una pallina per strada %s" % str(finiti))

func _dove_finisce(p: ProgettoEditor, nome: String, da: Vector2, vel: Vector2) -> String:
	var t := await _tavolo_prova(p, nome)
	t.genera_pallina(da, vel)
	var dove := "?"
	for i in 360:
		await get_tree().physics_frame
		for e in eventi:
			if str(e).begins_with("rampa:"):
				dove = str(e).trim_prefix("rampa:")
		if dove != "?":
			break
	t.queue_free()
	await get_tree().physics_frame
	return dove

## Barra orizzontale da (230,500) a (400,500): «sinistra» guardando da inizio a fine = sopra (y minore).
func _barra_mobile() -> void:
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "Barra"})
	var rb := p.esegui({"comando": "aggiungi", "tipo": "porte", "id": "barra", "punti": [[230, 500], [400, 500]],
		"valori": {"stile": "barra", "apre_con": "pallina", "lato_pallina": "sinistra", "tempo_aperta": 0.8}})
	_prova(rb.get("ok", false) and str(p.pezzo("barra").get("stile", "")) == "barra", "barra mobile: si aggiunge come porta con aspetto «barra»")
	var t := await _tavolo_prova(p, "barra1")
	var b1 := t.genera_pallina(Vector2(315, 420), Vector2(0, 900))
	await _passi(40)
	_prova(b1.global_position.y > 520.0, "barra mobile: la pallina che arriva dal lato scelto la apre e passa (y = %.0f)" % b1.global_position.y)
	t.togli_tutte()
	await _passi(320)          # la fisica va a 240 passi al secondo: 320 passi = 1,3 s (tempo_aperta 0,8 s)
	_prova(not t.porte_aperte["barra"], "barra mobile: si richiude da sola dopo il tempo scelto")
	var b2 := t.genera_pallina(Vector2(315, 600), Vector2(0, -1400))
	await _passi(60)
	_prova(b2.global_position.y > 505.0 and not t.porte_aperte["barra"], "barra mobile: dall'altro lato resta chiusa e la pallina rimbalza (y = %.0f)" % b2.global_position.y)
	t.queue_free()
	await get_tree().physics_frame
	# al LANCIO
	p.esegui({"comando": "imposta", "id": "barra", "campo": "apre_con", "valore": "lancio"})
	t = await _tavolo_prova(p, "barra2")
	_prova(not t.porte_aperte["barra"], "barra mobile «al lancio»: chiusa prima del lancio")
	t._segnala("lancio", "lancio", Vector2.ZERO)
	await _passi(2)
	_prova(t.porte_aperte["barra"], "barra mobile «al lancio»: si apre quando parte la pallina")
	t.queue_free()
	await get_tree().physics_frame
	# colpendo un PEZZO
	p.esegui({"comando": "imposta", "id": "barra", "campo": "apre_con", "valore": "colpo"})
	p.esegui({"comando": "imposta", "id": "barra", "campo": "pezzo", "valore": "bumper_x"})
	t = await _tavolo_prova(p, "barra3")
	t._segnala("bumper", "altro", Vector2.ZERO)
	await _passi(2)
	var chiusa_altro: bool = not t.porte_aperte["barra"]
	t._segnala("bumper", "bumper_x", Vector2.ZERO)
	await _passi(2)
	_prova(chiusa_altro and t.porte_aperte["barra"], "barra mobile «colpo»: si apre solo col pezzo scelto")
	t.queue_free()
	await get_tree().physics_frame

func _aspetta(ev: String, max_s := 1.5) -> bool:
	for i in int(max_s * 60.0):
		if eventi.has(ev):
			return true
		await get_tree().physics_frame
	return eventi.has(ev)

func _passi(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _pannello() -> void:
	var ed: Node = load("res://addons/themelooh_pinball_studio/editor/editor.tscn").instantiate()
	add_child(ed)
	await get_tree().process_frame
	for k in SchedeEditor.ORDINE:
		ed.progetto.esegui({"comando": "nuovo", "modello": "base", "nome": "Collaudo"})
		var pi := _progetto_con(k)
		if pi[1] == "":
			continue
		ed.progetto.desc = pi[0].desc
		var id: String = pi[1]
		ed.vista.seleziona(id)
		ed._ricostruisci_pannello = true
		ed._aggiorna_pannello()
		await get_tree().process_frame
		# ogni scelta: si provano tutte le voci
		var scelte: Array = ed._pannello.find_children("*", "OptionButton", true, false)
		var n_scelte := 0
		for ob in scelte:
			if not is_instance_valid(ob):
				continue
			for i in ob.item_count:
				if is_instance_valid(ob):
					ob.select(i)
					ob.item_selected.emit(i)
					n_scelte += 1
					await get_tree().process_frame
		ed.vista.seleziona(id)
		ed._ricostruisci_pannello = true
		ed._aggiorna_pannello()
		await get_tree().process_frame
		# ogni casella
		for cb in ed._pannello.find_children("*", "CheckBox", true, false):
			if is_instance_valid(cb):
				cb.button_pressed = not cb.button_pressed
				await get_tree().process_frame
		# il bordo neon per far comparire colore e intensità del bordo, poi la tavolozza di ogni colore
		if k in PittorePezzi.TIPI:
			ed.progetto.esegui({"comando": "imposta", "id": id, "campo": "bordo", "valore": "neon"})
		ed.vista.seleziona(id)
		ed._ricostruisci_pannello = true
		ed._aggiorna_pannello()
		await get_tree().process_frame
		var bottoni: Array = ed._pannello.find_children("*", "ColorPickerButton", true, false)
		var n_colori := 0
		var applicati := true
		for i in bottoni.size():
			var tutti: Array = ed._pannello.find_children("*", "ColorPickerButton", true, false)
			if i >= tutti.size():
				break
			var b: ColorPickerButton = tutti[i]
			var nuovo := Color(0.2, 0.9, 0.4) if i % 2 == 0 else Color(0.9, 0.3, 0.1)
			var pop: PopupPanel = b.get_popup()
			pop.popup_centered()
			await get_tree().process_frame
			b.color = nuovo
			pop.hide()
			await get_tree().process_frame
			await get_tree().process_frame
			n_colori += 1
			var e2: Dictionary = ed.progetto.pezzo(id)
			var trovato := false
			for campo in ["colore", "colore_2", "colore_bordo"]:
				if e2.get(campo) is Color and (e2[campo] as Color).is_equal_approx(nuovo):
					trovato = true
			applicati = applicati and trovato
		_prova(is_instance_valid(ed) and ed.progetto.trova(id).size() == 2, "%s: pannello: %d scelte, caselle e %d colori usati senza errori" % [k, n_scelte, n_colori])
		if n_colori > 0:
			_prova(applicati, "%s: ogni colore scelto nella tavolozza è applicato al pezzo" % k)
	# pannello del TAVOLO: colori, luce ambientale
	ed.progetto.esegui({"comando": "nuovo", "modello": "base", "nome": "Collaudo"})
	ed.vista.seleziona("")
	ed._ricostruisci_pannello = true
	ed._aggiorna_pannello()
	await get_tree().process_frame
	for ob in ed._pannello.find_children("*", "OptionButton", true, false):
		# K5: il menu della luce ambientale si riconosce dalle voci (non dal numero: il menu «Stile grafico» cresce
		# con gli stili trovati e può avere anche lui 5 voci)
		if is_instance_valid(ob) and ob.item_count == 5 and ob.get_item_text(0) == "spenta":
			ob.select(1)
			ob.item_selected.emit(1)          # luce ambientale dall'alto
			await get_tree().process_frame
			await get_tree().process_frame
	var cbt: Array = ed._pannello.find_children("*", "ColorPickerButton", true, false)
	for b in cbt:
		if is_instance_valid(b):
			b.get_popup().popup_centered()
			await get_tree().process_frame
			b.color = Color(0.3, 0.3, 0.9)
			b.get_popup().hide()
			await get_tree().process_frame
			await get_tree().process_frame
	_prova(is_instance_valid(ed) and not PittorePezzi.luce_ambiente(ed.progetto.desc).is_empty(), "tavolo: pannello con luce ambientale e %d colori usati senza errori" % cbt.size())
	# v0.17/v0.17.2: scheda Suoni e luci (spettacoli), pannello LICENZE e collezione con evoluzione
	ed.progetto.esegui({"comando": "spettacolo", "azione": "pronto", "da": "Festa"})
	ed._lista_regia.get_parent().get_parent().current_tab = ed._lista_regia.get_parent().get_index()
	ed._aggiorna_regia()
	await get_tree().process_frame
	for b in ed._lista_regia.find_children("*", "Button", true, false):
		if is_instance_valid(b) and b.text == "+ passo":
			b.pressed.emit()
			break
	await get_tree().process_frame
	await get_tree().process_frame
	_prova(is_instance_valid(ed) and ed.progetto.desc["spettacoli"]["Festa"]["passi"].size() == 5, "suoni e luci: spettacolo copiato e passo aggiunto dal pannello")
	ed._apri_licenze(true)
	await get_tree().process_frame
	_prova(is_instance_valid(ed) and ed._pannello.find_children("*", "Button", true, false).any(func(b): return b.text.begins_with("Scrivi il registro")), "licenze: il pannello si apre")
	ed._apri_licenze(false)
	ed.progetto.esegui({"comando": "missione_aggiungi"})
	ed.progetto.esegui({"comando": "missione_aggiungi"})
	ed._apri_schema()
	await get_tree().process_frame
	_prova(is_instance_valid(ed._schema) and ed._schema.visible, "schema delle missioni: si apre")
	ed._schema.queue_free()
	ed._apri_libreria_elementi()
	await get_tree().process_frame
	_prova(is_instance_valid(ed._finestra_lib) and ed._finestra_lib.visible, "I miei elementi: la finestra si apre")
	ed._finestra_lib.queue_free()
	ed.vista.mostra_collisioni = true
	ed.vista.queue_redraw()
	await get_tree().process_frame
	_prova(is_instance_valid(ed), "collisioni: le guide si disegnano senza errori")
	ed._apri_guida("licenze")
	await get_tree().process_frame
	_prova(is_instance_valid(ed._guida) and ed._guida.visible and ed._guida._indice.item_count > 0 and ed._guida._testo.get_parsed_text().contains("LICENZE"), "guida: si apre e trova «licenze»")
	ed._guida.hide()
	ed.progetto.esegui({"comando": "collezione", "azione": "aggiungi", "nome": "Uovo"})
	ed.progetto.esegui({"comando": "collezione", "azione": "aggiungi", "nome": "Drago"})
	ed.progetto.esegui({"comando": "collezione", "azione": "imposta", "indice": 0, "evolve_in": "ogg_2"})
	ed._apri_cz()
	await get_tree().process_frame
	_prova(is_instance_valid(ed) and ed._pannello.find_children("*", "SpinBox", true, false).size() >= 3, "collezione: pannello con l'evoluzione")
	# R12A (09/12/2026): scheda Aspetto con uno STILE del tabellone: anteprime e comandi come li usa il proprietario
	ed.progetto.esegui({"comando": "nuovo", "modello": "base", "nome": "Collaudo"})
	ed.progetto.esegui({"comando": "tabellone", "stile": "matrice"})
	ed.vista.seleziona("")
	ed._apri_menu(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var anteprime_ok: bool = ed._anteprime.size() == 2
	for a in ed._anteprime:
		anteprime_ok = anteprime_ok and is_instance_valid(a) and not (a as TabelloneStili.Anteprima).stile.is_empty()
	var n_colori: int = ed._pannello.find_children("*", "ColorPickerButton", true, false).size()
	# le modifiche come le manda il pannello: colore, grandezza, posizione di un altro pezzo, effetto
	ed._stile_tab_modifica("colori.punti", Color(0.3, 0.7, 0.5))
	ed._stile_tab_modifica("pezzi.punti.corpo", 60)
	ed._stile_pezzo = "record"
	ed._ricostruisci_pannello = true
	ed._aggiorna_pannello()
	await get_tree().process_frame
	ed._stile_tab_modifica("pezzi.record.y", 70)
	ed._stile_tab_modifica("effetto", "alone")
	await get_tree().process_frame
	var mod_tab := TabelloneStili.modifiche_di(ed.progetto.desc)
	var st_tab := TabelloneStili.per_tavolo(ed.progetto.desc)
	_prova(is_instance_valid(ed) and anteprime_ok and n_colori >= 5 and mod_tab.size() == 4
		and str(st_tab["effetto"]) == "alone" and is_equal_approx(Vector2(st_tab["pezzi"]["record"]["pos"]).y, 70.0),
		"tabellone: la scheda Aspetto con uno stile mostra le anteprime e applica le modifiche (%d colori, %d modifiche)" % [n_colori, mod_tab.size()])
	# un colore scelto dalla tavolozza del pannello (apre, sceglie, chiude) finisce nello stile
	var bottoni_tab: Array = ed._pannello.find_children("*", "ColorPickerButton", true, false)
	if bottoni_tab.size() > 0 and is_instance_valid(bottoni_tab[0]):
		var b: ColorPickerButton = bottoni_tab[0]
		var pop: PopupPanel = b.get_popup()
		pop.popup_centered()
		await get_tree().process_frame
		b.color = Color(0.9, 0.2, 0.6)
		pop.hide()
		await get_tree().process_frame
		await get_tree().process_frame
	var col_fondo = TabelloneStili.modifiche_di(ed.progetto.desc).get("colori.fondo")
	_prova(is_instance_valid(ed) and col_fondo is Color and (col_fondo as Color).is_equal_approx(Color(0.9, 0.2, 0.6)),
		"tabellone: il colore dello sfondo scelto dalla tavolozza del pannello entra nello stile")
	# «Torna allo stile originale»
	var tornato := false
	for b in ed._pannello.find_children("*", "Button", true, false):
		if is_instance_valid(b) and b.text == "Torna allo stile originale":
			b.pressed.emit()
			tornato = true
			break
	await get_tree().process_frame
	await get_tree().process_frame
	_prova(is_instance_valid(ed) and tornato and TabelloneStili.modifiche_di(ed.progetto.desc).is_empty(),
		"tabellone: «Torna allo stile originale» toglie le modifiche dal pannello")
	ed._apri_menu(false)
	# ================================================================ K5: SCELTA DELLO STILE (pannello e ridisegno)
	var Lib := preload("res://addons/themelooh_pinball_studio/grafica/libreria_pezzi.gd")
	var ha_base := Lib.ha_base()
	ed.progetto.esegui({"comando": "nuovo", "modello": "base", "nome": "Collaudo"})
	ed.progetto.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [317, 300]})
	ed._cz_aperto = false
	ed._lic_aperto = false
	ed._menu_aperto = false
	ed._missione_scelta = ""
	ed.vista.incrocio_scelto = ""
	ed.vista.seleziona("")
	ed._ricostruisci_pannello = true
	ed._aggiorna_pannello()
	await get_tree().process_frame
	var ob_sg: OptionButton = null
	for ob in ed._pannello.find_children("*", "OptionButton", true, false):
		if is_instance_valid(ob) and ob.item_count >= (2 if ha_base else 1) and ob.get_item_text(0) == "Godot (disegno semplice di oggi)":
			ob_sg = ob
			break
	var tav_st := Lib.tavoli_stile()
	var sg_voci := (2 if ha_base else 1) + tav_st.size()
	_prova(is_instance_valid(ob_sg) and (not ha_base or ob_sg.get_item_text(1) == "Base (libreria di serie)") and ob_sg.item_count == sg_voci,
		"K5 tavolo: pannello con menu «Stile grafico» (Godot%s, %d stili trovati)" % [", Base" if ha_base else "", tav_st.size()])
	if is_instance_valid(ob_sg):
		if ha_base:
			var i_base := 1
			ob_sg.select(i_base)
			ob_sg.item_selected.emit(i_base)
			await get_tree().process_frame
			await get_tree().process_frame
			_prova(str(ed.progetto.desc.get("stile_grafico", "")) == "base", "K5 tavolo: scelto Base dal pannello -> desc.stile_grafico = base")
		if not tav_st.is_empty():
			for ob in ed._pannello.find_children("*", "OptionButton", true, false):
				if is_instance_valid(ob) and ob.item_count >= (2 if ha_base else 1) and ob.get_item_text(0) == "Godot (disegno semplice di oggi)":
					ob_sg = ob
					break
			var i_m := 2 if ha_base else 1
			ob_sg.select(i_m)
			ob_sg.item_selected.emit(i_m)
			await get_tree().process_frame
			await get_tree().process_frame
			_prova(str(ed.progetto.desc.get("stile_grafico", "")) == str(tav_st[0]),
				"K5 tavolo: scelto %s dal pannello -> desc.stile_grafico = %s" % [str(tav_st[0]), str(ed.progetto.desc.get("stile_grafico", ""))])
	# pannello del PEZZO: menu «come il tavolo», stili del suo tipo, Godot
	ed.vista.seleziona("bumper_1")
	ed._ricostruisci_pannello = true
	ed._aggiorna_pannello()
	await get_tree().process_frame
	var ob_pz: OptionButton = null
	for ob in ed._pannello.find_children("*", "OptionButton", true, false):
		if is_instance_valid(ob) and ob.item_count > 1 and ob.get_item_text(0) == "come il tavolo" and range(ob.item_count).any(func(k): return ob.get_item_text(k) == "Godot (disegno semplice)"):
			ob_pz = ob
			break
	var ha_godot := false
	var i_godot := -1
	var i_rosso := -1
	if is_instance_valid(ob_pz):
		for i in ob_pz.item_count:
			if ob_pz.get_item_text(i) == "Godot (disegno semplice)":
				ha_godot = true
				i_godot = i
			if ob_pz.get_item_text(i).ends_with(": rosso"):
				i_rosso = i
	var st_pz := Lib.stili_per_tipo("bumper")
	_prova(is_instance_valid(ob_pz) and ha_godot and (not ha_base or i_rosso >= 0) and ob_pz.item_count == 2 + st_pz.size(),
		"K5 pezzo: menu stile del bumper con «come il tavolo», stili del tipo e Godot (%d voci)" % (ob_pz.item_count if is_instance_valid(ob_pz) else 0))
	if is_instance_valid(ob_pz) and ha_base and i_rosso >= 0:
		ob_pz.select(i_rosso)
		ob_pz.item_selected.emit(i_rosso)
		await get_tree().process_frame
		await get_tree().process_frame
		_prova(str(ed.progetto.pezzo("bumper_1").get("stile", "")).begins_with("base/") and str(ed.progetto.pezzo("bumper_1").get("stile", "")).ends_with("rosso"),
			"K5 pezzo: scelto lo stile rosso dal pannello -> e.stile = %s" % str(ed.progetto.pezzo("bumper_1").get("stile", "")))
	if is_instance_valid(ob_pz) and ha_godot and i_godot >= 0 and (not ha_base):
		# 28/12/2026: senza libreria base l'unica voce oltre a «come il tavolo» è Godot: sceglierla scrive «godot» sul pezzo
		ob_pz.select(i_godot)
		ob_pz.item_selected.emit(i_godot)
		await get_tree().process_frame
		await get_tree().process_frame
		_prova(str(ed.progetto.pezzo("bumper_1").get("stile", "")) == "godot",
			"K5 pezzo: scelto Godot dal pannello -> e.stile = %s" % str(ed.progetto.pezzo("bumper_1").get("stile", "")))
	# ridisegno immediato: stessa vista, due fotogrammi dopo il cambio di stile, immagine diversa
	var p5 := ProgettoEditor.new()
	p5.esegui({"comando": "nuovo", "modello": "base", "nome": "K5"})
	p5.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [317, 300]})
	var vp5 := SubViewport.new()
	vp5.size = Vector2i(400, 800)
	vp5.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp5)
	var v5 := VistaTavolo.new()
	v5.progetto = p5
	v5.size = Vector2(400, 800)
	vp5.add_child(v5)
	v5.griglia = false
	v5.adatta()
	p5.cambiato.connect(func(): v5.queue_redraw())   # è quello che fa l'editor in _su_cambiato
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im_a := vp5.get_texture().get_image()
	if ha_base:
		p5.esegui({"comando": "imposta_tavolo", "campo": "stile_grafico", "valore": "base"})
	else:
		p5.desc["stile_grafico"] = "base"           # messo a mano: senza base il comando lo rifiuta
		p5.cambiato.emit()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im_b := vp5.get_texture().get_image()
	var diff_g := 0
	var ba := im_a.get_data()
	var bb := im_b.get_data()
	for i in range(0, mini(ba.size(), bb.size()), 4):
		if ba[i] != bb[i] or ba[i + 1] != bb[i + 1] or ba[i + 2] != bb[i + 2]:
			diff_g += 1
	if ha_base:
		_prova(diff_g > 0, "K5: cambiare stile ridisegna subito la vista (%d pixel diversi)" % diff_g)
	else:
		# immagine non vuota: si conta il colore più frequente (fondo) e i pixel che ne differiscono
		var conta := {}
		for i in range(0, ba.size(), 4):
			var k := (ba[i] << 16) | (ba[i + 1] << 8) | ba[i + 2]
			conta[k] = int(conta.get(k, 0)) + 1
		var fondo := -1
		var maxn := -1
		for k in conta:
			if int(conta[k]) > maxn:
				maxn = int(conta[k])
				fondo = int(k)
		var non_vuoti := 0
		for i in range(0, ba.size(), 4):
			if ((ba[i] << 16) | (ba[i + 1] << 8) | ba[i + 2]) != fondo:
				non_vuoti += 1
		_prova(diff_g == 0 and non_vuoti >= 1000,
			"K5 senza base: «base» messo a mano = Godot (%d pixel diversi, %d pixel disegnati sul fondo)" % [diff_g, non_vuoti])
	vp5.queue_free()
	ed.queue_free()


# ================================================================ D1c8: lo shader DMD disegna nel renderer vero
## D1c8 (18/12/2026): `dmd_vivo.gdshader` COMPILA e DISEGNA (questo collaudo gira con finestra vera: Xvfb + OpenGL/
## Vulkan su GitHub). Nodo 512x128 col materiale del tabellone (Schermo, profilo 1 Plasma con `imposta`); texture da un
## fotogramma finto 128x32 LUM32F: metà sinistra accesa (1.0),
## metà destra spenta (0.0). Controlla: (a) metà accesa arancione-plasma (R>G>B e R>0.5); (b) metà spenta molto più
## scura; (c) griglia dei punti (variazione di luminosità su una riga di 16 px > 0.05).
func _prova_dmd_shader() -> void:
	var Schermo = load("res://addons/themelooh_pinball_studio/grafica/tabellone/schermo.gd")
	var b := PackedByteArray()
	b.resize(128 * 32 * 4)
	for y in 32:
		for x in 64:
			b.encode_float((y * 128 + x) * 4, 1.0)
	var s = Schermo.new()
	s.aggiorna({"larghezza": 128, "altezza": 32, "formato": 1, "frame_id": 77, "dati": b})
	s.imposta(Color.WHITE, 1.0, 1, 0.0)
	# Q1b (19/12): lo shader campiona la texture del NODO (TEXTURE, come hud.gd e vista_2d.gd), non più un
	# `displayTex` che nessuno riempiva: la prova usa un TextureRect come il tabellone vero.
	var nodo := TextureRect.new()
	nodo.texture = s.texture
	nodo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	nodo.stretch_mode = TextureRect.STRETCH_SCALE
	nodo.position = Vector2.ZERO
	nodo.size = Vector2(512, 128)
	nodo.material = s.materiale
	add_child(nodo)
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var log_size := get_viewport().get_visible_rect().size
	var kx := float(img.get_width()) / log_size.x
	var ky := float(img.get_height()) / log_size.y
	# 18/12 (Opus): un punto del DMD è 4x4 px: un solo pixel su un multiplo di 4 cade nello spazio fra i punti
	# (prima prova su GitHub: nero in entrambe le metà, ma griglia 1.51). Si prende il pixel più luminoso in 8x8.
	var acceso := _dmd_piu_luminoso(img, 128.0 * kx, 64.0 * ky, 8.0 * kx, 8.0 * ky)
	var spento := _dmd_piu_luminoso(img, 384.0 * kx, 64.0 * ky, 8.0 * kx, 8.0 * ky)
	print("     DMD shader: acceso=", acceso, " spento=", spento)
	_prova(acceso.r > acceso.g and acceso.g > acceso.b and acceso.r > 0.5,
		"DMD shader: metà accesa plasma (R>G>B, R>0.5): %s" % str(acceso))
	var lum_acc := acceso.r + acceso.g + acceso.b
	var lum_spe := spento.r + spento.g + spento.b
	_prova(lum_spe < lum_acc * 0.5,
		"DMD shader: metà spenta molto più scura (%.3f contro %.3f)" % [lum_spe, lum_acc])
	var minl := 10.0
	var maxl := -1.0
	for x in range(120, 136):
		var c := img.get_pixel(clampi(int(float(x) * kx), 0, img.get_width() - 1), clampi(int(64.0 * ky), 0, img.get_height() - 1))
		var l := c.r + c.g + c.b
		minl = minf(minl, l)
		maxl = maxf(maxl, l)
	_prova(maxl - minl > 0.05, "DMD shader: griglia dei punti (max-min su 16 px = %.3f)" % (maxl - minl))
	nodo.queue_free()
	await get_tree().process_frame


func _dmd_piu_luminoso(img: Image, cx: float, cy: float, lx: float, ly: float) -> Color:
	var best := Color(0, 0, 0, 1)
	for y in range(int(cy - ly / 2.0), int(cy + ly / 2.0) + 1):
		for x in range(int(cx - lx / 2.0), int(cx + lx / 2.0) + 1):
			var c := img.get_pixel(clampi(x, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1))
			if c.r + c.g + c.b > best.r + best.g + best.b:
				best = c
	return best
