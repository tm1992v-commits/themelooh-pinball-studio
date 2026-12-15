# SPDX-License-Identifier: GPL-3.0-or-later
## PARTITA GUIDATA (R14D, 10/12/2026): una partita automatica che NON tira a caso. A ogni passo chiede alle REGOLE DEL
## TAVOLO qual è il pezzo che fa avanzare la partita adesso, lo colpisce, e scrive nel copione cosa è successo. Alla fine
## dice se i traguardi chiesti sono arrivati (missioni, blocchi, multiball, jackpot, battaglie, wizard, pallina extra).
##
## Da dove viene la scelta del tiro (tutto dalla descrizione del tavolo, nessun nome di tavolo o di pezzo scritto qui:
## D-029, vale per ogni tavolo importato da VPX o disegnato nell'editor):
##   1) BLOCCO/MULTIBALL (`desc["regole_vpx"]["multiball"]`): se la luce del blocco è ACCESA (il gioco la accende al
##      completamento di un banco) e il contatore dei blocchi non è alla soglia, il tiro è la buca del blocco;
##   2) BATTAGLIE (`desc["modalita_tavolo"]`, giocate da motore/modalita_battaglie.gd): battaglia pronta → il pezzo
##      d'avvio; battaglia in corso → un suo pezzo la cui luce obiettivo è ancora accesa (o un qualsiasi suo pezzo se la
##      battaglia conta i colpi);
##   3) JACKPOT (`regole_vpx.multiball.jackpot`): un premio vale solo se la sua luce lampeggia (stato 2): si colpisce
##      proprio il pezzo di quel premio;
##   4) MISSIONI A MATTONCINI (`desc["missioni"]`): la missione in corso dice da sé i pezzi che le servono
##      (`Mattoncini.chiede_pezzo`), la missione «pronta» dice il tiro d'avvio, e mentre nessuna missione è in corso si
##      mira a quella che sta per partire (il mattoncino tiene gli eventi in attesa 2 s apposta);
##   5) niente di tutto questo → un bumper o un bersaglio qualsiasi, per tenere la partita viva.
##
## Due modi di colpire (`--modo=`):
##   eventi  (predefinito) manda direttamente l'evento di colpo del pezzo, lo stesso che il motore manda quando la
##           pallina lo tocca (`TavoloFisico._segnala`): prova la CATENA DELLE REGOLE in modo deterministico e veloce.
##           La pallina resta sulla molla: la fisica del colpo non serve, e così non si perde mai una pallina (che
##           azzererebbe missione e blocco a metà catena).
##   pallina mette una pallina VERA davanti al pezzo con una velocità diretta verso di lui (teletrasporto dichiarato
##           nel copione, una riga TELETRASPORTO per ogni tentativo) e lascia fare alla fisica del motore (VPX o
##           editor): prova regole + fisica del colpo. Se la pallina non arriva al pezzo (muro in mezzo, rampa non
##           importata, buca che non la prende) lo scrive: è un'informazione utile, non un errore dello strumento.
##
## Uso:
##   godot --headless --fixed-fps 60 --path . res://tools/partita_guidata.tscn -- --tavolo_file=FILE.tavolo
##         [--modo=eventi|pallina] [--traguardi=multiball,jackpot,battaglia,wizard,missioni,blocchi,extra]
##         [--seme=N] [--tempo=SECONDI] [--passi=N] [--vel=MM/S] [--aiuto]
##   --tavolo_file  il tavolo da giocare (.tavolo dell'editor; si legge soltanto, nessuna copia, nessuna scrittura)
##   --modo         eventi (default) o pallina (vedi sopra)
##   --traguardi    traguardi OBBLIGATORI: se uno non arriva entro il tempo lo strumento esce con 1
##   --seme         seme dei numeri casuali (scelta delle battaglie, dispersione dei colpi del motore VPX): due giri con
##                  lo stesso seme danno lo stesso copione (in --modo=eventi; vedi il manuale in tools/prova_tutto.sh)
##   --tempo        secondi di GIOCO a disposizione (default 300 in eventi, 200 in pallina)
##   --passi        colpi al massimo (default 400 in eventi, 80 in pallina)
##   --vel          velocità della pallina in --modo=pallina, in mm/s (default 700)
## Codici di uscita: 0 traguardi chiesti raggiunti (o nessun traguardo chiesto) · 1 un traguardo chiesto non è arrivato ·
##                   2 uso sbagliato (argomenti, tavolo non leggibile). Un tavolo SENZA regole esce 0 e lo dice.
extends Node

## I pezzi del tavolo che mandano eventi alle regole: elenco della descrizione → nome dell'evento.
const TIPI_PEZZI := {
	"bumper": "bumper", "bersagli": "bersaglio", "bersagli_mobili": "bersaglio_mobile", "fionde": "fionda",
	"elastici": "elastico", "spinner": "spinner", "cancelli": "cancello", "buche": "buca", "captive": "captive",
	"prigioni": "prigione", "lame": "lama", "torrette": "torretta", "torretta": "torretta", "rampe": "rampa",
	"sensori": "sensore",
}
## Le direzioni con cui si prova a mettere la pallina davanti a un pezzo (--modo=pallina), in ordine FISSO: stessa
## sequenza = stesso copione. La prima è «da sotto» (il tavolo si guarda dall'alto: -y è verso l'alto).
const DIREZIONI := [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0),
	Vector2(0.7071, -0.7071), Vector2(-0.7071, -0.7071), Vector2(0.7071, 0.7071), Vector2(-0.7071, 0.7071)]
## Colpi al massimo per modo e secondi di gioco a disposizione (si cambiano con --passi e --tempo).
const PASSI_EVENTI := 400
const PASSI_PALLINA := 80
const TEMPO_EVENTI := 300.0
const TEMPO_PALLINA := 200.0
const ATTESA_FISICA := 1.4           # secondi di gioco per tentativo in --modo=pallina
const ATTESA_DOPO_COLPO := 0.8       # secondi di gioco che si lasciano passare dopo un colpo (ritardi, timer, luci)

var _file := ""
var desc := {}
var main: Node
var regole: RegoleBase
var tavolo: TavoloFisico
var modo := "eventi"
var seme := 2112
var tempo_max := 0.0
var passi_max := 0
var vel_colpo := 700.0
var traguardi: Array = []
var _indice := {}                    # id del pezzo -> {"tipo": evento, "d": voce della descrizione}
var _falliti := {}                   # "id|evento" -> motivo (in --modo=pallina: la pallina non ci arriva)
var _noti := {}                      # righe già dette (non si ripetono a ogni passo)
var _contati := {}                   # id del pezzo -> quanti eventi suoi sono arrivati
var _ultimi: Array = []              # gli ultimi eventi del tavolo (per la riga «cosa è successo»)
var _messaggi: Array = []            # messaggi apparsi durante l'ultimo passo
var _effetti: Array = []             # effetti (musiche, lampi) dell'ultimo passo
var _passo := 0
var _teleportati := 0
## R14F (12/12/2026): acceso dal gioco (`--partita_guidata`): il gioco è già avviato e si usano le sue regole/tavolo.
var _dal_gioco := false
var _famiglia := ""                 # l'ultima famiglia di regole scelta (equità: vedi _scegli)
var _streak := 0                     # quante volte di fila

# conti della partita (osservati dallo stato del gioco, non dedotti: vedi _poll)
var _st := {
	"multiball": false, "multiball_palline": 0, "multiball_volte": 0, "multiball_t": 0.0,
	"jackpot": 0, "super": 0, "jackpot_fatto": 0,
	"battaglie_iniziate": 0, "battaglie_vinte": 0, "wizard": 0,
	"missioni_completate": 0, "missioni_nomi": [], "missioni_per_id": {},
	"blocchi": 0, "blocchi_max": 0, "mb_dal_blocco": false,
}
var _attiva_prima := 0

