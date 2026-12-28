# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## SEQUENZE DI LUCI DEL TAVOLO (R8H, 06/12/2026) — il comportamento di «LightSeq» di Visual Pinball X.
## RISCRITTURA in GDScript del pezzo GPLv3+ di VPX `src/parts/lightseq.cpp` + `lightseq.h` (nessun codice copiato,
## nessun file di VPX dentro il progetto: vedere publico/docs/licensing/SOURCE_PROVENANCE.md):
##   Play / StopPlay / UpdateAnimation / SetupTracers / ProcessTracer / SetAllLightsToState / VerifyAndSetGridElement.
## Cosa fa una sequenza: accende e spegne un GRUPPO di luci del tavolo (la «collection» di VPX) con le animazioni
## SeqUpOn, SeqLeftOn, SeqBlinking, SeqRandom… Gli stati si scrivono nella stessa strada delle regole di luce: la regia
## (grafica/regia_luci_2d.gd) li legge e accende l'immagine cotta della luce. Nessun disegno calcolato qui: sul
## Raspberry Pi 4 da 1 GB il costo di un fotogramma di sequenza è solo il giro sulle luci (misurato, vedi rapporto).
##
## FEDELTÀ A VPX (niente tarature inventate), tutto da lightseq.cpp/.h:
##  - la griglia delle posizioni è di 20 unità VPX per cella (LIGHTSEQGRIDSCALE, src/core/stdafx.h); larghezza e
##    altezza della griglia sono `(int)larghezza_tavolo / 20`; il centro viene dalle coordinate del pezzo;
##  - ogni `Play` si mette IN FILA (coda circolare di 100 = LIGHTSEQQUEUESIZE) e parte quando la precedente ha finito;
##    `SeqAllOn` e `SeqAllOff` invece si eseguono subito (non entrano in coda), come in VPX;
##  - `TailLength` = ritardo della «coda» del tracciante (le luci si spengono in ritardo), `Repeat` = quante volte
##    ripetere, `Pause` = attesa fra i giri o durata del lampeggio a caso;
##  - il passo è `update_interval` del pezzo (o quello che lo script cambia con `<Seq>.UpdateInterval = N`);
##  - la fine (coda vuota) fa StopPlay: le luci tornano allo stato di prima (le regole di luce) e VPX chiama la Sub
##    `<Sequenza>_PlayDone` dello script: le chiamate che essa fa (e quelle delle Sub che essa chiama) ripartono SOLO
##    per quella sequenza, non per tutte (`riavvia`). Non è un avvio del modo attesa: il loro momento lo decide la
##    prima chiamata fatta fuori dal PlayDone (editor/sequenze_script_vpx.gd);
##  - `SeqRandom` sceglie le luci a caso: qui con un generatore con seme FISSO (le prove ripetono uguale; VPX usa un
##    Mersenne Twister, i valori esatti non sono confrontabili, il numero di passi sì).
## Tempi deterministici: si avanza a passi di `update_interval` ms su un orologio interno in millisecondi.
class_name SequenzeLuci
extends RefCounted

## SequencerState di VPX (motore_vpx/nomi_script.gd): nomi usati dallo script -> numero.
const ANIM := {
	"SeqUpOn": 1, "SeqUpOff": 2, "SeqDownOn": 3, "SeqDownOff": 4, "SeqRightOn": 5, "SeqRightOff": 6,
	"SeqLeftOn": 7, "SeqLeftOff": 8, "SeqDiagUpRightOn": 9, "SeqDiagUpRightOff": 10, "SeqDiagUpLeftOn": 11,
	"SeqDiagUpLeftOff": 12, "SeqDiagDownRightOn": 13, "SeqDiagDownRightOff": 14, "SeqDiagDownLeftOn": 15,
	"SeqDiagDownLeftOff": 16, "SeqMiddleOutHorizOn": 17, "SeqMiddleOutHorizOff": 18, "SeqMiddleInHorizOn": 19,
	"SeqMiddleInHorizOff": 20, "SeqMiddleOutVertOn": 21, "SeqMiddleOutVertOff": 22, "SeqMiddleInVertOn": 23,
	"SeqMiddleInVertOff": 24, "SeqStripe1HorizOn": 25, "SeqStripe1HorizOff": 26, "SeqStripe2HorizOn": 27,
	"SeqStripe2HorizOff": 28, "SeqStripe1VertOn": 29, "SeqStripe1VertOff": 30, "SeqStripe2VertOn": 31,
	"SeqStripe2VertOff": 32, "SeqHatch1HorizOn": 33, "SeqHatch1HorizOff": 34, "SeqHatch2HorizOn": 35,
	"SeqHatch2HorizOff": 36, "SeqHatch1VertOn": 37, "SeqHatch1VertOff": 38, "SeqHatch2VertOn": 39,
	"SeqHatch2VertOff": 40, "SeqCircleOutOn": 41, "SeqCircleOutOff": 42, "SeqCircleInOn": 43, "SeqCircleInOff": 44,
	"SeqClockRightOn": 45, "SeqClockRightOff": 46, "SeqClockLeftOn": 47, "SeqClockLeftOff": 48, "SeqRadarRightOn": 49,
	"SeqRadarRightOff": 50, "SeqRadarLeftOn": 51, "SeqRadarLeftOff": 52, "SeqWiperRightOn": 53, "SeqWiperRightOff": 54,
	"SeqWiperLeftOn": 55, "SeqWiperLeftOff": 56, "SeqFanLeftUpOn": 57, "SeqFanLeftUpOff": 58, "SeqFanLeftDownOn": 59,
	"SeqFanLeftDownOff": 60, "SeqFanRightUpOn": 61, "SeqFanRightUpOff": 62, "SeqFanRightDownOn": 63,
	"SeqFanRightDownOff": 64, "SeqArcBottomLeftUpOn": 65, "SeqArcBottomLeftUpOff": 66, "SeqArcBottomLeftDownOn": 67,
	"SeqArcBottomLeftDownOff": 68, "SeqArcBottomRightUpOn": 69, "SeqArcBottomRightUpOff": 70,
	"SeqArcBottomRightDownOn": 71, "SeqArcBottomRightDownOff": 72, "SeqArcTopLeftUpOn": 73, "SeqArcTopLeftUpOff": 74,
	"SeqArcTopLeftDownOn": 75, "SeqArcTopLeftDownOff": 76, "SeqArcTopRightUpOn": 77, "SeqArcTopRightUpOff": 78,
	"SeqArcTopRightDownOn": 79, "SeqArcTopRightDownOff": 80, "SeqScrewRightOn": 81, "SeqScrewRightOff": 82,
	"SeqScrewLeftOn": 83, "SeqScrewLeftOff": 84,
	"SeqAllOff": 1000, "SeqAllOn": 1001, "SeqBlinking": 1002, "SeqRandom": 1003}
