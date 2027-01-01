# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## TAVOLO COL MOTORE VPX (Pinball Editor 2D 0.36-dev, 29/11/2026, D-031): lo stesso gioco di TavoloFisico (regole,
## luci, punteggi, disegno, comandi), ma le palline le muove la fisica di VPX riscritta in GDScript (motore_vpx/),
## costruita dalla cottura del tavolo (editor2d.json). Vale per ogni tavolo importato da una cottura di VPX e, da F4d
## (16/12/2026), anche per un tavolo DISEGNATO nell'editor (i pezzi diventano pezzi di VUPIICS con TraduciEditor).
## Come funziona:
## - il tavolo si costruisce come prima (pezzi, disegno, regole); le palline però non urtano i corpi di Godot
##   (collisioni spente, «congelate»): la loro posizione arriva ogni fotogramma dalla pallina VPX corrispondente;
## - palette e molla: i comandi del giocatore premono le palette e tirano la molla VPX; la grafica segue i loro angoli;
## - gli eventi del motore VPX (colpito, entra, fionda, abbattuto…) diventano gli eventi del gioco con il nome del pezzo
##   nell'editor (campo «vpx» dei pezzi importati), così regole, missioni e luci funzionano senza cambiare;
## - buche: «scarico» = pallina persa; le altre tengono la pallina il loro tempo e poi la calciano come lo script di VPX.
## Codice nostro (collega il gioco al motore). Da E13 (20/12/2026) il motore VUPIICS (VPX) è il PREDEFINITO per ogni
## tavolo che lo può usare (importato da una cottura o disegnato nell'editor). Il vecchio motore dell'editor resta solo
## come riserva, con la scelta esplicita desc["motore_fisico"] = "editor" (pannello del tavolo) o --motore_editor;
## --motore_vpx forza VUPIICS (per le prove).
class_name TavoloVPX
extends TavoloFisico

## E13: valore esplicito di desc["motore_fisico"] per usare il motore vecchio dell'editor (riserva).
const MOTORE_EDITOR := "editor"
const Barra := preload("res://addons/themelooh_pinball_studio/motore/barra_caricamento.gd")

const MM := 0.53975                  # 1 unità di VPX in mm
const U = preload("res://addons/themelooh_pinball_studio/motore_vpx/urti_vpx.gd")
## S2c3 (17/12/2026): lo script vero nel gioco (stessi file del banco): ScriptTavoloVPX + PonteScriptFisica.
const CercaPack := preload("res://addons/themelooh_pinball_studio/motore_vpx/trova_pack.gd")
const ScriptGioco := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_tavolo_vpx.gd")
const PonteGioco := preload("res://addons/themelooh_pinball_studio/motore_vpx/ponte_script_fisica.gd")
## W1 (25/12/2026): editor2d.json letto una volta sola, con cache leggera per chi non usa «urti_tutti».
const LetturaCottura = preload("res://addons/themelooh_pinball_studio/motore_vpx/lettura_cottura.gd")
## E11a (19/12/2026): il testo VBScript generato per i campi nativi del tavolo DISEGNATO (motore_vpx/script_campi.gd).
const ScriptCampi := preload("res://addons/themelooh_pinball_studio/motore_vpx/script_campi.gd")
## S2c3: azione del gioco → azione di VUPIICS (ScriptTavoloVPX.AZIONI_VPX) di cui si manda il codice allo script.
const TASTI_DEL_GIOCO := {"paletta_sx": "LeftFlipper", "paletta_dx": "RightFlipper", "lancio": "LaunchBall",
	"start": "Start", "credito": "Credit1", "spinta": "CenterNudge", "spinta_sx": "LeftNudge", "spinta_dx": "RightNudge",
	"magna_sx": "LeftMagna", "magna_dx": "RightMagna"}

var fisica: FisicaVPX = null
var errore := ""
var _vpx_di := {}                    # Pallina -> PallaVPX
var _pallina_di := {}                # PallaVPX -> Pallina
var _acc_ms := 0.0
## G2c (18/12/2026): ms di gioco dell'ultimo anima_fotogramma (Bumper/Trigger UpdateAnimation, come VUPIICS
## Player::PrepareFrame: diff_time_msec = m_time_msec - m_last_frame_time_msec, core/player.cpp 2770-2777).
var _anima_ms := 0
var _id_di := {}                     # nome VPX (minuscolo) -> [categoria, id nell'editor]
var _palette_vpx := {}               # id paletta dell'editor -> PalettaVPX
var _tenute_vpx := {}                # BucaVPX -> secondi prima del calcio
## E10 (19/12/2026): passaggi sotterranei (buca «passaggio» e kickback con «passaggio»): BucaVPX -> [secondi rimasti,
## voce di `passaggi`, id del pezzo d'entrata, PallaVPX]. Il tempo è la lunghezza del percorso / vel_interna, come
## `TavoloFisico._entra_passaggio`; allo scadere la pallina riappare a `uscita` con direzione e velocità del passaggio.
var _passaggi_vpx := {}
## E10 (19/12/2026): velocità delle palline all'inizio del passo di fisica. Nel motore C++ l'evento d'urto arriva al
## gioco quando la pallina è già stata fermata/centrata dal kicker (`m_vel.SetZero()` prima del ritorno): per sapere
## se una pallina scendeva (kickback, buche oltre 1800 mm/s) o con che velocità stava passando si usa questa, come
## l'editor legge `b.linear_velocity` nel contatto. PallaVPX → Vector3 (unità VPX).
var _vel_prima_passo := {}
var _molla = null                    # PezziVPX.MollaVPX della corsia di lancio
var _tirata := false
var _tiro_dello_script := false      # la molla la sta tirando lo script del tavolo, non il gioco
## E7 (19/12/2026): posizione della punta della molla a cui il GIOCATORE AUTOMATICO la lascia (unità VPX, fra il
## riposo e il fondo corsa); INF = nessuna scelta (si lascia allo scadere del tempo, per il giocatore umano e per le
## palline che partono da sole). La forza poi la calcola il motore: vedi `_scegli_carica_molla` e Physics/Plunger.Fire.
var _auto_carica := INF
var _calci := {}                     # buca VPX (minuscolo) -> [angolo, forza, inclinazione] dallo script del tavolo
var _vpx_di_id := {}                 # id del pezzo nell'editor -> nome VPX (minuscolo): serve a imposta_solido
## S2c3 (17/12/2026): LO SCRIPT VERO DEL TAVOLO NEL GIOCO. `_script_tavolo` (ScriptTavoloVPX) e `_ponte_script`
## (PonteScriptFisica) sono null finché lo script non è acceso: senza pack o senza libwinevbs il gioco è quello di prima.
var _script_tavolo = null
var _ponte_script = null
## E11a (19/12/2026): VERO quando `_script_tavolo` e' lo script VBScript GENERATO da TPS per i campi nativi di un
## tavolo DISEGNATO (non lo script vero di un tavolo VPX). Con lo script generato il resto del tavolo resta del gioco
## TPS: palline, buche, kickback, suoni, palette (`script_vero_acceso()` e `suoni_dallo_script()` restano falsi).
var _script_generato := false
## E11a (19/12/2026): il TILT del tavolo disegnato mandato allo script generato come tasto MechanicalTilt (0x10000|14,
## VUPIICS InputManager.cpp 913): la Sub Table1_KeyDown dello script spegne magneti e piatti, come farebbe un autore.
## Vale solo per lo script GENERATO: i tavoli importati restano come prima (nessun tasto tilt dal gioco TPS).
var _tilt_mandato := false
## E11a: i dati del tavolo disegnato gia' calcolati in `_ready` (TraduciEditor.dati_motore): servono a `_accendi_script_vero`.
var _dati_disegnato := {}
var _tasti_prima := {}               # azione del gioco -> premuta all'ultimo fotogramma (per mandare solo i cambi)
## F4d (16/12/2026): il tavolo è DISEGNATO nell'editor (nessuna cottura: i pezzi vengono da TraduciEditor). Due
## differenze dall'editor che il motore VPX da solo non ha: il fondo del tavolo è lo scarico (tavolo_fisico.gd: l'area
## sotto `dimensioni.y`), non un muro — niente bordo di fondo del cabinet e pallina persa in `_nello_scarico`; e i
## sensori con «dir» contano solo nel loro verso (come l'Area2D dell'editor).
var _disegnato := false
## E9 (19/12/2026): EVENTI DI RAMPA dei tavoli DISEGNATI. `TraduciEditor.trigger_rampe` mette due Trigger di VUPIICS
## per ogni rampa (imbocco e fine, alla quota della rampa in quei punti). Qui il nome del Trigger (minuscolo) porta i
## dati per trasformarne gli urti negli stessi eventi dell'editor (`rampa_entrata`, `rampa`, `rampa_fallita`):
## {"rampa": id, "lato": "inizio"|"fine", "entrata": bool, "verso": Vector2 (mm, verso l'interno), "imbocco_min": mm/s}.
var _rampe_eventi := {}
## E9: stato di percorrenza di ogni pallina per rampa: PallaVPX → {rampa: lato da cui è entrata}.
var _stato_rampe := {}
## R6 (04/12/2026): ritorni fra buche con il motore VPX: la pallina è DISTRUTTA (Kicker::DestroyBall di VPX) e dopo il
## tempo dei timer ne nasce una nuova nella buca d'uscita (Kicker::CreateSizedBallWithMass + KickXYZ), calciata.
var _ritorni_vpx: Array = []         # [secondi rimasti, ritorno]
## I ritorni per NOME di VPX (minuscolo): servono quando la buca non esiste come pezzo dell'editor (in Ombra K9 e K10
## non ci sono: il tiro finisce in un kicker che nel tavolo dell'editor non è un pezzo). Vengono dallo script del tavolo.
var _ritorni_nomi := {}              # nome VPX che distrugge → {"a": nome VPX, "tempo": s, "angolo": °, "forza": mm/s, "inclinazione": °}
## E11b (19/12/2026): PEZZI ESCLUSIVI di TPS nei tavoli DISEGNATI (solo quando `_disegnato`).
var _campo_vpx := {}                 # id campo -> nome del Trigger tps_campo_<n>
var _lame_vpx := {}                  # id lama -> {"a": nome, "b": nome}
var _lame_nomi := {}                 # nome VPX (minuscolo) -> id lama
var _kicker_captive := {}            # nome VPX (minuscolo) del kicker casa -> id captive
var _prigioni_vpx := {}              # nome VPX (minuscolo) del Trigger bersaglio -> id captive
var _palle_captive := {}             # PallaVPX della prigioniera -> id captive (mai pallina di gioco)
var _ultimo_captive := {}            # id captive -> istante dell'ultimo evento «captive»
var _ultima_torretta_vpx := {}       # id torretta -> istante dell'ultimo evento «torretta»
var _ultimo_territorio_vpx := {}     # id territorio -> istante dell'ultimo evento «territorio»
var _magnete_nativo := {}            # id campo «magnete» nativo -> [fase, secondi, Pallina]
var campi_fermi := {}                # id -> true: campi che col motore VPX nessuno script muove (restano fermi)
var _deviatori_vpx := {}             # id rampa dove finisce il deviatore -> [voce di d["deviatori"]]
var _dev_pendenti := {}               # id deviatore -> voce: cambio di Collidable da applicare appena la giunzione e' libera
## E11d (20/12/2026): INNESTI (incroci comunicanti) dei tavoli DISEGNATI. id innesto -> geometria di
## TraduciEditor.innesti_info + stato dei due muri-deviatori ("a2b_on"/"b2a_on") e i loro nomi VPX. Vedi
## `_innesti_passo` e `_innesto_passaggio`.
var _innesti_vpx := {}
var _innesti_trig := {}               # nome VPX (minuscolo) del Trigger d'incrocio -> id innesto
var _campi_prova := 0
## E11b fase 3 (19/12/2026): BANCHE DEI BERSAGLI MOBILI dei tavoli DISEGNATI (solo con `_disegnato`). Vedi
## TraduciEditor.bersagli_mobili: N HitTarget `<id>@k` lungo da→a, uno solo in piedi alla volta (IsDropped).
## id -> {"info", "n", "nomi", "posizioni", "attivo" (indice in piedi, -1 = tutti giù), "ultimo" (t_gioco dell'ultimo
## evento «bersaglio», per l'anti-ripetizione 0,3 s come TavoloFisico._contatto_mobile 1727), "pos" (posizione continua
## in mm, formula dell'editor), "via_fino" (t_gioco del ritorno dopo `sparisce`)}.
var _bersagli_mobili := {}
var _bersagli_mobili_nomi := {}      # nome VPX minuscolo ("<id>@<k>") -> [id, k] (evento «colpito» → «bersaglio»)

## Il tavolo può usare il motore VPX? Da E13 è vero per ogni tavolo che lo può usare (importato da una cottura o
## disegnato nell'editor: vedi `possibile`), salvo la scelta esplicita del motore dell'editor come riserva.
static func adatto(desc: Dictionary, cartella := "") -> bool:
	return possibile(desc, cartella)

## Il motore VPX si può usare per questo tavolo? (cottura di VPX, oppure tavolo disegnato nell'editor: dimensioni e
## corsia di lancio). È il MOTORE PREDEFINITO di tutti i tavoli che lo possono usare (E13); il motore dell'editor resta
## solo come riserva esplicita (`MOTORE_EDITOR`).
static func possibile(desc: Dictionary, cartella := "") -> bool:
	return desc.get("vpx_motore") is Dictionary or file_fisica(desc, cartella) != "" \
		or (desc.has("dimensioni") and desc.has("lancio"))

## Dati per costruire il motore: prima quelli dentro il tavolo, poi il file della cottura (tavoli importati prima del
## 01/12); per un tavolo DISEGNATO nell'editor (F4d) i pezzi tradotti in pezzi di VUPIICS (TraduciEditor).
static func dati_motore(desc: Dictionary, cartella := "") -> Dictionary:
	var v := CaricaVPX.spacchetta(desc.get("vpx_motore"))
	if not v.is_empty():
		return v
	var f := file_fisica(desc, cartella)
	if f != "":
		var js = LetturaCottura.intera(f)
		if js is Dictionary:
			return js
	return TraduciEditor.dati_motore(desc)

## Nome del pezzo nel motore VPX: il campo «vpx» dei tavoli importati, altrimenti l'id del pezzo dell'editor (F4d:
## `TraduciEditor` dà a ogni pezzo di VUPIICS il nome = id del pezzo dell'editor).
static func nome_vpx(e: Dictionary) -> String:
	var v := str(e.get("vpx", ""))
	return v if v != "" else str(e.get("id", ""))

## E11b fase 3, Passo A (19/12/2026): pezzi dell'editor che col motore VPX NON sono nativi; elenco di testi per il
## pannello del tavolo, gli avvisi del motore e il rapporto.
## E11d (20/12/2026): gli `innesti` (incroci comunicanti) ora SONO nativi: TraduciEditor.innesti traduce per ogni
## incrocio due Surface-deviatore (Collidable comandato da TPS) + un Trigger d'incrocio, e TavoloVPX copia la logica
## di `_su_innesto` (`alterna`/`sempre`/`mai`/`comandato`, eventi `incrocio` e `deviatore`). Misure in
## tests/test_incroci_vpx. Nessun pezzo TPS resta dichiarato non nativo.
static func non_nativi(_desc: Dictionary) -> Array:
	return []


static func file_fisica(desc: Dictionary, cartella := "") -> String:
	for f in [PercorsiVPX.percorso_vpx(desc, "vpx_fisica", cartella),
			PercorsiVPX.percorso_vpx(desc, "vpx_cottura", cartella).path_join("editor2d.json")]:
		if f != "" and f != "editor2d.json" and FileAccess.file_exists(f):
			return f
	return ""

## E13 (20/12/2026): quale motore muove la pallina. Predefinito = VUPIICS (VPX) per ogni tavolo che lo può usare;
## riserva = motore dell'editor, SOLO con la scelta esplicita (desc["motore_fisico"] = "editor") o --motore_editor.
## --motore_vpx forza VUPIICS anche su un tavolo segnato «editor» (serve alle prove).
static func scelto(desc: Dictionary) -> bool:
	if Parametri.argomenti.has("motore_vpx"):
		return possibile(desc)
	if Parametri.argomenti.has("motore_editor"):
		return false
	return possibile(desc) and str(desc.get("motore_fisico", "")) != MOTORE_EDITOR

