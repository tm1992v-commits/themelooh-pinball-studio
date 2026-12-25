# SPDX-License-Identifier: GPL-3.0-or-later
## PROVE DI EA1-EA4 (20/12/2026): elementi da immagine, senza finestra.
## EA1 limite immagine 2048 · EA2 categorie Paletta e Corsia · EA3 libreria multi-pezzo · EA4 bumper col motore VPX.
## Avvio: godot --headless --path . res://tests/test_elementi_immagine.tscn
extends Node

var ok := 0
var falliti := 0

func _prova(nome: String, vero: bool, dettaglio := "") -> void:
	if vero:
		ok += 1
		print("OK       ", nome)
	else:
		falliti += 1
		print("FALLITO  ", nome, "  ", dettaglio)

func _ready() -> void:
	await get_tree().process_frame
	_ea1_limite()
	_ea2_categorie()
	await _ea2_paletta_motore()
	await _ea2_corsia_motore()
	_ea3_libreria()
	_ea4_bumper()
	print("==== ELEMENTI IMMAGINE: %d OK, %d FALLITI ====" % [ok, falliti])
	get_tree().quit(0 if falliti == 0 else 1)

func _conta(desc: Dictionary) -> int:
	var n := 0
	for k in ProgettoEditor.LISTE:
		n += (desc.get(k, []) as Array).size()
	return n

func _quanti(desc: Dictionary, k: String) -> int:
	return (desc.get(k, []) as Array).size()

# ================================================================ EA1: limite immagine 1024 → 2048
func _png(percorso: String, w: int, h: int, col := Color(0.2, 0.6, 0.9)) -> String:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(col)
	img.save_png(percorso)
	return percorso

func _misura(base64: String) -> Vector2i:
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(base64)) != OK:
		return Vector2i.ZERO
	return img.get_size()

func _ea1_limite() -> void:
	var f2048 := _png(ProjectSettings.globalize_path("user://ea1_2048x1024.png"), 2048, 1024)
	var f3000 := _png(ProjectSettings.globalize_path("user://ea1_3000x1500.png"), 3000, 1500)
	var f800 := _png(ProjectSettings.globalize_path("user://ea1_800x400.png"), 800, 400)
	var s2048 := _misura(PittorePezzi.importa(f2048))
	_prova("EA1 PNG 2048×1024 resta 2048×1024 (misura %s)" % str(s2048), s2048 == Vector2i(2048, 1024))
	var s3000 := _misura(PittorePezzi.importa(f3000))
	_prova("EA1 PNG 3000×1500 → 2048×1024, proporzioni tenute (misura %s)" % str(s3000), s3000 == Vector2i(2048, 1024))
	var s800 := _misura(PittorePezzi.importa(f800))
	_prova("EA1 PNG 800×400 resta 800×400 (misura %s)" % str(s800), s800 == Vector2i(800, 400))
	# un'immagine piccola non si ridisegna: byte uguali a prima del cambio (il limite vecchio 1024 chiesto apposta
	# dà esattamente gli stessi byte del limite nuovo 2048)
	var a := PittorePezzi.importa(f800)
	var b := PittorePezzi.importa(f800, 1024)
	_prova("EA1 immagine ≤ 2048: byte base64 uguali a prima (nessun ridisegno)", a == b and a.length() > 100)
	# il limite chiesto apposta si rispetta ancora (sfondo del tabellone da VPX = 1024)
	var s_apposta := _misura(PittorePezzi.importa(f2048, 1024))
	_prova("EA1 limite chiesto apposta (1024) rispettato: 2048×1024 → 1024×512 (misura %s)" % str(s_apposta), s_apposta == Vector2i(1024, 512))
	# dal comando dell'editor: l'immagine messa su un pezzo entra a 2048 px
	var q := ProgettoEditor.new()
	q.esegui({"comando": "nuovo", "modello": "base", "nome": "EA1"})
	var rb := q.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [300, 300]})
	var ri := q.esegui({"comando": "immagine", "id": rb["id"], "file": f3000})
	var nome_img := str(q.pezzo(rb["id"]).get("immagine", {}).get("nome", ""))
	var s_dentro := _misura(str(q.desc.get("immagini", {}).get(nome_img, "")))
	_prova("EA1 immagine sul pezzo dall'editor: 2048×1024 nel tavolo (misura %s)" % str(s_dentro), ri["ok"] and s_dentro == Vector2i(2048, 1024))
	# il peso cresce: si misura (informativo, non è una prova)
	print("  EA1 peso base64: 800×400 %d caratteri, 2048×1024 %d caratteri" % [a.length(), PittorePezzi.importa(f2048).length()])