const SEQ_ALL_OFF := 1000
const SEQ_ALL_ON := 1001
const SEQ_BLINKING := 1002
const SEQ_RANDOM := 1003

## Il numero di un'animazione dal nome che scrive lo script. VBScript NON distingue le maiuscole (`SeqAlloff` è
## `SeqAllOff`): la ricerca è senza maiuscole, altrimenti «tutto spento» diventerebbe uno «StopPlay». -1 = non è
## un'animazione (o è `StopPlay`).
static func animazione(nome: String) -> int:
	if nome == "":
		return -1
	for k in ANIM:
		if str(k).to_lower() == nome.to_lower():
			return int(ANIM[k])
	return -1

## Il nome canonico di un'animazione (per l'editor e i rapporti); il nome com'è se non è un'animazione.
static func nome_animazione(nome: String) -> String:
	for k in ANIM:
		if str(k).to_lower() == nome.to_lower():
			return str(k)
	return nome

## Tipi di tracciante (lightseq.h, enum { eSeqNull, eSeqBlink, eSeqRandom, eSeqLine, eSeqCircle, eSeqRadar })
const E_SEQ_NULL := 0
const E_SEQ_BLINK := 1
const E_SEQ_RANDOM := 2
const E_SEQ_LINE := 3
const E_SEQ_CIRCLE := 4
const E_SEQ_RADAR := 5
## Dimensione della coda di Play (LIGHTSEQQUEUESIZE, src/core/stdafx.h)
const CODA_MAX := 100

## Seme del generatore delle sequenze «a caso»: fisso, così le prove ripetono uguale.
var seme := 20251206
var passi := 0                        # passi di animazione fatti (tutti i tavoli): costo e prove
var versione := 0                     # cresce a ogni cambio di stato di una luce (la regia se ne accorge)

var _seq: Array = []                  # una voce per sequenza del tavolo (dati + stato corrente)
var _stato := {}                      # id della luce -> 0 spenta / 1 accesa (solo le luci toccate adesso)
var _rng := RandomNumberGenerator.new()
var _now := 0.0                       # orologio interno (ms)
var _finiti: Array = []               # nomi delle sequenze che hanno appena finito la coda (PlayDone)
var _avvii := {}                      # "momento|nome" -> {"momento", "nome", "avvii", "passi"}
var _effetti := {}                    # R10E: "evento|nome|anim" -> {"evento", "nome", "anim", "avvii", "passi"}
var _ultimo_passi := {}               # nome -> passi dell'ultima esecuzione
var _attesa := false                  # il modo attesa è in corso (lo decide `passo`)
var _tilt := false
## Con lo script vero acceso le sequenze le comanda solo lui (passo non avvia i momenti).
var da_script := false

## Prepara il motore dalle sequenze del tavolo (`desc["sequenze_luci"]`). Restituisce quante ne ha prese.
func prepara(sequenze: Array) -> int:
	_seq.clear()
	_stato.clear()
	_rng.seed = seme
	for v in sequenze:
		if not v is Dictionary:
			continue
		var w := int(v.get("griglia", [0, 0])[0]) if v.get("griglia") is Array and (v["griglia"] as Array).size() >= 2 else 0
		var h := int(v.get("griglia", [0, 0])[1]) if v.get("griglia") is Array and (v["griglia"] as Array).size() >= 2 else 0
		var c: Array = v.get("centro_griglia", [0, 0]) if v.get("centro_griglia") is Array else [0, 0]
		var cx := int(c[0]) if c.size() >= 2 else 0
		var cy := int(c[1]) if c.size() >= 2 else 0
		var luci: Array = []
		var celle := {}
		for l in (v.get("luci", []) as Array):
			if not l is Dictionary or str(l.get("id", "")) == "":
				continue
			luci.append(str(l["id"]))
			var ce: Array = l.get("cella", []) if l.get("cella") is Array else []
			if ce.size() >= 2 and int(ce[0]) >= 0 and int(ce[1]) >= 0:
				# in VPX una cella tiene UNA luce: l'ultima vince (m_pgridData[gridIndex] = i + 1)
				celle[int(ce[1]) * w + int(ce[0])] = luci.size() - 1
		var s := {
			"nome": str(v.get("nome", "")), "intervallo": maxi(1, int(v.get("intervallo", 25))),
			"momento": _momento_sequenza(v), "w": w, "h": h, "cx": cx, "cy": cy,
			"adjx": absi(floori(float(w) / 2.0) - cx), "adjy": absi(floori(float(h) / 2.0) - cy),
			"luci": luci, "celle": celle, "chiamate": (v.get("chiamate", []) as Array),
			"coda": [], "testa": 0, "coda_i": 0, "in_corso": false, "in_pausa": false,
			"anim": 0, "coda_lun": 0, "pausa_val": 0, "ripetizioni": 1, "passo": maxi(1, int(v.get("intervallo", 25))),
			"prossimo": 0.0, "tr1": _traccia(), "tr2": _traccia(), "tr3": _traccia(), "tr4": _traccia()}
		for i in CODA_MAX:
			s["coda"].append({})
		_seq.append(s)
	return _seq.size()