func _ready() -> void:
	# 0.37 (MEM-001): con --memoria_dettagli la memoria a ogni passo della costruzione del motore
	var m := func(f): if Parametri.argomenti.has("memoria_dettagli"): print("MEMORIA_VPX %-14s %.0f MB (massimo dall'avvio %.0f MB)" % [f, OS.get_static_memory_usage() / 1048576.0, OS.get_static_memory_peak_usage() / 1048576.0])
	m.call("prima")
	# 02/12 (MEM-002): il motore VPX si costruisce PRIMA dei pezzi di Godot: se le palline le muove lui, i corpi dei muri di
	# Godot non si creano (le palline non li toccano). I dati dentro il tavolo si leggono a blocchi (niente picco di +170 MB).
	var r := CaricaVPX.da_motore(d.get("vpx_motore"))
	if r.is_empty():
		# F4d: un tavolo DISEGNATO nell'editor (nessuna cottura) gioca coi pezzi tradotti in pezzi di VUPIICS; il suo
		# fondo è aperto come nell'editor (lo scarico sotto il tavolo, `_nello_scarico`)
		_disegnato = d.get("vpx_motore") == null and file_fisica(d, cartella_tavolo) == ""
		var dati := dati_motore(d, cartella_tavolo)          # tavoli più vecchi: il file della cottura
		if _disegnato:
			_dati_disegnato = dati
		r = CaricaVPX.da_info(dati, 0, _disegnato) if not dati.is_empty() else {"fisica": null, "errore": "dati del motore VPX mancanti"}
	m.call("motore")
	Barra.passo("fisica")
	fisica = r.get("fisica")
	# C1-C6 (17/12/2026): avvisi del caricamento della cottura (campi mancanti nelle cotture vecchie, dati che non
	# coincidono con le costanti del motore): si leggono nel diario, non si tengono in silenzio.
	for a in r.get("avvisi", []):
		push_warning("TavoloVPX: " + str(a))
	_palline_senza_collisioni = fisica != null
	super._ready()
	# E11b: col motore VPX la pallina prigioniera di Godot non collide (la pallina di gioco ha layer 0) e non ha muri:
	# si congela e si lascia alla grafica (posizione copiata dalla pallina vera del motore VPX).
	for cid in captive:
		var cb = captive[cid]
		if is_instance_valid(cb):
			cb.freeze = true
			cb.collision_layer = 0
			cb.collision_mask = 0
			cb.gravity_scale = 0.0
	m.call("pezzi godot")
	Barra.passo("pezzi")
	if fisica == null:
		errore = str(r.get("errore", "cottura non leggibile"))
		push_warning("TavoloVPX: " + errore)
		return
	# E11b fase 3, Passo A / E11d: pezzi non nativi col motore VPX (oggi nessuno: anche gli innesti sono nativi)
	if _disegnato:
		for av in non_nativi(d):
			push_warning("TavoloVPX: " + str(av))
	# E9: i Trigger di rampa tradotti dall'editor per questo tavolo (stessa traduzione di `dati_motore`)
	_rampe_eventi = {}
	_stato_rampe = {}
	if _disegnato:
		for e in TraduciEditor.trigger_rampe(d):
			var tp: Dictionary = e["pezzo"]
			_rampe_eventi[str(tp["name"]).to_lower()] = e
	# S2c3 (17/12/2026): LO SCRIPT VERO NEL GIOCO. Se il tavolo ha il suo pack e c'è la libreria VBScript, lo script
	# gira come in VUPIICS (ScriptTavoloVPX + PonteScriptFisica). Allora le regole che l'importazione aveva ricavato
	# LEGGENDO lo script (limitatore di velocità, regole dei pezzi, stati, calci, ritorni fra buche) e la nostra fisica
	# dei magneti e del piatto rotante (TOPPE S7) NON si usano: le fa lo script. Senza pack o senza libwinevbs
	# `_script_tavolo` resta null e vale tutto quello che c'era prima.
	_accendi_script_vero()
	if _script_tavolo == null or _script_generato:
		# regole riconosciute dallo script del tavolo: salvate nel tavolo all'importazione (01/12); per i tavoli più
		# vecchi si rilegge lo script dalla cartella del tavolo VPX, se c'è.
		var sv: Dictionary = d["vpx_script"] if d.get("vpx_script") is Dictionary else ScriptVPX.analizza(PercorsiVPX.percorso_vpx(d, "vpx_pack", cartella_tavolo))
		fisica.limiti_velocita = sv.get("limiti_velocita", [])
		fisica.imposta_regole_pezzi(sv.get("regole_pezzi", []))
		# G6 (a-2, 03/12): cambi di stato riconosciuti dallo script che partono da un colpo: le regole con «per_ms» passano
		# dalla stessa solido() (GDScript e mondo C++); quelle che partono da una routine non si inventano (restano elencate
		# come non agganciate nel censimento)
		fisica.imposta_stati_pezzi(sv.get("stati_pezzi", []))
		_calci = sv.get("calci", {})
		_carica_ritorni_vpx(sv)
	else:
		_spegni_campi_del_script()
	_ferma_campi_senza_script()
	_spegni_fisica_godot()
	for k in d:
		if d[k] is Array:
			for e in d[k]:
				if e is Dictionary and e.has("id") and nome_vpx(e) != "":
					_id_di[nome_vpx(e).to_lower()] = [str(k), str(e["id"])]
	for id in palette:
		var info: Dictionary = palette[id].get_meta("info")
		var pv = fisica.paletta(nome_vpx(info))
		if pv:
			_palette_vpx[id] = pv
	if not fisica.molle.is_empty():
		_molla = fisica.molle[0]
	# G6 (a-3): id del pezzo nell'editor → nome VPX (per comandare la collisione vera del motore)
	for k in _id_di:
		var cat_id: Array = _id_di[k]
		if cat_id.size() == 2:
			_vpx_di_id[str(cat_id[1])] = k
	if _disegnato:
		_prepara_pezzi_esclusivi()
	# 0.37 (02/12, PERF-006): col motore VPX in C++ il gioco lo chiama UNA volta per fotogramma (60 al secondo, come fa
	# VPX: la fisica avanza dentro a passi fissi da 1 ms, che non cambiano), non 240: un quarto del lavoro GDScript e
	# della fisica di Godot (pezzi che qui non muovono la pallina). Si rimette com'era quando il tavolo si chiude.
	if fisica.mondo != null:
		_tick_prima = Engine.physics_ticks_per_second
		Engine.physics_ticks_per_second = TICK_VPX

## F10 (01/01/2027): LA FISICA 2D DI GODOT SPENTA COL MOTORE VPX. Le palline le muove solo VPX; quella di Godot girava a vuoto
## a ogni passo. Qui si conserva ciò che il gioco ne leggeva: la velocità delle palline (spostamento / passo, come Godot).
## Interruttore: --con_fisica_godot la lascia accesa. Prova: partite identiche sui 5 tavoli, palette che girano sullo schermo.
## Problemi e rimedi: se un pezzo nuovo usa Area2D o corpi di Godot col motore VPX non riceve eventi: deve usare quelli di VPX.
var fisica_godot_spenta := false
var _pos_prima := {}            # Pallina -> posizione del passo prima
var _vel_prossima := {}         # Pallina -> velocità che si legge dal passo dopo

func _spegni_fisica_godot() -> void:
	if Engine.is_editor_hint() or fisica == null or Parametri.argomenti.has("con_fisica_godot"):
		return
	for gruppo in [palette, mobili]:
		for id in gruppo:
			if gruppo[id] is AnimatableBody2D:
				(gruppo[id] as AnimatableBody2D).sync_to_physics = false
	PhysicsServer2D.set_active(false)
	fisica_godot_spenta = true

## La velocità letta in questo passo è lo spostamento del passo prima, come la dava Godot (stesso limite di Pallina).
func _velocita_palline() -> void:
	var vmax := Parametri.f("velocita_max", 2600.0)
	for b in _vel_prossima:
		if is_instance_valid(b):
			b.linear_velocity = (_vel_prossima[b] as Vector2).limit_length(vmax)
	_vel_prossima.clear()

func _annota_velocita(delta: float) -> void:
	var ora := {}
	for b in palline:
		if not is_instance_valid(b) or not _vpx_di.has(b):
			continue
		ora[b] = b.global_position
		_vel_prossima[b] = (b.global_position - (_pos_prima[b] as Vector2)) / delta if _pos_prima.has(b) else Vector2.ZERO
	_pos_prima = ora

const TICK_VPX := 60
var _tick_prima := 0

func _exit_tree() -> void:
	if fisica_godot_spenta:
		PhysicsServer2D.set_active(true)
		fisica_godot_spenta = false
	if _tick_prima > 0:
		Engine.physics_ticks_per_second = _tick_prima
		_tick_prima = 0
	# F22 (20/12/2026): rompe i riferimenti circolari della fisica (FisicaVPX ↔ palline/urti/pezzi/bersagli e
	# ponte ↔ script ↔ fisica), altrimenti alla chiusura Godot segnala «ObjectDB instances were leaked at exit».
	if script_vero_acceso():
		_script_tavolo.esci()
	if _ponte_script != null:
		_ponte_script.scollega()
		_ponte_script = null
	if _script_tavolo != null:
		_script_tavolo.imposta_fisica(null)
	if fisica != null:
		fisica.chiudi()
		fisica = null
	_molla = null
	_palette_vpx.clear()
	_vpx_di.clear()
	_pallina_di.clear()

## Quale motore muove la pallina adesso, in parole (pannello di debug e prove).
func descrizione_motore() -> String:
	if fisica == null:
		return "motore dell'editor (VPX non caricato: %s)" % errore
	var s := "VPX in C++ (codice originale di VPX)" if fisica.mondo != null \
		else ("VPX in GDScript" + (" (%s)" % str(fisica.perche_gdscript) if str(fisica.perche_gdscript) != "" else ""))
	if _script_generato:
		s += " + campi nativi (script generato, core.vbs)"
	elif _script_tavolo != null:
		if _script_tavolo.in_gdscript():
			s += " + script del tavolo (GDScript)"
		else:
			s += " + script del tavolo (VBScript, come VUPIICS)"
	return s

## Vero se nel gioco gira lo script VERO del tavolo (S2c3). Falso = tutto come prima (anche con lo script GENERATO dei
## campi nativi di un tavolo disegnato: quello non e' lo script del tavolo, vedi `script_campi_generato()`).
func script_vero_acceso() -> bool:
	return _script_tavolo != null and not _script_generato

## E11a: VERO se gira lo script VBScript GENERATO per i campi nativi del tavolo disegnato.
func script_campi_generato() -> bool:
	return _script_generato

## A1b (18/12/2026): VERO se i suoni li fa partire lo SCRIPT VERO del tavolo. Allora i suoni ricavati all'importazione
## (suoni dei pezzi, musiche del tavolo, voci delle regole) NON partono più: li suona lo script con PlaySound/PlaySoundAt/
## StopSound. È l'INTERRUTTORE UNICO (main.gd e SuoniRegole lo leggono da qui): senza script vero niente cambia.
func suoni_dallo_script() -> bool:
	return _script_tavolo != null and not _script_generato

## A1b: i segnali dello script vero del tavolo → Audio (voci separate, pan sul bus della voce, ripetizioni, tono).
func _suono_dello_script(dati: Dictionary) -> void:
	Audio.suona_script(dati)
	# F11: un suono in ciclo già partito lo aggiorna il C++ (volume, pan, tono), senza ripassare di qui
	if int(dati.get("ripetizioni", 1)) < 0 and _script_tavolo != null:
		if Audio.motore_voci == null:
			Audio.motore_voci = _script_tavolo.motore_delle_voci()
		if Audio.motore_voci != null:
			var nome := str(dati.get("nome", "")).to_lower()
			_script_tavolo.voce_viva(nome, Audio.voce_di(nome))

func _ferma_suono_dello_script(nome: String) -> void:
	Audio.ferma_script(nome)

## L1: lo ScriptTavoloVPX in gioco (null se lo script vero è spento): la regia delle luci legge da lui
## State/BlinkPattern/BlinkInterval delle luci.
func script_tavolo():
	return _script_tavolo

## S2c3 (17/12/2026): LO SCRIPT VERO DEL TAVOLO NEL GIOCO. Si accende solo se ci sono TUTTE queste cose:
##  - il pack del tavolo (cartella con script.vbs, table.json e parts/): quello ricordato nel tavolo, altrimenti cercato
##    dal contenuto della cottura (TrovaPack, come il banco e l'importazione), altrimenti --vpx_pack= / --vpx_cottura=;
##  - l'estensione C++ (classe MotoreVPX) e la libreria VBScript (libwinevbs) caricabile;
##  - i valori delle proprietà dei pezzi: la cartella della cottura con editor2d.json, oppure gli stessi dati dentro il
##    tavolo (desc["vpx_motore"], le parti «tavolo» ed «elementi»: funziona anche nel gioco esportato, senza cottura).
## Allora lo script gira come in VUPIICS: carica/avvia come il banco e collegato alla fisica dal ponte. Se manca anche
## una sola di quelle cose non succede niente: il gioco resta quello di sempre (nessun cambiamento).
func _accendi_script_vero() -> void:
	# E3 (19/12/2026): --senza_script (o --senza=script): prova e diagnosi del gioco col motore VPX e SENZA lo script
	# vero del tavolo (per verificare che Play2D parta anche così). Senza argomento non cambia niente.
	if Parametri.argomenti.has("senza_script") or Parametri.senza("script"):
		return
	if fisica == null or not ClassDB.class_exists("MotoreVPX"):
		return
	var pack := _pack_dello_script()
	if pack == "":
		# E11a: tavolo DISEGNATO (niente pack): lo script generato per i campi nativi (solo se ce ne sono)
		if _disegnato:
			_accendi_campi_disegnato()
		return
	var cottura := _cartella_cottura()
	var dati_cottura := _dati_cottura_del_tavolo() if cottura == "" else {}
	if cottura == "" and dati_cottura.is_empty():
		return
	var motore = ClassDB.instantiate("MotoreVPX")
	if not motore.script_carica(""):
		return
	var st = ScriptGioco.new()
	st.suoni_tps = str(d.get("suoni_meccanici", "")) == "tps"
	st.classifica_accesa = bool(d.get("classifica", true))
	if not st.carica(motore, pack, _cartelle_script_vpx(pack), cottura, dati_cottura):
		var r0: Dictionary = st.rapporto()
		push_warning("TavoloVPX: script del tavolo non caricato: %s" % str(r0.get("errori", [])))
		return
	Barra.passo("script letto")
	# A1b (18/12/2026): i suoni dello script (PlaySound/PlaySoundAt/StopSound → segnali suono_script/suono_fermato)
	# si sentono davvero. Collegati PRIMA di avvia(): in <Tavolo>_Init lo script può già far partire un suono.
	st.suono_script.connect(_suono_dello_script)
	st.suono_fermato.connect(_ferma_suono_dello_script)
	Audio.motore_voci = st.motore_delle_voci()
	if st.has_method("file_dei_suoni"):
		Audio.prepara_script(st.file_dei_suoni())
		Barra.passo("suoni")
	# il ponte si collega PRIMA di avvia(): in <Tavolo>_Init lo script crea già palline (come in VUPIICS)
	_ponte_script = PonteGioco.new()
	_ponte_script.collega(st, fisica)
	st.orologio_di_gioco = Parametri.arg("seme") != ""   # 20/12: ripetibile solo nelle prove con --seme
	var avvio: bool = st.avvia()
	Barra.passo("script avviato")
	var r: Dictionary = st.rapporto()
	_script_tavolo = st
	print("SCRIPT TAVOLO nel gioco: pack %s | avvio %s | pezzi %d | raccolte %d | file letti %d | errori_script %d | init %d | timer scattati %d" % [
		pack, "OK" if avvio else "ERRORE", int(r["pezzi"]), int(r["raccolte"]), (r["file_letti"] as Array).size(),
		int(r.get("errori_script", 0)), int(r.get("init_chiamate", 0)), int(r.get("timer_scattati", 0))])

