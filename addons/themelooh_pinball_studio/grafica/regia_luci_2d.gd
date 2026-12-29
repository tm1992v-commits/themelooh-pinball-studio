# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## guida al tiro); cambia solo l'uscita, disegnata in 2D.
## Nessuna regola di gioco qui: legge lo stato delle regole (stato_luci) e riceve gli effetti (segnale `effetto`).
##
## Le luci lavorano a LIVELLI:
##  1. base       luce decisa dalle regole (0 spenta, 1 accesa, 2 lampeggia) + luci d'atmosfera che «respirano»
##  2. lampi      il pezzo appena colpito (bumper, fionde, bersagli) si accende di colpo e si spegne
##  3. effetti    sequenze che si muovono sul tavolo: onda, spazzata, girandola, lampeggio, stroboscopio, flash
##  4. spettacoli effetti «grandi» (jackpot, multiball, missioni): abbassano per un attimo le altre luci e la luce
##                d'ambiente, così lo spettacolo si legge bene (contrasto), poi tutto torna normale.
## Costo (Raspberry Pi 4): tutti gli aloni sono UN solo MultiMesh2D (un colore per lampada) e tutti i LED un altro:
## 2 disegni per fotogramma. Niente luci di Godot; stati a 30 Hz.
class_name RegiaLuci2D
extends Node2D

var vista: Vista2D
var tavolo: TavoloFisico
var regole: RegoleBase
var cfg: Script
var t := 0.0
var _lampade: Array = []              # Dictionary: nome, pos (mm), r, col, stile, i_alone
var _acc := {}                        # nome -> 0..1
var _col := {}                        # nome -> colore attuale
var _effetti: Array = []
var _grande := 0.0
var _t_stati := 0.0
var _t_attesa := 0.0
var _i_attesa := 0
var spettacoli := 0                   # quanti effetti «grandi» sono partiti (per i test)
var spettacoli_partiti := 0           # v0.17: spettacoli di luce del tavolo partiti (eventi e attesa; per i test)
var intensita := 1.0                  # forza degli aloni ([grafica] luci_intensita)
var luci_regole := {}                 # ultimo stato delle luci deciso dalle regole (anche per i bersagli della vista)
var _aloni: MultiMesh
var _led: MultiMesh
var _pos_aloni: Array = []            # [centro, lato]
var _pos_led: Array = []
var _nodo_aloni: MultiMeshInstance2D
# 01/12 (punto D): luci dei tavoli importati da VPX con il motore delle luci di VPX (LuciVPX, C++: light.cpp e bulb.cpp
# GPL originali): accensione, lampeggio a schema e dissolvenza (anche lampadina a incandescenza) come in VPX. Le regole
# decidono SOLO lo stato (spenta / accesa / lampeggia); quanto è accesa istante per istante lo calcola VPX.
var luci_vpx = null                   # LuciVPX, o null (libreria C++ assente: si usa la regia di prima)
var _id_vpx := {}                     # nome dell'inserto -> [id in LuciVPX, intensità piena VPX, ultimo stato]
var _script_vero = null               # L1: ScriptTavoloVPX quando il tavolo gioca con lo script vero (altrimenti null)
var _vpx_di_script := {}              # L1: nome VPX della luce (minuscolo) -> nome dell'inserto in _id_vpx
var _stato_editor := {}               # D42: nome VPX della luce (minuscolo) -> State messo nell'editor, se non è 0
var _ms_vpx := 0.0
# 02/12 (PERF-007): una sola chiamata alla libreria C++ per tutte le luci VPX di ogni aggiornamento (prima ~190 chiamate), e
# le cose che non cambiano nel giro (tilt, attesa, argomenti di prova) lette una volta sola
var _vtutte := PackedFloat32Array()   # accensione attuale di ogni luce VPX (indice = id in LuciVPX)
var _tilt := false
var _attesa := false
var _prova_tutte := false             # --tutte_luci
var _prova_tutte_inserti := false     # --tutte_luci=inserti
var _lampade_piano: Array = []        # inserti e luci grandi: si ricalcolano solo se cambia qualcosa
var _lampade_vive: Array = []         # le altre (atmosfera, bumper, fionde, LED): dipendono dal tempo, ogni volta
var _nomi_piano := {}                 # nomi delle lampade del piano
var _calma_prec := false
var _ctx_prec: Array = []
var _luci_prec := {}
var _vtutte_prec := PackedFloat32Array()
var _verifica := false                # --verifica_luci: confronta lo stato delle luci col calcolo di prima
var verifiche_luci := 0               # (prova) quante verifiche fatte
var errori_luci := 0                  # (prova) quante volte il calcolo nuovo era diverso da quello di prima
var diversi_luci := 0                 # R13B (prova) luci diverse dal ricalcolo completo (deve essere 0)
var diversi_regole := 0               # R13B (prova) stati delle regole diversi dal calcolo diretto (le sequenze li bloccano: non è un errore)
## l'alone di Godot intorno resta appena accennato (prima 1.0 = nuvole di colore che coprivano il disegno)
const ALONE_VPX := 0.3
## 01/12: effetti dell'illuminazione generale (come «GiEffect» degli script: 2 = a caso, 1 = lampeggio), con i nostri
## eventi: pallina extra, missione/battaglia vinta, bonus. [tipo, durata s]. Sequenze esatte di VPX (LightSeq) = poi.
const EFFETTI_GI := {"pallina_extra": ["caso", 1.0], "missione_completa": ["caso", 1.0], "bonus": ["lampeggio", 1.0]}
var _gi_effetto: Array = []           # [inizio, tipo, durata]
# 01/12: lampi letti dallo script («Pezzo_Hit» → FlashForMs): pezzo colpito -> luci che lampeggiano per un po'
var _lampi_di := {}                   # id del pezzo -> [[nome luce, durata s, passo s, stato finale]]
var _lampi_attivi := {}               # nome luce -> [inizio, durata, passo, finale]
## R8H (06/12): SEQUENZE DI LUCI del tavolo (i pezzi «lightseq» di VPX, grafica/sequenze_luci.gd). Le mette il gioco
## (motore/main.gd) e le fa avanzare lui; qui si legge solo lo stato acceso/spento che vogliono in questo istante.
var sequenze_luci: SequenzeLuci = null
var _vsq_prec := 0
var _bloccate_seq := {}               # id della luce -> stato mandato 0/1: luci in mano a una sequenza (m_lockedByLS)
var _vsq_script := -1
var _eff_prec := 0                    # R13B: quanti effetti erano vivi al giro prima (fine di un effetto = si rifà il giro)

