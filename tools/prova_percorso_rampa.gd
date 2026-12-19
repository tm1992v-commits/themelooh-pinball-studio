## SPDX-License-Identifier: GPL-3.0-or-later
## PROVA DEL PERCORSO DI UNA RAMPA (R6, 04/12/2026): mette la pallina all'imbocco di una rampa e ne segue il percorso
## lungo la CATENA di rampe che la continuano (una rampa che comincia dove finisce l'altra, alla stessa quota), poi dice
## se la pallina arriva in fondo o torna indietro, contro quale pezzo si ferma e a che quota.
##
## Uso: godot --headless --fixed-fps 60 --path . res://tools/prova_percorso_rampa.tscn -- \
##        --tavolo_file=FILE.tavolo --rampa=Ramp014 [--motore=vpx|editor] [--vel=1800] [--vel=1500,2000,3000]
##        [--secondi=8] [--traccia] [--dettaglio] [--togli=Pezzo] [--modo=percorso|flipper]
##   --rampa=      nome (o id) dell'imbocco: la catena si ricava dai dati del tavolo (nessuna catena scritta a mano)
##   --motore=     vpx (predefinito quello del tavolo) oppure editor
##   --vel=        velocità iniziale in mm/s (elenco con le virgole = scansione); predefinita VEL_MANO
##   --dettaglio   quando la pallina torna indietro stampa gli ultimi 200 ms ogni 20 ms con TUTTI i pezzi collidabili
##                 entro 40 mm (nome, quota bassa/alta)
##   --togli=NOME  prova: toglie dalle forme d'urto il pezzo NOME (diagnosi: serve a sapere se è lui a fermare la pallina)
##   --modo=flipper  non prova la rampa: misura la velocità di un tiro vero (pallina sulla paletta destra, paletta alzata)
## Esce 0 se la pallina percorre tutta la catena, 1 se torna indietro o si ferma prima della fine, 2 se i dati mancano.
##
## SOGLIE (dichiarate): TORNATA_INDIETRO 60 mm · FERMA 60 mm/s per 0,5 s · ARRIVO 60 mm dalla fine · COLLEGAMENTO 60 mm
## e 25 mm di quota fra la fine di una rampa e l'inizio della successiva.
## VEL_MANO = 2970 mm/s è MISURATA (04/12/2026) con --modo=flipper sul pilota Ombra, motore VPX in C++: partita
## automatica di 25 s, velocità massima delle palline in gioco 2968 mm/s (a 285,6 ; 934,5 mm, il campo delle palette).
## Quella è la velocità di un tiro pieno; all'imbocco di Ramp014 non si è potuto misurare (in 25 s nessun tiro del pilota
## automatico è passato lì). Con 2970 mm/s la pallina sale, entra in K9 e rinasce in K10 (vedi la prova).
extends Node

const MM := 0.53975              # mm per unità VPX (le forme d'urto della cottura sono in unità VPX)
const LARG := 45.0               # mm: quanto prima dell'imbocco nasce la pallina
const VEL_MANO := 2970.0         # mm/s (MISURATA con --modo=flipper: picco di un tiro pieno, vedi sopra)
const TORNATA_INDIETRO := 60.0   # mm
const FERMA := 60.0              # mm/s
const ARRIVO := 60.0             # mm
const COLLEGAMENTO := 60.0       # mm
const COLLEGAMENTO_Z := 25.0     # mm
const VICINO := 40.0             # mm: raggio del «dettaglio» attorno alla pallina

var _catena: Array = []          # [{nome, punti: PackedVector3Array (mm), lungh: float, inizio: float}]
var _tot := 0.0
var _visitati: Array = []
var _contatti: Array = []
var _contatti_visti := {}
var _traccia := false
var _dettaglio := false
var _secondi := 8.0
var _cella := 0.0
var _griglia := {}
var _t: TavoloFisico = null
var _main = null
var _vpx := false
var _r := 13.5
var _desc := {}
var _ultimi: Array = []          # ultimi 200 ms: [ms, pos, quota, vel, pezzi vicini]
var _ritorni := {}               # id buca d'ingresso → {"a": id uscita, "tempo": s, "angolo": °, "forza": mm/s}
var _buche := {}                 # id buca → descrizione (pos, raggio)
var _windows_indietro: Array = [] # la stessa finestra, fermata al momento dell'inversione
var _windows_avanti: Array = []  # la stessa finestra, fermata sul punto più avanti raggiunto