## E11a (19/12/2026): LO SCRIPT GENERATO DEI CAMPI NATIVI DEL TAVOLO DISEGNATO. Si accende SOLO se il tavolo ha campi
## con equivalente nativo in VUPIICS («attira», «gira»: TraduciEditor.campi non vuoto ⇒ ScriptCampi.testo non vuoto).
## Gira nello stesso interprete dei tavoli importati (libwinevbs) e fa la fisica con le classi di core.vbs
## (cvpmMagnet, cvpmTurntable) sui pezzi Trigger di VUPIICS tradotti. Con lo script generato il resto del tavolo
## resta del gioco TPS (`_script_generato`): palline, buche, kickback, suoni e palette NON passano allo script.
## «pozzo» e «magnete» non hanno equivalente nativo: restano al motore di prima (E11b).
func _accendi_campi_disegnato() -> void:
	if _dati_disegnato.is_empty() or fisica == null or not ClassDB.class_exists("MotoreVPX"):
		return
	var testo: String = ScriptCampi.testo(d)
	if testo == "":
		return
	var motore = ClassDB.instantiate("MotoreVPX")
	if not motore.script_carica(""):
		return
	var st = ScriptGioco.new()
	if not st.carica_scena(motore, TraduciEditor.scena_script(d), testo, _cartelle_script_vpx("")):
		push_warning("TavoloVPX: script dei campi non caricato: %s" % str(st.rapporto().get("errori", [])))
		return
	# il ponte si collega PRIMA di avvia(): lo script scrive già sui Trigger nella sua parte alta
	_ponte_script = PonteGioco.new()
	_ponte_script.collega(st, fisica)
	st.orologio_di_gioco = Parametri.arg("seme") != ""   # 20/12: ripetibile solo nelle prove con --seme
	var avvio: bool = st.avvia()
	var r: Dictionary = st.rapporto()
	_script_tavolo = st
	_script_generato = true
	# i campi con equivalente nativo li fa lo script: _campi_passo (TavoloFisico) e l'accensione da sensore li saltano
	for p in TraduciEditor.campi(d):
		_campo_vpx[str(p.get("campo", ""))] = str(p.get("name", ""))
	for id in campi.keys():
		var cp: Dictionary = campi[id]
		if TraduciEditor.CAMPO_TIPI_NATIVI.has(str(cp.get("tipo", ""))):
			campi_nativi[id] = true
	print("SCRIPT CAMPI nel gioco (generato, tavolo disegnato): avvio %s | pezzi %d | file letti %d | errori_script %d | campi nativi %d" % [
		"OK" if avvio else "ERRORE", int(r.get("pezzi", 0)), (r.get("file_letti", []) as Array).size(),
		int(r.get("errori_script", 0)), campi_nativi.size()])


## S2c3: il pack dello script (script.vbs + table.json + parts/): quello ricordato nel tavolo, poi --vpx_pack=, poi
## cercato dal contenuto della cottura (TrovaPack.cerca, la stessa regola del banco). "" = nessun pack.
func _pack_dello_script() -> String:
	var c := PercorsiVPX.percorso_vpx(d, "vpx_pack", cartella_tavolo)
	if _e_pack(c):
		return c
	var cot := _cartella_cottura()
	if cot != "" and FileAccess.file_exists(cot.path_join("editor2d.json")):
		var tp: Dictionary = CercaPack.cerca(cot)
		if _e_pack(str(tp.get("percorso", ""))):
			return str(tp["percorso"])
	return ""

## Un pack di VPX in formato aperto: script.vbs, table.json e la cartella parts/.
static func _e_pack(dir: String) -> bool:
	return dir != "" and FileAccess.file_exists(dir.path_join("script.vbs")) \
		and FileAccess.file_exists(dir.path_join("table.json")) and DirAccess.dir_exists_absolute(dir.path_join("parts"))

## S2c3: la cartella della cottura di VUPIICS (quella con editor2d.json): desc["vpx_cottura"], poi --vpx_cottura=.
func _cartella_cottura() -> String:
	var c := PercorsiVPX.percorso_vpx(d, "vpx_cottura", cartella_tavolo)
	if c != "" and FileAccess.file_exists(c.path_join("editor2d.json")):
		return c
	return ""

## S2c3: i dati della cottura che lo script usa per i valori iniziali delle proprietà (tavolo.proprieta e
## elementi[].proprieta), quando la cartella della cottura non c'è: sono gli stessi che il tavolo si porta dentro
## (CaricaVPX.PARTI_MOTORE: «tavolo», «elementi»). {} se non ci sono.
func _dati_cottura_del_tavolo() -> Dictionary:
	var js := CaricaVPX.spacchetta_resto(d.get("vpx_motore"))
	if js.has("tavolo") or js.has("elementi"):
		return js
	return {}

## S2c3: dove cercare gli script comuni di VPX (core.vbs, controller.vbs…) chiesti da GetTextFile, come
## FileLocator::SearchScript (VUPIICS FileLocator.cpp 414-444): la cartella del tavolo (il pack: lo cerca già
## ScriptTavoloVPX) con le sue «user» e «scripts», poi --script_vpx=… (le stesse cartelle del banco), poi le cartelle
## dell'applicazione e dell'utente.
func _cartelle_script_vpx(pack: String) -> Array:
	var out: Array = []
	for c in Parametri.arg("script_vpx").split(",", false):
		if c.strip_edges() != "":
			out.append(c.strip_edges())
	for b in [pack, _cartella_cottura()]:
		if b != "":
			out.append(b.path_join("user"))
			out.append(b.path_join("scripts"))
	out.append(ProjectSettings.globalize_path("user://scripts"))
	out.append(PercorsiVPX.su_disco("res://scripts"))
	return out

## S2c3: con lo script vero acceso, la fisica dei magneti e del piatto rotante la fa lo SCRIPT (i magneti dei tavoli
## VPX sono la classe cvpmMagnet, da noi in scripts/tps_magneti.vbs, che scrive la velocità della pallina). I campi che
## l'importazione aveva creato LEGGENDO lo script (editor/meccaniche_script_vpx.gd: tipo «attira» e «gira», marcati
## «solo_fisica»: TOPPE S7) si tolgono dal gioco. I campi disegnati a mano nell'editor non si toccano.
func _spegni_campi_del_script() -> void:
	for id in campi.keys():
		var cp: Dictionary = campi[id]
		if not (bool(cp.get("solo_fisica", false)) and str(cp.get("tipo", "")) in ["attira", "gira"]):
			continue
		campi.erase(id)
		campi_accesi.erase(id)
		_campi_timer.erase(id)
		_gira.erase(id)
		_magnete_stato.erase(id)
		for sid in _campi_da_sensore:
			(_campi_da_sensore[sid] as Array).erase(id)

## S2c3: i tasti del giocatore → lo script, coi codici di VPX (`0x10000 | id dell'azione`: ScriptTavoloVPX.codice_tasto,
## come InputManager.cpp 859-862 per le palette e 835-840/876-878 per le altre azioni, 916-919 per i gettoni). Si manda
## solo quando l'azione si preme o si lascia. Le palette arrivano dal gioco (giocatore, giocatore automatico, palette
## forzate, tilt); le altre azioni dai comandi, come le legge main.gd. Il gettone (Credit1) serve ai tavoli con
func _tasti_allo_script(su_sx: bool, su_dx: bool) -> void:
	var stato := {"paletta_sx": su_sx, "paletta_dx": su_dx, "lancio": Comandi.premuto("lancio"),
		"start": Comandi.premuto("start"), "credito": Comandi.premuto("credito"),
		"spinta": Comandi.premuto("spinta"), "spinta_sx": Comandi.premuto("spinta_sx"),
		"spinta_dx": Comandi.premuto("spinta_dx"), "magna_sx": Comandi.premuto("magna_sx"),
		"magna_dx": Comandi.premuto("magna_dx")}
	for az in stato:
		var ora := bool(stato[az])
		if ora == bool(_tasti_prima.get(az, false)):
			continue
		_tasti_prima[az] = ora
		var k: int = ScriptGioco.codice_tasto(str(TASTI_DEL_GIOCO[az]))
		if k >= 0:
			_script_tavolo.tasto(k, ora)

## mm dell'editor <-> unità VPX (vista dall'alto: stessa origine, stessa scala)
static func a_mm(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y) * MM

static func a_vpx(p: Vector2) -> Vector2:
	return p / MM

func _nuova_pallina(pos: Vector2) -> Pallina:
	var b := super._nuova_pallina(pos)
	_prepara_pallina(b)
	if fisica:
		var p := a_vpx(pos)
		var z := 25.0
		if _molla and pos == _lancio_pos:
			p = Vector2((_molla.x + _molla.x2) * 0.5, _molla.pos - 25.5)
			z = _molla.bb_min.z + 25.0
		_registra_palla(b, fisica.nuova_pallina(Vector3(p.x, p.y, z), Vector3.ZERO, fisica.raggio_pallina, fisica.massa_pallina))
	return b

## S2c3b: lo SCRIPT del tavolo crea e distrugge palline nella fisica (Kicker::CreateBall / DestroyBall di VPX, per
## esempio nella Init del tavolo e nel Drain): ognuna deve avere la sua Pallina di Godot. Si guarda la fisica a ogni
## fotogramma: palla viva senza Pallina → nasce (come `_nasce_da_ritorno`); Pallina la cui palla non è più nella
## fisica (distrutta dallo script) → si toglie, senza contarla come pallina persa (in VPX DestroyBall non è un drain).
func _sincronizza_palline_script() -> void:
	if _script_tavolo == null or fisica == null:
		return
	for vb in fisica.palline:
		if _pallina_di.has(vb):
			continue
		if _palla_captive(vb):
			continue
		var b: Pallina = super._nuova_pallina(a_mm(vb.pos))
		_prepara_pallina(b)
		_registra_palla(b, vb)
		b.global_position = a_mm(vb.pos)
		b.quota_vpx = vb.pos.z
		b.raggio_vpx = vb.radius
		b.altezza = maxf(0.0, (vb.pos.z - vb.radius) * MM / 1000.0)
		b.dal_lancio = 0.0
	for vb in _pallina_di.keys():
		if not fisica.palline.has(vb):
			var b2: Pallina = _pallina_di[vb]
			_pallina_di.erase(vb)
			_vpx_di.erase(b2)
			_stato_rampe.erase(vb)
			in_ritorno.erase(b2)
			palline.erase(b2)
			if is_instance_valid(b2):
				b2.queue_free()

## La Pallina di Godot (disegno e regole) non ha collisioni proprie: la sua posizione arriva dal motore VPX.
func _prepara_pallina(b: Pallina) -> void:
	b.collision_layer = 0
	b.collision_mask = 0
	b.freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
	b.freeze = true

## Lega la Pallina di Godot alla palla del motore VPX (che può essere nata dal motore: es. una buca che la crea).
func _registra_palla(b: Pallina, vb) -> void:
	_vpx_di[b] = vb
	_pallina_di[vb] = b

## Prove (R6, 04/12/2026): quota del CENTRO della pallina (mm sopra il piano) e velocità (mm/s) nel motore VPX.
func quota_pallina(b: Pallina) -> float:
	if b.quota_vpx >= 0.0:
		return b.quota_vpx * MM
	return super.quota_pallina(b)

func velocita_pallina(b: Pallina) -> Vector2:
	var vb = _vpx_di.get(b)
	if vb:
		return Vector2(vb.vel.x, vb.vel.y) * MM * 100.0        # unità VPX per 10 ms -> mm/s
	return super.velocita_pallina(b)

## Prove (R6): mette una pallina già creata alla quota voluta (mm sopra il piano), come se fosse lì dall'inizio.
func imposta_quota_pallina(b: Pallina, quota_mm: float) -> void:
	var vb = _vpx_di.get(b)
	if vb:
		vb.pos.z = quota_mm / MM + vb.radius
		b.quota_vpx = vb.pos.z

func genera_pallina(pos: Vector2, vel: Vector2) -> Pallina:
	var b := super.genera_pallina(pos, vel)
	if _vpx_di.has(b):
		_vpx_di[b].vel = Vector3(vel.x, vel.y, 0.0) / MM * 0.01   # mm/s -> VPU per 10 ms
	return b

func lancia(forza: float) -> void:
	if _molla == null:
		super.lancia(forza)
		return
	if pallina_in_corsia == null:
		return
	pallina_in_corsia = null
	caricando = false
	carica = 0.0
	_tirata = false
	if not _tiro_dello_script:
		_molla.fire_script()
	_tiro_dello_script = false
	_segnala("lancio", "lancio", _lancio_pos)

func inizia_carica() -> void:
	super.inizia_carica()
	if caricando and _molla and not _tirata:
		_tiro_dello_script = not autoplay and Comandi.premuto("lancio") and _molla_dello_script()
		if not _tiro_dello_script:
			_molla.pull_back()
		_tirata = true

## Col vero script del tavolo il tasto del giocatore arriva allo script (_tasti_allo_script), che tira e lascia la molla:
## se la muovesse anche il gioco scatterebbe due volte. Si decide quando si tira e vale fino al rilascio. Chi non preme il
## tasto (giocatore automatico, prove) la fa muovere dal gioco.
func _molla_dello_script() -> bool:
	return _script_tavolo != null and not _script_generato and _script_tavolo.comanda_molla(str(_molla.parte))

func spingi(direzione: Vector2) -> void:
	if fisica == null:
		super.spingi(direzione)
		return
	for vb in _pallina_di:
		vb.vel += Vector3(direzione.x, direzione.y, 0.0) * Parametri.f("spinta_nudge", 160.0) / MM * 0.01

func togli_tutte() -> void:
	# S2c3b: con lo script vero acceso le palline del tavolo sono dello SCRIPT (in VPX le crea e le distrugge lui:
	# Kicker::CreateBall / DestroyBall): il gioco non le cancella. Serve alla nuova partita delle regole di TPS
	# (regole_base.gd:93 `tavolo.togli_tutte()`): in VPX non esiste una seconda partita che svuoti il tavolo.
	# E11a: con lo script GENERATO dei campi nativi le palline restano del gioco TPS (non e' lo script del tavolo).
	if _script_tavolo != null and not _script_generato:
		_coda.clear()
		pallina_in_corsia = null
		caricando = false
		carica = 0.0
		return
	super.togli_tutte()
	if fisica:
		var tenute_cattive: Array = []
		for vb in fisica.palline:
			if _palle_captive.has(vb):
				tenute_cattive.append(vb)
		fisica.palline.clear()
		for vb in tenute_cattive:
			fisica.palline.append(vb)
	_vpx_di.clear()
	_pallina_di.clear()
	_tenute_vpx.clear()
	_ritorni_vpx.clear()
	_stato_rampe.clear()

## S2c3b: con lo script vero acceso le palline le mette in gioco lo SCRIPT (Drain, CreateNewBall, multiball: le sue
## Sub chiamano i kicker), non la coda delle regole di TPS (regole_base.gd:120/328/347). Senza script, come prima.
func aggiungi_palline(n: int, automatico: bool) -> void:
	if _script_tavolo != null and not _script_generato:
		return
	super.aggiungi_palline(n, automatico)