# ================================================================ EA2: categorie Paletta e Corsia (tabella con costruttore)
## Pezzi attesi per categoria (EA2): una categoria nuova si aggiunge qui e nella tabella di ProgettoEditor.
const ATTESI := {
	"bumper": {"bumper": 1}, "paletta": {"palette": 1}, "bersaglio": {"bersagli": 1}, "buca": {"buche": 1},
	"paletto": {"elastici": 1}, "forma": {"muri": 1}, "fionda": {"muri": 1},
	"corsia": {"decorazioni": 1, "muri": 2, "sensori": 1, "inserti": 1}, "rampa": {"rampe": 1}, "immagine": {"decorazioni": 1},
}

func _img_prova(w: int, h: int, nome: String) -> String:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.95, 0.35, 0.1))
	img.fill_rect(Rect2(w * 0.25, h * 0.35, w * 0.5, h * 0.3), Color(0.2, 0.85, 0.9))
	return _png(ProjectSettings.globalize_path("user://%s.png" % nome), w, h, Color(0.95, 0.35, 0.1))

func _ea2_categorie() -> void:
	var f_img := _img_prova(400, 200, "ea2_400x200")          # larga il doppio dell'altezza
	var tutte_ok := true
	for cat in ProgettoEditor.CATEGORIE_IMMAGINE:
		var q := ProgettoEditor.new()
		q.esegui({"comando": "nuovo", "modello": "base", "nome": "EA2 " + str(cat)})
		var prima := {}
		for k in ProgettoEditor.LISTE:
			prima[k] = _quanti(q.desc, k)
		var n0 := _conta(q.desc)
		var r := q.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": cat, "pos": [317, 420]})
		var pe: Dictionary = q.pezzo(str(r.get("id", "")))
		var att: Dictionary = ATTESI.get(cat, {})
		var fatte := {}
		var giuste := true
		for k in ProgettoEditor.LISTE:
			var d: int = _quanti(q.desc, k) - (prima[k] as int)
			if d != int(att.get(k, 0)):
				giuste = false
		if not r.get("ok", false) or att.is_empty() or not giuste or not PittorePezzi.ha_immagine(pe) \
				or str(pe["immagine"]["modo"]) != "sostituisce" or str(pe.get("da_immagine", "")) != cat \
				or str(pe.get("elemento_id", "")) != str(r.get("id", "")):
			tutte_ok = false
			print("  EA2 categoria KO: ", cat, " ", r.get("messaggio", ""), " pezzi ", _conta(q.desc) - n0)
		# tutti i pezzi dell'elemento portano i due contrassegni (da_immagine, elemento_id)
		var tutti := ProgettoEditor.pezzi_elemento(q.desc, str(r.get("id", "")))
		for p in tutti:
			if str(p[1].get("da_immagine", "")) != cat:
				tutte_ok = false
				print("  EA2 pezzo senza da_immagine: ", cat, " ", p[1].get("id", ""))
		if cat == "corsia":
			print("  EA2 corsia: %d pezzi nell'elemento" % tutti.size())
		# un solo «annulla» toglie tutto l'elemento
		q.annulla()
		if _conta(q.desc) != n0:
			tutte_ok = false
			print("  EA2 annulla KO: ", cat, " restano ", _conta(q.desc) - n0, " pezzi")
	_prova("EA2 tutte le categorie creano i pezzi attesi, immagine al posto del disegno, un solo annulla", tutte_ok)
	# paletta: lunghezza e spessore dalle proporzioni dell'immagine (400×200, lato 80 → 80 × 40 → spesso 30)
	var qp := ProgettoEditor.new()
	qp.esegui({"comando": "nuovo", "modello": "base", "nome": "EA2 paletta"})
	var rp := qp.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": "paletta", "pos": [317, 800]})
	var pal: Dictionary = qp.pezzo(str(rp.get("id", "")))
	_prova("EA2 paletta: lunghezza 80 e spessore 30 mm dalle proporzioni dell'immagine (lunghezza %.1f, spessore %.1f)" % [float(pal.get("lunghezza", 0.0)), float(pal.get("spessore", 0.0))],
		rp["ok"] and absf(float(pal["lunghezza"]) - 80.0) < 0.01 and absf(float(pal["spessore"]) - 30.0) < 0.01)
	var dim_pal: Vector2 = pal["immagine"]["dim"]
	_prova("EA2 paletta: l'immagine resta con le sue proporzioni (%.0f × %.0f mm) e sta al centro della paletta" % [dim_pal.x, dim_pal.y],
		is_equal_approx(dim_pal.x, 80.0) and is_equal_approx(dim_pal.y, 40.0) and absf(Vector2(pal["immagine"]["pos"]).x - 4.0) < 0.01)
	# immagine più alta che larga: la paletta si gira (immagine ruotata di 90°)
	var f_alt := _img_prova(200, 400, "ea2_200x400")
	var rp2 := qp.esegui({"comando": "elemento_da_immagine", "file": f_alt, "categoria": "paletta", "pos": [317, 900]})
	var pal2: Dictionary = qp.pezzo(str(rp2.get("id", "")))
	_prova("EA2 paletta da immagine verticale: lunghezza 80, spessore 30, immagine girata di 90° (rot %.0f°)" % rad_to_deg(float(pal2["immagine"].get("rot", 0.0))),
		absf(float(pal2["lunghezza"]) - 80.0) < 0.01 and absf(float(pal2["spessore"]) - 30.0) < 0.01 and absf(float(pal2["immagine"].get("rot", 0.0)) - PI * 0.5) < 0.001)
	# corsia: due guide larghe quanto l'immagine (70 mm per un'immagine 2:1 di 140), sensore nel mezzo, luce in fondo
	var qc := ProgettoEditor.new()
	qc.esegui({"comando": "nuovo", "modello": "base", "nome": "EA2 corsia"})
	var rc := qc.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": "corsia", "pos": [317, 420]})
	var pc: Dictionary = qc.pezzo(str(rc.get("id", "")))
	var guide: Array = qc.desc["muri"].filter(func(m): return str(m.get("elemento_id", "")) == str(rc["id"]))
	var sen: Dictionary = {}
	for s in qc.desc["sensori"]:
		if str(s.get("elemento_id", "")) == str(rc["id"]):
			sen = s
	var luce: Dictionary = {}
	for l in qc.desc["inserti"]:
		if str(l.get("elemento_id", "")) == str(rc["id"]):
			luce = l
	_prova("EA2 corsia: immagine 140 × 70 mm, due guide di metallo a 70 mm, sensore e luce",
		rc["ok"] and Vector2(pc["dim"]) == Vector2(140, 70) and guide.size() == 2 and not sen.is_empty() and not luce.is_empty()
		and absf(absf(ProgettoEditor.centro("muri", guide[0]).y - ProgettoEditor.centro("muri", guide[1]).y) - 70.0) < 0.5
		and str(guide[0].get("tipo", "")) == "metallo")
	_prova("EA2 corsia: il sensore attraversa la corsia nel verso del lato lungo (dim %s, dir %s)" % [str(sen.get("dim", Vector2.ZERO)), str(sen.get("dir", Vector2.ZERO))],
		Vector2(sen.get("dim", Vector2.ZERO)) == Vector2(8, 62) and Vector2(sen.get("dir", Vector2.ZERO)) == Vector2(1, 0))
	# spostare l'immagine sposta tutto l'elemento (guida, sensore, luce)
	var c_guida := ProgettoEditor.centro("muri", guide[0])
	var c_luce := Vector2(luce["pos"])
	var c_sen := Vector2(sen["pos"])
	qc.esegui({"comando": "sposta", "id": rc["id"], "di": [40, -30]})
	var guida_dopo: Array = qc.desc["muri"].filter(func(m): return str(m.get("elemento_id", "")) == str(rc["id"]))
	_prova("EA2 corsia: spostando l'immagine si spostano anche guide, sensore e luce",
		ProgettoEditor.centro("muri", guida_dopo[0]).distance_to(c_guida + Vector2(40, -30)) < 0.01
		and Vector2(qc.pezzo(str(luce["id"]))["pos"]).distance_to(c_luce + Vector2(40, -30)) < 0.01
		and Vector2(qc.pezzo(str(sen["id"]))["pos"]).distance_to(c_sen + Vector2(40, -30)) < 0.01)
	# togliere l'immagine toglie tutto l'elemento (un solo annulla)
	var n_prima := _conta(qc.desc)
	qc.esegui({"comando": "gruppo", "ids": [rc["id"]], "azione": "elimina"})
	_prova("EA2 corsia: togliendo l'immagine spariscono anche guide, sensore e luce (%d → %d pezzi)" % [n_prima, _conta(qc.desc)], _conta(qc.desc) == n_prima - 5)