func ha_sequenze() -> bool:
	return not _seq.is_empty()

## Il momento che decide gli avvii di una sequenza: la prima chiamata che NON sta in una Sub `<Seq>_PlayDone` (quelle
## partono solo a fine sequenza). Se la sequenza ha solo quelle, vale la prima chiamata.
static func _momento_sequenza(v: Dictionary) -> String:
	var primo := ""
	var primo_qualsiasi := ""
	for ch in (v.get("chiamate", []) as Array):
		if not ch is Dictionary:
			continue
		if primo_qualsiasi == "":
			primo_qualsiasi = str(ch.get("momento", ""))
		if bool(ch.get("playdone", false)):
			continue
		primo = str(ch.get("momento", ""))
		break
	return primo if primo != "" else primo_qualsiasi

## Stato di una luce secondo le sequenze: 1 accesa, 0 spenta, -1 = nessuna sequenza la tocca (valgono le regole).
func stato(id: String) -> int:
	return int(_stato.get(id, -1))

## Nomi delle sequenze del tavolo.
func nomi() -> Array:
	return _seq.map(func(s): return str(s["nome"]))

## Quante luci del tavolo comandano le sequenze (in tutto).
func luci_totali() -> int:
	var n := 0
	for s in _seq:
		n += (s["luci"] as Array).size()
	return n

## Sequenza che sta suonando adesso (-1 = nessuna).
func in_corso() -> int:
	return _seq.filter(func(s): return bool(s["in_corso"])).size()

## Il gioco chiama questo una volta per fotogramma: `fuori_partita` = attesa/fine partita (modo attesa),
## `tilt` = il tavolo è in tilt (la sequenza «tilt» parte una volta).
func passo(dt_ms: float, fuori_partita: bool, tilt: bool) -> void:
	if _seq.is_empty():
		return
	avanza(dt_ms)
	if da_script:
		return
	if fuori_partita and not _attesa:
		_attesa = true
		avvia_momento("attesa")
	elif not fuori_partita and _attesa:
		_attesa = false
		ferma_momento("attesa")
	# `<Sequenza>_PlayDone` dello script: quando una sequenza ha finito la coda VPX chiama la sua Sub PlayDone, che
	# rimette in coda SOLO le proprie chiamate (non tutte quelle del momento): qui si riavvia quella sequenza.
	if not _finiti.is_empty():
		var finite := _finiti.duplicate()
		_finiti.clear()
		for n in finite:
			riavvia(str(n))
	if tilt and not _tilt:
		_tilt = true
		avvia_momento("tilt")
	elif not tilt and _tilt:
		_tilt = false
		ferma_momento("tilt")          # come «DisableTable False»: StopPlay e le luci tornano come prima

## Comando dello script vero (LightSeq.Play / StopPlay): trova la sequenza senza badare alle maiuscole.
func comanda(nome: String, metodo: String, args: Array) -> void:
	var nl := nome.to_lower()
	for s in _seq:
		if str(s.get("nome", "")).to_lower() != nl:
			continue
		if metodo == "stopplay":
			_stop_play(s)
		elif metodo == "play" and args.size() >= 5:
			_accoda(s, int(args[0]), int(args[1]), int(args[2]), int(args[3]), maxi(1, int(args[4])))
		return

## Avanza l'orologio e fa girare le animazioni (passi deterministici di `update_interval` ms).
func avanza(dt_ms: float) -> void:
	_now += dt_ms
	for s in _seq:
		_avanza(s)

## Mette in coda TUTTE le chiamate di un momento nell'ordine dello script (quelle dentro `<Seq>_PlayDone` NO: quelle
## partono solo alla fine della sequenza, `riavvia`). Restituisce quante ne ha accodate.
func avvia_momento(momento: String) -> int:
	var fatte := 0
	for s in _seq:
		var n := 0
		for ch in (s["chiamate"] as Array):
			if str(ch.get("momento", "")) != momento or bool(ch.get("playdone", false)):
				continue
			n += _lancia(s, ch)
		if n > 0:
			fatte += n
			_conta_avvio(momento, str(s["nome"]))
	return fatte

## `<Sequenza>_PlayDone` dello script: rimette in coda le chiamate che riavviano il programma di `nome_finita`
## (regola generale: sono quelle dentro la sua Sub PlayDone, o in una Sub che essa chiama). Restituisce quante ne ha
## accodate.
func riavvia(nome_finita: String) -> int:
	var fatte := 0
	for s in _seq:
		var n := 0
		for ch in (s["chiamate"] as Array):
			if not ((ch.get("riavvii", []) as Array).has(nome_finita)):
				continue
			n += _lancia(s, ch)
		if n > 0:
			fatte += n
			_conta_avvio(str(s.get("momento", "")), str(s["nome"]))
	return fatte