func _physics_process(delta: float) -> void:
	if fisica == null:
		super._physics_process(delta)
		return
	t_gioco += delta
	if fisica_godot_spenta:
		_velocita_palline()
	# E11a: tilt del tavolo → tasto MechanicalTilt allo script generato (una volta per tilt; si riarma senza tilt)
	if _script_generato and _script_tavolo != null:
		if not tilt:
			_tilt_mandato = false
		elif not _tilt_mandato:
			_tilt_mandato = true
			_script_tavolo.tasto(ScriptGioco.codice_tasto("Tilt"), true)
	# R6: ritorni fra buche: allo scadere del tempo la pallina nuova nasce nella buca d'uscita
	for i in range(_ritorni_vpx.size() - 1, -1, -1):
		_ritorni_vpx[i][0] -= delta
		if float(_ritorni_vpx[i][0]) <= 0.0:
			var r_rit: Dictionary = _ritorni_vpx[i][1]
			_ritorni_vpx.remove_at(i)
			_nasce_da_ritorno(r_rit)
	_solidi_passo()          # G6 (a-3): richieste di collisione in attesa o scadute (anche col motore VPX)
	_deviatori_passo()       # E11b: cambi di ramo dei deviatori in attesa che la pallina abbia lasciato la giunzione
	_innesti_passo()         # E11d: muri-deviatori degli innesti (accesi solo in avvicinamento; mai cambiati a zona occupata)
	_bersagli_mobili_passo() # E11b fase 3: banca dei bersagli mobili (un HitTarget in piedi alla volta, formula dell'editor)
	# G6-F: le porte automatiche hanno il loro passo anche qui: prima `_porte_passo` girava solo nel motore dell'editor e
	# col motore VPX una porta che si apre da sola restava aperta per sempre (la sua scadenza non arrivava mai).
	if not _porte_auto.is_empty():
		_porte_passo()
	# nuove palline e lancio automatico (come TavoloFisico)
	if pallina_in_corsia == null and not _coda.is_empty() and _corsia_libera_vpx(delta):
		var auto: bool = _coda.pop_front()
		pallina_in_corsia = _nuova_pallina(_lancio_pos)
		_auto_lancio = 2.0 if (auto or autoplay) else -1.0
		if _auto_lancio > 0.0:
			_scegli_carica_molla()
	# pallina tornata ferma sulla molla (lancio troppo debole o ricaduta): di nuovo «in corsia», come TavoloFisico
	if pallina_in_corsia == null and _molla:
		for b: Pallina in palline:
			var vb = _vpx_di.get(b)
			if vb and vb.pos.x > _molla.x - 5.0 and vb.pos.x < _molla.x2 + 5.0 and vb.pos.y > _molla.pos - 40.0 \
					and vb.pos.y < _molla.frame_start + 5.0 and vb.vel.length() < 0.5:
				pallina_in_corsia = b
				_tirata = false
				_auto_lancio = 2.0 if autoplay else -1.0
				if _auto_lancio > 0.0:
					_scegli_carica_molla()
				_segnala("ricaduta", "lancio", b.global_position)
				break
	if pallina_in_corsia != null:
		if autoplay and _auto_lancio < 0.0:
			_auto_lancio = 2.0
			_scegli_carica_molla()
		if _auto_lancio > 0.0:
			_auto_lancio -= delta
			# E7 (19/12/2026): molla VPX. Il tasto «lancio» si preme come lo preme il giocatore (TavoloFisico.inizia_carica
			# → TavoloVPX.inizia_carica → Plunger.PullBack) e si lascia con la stessa chiamata del giocatore che lascia il
			# tasto (TavoloFisico.rilascia_carica → lancia → _molla.fire_script → Plunger::Fire, parts/plunger.cpp 981).
			# La forza non la scegliamo noi: in VUPIICS `PlungerMoverObject::Fire` (physics/hitplunger.cpp 241-261) dà alla
			# punta una velocità proporzionale a quanto è tirata (dx = partenza − riposo), e la pallina prende quella
			# velocità dall'urto col pistone (hitplunger.cpp 800: impulso = dot · −1.45 / (1 + 1/30)). Quindi conta la
			# POSIZIONE a cui si lascia, non il tempo: la molla di VUPIICS arriva a fondo corsa in ~0,085 s (speed_pull 5,
			# 80 unità di corsa, massa 30 → 0,1 · 5/30 · n²/2 = 66,7 in 89 ms) e tenendola tirata 1,4 s è sempre tutta
			# tirata. Col giocatore automatico si lascia a una carica A CASO fra il minimo che fa uscire la pallina
			# dalla corsia e la carica piena (vedi `_scegli_carica_molla`: F2 20/12/2026, corregge F23). Al più tardi
			# allo scadere del tempo di sempre (1,4 s).
			if _molla and not _tirata and _auto_lancio < 1.4:
				if autoplay:
					inizia_carica()
				else:
					_molla.pull_back()
					_tirata = true
			if _auto_lancio <= 0.0 or (autoplay and _tirata and _molla.pos >= _auto_carica):
				_auto_lancio = -1.0
				if autoplay and _molla:
					rilascia_carica()
				else:
					lancia(1.0)
		elif caricando:
			carica = minf(1.0, carica + delta / Parametri.f("lancio_tempo_carica", 0.9))
	# palette: comandi del giocatore (o giocatore automatico) → bobina della paletta VPX. Con lo script vero acceso
	# (S2c3) la bobina la comanda lo SCRIPT (LeftFlipper.RotateToEnd / RotateToStart): qui si mandano i tasti e la
	# grafica segue l'angolo vero della paletta.
	var su_sx := Comandi.premuto("paletta_sx")
	var su_dx := Comandi.premuto("paletta_dx")
	var lati := {}   # comando -> almeno una paletta di quel lato e' su (un lato puo' averne piu' di una)
	for id in palette:
		var p: AnimatableBody2D = palette[id]
		var info: Dictionary = p.get_meta("info")
		var su := Comandi.premuto(info["comando"])
		if autoplay:
			su = _decidi(id, info, delta)
		if palette_forzate.has(id):
			su = bool(palette_forzate[id])
		if tilt:
			su = false
		lati[str(info["comando"])] = su or bool(lati.get(str(info["comando"]), false))
		p.set_meta("su", su)
		var pv = _palette_vpx.get(id)
		if pv:
			if _script_tavolo == null or _script_generato:
				pv.premi(su)
			var corsa: float = pv.angle_end - pv.angle_start
			var f := clampf((pv.angle_cur - pv.angle_start) / corsa, 0.0, 1.0) if absf(corsa) > 1.0e-6 else 0.0
			p.rotation = rot_paletta(info, f)
	su_sx = bool(lati.get("paletta_sx", su_sx))
	su_dx = bool(lati.get("paletta_dx", su_dx))
	if _script_tavolo != null:
		_tasti_allo_script(su_sx, su_dx)
	# buche che tengono la pallina: calcio dopo il loro tempo
	for k in _tenute_vpx.keys():
		_tenute_vpx[k] -= delta
		if _tenute_vpx[k] <= 0.0:
			_tenute_vpx.erase(k)
			_calcia(k)
	# passaggi sotterranei: allo scadere la pallina riappare dall'uscita
	for k in _passaggi_vpx.keys():
		_passaggi_vpx[k][0] -= delta
		if float(_passaggi_vpx[k][0]) <= 0.0:
			var pp: Array = _passaggi_vpx[k]
			_passaggi_vpx.erase(k)
			_esci_passaggio_vpx(k, pp)
	# fisica VPX: passi fissi da 1 ms
	# al massimo 25 ms di fisica per fotogramma (come il tetto di VPX al tempo di fisica per fotogramma): se il
	# calcolo resta indietro il gioco rallenta un attimo invece di accumulare ritardo («effetto valanga»)
	_acc_ms = minf(_acc_ms + delta * 1000.0, 25.0)
	var n := int(_acc_ms)
	_acc_ms -= n
	fisica.eventi.clear()
	_vel_prima_passo.clear()
	for vbp in fisica.palline:
		_vel_prima_passo[vbp] = vbp.vel
	var t0 := Time.get_ticks_usec()
	var c0 := fisica.conta_test
	var g0 := fisica.conta_giri
	if _script_tavolo == null:
		fisica.avanza_ms(n)
	else:
		# S2c3: con lo script vero i timer del tavolo scattano PRIMA di ogni ms di fisica, come VUPIICS
		# (PhysicsEngine.cpp 584 FireTimers(0) prima del passo) e come il banco (banco_vpx.gd _un_ms).
		# Senza timer da scattare il passo è leggero: gli specchi non si ricopiano a ogni ms (stesso risultato).
		fisica.specchi_toccati()
		var q := 0
		while q < n:
			var fatti: int = _script_tavolo.giro_cpp(n - q)      # F9: il giro nel C++, quando si puo'
			if fatti > 0:
				q += fatti
				continue
			q += 1
			if _script_tavolo.timer_da_scattare(fisica.tempo_ms):
				# V3 (25/12/2026): gli specchi li copia lo script alla prima lettura; si rispingono solo se ha toccato la fisica
				_script_tavolo.scatta_timer(fisica.tempo_ms)
				if _script_tavolo.toccato:
					fisica.specchi_toccati()
			else:
				_script_tavolo.segna_tempo(fisica.tempo_ms)
			fisica.avanza_ms_leggero()
		fisica.aggiorna_specchi()
	if _script_tavolo != null:
		# S5 (18/12/2026): dopo la fisica del fotogramma i timer -2 (OnGameSync, player.cpp 2483)
		_script_tavolo.scatta_timer_fotogramma(-2)
	# G2c (18/12/2026): poi il fotogramma nuovo: le animazioni dei pezzi (anello e gonna dei bumper, discesa dei sensori)
	# con i ms di gioco passati dal fotogramma prima, come VUPIICS Player::PrepareFrame (core/player.cpp 2769-2777),
	# e DOPO i timer -1 (OnNewFrame, player.cpp 2781)
	var ms_anima := int(fisica.tempo_ms) - _anima_ms
	_anima_ms = int(fisica.tempo_ms)
	if fisica.mondo != null and ms_anima > 0:
		fisica.mondo.anima_fotogramma(float(ms_anima))
	if _script_tavolo != null:
		_script_tavolo.avanza_tabellone(delta)
		_script_tavolo.scatta_timer_fotogramma(-1)
	if OS.has_environment("TAVOLO_VPX_LENTO") and Time.get_ticks_usec() - t0 > 20000:
		for vb in fisica.palline:
			print("LENTO %d ms di fisica in %.1f ms, giri %d, test %d, pallina %s vel %s presa %s" % [n, (Time.get_ticks_usec() - t0) / 1000.0, fisica.conta_giri - g0, fisica.conta_test - c0, vb.pos, vb.vel, vb.locked_in_kicker])
	for e in fisica.eventi:
		_evento_vpx(str(e[0]), str(e[1]), e[2])
	_magnete_nativo_passo(delta)
	_allinea_dal_motore()
	# cancelletti: apertura vera (angolo del motore rispetto all'angolo massimo), per la lamina che si alza
	for cg in d.get("cancelli", []):
		var gz = fisica.pezzo(nome_vpx(cg))
		if gz != null and gz is PezziVPX.CancelloVPX:
			var fondo_scala := maxf(0.1, maxf(absf(float(gz.angle_max)), absf(float(gz.angle_min))))
			cancello_apertura[str(cg["id"])] = clampf(absf(float(gz.angle)) / fondo_scala, 0.0, 1.0)
	# spinner: la grafica gira la lamina all'angolo vero del motore (non a una velocità ricavata dal colpo)
	for sp in d.get("spinner", []):
		var pz = fisica.pezzo(nome_vpx(sp))
		if pz != null and pz is PezziVPX.SpinnerVPX:
			spinner_angolo[str(sp["id"])] = float(pz.angle)
	if OS.has_environment("TAVOLO_VPX_TRACCIA") and int(t_gioco * 2.0) != int((t_gioco - delta) * 2.0):
		for vb in fisica.palline:
			print("TVPX t=%.1f pos=%s vel=%s presa=%s palette=%d eventi=%s" % [t_gioco, vb.pos, vb.vel, vb.locked_in_kicker, _palette_vpx.size(), fisica.eventi.slice(0, 3)])
	# S2c3b: con lo script vero acceso le palline le crea e le distrugge lo SCRIPT (Kicker.CreateBall/DestroyBall,
	# Table1_Init): ogni palla viva del motore ha la sua Pallina di Godot (disegno e regole), e quella distrutta sparisce.
	_sincronizza_palline_script()
	# palline: posizione dal motore VPX
	var dim: Vector2 = d.get("dimensioni", Vector2(514, 1142))
	for b: Pallina in palline.duplicate():
		var vb = _vpx_di.get(b)
		if vb == null:
			continue
		if not fisica.palline.has(vb) or vb.pos.z < quota_persa(bool(fisica.piano_implicito)):
			_perdi(b)
			continue
		var pp := a_mm(vb.pos)
		var prima: Vector2 = b.global_position
		b.global_position = pp
		b.quota_vpx = vb.pos.z
		b.raggio_vpx = vb.radius
		b.altezza = maxf(0.0, (vb.pos.z - vb.radius) * MM / 1000.0)
		# F4d: nei tavoli disegnati il fondo è lo scarico dell'editor (area sotto il tavolo): persa come lì
		if _disegnato and (_nello_scarico(pp) or _nello_scarico(prima)):
			_perdi(b)
			continue
		if pp.y > dim.y + 200.0 or pp.x < -50.0 or pp.x > dim.x + 50.0 or pp.y < -150.0:
			_intervento(b, "FUORI")
			_perdi(b)
	if fisica_godot_spenta:
		_annota_velocita(delta)
	# E11b: la pallina prigioniera del motore VPX porta la pallina di Godot (solo disegno: vista_2d legge tavolo.captive)
	if not _palle_captive.is_empty() and fisica != null:
		for vbc in _palle_captive:
			if not fisica.palline.has(vbc):
				continue
			var cic := str(_palle_captive[vbc])
			if captive.has(cic) and is_instance_valid(captive[cic]):
				(captive[cic] as Node2D).position = a_mm(vbc.pos)

## F4d: l'area di scarico che l'editor costruisce sotto il tavolo (`tavolo_fisico.gd` `_ready`: rettangolo centrato a
## `(corsia_x/2, dim.y + 45)`, largo `corsia_x + 40` e alto 40 mm): la pallina che la tocca è persa. Qui si usa la stessa
## area in mm, con la pallina rotonda di raggio `r_pallina` (stesso contatto del corpo di Godot dell'editor).
func _nello_scarico(p: Vector2) -> bool:
	var dim: Vector2 = d.get("dimensioni", Vector2(514, 1142))
	var corsia_x: float = float(d["lancio"]["corsia_x"]) if d.get("lancio") is Dictionary else dim.x
	var cx := corsia_x * 0.5
	var mezza := (corsia_x + 40.0) * 0.5
	var q := Vector2(clampf(p.x, cx - mezza, cx + mezza), clampf(p.y, dim.y + 25.0, dim.y + 65.0))
	return p.distance_to(q) < r_pallina

## 02/12 (LANE-001): la prossima pallina della coda nasce sulla molla solo quando nella corsia non ce n'è un'altra (prima
## nasceva subito dopo il lancio della precedente, anche sopra di lei: nelle prove ~1 nascita su 10 a meno di 2,5 raggi da
## un'altra pallina, e in multiball le palline si impilavano nella corsia). Come TavoloFisico (_corsia_libera). Una pallina
## rimasta ferma in corsia non blocca la coda per sempre: dopo 4 s la pallina nuova nasce lo stesso.
var _corsia_occupata_s := 0.0

## E7 (19/12/2026): dove il GIOCATORE AUTOMATICO lascia la molla per questa pallina. F2 (20/12/2026, corregge F23):
## la frazione di tirata si sceglie a caso fra il MINIMO che fa uscire la pallina dalla corsia e la carica piena — il
## minimo e' `lancio_min / lancio_max` di config/gioco.cfg (commento: <1350 ricade, ~1450 bumper, ~1500 corsie alte,
## >=1550 giro completo); in VUPIICS `PlungerMoverObject::Fire` (physics/hitplunger.cpp 241-261) la velocita' e' LINEARE
## in dx = partenza - riposo, quindi frazione di tirata = frazione di velocita'. Prima F23 copiava il 0,4 di
## TavoloFisico (curva 1,5: 1539..2100 mm/s) e col rilascio a fotogrammi quasi tutti i lanci finivano nel giro completo
## a sinistra (pallina che scende in corsia laterale senza colpire nulla); E7 teneva 0,4..1,0 = 840..2100 con il 40% di
## ricadute in corsia. Si guarda la posizione VERA della punta della molla nel motore (unita' VPX). Per gli altri
## (giocatore umano, palline che partono da sole) resta INF: la molla si lascia allo scadere del tempo di sempre.
func _scegli_carica_molla() -> void:
	if not autoplay or _molla == null:
		_auto_carica = INF
		return
	var riposo: float = _molla.frame_end + _molla.rest_pos * _molla.frame_len     # la punta a riposo (unità VPX)
	var vmax: float = Parametri.f("lancio_max", 2300.0)
	var fraz := 1.0
	if vmax > 0.0:
		var fmin := clampf(Parametri.f("lancio_min", 1450.0) / vmax, 0.0, 1.0)
		fraz = randf_range(fmin, 1.0)
	_auto_carica = riposo + fraz * (_molla.frame_start - riposo)

func _corsia_libera_vpx(delta: float) -> bool:
	if _molla == null or fisica == null:
		return true
	var riposo: float = _molla.frame_end + _molla.rest_pos * _molla.frame_len     # dove sta la molla a riposo (unità VPX)
	for vb in fisica.palline:
		if vb.pos.x > _molla.x - 6.0 and vb.pos.x < _molla.x2 + 6.0 and vb.pos.y > riposo - 250.0:
			_corsia_occupata_s += delta
			return _corsia_occupata_s > 4.0
	_corsia_occupata_s = 0.0
	return true

## D27 (CP17): fondo sotto cui la pallina si considera persa. Col pavimento infinito (piano_implicito) la pallina
## che scende sotto il piano è persa; con un piano proprio del tavolo lì sotto c'è il sottopassaggio, quindi il
## fondo sta molto più in basso (la pallina torna su da sola o la perdono le buche/FUORI).
const FONDO_CON_PAVIMENTO := -40.0
const FONDO_PIANO_PROPRIO := -1000.0