# ================================================================ EA2 nel motore: la paletta da immagine colpisce, la corsia accende il sensore
func _ea2_paletta_motore() -> void:
	var f_img := _img_prova(400, 200, "ea2_400x200")
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "EA2 paletta motore"})
	var r := p.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": "paletta", "pos": [317, 700]})
	var pid := str(r.get("id", ""))
	var f := ProjectSettings.globalize_path("user://ea2_paletta_motore.tavolo")
	p.salva_prova(f)
	var d := FileTavolo.leggi(f)
	var t := TavoloFisico.new(d)
	add_child(t)
	await get_tree().physics_frame
	var pal: Dictionary = {}
	for pa in d["palette"]:
		if str(pa.get("id", "")) == pid:
			pal = pa
	var lung := float(pal.get("lunghezza", 0.0))
	var sp := float(pal.get("spessore", 12.0))
	var ang: float = t._angoli.x * float(pal["verso"])
	var b := t.genera_pallina(Vector2(pal["perno"]) + Vector2(lung * 0.5, -(sp + 13.6)).rotated(ang), Vector2.ZERO)
	for i in 3:
		await get_tree().physics_frame
	var v_ferma: float = b.linear_velocity.length() if is_instance_valid(b) else -1.0
	Input.action_press("paletta_sx")
	var vmax := 0.0
	var su_min := 0.0
	for i in 30:
		await get_tree().physics_frame
		if is_instance_valid(b):
			vmax = maxf(vmax, b.linear_velocity.length())
			su_min = minf(su_min, b.linear_velocity.y)
	Input.action_release("paletta_sx")
	await get_tree().physics_frame
	_prova("EA2 paletta da immagine nel motore: ferma prima (%.0f mm/s), il colpo la lancia (%.0f mm/s, verso l'alto %.0f mm/s)" % [v_ferma, vmax, su_min],
		not pal.is_empty() and v_ferma < 20.0 and vmax > 800.0 and su_min < -400.0)
	t.queue_free()
	await get_tree().physics_frame