func _ready() -> void:
	# R14F (12/12/2026): acceso dal GIOCO (`--partita_guidata`, motore/main.gd): la partita è già in piedi, si usano le
	# sue regole e il suo tavolo invece di costruirne un altro. Stesso codice, nessuna copia: si accende SOLO con
	# l'argomento (riga di comando o user://argomenti.txt nel gioco esportato), altrimenti il gioco non cambia.
	await get_tree().process_frame
	var padre := get_parent()
	_dal_gioco = padre != null and padre is Node and "regole" in padre and "tavolo" in padre \
		and padre.get("regole") != null and padre.get("tavolo") != null
	if Parametri.argomenti.has("aiuto") or Parametri.argomenti.has("help"):
		_aiuto()
		get_tree().quit(0)
		return
	if _dal_gioco:
		main = padre
		_file = "gioco già avviato (tavolo «%s»)" % str(padre.desc.get("nome", "?")) if padre.get("desc") is Dictionary else "gioco già avviato"
	else:
		_file = Parametri.arg("tavolo_file")
		if _file == "":
			print("PARTITA GUIDATA: serve --tavolo_file=FILE.tavolo (usa --aiuto per il manuale)")
			get_tree().quit(2)
			return
		if not FileAccess.file_exists(_file):
			print("PARTITA GUIDATA: tavolo non trovato: %s" % _file)
			get_tree().quit(2)
			return
	modo = Parametri.arg("modo") if Parametri.arg("modo") != "" else "eventi"
	# R14F: dal gioco l'argomento può portare anche il modo (`--partita_guidata=pallina`)
	if Parametri.arg("partita_guidata") in ["eventi", "pallina"]:
		modo = Parametri.arg("partita_guidata")
	if not modo in ["eventi", "pallina"]:
		print("PARTITA GUIDATA: --modo=%s non esiste (eventi | pallina)" % modo)
		get_tree().quit(2)
		return
	seme = int(Parametri.arg("seme")) if Parametri.arg("seme") != "" else 2112
	passi_max = int(Parametri.arg("passi")) if Parametri.arg("passi") != "" else (PASSI_EVENTI if modo == "eventi" else PASSI_PALLINA)
	tempo_max = float(Parametri.arg("tempo")) if Parametri.arg("tempo") != "" else (TEMPO_EVENTI if modo == "eventi" else TEMPO_PALLINA)
	vel_colpo = float(Parametri.arg("vel")) if Parametri.arg("vel") != "" else 700.0
	for t in Parametri.arg("traguardi").split(",", false):
		var nome := t.strip_edges().to_lower()
		if not nome in ["multiball", "jackpot", "battaglia", "wizard", "missioni", "blocchi", "extra"]:
			print("PARTITA GUIDATA: traguardo «%s» non esiste (multiball, jackpot, battaglia, wizard, missioni, blocchi, extra)" % nome)
			get_tree().quit(2)
			return
		if not nome in traguardi:
			traguardi.append(nome)
	seed(seme)
	if _dal_gioco:
		desc = main.get("desc") if main.get("desc") is Dictionary else {}
	else:
		desc = FileTavolo.leggi(_file)
	if desc.is_empty():
		print("PARTITA GUIDATA: il file del tavolo non si legge: %s" % _file)
		get_tree().quit(2)
		return
	_indice_pezzi()
	_intestazione()
	var reg := _regole_presenti()
	if not reg["c_e"]:
		print("PARTITA GUIDATA: TAVOLO SENZA REGOLE — in questo tavolo non ci sono missioni a mattoncini, multiball/blocco/")
		print("  jackpot, battaglie, banchi, punti dei pezzi, bonus, timer o meccanismi letti dal tavolo: non c'è una")
		print("  catena di regole da provare. Niente da fare, nessun errore (codice 0).")
		if not traguardi.is_empty():
			print("  (traguardi chiesti: %s — non si possono raggiungere su un tavolo senza regole)" % ", ".join(traguardi))
		print("PARTITA GUIDATA: nessuna regola da provare (codice 0)")
		get_tree().quit(0)
		return
	if not await _partita():
		get_tree().quit(2)
		return
	await _giro()
	var esito := _riepilogo()
	get_tree().quit(esito)

# ================================================================ lettura della descrizione
func _indice_pezzi() -> void:
	_indice = {}
	for k in TIPI_PEZZI:
		for e in (desc.get(k, []) if desc.get(k) is Array else []):
			if e is Dictionary and str(e.get("id", "")) != "":
				var id := str(e["id"])
				if not _indice.has(id):
					_indice[id] = {"tipo": str(TIPI_PEZZI[k]), "d": e}
	# le luci degli inserti (servono a dire lo stato di una luce della regola)
	for k in ["inserti", "luci_grandi"]:
		for e in (desc.get(k, []) if desc.get(k) is Array else []):
			if e is Dictionary and str(e.get("id", "")) != "":
				var id := str(e["id"])
				if not _indice.has(id):
					_indice[id] = {"tipo": "luce", "d": e}

## Che cosa porta il tavolo: missioni, multiball/blocco, battaglie, banchi, punti, bonus, timer, meccanismi.
func _regole_presenti() -> Dictionary:
	var rv: Dictionary = desc.get("regole_vpx", {}) if desc.get("regole_vpx") is Dictionary else {}
	var mb: Dictionary = rv.get("multiball", {}) if rv.get("multiball") is Dictionary else {}
	var md: Dictionary = desc.get("modalita_tavolo", {}) if desc.get("modalita_tavolo") is Dictionary else {}
	var out := {
		"missioni": (desc.get("missioni", []) as Array).size() if desc.get("missioni") is Array else 0,
		"banchi": (desc.get("banchi_tavolo", []) as Array).size() if desc.get("banchi_tavolo") is Array else 0,
		"multiball": 1 if not mb.is_empty() else 0,
		"battaglie": (md.get("battaglie", []) as Array).size() if md.get("battaglie") is Array else 0,
		"punti": (desc.get("punti_pezzi", []) as Array).size() if desc.get("punti_pezzi") is Array else 0,
		"bonus": (desc.get("bonus_tavolo", []) as Array).size() if desc.get("bonus_tavolo") is Array else 0,
		"timer": (desc.get("timer_script", []) as Array).size() if desc.get("timer_script") is Array else 0,
		"meccanismi": (desc.get("meccanismi_script", []) as Array).size() if desc.get("meccanismi_script") is Array else 0,
	}
	out["c_e"] = int(out["missioni"]) + int(out["banchi"]) + int(out["multiball"]) + int(out["battaglie"]) + int(out["punti"]) \
		+ int(out["bonus"]) + int(out["timer"]) + int(out["meccanismi"]) > 0
	return out