## Quota sotto la quale una pallina è persa, secondo il tipo di pavimento del tavolo.
static func quota_persa(piano_implicito: bool) -> float:
	return FONDO_CON_PAVIMENTO if piano_implicito else FONDO_PIANO_PROPRIO


func _perdi(b: Pallina) -> void:
	var vb = _vpx_di.get(b)
	if vb:
		fisica.togli_pallina(vb)
		_pallina_di.erase(vb)
		_stato_rampe.erase(vb)
	_vpx_di.erase(b)
	_scarica(b)

## G6 (a-3): la collisione di un pezzo comandata dal gioco arriva al MOTORE VPX (GDScript e mondo C++: stessa `solido`).
## Il nome VPX del pezzo è quello salvato nell'importazione (campo «vpx»); se il pezzo non ha un nome VPX resta solo Godot.
func _applica_solido(id: String, acceso: bool) -> void:
	super._applica_solido(id, acceso)
	var vpx := str(_vpx_di_id.get(id, ""))
	if fisica != null and vpx != "":
		fisica.solido(vpx, acceso)

## G6-F: le REGOLE dello script (`regole_pezzi`, la stessa cosa che in VPX fa «PEZZO.Collidable = v») cambiano la
## collisione DENTRO il motore, senza passare dal gioco: qui il gioco si allinea a quello che il motore ha davvero fatto
## (solidi e porte_aperte, quindi disegno e regole) senza riscrivere niente nel motore. Senza questo allineamento il
## gioco credeva chiusa una porta che il motore aveva aperto, e la richiesta di chiusura successiva non arrivava più al
## motore (`_prova_solido` la considerava già fatta).
func _allinea_dal_motore() -> void:
	if fisica == null or fisica.scritture.is_empty():
		return
	for vpx in fisica.scritture:
		var acceso := bool(fisica.scritture[vpx])
		var cat_id: Array = _id_di.get(str(vpx), [])
		if cat_id.size() < 2:
			continue
		var id: String = cat_id[1]
		if not solidi.has(id) or bool(solidi[id]) == acceso:
			continue
		solidi[id] = acceso
		if str(_solidi_geo.get(id, {}).get("tipo", "")) == "porta":
			porte_aperte[id] = not acceso
	fisica.scritture.clear()

## R11B (09/12/2026, 27/12/2026): I CAMPI E IL MOTORE VPX. Queste funzioni servono solo al MAGNA-SAVE con lo
## script (lettura della posizione in mm dell'editor, velocità in mm/s, spinta come somma di velocità): la fisica dei
## campi dell'editor (`TavoloFisico._campi_passo`) col motore VPX non gira mai. Le scritture restano nel rispecchio
## GDScript della pallina e il motore le riceve al passo successivo (`FisicaVPX._allinea_palline`).
const CAMPO_QUOTA_VPX := 50.0        # unità VPX sopra il piano (27 mm): più in alto la pallina è salita su una rampa

func _campo_corpi() -> Array:
	var out: Array = []
	if fisica == null:
		return out
	for b in palline:
		if is_instance_valid(b) and _vpx_di.has(b):
			out.append(b)
	return out

## Un campo tocca solo la pallina che sta SUL piano di gioco: col motore VPX la quota è quella vera del centro della
## pallina (col motore dell'editor i piani sono i livelli e una pallina su un binario è già esclusa da _campo_muovibile).
func _campo_muovibile(c, cp: Dictionary) -> bool:
	var vb = _vpx_di.get(c)
	if vb == null or fisica == null or not fisica.palline.has(vb):
		return false
	if not super._campo_muovibile(c, cp):
		return false
	return vb.pos.z - vb.radius < CAMPO_QUOTA_VPX

func _campo_pos(c) -> Vector2:
	var vb = _vpx_di.get(c)
	return a_mm(vb.pos) if vb != null else super._campo_pos(c)

func _campo_vel(c) -> Vector2:
	var vb = _vpx_di.get(c)
	if vb == null:
		return super._campo_vel(c)
	return Vector2(vb.vel.x, vb.vel.y) * MM * 100.0        # unità VPX per 10 ms -> mm/s

func _campo_spingi(c, dv: Vector2) -> void:
	var vb = _vpx_di.get(c)
	if vb == null:
		super._campo_spingi(c, dv)
		return
	vb.vel += Vector3(dv.x, dv.y, 0.0) / MM * 0.01         # mm/s -> unità VPX per 10 ms

## S1: i campi che col motore VPX nessuno script muove restano fermi (la fisica dei campi dell'editor non gira mai).
func _ferma_campi_senza_script() -> void:
	var fermi: Array = []
	for id in campi.keys():
		if campi_nativi.has(id):
			continue
		campi_fermi[id] = true
		campi_accesi[id] = false
		fermi.append(str(id))
	if not fermi.is_empty():
		push_warning("TavoloVPX: %d campi restano fermi perché col motore VPX li muove solo lo script: %s" % [
			fermi.size(), ", ".join(fermi)])

## R11A: una buca comandata dallo script (abilita/spenta). Oltre allo stato del gioco si spegne la forma d'urto vera nel
## motore VPX: `solido()` scrive `m_enabled` dell'oggetto della buca, la stessa cosa che fa `Kicker.Enabled` in VPX
## (`put_Enabled` aggiorna `m_phitkickercircle->m_enabled`), in GDScript e nel mondo C++.
## 26/12/2026: con lo script VERO acceso la buca nel motore la comanda SOLO lui (`Kicker.Enabled` → `_fisica.solido`): le regole
## lette all'importazione spegnevano a inizio pallina buche che lo script non spegne (Egizio: pallina ferma nella buca sotto l'occhio).
func abilita_buca(id: String, acceso: bool) -> void:
	super.abilita_buca(id, acceso)
	if fisica == null or script_vero_acceso():
		return
	for bu in d.get("buche", []):
		if str(bu.get("id", "")) == id:
			var v := nome_vpx(bu)
			if v != "":
				fisica.solido(v, acceso)
			return

## Voce dell'editor di un bersaglio col suo id ("" se non c'è).
func _info_bersaglio(id: String) -> Dictionary:
	for e in d.get("bersagli", []):
		if e is Dictionary and str(e.get("id", "")) == id:
			return e
	return {}


## Voce dell'editor (buca o kickback) che ha dato un pezzo VPX col nome `parte` ("" se non c'è).
func _info_di_parte(parte: String) -> Dictionary:
	var p := parte.to_lower()
	for g in ["buche", "kickback"]:
		for e in d.get(g, []):
			if e is Dictionary and nome_vpx(e).to_lower() == p:
				return e
	return {}


static func _vec2(v) -> Vector2:
	if v is Vector2:
		return v
	if v is Dictionary:
		return Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0)))
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return Vector2.ZERO


func _calcia(k) -> void:
	var info := _info_di_parte(k.parte)
	var sc = _calci.get(k.parte.to_lower())
	if sc != null:
		k.kick(float(sc[0]), float(sc[1]), float(sc[2]))   # calcio scritto nello script del tavolo (come in VPX)
	else:
		var vel_mm := float(info.get("uscita_vel", 650.0)) if not info.is_empty() else 650.0
		var vel := vel_mm / MM * 0.01
		if str(info.get("tipo", "")) == "cannone":
			# v0.31 (tavolo_fisico.gd 1957-1960): il cannone spara dove punta la canna (nessuna dispersione), con
			# l'angolo oscillante al momento dello sparo, e manda l'evento «cannone»
			var dir_c := Vector2.RIGHT.rotated(angolo_oscillante(info, t_gioco))
			_segnala("cannone", str(info.get("id", "")), _vec2(info.get("pos", Vector2.ZERO)))
			k.kick(rad_to_deg(atan2(dir_c.x, -dir_c.y)), vel)
		else:
			# uscita_dir dell'editor (predefinito (0,1), schede.gd 51) con la dispersione ±0,12 rad di _tenute
			var dir := _vec2(info.get("uscita_dir", Vector2(0, 1))).normalized()
			if dir == Vector2.ZERO:
				dir = Vector2(0, 1)
			dir = dir.rotated(randf_range(-0.12, 0.12))
			k.kick(rad_to_deg(atan2(dir.x, -dir.y)), vel)
	# R11C: il corpo del timer che ricalcia la pallina chiede anche altre palline (`AddMultiball n`): le mette in gioco
	# il multiball delle regole (come per i ritorni fra buche di R11A)
	if int(info.get("multiball_al_ritorno", 0)) > 0:
		palline_multiball_attese += int(info["multiball_al_ritorno"])


## E10 (19/12/2026): la pallina entra in un passaggio sotterraneo (buca «passaggio» o kickback con «passaggio»).
## Come `TavoloFisico._entra_passaggio` (788-795): sparisce, il tempo è la lunghezza del percorso / vel_interna,
## evento «passaggio_entrata» con l'id del pezzo d'entrata; allo scadere `_esci_passaggio_vpx` la fa riapparire.
func _entra_passaggio_vpx(k, vb, info: Dictionary) -> void:
	var id_p := str(info.get("passaggio", ""))
	var p: Dictionary = passaggi.get(id_p, {}) if passaggi.has(id_p) else {}
	if p.is_empty():
		# nessun percorso disegnato: non si perde la pallina, si comporta come una buca «tiene»
		var id_b := str(info.get("id", ""))
		_segnala("buca", id_b, _vec2(info.get("pos", Vector2.ZERO)))
		if k != null:
			_tenute_vpx[k] = float(info.get("tempo", 1.0))
		return
	var perc: Array = []
	for q in p.get("percorso", []):
		perc.append(_vec2(q))
	var lung := 0.0
	for i in range(1, perc.size()):
		lung += (perc[i] as Vector2).distance_to(perc[i - 1])
	var durata := lung / maxf(float(p.get("vel_interna", 900.0)), 1.0)
	var b = _pallina_di.get(vb)
	var dove: Vector2 = a_mm(vb.pos) if vb != null else _vec2(info.get("pos", Vector2.ZERO))
	if b != null:
		b.nascondi(dove)
	var chiave = k if k != null else vb
	_passaggi_vpx[chiave] = [durata, p, str(info.get("id", "")), vb]
	_segnala("passaggio_entrata", str(info.get("id", "")), dove)


## E10: fine del passaggio: la pallina di gioco resta la stessa (la Pallina di Godot), nel motore VPX si distrugge quella
## presa dal kicker (Kicker::DestroyBall) e se ne crea una all'uscita (CreateSizedBallWithMass), come `_esci_ritorno`,
## poi si riappare con la velocità del passaggio (variazione e ±8 % come `TavoloFisico` 1996-2003).
func _esci_passaggio_vpx(k, pp: Array) -> void:
	var p: Dictionary = pp[1]
	var vb = pp[3]
	var b: Pallina = _pallina_di.get(vb)
	if b == null or not is_instance_valid(b) or fisica == null or not fisica.palline.has(vb):
		return
	var uscita := _vec2(p.get("uscita", Vector2.ZERO))
	var var_ang := float(p.get("variazione", 0.0))
	var dir := _vec2(p.get("uscita_dir", Vector2(0, -1))).normalized().rotated(randf_range(-var_ang, var_ang))
	var vel_mm := dir * float(p.get("uscita_vel", 300.0)) * randf_range(0.92, 1.08)
	var lu := int(p.get("uscita_livello", 0))
	var q := quota_livello(lu)
	if k is BucaVPX:
		(k as BucaVPX).distruggi_pallina()
	fisica.togli_pallina(vb)
	_vpx_di.erase(b)
	_pallina_di.erase(vb)
	_stato_rampe.erase(vb)
	# E12 (difetto 7): il raggio del mondo C++ è quello del dato (pallina.raggio, 25 VPU = DEFAULT_BALL_SIZE)
	var rv := fisica.raggio_pallina
	var vb2 = fisica.nuova_pallina(Vector3(uscita.x / MM, uscita.y / MM, q / MM + rv),
		Vector3(vel_mm.x, vel_mm.y, 0.0) / MM * 0.01, rv, fisica.massa_pallina)
	_registra_palla(b, vb2)
	b.riappari(uscita, vel_mm, lu, q)
	b.ignora_buche = 0.8
	b.global_position = uscita
	b.quota_vpx = vb2.pos.z
	b.raggio_vpx = vb2.radius
	b.altezza = maxf(0.0, (vb2.pos.z - vb2.radius) * MM / 1000.0)
	_segnala("passaggio_uscita", str(p.get("id", "")), uscita)


## E10: resiste (respinge) la pallina del motore VPX come `Pallina.respingi`: porta la componente di velocità lungo
## `dir` (mm/s) ad almeno `velocita_min` (mm/s) — serve ai bersagli a molla dell'editor.
func _respingi_vpx(vb, dir: Vector2, velocita_min: float) -> void:
	if vb == null:
		return
	var v_mm := Vector2(vb.vel.x, vb.vel.y) * MM * 100.0
	var vn := v_mm.dot(dir)
	if vn < velocita_min:
		v_mm += dir * (velocita_min - vn)
	vb.vel.x = v_mm.x / (MM * 100.0)
	vb.vel.y = v_mm.y / (MM * 100.0)


## E10: spegne/riaccende il kicker di un kickback nel motore (dopo l'uso l'editor lo lascia spento finché
## `accendi_kickback` non lo riaccende; da spento la pallina ci passa sopra senza niente, `tavolo_fisico.gd` 1033-1039).
func _kickback_vpx(info: Dictionary, acceso: bool) -> void:
	if fisica == null:
		return
	var v := nome_vpx(info)
	if v != "":
		fisica.solido(v, acceso)


func accendi_kickback(id := "") -> void:
	super.accendi_kickback(id)
	if fisica == null:
		return
	for k in d.get("kickback", []):
		if k is Dictionary:
			var kid := str(k.get("id", "kickback"))
			if (id == "" or id == kid) and bool(kickback_accesi.get(kid, false)):
				_kickback_vpx(k, true)


## E10: cannone dell'editor con pallina in attesa nel motore VPX (l'inventario delle tenute è `_tenute_vpx`, non
## `_tenute` del motore dell'editor: qui si guarda in tutti e due).
func cannone_carico() -> bool:
	if super.cannone_carico():
		return true
	for k in _tenute_vpx.keys():
		if k is BucaVPX and str(_info_di_parte((k as BucaVPX).parte).get("tipo", "")) == "cannone":
			return true
	return false


func spara_cannoni() -> bool:
	var fatto := super.spara_cannoni()
	for k in _tenute_vpx.keys():
		if k is BucaVPX and str(_info_di_parte((k as BucaVPX).parte).get("tipo", "")) == "cannone":
			_tenute_vpx[k] = 0.0
			fatto = true
	return fatto

## R6 (04/12/2026): i ritorni fra buche per NOME di VPX, dallo script del tavolo (ScriptVPX.ritorni: la buca che
## distrugge, i timer accesi in catena con i loro intervalli, la buca che crea e il suo calcio). Per i tavoli importati
## prima del 04/12 i ritorni non sono salvati nel tavolo: si rileggono dallo script del pack.
func _carica_ritorni_vpx(sv: Dictionary) -> void:
	_ritorni_nomi = {}
	var da_script: Dictionary = sv.get("ritorni", {}) if sv is Dictionary else {}
	if da_script.is_empty():
		var pack := PercorsiVPX.percorso_vpx(d, "vpx_pack", cartella_tavolo)
		if pack != "" and FileAccess.file_exists(pack.path_join("script.vbs")):
			da_script = ScriptVPX.analizza(pack).get("ritorni", {})
	for chi in da_script:
		var r: Dictionary = da_script[chi]
		var k: Array = r.get("kick", [0.0, 0.0, 0.0])
		_ritorni_nomi[str(chi).to_lower()] = {
			"a": str(r.get("a", "")).to_lower(),
			"tempo": float(r.get("tempo_ms", 0)) / 1000.0,
			"angolo": float(k[0]) if k.size() > 0 else 0.0,
			"forza": float(k[1]) * 53.975 if k.size() > 1 else 0.0,   # unità VPX/10 ms -> mm/s
			"inclinazione": float(k[2]) if k.size() > 2 else 0.0,
			"multiball": int(r.get("multiball", 0)),
		}
	if not _ritorni_nomi.is_empty():
		print("RITORNI fra buche (script): %s" % str(_ritorni_nomi.keys()))