func _ea2_corsia_motore() -> void:
	var f_img := _img_prova(400, 200, "ea2_400x200")
	var p := ProgettoEditor.new()
	p.esegui({"comando": "nuovo", "modello": "base", "nome": "EA2 corsia motore"})
	var r := p.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": "corsia", "pos": [317, 420]})
	var sid := ""
	for s in p.desc["sensori"]:
		if str(s.get("elemento_id", "")) == str(r.get("id", "")):
			sid = str(s["id"])
	var f := ProjectSettings.globalize_path("user://ea2_corsia_motore.tavolo")
	p.salva_prova(f)
	var d := FileTavolo.leggi(f)
	var t := TavoloFisico.new(d)
	add_child(t)
	var eventi: Array = []
	t.evento.connect(func(tipo, id, _q): eventi.append("%s:%s" % [tipo, id]))
	await get_tree().physics_frame
	# pallina che attraversa la corsia da sinistra a destra (il lato lungo dell'immagine coricata)
	t.genera_pallina(Vector2(180, 420), Vector2(900, 0))
	var preso := false
	for i in 120:
		await get_tree().physics_frame
		if eventi.has("sensore:" + sid):
			preso = true
			break
	_prova("EA2 corsia da immagine nel motore: la pallina attraversa le guide e accende il sensore «%s» (%s)" % [sid, str(eventi)],
		sid != "" and preso)
	t.queue_free()
	await get_tree().physics_frame