func _intestazione() -> void:
	var rv: Dictionary = desc.get("regole_vpx", {}) if desc.get("regole_vpx") is Dictionary else {}
	var mb: Dictionary = rv.get("multiball", {}) if rv.get("multiball") is Dictionary else {}
	var md: Dictionary = desc.get("modalita_tavolo", {}) if desc.get("modalita_tavolo") is Dictionary else {}
	print("================================================================")
	print("PARTITA GUIDATA — tavolo: %s" % _file)
	print("  tavolo «%s» · motore %s · modo %s · seme %d · tempo %ds · passi %d" % [
		str(desc.get("titolo", desc.get("nome", "?"))), ("VPX" if str(desc.get("motore_fisico", "")) == "vpx" else "editor"),
		modo, seme, int(tempo_max), passi_max])
	print("  traguardi chiesti: %s" % (", ".join(traguardi) if not traguardi.is_empty() else "(nessuno: è un giro di prova)"))
	# le regole lette dal tavolo: è da qui che lo strumento sceglie i tiri
	var mis: Array = desc.get("missioni", []) if desc.get("missioni") is Array else []
	if not mis.is_empty():
		print("  REGOLE lette: %d missioni a mattoncini (%s)" % [mis.size(),
			", ".join(mis.slice(0, 6).map(func(m): return str(m.get("nome", "")) if m is Dictionary else "?"))])
	if not mb.is_empty():
		var bl: Dictionary = mb.get("blocco", {}) if mb.get("blocco") is Dictionary else {}
		var av: Dictionary = mb.get("avvio", {}) if mb.get("avvio") is Dictionary else {}
		var jp: Dictionary = mb.get("jackpot", {}) if mb.get("jackpot") is Dictionary else {}
		if not bl.is_empty():
			print("  REGOLE lette: BLOCCO %d palline su «%s», luce «%s», contatore «%s», multiball dopo %d ms con %d palline" % [
				int(bl.get("soglia", 0)), str(bl.get("sub", "")), str(bl.get("luce", "")), str(bl.get("contatore", "")),
				int(bl.get("ritardo_ms", 0)), int(av.get("palline", bl.get("palline", 0)))])
		if not jp.is_empty():
			print("  REGOLE lette: JACKPOT %d da %s, %d premi con una luce, super jackpot ×%d" % [int(jp.get("valore", 0)),
				str(jp.get("premio_sub", "")), (jp.get("premi", []) as Array).size(),
				int((jp.get("super", {}) as Dictionary).get("fattore", 1) if jp.get("super") is Dictionary else 1)])
	var bt: Array = md.get("battaglie", []) if md.get("battaglie") is Array else []
	if not bt.is_empty():
		print("  REGOLE lette: %d battaglie (%d normali) + %d wizard (dopo %s vinte), si avviano da %s" % [
			bt.size(), int(md.get("battaglie_normali", 0)), (md.get("wizard", []) as Array).size(),
			", ".join((md.get("wizard", []) as Array).map(func(w): return str(w.get("dopo_vittorie", "")))),
			", ".join((md.get("avvio", {}) as Dictionary).get("pezzi", []).map(func(p): return "%s/%s" % [str(p.get("id", "")), str(p.get("evento", ""))]))])
	print("================================================================")

# ================================================================ la partita
func _partita() -> bool:
	if not _dal_gioco:
		# main.gd legge il tavolo da --tavolo_file: si costruisce il GIOCO VERO (regole, luci, musiche, suoni del tavolo)
		Parametri.argomenti["tavolo_file"] = _file
		main = load("res://addons/themelooh_pinball_studio/scenes/main.tscn").instantiate()
		add_child(main)
		await get_tree().process_frame
		await get_tree().process_frame
	if main.get("regole") == null or main.get("tavolo") == null:
		print("PARTITA GUIDATA: il gioco non si è avviato (regole o tavolo mancanti)")
		return false
	regole = main.regole
	tavolo = main.tavolo
	tavolo.autoplay = false
	regole.salva_record = false
	regole.messaggio.connect(_su_messaggio)
	regole.effetto.connect(_su_effetto)
	tavolo.evento.connect(_su_evento)
	var mm = regole.get("missioni")
	if mm != null and not mm.completata.is_connected(_su_missione_completata):
		mm.completata.connect(_su_missione_completata)
	regole.nuova_partita()
	if modo == "eventi":
		# la pallina in gioco: resta sulla molla (l'auto-lancio è spento). Dichiarato nel copione: in questo modo non si
		# perde mai una pallina e la catena delle regole si prova per intero (una pallina persa azzera missione e blocco).
		for i in 120:
			await get_tree().physics_frame
			if tavolo.pallina_in_corsia != null:
				break
		if tavolo.pallina_in_corsia == null:
			print("PARTITA GUIDATA: nessuna pallina sulla molla dopo l'inizio partita (il tavolo non l'ha messa)")
		print("  pallina in gioco: sulla molla (modo eventi: la pallina non viene lanciata, la fisica del colpo non serve —")
		print("  gli eventi arrivano al motore esattamente come quando la pallina tocca il pezzo)")
	await get_tree().physics_frame
	_poll()
	print("  partita avviata: stato %d, palline in campo %d, punti %s" % [regole.stato, tavolo.palline_totali(), RegoleBase.formatta(regole.punti)])
	return true

func _giro() -> void:
	while true:
		_poll()
		if regole.stato != RegoleBase.GIOCO:
			print("  la partita è uscita dallo stato GIOCO (stato %d): mi fermo" % regole.stato)
			break
		if regole.t >= tempo_max:
			print("  tempo di gioco esaurito (%.0f s su %.0f): mi fermo" % [regole.t, tempo_max])
			break
		if _passo >= passi_max:
			print("  passi esauriti (%d): mi fermo" % passi_max)
			break
		var cand := _candidati()
		var c := _scegli(cand)
		if c.is_empty():
			# senza obiettivi si lascia passare il tempo: una missione può partire da sola dopo una pausa
			var prima := regole.t
			await _avanza(1.0)
			_poll()
			if regole.t - prima <= 0.0:
				break
			if _passo >= 3 and _noti.has("_nessun_obiettivo"):
				break
			if not _noti.has("_nessun_obiettivo"):
				_noti["_nessun_obiettivo"] = true
				print("  nessun obiettivo da colpire adesso: aspetto che una missione parta (le missioni partono da sole)")
			continue
		_passo += 1
		var chiave := str(c["id"]) + "|" + str(c["evento"])
		print("PASSO %3d t=%6.1fs → colpire «%s» (%s) · perché: %s" % [_passo, regole.t, str(c["id"]), str(c["evento"]), str(c["perche"])])
		_messaggi.clear()
		_effetti.clear()
		var luci_prima := _luci_ora()
		var punti_prima := regole.punti
		var palline_prima := tavolo.palline_totali()
		var riuscito := false
		if modo == "eventi":
			riuscito = _colpo_evento(c)
		else:
			riuscito = await _colpo_pallina(c)
		await _avanza(ATTESA_DOPO_COLPO)
		_poll()
		if not riuscito:
			_falliti[chiave] = "il colpo non è arrivato" if modo == "eventi" else "la pallina non ha toccato il pezzo"
		_esito(punti_prima, palline_prima, luci_prima, riuscito)
	if _passo == 0:
		print("  nessun colpo fatto: niente regole da seguire in questo tavolo")

## POSTO DEL COLPO (modo eventi): lo stesso evento che il motore manda quando la pallina tocca il pezzo
## (`TavoloFisico._segnala`), compreso quello che il contatto fisico fa prima dell'evento (un bersaglio abbattibile che
## resta giù): la pallina non c'è, quindi si rifà quel pezzo di segnalibro a mano, dichiarato qui.
func _colpo_evento(c: Dictionary) -> bool:
	var id := str(c["id"])
	var ev := str(c["evento"])
	var pos: Vector2 = _pos(id)
	# R14F (12/12/2026): una BUCA SPENTA dallo script (Kickerdisk finché non sono stati colpiti tutti i suoi bersagli) in
	# VPX non prende la pallina: `HitCircle::HitTestBasicRadius` non prova nemmeno l'urto e la pallina le passa sopra. Qui
	# l'evento si manda a mano, quindi senza questo controllo la prova «un solo bersaglio → buca» non dimostrerebbe niente:
	# il colpo si rifiuta e lo si dice (è un'informazione, non un guasto dello strumento).
	if ev == "buca" and tavolo.get("buche_aperte") is Dictionary and not bool(tavolo.buche_aperte.get(id, true)):
		if not _noti.has("_buca_spenta_" + id):
			_noti["_buca_spenta_" + id] = true
			print("        la buca «%s» è SPENTA: la pallina ci passa sopra (in VPX una buca spenta non prende), il colpo non conta" % id)
		return false
	if ev == "bersaglio" and tavolo.bersagli_giu.has(id):
		for b in (desc.get("bersagli", []) as Array):
			if b is Dictionary and str(b.get("id", "")) == id and bool(b.get("abbattibile", false)):
				tavolo.bersagli_giu[id] = true       # come `_colpo_bersaglio`: il bersaglio abbattibile resta giù
	tavolo._segnala(ev, id, pos)
	return true