## Accoda una chiamata con il passo giusto (`UpdateInterval` della chiamata, altrimenti l'`update_interval` del pezzo:
## in VPX `Play` salva `m_d.m_updateinterval` nella voce di coda). 1 se è partita, 0 se no.
func _lancia(s: Dictionary, ch: Dictionary) -> int:
	var anim := int(ch.get("anim", -1))
	if anim < 0:
		return 0
	var iv := int(ch.get("intervallo", 0))
	if iv <= 0:
		iv = int(s["intervallo"])
	if not _accoda(s, anim, int(ch.get("coda", 0)), int(ch.get("ripeti", 1)), int(ch.get("pausa", 0)),
			maxi(1, iv)):
		return 0
	return 1

func _conta_avvio(momento: String, nome: String) -> void:
	var k := momento + "|" + nome
	if not _avvii.has(k):
		_avvii[k] = {"momento": momento, "nome": nome, "avvii": 0, "passi": 0}
	_avvii[k]["avvii"] = int(_avvii[k]["avvii"]) + 1

## StopPlay su tutte le sequenze che hanno chiamate di quel momento (le luci tornano allo stato di prima).
func ferma_momento(momento: String) -> void:
	for s in _seq:
		if _ha_momento(s, momento):
			_stop_play(s)

## R10E (07/12/2026): UN EVENTO DELLE REGOLE (colpo su un pezzo, banco completato, jackpot, multiball, pallina extra,
## salva-pallina, bonus di fine pallina…): mette in coda le chiamate che lo script del tavolo fa per quell'evento, con i
## parametri letti (stessa coda di VPX: se una sequenza sta già suonando, l'effetto aspetta il suo turno). Come per il
## tilt, quando la coda finisce la sequenza si ferma e le luci tornano allo stato delle REGOLE (`_stop_play`).
## Le sequenze del MODO ATTESA non c'entrano: quelle le decide `passo` con «attesa».
## Restituisce quante chiamate ha accodato.
func avvia_evento(evento: String) -> int:
	if evento == "":
		return 0
	var fatte := 0
	for s in _seq:
		var n := 0
		for ch in (s["chiamate"] as Array):
			if not ((ch.get("eventi", []) as Array).has(evento)):
				continue
			if int(ch.get("anim", -1)) < 0:
				_stop_play(s)                       # «StopPlay»: la sequenza si ferma, le luci tornano alle regole
				n += 1
				continue
			if _lancia(s, ch) > 0:
				n += 1
				_conta_effetto(evento, str(s["nome"]), str(ch.get("nome", "")))
		fatte += n
	return fatte

func _conta_effetto(evento: String, nome: String, anim: String) -> void:
	var k := evento + "|" + nome + "|" + anim
	if not _effetti.has(k):
		_effetti[k] = {"evento": evento, "nome": nome, "anim": anim, "avvii": 0, "passi": 0}
	_effetti[k]["avvii"] = int(_effetti[k]["avvii"]) + 1

## R10E: righe degli effetti delle regole andati in scena (una per evento/sequenza/animazione, con gli avvii).
func rapporto_effetti() -> Array:
	var out: Array = []
	var chiavi: Array = _effetti.keys()
	chiavi.sort()
	for k in chiavi:
		var v: Dictionary = _effetti[k]
		out.append({"evento": str(v["evento"]), "nome": str(v["nome"]), "anim": str(v["anim"]),
			"avvii": int(v["avvii"]), "passi": int(_ultimo_passi.get(str(v["nome"]), 0))})
	return out

## Riga di prova di un effetto: «LUCI_SEQ effetto evento=… seq=… anim=… avvii=… passi=…».
func riga_effetto(v: Dictionary) -> String:
	return "LUCI_SEQ effetto evento=%s seq=%s anim=%s avvii=%d passi=%d" % [v["evento"], v["nome"], v["anim"],
		int(v["avvii"]), int(v["passi"])]

## Nomi delle sequenze che hanno appena finito la coda (e si sono fermate da sole): si svuota leggendolo.
func prendi_finiti() -> Array:
	var out := _finiti.duplicate()
	_finiti.clear()
	return out

## Righe per il rapporto e le prove: una per sequenza e momento, con i passi fatti (TOTALE di tutte le esecuzioni).
## `passi/avvii` = passi di un'esecuzione media; il conto di VPX è un passo ogni `update_interval` ms
## (`lightseq.cpp`: `m_timeNextUpdate += m_updateRate`), quindi 1 s a 25 ms = 40 passi.
func rapporto() -> Array:
	var out: Array = []
	var chiavi: Array = _avvii.keys()
	chiavi.sort()
	for k in chiavi:
		var v: Dictionary = _avvii[k]
		out.append({"momento": str(v["momento"]), "nome": str(v["nome"]), "avvii": int(v["avvii"]),
			"passi": int(_ultimo_passi.get(str(v["nome"]), 0))})
	return out

## Riga di prova: «LUCI_SEQ momento=… nome=… passi=…».
func riga_rapporto(v: Dictionary) -> String:
	return "LUCI_SEQ momento=%s nome=%s passi=%d avvii=%d" % [v["momento"], v["nome"], int(v["passi"]), int(v["avvii"])]