# ================================================================ EA3: libreria multi-pezzo
func _ea3_libreria() -> void:
	var f_img := _img_prova(400, 200, "ea2_400x200")
	var lib := ProjectSettings.globalize_path("user://ea3_libreria")
	DirAccess.make_dir_recursive_absolute(lib)
	for fn in DirAccess.get_files_at(lib):
		DirAccess.remove_absolute(lib.path_join(fn))
	var qa := ProgettoEditor.new()
	qa.esegui({"comando": "nuovo", "modello": "base", "nome": "EA3 A"})
	var ra := qa.esegui({"comando": "elemento_da_immagine", "file": f_img, "categoria": "corsia", "pos": [317, 420]})
	var rs := qa.esegui({"comando": "elemento_salva", "id": str(ra["id"]), "nome": "corsia_prova", "cartella": lib})
	var ffile := lib.path_join("corsia_prova.elemento")
	var dati = str_to_var(FileAccess.get_file_as_string(ffile)) if FileAccess.file_exists(ffile) else null
	var voci: Array = ProgettoEditor.voci_elemento(dati)
	_prova("EA3 file .elemento: %d pezzi in «pezzi», una sola immagine, tipo corsia" % voci.size(),
		rs.get("ok", false) and voci.size() == 5 and dati is Dictionary and (dati["immagini"] as Dictionary).size() == 1
		and str(dati.get("tipo", "")) == "corsia")
	# tipo e anteprima nell'elenco della libreria
	var det: Array = ProgettoEditor.dettagli_elementi(lib)
	var d_cor: Dictionary = det[0] if det.size() > 0 else {}
	_prova("EA3 elenco con tipo e anteprima: «%s» %s, %d pezzi, anteprima %d caratteri" % [str(d_cor.get("nome", "")), str(d_cor.get("tipo", "")), int(d_cor.get("pezzi", 0)), str(d_cor.get("anteprima", "")).length()],
		det.size() == 1 and str(d_cor.get("tipo", "")) == "corsia" and int(d_cor.get("pezzi", 0)) == 5 and str(d_cor.get("anteprima", "")).length() > 100)
	# inserito in un altro tavolo: stessi pezzi, stessi campi, una sola copia dell'immagine, un solo annulla
	var qb := ProgettoEditor.new()
	qb.esegui({"comando": "nuovo", "modello": "base", "nome": "EA3 B"})
	var n0 := _conta(qb.desc)
	var rb := qb.esegui({"comando": "elemento_inserisci", "nome": "corsia_prova", "pos": [250, 450], "cartella": lib})
	var ids: Array = rb.get("ids", [])
	var uguali := voci.size() == ids.size()
	for i in mini(voci.size(), ids.size()):
		var kk := str(voci[i]["chiave"])
		var atteso: Dictionary = (voci[i]["pezzo"] as Dictionary).duplicate(true)
		var mio: Dictionary = (qb.pezzo(str(ids[i])) as Dictionary).duplicate(true)
		ProgettoEditor._sposta_dati(kk, mio, -Vector2(250, 450))
		mio.erase("id")
		mio.erase("elemento_id")
		if var_to_str(mio) != var_to_str(atteso):
			uguali = false
			print("  EA3 campi diversi per ", kk, ": ", var_to_str(mio), " contro ", var_to_str(atteso))
	_prova("EA3 inserito in un altro tavolo: %d pezzi, stessi campi, immagine presente" % (_conta(qb.desc) - n0),
		rb.get("ok", false) and _conta(qb.desc) - n0 == 5 and uguali
		and (qb.desc["immagini"] as Dictionary).size() == 1
		and PittorePezzi.texture(qb.desc, str((qb.desc["immagini"] as Dictionary).keys()[0])) != null)
	# i pezzi inseriti sono legati fra loro (si spostano insieme) ma NON a quelli di un secondo inserimento
	var rb2 := qb.esegui({"comando": "elemento_inserisci", "nome": "corsia_prova", "pos": [420, 700], "cartella": lib})
	var primo_id := str(rb.get("id", ""))
	var secondo_id := str(rb2.get("id", ""))
	var prima_luce := Vector2.ZERO
	for l in qb.desc["inserti"]:
		if str(l.get("elemento_id", "")) == primo_id:
			prima_luce = Vector2(l["pos"])
	qb.esegui({"comando": "sposta", "id": secondo_id, "di": [10, 0]})
	var luce_dopo := Vector2.ZERO
	for l in qb.desc["inserti"]:
		if str(l.get("elemento_id", "")) == primo_id:
			luce_dopo = Vector2(l["pos"])
	_prova("EA3 due copie nella stessa tavola: ognuna ha il suo elemento_id e si sposta da sola",
		primo_id != secondo_id and primo_id != "" and qb.pezzo(primo_id).size() > 0 and luce_dopo == prima_luce)
	_prova("EA3 stessa immagine inserita due volte = una sola copia nel tavolo (%d)" % (qb.desc["immagini"] as Dictionary).size(),
		(qb.desc["immagini"] as Dictionary).size() == 1)
	# un solo «annulla» toglie i 5 pezzi dell'ultimo inserimento
	var prima_annulla := _conta(qb.desc)
	qb.annulla()                                   # lo spostamento
	qb.annulla()                                   # l'inserimento
	_prova("EA3 un solo annulla toglie tutto l'elemento inserito (%d → %d pezzi)" % [prima_annulla, _conta(qb.desc)], _conta(qb.desc) == prima_annulla - 5)
	# un .elemento VECCHIO (un solo `pezzo`) si legge ancora
	var fv := FileAccess.open(lib.path_join("vecchio_prova.elemento"), FileAccess.WRITE)
	fv.store_string(var_to_str({"chiave": "bumper", "pezzo": {"pos": Vector2(0, 0), "raggio": 26.0, "forza": 1100.0}, "immagini": {}, "data": "01/01/2020"}))
	fv.close()
	var qc := ProgettoEditor.new()
	qc.esegui({"comando": "nuovo", "modello": "base", "nome": "EA3 C"})
	var rc := qc.esegui({"comando": "elemento_inserisci", "nome": "vecchio_prova", "pos": [200, 300], "cartella": lib})
	var pv: Dictionary = qc.pezzo(str(rc.get("id", "")))
	_prova("EA3 un .elemento vecchio (un solo pezzo) si legge e si inserisce ancora",
		rc.get("ok", false) and Vector2(pv.get("pos", Vector2.ZERO)) == Vector2(200, 300) and absf(float(pv.get("raggio", 0.0)) - 26.0) < 0.01
		and absf(float(pv.get("forza", 0.0)) - 1100.0) < 0.01 and not pv.has("elemento_id"))
	# pulizia della cartella di prova
	for fn in DirAccess.get_files_at(lib):
		DirAccess.remove_absolute(lib.path_join(fn))
	DirAccess.remove_absolute(lib)
	_prova("EA3 pulizia della libreria di prova", not DirAccess.dir_exists_absolute(lib))