func prepara(v: Vista2D, script_luci: Script) -> void:
	vista = v
	tavolo = v.tavolo
	regole = v.regole
	cfg = script_luci
	intensita = float(Parametri.valore("grafica", "luci_intensita", 1.0))
	_prova_tutte = Parametri.argomenti.has("tutte_luci")
	_prova_tutte_inserti = Parametri.arg("tutte_luci") == "inserti"
	_verifica = Parametri.argomenti.has("verifica_luci")
	var d: Dictionary = vista.desc
	var basso := Parametri.qualita() == "bassa"
	for a in cfg.atmosfera():
		_lampada(a[0], a[1], float(a[2]) * (0.7 if basso else 1.0), a[3], "morbida")
	if ClassDB.class_exists("LuciVPX") and not Parametri.argomenti.has("luci_senza_vpx"):
		luci_vpx = ClassDB.instantiate("LuciVPX")
	for info in d["inserti"]:
		var dim: Vector2 = info["dim"]
		var lv = info.get("luce_vpx")
		if lv is Dictionary and float(lv.get("raggio", 0.0)) > 0.0:
			# alone grande quanto il «Falloff» della luce in VPX, col suo colore (l'immagine cotta è ritagliata
			# sull'inserto: l'alone è la luce che VPX spande intorno)
			_lampada(info["id"], info["pos"], float(lv["raggio"]) * 2.0 / 4.4, CaricaVPX.colore_vpx(int(lv["colore"])), "lente")
			_lampade[-1]["forza_alone"] = ALONE_VPX
		else:
			_lampada(info["id"], info["pos"], maxf(dim.x, dim.y) * 0.5, info["colore"], "lente")
		if luci_vpx and lv is Dictionary and float(lv.get("intensita", 0.0)) > 0.0:
			var id: int = luci_vpx.aggiungi(float(lv["intensita"]), int(lv["fader"]), float(lv["su"]), float(lv["giu"]),
				str(lv["schema"]), int(lv["intervallo"]), 0.0)
			var ins_id := str(info["id"])
			_id_vpx[ins_id] = [id, float(lv["intensita"]), 0.0, str(info.get("luce_modo", ""))]
			_vpx_di_script[str(info.get("vpx", ins_id)).to_lower()] = ins_id
			_ricorda_stato(str(info.get("vpx", ins_id)), lv)
	# 01/12: luci grandi (immagine cotta con il suo bagliore: niente alone in più)
	for g in d.get("luci_grandi", []):
		_lampade.append({"nome": str(g["id"]), "pos": g["pos"], "r": 0.0, "col": Color.WHITE, "stile": "grande", "i_alone": -1,
			"gi": bool(g.get("gi", false))})
		var lg = g.get("luce_vpx")
		if luci_vpx and lg is Dictionary and float(lg.get("intensita", 0.0)) > 0.0:
			var idg: int = luci_vpx.aggiungi(float(lg["intensita"]), int(lg["fader"]), float(lg["su"]), float(lg["giu"]),
				str(lg["schema"]), int(lg["intervallo"]), 0.0)
			var g_id := str(g["id"])
			_id_vpx[g_id] = [idg, float(lg["intensita"]), 0.0, str(g.get("luce_modo", ""))]
			_vpx_di_script[str(g.get("vpx", g_id)).to_lower()] = g_id
			_ricorda_stato(str(g.get("vpx", g_id)), lg)
	for b in d["bumper"]:
		_lampada(b["id"], b["pos"], float(b["raggio"]), cfg.colore_pezzo(b["id"]), "bumper")
	for f in d["fionde"]:
		var c: Vector2 = (Vector2(f["punti"][0]) + Vector2(f["punti"][1]) + Vector2(f["punti"][2])) / 3.0
		_lampada(f["id"], c, 26.0, Color(0.5, 0.95, 1.0), "fionda")
	if cfg.has_method("led"):
		var leds: Array = led_2d()
		for i in leds.size():
			_pos_led.append(leds[i])
			_lampade.append({"nome": "led_%d" % i, "pos": leds[i], "r": 6.0, "col": Color.WHITE, "stile": "led",
				"i_led": i, "i_alone": _nuovo_alone(leds[i], 20.0), "frazione": float(i) / leds.size()})
	_crea_multimesh()
	for l in _lampade:
		# solo le luci col motore di VPX: il loro «lampeggia» lo fa VPX (si vede in _vtutte); le altre luci lampeggiano col
		# tempo delle regole e si ricalcolano sempre
		if (l["stile"] == "lente" or l["stile"] == "grande") and _id_vpx.has(l["nome"]):
			l["_vid"] = int((_id_vpx[l["nome"]] as Array)[0])
			l["_ps"] = -1
			l["_pv"] = -1.0
			_lampade_piano.append(l)
			_nomi_piano[l["nome"]] = true
		else:
			_lampade_vive.append(l)
	_collega_script()
	regole.effetto.connect(evento)
	for info in (d["inserti"] as Array) + (d.get("luci_grandi", []) as Array):
		for lp in info.get("luce_lampi", []):
			var pz := str(lp.get("pezzo", ""))
			if not _lampi_di.has(pz):
				_lampi_di[pz] = []
			_lampi_di[pz].append([str(info["id"]), float(lp["durata"]), float(lp["passo"]), int(lp.get("finale", 0))])
	if not _lampi_di.is_empty() and tavolo:
		tavolo.evento.connect(_su_evento_tavolo)