# ================================================================ animazione (UpdateAnimation di lightseq.cpp)
func _avanza(s: Dictionary) -> void:
	if bool(s["in_corso"]):
		var guardia := 0
		while _now >= float(s["prossimo"]) and bool(s["in_corso"]):
			guardia += 1
			if guardia > 200000:      # sicurezza: un passo 0 non deve bloccare il gioco (VPX non lo avrebbe)
				s["prossimo"] = _now + 1.0
				break
			if not bool(s["in_pausa"]):
				s["prossimo"] = float(s["prossimo"]) + float(s["passo"])
				var f1 := _processa(s, s["tr1"], true)
				var f2 := _processa(s, s["tr2"], true)
				var f3 := _processa(s, s["tr3"], false)
				var f4 := _processa(s, s["tr4"], false)
				passi += 1
				_ultimo_passi[str(s["nome"])] = int(_ultimo_passi.get(str(s["nome"]), 0)) + 1
				if f1 and f2 and f3 and f4:
					# la sequenza ha finito: pausa del valore indicato (o un passo), come VPX
					s["prossimo"] = _now + maxf(float(s["passo"]), float(s["pausa_val"]))
					s["in_pausa"] = true
			else:
				s["ripetizioni"] = int(s["ripetizioni"]) - 1
				if int(s["ripetizioni"]) != 0:
					_prepara_tracce(s, int(s["anim"]), int(s["coda_lun"]), int(s["ripetizioni"]), int(s["pausa_val"]))
				else:
					s["coda_i"] = (int(s["coda_i"]) + 1) % CODA_MAX
					s["in_corso"] = false
					if int(s["testa"]) == int(s["coda_i"]):
						_stop_play(s)
						_finiti.append(str(s["nome"]))
	else:
		# c'è qualcosa in coda? (parte al fotogramma dopo, come UpdateAnimation di VPX)
		if int(s["testa"]) != int(s["coda_i"]):
			var q: Dictionary = (s["coda"] as Array)[int(s["coda_i"])]
			if q.is_empty():
				s["coda_i"] = (int(s["coda_i"]) + 1) % CODA_MAX
				return
			s["passo"] = maxi(1, int(q["passo"]))
			_prepara_tracce(s, int(q["anim"]), int(q["coda"]), int(q["ripeti"]), int(q["pausa"]))

## Play: mette la chiamata in coda (o accende/spegne tutto subito, come VPX). False se la coda è piena.
func _accoda(s: Dictionary, anim: int, coda: int, ripeti: int, pausa: int, passo: int) -> bool:
	if coda < 0:
		coda = 0
	if ripeti <= 0:
		ripeti = 1
	if pausa < 0:
		pausa = 0
	if anim == SEQ_ALL_ON:
		_tutte(s, true)
		return true
	if anim == SEQ_ALL_OFF:
		_tutte(s, false)
		return true
	var nh := (int(s["testa"]) + 1) % CODA_MAX
	if nh == int(s["coda_i"]):
		return false                      # coda piena: VPX restituisce E_FAIL (la chiamata si perde)
	(s["coda"] as Array)[int(s["testa"])] = {"anim": anim, "coda": coda, "ripeti": ripeti, "pausa": pausa, "passo": passo}
	s["testa"] = nh
	return true

## StopPlay: coda svuotata e luci di nuovo come prima (le regole di luce tornano a decidere).
func _stop_play(s: Dictionary) -> void:
	s["in_corso"] = false
	s["in_pausa"] = false
	s["tr1"] = _traccia()
	s["tr2"] = _traccia()
	s["tr3"] = _traccia()
	s["tr4"] = _traccia()
	s["testa"] = 0
	s["coda_i"] = 0
	for i in CODA_MAX:
		(s["coda"] as Array)[i] = {}
	for id in (s["luci"] as Array):
		_stato.erase(str(id))
	versione += 1