func _ready() -> void:
	var file := Parametri.arg("tavolo_file")
	if file == "":
		print("PROVA PERCORSO: serve --tavolo_file=FILE")
		get_tree().quit(2)
		return
	_traccia = Parametri.argomenti.has("traccia")
	_dettaglio = Parametri.argomenti.has("dettaglio")
	_secondi = float(Parametri.arg("secondi")) if Parametri.arg("secondi") != "" else 8.0
	PercorsiVPX.cartella_tavolo = file.get_base_dir()
	_desc = FileTavolo.leggi(file)
	if _desc.is_empty():
		print("PROVA PERCORSO: tavolo non leggibile: %s" % file)
		get_tree().quit(2)
		return
	_r = float(_desc.get("raggio_pallina", 13.5))
	var modo := Parametri.arg("modo")
	if modo == "flipper":
		await _modo_flipper()
		return
	var nome := Parametri.arg("rampa")
	if nome == "":
		print("PROVA PERCORSO: serve --rampa=NOME")
		get_tree().quit(2)
		return
	_catena = _costruisci_catena(nome)
	if _catena.is_empty():
		print("PROVA PERCORSO: rampa «%s» non trovata (o senza punti) nel tavolo" % nome)
		get_tree().quit(2)
		return
	var motore := Parametri.arg("motore")
	if motore == "":
		motore = "vpx" if str(_desc.get("motore_fisico", "")) == "vpx" else "editor"
	_vpx = motore == "vpx"
	var vel := float(Parametri.arg("vel")) if Parametri.arg("vel") != "" else VEL_MANO
	var lista: Array = []
	for pezzo in (Parametri.arg("vel").split(",", false) if Parametri.arg("vel") != "" else [""]):
		lista.append(float(pezzo) if pezzo != "" else VEL_MANO)
	if Parametri.arg("vel") == "":
		lista = [VEL_MANO]
	print("=== PROVA PERCORSO RAMPA: imbocco «%s», motore %s, %s" % [_catena[0]["nome"], motore,
		("velocità %.0f mm/s" % vel) if lista.size() == 1 else ("scansione di %d velocità" % lista.size())])
	_descrivi_catena()
	_carica_ritorni()
	_desc["motore_fisico"] = "vpx" if _vpx else ""
	Parametri.argomenti.erase("motore_vpx")
	Parametri.argomenti["partita"] = ""
	_desc["vpx_motore"] = _togli_pezzo(_desc.get("vpx_motore"), Parametri.arg("togli"))
	var temp := OS.get_temp_dir().path_join("prova_percorso.tavolo")
	FileTavolo.salva(_desc, temp)
	Parametri.argomenti["tavolo_file"] = temp
	_main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_t = _main.tavolo
	if _main.regole.has_method("salva_record"):
		_main.regole.salva_record = false
	_t.autoplay = false
	_main.regole.nuova_partita()
	await get_tree().physics_frame
	print("    motore in uso: %s" % _t.descrizione_motore())
	if _vpx:
		if _t.get("fisica") == null:
			print("PROVA PERCORSO: il motore VPX non si è costruito (cottura mancante?) — niente prova")
			get_tree().quit(2)
			return
		_prepara_griglia()
	var esiti: Array = []
	for v in lista:
		esiti.append(await _prova(v))
	print("")
	var male := 0
	for e in esiti:
		print("RIEPILOGO %s" % e["riga"])
		if not bool(e["ok"]):
			male += 1
	print("PERCORSO RAMPA %s: %s" % ["OK" if male == 0 else "SBAGLIATO",
		"la pallina percorre tutta la catena a tutte le %d velocità" % esiti.size() if male == 0 else
		"%d prove su %d NON percorrono la catena (torna indietro o si ferma)" % [male, esiti.size()]])
	get_tree().quit(0 if male == 0 else 1)

## ------------------------------------------------------------------ catena di rampe (dai dati del tavolo)
func _costruisci_catena(nome: String) -> Array:
	var rampe: Array = _desc.get("rampe", [])
	var rampa_iniziale: Dictionary = {}
	for r in rampe:
		if not r is Dictionary:
			continue
		if str(r.get("id", "")).to_lower() == nome.to_lower() or str(r.get("nome", "")).to_lower() == nome.to_lower():
			rampa_iniziale = r
			break
	if rampa_iniziale.is_empty():
		return []
	var catena: Array = []
	var usate := {}
	var corrente: Dictionary = rampa_iniziale
	while not corrente.is_empty() and catena.size() < 16:
		var punti := _punti(corrente)
		if punti.size() < 2:
			break
		var lungh := 0.0
		for i in range(1, punti.size()):
			lungh += Vector2(punti[i].x - punti[i - 1].x, punti[i].y - punti[i - 1].y).length()
		catena.append({"nome": str(corrente.get("id", corrente.get("nome", "?"))), "punti": punti, "lungh": lungh,
			"inizio": _tot})
		_tot += lungh
		usate[str(corrente.get("id", "")).to_lower()] = true
		var fine: Vector3 = punti[punti.size() - 1]
		var migliore: Dictionary = {}
		var migliore_d := COLLEGAMENTO
		for r in rampe:
			if not r is Dictionary or usate.has(str(r.get("id", "")).to_lower()):
				continue
			var p2 := _punti(r)
			if p2.size() < 2:
				continue
			var d := Vector2(p2[0].x - fine.x, p2[0].y - fine.y).length()
			if d <= migliore_d and absf(p2[0].z - fine.z) <= COLLEGAMENTO_Z:
				migliore = r
				migliore_d = d
		corrente = migliore
	return catena