## COLPO FISICO (modo pallina): pallina vera davanti al pezzo, velocità verso di lui, poi decide la fisica. Le direzioni
## si provano in ordine fisso; ogni tentativo è una riga TELETRASPORTO nel copione.
func _colpo_pallina(c: Dictionary) -> bool:
	var id := str(c["id"])
	var info: Dictionary = (_indice[id]["d"] as Dictionary)
	var pos: Vector2 = info.get("pos", Vector2.ZERO)
	var quota := float(info.get("quota", 0.0))
	var dim: Vector2 = info.get("dim", Vector2.ZERO)
	var raggio := maxf(float(info.get("raggio", 0.0)), dim.length() * 0.5)
	if raggio <= 0.0:
		raggio = 8.0
	var r := float(tavolo.r_pallina)
	var distanza := r + raggio + 3.0 * r
	# R14F (12/12/2026): un pezzo che sta SOPRA il piano (quota > 0: una buca su un piano rialzato) non si prende dal
	# piano. Prima si prova il punto della RAMPA che passa di lì alla sua altezza: è la strada vera, e la pallina ci
	# rotola sopra fino al pezzo. Se nessuna rampa arriva a quella quota si prova lo stesso in quota, in aria.
	var strade: Array = []
	if quota > 1.0:
		var rp := _rampa_in_quota(pos, quota)
		if not rp.is_empty():
			strade.append(rp)
			print("        strada: la rampa «%s» passa a %.1f mm dal pezzo «%s» (a %.1f mm di distanza)" % [
				str(rp["rampa"]), float(rp["quota"]), id, float(rp["distanza"])])
	var direzioni := _direzioni(info)
	var dim_t: Vector2 = desc.get("dimensioni", Vector2(600.0, 1000.0))
	var dentro := Rect2(Vector2(-4, -4), dim_t + Vector2(8, 8))
	var provate := 0
	var tentativi: Array = []
	for s in strade:
		tentativi.append({"dove": s["punto"], "verso": s["verso"], "quota": float(s["quota"]),
			"nota": "dalla rampa «%s»" % str(s["rampa"])})
	for k in direzioni.size():
		var d: Vector2 = direzioni[k]
		var dove: Vector2 = pos + d * distanza
		if not dentro.has_point(dove):
			continue                     # da quella parte la pallina finirebbe fuori dal tavolo: non prova niente
		tentativi.append({"dove": dove, "verso": -d, "quota": quota, "nota": "direzione %s" % str(d.round())})
	for t in tentativi:
		provate += 1
		tavolo.togli_tutte()
		await get_tree().physics_frame
		var b: Pallina = tavolo.genera_pallina(t["dove"], (t["verso"] as Vector2) * vel_colpo)
		if b == null:
			print("          pallina non creata vicino a «%s»" % id)
			return false
		if float(t["quota"]) > 0.0:
			tavolo.imposta_quota_pallina(b, float(t["quota"]) + r)
		_teleportati += 1
		print("        TELETRASPORTO pallina in %s (quota %.1f mm) verso «%s» a %.0f mm/s (tentativo %d, %s)" % [
			str((t["dove"] as Vector2).round()), float(t["quota"]) + r, id, vel_colpo, provate, str(t["nota"])])
		var prima := int(_contati.get(id, 0))
		if await _attendi_colpo(id, prima, ATTESA_FISICA):
			return true
		_noti["_manca_" + id] = true
		print("        la pallina non ha toccato «%s» da questa parte (%.1f s di gioco)" % [id, ATTESA_FISICA])
	# R14F: se il pezzo è solo la DESTINAZIONE di un ritorno dello script (la pallina che entra in un'altra buca viene
	# distrutta e rinasce qui), la strada vera è quella buca d'entrata: si manda la pallina LÌ e la catena del tavolo fa il
	# resto (come in VPX). Si aspetta l'evento del PEZZO (non quello dell'entrata: la buca d'entrata non manda eventi, la
	# pallina ci sparisce dentro). Vale per tutti i tavoli: il ritorno si legge da desc["ritorni"].
	var entrata := _entrata_del_ritorno(id)
	if not entrata.is_empty() and _indice.has(entrata) and not bool(_noti.has("_giro_ritorno_" + id)):
		_noti["_giro_ritorno_" + id] = true
		print("        strada vera: «%s» si raggiunge dalla buca «%s» (ritorno dello script): la pallina va mandata lì" % [id, entrata])
		var ei: Dictionary = _indice[entrata]["d"]
		var ep: Vector2 = ei.get("pos", Vector2.ZERO)
		var eq := float(ei.get("quota", 0.0))
		var er := maxf(float(ei.get("raggio", 0.0)), (ei.get("dim", Vector2.ZERO) as Vector2).length() * 0.5)
		if er <= 0.0:
			er = 8.0
		var edist := r + er + 3.0 * r
		for d2 in _direzioni(ei):
			var dove2: Vector2 = ep + (d2 as Vector2) * edist
			if not dentro.has_point(dove2):
				continue
			tavolo.togli_tutte()
			await get_tree().physics_frame
			var b2: Pallina = tavolo.genera_pallina(dove2, -(d2 as Vector2) * vel_colpo)
			if b2 == null:
				continue
			if eq > 0.0:
				tavolo.imposta_quota_pallina(b2, eq + r)
			_teleportati += 1
			print("        TELETRASPORTO pallina in %s (quota %.1f mm) verso la buca d'entrata «%s» a %.0f mm/s (direzione %s)" % [
				str(dove2.round()), eq + r, entrata, vel_colpo, str((d2 as Vector2).round())])
			var prima2 := int(_contati.get(id, 0))
			if await _attendi_colpo(id, prima2, ATTESA_FISICA):
				return true
			print("        la pallina non è arrivata a «%s» passando da «%s» (%.1f s di gioco)" % [id, entrata, ATTESA_FISICA])
	return false

## La buca d'ENTRATA di un ritorno che porta al pezzo `id` (desc["ritorni"]: da → a, con i nomi di VPX). "" se non è
## la destinazione di nessun ritorno. Vale per tutti i tavoli (nessun nome di pezzo scritto qui).
func _entrata_del_ritorno(id: String) -> String:
	var vpx := ""
	for k in TIPI_PEZZI:
		for e in (desc.get(k, []) if desc.get(k) is Array else []):
			if e is Dictionary and str(e.get("id", "")) == id:
				vpx = str(e.get("vpx", "")).to_lower()
	if vpx == "":
		return ""
	for r in (desc.get("ritorni", []) if desc.get("ritorni") is Array else []):
		if not r is Dictionary or str(r.get("a", "")).to_lower() != vpx:
			continue
		var da := str(r.get("da", "")).to_lower()
		for k in TIPI_PEZZI:
			for e in (desc.get(k, []) if desc.get(k) is Array else []):
				if e is Dictionary and str(e.get("vpx", "")).to_lower() == da and str(e.get("id", "")) != id:
					return str(e.get("id", ""))
	return ""