## SetupTracers di VPX (chiamato «traccia» = _tracer del .h). Gli «Off» sono i «On» + 1 (motore_vpx/nomi_script.gd): sempre
## due traccianti, quello della coda che spegne in ritardo.
func _prepara_tracce(s: Dictionary, anim: int, coda: int, ripeti: int, pausa: int) -> void:
	var inverso := false
	s["in_corso"] = false
	s["in_pausa"] = false
	var t1 := _traccia()
	var t2 := _traccia()
	var t3 := _traccia()
	var t4 := _traccia()
	s["anim"] = anim
	s["coda_lun"] = coda
	s["ripetizioni"] = ripeti
	s["pausa_val"] = pausa
	var w := int(s["w"])
	var h := int(s["h"])
	var cx := int(s["cx"])
	var cy := int(s["cy"])
	var adjx := int(s["adjx"])
	var adjy := int(s["adjy"])
	var tl := coda
	var rp := ripeti
	var ps := pausa
	var a := anim
	if a >= 1 and a <= 84 and a % 2 == 0:
		inverso = true
		a -= 1                            # «Off» = «On» + 1: stessa geometria, la coda fa da guida
	var metax := floori(float(w) / 2.0)
	var metay := floori(float(h) / 2.0)
	match a:
		SEQ_BLINKING:
			t1["type"] = E_SEQ_BLINK
			t1["length"] = tl
			tl = 0
			t1["frame_count"] = 2
		SEQ_RANDOM:
			t1["type"] = E_SEQ_RANDOM
			t1["length"] = tl
			t1["frame_count"] = floori(float(ps) / float(maxi(1, int(s["passo"]))))
			tl = 0
			rp = 1
			ps = 0
			s["coda_lun"] = tl
			s["ripetizioni"] = rp
			s["pausa_val"] = ps
		1:                                # SeqUpOn: dal basso verso l'alto
			_linea(t1, 0.0, 1.0, float(h - 1), 0.0, 0.0, -1.0, w, h)
		3:                                # SeqDownOn: dall'alto verso il basso
			_linea(t1, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, w, h)
		5:                                # SeqRightOn: da sinistra a destra
			_linea(t1, 0.0, 0.0, 0.0, 1.0, 1.0, 0.0, h, w)
			tl = floori(float(tl) / 2.0)
		7:                                # SeqLeftOn: da destra a sinistra
			_linea(t1, float(w - 1), 0.0, 0.0, 1.0, -1.0, 0.0, h, w)
			tl = floori(float(tl) / 2.0)
		9:                                # SeqDiagUpRightOn
			_linea(t1, 0.0, 0.5, float(h - 1), 1.0, 0.0, -1.0, w * 2, h + w * 2)
		11:                               # SeqDiagUpLeftOn
			_linea(t1, float(w - 1), -0.5, float(h - 1), 1.0, 0.0, -1.0, w * 2, h + w * 2)
		13:                               # SeqDiagDownRightOn
			_linea(t1, 0.0, 0.5, 0.0, -1.0, 0.0, 1.0, w * 2, h + w * 2)
		15:                               # SeqDiagDownLeftOn
			_linea(t1, float(w - 1), -0.5, 0.0, -1.0, 0.0, 1.0, w * 2, h + w * 2)
		17:                               # SeqMiddleOutHorizOn
			_linea(t1, float(cx - 1), 0.0, 0.0, 1.0, -1.0, 0.0, h, metax + adjx)
			_linea(t2, float(cx), 0.0, 0.0, 1.0, 1.0, 0.0, h, metax + adjx)
			tl = floori(float(tl) / 4.0)
		19:                               # SeqMiddleInHorizOn
			var effx := float(metax + adjx)
			_linea(t1, float(cx) - effx, 0.0, 0.0, 1.0, 1.0, 0.0, h, int(effx) + 1)
			_linea(t2, float(cx) + effx, 0.0, 0.0, 1.0, -1.0, 0.0, h, int(effx))
			tl = floori(float(tl) / 4.0)
		21:                               # SeqMiddleOutVertOn
			_linea(t1, 0.0, 1.0, float(cy - 1), 0.0, 0.0, -1.0, w, metay + adjy)
			_linea(t2, 0.0, 1.0, float(cy), 0.0, 0.0, 1.0, w, metay + adjy)
			tl = floori(float(tl) / 2.0)
		23:                               # SeqMiddleInVertOn
			var effy := float(metay + adjy)
			_linea(t1, 0.0, 1.0, float(cy) - effy, 0.0, 0.0, 1.0, w, int(effy) + 1)
			_linea(t2, 0.0, 1.0, float(cy) + effy, 0.0, 0.0, -1.0, w, int(effy))
			tl = floori(float(tl) / 2.0)
		25:                               # SeqStripe1HorizOn
			_linea(t1, 0.0, 0.0, float(cy - 1), -1.0, 1.0, 0.0, metay + adjy, w)
			_linea(t2, float(w - 1), 0.0, float(cy), 1.0, -1.0, 0.0, metay + adjy, w)
			tl = floori(float(tl) / 2.0)
		27:                               # SeqStripe2HorizOn
			_linea(t1, float(w - 1), 0.0, float(cy - 1), -1.0, -1.0, 0.0, metay + adjy, w)
			_linea(t2, 0.0, 0.0, float(cy), 1.0, 1.0, 0.0, metay + adjy, w)
			tl = floori(float(tl) / 2.0)
		29:                               # SeqStripe1VertOn
			_linea(t1, float(cx - 1), -1.0, float(h - 1), 0.0, 0.0, -1.0, metax + adjx, h)
			_linea(t2, float(cx), 1.0, 0.0, 0.0, 0.0, 1.0, metax + adjx, h)
		31:                               # SeqStripe2VertOn
			_linea(t1, float(cx - 1), -1.0, 0.0, 0.0, 0.0, 1.0, metax + adjx, h)
			_linea(t2, float(cx), 1.0, float(h - 1), 0.0, 0.0, -1.0, metax + adjx, h)
		33:                               # SeqHatch1HorizOn
			_linea(t1, 0.0, 0.0, 0.0, 2.0, 1.0, 0.0, metay, w)
			_linea(t2, float(w - 1), 0.0, 1.0, 2.0, -1.0, 0.0, metay, w)
			tl = floori(float(tl) / 2.0)
		35:                               # SeqHatch2HorizOn
			_linea(t1, float(w - 1), 0.0, 0.0, 2.0, -1.0, 0.0, metay, w)
			_linea(t2, 0.0, 0.0, 1.0, 2.0, 1.0, 0.0, metay, w)
			tl = floori(float(tl) / 2.0)
		37:                               # SeqHatch1VertOn
			_linea(t1, 0.0, 2.0, float(h - 1), 0.0, 0.0, -1.0, metax, h)
			_linea(t2, 1.0, 2.0, 0.0, 0.0, 0.0, 1.0, metax, h)
		39:                               # SeqHatch2VertOn
			_linea(t1, 0.0, 2.0, 0.0, 0.0, 0.0, 1.0, metax, h)
			_linea(t2, 1.0, 2.0, float(h - 1), 0.0, 0.0, -1.0, metax, h)
		41:                               # SeqCircleOutOn
			t1["type"] = E_SEQ_CIRCLE
			t1["radius"] = 0.0
			t1["step_radius"] = 1.0
			t1["x"] = float(cx)
			t1["y"] = float(cy)
			t1["frame_count"] = metax + adjx + metay + adjy
		43:                               # SeqCircleInOn
			t1["type"] = E_SEQ_CIRCLE
			t1["radius"] = float(metax + adjx + metay + adjy)
			t1["step_radius"] = -1.0
			t1["x"] = float(cx)
			t1["y"] = float(cy)
			t1["frame_count"] = metax + adjx + metay + adjy
		45:                               # SeqClockRightOn
			_radar(t1, 0.0, 1.0, false, float(cx), float(cy), metax + adjx + metay + adjy, 360)
		47:                               # SeqClockLeftOn
			_radar(t1, 0.0, -1.0, false, float(cx), float(cy), metax + adjx + metay + adjy, 360)
		49:                               # SeqRadarRightOn
			_radar(t1, 270.0, 1.0, false, float(cx), float(h - 1), h + w + adjy + adjx, 180)
		51:                               # SeqRadarLeftOn
			_radar(t1, 90.0, -1.0, false, float(cx), float(h - 1), h + w + adjy + adjx, 180)
		53:                               # SeqWiperRightOn
			_radar(t1, 270.0, -1.0, false, float(cx), 0.0, h + w + adjy + adjx, 180)
		55:                               # SeqWiperLeftOn
			_radar(t1, 90.0, 1.0, false, float(cx), 0.0, h + w + adjy + adjx, 180)
		57:                               # SeqFanLeftUpOn
			_radar(t1, 180.0, -1.0, false, 0.0, float(cy), h + w + adjy + adjx, 180)
		59:                               # SeqFanLeftDownOn
			_radar(t1, 0.0, 1.0, false, 0.0, float(cy), h + w + adjy + adjx, 180)
		61:                               # SeqFanRightUpOn
			_radar(t1, 180.0, -1.0, true, float(w - 1), float(cy), h + w + adjy + adjx, 180)
		63:                               # SeqFanRightDownOn
			_radar(t1, 0.0, 1.0, true, float(w - 1), float(cy), h + w + adjy + adjx, 180)
		65:                               # SeqArcBottomLeftUpOn
			_radar(t1, 90.0, -1.0, false, 0.0, float(h - 1), h + w, 90)
		67:                               # SeqArcBottomLeftDownOn
			_radar(t1, 0.0, 1.0, false, 0.0, float(h - 1), h + w, 90)
		69:                               # SeqArcBottomRightUpOn
			_radar(t1, 90.0, 1.0, true, float(w - 1), float(h - 1), h + w, 90)
		71:                               # SeqArcBottomRightDownOn
			_radar(t1, 180.0, -1.0, true, float(w - 1), float(h - 1), h + w, 90)
		73:                               # SeqArcTopLeftUpOn
			_radar(t1, 180.0, -1.0, false, 0.0, 0.0, h + w, 90)
		75:                               # SeqArcTopLeftDownOn
			_radar(t1, 90.0, 1.0, false, 0.0, 0.0, h + w, 90)
		77:                               # SeqArcTopRightUpOn
			_radar(t1, 0.0, 1.0, true, float(w - 1), 0.0, h + w, 90)
		79:                               # SeqArcTopRightDownOn
			_radar(t1, 90.0, -1.0, true, float(w - 1), 0.0, h + w, 90)
		81:                               # SeqScrewRightOn (due traccianti, avvitando)
			_radar(t1, 0.0, 1.0, false, float(cx), float(cy - 1), metay + adjy + metax + adjx, 180)
			_radar(t2, 179.0, 1.0, false, float(cx), float(cy), metay + adjy + metax + adjx, 180)
		83:                               # SeqScrewLeftOn
			_radar(t1, 0.0, -1.0, false, float(cx), float(cy - 1), metay + adjy + metax + adjx, 180)
			_radar(t2, 179.0, -1.0, false, float(cx), float(cy), metay + adjy + metax + adjx, 180)
		_:
			# animazione sconosciuta: scade in un fotogramma e si passa alla successiva (default di VPX)
			t1["length"] = 0
			t1["frame_count"] = 1
			tl = 0
			rp = 1
			ps = 0
	s["coda_lun"] = tl
	s["ripetizioni"] = rp
	s["pausa_val"] = ps
	t1["delay"] = 0
	t2["delay"] = 0
	t3["delay"] = 0
	t4["delay"] = 0
	if tl != 0:
		# la «coda»: lo stesso tracciante, in ritardo di `tail_length` passi (spegne quello che il capo accende)
		t3 = t1.duplicate(true)
		t3["delay"] = tl
		t4 = t2.duplicate(true)
		t4["delay"] = tl
	if inverso:
		var t := t3
		t3 = t1
		t1 = t
		var u := t4
		t4 = t2
		t2 = u
	s["tr1"] = t1
	s["tr2"] = t2
	s["tr3"] = t3
	s["tr4"] = t4
	s["in_corso"] = true
	s["prossimo"] = _now + float(s["passo"])