## R6: la pallina entra nella buca che distrugge: sparisce subito (DestroyBall) e non conta come pallina persa.
func _entra_ritorno_vpx(nome: String, vb) -> void:
	var r: Dictionary = _ritorni_nomi[nome]
	var b: Pallina = _pallina_di.get(vb)
	if b == null:
		return
	if fisica != null:
		fisica.togli_pallina(vb)
	_pallina_di.erase(vb)
	_vpx_di.erase(b)
	_stato_rampe.erase(vb)
	in_ritorno.erase(b)
	palline.erase(b)
	if is_instance_valid(b):
		b.queue_free()
	_ritorni_vpx.append([float(r.get("tempo", 0.0)), {"vpx": nome, "a": str(r.get("a", "")),
		"angolo": r.get("angolo", 0.0), "forza": r.get("forza", 0.0), "inclinazione": r.get("inclinazione", 0.0),
		"multiball": int(r.get("multiball", 0)), "id": ""}])

## R6: fa nascere la pallina nella buca d'uscita indicata per nome di VPX (per l'editor: per id).
func _nasce_da_ritorno(r: Dictionary) -> void:
	var k = null
	var pos := Vector2.ZERO
	var a_id := str(r.get("a", ""))
	# R8B: «a» può essere il NOME VPX (ritorni dello script) oppure l'ID della buca dell'editor (ritorni salvati).
	# Col motore VPX la buca vera si cerca sempre per nome VPX (campo «vpx» del pezzo).
	var a_vpx := a_id
	for bu in d.get("buche", []):
		if str(bu.get("id", "")) == a_id:
			a_vpx = nome_vpx(bu)
			pos = Vector2(bu["pos"])
			break
	if a_vpx != "" and fisica != null:
		k = fisica.buca(a_vpx)
	if k != null:
		pos = a_mm(Vector3(k.center.x, k.center.y, 0.0))
	if pos == Vector2.ZERO:
		return
	var b: Pallina = super._nuova_pallina(pos)        # nodo Pallina (la palla nel motore la crea la buca, come VPX)
	_prepara_pallina(b)
	var vb = null
	if k != null:
		# VPX: CreateSizedBallWithMass (kicker.cpp riga 587: pallina al centro della buca, 0,1 sopra il piano, presa
		# subito con «m_hitflag = true: avoid capture leaving kicker») e poi KickXYZ (riga 645): angolo in gradi con
		# 0 = verso −Y, velocità in unità VPX per 10 ms, inclinazione in gradi.
		vb = k.crea_pallina(fisica.raggio_pallina, fisica.massa_pallina)
		if vb != null:
			_registra_palla(b, vb)
			var kk: Array = [_kick_angolo(r), _kick_forza(r), _kick_inclinazione(r)]
			k.kick(float(kk[0]), float(kk[1]), float(kk[2]))
	else:
		# buca che nell'editor non c'è e nessuna buca VPX: pallina creata dal motore e calciata a mano
		vb = fisica.nuova_pallina(Vector3(a_vpx(pos).x, a_vpx(pos).y, 25.0), Vector3.ZERO, fisica.raggio_pallina, fisica.massa_pallina)
		_registra_palla(b, vb)
		var a := deg_to_rad(float(r.get("angolo", 0.0)))
		var inc := deg_to_rad(float(r.get("inclinazione", 0.0)))
		var velocita := float(r.get("forza", 0.0)) / (0.53975 * 100.0)
		var sz := sin(inc) * velocita
		var v := velocita
		if sz > 0.0:
			v *= cos(inc)
		vb.vel = Vector3(sin(a) * v, -cos(a) * v, sz)
		vb.locked_in_kicker = false
	if vb == null:
		palline.erase(b)
		b.queue_free()
		return
	b.global_position = a_mm(vb.pos)
	b.quota_vpx = vb.pos.z
	b.dal_lancio = 0.0
	b.ignora_buche = 0.8
	_segnala("buca", str(r.get("id", "")), a_mm(vb.pos))
	# R11A: `AddMultiball n` nel corpo del timer che fa riapparire la pallina: n palline in più (multiball di R10B)
	if int(r.get("multiball", 0)) > 0:
		palline_multiball_attese += int(r["multiball"])

func _kick_angolo(r: Dictionary) -> float:
	return float(r.get("angolo", 0.0))

## Forza del calcio dal nostro dato (mm/s) alle unità di VPX (unità per 10 ms): 1 unità = 0,53975 mm, 100 passi/s.
func _kick_forza(r: Dictionary) -> float:
	return float(r.get("forza", 0.0)) / (0.53975 * 100.0)

func _kick_inclinazione(r: Dictionary) -> float:
	return float(r.get("inclinazione", 0.0))

## R6: nel motore VPX la pallina che entra in una buca di ritorno è DISTRUTTA (Kicker::DestroyBall): sparisce subito e
## NON conta come pallina persa; dopo il tempo dei timer ne nasce una nuova nella buca d'uscita.
func _entra_ritorno(b: Pallina, r: Dictionary, info: Dictionary) -> void:
	var vb = _vpx_di.get(b)
	if vb != null and fisica != null:
		fisica.togli_pallina(vb)
		_pallina_di.erase(vb)
		_vpx_di.erase(b)
		_stato_rampe.erase(vb)
	in_ritorno.erase(b)
	palline.erase(b)
	if is_instance_valid(b):
		b.queue_free()
	_ritorni_vpx.append([float(r.get("tempo", 0.0)), r])
	_segnala("buca", str(info.get("id", "")), info.get("pos", Vector2.ZERO))

## R6: la pallina nuova nasce al centro della buca d'uscita, 0,1 unità sopra il piano della buca (VPX,
## Kicker::CreateSizedBallWithMass) e riceve il calcio di VPX (Kicker::KickXYZ).
func _esci_ritorno(_b, r: Dictionary) -> void:
	var dest: Dictionary = {}
	for bu in d.get("buche", []):
		if str(bu.get("id", "")) == str(r.get("a", "")):
			dest = bu
	if dest.is_empty() or fisica == null:
		return
	# R8B: il ritorno salvato nel tavolo ha «a» = id della buca dell'editor, ma il motore VPX conosce il NOME VPX
	# (campo «vpx»). Si passa dal percorso di VPX (`Kicker::CreateSizedBallWithMass` + `KickXYZ`): la pallina nasce
	# DENTRO la buca, con il suo volume segnato, quindi la buca non la riprende subito (era il difetto della prima
	# versione: creata al centro e poi calciata a mano, il kicker la ricatturava e la velocità tornava 0).
	var rr: Dictionary = r.duplicate()
	rr["a"] = nome_vpx(dest)
	rr["id"] = str(dest.get("id", ""))
	_nasce_da_ritorno(rr)

## E9 (19/12/2026): eventi di rampa dei tavoli DISEGNATI col motore VPX. Stessi nomi e stesse regole dell'editor
## (`TavoloFisico`: `_crea_ingresso_rampa` 909-940, `_su_binario_finito` 1215-1249):
##  - `rampa_entrata`: la pallina entra nell'imbocco con velocità lungo la rampa > `imbocco_min` (150 mm/s di
##    predefinito), una volta per passaggio;
##  - `rampa`: la pallina, che era entrata nell'imbocco, entra nel Trigger dell'altro capo (ha fatto la rampa);
##  - `rampa_fallita`: la pallina che era entrata torna indietro dal capo d'imbocco (esce/rientra nel suo Trigger con
##    velocità contraria al verso di salita: nell'editor è il binario che finisce «non completato»).
func _evento_rampa_vpx(tipo: String, e: Dictionary, vb) -> void:
	if vb == null or fisica == null or not fisica.palline.has(vb):
		return
	var rampa := str(e["rampa"])
	var lato := str(e["lato"])
	var stato: Dictionary = _stato_rampe.get(vb, {})
	var entrata := str(stato.get(rampa, ""))
	var vel := Vector2(vb.vel.x, vb.vel.y) * MM * 100.0        # unità VPX/10 ms → mm/s
	var pos := a_mm(vb.pos)
	if entrata != "":
		if tipo == "entra" and lato != entrata:
			# arrivata all'altro capo: rampa compiuta
			stato.erase(rampa)
			if stato.is_empty():
				_stato_rampe.erase(vb)
			_deviatori_su_rampa(rampa)
			_segnala("rampa", rampa, pos)
			return
		if lato == entrata and vel.dot(Vector2(e["verso"])) <= 0.0:
			# tornata indietro: la rampa non è compiuta
			stato.erase(rampa)
			if stato.is_empty():
				_stato_rampe.erase(vb)
			_segnala("rampa_fallita", rampa, pos)
		return
	if tipo == "entra" and bool(e.get("entrata", false)) \
			and vel.dot(Vector2(e["verso"])) > float(e.get("imbocco_min", 150.0)):
		stato[rampa] = lato
		_stato_rampe[vb] = stato
		_segnala("rampa_entrata", rampa, pos)

func _evento_vpx(tipo: String, parte: String, vb) -> void:
	# E9: i Trigger degli eventi di rampa (sole entrate/uscite di volume)
	if (tipo == "entra" or tipo == "esce") and _rampe_eventi.has(parte.to_lower()):
		_evento_rampa_vpx(tipo, _rampe_eventi[parte.to_lower()], vb)
		return
	# R6: buca che DISTRUGGE la pallina e la fa rinascere altrove (per nome di VPX: funziona anche se la buca non è un
	# pezzo del tavolo dell'editor)
	if tipo == "entra" and _ritorni_nomi.has(parte.to_lower()):
		_entra_ritorno_vpx(parte.to_lower(), vb)
		return
	# E11b: pezzi esclusivi (lame, pallina prigioniera) hanno nomi propri, gestiti qui prima di _id_di
	var pl := parte.to_lower()
	# E11b fase 3: banca dei bersagli mobili: il nome VPX è `<id>@k`, l'evento del gioco torna `<id>` (vedi
	# `_evento_bersaglio_mobile`: filtro faccia davanti / `due_facce`, anti-ripetizione 0,3 s, `sparisce`).
	if _bersagli_mobili_nomi.has(pl):
		if tipo == "colpito":
			_evento_bersaglio_mobile(str(_bersagli_mobili_nomi[pl][0]), vb)
		return
	if _lame_nomi.has(pl):
		if tipo == "colpito":
			_colpo_lama_vpx(str(_lame_nomi[pl]))
		return
	# E11d: Trigger d'incrocio degli innesti: la pallina passa → `_su_innesto` (alterna/sempre/mai/comandato, eventi)
	if _innesti_trig.has(pl):
		if tipo == "entra":
			_innesto_passaggio(str(_innesti_trig[pl]))
		return
	if _kicker_captive.has(pl):
		return                      # la prigioniera torna a casa: BallReturn lo fa lo script generato
	if _prigioni_vpx.has(pl):
		if tipo == "entra":
			var cid_t := str(_prigioni_vpx[pl])
			if t_gioco - float(_ultimo_captive.get(cid_t, -9.0)) > 0.4:
				_ultimo_captive[cid_t] = t_gioco
				var cinfo := _info_captive(cid_t)
				var cpos := a_mm(vb.pos) if vb != null else Vector2.ZERO
				_segnala("captive", cid_t, _vec2(cinfo.get("bersaglio", cpos)))
		return
	var cat_id: Array = _id_di.get(parte.to_lower(), [])
	if cat_id.is_empty():
		# buca che nell'editor non c'è (es. sostituita da una prigione): se la prende, la calcia come lo script
		if tipo == "entra" and (_script_tavolo == null or _script_generato):
			var kk = fisica.buca(parte)
			if kk and kk.palla_presa != null:
				_tenute_vpx[kk] = 1.0
		return
	var cat: String = cat_id[0]
	var id: String = cat_id[1]
	var pos := a_mm(vb.pos) if vb != null else Vector2.ZERO
	var vel_in: Vector3 = _vel_prima_passo.get(vb, vb.vel if vb != null else Vector3.ZERO)
	match cat:
		"bumper":
			if tipo == "colpito":
				_segnala("bumper", id, pos)
		"fionde":
			if tipo == "fionda" or tipo == "colpito":
				_segnala("fionda", id, pos)
		"torrette":
			# E11b: torretta = Bumper di VUPIICS; l'editor dava l'evento al contatto (max 0,2 s, non in tilt)
			if tipo == "colpito" and not tilt and t_gioco - float(_ultima_torretta_vpx.get(id, -9.0)) > 0.2:
				_ultima_torretta_vpx[id] = t_gioco
				var tin := _info_torretta(id)
				_segnala("torretta", id, _vec2(tin.get("pos", pos)))
		"territori":
			# E11b: territorio = Trigger di VUPIICS (nessuna collisione); evento all'ingresso, max ogni 0,6 s
			if tipo == "entra" and not tilt and t_gioco - float(_ultimo_territorio_vpx.get(id, -9.0)) > 0.6:
				_ultimo_territorio_vpx[id] = t_gioco
				_segnala("territorio", id, pos)
		"muri":
			# con il lato «fionda» (campo «vpx» = nome dello slingshot), non pezzi della famiglia «fionde». Il motore VPX manda
			# l'evento «fionda» solo quando la pallina colpisce davvero il lato attivo con forza (come lo script di VPX): da qui
			# partono animazione (gomma/braccio), lampo di luce, suono e punti, con l'id del muro (es. «leftslingshot»).
			# Gli altri colpi sui muri («colpito») non sono eventi del gioco.
			if tipo == "fionda":
				_segnala("fionda", id, pos)
		"bersagli":
			if tipo == "colpito":
				var binfo := _info_bersaglio(id)
				# E10 (19/12/2026): BERSAGLIO A MOLLA dell'editor (tavolo_fisico.gd `_colpo_bersaglio` 634-644). In VPX
				# un HitTarget non ha la molla: la spinta la dà il gioco, come una fionda piccola (spinta_molla, 760
				# mm/s di predefinito), verso la faccia (+y locale) o verso `molla_verso`, con la deviazione ±0,1 rad.
				if bool(binfo.get("molla", false)) and not tilt and vb != null:
					var n := normale_bersaglio(binfo)
					var dir := n
					if binfo.has("molla_verso"):
						var v := (_vec2(binfo["molla_verso"]) - a_mm(vb.pos)).normalized()
						dir = v if v.dot(n) > 0.25 else (v + n).normalized()
					_respingi_vpx(vb, dir.rotated(randf_range(-0.1, 0.1)), Parametri.f("spinta_molla", 760.0))
				_segnala("bersaglio", id, pos)
			elif tipo == "abbattuto":
				bersagli_giu[id] = true
			elif tipo == "rialzato":
				bersagli_giu[id] = false
		"elastici":
			# E10: elastico = Rubber di VUPIICS con HitEvent: il contatto arriva come «colpito», l'editor manda «elastico»
			if tipo == "colpito":
				_segnala("elastico", id, pos)
		"sensori":
			if tipo == "entra":
				# G6-E: i sensori di un tavolo DISEGNATO con «dir» contano solo nel verso scelto (in salita non scattano,
				# come l'Area2D dell'editor, tavolo_fisico.gd `_crea_sensore`); quelli IN QUOTA dell'editor non hanno verso
				# (`_sensori_in_quota_passo`), e i trigger dei tavoli VPX (cottura) non hanno verso per VPX (dir = 0).
				if _disegnato and vb != null:
					for se in d.get("sensori", []):
						if not (se is Dictionary) or str(se.get("id", "")) != id:
							continue
						var verso := Vector2(se.get("dir", Vector2.ZERO))
						if verso != Vector2.ZERO and not sensore_in_quota(se) \
								and Vector2(vb.vel.x, vb.vel.y).dot(verso) <= 0.0:
							return
						break
				sensori_dentro[id] = int(sensori_dentro.get(id, 0)) + 1
				_segnala("sensore", id, pos)
			elif tipo == "esce":
				# il rollover si rialza quando la pallina se ne va (Trigger_UnHit di VPX)
				sensori_dentro[id] = maxi(0, int(sensori_dentro.get(id, 0)) - 1)
		"spinner":
			# passaggio della lamina (SpinnerEvents_Spin, come lo script di VPX che dà i punti a ogni giro): punti, suono e luci partono da qui
			if tipo == "colpito" or tipo == "giro":
				var sp_pos := pos
				for sp in d.get("spinner", []):
					if str(sp.get("id", "")) == id:
						sp_pos = Vector2(sp.get("pos", pos))
				_segnala("spinner", id, sp_pos)
		"cancelli":
			if tipo == "colpito":
				_segnala("cancello", id, pos)
		"buche":
			if tipo != "entra":
				return
			var info := {}
			for bu in d.get("buche", []):
				if bu is Dictionary and str(bu.get("id", "")) == id:
					info = bu
			var tipo_b := str(info.get("tipo", "tiene"))
			# S2c3: con lo script vero acceso la buca la comanda lo SCRIPT (Kicker.Hit, CreateBall, Kick, DestroyBall
			# attraverso il ponte): il gioco non tiene né calcia la pallina per conto suo. Resta solo lo scarico
			# dell'editor (pallina persa), che in VPX non esiste.
			if _script_tavolo != null and not _script_generato and tipo_b != "scarico":
				_segnala("buca", id, pos)
				return
			# `_prova_buca` 692-693: una pallina oltre 1800 mm/s non cade nelle buche normali (passa sopra); lo
			# scarico e la prigione la prendono sempre. Nel motore VPX il kicker la prenderebbe: si rimette in moto
			# con la sua velocità (stessa direzione e modulo).
			if tipo_b != "scarico" and vb != null and Vector2(vel_in.x, vel_in.y).length() * MM * 100.0 > 1800.0:
				var kf = fisica.buca(parte)
				if kf != null:
					var spf := Vector2(vel_in.x, vel_in.y).length()
					kf.kick(rad_to_deg(atan2(vel_in.x, -vel_in.y)) if spf > 1e-6 else 0.0, spf)
				return
			# v0.33: lo SCARICO dell'editor non manda l'evento «buca» (`_prova_buca` 694-696 fa solo `_scarica`):
			# la pallina è persa e basta.
			if tipo_b == "scarico":
				var ks = fisica.buca(parte)
				if ks:
					ks.distruggi_pallina()
				var bs = _pallina_di.get(vb)
				if bs:
					_perdi(bs)
				return
			var k = fisica.buca(parte)
			# E10: buca «passaggio»: la pallina viaggia sotto il piano fino a `uscita` (passaggio in d["passaggi"]),
			# non è una buca che tiene e calcia dal suo centro (tavolo_fisico.gd `_prova_buca` 697-698, prima dei
			# ritorni 701).
			if tipo_b == "passaggio":
				_entra_passaggio_vpx(k, vb, info)
				return
			if ritorni.has(str(info.get("id", ""))):
				var bp: Pallina = _pallina_di.get(vb)
				if bp != null:
					_entra_ritorno(bp, ritorni[str(info["id"])], info)
				return
			# «tiene» e «cannone»: l'editor manda «buca» all'ingresso e poi tiene la pallina nel suo tempo
			_segnala("buca", id, pos)
			if k:
				_tenute_vpx[k] = float(info.get("tempo", 1.0))
		"kickback":
			# E10 (19/12/2026): KICKER DI RECUPERO dell'editor (`tavolo_fisico.gd _crea_kickback` 1028-1039). In VPX
			# il kickback non è un pezzo: è un Kicker che lo script calcia (`Kick 0, forza`). Qui lo fa il gioco, con
			# la stessa condizione dell'editor: armato (`kickback_accesi`), pallina che scende (vy > 0), non in tilt.
			if tipo != "entra" or (_script_tavolo != null and not _script_generato):
				return
			var kinfo := _info_di_parte(parte)
			var kk = fisica.buca(parte)
			var armato := bool(kickback_accesi.get(id, true))
			# `_vel_prima_passo`: nel motore C++ l'evento arriva dopo che il kicker ha azzerato la velocità
			var vy := float(vel_in.y)
			if armato and not tilt and vy > 0.0:
				kickback_accesi[id] = false
				_segnala("kickback", id, _vec2(kinfo.get("pos", Vector2.ZERO)))
				# da spento il kicker non deve più prendere la pallina (l'editor fa passare sopra senza niente)
				_kickback_vpx(kinfo, false)
				if kinfo.has("passaggio") and not str(kinfo.get("passaggio", "")) == "":
					_entra_passaggio_vpx(kk, vb, kinfo)
					return
				# `b.metti(pos, Vector2(0, -kickback))`: in VPX il calcio con angolo 0 = verso −Y
				var vel_k := Parametri.f("kickback", 1500.0) / MM * 0.01
				if kk != null:
					kk.kick(0.0, vel_k)
				elif vb != null:
					vb.vel = Vector3(0.0, -vel_k, 0.0)
					vb.locked_in_kicker = false
			elif kk != null and vb != null:
				# pallina che sale (vy <= 0) o kickback non armato ma ancora dentro il kicker: l'editor non la tocca,
				# si rimette in moto con la velocità che aveva entrando
				var sp := Vector2(vel_in.x, vel_in.y).length()
				kk.kick(rad_to_deg(atan2(vel_in.x, -vel_in.y)) if sp > 1e-6 else 0.0, sp)