## Il punto della RAMPA che passa alla quota del pezzo, più vicino al pezzo: {"rampa", "punto", "quota", "verso",
## "distanza"} ({} se nessuna rampa arriva a quella altezza). `desc["rampe"][].punti` sono Vector3 con la quota in mm.
func _rampa_in_quota(pos: Vector2, quota: float) -> Dictionary:
	if not desc.get("rampe") is Array:
		return {}
	var meglio := {}
	var migliore := 1.0e9
	for r in (desc["rampe"] as Array):
		if not r is Dictionary:
			continue
		var punti: Array = r.get("punti_gioco", []) if r.get("punti_gioco") is Array and not (r["punti_gioco"] as Array).is_empty() else (r.get("punti", []))
		for i in (punti as Array).size():
			var p3 = punti[i]
			if not p3 is Vector3:
				continue
			if absf(float(p3.z) - quota) > 8.0:
				continue
			var qui := Vector2(p3.x, p3.y)
			var d := qui.distance_to(pos)
			if d < migliore:
				migliore = d
				var prima := qui
				if i > 0 and punti[i - 1] is Vector3:
					prima = Vector2((punti[i - 1] as Vector3).x, (punti[i - 1] as Vector3).y)
				var verso := (pos - prima).normalized()
				if verso == Vector2.ZERO:
					verso = (pos - qui).normalized()
				meglio = {"rampa": str(r.get("id", "")), "punto": qui, "quota": float(p3.z), "verso": verso, "distanza": d}
	return meglio

## Aspetta che arrivi un evento del pezzo `id` (più di quelli già contati in `prima`), al massimo `secondi` di gioco.
func _attendi_colpo(id: String, prima: int, secondi: float) -> bool:
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	for i in int(maxf(1.0, secondi / dt)):
		await get_tree().physics_frame
		_poll()
		if int(_contati.get(id, 0)) > prima:
			return true
	return false

func _avanza(secondi: float) -> void:
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	for i in int(maxf(1.0, secondi / dt)):
		await get_tree().physics_frame
		_poll()

# ================================================================ gli obiettivi, dalle regole del tavolo
## Tutti i tiri che farebbero avanzare la partita adesso, con la priorità (più alta = più urgente) e il perché.
func _candidati() -> Array:
	var out: Array = []
	var rv: Dictionary = desc.get("regole_vpx", {}) if desc.get("regole_vpx") is Dictionary else {}
	var mb: Dictionary = rv.get("multiball", {}) if rv.get("multiball") is Dictionary else {}
	var bl: Dictionary = mb.get("blocco", {}) if mb.get("blocco") is Dictionary else {}
	var luce_blocco := str(bl.get("luce", ""))
	var soglia := int(bl.get("soglia", 0))
	var bloccate := _blocchi()
	# ---- 1) BLOCCO: la luce del blocco è accesa → la pallina va nella buca del blocco
	if not bl.is_empty() and soglia > 0 and bloccate < soglia:
		if luce_blocco != "" and regole.luce_accesa(luce_blocco):
			for p in (bl.get("pezzi", []) as Array):
				if p is Dictionary:
					_aggiungi(out, str(p.get("id", "")), str(p.get("evento", "buca")), 90,
						"BLOCCO %d/%d: la luce «%s» è ACCESA, la pallina va nella buca del blocco (%s)" % [
							bloccate, soglia, luce_blocco, str(bl.get("contatore", ""))], "blocco")
		else:
			_nota_blocco_spento(bloccate, soglia, luce_blocco)
	# ---- 2) BATTAGLIE (modalita_battaglie.gd): pronta → pezzo d'avvio; in corso → un suo pezzo
	var md: Dictionary = desc.get("modalita_tavolo", {}) if desc.get("modalita_tavolo") is Dictionary else {}
	var mod = regole.get("modalita")
	if mod != null:
		var att := int(mod.get("attiva"))
		var pro := int(mod.get("pronta"))
		var in_attesa := bool(mod.get("attesa"))
		if att == 0 and pro != 0 and not in_attesa:
			for p in ((md.get("avvio", {}) as Dictionary).get("pezzi", []) as Array):
				if p is Dictionary:
					_aggiungi(out, str(p.get("id", "")), str(p.get("evento", "buca")), 80,
						"BATTAGLIA %d è PRONTA: si fa partire dal suo pezzo d'avvio" % pro, "battaglia")
		elif att != 0:
			var b := _battaglia(md, att)
			if not b.is_empty():
				var tipo := str(b.get("tipo", "nessuna"))
				var nome := str(b.get("nome", ""))
				if nome == "":
					nome = "battaglia %d" % att
				var pezzi: Array = b.get("pezzi", []) if b.get("pezzi") is Array else []
				var con_luce := 0
				for p in pezzi:
					if not p is Dictionary:
						continue
					var luci: Array = p.get("luci", []) if p.get("luci") is Array else []
					var accese: Array = []
					for l in luci:
						if int(regole.stato_luce_gioco(str(l))) == 2:
							accese.append(str(l))
					if not accese.is_empty():
						con_luce += 1
						_aggiungi(out, str(p.get("id", "")), str(p.get("evento", "")), 86,
							"BATTAGLIA in corso «%s» (a luci): spegnere la luce obiettivo «%s»" % [nome, ", ".join(accese)], "battaglia")
				if con_luce == 0:
					# una battaglia a CONTATORE è un obiettivo lungo (nello script anche 100 colpi): vale meno di una
					# missione in corso (60) e vale sopra «la prossima missione» (50), così avanza nelle pause fra una
					# missione e l'altra; se mancano pochi colpi diventa urgente (62) perché sta per essere vinta.
					var quanti := int((mod.get("contatori") as Dictionary).get(att, 0))
					var restano := int(b.get("soglia", 0)) - quanti
					var prio := 62 if restano <= 10 else 52
					for p in pezzi:
						if p is Dictionary:
							_aggiungi(out, str(p.get("id", "")), str(p.get("evento", "")), prio,
								"BATTAGLIA in corso «%s» (%s, %d/%d%s): far avanzare il contatore" % [nome, tipo, quanti,
									int(b.get("soglia", 0)), ", mancano %d colpi" % restano if restano > 10 else ", sta per finire"], "battaglia")
	# ---- 3) JACKPOT: il premio vale solo se la sua luce lampeggia (stato 2), come controlla il motore
	var jp: Dictionary = mb.get("jackpot", {}) if mb.get("jackpot") is Dictionary else {}
	for p in (jp.get("premi", []) as Array):
		if not p is Dictionary:
			continue
		var luce := str(p.get("luce", ""))
		if luce != "" and int(regole.stato_luce_gioco(luce)) == 2:
			for e in (p.get("pezzi", []) as Array):
				if e is Dictionary:
					_aggiungi(out, str(e.get("id", "")), str(e.get("evento", "")), 70,
						"JACKPOT: la luce «%s» lampeggia (stato 2) su questo pezzo, il premio vale %d" % [luce, int(jp.get("valore", 0))], "jackpot")
	var sup: Dictionary = jp.get("super", {}) if jp.get("super") is Dictionary else {}
	for p in (sup.get("premi", []) as Array):
		if not p is Dictionary:
			continue
		var luce := str(p.get("luce", ""))
		if luce != "" and int(regole.stato_luce_gioco(luce)) == 2:
			for e in (p.get("pezzi", []) as Array):
				if e is Dictionary:
					_aggiungi(out, str(e.get("id", "")), str(e.get("evento", "")), 72,
						"SUPER JACKPOT: la luce «%s» lampeggia su questo pezzo" % luce, "jackpot")
	# ---- 4) MISSIONI A MATTONCINI
	var mm = regole.get("missioni")
	if mm != null:
		var corr := int(mm.get("corrente"))
		if corr >= 0:
			var m: Dictionary = (mm.get("missioni") as Array)[corr]
			var nome := Mattoncini.nome_di(m)
			var testo := str(mm.testo_fase())
			var extra := _catena_del_blocco(m, luce_blocco)
			for id in _indice:
				if _indice[id]["tipo"] == "luce":
					continue
				if mm.chiede_pezzo(str(id)):
					_aggiungi(out, str(id), str(_indice[id]["tipo"]), 60,
						"MISSIONE in corso «%s»: %s%s" % [nome, testo, extra], "missione")
		elif int(mm.get("pronta")) >= 0:
			var i := int(mm.get("pronta"))
			var av: Dictionary = mm.get("avvio") if mm.get("avvio") is Dictionary else {}
			var ids := _pezzi_della_missione((mm.get("missioni") as Array)[i])
			if str(av.get("id", "")) != "":
				_aggiungi(out, str(av["id"]), str(av.get("tipo", "")), 65,
					"MISSIONE «%s» è PRONTA: comincia col tiro scritto «%s»" % [Mattoncini.nome_di((mm.get("missioni") as Array)[i]), str(av["id"])], "missione")
			else:
				for id in ids:
					_aggiungi(out, str(id), str(_indice[id]["tipo"]), 65,
						"MISSIONE «%s» è PRONTA: comincia con questo pezzo" % Mattoncini.nome_di((mm.get("missioni") as Array)[i]), "missione")
		else:
			var i := int(mm.prossima())
			if i >= 0:
				var m: Dictionary = (mm.get("missioni") as Array)[i]
				var f: Dictionary = _prima_fase(m)
				for id in _pezzi_di_fase(f):
					if not _indice.has(str(id)):
						_manca(str(id))
						continue
					_aggiungi(out, str(id), str(_indice[str(id)]["tipo"]), 50,
						"sta per partire «%s» (%s): il mattoncino tiene in attesa l'evento per 2 s, così il colpo conta" % [
							Mattoncini.nome_di(m), str(mm.descrivi_fase(f))], "missione")
	# ---- 5) niente di preciso: si tiene viva la partita con un pezzo che dà punti
	for k in ["bumper", "bersagli"]:
		for e in (desc.get(k, []) as Array):
			if e is Dictionary:
				_aggiungi(out, str(e.get("id", "")), str(TIPI_PEZZI[k]), 20,
					"nessuna regola chiede un pezzo preciso adesso: colpisco un %s per tenere viva la partita" % str(TIPI_PEZZI[k]), "fallback")
	return out