## ProcessTracer di VPX: un passo del tracciante. True = ha finito.
func _processa(s: Dictionary, t: Dictionary, acceso: bool) -> bool:
	var rc := false
	if int(t["type"]) == E_SEQ_NULL:
		return true
	if int(t["delay"]) == 0:
		match int(t["type"]):
			E_SEQ_BLINK:
				var fc := int(t["frame_count"])
				t["frame_count"] = fc - 1
				match fc:
					2:
						_tutte(s, true if int(t["length"]) <= 0 else false)
						s["prossimo"] = _now + float(s["pausa_val"])
					1:
						_tutte(s, false if int(t["length"]) <= 0 else true)
						s["prossimo"] = _now + float(s["pausa_val"])
					0:
						rc = true
			E_SEQ_RANDOM:
				var n := (s["luci"] as Array).size()
				for i in int(t["length"]):
					var scelta := mini(n - 1, int(float(n) * _rng.randf()))
					var st := _stato_elemento(s, scelta)
					_elemento(s, scelta, not st)
				t["frame_count"] = int(t["frame_count"]) - 1
				if int(t["frame_count"]) == 0:
					t["type"] = E_SEQ_NULL
					rc = true
			E_SEQ_LINE:
				var x := float(t["x"])
				var y := float(t["y"])
				for i in int(t["length"]):
					_verifica(s, int(x), int(y), acceso)
					x += float(t["process_step_x"])
					y += float(t["process_step_y"])
				t["frame_count"] = int(t["frame_count"]) - 1
				if int(t["frame_count"]) == 0:
					t["type"] = E_SEQ_NULL
					rc = true
				else:
					t["x"] = float(t["x"]) + float(t["step_x"])
					t["y"] = float(t["y"]) + float(t["step_y"])
			E_SEQ_CIRCLE:
				# 720 passi (un giro di 0,5° ciascuno), come VPX: si accende tutto l'anello del raggio
				for fi in 720:
					var ang := (PI * 2.0 / 360.0) * (float(fi) / 2.0)
					var x := float(t["x"]) + sin(ang) * float(t["radius"])
					var y := float(t["y"]) - cos(ang) * float(t["radius"])
					_verifica(s, int(x), int(y), acceso)
				t["frame_count"] = int(t["frame_count"]) - 1
				if int(t["frame_count"]) == 0:
					t["type"] = E_SEQ_NULL
					rc = true
				else:
					t["radius"] = float(t["radius"]) + float(t["step_radius"])
			E_SEQ_RADAR:
				var ang0 := float(t["angle"]) * (PI * 2.0 / 360.0)
				var sa := float(t["step_angle"])
				var ang2 := (float(t["angle"]) + sa * 0.25) * (PI * 2.0 / 360.0)
				var ang3 := (float(t["angle"]) + sa * 0.5) * (PI * 2.0 / 360.0)
				var ang4 := (float(t["angle"]) + sa * 0.75) * (PI * 2.0 / 360.0)
				var sn := sin(ang0)
				var cs := cos(ang0)
				var sn2 := sin(ang2)
				var cs2 := cos(ang2)
				var sn3 := sin(ang3)
				var cs3 := cos(ang3)
				var sn4 := sin(ang4)
				var cs4 := cos(ang4)
				for i in int(t["length"]):
					var fi := -float(i) if bool(t["radius_neg"]) else float(i)
					_verifica(s, int(float(t["x"]) + sn * fi), int(float(t["y"]) - cs * fi), acceso)
					_verifica(s, int(float(t["x"]) + sn2 * fi), int(float(t["y"]) - cs2 * fi), acceso)
					_verifica(s, int(float(t["x"]) + sn3 * fi), int(float(t["y"]) - cs3 * fi), acceso)
					_verifica(s, int(float(t["x"]) + sn4 * fi), int(float(t["y"]) - cs4 * fi), acceso)
				t["frame_count"] = int(t["frame_count"]) - 1
				if int(t["frame_count"]) == 0:
					t["type"] = E_SEQ_NULL
					rc = true
				else:
					t["angle"] = float(t["angle"]) + sa
					if float(t["angle"]) >= 360.0:
						t["angle"] = float(t["angle"]) - 360.0
					if float(t["angle"]) < 0.0:
						t["angle"] = float(t["angle"]) + 360.0
			_:
				rc = true
	else:
		t["delay"] = int(t["delay"]) - 1
	return rc