## L1 (17/12/2026): con lo script vero acceso, le luci che hanno un id in LuciVPX prendono lo stato SOLO dallo
## script (State 0/1/2, BlinkPattern, BlinkInterval). Le Init dello script girano prima della grafica (main.gd:
## add_child(tavolo) → vista.prepara), quindi si riapplicano in ordine le scritture già fatte; poi si ascolta il segnale.
func _collega_script() -> void:
	if tavolo == null or not tavolo.has_method("script_vero_acceso") or not tavolo.script_vero_acceso():
		return
	_script_vero = tavolo.script_tavolo() if tavolo.has_method("script_tavolo") else null
	if _script_vero == null:
		return
	if _script_vero.has_signal("luce_scritta"):
		_script_vero.luce_scritta.connect(_su_luce_scritta)
	# D42: prima lo State dell'editor, poi le scritture già fatte dallo script (che vincono)
	if not Parametri.argomenti.has("luci_nascono_spente"):
		for nome in _stato_editor:
			_su_luce_scritta(str(nome), "State", _stato_editor[nome])
	for s in _script_vero.scritture_luci():
		if s is Array and (s as Array).size() >= 3:
			_su_luce_scritta(str(s[0]), str(s[1]), s[2])
	if luci_vpx:
		_vtutte = luci_vpx.tutte()
		if "luci_vive" in _script_vero:
			_script_vero.luci_vive = _luce_viva
			if _script_vero.has_method("luci_vive_nel_motore"):
				var id_luci := {}
				for n in _vpx_di_script:
					if _id_vpx.has(str(_vpx_di_script[n])):
						id_luci[str(n)] = int((_id_vpx[str(_vpx_di_script[n])] as Array)[0])
				_script_vero.luci_vive_nel_motore(luci_vpx, id_luci)

## Light::GetInPlay* dello script (light.cpp 1389-1407): la luce vera, con sequenze, lampeggio e dissolvenza.
## null = luce che la regia non ha.
func _luce_viva(nome: String, membro: String):
	var ins := str(_vpx_di_script.get(nome, ""))
	if ins == "" or luci_vpx == null or not _id_vpx.has(ins):
		return null
	var id := int((_id_vpx[ins] as Array)[0])
	match membro:
		"getinplaystate":
			return luci_vpx.stato(id)
		"getinplaystatebool":
			return luci_vpx.accesa(id)
	return luci_vpx.intensita(id)

## D42: ricorda lo State dell'editor di una luce (interruttore: argomento «luci_nascono_spente»).
func _ricorda_stato(nome_vpx: String, luce: Dictionary) -> void:
	var s := float(luce.get("stato", 0.0))
	if s != 0.0:
		_stato_editor[nome_vpx.to_lower()] = s

## L1: una luce ha ricevuto dallo script State, BlinkPattern o BlinkInterval.
func _su_luce_scritta(nome: String, membro: String, valore) -> void:
	if luci_vpx == null or _script_vero == null:
		return
	var ins := str(_vpx_di_script.get(nome.to_lower(), ""))
	if ins == "" or not _id_vpx.has(ins):
		return
	var v: Array = _id_vpx[ins]
	var id := int(v[0])
	match membro.to_lower():
		"state":
			var s := float(valore) if valore != null else 0.0
			v[2] = s
			# con la luce bloccata da una sequenza lo State si ricorda soltanto (VPX light.cpp put_State)
			if not _bloccate_seq.has(ins):
				luci_vpx.imposta_stato(id, s)
				if id < _vtutte.size():
					_vtutte[id] = luci_vpx.intensita(id)
		"blinkpattern":
			luci_vpx.imposta_schema(id, str(valore) if valore != null else "")
		"blinkinterval":
			luci_vpx.imposta_intervallo(id, int(valore) if valore != null else 0)

## L1: accensione di una luce comandata dallo script: f = min(currentIntensity / intensità cotta, 1)
## (VUPIICS Play2D.cpp 2934-2940).
func _vpx_da_script(nome: String) -> float:
	var v: Array = _id_vpx[nome]
	var id := int(v[0])
	var inten := float(_vtutte[id]) if id < _vtutte.size() else float(luci_vpx.intensita(id))
	return clampf(inten / float(v[1]), 0.0, 1.0)

## Pezzo colpito: partono i suoi lampi (come FlashForMs nello script del tavolo: acceso/spento ogni «passo» per «durata»)
func _su_evento_tavolo(_tipo: String, id: String, _pos: Vector2) -> void:
	for lp in _lampi_di.get(id, []):
		_lampi_attivi[lp[0]] = [t, lp[1], lp[2], lp[3]]

## Stato di un lampo in corso (1 acceso, 0 spento), -1 = nessun lampo (finito: si torna alla regola della luce)
func _lampo_stato(nome: String) -> int:
	if not _lampi_attivi.has(nome):
		return -1
	var la: Array = _lampi_attivi[nome]
	var tt := t - float(la[0])
	if tt >= float(la[1]):
		_lampi_attivi.erase(nome)
		return -1
	return 1 if int(tt / float(la[2])) % 2 == 0 else 0