# ================================================================ EA4: bumper tondo col motore VUPIICS + forma libera
func _ea4_bumper() -> void:
	# 1) un bumper tondo (solo il raggio) non ha niente da avvisare
	var tondo := {"bumper": [{"id": "b", "pos": Vector2(300, 300), "raggio": 26.0}]}
	_prova("EA4 bumper tondo: nessun campo non nativo", TraduciEditor.non_nativi(tondo).is_empty(), str(TraduciEditor.non_nativi(tondo)))
	# 2) un bumper ovale con rimbalzo: l'avviso elenca raggio_y, angolo_coll, rimbalzo
	var ovale := {"bumper": [{"id": "ov", "pos": Vector2(300, 300), "raggio": 30.0, "raggio_y": 18.0, "angolo_coll": 0.4, "rimbalzo": 0.6}]}
	var nn: Array = TraduciEditor.non_nativi(ovale)
	_prova("EA4 bumper ovale: l'avviso elenca raggio_y, angolo_coll, rimbalzo (%s)" % str(nn[0].get("campi", []) if nn.size() > 0 else []),
		nn.size() == 1 and str(nn[0].get("id", "")) == "ov" and (nn[0].get("campi", []) as Array) == ["raggio_y", "angolo_coll", "rimbalzo"]
		and str(nn[0].get("testo", "")).contains("ROTONDO"))
	# un raggio_y uguale al raggio = bumper rotondo: niente avviso
	var quasi := {"bumper": [{"id": "q", "pos": Vector2(300, 300), "raggio": 26.0, "raggio_y": 26.0}]}
	_prova("EA4 raggio_y uguale al raggio: nessun avviso", TraduciEditor.non_nativi(quasi).is_empty())
	# 3) col motore VUPIICS il bumper è un CERCHIO col raggio (anche se nell'editor è ovale), elasticità 0,3 di VUPIICS
	var forme: Array = TraduciEditor.forme(ovale)
	var cerchi: Array = forme.filter(func(f): return str(f.get("tipo", "")) == "cerchio")
	if cerchi.is_empty():
		_prova("EA4 TraduciEditor.forme(): il bumper è un cerchio VUPIICS col raggio", false)
	else:
		var p: Array = cerchi[0].get("p", [])
		var raggio_vpu: float = float(p[2]) if p.size() > 2 else -1.0
		_prova("EA4 TraduciEditor.forme(): il bumper è il cerchio VUPIICS col `raggio` (30 mm = %.3f VPU, non 18)" % raggio_vpu,
			absf(raggio_vpu - 30.0 * 50.0 / 26.9875) < 0.01 and absf(float(cerchi[0].get("elasticita", 0.0)) - 0.3) < 1e-9)
	# 4) «forma libera»: il bumper ovale diventa un muro chiuso a gomma (Rubber in VUPIICS) con la stessa immagine
	var f_img := _img_prova(300, 300, "ea4_tondo")
	var q := ProgettoEditor.new()
	q.esegui({"comando": "nuovo", "modello": "base", "nome": "EA4"})
	var rb := q.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [317, 420], "valori": {"raggio": 30.0, "raggio_y": 18.0, "angolo_coll": 0.3}})
	var bid := str(rb["id"])
	q.esegui({"comando": "immagine", "id": bid, "file": f_img, "modo": "sostituisce"})
	var n_bumper := _quanti(q.desc, "bumper")
	var r := q.esegui({"comando": "bumper_a_forma_libera", "id": bid, "forma": "gomma"})
	var mid := str(r.get("id", ""))
	var muro: Dictionary = q.pezzo(mid)
	var pt: PackedVector2Array = ProgettoEditor.punti_2d("muri", muro)
	var c0: Vector2 = ProgettoEditor.centro("muri", muro)
	var r_max := 0.0
	var r_min := 999.0
	for x in pt:
		r_max = maxf(r_max, Vector2(x).distance_to(c0))
		r_min = minf(r_min, Vector2(x).distance_to(c0))
	_prova("EA4 forma libera gomma: il bumper diventa un muro chiuso a gomma, stessa sagoma ovale (raggi %.1f / %.1f mm), stessa immagine" % [r_max, r_min],
		r.get("ok", false) and _quanti(q.desc, "bumper") == n_bumper - 1 and str(muro.get("tipo", "")) == "gomma"
		and bool(muro.get("chiuso", false)) and pt.size() == 12 and absf(r_max - 30.0) < 0.5 and absf(r_min - 18.0) < 0.5
		and c0.distance_to(Vector2(317, 420)) < 0.01 and PittorePezzi.ha_immagine(muro) and str(muro["immagine"]["modo"]) == "sostituisce")
	# col motore VUPIICS: gomma chiusa → pezzo «rubber»
	var pezzi_vpx: Array = TraduciEditor.muri({"muri": [muro]})
	_prova("EA4 forma libera gomma: per VUPIICS è un pezzo «%s»" % str(pezzi_vpx[0].get("$type", "?") if pezzi_vpx.size() > 0 else "?"),
		pezzi_vpx.size() == 1 and str(pezzi_vpx[0].get("$type", "")) == "rubber")
	# un solo «annulla» rimette il bumper com'era
	q.annulla()
	_prova("EA4 forma libera: un solo annulla rimette il bumper ovale e toglie il muro (%d bumper, muro %s)" % [_quanti(q.desc, "bumper"), "presente" if q.trova(mid).size() == 2 else "via"],
		_quanti(q.desc, "bumper") == n_bumper and q.trova(mid).is_empty() and PittorePezzi.ha_immagine(q.pezzo(bid)))
	# forma «fionda»: stessi 12 tratti tutti-fionda, la forza del bumper (mm/s) passa a forza_fionda
	var rb2 := q.esegui({"comando": "aggiungi", "tipo": "bumper", "pos": [317, 420], "valori": {"raggio": 30.0, "raggio_y": 18.0, "forza": 900.0}})
	var r2 := q.esegui({"comando": "bumper_a_forma_libera", "id": str(rb2["id"]), "forma": "fionda"})
	var muro2: Dictionary = q.pezzo(str(r2.get("id", "")))
	var quanti_f := 0
	for x in muro2.get("fionda", []):
		if bool(x):
			quanti_f += 1
	var pezzi_vpx2: Array = TraduciEditor.muri({"muri": [muro2]})
	_prova("EA4 forma libera fionda: muro chiuso con 12 tratti-fionda, forza 900 mm/s → forza_fionda %.0f; per VUPIICS è una «%s»" % [float(muro2.get("forza_fionda", 0.0)), str(pezzi_vpx2[0].get("$type", "?") if pezzi_vpx2.size() > 0 else "?")],
		r2.get("ok", false) and quanti_f == 12 and absf(float(muro2.get("forza_fionda", 0.0)) - 900.0) < 0.01
		and pezzi_vpx2.size() == 1 and str(pezzi_vpx2[0].get("$type", "")) == "surface")
	_prova("EA4 forma libera: una forma sconosciuta è rifiutata", not q.esegui({"comando": "bumper_a_forma_libera", "id": str(rb2["id"]), "forma": "drago"})["ok"]
		or q.esegui({"comando": "bumper_a_forma_libera", "id": str(rb2["id"]), "forma": "drago"}).get("ok", false) == false)