# ================================================================ luci
## SetAllLightsToState
func _tutte(s: Dictionary, acceso: bool) -> void:
	for i in (s["luci"] as Array).size():
		_elemento(s, i, acceso)

## SetElementToState
func _elemento(s: Dictionary, indice: int, acceso: bool) -> void:
	var luci: Array = s["luci"]
	if indice < 0 or indice >= luci.size():
		return
	var id := str(luci[indice])
	var nuovo := 1 if acceso else 0
	if int(_stato.get(id, -1)) != nuovo:
		_stato[id] = nuovo
		versione += 1

## GetElementState (0 spenta, 1 accesa)
func _stato_elemento(s: Dictionary, indice: int) -> bool:
	var luci: Array = s["luci"]
	if indice < 0 or indice >= luci.size():
		return false
	return int(_stato.get(str(luci[indice]), 0)) != 0

## VerifyAndSetGridElement
func _verifica(s: Dictionary, x: int, y: int, acceso: bool) -> bool:
	if x < 0 or x >= int(s["w"]) or y < 0 or y >= int(s["h"]):
		return false
	var idx := int((s["celle"] as Dictionary).get(y * int(s["w"]) + x, -1))
	if idx >= 0:
		_elemento(s, idx, acceso)
	return true

# ================================================================ aiutanti
static func _traccia() -> Dictionary:
	return {"type": E_SEQ_NULL, "delay": 0, "length": 0, "frame_count": 0, "x": 0.0, "step_x": 0.0,
		"process_step_x": 0.0, "y": 0.0, "step_y": 0.0, "process_step_y": 0.0, "radius": 0.0, "step_radius": 0.0,
		"radius_neg": false, "angle": 0.0, "step_angle": 0.0}

## Un tracciante «linea»: (x, processStepX, y, processStepY, stepX, stepY, lunghezza, fotogrammi).
static func _linea(t: Dictionary, x: float, psx: float, y: float, psy: float, sx: float, sy: float, lung: int, fot: int) -> void:
	t["type"] = E_SEQ_LINE
	t["x"] = x
	t["step_x"] = sx
	t["process_step_x"] = psx
	t["y"] = y
	t["step_y"] = sy
	t["process_step_y"] = psy
	t["length"] = lung
	t["frame_count"] = fot

## Un tracciante «radar» (angolo in gradi, come VPX).
static func _radar(t: Dictionary, angolo: float, passo_angolo: float, raggio_neg: bool, x: float, y: float, lung: int, fot: int) -> void:
	t["type"] = E_SEQ_RADAR
	t["angle"] = angolo
	t["step_angle"] = passo_angolo
	t["radius_neg"] = raggio_neg
	t["x"] = x
	t["y"] = y
	t["length"] = lung
	t["frame_count"] = fot

func _ha_momento(s: Dictionary, momento: String) -> bool:
	for ch in (s["chiamate"] as Array):
		if bool(ch.get("playdone", false)):
			continue                      # parte alla fine della sequenza, non con il modo
		if str(ch.get("momento", "")) == momento:
			return true
	return false