func _aggiungi(out: Array, id: String, evento: String, prio: int, perche: String, fam := "") -> void:
	if id == "" or evento == "":
		return
	if not _indice.has(id):
		_manca(id)
		return
	out.append({"id": id, "evento": evento, "prio": prio, "perche": perche, "fam": fam if fam != "" else "regola"})

## Un pezzo chiesto da una regola ma non presente nel tavolo: si dice una volta sola (non è un difetto dello strumento).
func _manca(id: String) -> void:
	if _noti.has("_manca_pezzo_" + id):
		return
	_noti["_manca_pezzo_" + id] = true
	print("  nota: una regola chiede il pezzo «%s», che nel tavolo dell'editor non c'è (importazione): lo salto" % id)

## Il tiro più urgente fra i candidati. EQUITÀ: quando due catene sono pronte insieme (es. la missione in corso e una
## battaglia a contatore, che a volte vuole 100 colpi) si alternano: una famiglia di regole scelta 3 volte di fila vale
## 15 punti di priorità in meno, così l'altra passa avanti. Senza questa regola la catena più lunga affamerebbe l'altra.
const EQUITA_PASSI := 3
const EQUITA_PENALITA := 15

func _scegli(cand: Array) -> Dictionary:
	var migliore := {}
	var migliore_eff := -9999
	for c in cand:
		var chiave := str(c["id"]) + "|" + str(c["evento"])
		if _falliti.has(chiave):
			continue
		var eff := int(c["prio"])
		if str(c["fam"]) == _famiglia and _streak >= EQUITA_PASSI:
			eff -= EQUITA_PENALITA
		if migliore.is_empty() or eff > migliore_eff:
			migliore = c
			migliore_eff = eff
	if not migliore.is_empty():
		if str(migliore["fam"]) == _famiglia:
			_streak += 1
		else:
			_famiglia = str(migliore["fam"])
			_streak = 1
		migliore["fam_eff"] = migliore_eff
	return migliore

## Il blocco non è completo e la sua luce è spenta: si dice una volta (per conteggio) CHI la accende e a che punto è la
## catena. È la spiegazione onesta di un pezzo di catena che dipende da un'altra regola del tavolo.
func _nota_blocco_spento(bloccate: int, soglia: int, luce_blocco: String) -> void:
	if luce_blocco == "":
		return
	var chiave := "blocco_spento_%d" % bloccate
	if _noti.has(chiave):
		return
	_noti[chiave] = true
	var mid := _missione_del_blocco(luce_blocco)
	var quante := int((_st["missioni_per_id"] as Dictionary).get(mid, 0))
	if mid == "":
		print("  nota: blocco %d/%d, la luce «%s» è spenta e nessun banco del tavolo la accende: il blocco non può avanzare" % [
			bloccate, soglia, luce_blocco])
		return
	print("  nota: blocco %d/%d — la luce «%s» è SPENTA: la accende la missione «%s», completata %d volta/e finora" % [
		bloccate, soglia, luce_blocco, _nome_missione(mid), quante])

## Il blocco: quante palline sono contate adesso. Si legge dalle LUCI del contatore (lo stato che vede il gioco); se il
## tavolo non ha luci di contatore, dal contatore interno delle regole.
func _blocchi() -> int:
	var rv: Dictionary = desc.get("regole_vpx", {}) if desc.get("regole_vpx") is Dictionary else {}
	var mb: Dictionary = rv.get("multiball", {}) if rv.get("multiball") is Dictionary else {}
	var bl: Dictionary = mb.get("blocco", {}) if mb.get("blocco") is Dictionary else {}
	var n := 0
	for x in (bl.get("luci_contatore", []) as Array):
		if x is Dictionary and str(x.get("luce", "")) != "":
			if int(regole.stato_luce_gioco(str(x["luce"]))) > 0:
				n = maxi(n, int(x.get("valore", 1)))
	if n == 0:
		n = int(regole.get("_mb_bloccate")) if regole.get("_mb_bloccate") != null else 0
	_st["blocchi"] = n
	_st["blocchi_max"] = maxi(int(_st["blocchi_max"]), n)
	return n

func _soglia_blocco() -> int:
	var rv: Dictionary = desc.get("regole_vpx", {}) if desc.get("regole_vpx") is Dictionary else {}
	var mb: Dictionary = rv.get("multiball", {}) if rv.get("multiball") is Dictionary else {}
	var bl: Dictionary = mb.get("blocco", {}) if mb.get("blocco") is Dictionary else {}
	return int(bl.get("soglia", 0))

func _luce_blocco() -> String:
	var rv: Dictionary = desc.get("regole_vpx", {}) if desc.get("regole_vpx") is Dictionary else {}
	var mb: Dictionary = rv.get("multiball", {}) if rv.get("multiball") is Dictionary else {}
	var bl: Dictionary = mb.get("blocco", {}) if mb.get("blocco") is Dictionary else {}
	return str(bl.get("luce", ""))

## La MISSIONE che accende la luce del blocco (il banco importato che la scrive): serve a spiegare la catena.
func _missione_del_blocco(luce_blocco: String) -> String:
	if luce_blocco == "" or not desc.get("missioni") is Array:
		return ""
	for b in (desc.get("banchi_tavolo", []) as Array):
		if not b is Dictionary:
			continue
		var scrive := false
		for x in (b.get("luci_scritte", []) as Array):
			if x is Dictionary and str(x.get("luce", "")) == luce_blocco:
				scrive = true
		if not scrive:
			continue
		for m in (desc.get("missioni") as Array):
			if m is Dictionary and m.get("banco") is Dictionary \
					and str((m["banco"] as Dictionary).get("sub", "")) == str(b.get("nome", "")):
				return str(m.get("id", ""))
	return ""