## E11b: mappe dei pezzi esclusivi di un tavolo DISEGNATO (lame, pallina prigioniera, deviatori). Per i tavoli
## importati non si usa TraduciEditor: tutto resta vuoto e il comportamento e' quello di prima.
func _prepara_pezzi_esclusivi() -> void:
	_lame_vpx.clear()
	_lame_nomi.clear()
	_kicker_captive.clear()
	_prigioni_vpx.clear()
	_palle_captive.clear()
	_ultimo_captive.clear()
	_ultima_torretta_vpx.clear()
	_ultimo_territorio_vpx.clear()
	_magnete_nativo.clear()
	_deviatori_vpx.clear()
	_innesti_vpx.clear()
	_innesti_trig.clear()
	_bersagli_mobili.clear()
	_bersagli_mobili_nomi.clear()
	for info in TraduciEditor.innesti_info(d):
		var iid := str(info.get("id", ""))
		if iid == "":
			continue
		var voce: Dictionary = info.duplicate(true)
		voce["a2b_on"] = false
		voce["b2a_on"] = false
		_innesti_vpx[iid] = voce
		_innesti_trig[str(info.get("trigger", "")).to_lower()] = iid
	for iid in _innesti_vpx:
		var inn: Dictionary = _innesti_vpx[iid]
		if fisica != null:
			fisica.solido(str(inn.get("muro_a2b", "")), false)
			fisica.solido(str(inn.get("muro_b2a", "")), false)
	for v in TraduciEditor.bersagli_mobili_voci(d):
		var mid := str(v.get("id", ""))
		if mid == "":
			continue
		var bnomi: Array = v["nomi"]
		_bersagli_mobili[mid] = {"info": v["info"], "n": int(v["n"]), "nomi": bnomi, "posizioni": v["posizioni"],
			"attivo": 0, "ultimo": -9.0, "pos": _vec2((v["info"] as Dictionary).get("da", Vector2.ZERO)), "via_fino": 0.0}
		for k in bnomi.size():
			_bersagli_mobili_nomi[str(bnomi[k]).to_lower()] = [mid, k]
	for p in TraduciEditor.lame(d):
		var lid := str(p.get("lama", ""))
		var pn := str(p.get("name", ""))
		var lato := str(p.get("lato", "a"))
		if lid == "" or pn == "":
			continue
		if not _lame_vpx.has(lid):
			_lame_vpx[lid] = {}
		_lame_vpx[lid][lato] = pn
		_lame_nomi[pn.to_lower()] = lid
	for p in TraduciEditor.captive(d):
		var pid := str(p.get("captive", ""))
		var cn := str(p.get("name", ""))
		if pid == "" or cn == "":
			continue
		match str(p.get("parte_captive", "")):
			"casa":
				_kicker_captive[cn.to_lower()] = pid
			"bers":
				_prigioni_vpx[cn.to_lower()] = pid
	for dv in d.get("deviatori", []):
		if not dv is Dictionary:
			continue
		var rdv := str(dv.get("rampa", ""))
		if rdv == "":
			continue
		if not _deviatori_vpx.has(rdv):
			_deviatori_vpx[rdv] = []
		(_deviatori_vpx[rdv] as Array).append(dv)
	for rk in _deviatori_vpx:
		for dv in _deviatori_vpx[rk]:
			_deviatori_applica(dv)


## E11b: la pallina del motore VPX e' quella prigioniera? (creata dal kicker tps_prig_<n>_casa). Si marca una volta
## sola e non diventa mai una Pallina di gioco (non conta come pallina, non si perde nello scarico).
func _palla_captive(vb) -> bool:
	if _palle_captive.has(vb):
		return true
	if _kicker_captive.is_empty() or fisica == null:
		return false
	for nome in _kicker_captive:
		var k = fisica.buca(nome)
		if k != null and k.palla_presa == vb:
			_palle_captive[vb] = str(_kicker_captive[nome])
			return true
	return false


func _info_lama(id: String) -> Dictionary:
	for e in d.get("lame", []):
		if e is Dictionary and str(e.get("id", "")) == id:
			return e
	return {}


func _info_captive(id: String) -> Dictionary:
	for e in d.get("captive", []):
		if e is Dictionary and str(e.get("id", "")) == id:
			return e
	return {}


func _info_torretta(id: String) -> Dictionary:
	for e in d.get("torrette", []):
		if e is Dictionary and str(e.get("id", "")) == id:
			return e
	return {}


## E11b: la pallina di gioco ha colpito la lama (Wall con HasHitEvent): come `TavoloFisico._colpo_lama` (1424-1428).
func _colpo_lama_vpx(id: String) -> void:
	var info := _info_lama(id)
	_segnala("lama", id, _vec2(info.get("perno", Vector2.ZERO)))
	if str(info.get("cambia", "colpo")) == "colpo":
		muovi_lama(id, "alterna")


## E11b: muovi_lama col motore VPX: stessa attesa «zona spazzata libera» dell'editor (tavolo_fisico.gd:1441-1448) e
## poi si accende/spegne il Collidable delle due Surface (come uno script VPX: `Muro.Collidable = 0/1`).
func muovi_lama(id: String, verso: String) -> void:
	if fisica == null or not _disegnato:
		super.muovi_lama(id, verso)
		return
	if not _lame_vpx.has(id) or _lame_occupate.has(id):
		return
	var in_b: bool = not bool(lame_in_b.get(id, false)) if verso == "alterna" else verso == "b"
	if in_b == bool(lame_in_b.get(id, false)):
		return
	_lame_occupate[id] = true
	var info := _info_lama(id)
	var perno := _vec2(info.get("perno", Vector2.ZERO))
	var lung := float(info.get("lunghezza", 60.0))
	var pa: Vector2 = perno + Vector2(lung, 0.0).rotated(float(info.get("angolo_a", 0.0)))
	var pb: Vector2 = perno + Vector2(lung, 0.0).rotated(float(info.get("angolo_b", 0.0)))
	var giro := PackedVector2Array([pa, perno, pb, pa])
	for i in 480:
		await get_tree().physics_frame
		if i > 24 and not _pallina_vicino_lama(giro, r_pallina + 4.0, _liv(info)):
			break
	lame_in_b[id] = in_b
	_applica_lama_vpx(id, in_b)
	_lame_occupate.erase(id)
	_segnala("lama_mossa", id, perno)


func _applica_lama_vpx(id: String, in_b: bool) -> void:
	if fisica == null:
		return
	var nomi: Dictionary = _lame_vpx.get(id, {})
	if nomi.has("a"):
		fisica.solido(str(nomi["a"]), not in_b)
	if nomi.has("b"):
		fisica.solido(str(nomi["b"]), in_b)


## Una pallina e' nella zona spazzata dalla lama? (stessa regola di `TavoloFisico._pallina_vicino_a`, con posizione e
## quota vere della pallina VPX).
func _pallina_vicino_lama(linea: PackedVector2Array, dist: float, liv: int) -> bool:
	var q_liv := quota_livello(liv)
	for b in palline:
		if not is_instance_valid(b) or b.nascosta:
			continue
		var vb = _vpx_di.get(b)
		if vb == null:
			continue
		var vbp: Vector3 = vb.pos
		var pq := a_mm(vbp)
		var zmm: float = (vbp.z - vb.radius) * MM
		if absf(zmm - q_liv) > 30.0:
			continue
		for i in range(linea.size() - 1):
			var q := Geometry2D.get_closest_point_to_segment(pq, linea[i], linea[i + 1])
			if q.distance_to(pq) < dist:
				return true
	return false


## E11b: comando a TPS → Sub dello script generato (`<Trigger>_TpsAccendi`/`_TpsSpegni`), come una regola di un tavolo
## VPX che accende/spegne il pezzo.
func _script_campo(id: String, evento: String) -> void:
	if _script_tavolo == null or not _script_generato:
		return
	var nome := str(_campo_vpx.get(id, ""))
	if nome == "":
		return
	_script_tavolo.chiama_evento(nome, evento)


## E11b: accensione di un campo nativo comandata da TPS (regole): oltre a `campi_accesi` (segnali di sempre) si
## comanda il magnete/piatto dello script generato.
func accendi_campo(id: String, acceso: bool) -> void:
	if campi_fermi.has(id):
		return
	var prima := bool(campi_accesi.get(id, not acceso))
	super.accendi_campo(id, acceso)
	if fisica != null and campi_nativi.has(id) and prima != acceso:
		_script_campo(id, "TpsAccendi" if acceso else "TpsSpegni")


## E11b: il MAGNA-SAVE nativo: stessa scelta della pallina dell'editor (tavolo_fisico.gd:2275-2284: nel raggio, vel <
## vel_max_presa) ma la presa e la tenuta le fa cvpmMagnet con GrabCenter (core.vbs); TPS decide quando
## accendere e quando rilasciare (fasi "prendi"/"lascia" di sempre) e alla fine lancia scrivendo la velocita' della
## pallina nel motore, come farebbe lo script di un tavolo VPX (ActiveBall.VelX/VelY).
func attiva_magnete(id: String) -> bool:
	if campi_fermi.has(id):
		_segnala("magnete_vuoto", id, _vec2(campi[id]["pos"]))
		return false
	if fisica == null or not _disegnato or not campi_nativi.has(id) 			or str(campi.get(id, {}).get("tipo", "")) != "magnete":
		return super.attiva_magnete(id)
	var cp: Dictionary = campi[id]
	var c := _vec2(cp["pos"])
	for b in _campo_corpi():
		if _campo_muovibile(b, cp) and _campo_pos(b).distance_to(c) < float(cp["raggio"]) \
				and _campo_vel(b).length() < float(cp.get("vel_max_presa", 900.0)):
			_magnete_nativo[id] = ["prendi", float(cp.get("tempo_presa", 1.5)), b]
			_script_campo(id, "TpsAccendi")
			_segnala("magnete_presa", id, c)
			return true
	_segnala("magnete_vuoto", id, c)
	return false


## E11b: fasi del magna-save nativo. Mentre e' acceso cvpmMagnet (GrabCenter) tiene la pallina al centro; scaduti
## tempo_presa e tempo_rilascio si spegne e si da' alla pallina la velocita' di lancio (lancio_dir * lancio_vel).
func _magnete_nativo_passo(delta: float) -> void:
	if _magnete_nativo.is_empty():
		return
	for id in _magnete_nativo.keys():
		var st: Array = _magnete_nativo[id]
		var cp: Dictionary = campi.get(id, {})
		var b = st[2]
		if tilt or not is_instance_valid(b) or not _vpx_di.has(b):
			_script_campo(id, "TpsSpegni")
			_magnete_nativo.erase(id)
			continue
		var vb = _vpx_di[b]
		if fisica == null or not fisica.palline.has(vb):
			_script_campo(id, "TpsSpegni")
			_magnete_nativo.erase(id)
			continue
		st[1] = float(st[1]) - delta
		if str(st[0]) == "prendi" and float(st[1]) <= 0.0:
			st[0] = "lascia"
			st[1] = float(cp.get("tempo_rilascio", 0.5))
		elif str(st[0]) == "lascia" and float(st[1]) <= 0.0:
			_script_campo(id, "TpsSpegni")
			_magnete_nativo.erase(id)
			var dir := _vec2(cp.get("lancio_dir", Vector2(0, -1))).normalized()
			if dir == Vector2.ZERO:
				dir = Vector2(0, -1)
			_campo_spingi(b, dir * float(cp.get("lancio_vel", 900.0)))
			_segnala("magnete_lancio", id, _vec2(cp.get("pos", Vector2.ZERO)))


## E11b: deviatori a fine rampa. Come un autore VPX: si tiene accesa SOLO la rampa del ramo scelto
## (`Ramp.Collidable`), l'altra spenta; si commuta quando la pallina completa la rampa (Trigger di fine rampa, E9).
func _nome_vpx_rampa(id_rampa: String) -> String:
	for e in d.get("rampe", []):
		if e is Dictionary and str(e.get("id", "")) == id_rampa:
			return nome_vpx(e)
	return id_rampa