## LED del mobile in 2D: le stesse file del 3D (su a sinistra, in alto, giù a destra, nello stesso ordine), portate
## sul bordo di legno che si vede intorno al piano.
func led_2d() -> Array:
	var out: Array = []
	var largo: float = Vector2(vista.desc["dimensioni"]).x
	for l in cfg.led():
		var p: Vector2 = l[0]
		if p.x < 0.0:
			p.x = -4.0
		elif p.x > largo:
			p.x = largo + 4.0
		if p.y < 0.0:
			p.y = -4.0
		out.append(p)
	return out

func _lampada(nome: String, pos: Vector2, r: float, col: Color, stile: String) -> void:
	var scala: float = {"morbida": 2.0, "lente": 4.4, "bumper": 4.2, "fionda": 3.2}[stile]
	_lampade.append({"nome": nome, "pos": pos, "r": r, "col": col, "stile": stile, "i_alone": _nuovo_alone(pos, r * scala)})

func _nuovo_alone(pos: Vector2, lato: float) -> int:
	_pos_aloni.append([pos, lato])
	return _pos_aloni.size() - 1

func _crea_multimesh() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	_aloni = MultiMesh.new()
	_aloni.transform_format = MultiMesh.TRANSFORM_2D
	_aloni.use_colors = true
	_aloni.mesh = qm
	_aloni.instance_count = _pos_aloni.size()
	for i in _pos_aloni.size():
		var lato: float = _pos_aloni[i][1]
		_aloni.set_instance_transform_2d(i, Transform2D(0.0, Vector2(lato, lato), 0.0, _pos_aloni[i][0]))
		_aloni.set_instance_color(i, Color(0, 0, 0, 0))
	_nodo_aloni = MultiMeshInstance2D.new()
	_nodo_aloni.multimesh = _aloni
	_nodo_aloni.texture = vista.tex_alone()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_nodo_aloni.material = add
	add_child(_nodo_aloni)
	if _pos_led.is_empty():
		return
	var lm := QuadMesh.new()
	lm.size = Vector2(5, 7)
	_led = MultiMesh.new()
	_led.transform_format = MultiMesh.TRANSFORM_2D
	_led.use_colors = true
	_led.mesh = lm
	_led.instance_count = _pos_led.size()
	for i in _pos_led.size():
		var p: Vector2 = _pos_led[i]
		# LED delle file in alto: coricati
		_led.set_instance_transform_2d(i, Transform2D(PI * 0.5 if p.y < 0.0 else 0.0, p))
		_led.set_instance_color(i, Color(0.1, 0.1, 0.1))
	var mi := MultiMeshInstance2D.new()
	mi.multimesh = _led
	add_child(mi)

# ================================================================ eventi
## Ogni effetto delle regole avvia gli effetti di luce della tabella EVENTI del tavolo.
func evento(nome: String, pos: Vector2) -> void:
	if EFFETTI_GI.has(nome):
		_gi_effetto = [t, EFFETTI_GI[nome][0], float(EFFETTI_GI[nome][1])]
	var eventi: Dictionary = cfg.EVENTI
	# v0.11: effetto scelto nell'editor per questo tavolo (desc["luci_eventi"])
	var scelto = RegiaDati.effetto_luce(vista.desc, nome)
	# v0.17: spettacolo chiamato direttamente (azione di una missione: evento «spettacolo:NOME»)
	if nome.begins_with("spettacolo:"):
		scelto = RegiaDati.spettacolo(vista.desc, nome.substr(11))
		if not scelto.is_empty():
			spettacoli_partiti += 1
	if scelto == null and not eventi.has(nome):
		return
	for spec in (scelto if scelto != null else eventi[nome]):
		var e: Dictionary = (spec as Dictionary).duplicate()
		if typeof(e.get("col")) == TYPE_STRING:
			e["col"] = cfg.colore_missione_attiva(regole)
		if not e.has("c"):
			e["c"] = pos if pos != Vector2.ZERO else (_centro_tavolo() if nome.begins_with("spettacolo:") or scelto != null else cfg.CENTRO)
		e["t0"] = t + float(e.get("dopo", 0.0))
		if e.get("grande", false):
			spettacoli += 1
		_effetti.append(e)
	if _effetti.size() > 24:
		_effetti = _effetti.slice(_effetti.size() - 24)

## v0.17: centro del tavolo vero (i tavoli dell'editor hanno misure diverse da quelle di base).
func _centro_tavolo() -> Vector2:
	return Vector2(vista.desc.get("dimensioni", Vector2(634, 1240))) * 0.5

## R13B: sotto questa soglia un effetto NON conta (un milionesimo di accensione: invisibile anche con l'alone al massimo)
## e il contributo vale esattamente 0. Serve perché exp(-x²) non arriva MAI a zero: senza soglia una «spazzata» dava il
## suo colore (caldo/freddo) a TUTTE le luci del tavolo anche a un metro dalla sua fascia, e allora nessuna luce si poteva
## saltare nel ricalcolo (era questo, insieme al «contesto» globale, a far ricalcolare tutte le luci a ogni giro).
const CONTRIBUTO_MIN := 0.000001