func _punti(r: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in r.get("punti", []):
		if p is Vector3:
			out.append(p)
		elif p is Vector2:
			out.append(Vector3(p.x, p.y, 0.0))
		elif p is Array and p.size() >= 2:
			out.append(Vector3(float(p[0]), float(p[1]), float(p[2]) if p.size() > 2 else 0.0))
	return out

## Stampa e controlla i punti della catena: ci sono ancora i tratti fuori dal tavolo (y < 0)?
func _descrivi_catena() -> void:
	var dim: Vector2 = _desc.get("dimensioni", Vector2(514, 1142))
	var fuori := 0
	var righe: Array = []
	for r in _catena:
		var p: PackedVector3Array = r["punti"]
		var ymin := 1e9
		var xmin := 1e9
		var xmax := -1e9
		var n_fuori := 0
		for q in p:
			ymin = minf(ymin, q.y)
			xmin = minf(xmin, q.x)
			xmax = maxf(xmax, q.x)
			if q.y < 0.0 or q.x < 0.0 or q.x > dim.x or q.y > dim.y:
				n_fuori += 1
		fuori += n_fuori
		righe.append("%s (%d punti, x %.0f-%.0f, y min %.0f, quota %.0f→%.0f mm, %d punti fuori dal tavolo)" % [
			r["nome"], p.size(), xmin, xmax, ymin, p[0].z, p[p.size() - 1].z, n_fuori])
	print("    catena di %d rampe, percorso %.0f mm:" % [_catena.size(), _tot])
	for s in righe:
		print("      %s" % s)
	print("      punti fuori dal tavolo in tutta la catena: %d (tavolo %.0f x %.0f mm)" % [fuori, dim.x, dim.y])

## R6: i ritorni fra buche (buca che distrugge la pallina + buca che la ricrea). Con un ritorno il percorso «finisce»
## lì: in VPX la pallina non prosegue sul filo, sparisce e rinasce dall'altra parte. Si leggono dal tavolo e, se il tavolo
## è vecchio, dallo script del pack (stessa regola del motore: ScriptVPX.ritorni).
func _carica_ritorni() -> void:
	# R8B: prima le posizioni delle buche. Col motore VPX servono i kicker veri della cottura (p = centro, raggio);
	# col motore dell'editor (o per i ritorni disegnati a mano) servono i pezzi «buche» del tavolo.
	var js := CaricaVPX.spacchetta(_desc.get("vpx_motore")) if _desc.get("vpx_motore") is Dictionary else {}
	if js.is_empty():
		var f := TavoloVPX.file_fisica(_desc, PercorsiVPX.cartella_tavolo)
		if f != "":
			var letto = JSON.parse_string(FileAccess.get_file_as_string(f))
			if letto is Dictionary:
				js = letto
	for u in js.get("urti_tutti", []):
		if not u is Dictionary or str(u.get("ruolo", "")) != "kicker":
			continue
		var p3: Array = u.get("p", [])
		if p3.size() < 2:
			continue
		_buche[str(u.get("parte", "")).to_lower()] = {"pos": Vector2(float(p3[0]), float(p3[1])) * MM,
			"raggio": float(p3[2]) * MM if p3.size() > 2 else 10.0}
	for bu in _desc.get("buche", []):
		_buche[str(bu.get("id", "")).to_lower()] = {"pos": Vector2(bu["pos"]),
			"raggio": float(bu.get("raggio", 18.0))}
	var elenco: Array = _desc.get("ritorni", [])
	if elenco.is_empty():
		# tavoli vecchi: i ritorni non sono salvati nel tavolo, si riconoscono dallo script del pack (come il motore)
		var pack := PercorsiVPX.percorso_vpx(_desc, "vpx_pack", PercorsiVPX.cartella_tavolo)
		if pack != "" and FileAccess.file_exists(pack.path_join("script.vbs")):
			var da_script: Dictionary = ScriptVPX.analizza(pack).get("ritorni", {})
			for chi in da_script:
				var r: Dictionary = da_script[chi]
				var k: Array = r.get("kick", [0.0, 0.0, 0.0])
				elenco.append({"da": str(chi).to_lower(), "a": str(r.get("a", "")).to_lower(),
					"tempo": float(r.get("tempo_ms", 0)) / 1000.0, "angolo": float(k[0]) if k.size() > 0 else 0.0,
					"forza": (float(k[1]) * 53.975) if k.size() > 1 else 0.0, "inclinazione": float(k[2]) if k.size() > 2 else 0.0})
	var pronti: Array = []
	if not _vpx:
		# motore dell'editor: il ritorno si fa solo se le DUE buche esistono come pezzi del tavolo. I ritorni salvati
		# all'importazione hanno già da/a = id dell'editor (e «vpx» con i nomi VPX); quelli vecchi hanno da/a = nomi VPX.
		var per_vpx := {}
		for bu in _desc.get("buche", []):
			if str(bu.get("vpx", "")) != "":
				per_vpx[str(bu["vpx"]).to_lower()] = str(bu.get("id", ""))
		for r in elenco:
			if not r is Dictionary:
				continue
			var da_id := str(r.get("da", "")).to_lower()
			var a_id := str(r.get("a", "")).to_lower()
			# ritorni vecchi (da script): da/a sono nomi VPX, da tradurre negli id delle buche dell'editor
			if not _buche.has(da_id) and per_vpx.has(da_id):
				da_id = str(per_vpx[da_id]).to_lower()
			if not _buche.has(a_id) and per_vpx.has(a_id):
				a_id = str(per_vpx[a_id]).to_lower()
			if _buche.has(da_id) and _buche.has(a_id):
				var q: Dictionary = r.duplicate(true)
				q["da"] = da_id
				q["a"] = a_id
				pronti.append(q)
		if pronti.size() != elenco.size():
			print("    (motore dell'editor: %d ritorni su %d non hanno le due buche come pezzi del tavolo)" % [elenco.size() - pronti.size(), elenco.size()])
	else:
		# motore VPX: i kicker si cercano per NOME VPX (quelli salvati hanno il nome nel campo «vpx»)
		for r in elenco:
			if not r is Dictionary:
				continue
			var vpx: Array = r.get("vpx", [])
			var q: Dictionary = r.duplicate(true)
			if vpx.size() >= 2:
				q["da"] = str(vpx[0]).to_lower()
				q["a"] = str(vpx[1]).to_lower()
			else:
				q["da"] = str(r.get("da", "")).to_lower()
				q["a"] = str(r.get("a", "")).to_lower()
			pronti.append(q)
	for r in pronti:
		_ritorni[str(r.get("da", "")).to_lower()] = r
	if _ritorni.is_empty():
		print("    ritorni fra buche: nessuno")
	else:
		for id in _ritorni:
			var r: Dictionary = _ritorni[id]
			print("    RITORNO fra buche: «%s» distrugge la pallina → «%s» la ricrea dopo %.2f s, calcio %.0f° a %.0f mm/s" % [
				id, str(r.get("a", "")), float(r.get("tempo", 0.0)), float(r.get("angolo", 0.0)), float(r.get("forza", 0.0))])

## La buca di ritorno in cui si trova la pallina (id) oppure "".
func _buca_di_ritorno(p: Vector2) -> String:
	for id in _ritorni:
		var bu: Dictionary = _buche.get(id, {})
		if bu.is_empty():
			continue
		var pos: Vector2 = bu.get("pos", Vector2.ZERO)
		if p.distance_to(pos) <= float(bu.get("raggio", 20.0)) + _r + 8.0:
			return id
	return ""

## ------------------------------------------------------------------ prove
func _prova(vel: float) -> Dictionary:
	await _nuovo_tavolo()
	_t.togli_tutte()
	await get_tree().physics_frame
	var p0: Vector3 = _catena[0]["punti"][0]
	var p1: Vector3 = _catena[0]["punti"][1]
	var dir := Vector2(p1.x - p0.x, p1.y - p0.y).normalized()
	var partenza := Vector2(p0.x, p0.y) - dir * LARG
	var b: Pallina = _t.genera_pallina(partenza, dir * vel)
	if b == null:
		print("  %5.0f mm/s: pallina non creata" % vel)
		return {"ok": false, "riga": "%.0f mm/s: pallina non creata" % vel}
	_t.imposta_quota_pallina(b, p0.z)
	_visitati = []
	_contatti = []
	_contatti_visti = {}
	_ultimi = []
	var ir := 0                  # rampa in cui si trova (in ordine: non si può saltare avanti)
	var prog := 0.0
	var prog_max := 0.0
	var z_max := 0.0
	var indietro := -1
	var pos_indietro := Vector2.ZERO
	var z_indietro := 0.0
	var rampa_indietro := ""
	var vel_indietro := 0.0
	var fermo_da := -1
	var istante_fermo := -1
	var pos_fermo := Vector2.ZERO
	var z_fermo := 0.0
	var rampa_fermo := ""
	var tick := float(Engine.physics_ticks_per_second)
	var passi := int(_secondi * tick)
	var arrivo := false
	var ritorno_id := ""             # buca di ritorno in cui è entrata la pallina (vuoto = nessuna)
	var ritorno_quando := -1         # fotogramma in cui controllare che sia rinata
	var ritorno_ok := false
	var ritorno_txt := ""
	for i in passi:
		await get_tree().physics_frame
		# R6: se il percorso finisce in una buca di ritorno, la pallina sparisce (in VPX è distrutta e ricreata altrove):
		# non è «pallina persa», si aspetta che rinasca dalla buca d'uscita e che si muova.
		if ritorno_id != "":
			if i >= ritorno_quando:
				# R7 (piccolo, da R6): il nome della buca d'arrivo è la CHIAVE di _buche (le descrizioni hanno solo pos e
				# raggio): prima si stampava «» al posto di «k10».
				var a_id := str((_ritorni[ritorno_id] as Dictionary).get("a", ""))
				var dest: Dictionary = _buche.get(a_id, {})
				var pos_dest: Vector2 = dest.get("pos", Vector2.ZERO)
				var trovata = null
				for bp in _t.palline:
					if bp.global_position.distance_to(pos_dest) <= 150.0:
						trovata = bp
				if trovata != null:
					var vv: Vector2 = _t.velocita_pallina(trovata)
					ritorno_ok = vv.length() > 40.0
					ritorno_txt = "la pallina è rinata in «%s» e va a %.0f mm/s verso %s (a %.1f,%.1f mm, quota %.1f mm, %.0f mm dalla buca)" % [
						a_id, vv.length(), str(vv.normalized().round()),
						trovata.global_position.x, trovata.global_position.y,
						_t.quota_pallina(trovata), trovata.global_position.distance_to(pos_dest)]
				else:
					ritorno_txt = "la pallina NON è rinata in «%s» (palline in campo: %d)" % [a_id, _t.palline.size()]
				print("      %s" % ritorno_txt)
				break
			continue
		if not is_instance_valid(b) or not _t.palline.has(b):
			print("  %5.0f mm/s: pallina persa al fotogramma %d" % [vel, i])
			break
		var p := b.global_position
		var v := _t.velocita_pallina(b)
		var q := _t.quota_pallina(b)
		var passo := _avanza(p, q, ir)
		if bool(passo["ok"]):
			ir = int(passo["rampa"])
			prog = float(passo["prog"])
			if ir < _catena.size() and (_visitati.is_empty() or _visitati[-1] != _catena[ir]["nome"]):
				_visitati.append(_catena[ir]["nome"])
		if prog > prog_max:
			prog_max = prog
			_windows_avanti = _ultimi.duplicate(true)       # la finestra dei 200 ms che finiscono sul punto più avanti
		z_max = maxf(z_max, q)
		if not _ritorni.is_empty():
			var idr := _buca_di_ritorno(p)
			if idr != "":
				ritorno_id = idr
				var rr: Dictionary = _ritorni[idr]
				ritorno_quando = i + int((float(rr.get("tempo", 0.0)) + 0.15) * tick)
				print("      %5d ms: la pallina entra nella buca di ritorno «%s» → «%s» (tempo %.2f s) a %.1f,%.1f mm, quota %.1f mm" % [
					int(i * 1000.0 / tick), idr, str(rr.get("a", "")), float(rr.get("tempo", 0.0)), p.x, p.y, q])
				continue
		var qui := _vicini(p, q, _r + 2.0)
		_segna(qui, q)
		# ultimi 200 ms (per il dettaglio)
		_ultimi.append({"ms": int(i * 1000.0 / tick), "p": p, "z": q, "v": v.length(), "vicini": _vicini(p, q, VICINO), "rampa": ir})
		if _ultimi.size() > 12:
			_ultimi.pop_front()
		if indietro < 0 and prog_max > 80.0 and prog < prog_max - TORNATA_INDIETRO:
			indietro = i
			pos_indietro = p
			z_indietro = q
			vel_indietro = v.length()
			rampa_indietro = _catena[ir]["nome"] if ir < _catena.size() else "fuori"
			_windows_indietro = _ultimi.duplicate(true)      # la finestra dei 200 ms PRIMA dell'inversione
		if v.length() < FERMA:
			if fermo_da < 0:
				fermo_da = i
			elif istante_fermo < 0 and i - fermo_da >= int(0.5 * tick):
				istante_fermo = i
				pos_fermo = p
				z_fermo = q
				rampa_fermo = _catena[ir]["nome"] if ir < _catena.size() else "fuori"
		else:
			fermo_da = -1
		if prog >= _tot - ARRIVO:
			arrivo = true
			break
		if _traccia and i % 5 == 0:
			print("      %5d ms pos=%6.1f,%6.1f quota=%6.1f vel=%5.0f rampa=%-8s avanzo=%6.0f/%6.0f vicini=%s" % [
				int(i * 1000.0 / tick), p.x, p.y, q, v.length(), _catena[ir]["nome"] if ir < _catena.size() else "fuori",
				prog, _tot, str(qui)])
	print("  %5.0f mm/s: rampe %s | avanzo massimo %.0f/%.0f mm (%.0f%%) | quota max pallina %.1f mm" % [
		vel, "→".join(_visitati) if not _visitati.is_empty() else "nessuna", prog_max, _tot,
		100.0 * prog_max / maxf(_tot, 1.0), z_max])
	var riga := ""
	if ritorno_id != "":
		riga = "%.0f mm/s: percorso finito nella buca di ritorno «%s» (VPX: distrugge la pallina e la ricrea in «%s») · %s" % [
			vel, ritorno_id, str((_ritorni[ritorno_id] as Dictionary).get("a", "")), ritorno_txt]
		print("  %s" % riga)
		return {"ok": ritorno_ok, "riga": riga}
	if arrivo and indietro < 0:
		riga = "%.0f mm/s: OK, arriva in fondo (quota max %.1f mm)" % [vel, z_max]
	elif indietro >= 0:
		riga = "%.0f mm/s: TORNA INDIETRO a %.0f ms su %s a %.1f,%.1f mm (pallina a quota %.1f mm, andava a %.0f mm/s): %s" % [
			vel, indietro * 1000.0 / tick, rampa_indietro, pos_indietro.x, pos_indietro.y, z_indietro, vel_indietro,
			_descrizione(_vicini(pos_indietro, z_indietro, VICINO))]
		if _dettaglio:
			_dettaglio_finestra("il punto più avanti raggiunto", _windows_avanti)
	elif istante_fermo >= 0:
		riga = "%.0f mm/s: SI FERMA a %.0f ms su %s a %.1f,%.1f mm (quota %.1f mm): %s" % [
			vel, istante_fermo * 1000.0 / tick, rampa_fermo, pos_fermo.x, pos_fermo.y, z_fermo,
			_descrizione(_vicini(pos_fermo, z_fermo, VICINO))]
	elif z_max < 45.0:
		riga = "%.0f mm/s: TIRO CORTO, la pallina non ha energia per la cima (quota massima %.1f mm): non è un difetto del percorso" % [vel, z_max]
	else:
		riga = "%.0f mm/s: NON arriva (avanzamento %.0f su %.0f mm)" % [vel, prog_max, _tot]
	print("  %s" % riga)
	if not _contatti.is_empty():
		print("      pezzi toccati: %s" % " | ".join(_contatti.slice(0, 20)))
	return {"ok": arrivo and indietro < 0, "riga": riga}

## Un tavolo nuovo per ogni velocità (la pallina, lo stato e le regole devono ripartire da zero).
func _nuovo_tavolo() -> void:
	if _main != null:
		_main.queue_free()
		await get_tree().process_frame
	_main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_t = _main.tavolo
	if _main.regole.has_method("salva_record"):
		_main.regole.salva_record = false
	_t.autoplay = false
	_main.regole.nuova_partita()
	await get_tree().physics_frame

## Avanzamento IN ORDINE: si accetta solo la rampa corrente o quella successiva (mai un'altra che passa di lì).
func _avanza(p: Vector2, q: float, ir: int) -> Dictionary:
	var meglio := {"ok": false, "rampa": ir, "prog": 0.0}
	var migliore_d := 1e20
	for k in [ir, ir + 1]:
		if k < 0 or k >= _catena.size():
			continue
		var punti: PackedVector3Array = _catena[k]["punti"]
		var acc: float = _catena[k]["inizio"]
		for j in range(punti.size() - 1):
			var a := Vector2(punti[j].x, punti[j].y)
			var bb := Vector2(punti[j + 1].x, punti[j + 1].y)
			var lungo := a.distance_to(bb)
			var qq := Geometry2D.get_closest_point_to_segment(p, a, bb)
			var d := qq.distance_to(p)
			var t := 0.0 if lungo <= 0.0 else clampf(a.distance_to(qq) / lungo, 0.0, 1.0)
			var z_r := lerpf(punti[j].z, punti[j + 1].z, t)          # quota della rampa in quel punto (mm)
			var accetta := d <= _r + 25.0 and q >= z_r + _r - 12.0 and q <= z_r + _r + 25.0
			if accetta and d < migliore_d:
				migliore_d = d
				var prog := acc + a.distance_to(qq)
				if k > ir and prog < _catena[k]["inizio"] + 120.0:
					prog = maxf(prog, _catena[k]["inizio"])         # inizio della rampa nuova
				meglio = {"ok": true, "rampa": k, "prog": prog}
			acc += lungo
	return meglio

## ------------------------------------------------------------------ pezzi vicini (dai dati della cottura)
func _prepara_griglia() -> void:
	_cella = 64.0 * MM
	var js := CaricaVPX.spacchetta(_desc.get("vpx_motore")) if _desc.get("vpx_motore") is Dictionary else {}
	if js.is_empty():
		var f := TavoloVPX.file_fisica(_desc, PercorsiVPX.cartella_tavolo)
		if f != "":
			var letto = JSON.parse_string(FileAccess.get_file_as_string(f))
			if letto is Dictionary:
				js = letto
	for u in js.get("urti_tutti", []):
		if not u is Dictionary or not bool(u.get("attivo", true)):
			continue
		if str(u.get("tipo", "")) in ["sensore", "buca", "kicker"]:
			continue
		var bx: Array = u.get("box", [])
		if bx.size() < 6:
			continue
		if str(u.get("tipo", "")) == "sfera" or str(u.get("tipo", "")) == "cerchio":
			continue
		for cx in range(int(floorf(bx[0] * MM / _cella)), int(floorf(bx[3] * MM / _cella)) + 1):
			for cy in range(int(floorf(bx[1] * MM / _cella)), int(floorf(bx[4] * MM / _cella)) + 1):
				var chiave := Vector2i(cx, cy)
				if not _griglia.has(chiave):
					_griglia[chiave] = []
				_griglia[chiave].append(u)
	print("    forme d'urto collidabili caricate nella griglia: %d celle (per sapere cosa tocca la pallina)" % _griglia.size())

## Pezzi collidabili entro `raggio` mm dalla pallina (e nella sua fascia di quota), con nome e quota.
func _vicini(p: Vector2, q: float, raggio: float) -> Array:
	var out: Array = []
	if _vpx:
		var cx := int(floorf(p.x / _cella))
		var cy := int(floorf(p.y / _cella))
		var visti := {}
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for u in _griglia.get(Vector2i(cx + dx, cy + dy), []):
					if visti.has(u):
						continue
					visti[u] = true
					var bx: Array = u.get("box", [])
					var d := Vector2(clampf(p.x, bx[0] * MM, bx[3] * MM), clampf(p.y, bx[1] * MM, bx[4] * MM)).distance_to(p)
					if d > raggio:
						continue
					var z0: float = bx[2] * MM
					var z1: float = bx[5] * MM
					# un pezzo conta se la pallina può toccarlo in quota (alfa = centro della pallina meno il raggio)
					if q + _r < z0 or q - _r > z1:
						continue
					out.append({"nome": str(u.get("parte", "?")), "z0": z0, "z1": z1, "d": d, "tipo": str(u.get("tipo", ""))})
	else:
		for corpo in _t.get_children():
			if not (corpo is CollisionObject2D) or not corpo.has_meta("id"):
				continue
			var vicino := false
			for figlio in corpo.get_children():
				if figlio is CollisionShape2D and figlio.shape is SegmentShape2D:
					var sh: SegmentShape2D = figlio.shape
					var qq := Geometry2D.get_closest_point_to_segment(p, sh.a + corpo.global_position, sh.b + corpo.global_position)
					if qq.distance_to(p) <= raggio:
						vicino = true
						break
			if vicino:
				out.append({"nome": str(corpo.get_meta("id")), "z0": 0.0, "z1": 0.0, "d": 0.0, "tipo": "muro"})
	return out

func _descrizione(qui: Array) -> String:
	if qui.is_empty():
		return "nessun pezzo collidabile entro %.0f mm" % VICINO
	qui.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	var parti: Array = []
	var gia := {}
	for e in qui:
		if gia.has(e["nome"]):
			continue
		gia[e["nome"]] = true
		if parti.size() >= 6:
			break
		parti.append("%s a %.1f mm (quota %.0f-%.0f mm)" % [e["nome"], e["d"], e["z0"], e["z1"]])
	return ", ".join(parti)

func _segna(qui: Array, q: float) -> void:
	for e in qui:
		var chiave := "%s" % e["nome"]
		if _contatti_visti.has(chiave):
			continue
		_contatti_visti[chiave] = true
		_contatti.append("%s (quota pezzo %.0f-%.0f mm, pallina a %.0f)" % [e["nome"], e["z0"], e["z1"], q])

## Gli ultimi 200 ms prima di un momento dato, ogni 20 ms, con tutti i pezzi entro 40 mm.
func _dettaglio_finestra(quando: String, finestra: Array) -> void:
	print("      --- ultimi %d ms prima di %s (ogni ~20 ms), pezzi collidabili entro %.0f mm ---" % [
		finestra.size() * 16, quando, VICINO])
	for e in finestra:
		var p: Vector2 = e["p"]
		print("        %5d ms pos=%6.1f,%6.1f quota=%6.1f vel=%5.0f mm/s rampa=%-8s vicini: %s" % [
			e["ms"], p.x, p.y, e["z"], e["v"], _catena[e["rampa"]]["nome"] if int(e["rampa"]) < _catena.size() else "fuori",
			_descrizione(e["vicini"])])

## ------------------------------------------------------------------ prova: togliere un pezzo dalle forme d'urto
func _togli_pezzo(m, elenco: String):
	if elenco == "" or not m is Dictionary:
		return m
	var js := CaricaVPX.spacchetta(m)
	if js.is_empty():
		return m
	var nomi := {}
	for n in elenco.split(",", false):
		nomi[n.strip_edges().to_lower()] = true
	var prima: int = (js.get("urti_tutti", []) as Array).size()
	var restanti: Array = []
	for u in js.get("urti_tutti", []):
		if u is Dictionary and nomi.has(str(u.get("parte", "")).to_lower()):
			continue
		restanti.append(u)
	js["urti_tutti"] = restanti
	print("    PROVA: tolti «%s» dalle forme d'urto (%d oggetti tolti su %d)" % [elenco, prima - restanti.size(), prima])
	return CaricaVPX.impacchetta(js)

## ------------------------------------------------------------------ modo flipper: la velocità di un tiro vero
func _modo_flipper() -> void:
	_vpx = str(_desc.get("motore_fisico", "")) == "vpx" or Parametri.argomenti.has("motore_vpx")
	print("=== PROVA TIRO VERO (paletta destra) sul tavolo %s" % str(_desc.get("nome", "")))
	_desc["motore_fisico"] = "vpx" if _vpx else ""
	Parametri.argomenti["partita"] = ""
	var temp := OS.get_temp_dir().path_join("prova_tiro.tavolo")
	FileTavolo.salva(_desc, temp)
	Parametri.argomenti["tavolo_file"] = temp
	_main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame
	_t = _main.tavolo
	if _main.regole.has_method("salva_record"):
		_main.regole.salva_record = false
	_t.autoplay = false
	_main.regole.nuova_partita()
	await get_tree().physics_frame
	print("    motore in uso: %s" % _t.descrizione_motore())
	if _vpx:
		_prepara_griglia()
	# R6: la velocità vera dei tiri si misura GIOCANDO (pilota automatico): il massimo nel campo basso (dove stanno le
	# palette) e il massimo al passaggio vicino all'imbocco della rampa scelta. Niente numeri inventati.
	var imbocco := Vector2.ZERO
	if not _catena.is_empty():
		var p0: Vector3 = _catena[0]["punti"][0]
		imbocco = Vector2(p0.x, p0.y)
	_t.autoplay = true
	var vel_trovate: Array = []
	var massimo := 0.0
	var massimo_pos := Vector2.ZERO
	var al_imbocco := 0.0
	var giri := 0
	for i in int(_secondi * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		for b in _t.palline:
			var v := _t.velocita_pallina(b)
			giri += 1
			if v.length() > massimo:
				massimo = v.length()
				massimo_pos = b.global_position
			if imbocco != Vector2.ZERO and b.global_position.distance_to(imbocco) < 60.0 and v.length() > al_imbocco:
				al_imbocco = v.length()
	if massimo > 0.0:
		vel_trovate.append(massimo)
		print("      velocità massima delle palline in gioco: %.0f mm/s a %.1f,%.1f mm" % [massimo, massimo_pos.x, massimo_pos.y])
	if al_imbocco > 0.0:
		print("      velocità massima entro 60 mm dall'imbocco di «%s»: %.0f mm/s" % [_catena[0]["nome"] if not _catena.is_empty() else "?", al_imbocco])
	if vel_trovate.is_empty():
		print("TIRO VERO: la pallina non è partita dalla paletta (nessuna misura)")
		get_tree().quit(2)
		return
	var somma := 0.0
	for v in vel_trovate:
		somma += v
	print("TIRO VERO: %d misure, velocità massima %.0f mm/s, media %.0f mm/s (motore %s)" % [
		vel_trovate.size(), massimo, somma / vel_trovate.size(), _t.descrizione_motore()])
	get_tree().quit(0)