func _deviatori_applica(dv: Dictionary) -> void:
	if fisica == null:
		return
	var id_dv := str(dv.get("id", ""))
	var aperto := bool(deviatori.get(id_dv, bool(dv.get("aperto", false))))
	var scelto := str(dv.get("aperto_verso", "")) if aperto else str(dv.get("chiuso_verso", ""))
	var altro := str(dv.get("chiuso_verso", "")) if aperto else str(dv.get("aperto_verso", ""))
	if scelto == "":
		return
	var ns := _nome_vpx_rampa(scelto)
	if ns != "":
		fisica.solido(ns, true)
	if altro != "" and altro != scelto:
		var na := _nome_vpx_rampa(altro)
		if na != "":
			fisica.solido(na, false)


func _deviatori_su_rampa(rampa: String) -> void:
	if fisica == null or not _deviatori_vpx.has(rampa):
		return
	for dv in _deviatori_vpx[rampa]:
		# come `TavoloFisico.prossimo_binario` (1275-1282): la pallina che arriva prende il ramo scelto ADESSO, poi
		# l'alternanza vale per la prossima. Il Collidable si commuta quando la pallina ha lasciato la giunzione.
		_deviatori_applica(dv)
		var id := str(dv.get("id", ""))
		if id != "" and bool(dv.get("alterna", true)) and deviatori.has(id):
			var nuovo := not bool(deviatori[id])
			if bool(deviatori[id]) != nuovo:
				deviatori[id] = nuovo
				_segnala("deviatore", id, Vector2.ZERO)
			_dev_pendenti[id] = dv


func _punto_fine_rampa_mm(id_rampa: String) -> Vector2:
	for e in d.get("rampe", []):
		if e is Dictionary and str(e.get("id", "")) == id_rampa:
			var pts = e.get("punti_gioco", null)
			if not pts is Array or (pts as Array).is_empty():
				pts = e.get("punti", [])
			if pts is Array and not (pts as Array).is_empty():
				var q = pts[pts.size() - 1]
				if q is Vector3:
					return Vector2(q.x, q.y)
	return Vector2(-9999.0, -9999.0)


func _deviatori_passo() -> void:
	if _dev_pendenti.is_empty():
		return
	for id in _dev_pendenti.keys():
		var dv: Dictionary = _dev_pendenti[id]
		var punto := _punto_fine_rampa_mm(str(dv.get("rampa", "")))
		var libero := true
		for b in palline:
			if not is_instance_valid(b) or b.nascosta:
				continue
			var vb = _vpx_di.get(b)
			if vb == null:
				continue
			if a_mm(vb.pos).distance_to(punto) < r_pallina + 25.0:
				libero = false
				break
		if libero:
			_deviatori_applica(dv)
			_dev_pendenti.erase(id)


## E11d: la pallina ha attraversato l'incrocio di un innesto (Trigger d'incrocio): stessa logica di
## `TavoloFisico._su_innesto` (1256-1271). `deviatori[id]` dice se il passaggio CAMBIA strada; per «alterna» si
## commuta a ogni passaggio (con l'evento «deviatore» di `imposta_deviatore`), ma il passaggio in corso usa il valore
## di prima; «sempre»/«mai» non toccano lo stato; «comandato» ubbidisce a `imposta_deviatore`.
func _innesto_passaggio(id: String) -> void:
	if not _innesti_vpx.has(id):
		return
	var inn: Dictionary = _innesti_vpx[id]
	var cambia := bool(deviatori.get(id, false))
	match str(inn.get("devia", "alterna")):
		"sempre":
			cambia = true
		"mai":
			cambia = false
		"alterna":
			imposta_deviatore(id, not cambia)
		# "comandato": resta lo stato messo da imposta_deviatore (missioni)
	if cambia:
		_segnala("incrocio", id, _vec2(inn.get("x", Vector2.ZERO)))


## E11d: i due muri-deviatori di un innesto: acceso quello del senso d'arrivo che deve CAMBIARE strada, spento l'altro.
## Chiama `fisica.solido` (Collidable delle Surface, come le lame) solo quando lo stato cambia davvero.
func _innesto_muri(id: String, a2b: bool, b2a: bool) -> void:
	if fisica == null or not _innesti_vpx.has(id):
		return
	var inn: Dictionary = _innesti_vpx[id]
	if bool(inn.get("a2b_on", false)) != a2b:
		inn["a2b_on"] = a2b
		fisica.solido(str(inn.get("muro_a2b", "")), a2b)
	if bool(inn.get("b2a_on", false)) != b2a:
		inn["b2a_on"] = b2a
		fisica.solido(str(inn.get("muro_b2a", "")), b2a)


## E11d: passo degli innesti. Come un autore VPX: il muro-deviatore giusto si accende quando una pallina ARRIVA
## lungo la sua rampa (prima del punto d'incrocio, dentro il corridoio, in avanti) e il deviatore vuole cambiare
## strada (devia/stato come `_su_innesto`); resta acceso finché la pallina è nella «zona d'incrocio» e poi si spegne.
## Il Collidable NON cambia mai mentre una pallina è nella zona (stessa attesa «zona libera» dei deviatori e delle lame:
## una pallina a 40-50 mm dal punto d'incrocio può ancora toccare i muri). Se due palline arrivano insieme da due
## rampe diverse e vogliono cambiare, si accende il muro della più vicina (una pallina per volta, come un diverter
## fisico in VPX); l'altra passa dritta.
func _innesti_passo() -> void:
	if _innesti_vpx.is_empty() or fisica == null:
		return
	for id in _innesti_vpx:
		var inn: Dictionary = _innesti_vpx[id]
		var x: Vector2 = _vec2(inn.get("x", Vector2.ZERO))
		var raggio_zona := float(inn.get("raggio_zona", 45.0))
		var occupata := false
		for vb in fisica.palline:
			if vb.locked_in_kicker:
				continue
			if a_mm(vb.pos).distance_to(x) < raggio_zona:
				occupata = true
				break
		if occupata:
			continue
		var ta: Vector2 = _vec2(inn.get("ta", Vector2.ZERO))
		var tb: Vector2 = _vec2(inn.get("tb", Vector2.ZERO))
		var pa: Vector2 = ta.orthogonal()
		var pb: Vector2 = tb.orthogonal()
		var ma := float(inn.get("mezzo_a", 19.0)) + r_pallina
		var mb := float(inn.get("mezzo_b", 19.0)) + r_pallina
		# G5 (20/12/2026): DUE PALLINE INSIEME. Il muro a specchio di un senso di arrivo sta in mezzo all'incrocio:
		# se mentre è acceso arriva anche una pallina dall'altra rampa, quella sbatte sul muro (misurato: torna
		# indietro). Quindi il muro si accende solo se, per tutto il tempo in cui la pallina scelta attraversa la
		# zona, nessun'altra pallina in arrivo sarà ancora dentro la portata del muro (`raggio_zona + raggio`).
		# Se due arrivano insieme, nessuna delle due devia: passano dritte. Una pallina sola: come E11d.
		var arrivi: Array = []            # [{"vb", "lato": "a"/"b", "dist" (mm), "vel" (mm/ms)}]
		for vb in fisica.palline:
			if vb.locked_in_kicker:
				continue
			var vel := Vector2(vb.vel.x, vb.vel.y)
			if vel.length() < 1.0e-6:
				continue
			var dire := vel.normalized()
			var rel := a_mm(vb.pos) - x
			var dot_a := dire.dot(ta)
			var dot_b := dire.dot(tb)
			var vmm := vel.length() * MM / 10.0
			if dot_a > 0.0 and (dot_b <= 0.0 or dot_a >= dot_b):
				var sa := rel.dot(ta)
				if sa < 0.0 and absf(rel.dot(pa)) < ma:
					arrivi.append({"vb": vb, "lato": "a", "dist": -sa, "vel": vmm})
			elif dot_b > 0.0:
				var sb := rel.dot(tb)
				if sb < 0.0 and absf(rel.dot(pb)) < mb:
					arrivi.append({"vb": vb, "lato": "b", "dist": -sb, "vel": vmm})
		var scelta_a = null
		var scelta_b = null
		for e in arrivi:
			if str(e["lato"]) == "a" and (scelta_a == null or float(e["dist"]) < float(scelta_a["dist"])):
				scelta_a = e
			elif str(e["lato"]) == "b" and (scelta_b == null or float(e["dist"]) < float(scelta_b["dist"])):
				scelta_b = e
		var devia := str(inn.get("devia", "alterna"))
		var stato := bool(deviatori.get(id, false))
		var cambia := false
		match devia:
			"sempre":
				cambia = true
			"mai":
				cambia = false
			"alterna", "comandato":
				cambia = stato
		var vuole_a := cambia and scelta_a != null and (scelta_b == null or float(scelta_a["dist"]) <= float(scelta_b["dist"]))
		var vuole_b := cambia and scelta_b != null and (scelta_a == null or float(scelta_b["dist"]) < float(scelta_a["dist"]))
		if vuole_a and _conflitto_innesto(scelta_a, arrivi, raggio_zona):
			vuole_a = false
		if vuole_b and _conflitto_innesto(scelta_b, arrivi, raggio_zona):
			vuole_b = false
		_innesto_muri(id, vuole_a, vuole_b)


## G5: la pallina scelta per deviare passerebbe il muro mentre un'altra pallina in arrivo è ancora abbastanza vicina
## da toccarlo (`raggio_zona + raggio pallina`)? Allora il muro non si accende (nessuna delle due devia).
func _conflitto_innesto(scelta, arrivi: Array, raggio_zona: float) -> bool:
	if scelta == null:
		return true
	var v_c := maxf(float(scelta["vel"]), 0.01)
	var t_c := float(scelta["dist"]) / v_c          # ms a raggiungere l'incrocio
	for e in arrivi:
		if e == scelta:
			continue
		var v_o := maxf(float(e["vel"]), 0.01)
		# dove sarà l'altra pallina (in arrivo anche lei lungo la sua rampa) quando la scelta è all'incrocio
		if float(e["dist"]) - v_o * t_c < raggio_zona + 2.0 * r_pallina:
			return true
	return false


## E11b fase 3 (19/12/2026): BANCA DEI BERSAGLI MOBILI. Stessa formula dell'editor (`tavolo_fisico.gd` 1903-1906):
## fase = 0,5 − 0,5·cos(2π·t/periodo), posizione = lerp(da, a, fase). Il disegno del bersaglio mobile resta quello di
## sempre (si sposta `mobili[id]` come fa TavoloFisico). La FISICA è la banca di HitTarget di TraduciEditor.bersagli_mobili:
## l'indice k = round(fase·(N−1)) sceglie quale `<id>@k` sta in piedi (IsDropped = falso); si commuta SOLO quando la
## pallina non è sulla strada (stessa regola di TavoloFisico._ritorno_mobili 1762-1775: nessuna pallina a meno di 30 mm
## dal segmento da→a) e SOLO se l'indice è cambiato. `sparisce` (TavoloFisico._contatto_mobile 1731-1736): colpito,
## tutti i bersagli della banca vanno giù per i secondi chiesti e si riaccende quello giusto quando la strada è libera.
func _bersagli_mobili_passo() -> void:
	if _bersagli_mobili.is_empty() or fisica == null:
		return
	for mid in _bersagli_mobili:
		var st: Dictionary = _bersagli_mobili[mid]
		var info: Dictionary = st["info"]
		var da: Vector2 = _vec2(info.get("da", Vector2.ZERO))
		var a: Vector2 = _vec2(info.get("a", da))
		var periodo := maxf(float(info.get("periodo", 2.0)), 0.001)
		var fase := 0.5 - 0.5 * cos(TAU * t_gioco / periodo)
		var pos := da.lerp(a, fase)
		st["pos"] = pos
		if mobili.has(mid) and is_instance_valid(mobili[mid]):
			(mobili[mid] as Node2D).position = pos
		var n := int(st["n"])
		var idx := clampi(int(round(fase * float(n - 1))), 0, n - 1)
		if mobili_via.has(mid):
			if t_gioco < float(st["via_fino"]) or not _bersaglio_mobile_libero(da, a):
				continue
			mobili_via.erase(mid)
			st["via_fino"] = 0.0
			_bersaglio_banca(mid, idx)
		elif idx != int(st["attivo"]) and _bersaglio_mobile_libero(da, a):
			_bersaglio_banca(mid, idx)


## La strada del bersaglio mobile è libera? (nessuna pallina a meno di 30 mm dal segmento da→a, come _ritorno_mobili)
func _bersaglio_mobile_libero(da: Vector2, a: Vector2) -> bool:
	for vb in fisica.palline:
		var p := a_mm(vb.pos)
		if Geometry2D.get_closest_point_to_segment(p, da, a).distance_to(p) < 30.0:
			return false
	return true


## Accende il bersaglio `<id>@idx` della banca e spegne quello che era in piedi (idx < 0: tutti giù).
func _bersaglio_banca(mid: String, idx: int) -> void:
	var st: Dictionary = _bersagli_mobili[mid]
	var vecchio := int(st.get("attivo", -1))
	var nomi: Array = st["nomi"]
	if vecchio >= 0 and vecchio != idx and vecchio < nomi.size():
		var pv = fisica.bersaglio(str(nomi[vecchio]))
		if pv != null:
			pv.imposta_giu(true)
	if idx >= 0 and idx < nomi.size():
		var pn = fisica.bersaglio(str(nomi[idx]))
		if pn != null:
			pn.imposta_giu(false)
	st["attivo"] = idx


## Colpo su un bersaglio della banca (evento «colpito» di `<id>@k`): diventa l'evento «bersaglio:<id>» dell'editor.
## Stesse regole di TavoloFisico._contatto_mobile (1721-1736): conta solo la faccia davanti salvo `due_facce` (normale
## (0,1) ruotata di `angolo`, pallina davanti se il prodotto scalare > 0), massimo un evento ogni 0,3 s, e con
## `sparisce` > 0 la banca va giù per quel tempo.
func _evento_bersaglio_mobile(mid: String, vb) -> void:
	if not _bersagli_mobili.has(mid):
		return
	var st: Dictionary = _bersagli_mobili[mid]
	var info: Dictionary = st["info"]
	var pos: Vector2 = st.get("pos", _vec2(info.get("da", Vector2.ZERO)))
	if vb != null and not bool(info.get("due_facce", false)):
		var n := Vector2(0.0, 1.0).rotated(float(info.get("angolo", 0.0)))
		if (a_mm(vb.pos) - pos).dot(n) <= 0.0:
			return
	if t_gioco - float(st.get("ultimo", -9.0)) < 0.3:
		return
	st["ultimo"] = t_gioco
	_segnala("bersaglio", mid, pos)
	var sparisce := float(info.get("sparisce", 0.0))
	if sparisce > 0.0:
		st["via_fino"] = t_gioco + sparisce
		mobili_via[mid] = t_gioco + sparisce
		_bersaglio_banca(mid, -1)


## Le regole che comandano un deviatore (`imposta_deviatore`): oltre a `deviatori` si commuta il Collidable nel motore.
func imposta_deviatore(id: String, aperto: bool) -> void:
	var prima := bool(deviatori.get(id, not aperto))
	super.imposta_deviatore(id, aperto)
	if fisica != null and _disegnato and prima != aperto:
		for rdv in _deviatori_vpx:
			for dv in _deviatori_vpx[rdv]:
				if str(dv.get("id", "")) == id:
					_deviatori_applica(dv)


## Rialza i bersagli abbattuti di un gruppo (regole): nel motore VPX come IsDropped = False dello script
## 29/11 (punto C): un pezzo dello script abbassato (IsDropped) perde le sue collisioni come in VPX; Visible non le cambia
func mostra_pezzo(nome: String, v: bool) -> void:
	super.mostra_pezzo(nome, v)
	if fisica == null:
		return
	for e in d.get("pezzi_script", []):
		if str(e.get("nome", "")).to_lower() == nome.to_lower() and "IsDropped" in e.get("proprieta", []):
			fisica.solido(str(e["nome"]), v)

func rialza(gruppo: String) -> void:
	super.rialza(gruppo)
	if fisica == null:
		return
	for bz in d.get("bersagli", []):
		if str(bz.get("gruppo", "")) == gruppo:
			var t = fisica.bersaglio(nome_vpx(bz))
			if t:
				t.imposta_giu(false)
			bersagli_giu[str(bz.get("id", ""))] = false