## Quanto un effetto accende una lampada (0..1) in questo istante. Chi la usa scarta i valori sotto CONTRIBUTO_MIN.
func _contributo(e: Dictionary, l: Dictionary) -> float:
	var tt: float = t - float(e["t0"])
	var dur: float = e["dur"]
	if tt < 0.0 or tt > dur:
		return 0.0
	if e.has("zona"):
		var dentro := false
		for z in e["zona"]:
			if (l["nome"] as String).begins_with(z):
				dentro = true
				break
		if not dentro:
			return 0.0
	var k := tt / dur
	var c: Vector2 = l["pos"]
	match e["tipo"]:
		"flash":
			return (1.0 - k) * (1.0 - k)
		"onda":
			var dd := c.distance_to(e["c"])
			if e.has("max") and dd > float(e["max"]):
				return 0.0
			var x := (dd - float(e["vel"]) * tt) / float(e["larg"])
			return exp(-x * x) * (1.0 - k * 0.6)
		"spazzata":
			var y0 := lerpf(1100.0, -60.0, k) if float(e["verso"]) < 0.0 else lerpf(-60.0, 1100.0, k)
			var x := (c.y - y0) / 80.0
			return exp(-x * x)
		"girandola":
			var a := (c - (e["c"] as Vector2)).angle()
			var s := k * TAU * float(e["giri"])
			var diff := minf(absf(wrapf(a - s, -PI, PI)), absf(wrapf(a - s - PI, -PI, PI)))
			return exp(-(diff / 0.45) * (diff / 0.45)) * (1.0 - k * 0.3)
		"lampeggio", "strobo":
			return 1.0 if fmod(tt * float(e["freq"]), 1.0) < 0.45 else 0.0
	return 0.0

## R13B: un effetto VIVO può arrivare a questa lampada? Serve solo a non ricalcolare (e non ridisegnare) le luci che
## l'effetto non può toccare: le stesse condizioni con cui _contributo restituisce 0 (effetto finito, zona con un altro
## nome, onda oltre il suo raggio massimo, spazzata lontana dalla sua fascia). Gli altri tipi (flash, girandola,
## lampeggio, strobo) arrivano a tutte le luci e quindi si ricalcolano sempre, come prima. Il taglio della spazzata
## (360 mm, cioè 4,5 volte la larghezza della fascia) lascia fuori solo contributi sotto 2×10⁻⁹: invisibili.
func _effetto_arriva(e: Dictionary, l: Dictionary) -> bool:
	var tt: float = t - float(e["t0"])
	if tt < 0.0 or tt > float(e["dur"]):
		return false
	if e.has("zona"):
		var dentro := false
		for z in e["zona"]:
			if (str(l["nome"])).begins_with(str(z)):
				dentro = true
				break
		if not dentro:
			return false
	var c: Vector2 = l["pos"]
	match str(e["tipo"]):
		"onda":
			return not e.has("max") or c.distance_to(e["c"]) <= float(e["max"])
		"spazzata":
			var k := tt / float(e["dur"])
			var y0 := lerpf(1100.0, -60.0, k) if float(e["verso"]) < 0.0 else lerpf(-60.0, 1100.0, k)
			return absf(c.y - y0) <= 360.0
	return true

# ================================================================ stato di base
func _base(l: Dictionary, luci: Dictionary, sequenza := -2) -> float:
	var nome: String = l["nome"]
	# L1: con lo script vero acceso e un id in LuciVPX, la luce prende lo stato SOLO dallo script: regole, sequenze,
	# lampi e attesa di TPS non la toccano.
	if _script_vero != null and _id_vpx.has(nome):
		return _vpx_da_script(nome)
	# R8H: una SEQUENZA DI LUCI (lightseq di VPX) sta accendendo/spegnendo questa luce in questo istante: vince sulle
	# regole, come in VPX dove la sequenza blocca la luce (light.cpp: m_lockedByLS). La luce col motore di VPX passa
	# dalla sua dissolvenza (VPX fa lo stesso: setInPlayState).
	var sq := _seq_stato(nome) if sequenza == -2 else sequenza
	if sq >= 0:
		return _vpx(nome, sq, true) if _id_vpx.has(nome) else float(sq)
	if _tilt:
		return 0.0
	var attesa := _attesa
	if _prova_tutte and (l["stile"] == "lente" or (l["stile"] == "grande" and not _prova_tutte_inserti)):
		return 1.0                # prova (sviluppo, 28/11): tutte le luci del piano accese, per vedere che ci sono tutte
	match l["stile"]:
		"led":
			var c: Array = cfg.colore_led(regole, t, float(l["frazione"]), attesa)
			l["col"] = c[0]
			return float(c[1])
		"morbida":
			return (0.22 if attesa else 0.32) + 0.06 * sin(t * 0.9 + float(nome.hash() % 7) * 1.7)
		"bumper":
			return 0.0 if attesa else (0.75 if regole.multiball else 0.4)
		"fionda":
			return 0.0 if attesa else 0.15
	if attesa:
		return _vpx(nome, -1) if _id_vpx.has(nome) else 0.0
	var st := int(luci.get(nome, 0))
	if not _gi_effetto.is_empty() and bool(l.get("gi", false)):
		var tg := t - float(_gi_effetto[0])
		if tg > float(_gi_effetto[2]):
			_gi_effetto = []
		elif _gi_effetto[1] == "lampeggio":
			st = 1 if int(tg / 0.08) % 2 == 0 else 0
		else:
			st = 1 if (hash(nome) + int(tg / 0.05) * 7919) % 3 != 0 else 0
	var ls := _lampo_stato(nome) if not _lampi_attivi.is_empty() else -1
	if ls >= 0:
		st = ls
		if _id_vpx.has(nome):
			var vv: Array = _id_vpx[nome]
			var s2 := float(ls)
			if s2 != float(vv[2]):
				vv[2] = s2
				luci_vpx.imposta_stato(int(vv[0]), s2)
				_vtutte[int(vv[0])] = luci_vpx.intensita(int(vv[0]))
			return clampf(_vtutte[int(vv[0])] / float(vv[1]), 0.0, 1.0)
		return float(ls)
	if _id_vpx.has(nome):
		return _vpx(nome, st)
	match st:
		1:
			return 1.0
		2:
			return 1.0 if fmod(t * 4.0, 1.0) < 0.55 else 0.12
	return 0.0