func _nome_missione(id: String) -> String:
	for m in (desc.get("missioni", []) if desc.get("missioni") is Array else []):
		if m is Dictionary and str(m.get("id", "")) == id:
			return Mattoncini.nome_di(m)
	return id

func _battaglia(md: Dictionary, n: int) -> Dictionary:
	for b in (md.get("battaglie", []) as Array):
		if b is Dictionary and int(b.get("n", 0)) == n:
			return b
	return {}

func _prima_fase(m: Dictionary) -> Dictionary:
	var fasi: Array = m.get("fasi", []) if m.get("fasi") is Array else []
	return fasi[0] if not fasi.is_empty() and fasi[0] is Dictionary else {}

## I pezzi che una fase chiede: gli ids scritti, oppure quelli del tipo/gruppo della fase (stessa lettura del mattoncino).
func _pezzi_di_fase(f: Dictionary) -> Array:
	var ids: Array = f.get("ids", []) if f.get("ids") is Array else []
	if not ids.is_empty():
		return ids.map(func(x): return str(x))
	var q: Dictionary = f.get("quando", {}) if f.get("quando") is Dictionary else {}
	if str(q.get("id", "")) != "":
		return [str(q["id"])]
	var tipo := str(q.get("tipo", ""))
	if tipo == "" or tipo == "qualsiasi" or tipo == "corsie":
		return []
	var gruppo := str(q.get("gruppo", ""))
	var out: Array = []
	for id in _indice:
		var e: Dictionary = _indice[id]
		var t := str(e["tipo"])
		var g := str((e["d"] as Dictionary).get("gruppo", "")) if e["d"] is Dictionary else ""
		if tipo == "fila":
			if t == "bersaglio" and (gruppo == "" or g == gruppo):
				out.append(str(id))
		elif t == tipo and (gruppo == "" or g == gruppo):
			out.append(str(id))
	return out

## Tutti i pezzi che una missione nomina (tutte le fasi): serve alla missione «pronta» senza un tiro d'avvio scritto.
func _pezzi_della_missione(m: Dictionary) -> Array:
	var out: Array = []
	for f in (m.get("fasi", []) as Array):
		if not f is Dictionary:
			continue
		for id in _pezzi_di_fase(f):
			if _indice.has(str(id)) and not str(id) in out:
				out.append(str(id))
	return out

## La missione in corso è un BANCO che accende la luce del blocco? (la catena «completa il banco → si accende il lock»)
func _catena_del_blocco(m: Dictionary, luce_blocco: String) -> String:
	if luce_blocco == "" or not m.get("banco") is Dictionary:
		return ""
	var sub := str((m["banco"] as Dictionary).get("sub", ""))
	for b in (desc.get("banchi_tavolo", []) as Array):
		if not b is Dictionary or str(b.get("nome", "")) != sub:
			continue
		for x in (b.get("luci_scritte", []) as Array):
			if x is Dictionary and str(x.get("luce", "")) == luce_blocco:
				return " → COMPLETANDO QUESTO BANCO SI ACCENDE LA LUCE DEL BLOCCO «%s»" % luce_blocco
	return ""

## Le direzioni da provare in --modo=pallina: prima la faccia del bersaglio (se è un bersaglio), poi quelle fisse.
func _direzioni(info: Dictionary) -> Array:
	var out: Array = []
	if info.has("angolo") and info.has("dim"):
		out.append(TavoloFisico.normale_bersaglio(info))
	for d in DIREZIONI:
		if not out.has(d):
			out.append(d)
	return out

func _pos(id: String) -> Vector2:
	if _indice.has(id) and _indice[id]["d"] is Dictionary:
		return Vector2((_indice[id]["d"] as Dictionary).get("pos", Vector2.ZERO))
	return Vector2.ZERO

# ================================================================ letture dello stato
func _luci_ora() -> Dictionary:
	var l: Dictionary = regole.stato_luci()
	return l

func _poll() -> void:
	if regole == null or tavolo == null:
		return
	_blocchi()
	if regole.multiball:
		if not bool(_st["multiball"]):
			_st["multiball"] = true
			_st["multiball_t"] = regole.t
			_st["multiball_volte"] = int(_st["multiball_volte"]) + 1
			# da dove è partito: dalla catena del BLOCCO (soglia di blocchi contati) o da un'altra regola del tavolo
			_st["mb_dal_blocco"] = bool(_st["mb_dal_blocco"]) or int(_st["blocchi_max"]) >= _soglia_blocco()
		_st["multiball_palline"] = maxi(int(_st["multiball_palline"]), tavolo.palline_totali())
	var mod = regole.get("modalita")
	if mod != null:
		var att := int(mod.get("attiva"))
		if att != 0 and att != _attiva_prima:
			_st["battaglie_iniziate"] = int(_st["battaglie_iniziate"]) + 1
			if _e_wizard(att):
				_st["wizard"] = int(_st["wizard"]) + 1
				print("  WIZARD in corso: battaglia %d (dopo %d vinte)" % [att, int(mod.get("vinte"))])
		_attiva_prima = att
		_st["battaglie_vinte"] = int(mod.get("vinte"))

func _e_wizard(n: int) -> bool:
	var md: Dictionary = desc.get("modalita_tavolo", {}) if desc.get("modalita_tavolo") is Dictionary else {}
	for w in (md.get("wizard", []) as Array):
		if w is Dictionary and int(w.get("n", 0)) == n:
			return true
	return false

func _su_messaggio(titolo: String, sotto: String, _durata: float) -> void:
	_messaggi.append(("%s %s" % [titolo, sotto]).strip_edges())
	if titolo == Testi.t("JACKPOT!"):
		_st["jackpot"] = int(_st["jackpot"]) + 1
		_st["jackpot_fatto"] = 1
	elif titolo == Testi.t("SUPER JACKPOT!"):
		_st["super"] = int(_st["super"]) + 1
		_st["jackpot_fatto"] = 1

func _su_effetto(nome: String, _posizione: Vector2) -> void:
	_effetti.append(nome)

func _su_evento(tipo: String, id: String, _pos: Vector2) -> void:
	_contati[id] = int(_contati.get(id, 0)) + 1
	_ultimi.append("%s/%s" % [id, tipo])
	while _ultimi.size() > 12:
		_ultimi.pop_front()

func _su_missione_completata(id: String, _origine: String) -> void:
	_st["missioni_completate"] = int(_st["missioni_completate"]) + 1
	(_st["missioni_nomi"] as Array).append(id)
	var per: Dictionary = _st["missioni_per_id"]
	per[id] = int(per.get(id, 0)) + 1

## La riga «cosa è successo» dopo un colpo: punti, luci cambiate, messaggi, musiche, palline.
func _esito(punti_prima: int, palline_prima: int, luci_prima: Dictionary, riuscito: bool) -> void:
	var ora := _luci_ora()
	var accese: Array = []
	var spente: Array = []
	for id in ora:
		var v := int(ora[id])
		var p := int(luci_prima.get(id, 0))
		if v > 0 and p == 0:
			accese.append("%s(%d)" % [str(id), v])
		elif v == 0 and p > 0:
			spente.append(str(id))
	var delta := regole.punti - punti_prima
	var parti: Array = []
	parti.append("colpito" if riuscito else "NON colpito")
	if delta != 0:
		parti.append("punti +%s (totale %s)" % [RegoleBase.formatta(delta), RegoleBase.formatta(regole.punti)])
	if not accese.is_empty():
		parti.append("luci accese %s" % ", ".join(accese.slice(0, 8)))
	if not spente.is_empty():
		parti.append("luci spente %s" % ", ".join(spente.slice(0, 8)))
	if not _messaggi.is_empty():
		parti.append("messaggi %s" % ", ".join(_messaggi.slice(0, 4).map(func(s): return "«%s»" % str(s))))
	if not _effetti.is_empty():
		parti.append("effetti %s" % ", ".join(_effetti.slice(0, 5)))
	var palline := tavolo.palline_totali()
	if palline != palline_prima:
		parti.append("palline in campo %d (erano %d)" % [palline, palline_prima])
	elif bool(regole.multiball):
		parti.append("MULTIBALL, palline in campo %d" % palline)
	print("        %s" % " · ".join(parti))