## Accensione (0..1) di una luce col motore di VPX. st = stato deciso dalle regole (0 spenta, 1 accesa, 2 lampeggia;
## -1 = fuori partita). Una luce «lampeggia» letta dallo script lampeggia col SUO schema e passo di VPX (BlinkPattern,
## BlinkInterval): le regole alternano 1/0 col loro orologio, qui invece lo fa VPX.
func _vpx(nome: String, st: int, forzato := false) -> float:
	var v: Array = _id_vpx[nome]
	var stato := 0.0
	if st < 0:
		stato = 0.0
	elif not forzato and (v[3] == "lampeggia" or st == 2):
		stato = 2.0
	elif st == 1:
		stato = 1.0
	if stato != float(v[2]):
		v[2] = stato
		luci_vpx.imposta_stato(int(v[0]), stato)
		_vtutte[int(v[0])] = luci_vpx.intensita(int(v[0]))   # cambiata adesso: si rilegge subito (come prima)
	return clampf(_vtutte[int(v[0])] / float(v[1]), 0.0, 1.0)

## Luce in mano a una sequenza (m_lockedByLS): acceso/spento come la sequenza, e a sequenza finita torna allo State
## ricordato (quello scritto dallo script mentre era bloccata).
func _applica_sequenze_script() -> void:
	if _script_vero == null or sequenze_luci == null or luci_vpx == null or sequenze_luci.versione == _vsq_script:
		return
	_vsq_script = sequenze_luci.versione
	for id in _id_vpx:
		var sq := sequenze_luci.stato(str(id))
		if sq >= 0 and int(_bloccate_seq.get(id, -1)) != sq:
			_bloccate_seq[id] = sq
			luci_vpx.imposta_stato(int(_id_vpx[id][0]), float(sq))
		elif sq < 0 and _bloccate_seq.has(id):
			_bloccate_seq.erase(id)
			luci_vpx.imposta_stato(int(_id_vpx[id][0]), float(_id_vpx[id][2]))

## R8H: stato voluto adesso da una sequenza di luci (1 accesa, 0 spenta, -1 = nessuna sequenza la tocca).
func _seq_stato(nome: String) -> int:
	if sequenze_luci == null:
		return -1
	return sequenze_luci.stato(nome)

## Prova (sviluppo, --traccia_luci_vpx): 4 volte al secondo quante luci VPX sono accese, in dissolvenza, lampeggianti.
func _traccia_vpx() -> void:
	var acc := 0
	var mezze := 0
	var lamp := 0
	var es := ""
	for nome in _id_vpx:
		var s := stato_vpx(nome)
		if float(s[1]) > 0.98:
			acc += 1
		elif float(s[1]) > 0.02:
			mezze += 1
			if es == "":
				es = "%s=%.2f" % [nome, s[1]]
		if float(s[0]) == 2.0:
			lamp += 1
	print("LUCI_VPX t=%.2f accese %d  in dissolvenza %d  lampeggianti %d  lampi in corso %d  %s" % [t, acc, mezze, lamp, _lampi_attivi.size(), es])

## Stato di una luce nel motore di VPX (per le prove): [stato, accensione 0..1], o [] se la luce non lo usa.
func stato_vpx(nome: String) -> Array:
	if not _id_vpx.has(nome):
		return []
	var v: Array = _id_vpx[nome]
	return [float(v[2]), clampf(float(luci_vpx.intensita(int(v[0]))) / float(v[1]), 0.0, 1.0)]

## Luce d'ambiente: si abbassa durante gli spettacoli; il tavolo può cambiarla per le sue modalità (es. la Notte).
func _ambiente() -> float:
	return (1.0 - 0.38 * _grande) * float(cfg.ambiente_tavolo(regole))

# ================================================================ ciclo
func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec() if Vista2D.cronometro else 0
	_processo(delta)
	if Vista2D.cronometro:
		Vista2D.conta("regia luci", t0)

func _processo(delta: float) -> void:
	t += delta
	if luci_vpx and not _id_vpx.is_empty():
		_applica_sequenze_script()
		# il tempo delle luci di VPX va avanti a millisecondi interi (VPX: UpdateAnimation una volta per fotogramma)
		_ms_vpx += delta * 1000.0
		var ms := int(_ms_vpx)
		if ms > 0:
			_ms_vpx -= ms
			luci_vpx.avanza(ms)
		if Parametri.argomenti.has("traccia_luci_vpx") and int(t * 4.0) != int((t - delta) * 4.0):
			_traccia_vpx()
	if regole.stato == RegoleBase.ATTESA or regole.stato == RegoleBase.GAME_OVER:
		_t_attesa -= delta
		if _t_attesa <= 0.0:
			# v0.17: attesa in sala personalizzata dal tavolo (spettacolo scelto + pausa)
			var att := RegiaDati.attesa(vista.desc)
			var sp: Array = RegiaDati.spettacolo(vista.desc, str(att.get("spettacolo", ""))) if str(att.get("spettacolo", "")) != "" else []
			if not sp.is_empty():
				var fine := 0.0
				for e0 in sp:
					var e: Dictionary = (e0 as Dictionary).duplicate()
					e["t0"] = t + float(e.get("dopo", 0.0))
					e["c"] = _centro_tavolo()
					e.erase("grande")      # fuori partita niente luce d'ambiente abbassata
					fine = maxf(fine, float(e.get("dopo", 0.0)) + float(e["dur"]))
					_effetti.append(e)
				_t_attesa = fine + clampf(float(att.get("pausa", 1.0)), 0.0, 30.0)
				spettacoli_partiti += 1
			else:
				_t_attesa = 2.4
				var e: Dictionary = (cfg.ATTESA[_i_attesa % cfg.ATTESA.size()] as Dictionary).duplicate()
				e["t0"] = t
				_effetti.append(e)
			_i_attesa += 1
	_t_stati -= delta
	if _t_stati <= 0.0:
		_t_stati = 1.0 / 30.0
		var ta := Time.get_ticks_usec() if Vista2D.cronometro else 0
		_aggiorna()
		if Vista2D.cronometro:
			Vista2D.conta("regia luci: aggiorna", ta)

const FORZA_ALONE := {"morbida": 0.75, "lente": 1.0, "bumper": 1.0, "fionda": 0.8}

func _aggiorna() -> void:
	var vivi: Array = []
	var g := 0.0
	for e in _effetti:
		var tt: float = t - float(e["t0"])
		if tt <= float(e["dur"]):
			vivi.append(e)
			if e.get("grande", false) and tt >= 0.0:
				g = maxf(g, 1.0 - 0.5 * tt / float(e["dur"]))
	_effetti = vivi
	_grande = move_toward(_grande, g, 0.25)
	var scuro := 1.0 - 0.75 * _grande
	var tc := Time.get_ticks_usec() if Vista2D.cronometro else 0
	_tilt = tavolo.tilt
	_attesa = regole.stato == RegoleBase.ATTESA or regole.stato == RegoleBase.GAME_OVER
	if luci_vpx and not _id_vpx.is_empty():
		_vtutte = luci_vpx.tutte()
	luci_regole = regole.stato_luci()
	if _verifica and regole.has_method("stato_luci_diretto"):
		verifiche_luci += 1
		# R13B: questo confronto NON è una prova di correttezza: le sequenze di luci (lightseq) bloccano alcune luci e
		# vincono sulle regole, quindi `stato_luci()` differisce da `stato_luci_diretto()` per costruzione. Si conta a
		# parte (diversi_regole) per non sporcare la prova vera, che è quella per luce qui sotto.
		if luci_regole != regole.stato_luci_diretto():
			diversi_regole += 1
	if Vista2D.cronometro:
		Vista2D.conta("regia luci: regole", tc)
		Vista2D.conta("regia luci: aggiornamenti (n)", Time.get_ticks_usec() - 1000)   # conta 1 per aggiornamento
	# 02/12 (PERF-007): le luci del piano (inserti e luci grandi, quasi tutte) si ricalcolano solo se cambia qualcosa.
	# R13B (10/12/2026): il confronto è PER SINGOLA LUCE, non più per «contesto» globale. Prima bastava che un effetto
	# fosse vivo perché il contesto diventasse diverso e si ricalcolassero TUTTE le luci del piano a ogni giro: in attesa
	# lo spettacolo «spazzata» sta acceso 1,6 s su 2,6, quindi il costo c'era quasi sempre (~390 luci, 2,7 ms per giro
	# sul PC, misurati con --misura). Ora una luce si rifà solo se è cambiato qualcosa CHE LA RIGUARDA: la decisione delle
	# regole, l'accensione VPX, lo stato della sua sequenza, il suo lampo, gli ingressi che valgono per tutte (tilt, attesa,
	# intensità, buio degli spettacoli, GI) e — per gli effetti — solo se un effetto vivo può davvero arrivarle
	# (_effetto_arriva: zona, raggio dell'onda, fascia della spazzata). Fra un passo di una sequenza e il successivo non
	# cambia niente e non si aggiorna niente: le luci restano identiche, si risparmia il calcolo. Le altre luci (atmosfera,
	# bumper, fionde, LED) «respirano» col tempo e si ricalcolano sempre.
	var lampi_pezzi := false
	for k in vista.pezzi_con_lampo():
		if _nomi_piano.has(k):
			lampi_pezzi = true
			break
	var ctx := [_tilt, _attesa, intensita, scuro, not _gi_effetto.is_empty()]
	var contesto_uguale := ctx == _ctx_prec
	# R8H: le sequenze di luci cambiano lo stato di alcune luci fuori dalle regole; `versione` cresce a ogni cambio
	var vsq := sequenze_luci.versione if sequenze_luci != null else 0
	var seq_cambiata := vsq != _vsq_prec
	_vsq_prec = vsq
	# niente da fare in assoluto: nessun ingresso cambiato (è il caso di quasi tutti i fotogrammi fra due passi)
	# `_effetti.size() == _eff_prec`: se un effetto è appena finito (o partito) si fa comunque il giro, per rimettere il
	# colore suo alle luci che l'effetto aveva colorato (altrimenti resterebbero del colore dell'effetto, es. caldo/freddo).
	var niente := contesto_uguale and _effetti.is_empty() and _effetti.size() == _eff_prec \
		and _lampi_attivi.is_empty() and not lampi_pezzi \
		and not seq_cambiata and luci_regole == _luci_prec and _vtutte == _vtutte_prec
	_ctx_prec = ctx
	_luci_prec = luci_regole
	_vtutte_prec = _vtutte
	_eff_prec = _effetti.size()
	for l in _lampade_vive:
		_una_lampada(l, scuro)
	# i lampi (dei pezzi e delle luci) cambiano il risultato di una luce senza cambiare gli altri ingressi: quando ce n'è
	# uno in corso non si salta nessuna luce, esattamente come faceva il «contesto» di prima.
	var lampi := not _lampi_attivi.is_empty() or lampi_pezzi
	if not niente:
		for l in _lampade_piano:
			var da_script: bool = _script_vero != null and _id_vpx.has(l["nome"])
			var st = -1 if da_script else luci_regole.get(l["nome"], 0)
			var vv: float = _vtutte[l["_vid"]]
			var sq := -1 if da_script else _seq_stato(l["nome"])
			# un effetto vivo che può arrivare a questa luce la cambia a ogni giro: si rifà (come prima)
			var toccata := false
			for e in _effetti:
				if _effetto_arriva(e, l):
					toccata = true
					break
			# `_pt` = la luce era raggiunta da un effetto al giro prima: quando l'effetto finisce si rifà una volta, per
			# rimetterle il suo colore (l'effetto le aveva dato il suo, es. caldo/freddo della spazzata).
			var stesso: bool = contesto_uguale and st == l["_ps"] and vv == l["_pv"] and sq == int(l.get("_psq", -1))
			if stesso and not lampi and not toccata and not bool(l.get("_pt", false)):
				continue
			l["_ps"] = st
			l["_pv"] = vv
			l["_psq"] = sq
			l["_pt"] = toccata
			# la base si riusa solo se gli ingressi della base sono gli stessi (e la luce non è della GI)
			var bv := -1.0
			if stesso and l.has("_bv") and not bool(l.get("gi", false)):
				bv = float(l["_bv"])
			_una_lampada(l, scuro, sq, bv)
	if _verifica:
		# prova: ricalcolo di TUTTE le luci del piano da zero; se salto qualcosa che cambiava, l'accensione sarà diversa
		var prima_acc := _acc.duplicate()
		var prima_col := _col.duplicate()
		for l in _lampade_piano:
			_una_lampada(l, scuro)
		for k in prima_acc:
			if absf(float(prima_acc[k]) - float(_acc[k])) > 0.0001 or prima_col[k] != _col[k]:
				errori_luci += 1
				if diversi_luci < 20:
					print("DIVERSO luce=%s piano=%s prima=%.5f/%s dopo=%.5f/%s lampo=%.5f effetti=%d seq=%d st=%d" % [str(k),
						str(_nomi_piano.has(str(k))), float(prima_acc[k]), str(prima_col[k]), float(_acc[k]), str(_col[k]),
						float(vista.lampo(str(k))), _effetti.size(), _seq_stato(str(k)), int(luci_regole.get(str(k), 0))])
				diversi_luci += 1
	vista.ambiente(_ambiente())