# ================================================================ riepilogo
func _riepilogo() -> int:
	_poll()
	var rv: Dictionary = desc.get("regole_vpx", {}) if desc.get("regole_vpx") is Dictionary else {}
	var mb: Dictionary = rv.get("multiball", {}) if rv.get("multiball") is Dictionary else {}
	var bl: Dictionary = mb.get("blocco", {}) if mb.get("blocco") is Dictionary else {}
	var jp: Dictionary = mb.get("jackpot", {}) if mb.get("jackpot") is Dictionary else {}
	var soglia := int(bl.get("soglia", 0))
	print("")
	print("================================================================")
	print("RIEPILOGO DELLA PARTITA GUIDATA (modo %s, seme %d)" % [modo, seme])
	# R13F: quanti SUONI DELLE REGOLE sono partiti (le voci delle Sub: blocco, multiball, jackpot, banchi) e quanti file
	# mancavano: la riga si legge nel log della partita guidata insieme alle righe «SUONO_REGOLA sub=… file=…».
	var riga_voci := SuoniRegole.riassunto(desc)
	if riga_voci != "":
		print("  " + riga_voci)
	print("  passi fatti %d, tempo di gioco %.1f s, punti %s" % [_passo, regole.t, RegoleBase.formatta(regole.punti)])
	var mm = regole.get("missioni")
	if mm != null:
		print("  missioni: %d completate in tutto (%d diverse su %d eseguite %d volta/e)" % [
			int(_st["missioni_completate"]), (mm.get("completate") as Dictionary).size(),
			(mm.get("missioni") as Array).size(), int(_st["missioni_completate"])])
		var righe: Array = []
		for id in (_st["missioni_per_id"] as Dictionary):
			righe.append("%s x%d" % [_nome_missione(str(id)), int((_st["missioni_per_id"] as Dictionary)[id])])
		if not righe.is_empty():
			print("    per missione: %s" % ", ".join(righe))
	if soglia > 0:
		print("  blocchi: contati %d/%d (massimo visto %d)" % [int(_st["blocchi"]), soglia, int(_st["blocchi_max"])])
		if int(_st["blocchi_max"]) < soglia:
			var mid := _missione_del_blocco(_luce_blocco())
			if mid != "":
				print("    catena del blocco FERMA: la luce «%s» si accende solo completando «%s», che in questa partita si e' completata %d volta/e" % [
					_luce_blocco(), _nome_missione(mid), int((_st["missioni_per_id"] as Dictionary).get(mid, 0))])
	if not mb.is_empty():
		var av: Dictionary = mb.get("avvio", {}) if mb.get("avvio") is Dictionary else {}
		print("  multiball: %s — %d volta/e, massimo %d palline in campo; dallo script %d palline; catena del blocco (3 blocchi): %s" % [
			"PARTITO" if bool(_st["multiball"]) else "NON PARTITO", int(_st["multiball_volte"]),
			int(_st["multiball_palline"]), int(av.get("palline", 0)),
			"SI" if bool(_st["mb_dal_blocco"]) else "NO (blocchi %d/%d)" % [int(_st["blocchi_max"]), soglia]])
	if not jp.is_empty():
		print("  jackpot: %d presi (valore letto %d), super jackpot %d, valore al momento %d" % [
			int(_st["jackpot"]), int(jp.get("valore", 0)), int(_st["super"]), int(regole.get("_jackpot_valore")) if regole.get("_jackpot_valore") != null else 0])
	var mod = regole.get("modalita")
	if mod != null:
		print("  battaglie: %d iniziate, %d vinte, %d wizard; pronta adesso %d" % [
			int(_st["battaglie_iniziate"]), int(_st["battaglie_vinte"]), int(_st["wizard"]), int(mod.get("pronta"))])
	print("  palline extra: %d date in partita (%d da giocare, %d accese)" % [regole.extra_partita, regole.extra_palline, regole.extra_accese])
	if modo == "pallina":
		print("  colpi fisici: %d palline teletrasportate, %d bersagli non raggiunti dalla fisica" % [_teleportati, _falliti.size()])
		var non_raggiunti: Array = _falliti.keys()
		if not non_raggiunti.is_empty():
			print("  dove la fisica non arriva: %s" % ", ".join(non_raggiunti.slice(0, 12).map(
				func(x): return "«%s» (%s)" % [str(x).split("|")[0], str(x).split("|")[1]])))
	if not traguardi.is_empty():
		var mancanti: Array = []
		var fatti: Array = []
		for t in traguardi:
			if _traguardo(t):
				fatti.append(t)
			else:
				mancanti.append(t)
		print("  traguardi chiesti: %s" % ", ".join(traguardi.map(func(t): return "%s=%s" % [t, "SI" if _traguardo(t) else "NO"])))
		if not mancanti.is_empty():
			print("PARTITA GUIDATA: TRAGUARDI NON RAGGIUNTI (%s) — codice 1" % ", ".join(mancanti))
			return 1
		print("PARTITA GUIDATA: TRAGUARDI RAGGIUNTI (%s) — codice 0" % ", ".join(fatti))
		return 0
	print("PARTITA GUIDATA: giro finito senza traguardi obbligatori — codice 0")
	return 0

func _traguardo(t: String) -> bool:
	match t:
		"multiball":
			return bool(_st["multiball"])
		"jackpot":
			return int(_st["jackpot"]) > 0 or int(_st["super"]) > 0
		"battaglia":
			return int(_st["battaglie_iniziate"]) > 0
		"wizard":
			return int(_st["wizard"]) > 0
		"missioni":
			return int(_st["missioni_completate"]) > 0
		"blocchi":
			var rv: Dictionary = desc.get("regole_vpx", {}) if desc.get("regole_vpx") is Dictionary else {}
			var mb: Dictionary = rv.get("multiball", {}) if rv.get("multiball") is Dictionary else {}
			var bl: Dictionary = mb.get("blocco", {}) if mb.get("blocco") is Dictionary else {}
			var soglia := int(bl.get("soglia", 0))
			return soglia > 0 and int(_st["blocchi_max"]) >= soglia
		"extra":
			return regole.extra_partita > 0
	return false

func _aiuto() -> void:
	print("PARTITA GUIDATA (tools/partita_guidata.gd): una partita automatica MIRATA, non a caso.")
	print("  godot --headless --fixed-fps 60 --path . res://tools/partita_guidata.tscn -- --tavolo_file=FILE.tavolo \\")
	print("        [--modo=eventi|pallina] [--traguardi=multiball,jackpot,battaglia,wizard,missioni,blocchi,extra] \\")
	print("        [--seme=N] [--tempo=SECONDI] [--passi=N] [--vel=MM/S]")
	print("  A ogni passo legge dalle regole del tavolo qual è il prossimo pezzo da colpire (blocco/multiball, battaglie,")
	print("  jackpot, missioni a mattoncini, banchi) e lo colpisce: in --modo=eventi manda lo stesso evento che manda il")
	print("  motore quando la pallina tocca il pezzo; in --modo=pallina mette una pallina vera davanti al pezzo (una riga")
	print("  TELETRASPORTO per tentativo) e lascia fare alla fisica. Alla fine stampa il riepilogo ed esce 1 se un")
	print("  traguardo chiesto non è arrivato. Un tavolo senza regole esce 0 e lo dice.")