## Una lampada: livello di base + effetti + lampo, poi scritto alla grafica solo se è cambiato.
func _una_lampada(l: Dictionary, scuro: float, sq := -2, base_nota := -1.0) -> void:
	var nome: String = l["nome"]
	var da_script: bool = _script_vero != null and _id_vpx.has(nome)
	# R13B: `base_nota` = il livello di base già calcolato (>= 0) perché la decisione delle regole, l'accensione VPX e lo
	# stato della sequenza non sono cambiati: durante uno spettacolo le luci raggiunte dall'effetto si rifanno a ogni giro,
	# ma la loro BASE è la stessa, e ricalcolarla (chiamate alle sequenze e al motore delle luci) era la spesa più grossa.
	var grezzo := _base(l, luci_regole, sq) if base_nota < 0.0 else base_nota
	if base_nota < 0.0 and not bool(l.get("gi", false)):
		l["_bv"] = grezzo
	var base := grezzo if da_script else grezzo * scuro
	var meglio := 0.0
	# bumper che cambiano colore col livello (Flipper Spazio): il tavolo dà il colore di adesso
	if l["stile"] == "bumper" and cfg.has_method("colore_pezzo_vivo"):
		l["col"] = cfg.colore_pezzo_vivo(regole, nome)
	var col: Color = l["col"]
	if not da_script:
		for e in _effetti:
			var v := _contributo(e, l)
			if v < CONTRIBUTO_MIN:
				v = 0.0        # R13B: un contributo invisibile non conta (e non dà il suo colore alla luce)
			if v > meglio:
				meglio = v
				if v > base:
					col = e["col"]
		if l["stile"] == "morbida":
			meglio *= 0.6
	var lampo: float = 0.0 if da_script else vista.lampo(nome)
	if lampo > maxf(base, meglio):
		col = l["col"]
	var acc := maxf(maxf(base, meglio), lampo)
	_acc[nome] = acc
	_col[nome] = col
	if l["stile"] == "led":
		var c: Color = col * (0.15 + 0.5 * acc + 1.2 * acc * intensita)
		_led.set_instance_color(l["i_led"], Color(maxf(c.r, 0.1 * (1.0 - acc)), maxf(c.g, 0.1 * (1.0 - acc)), maxf(c.b, 0.1 * (1.0 - acc)), 1.0))
		_aloni.set_instance_color(l["i_alone"], Color(col, 0.55 * acc * intensita))
		return
	# 0.37 (02/12, PERF-006): si scrive alla grafica SOLO se la luce è cambiata (prima: 189 luci riscritte 30 volte al
	# secondo anche ferme; sul telefono ~5 ms per fotogramma)
	var prima = l.get("_ultimo")
	if prima is Array and absf(float(prima[0]) - acc) < 0.004 and (prima[1] as Color).is_equal_approx(col) and float(prima[2]) == intensita:
		return
	l["_ultimo"] = [acc, col, intensita]
	if int(l["i_alone"]) >= 0:
		var forza: float = float(FORZA_ALONE.get(l["stile"], 1.0)) * intensita * float(l.get("forza_alone", 1.0))
		_aloni.set_instance_color(l["i_alone"], Color(col, forza * acc if acc > 0.02 else 0.0))
	# la lampada accende anche il suo pezzo vero (inserto del piano, cappello del bumper)
	vista.accendi(nome, acc, col)

func _exit_tree() -> void:
	if _verifica:
		print("VERIFICA_LUCI controlli %d | luci diverse dal ricalcolo completo %d | stati delle regole diversi dal calcolo diretto %d (le sequenze bloccano le luci: atteso)" % [
			verifiche_luci, diversi_luci, diversi_regole])

## Accensione attuale di una lampada (0..1): per i test e per la grafica.
func accensione(nome: String) -> float:
	return float(_acc.get(nome, 0.0))
