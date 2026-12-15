# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## MODALITA A BATTAGLIE (R10H, 07/12/2026): le «battaglie» lette dallo script di un tavolo importato (chiave
## `desc["modalita_tavolo"]`, vedi editor/regole_script_vpx.gd) qui diventano GIOCABILI. Non è un caso di un solo tavolo:
## i dati vengono tutti dalla descrizione del tavolo, qui non c'è scritto il nome di un tavolo, di un pezzo o di una Sub
## (D-029).
##
## La macchina a stati è quella dello script, con i suoi tre valori letti:
##   0 «da fare» · «pronta» · «vinta» (i due valori si ricavano dal corpo: `stato.valori.pronta` / `stato.valori.vinta`);
##   una battaglia ALLA VOLTA è in corso (`attiva`), una alla volta è pronta (`pronta`).
## Cosa fa:
##   - all'inizio partita e dopo ogni vittoria SCEGLIE A CASO una battaglia non vinta fra quelle che hanno un obiettivo,
##     la mette «pronta» e accende le luci «pronta» (lampeggianti). La scelta a caso è la NOSTRA: il generatore dello
##     script non è riproducibile (`RND`), ma il comportamento («una battaglia non ancora vinta, a caso») è lo stesso, ed è
##     dichiarato (`scelta_caso`) dal lettore;
##   - il colpo sul pezzo d'avvio letto (una buca) con una battaglia pronta e nessuna in corso la fa partire DOPO il
##     ritardo letto: luci obiettivo a 2, contatore a 0, salva-pallina dei secondi letti, luci «pronta» spente;
##   - un evento dei pezzi della battaglia in corso fa avanzare il contatore (le altre battaglie non avanzano), oppure —
##     per le battaglie «a luci» — spegne LA SUA luce obiettivo (il legame pezzo→luce è letto dallo script, dentro il caso
##     della battaglia) e dà i punti di quel caso; alla soglia letta (o con tutte le luci obiettivo spente) la
##     battaglia è VINTA: stato 1, vinte+1, luce di stato 1, luci obiettivo spente e subito una nuova battaglia pronta;
##   - dopo 4/9/14 vinte (i numeri letti) parte la battaglia «maggiore» (wizard): si annuncia da sola, fa le azioni lette
##     (multiball, jackpot) e FINISCE A FINE PALLINA, senza una soglia inventata (nello script non ha un controllo di
##     vittoria);
##   - a fine pallina la battaglia in corso non vinta torna «da fare», le «pronte» tornano 0 e si sceglie di nuovo (è
##     quello che fanno la routine di fine pallina e quella della scelta nello script);
##   - una battaglia senza obiettivo scritto NON si sceglie e lo si dichiara (mai un tavolo muto).
## Quello che il nostro motore non sa fare (lampi, illuminazione generale, oggetti del tavolo, sequenze di luce) NON si
## inventa: è già dichiarato dal lettore in `non_agganciate` e resta tale.
class_name ModalitaBattaglie
extends RefCounted

## La chiave della descrizione del tavolo (la stessa di RegoleScriptVPX.CHIAVE_MODALITA).
const CHIAVE := "modalita_tavolo"

## La partita (RegoleBase): punti, messaggi, effetti, multiball, salva-pallina.
var regole: Node

var _d := {}                          # la voce modalita_tavolo del tavolo ({} = il tavolo non ne ha)
var _battaglie := {}                  # n -> la voce della battaglia (copia: non si tocca la descrizione)
var _eventi := {}                     # n -> {"id|evento": true} i pezzi che fanno avanzare quella battaglia
var _avvio_eventi := {}               # {"id|evento": true} i pezzi che fanno partire la battaglia pronta
var _avvio := {}                      # la voce dell'avvio (ritardo, pezzi, condizione)
var _ball_save := {}                  # il salva-pallina letto all'avvio ({} = non c'è)
var _wizards: Array = []              # [{n, dopo_vittorie, avvio, azioni}]
var _stato_luci_voci: Array = []      # [{battaglia, luce}] le luci di stato (una per battaglia, a volte due)
var _luci_pronta: Array = []          # gli id delle luci «pronta»
var _luci_obiettivo := {}             # n -> [id luce]
var _normale_max := 0                 # il numero più alto che la scelta a caso dello script nomina (battaglie normali)
var _senza_obiettivo: Array = []      # i numeri delle battaglie senza obiettivo scritto (non si scelgono)
var _pronta_val := 2                  # il valore «pronta» letto
var _vinta_val := 1                   # il valore «vinta» letto

# ---------------------------------------------------------------- stato della partita
var stato := {}                       # n -> 0 da fare / «pronta» / «vinta»
var attiva := 0                       # la battaglia in corso (0 = nessuna)
var pronta := 0                       # la battaglia pronta (0 = nessuna)
var vinte := 0                        # quante battaglie vinte (come il contatore dello script)
var contatori := {}                   # n -> il valore del contatore della battaglia n
var attesa := false                   # l'avvio è prenotato (ritardo in corso)
var attesa_fino := 0.0                # quando parte (t + ritardo letto)
var attesa_n := 0                     # quale battaglia partirà
var ultima := 0                       # l'ultima battaglia finita (per chi ascolta gli effetti)
var _luci_lit := {}                   # n -> {id luce: true} le luci obiettivo ancora accese di quella battaglia

func _init(desc: Dictionary, r: Node) -> void:
	regole = r
	var m = desc.get(CHIAVE, {})
	if not m is Dictionary or (m as Dictionary).is_empty():
		return
	_d = m
	var st: Dictionary = _d.get("stato", {}) if _d.get("stato") is Dictionary else {}
	var valori: Dictionary = st.get("valori", {}) if st.get("valori") is Dictionary else {}
	_pronta_val = int(valori.get("pronta", 2))
	_vinta_val = int(valori.get("vinta", 1))
	_avvio = _d.get("avvio", {}) if _d.get("avvio") is Dictionary else {}
	for p in (_avvio.get("pezzi", []) as Array):
		if p is Dictionary and str(p.get("id", "")) != "":
			_avvio_eventi[str(p["id"]) + "|" + str(p.get("evento", ""))] = true
	if _d.get("ball_save") is Dictionary:
		_ball_save = _d["ball_save"]
	# le battaglie «maggiori» (wizard) PRIMA delle altre: il loro numero serve già per non confonderle con le battaglie
	# senza obiettivo (le wizard non hanno un obiettivo scritto ma si giocano lo stesso, fino a fine pallina)
	for w in (_d.get("wizard", []) as Array):
		if w is Dictionary and int(w.get("n", 0)) > 0:
			_wizards.append({"n": int(w["n"]), "dopo_vittorie": int(w.get("dopo_vittorie", 0)),
				"avvio": str(w.get("avvio", "")), "azioni": {}})
	# le battaglie: una voce per numero, con i suoi pezzi in un indice «pezzo|evento»
	for b in (_d.get("battaglie", []) as Array):
		if not b is Dictionary:
			continue
		var n := int(b.get("n", 0))
		if n <= 0:
			continue
		_battaglie[n] = b
		var ev := {}
		for p in (b.get("pezzi", []) as Array):
			if p is Dictionary and str(p.get("id", "")) != "":
				ev[str(p["id"]) + "|" + str(p.get("evento", ""))] = true
		_eventi[n] = ev
		var luci: Array = []
		for l in (b.get("luci_obiettivo", []) as Array):
			if str(l) != "" and not str(l) in luci:
				luci.append(str(l))
		_luci_obiettivo[n] = luci
		if str(b.get("tipo", "nessuna")) == "nessuna" and not _e_wizard(n):
			_senza_obiettivo.append(n)
	# le azioni lette (multiball, jackpot) stanno nella voce della battaglia «maggiore»
	for x in _wizards:
		var bz: Dictionary = _battaglie.get(int(x["n"]), {}) if _battaglie.get(int(x["n"]), {}) is Dictionary else {}
		if bz.get("azioni") is Dictionary:
			x["azioni"] = bz["azioni"]
	for e in (_d.get("luci_stato", []) as Array):
		if e is Dictionary and str(e.get("luce", "")) != "":
			_stato_luci_voci.append({"battaglia": int(e.get("battaglia", 0)), "luce": str(e["luce"])})
	for l in (_d.get("luci_pronta", []) as Array):
		if str(l) != "" and not str(l) in _luci_pronta:
			_luci_pronta.append(str(l))
	_normale_max = int(_d.get("battaglie_normali", 0))
	if _normale_max <= 0:
		for n2 in _battaglie:
			if not _e_wizard(int(n2)):
				_normale_max = maxi(_normale_max, int(n2))
	nuova_partita()

## Il tavolo ha una modalità a battaglie giocabile?
func valida() -> bool:
	return not _battaglie.is_empty()

# ---------------------------------------------------------------- luci
## Gli id delle luci che questa modalità governa (stato, «pronta», obiettivo): il gioco deve conoscerne lo stato.
func luci_governate() -> Array:
	var out: Array = []
	for e in _stato_luci_voci:
		if not str(e["luce"]) in out:
			out.append(str(e["luce"]))
	for l in _luci_pronta:
		if not str(l) in out:
			out.append(str(l))
	for n in _luci_obiettivo:
		for l2 in (_luci_obiettivo[n] as Array):
			if not str(l2) in out:
				out.append(str(l2))
	return out

## Lo stato delle luci della modalità ADESSO (id -> 0/1/2), come la routine delle luci dello script: le luci di stato
## mostrano lo stato della loro battaglia, quelle «pronta» lampeggiano (2) se una battaglia è pronta, le luci obiettivo
## sono accese (2) solo per la battaglia in corso e solo finché non sono state prese.
func stato_luci_gioco() -> Dictionary:
	var out := {}
	for n in _luci_obiettivo:
		for l in (_luci_obiettivo[n] as Array):
			out[str(l)] = 0
	for e in _stato_luci_voci:
		out[str(e["luce"])] = int(stato.get(int(e["battaglia"]), 0))
	for l2 in _luci_pronta:
		out[str(l2)] = _pronta_val if pronta != 0 else 0
	if attiva != 0:
		for l3 in (_luci_lit.get(attiva, {}) as Dictionary):
			out[str(l3)] = 2
	return out

# ---------------------------------------------------------------- partita e palline
func nuova_partita() -> void:
	stato = {}
	for n in _battaglie:
		stato[int(n)] = 0
	attiva = 0
	pronta = 0
	vinte = 0
	ultima = 0
	contatori = {}
	_luci_lit = {}
	attesa = false
	attesa_fino = 0.0
	attesa_n = 0

## Inizio pallina: la battaglia in corso non vinta torna «da fare», le «pronte» tornano 0 e si sceglie di nuovo (le due
## routine dello script: quella di fine pallina e quella della scelta).
func inizio_pallina(t: float) -> void:
	if _d.is_empty():
		return
	attesa = false
	attesa_n = 0
	if attiva != 0:
		var ba: Dictionary = _battaglie.get(attiva, {}) if _battaglie.get(attiva, {}) is Dictionary else {}
		var azzera := bool(ba.get("azzera_vittorie", false))
		_riga("fine pallina battaglia=%d non vinta (%s): torna da fare" % [attiva, _progresso(attiva)])
		# R10I: la battaglia finisce anche senza vittoria: chi ascolta gli effetti (musica, sequenze) torna allo stato di
		# partita (è il momento in cui lo script rimette le luci e cambia brano)
		regole.effetto.emit("battaglia_fine", Vector2.ZERO)
		stato[attiva] = 0
		_luci_lit.erase(attiva)
		attiva = 0
		if azzera:
			# come la routine dello script (`Case 15: ResetBattles: SelectBattle`): finita l'ultima battaglia «maggiore»,
			# TUTTE le battaglie e le vinte tornano a 0 e si ricomincia
			_riga("fine dell'ultima battaglia maggiore: tutte le battaglie e le vinte tornano a 0 (come lo script)")
			nuova_partita()
	scegli(t)

## La SCELTA della battaglia (la routine che nello script pesca `INT(RND * N + 1)` fra quelle non fatte): prima rimette a
## «da fare» le battaglie rimaste «pronte», poi fa partire la battaglia «maggiore» se il contatore delle vinte è a uno dei
## numeri letti, altrimenti mette «pronta» una battaglia a caso fra quelle non vinte con un obiettivo.
func scegli(t: float) -> void:
	if _d.is_empty() or attiva != 0:
		return
	for n in stato:
		if int(stato[n]) == _pronta_val:
			stato[n] = 0
	pronta = 0
	attesa = false
	attesa_n = 0
	if _wizard(t):
		return
	var pool: Array = []
	for n2 in range(1, _normale_max + 1):
		if int(stato.get(n2, 0)) == 0 and not n2 in _senza_obiettivo:
			pool.append(n2)
	if pool.is_empty():
		_riga("nessuna battaglia da scegliere: le %d normali sono state vinte tutte" % _normale_max)
		return
	var n3 := int(pool[randi() % pool.size()])
	stato[n3] = _pronta_val
	pronta = n3
	_riga("scelta battaglia=%d nome=%s a caso fra %d non vinte, pronta=%d, vinte=%d" % [n3, _nome(n3), pool.size(), pronta, vinte])

# ---------------------------------------------------------------- eventi e tempo
## Un evento del tavolo (colpo su un pezzo): fa partire la battaglia pronta (col ritardo letto) oppure fa avanzare la
## battaglia in corso, SOLO se il pezzo è uno dei suoi.
func evento(tipo: String, id: String, pos: Vector2, t: float) -> void:
	if _d.is_empty() or id == "":
		return
	var k := id + "|" + tipo
	if not attesa and attiva == 0 and pronta != 0 and _avvio_eventi.has(k):
		attesa = true
		attesa_n = pronta
		attesa_fino = t + float(_avvio.get("ritardo_ms", 0)) / 1000.0
		_riga("avvio prenotato battaglia=%d pezzo=%s/%s fra %d ms" % [pronta, id, tipo, int(_avvio.get("ritardo_ms", 0))])
		return
	if attiva == 0 or not (_eventi.get(attiva, {}) as Dictionary).has(k):
		return
	var b: Dictionary = _battaglie[attiva]
	if str(b.get("tipo", "nessuna")) == "luci":
		# la battaglia a luci: il colpo spegne LA SUA luce obiettivo (il legame pezzo→luce è letto dallo script: dentro il
		# caso della battaglia c'è `If Light44.State = 2 Then Light44.State = 0`) e dà i punti di quel caso
		var voce := _voce_pezzo(attiva, k)
		var luci_pezzo: Array = voce.get("luci", []) if voce.get("luci") is Array else []
		var lit: Dictionary = _luci_lit.get(attiva, {}) if _luci_lit.get(attiva, {}) is Dictionary else {}
		var spente: Array = []
		for l in luci_pezzo:
			if lit.has(str(l)):
				lit.erase(str(l))
				spente.append(str(l))
		if luci_pezzo.is_empty():
			# tavolo importato prima di questa lettura: il legame pezzo→luce non c'è, non si spegne niente a caso
			return
		_luci_lit[attiva] = lit
		if int(voce.get("punti", 0)) > 0:
			regole.aggiungi_punti(int(voce["punti"]))
		_riga("passo battaglia=%d pezzo=%s spegne %s (rimaste %d) punti=%d" % [attiva, k,
			",".join(spente) if not spente.is_empty() else "-", lit.size(), int(voce.get("punti", 0))])
		regole.effetto.emit("missione_passo", pos)
	elif str(b.get("tipo", "nessuna")) == "contatore":
		contatori[attiva] = int(contatori.get(attiva, 0)) + 1
		var soglia := int(b.get("soglia", 0))
		var n := int(contatori[attiva])
		# una riga a ogni passo quando la soglia è corta, altrimenti ogni 10 (le soglie da 100 sarebbero 100 righe)
		if soglia <= 10 or n % 10 == 0 or n >= soglia:
			_riga("passo battaglia=%d contatore=%s %d/%d pezzo=%s" % [attiva, str(b.get("contatore", "")), n, soglia, k])
		regole.effetto.emit("missione_passo", pos)
	else:
		return
	if _vinta_ora(attiva):
		_vinci(pos, t)

## Il controllo del ritardo: alla scadenza parte la battaglia prenotata (chiamato da `_process` e dalle prove).
func tick(t: float) -> void:
	if not attesa or t < attesa_fino:
		return
	attesa = false
	if attiva != 0 or attesa_n == 0:
		return
	var n := attesa_n
	attesa_n = 0
	if int(stato.get(n, 0)) != _pronta_val:
		return                                # nel frattempo è cambiato qualcosa: non parte
	_avvia(n, t)

## La voce del pezzo dentro i pezzi letti di quella battaglia ({} se non c'è): porta la luce che spegne e i punti del caso.
func _voce_pezzo(n: int, k: String) -> Dictionary:
	var b: Dictionary = _battaglie.get(n, {}) if _battaglie.get(n, {}) is Dictionary else {}
	for p in (b.get("pezzi", []) as Array):
		if p is Dictionary and str(p.get("id", "")) + "|" + str(p.get("evento", "")) == k:
			return p
	return {}

# ---------------------------------------------------------------- avvio, vittoria, wizard
func _avvia(n: int, t: float) -> void:
	var b: Dictionary = _battaglie.get(n, {}) if _battaglie.get(n, {}) is Dictionary else {}
	if b.is_empty():
		return
	attiva = n
	pronta = 0
	attesa = false
	attesa_n = 0
	ultima = n
	stato[n] = _pronta_val                   # come lo script: la luce di stato della battaglia in corso lampeggia
	contatori[n] = 0
	# le luci obiettivo si accendono all'avvio per OGNI battaglia (nello script `Light45.State = 2` c'è anche nelle
	# battaglie che si vincono col contatore); per quelle «a luci» sono le luci che i colpi spengono
	var lit := {}
	for l in (_luci_obiettivo.get(n, []) as Array):
		lit[str(l)] = true
	_luci_lit[n] = lit
	_riga("inizio battaglia=%d nome=%s obiettivo=%s tipo=%s contatore=%s soglia=%d luci_obiettivo=%s luci_stato=%s salva_pallina=%d vinte=%d wizard=%s" % [
		n, _nome(n), str(b.get("obiettivo", "")), str(b.get("tipo", "nessuna")), str(b.get("contatore", "")),
		int(b.get("soglia", 0)), ",".join((_luci_obiettivo.get(n, []) as Array)) if not (_luci_obiettivo.get(n, []) as Array).is_empty() else "-",
		_luci_stato_testo(n), int(_ball_save.get("secondi", 0)), vinte, "si" if _e_wizard(n) else "no"])
	# l'inizio di una battaglia: segnale per musiche e sequenze (come il momento «modalità» dello script)
	regole.effetto.emit("battaglia_inizio", Vector2.ZERO)
	# il salva-pallina dell'avvio, con i secondi letti
	if int(_ball_save.get("secondi", 0)) > 0:
		regole.salva_fino = maxf(float(regole.salva_fino), t + float(_ball_save["secondi"]))
		regole.effetto.emit("salva_pallina_attivo", Vector2.ZERO)
	# le azioni lette per questa battaglia (le wizard: multiball e jackpot)
	var az: Dictionary = b.get("azioni", {}) if b.get("azioni") is Dictionary else {}
	if int(az.get("multiball", 0)) > 0:
		_riga("multiball battaglia=%d palline=%d" % [n, int(az["multiball"])])
		regole.avvia_multiball(int(az["multiball"]))
	if bool(az.get("jackpot", false)) and regole.has_method("avvia_jackpot_battaglia"):
		_riga("jackpot battaglia=%d: i jackpot si possono prendere" % n)
		regole.avvia_jackpot_battaglia()
	regole.messaggio.emit(_nome(n).to_upper(), _testo_obiettivo(n), 3.0)

## La battaglia in corso ha raggiunto il suo obiettivo? (soglia del contatore, oppure luci obiettivo tutte spente)
func _vinta_ora(n: int) -> bool:
	var b: Dictionary = _battaglie.get(n, {}) if _battaglie.get(n, {}) is Dictionary else {}
	match str(b.get("tipo", "nessuna")):
		"contatore":
			var soglia := int(b.get("soglia", 0))
			return soglia > 0 and int(contatori.get(n, 0)) >= soglia
		"luci":
			var lit: Dictionary = _luci_lit.get(n, {}) if _luci_lit.get(n, {}) is Dictionary else {}
			return lit.is_empty() and not (_luci_obiettivo.get(n, []) as Array).is_empty()
	return false

func _vinci(pos: Vector2, t: float) -> void:
	var n := attiva
	var b: Dictionary = _battaglie[n]
	attiva = 0
	ultima = n
	stato[n] = _vinta_val
	vinte += 1
	_luci_lit.erase(n)                       # le luci obiettivo spente
	_riga("vinta battaglia=%d nome=%s %s vinte=%d luce_stato=%s" % [n, _nome(n), _progresso(n), vinte, _luci_stato_testo(n)])
	regole.messaggio.emit(_nome(n).to_upper() + " " + Testi.t("COMPLETATA"), _testo_obiettivo(n), 3.0)
	# R10I: il momento «battaglia vinta» (gli effetti della vittoria dello script: lampi, GI, inserti) e poi la fine
	regole.effetto.emit("battaglia_vinta", pos)
	regole.effetto.emit("battaglia_fine", pos)
	# dopo una vittoria: o la battaglia «maggiore» del numero di vinte, oppure una nuova battaglia a caso pronta
	if not _wizard(t):
		scegli(t)

## Il contatore delle vinte è arrivato a uno dei numeri letti? Fa partire quella battaglia «maggiore» (che si annuncia da
## sola, con il suo avvio immediato). true se è partita.
func _wizard(t: float) -> bool:
	for w in _wizards:
		if int(w["dopo_vittorie"]) != vinte or str(w["avvio"]) != "immediato":
			continue
		var n := int(w["n"])
		stato[n] = _pronta_val
		var az: Dictionary = w["azioni"] if w["azioni"] is Dictionary else {}
		var fatte: Array = []
		if int(az.get("multiball", 0)) > 0:
			fatte.append("multiball %d palline" % int(az["multiball"]))
		if bool(az.get("jackpot", false)):
			fatte.append("jackpot")
		_riga("wizard battaglia=%d nome=%s dopo %d vinte azioni=%s (finisce a fine pallina: nessuna soglia scritta)" % [
			n, _nome(n), int(w["dopo_vittorie"]), ", ".join(fatte) if not fatte.is_empty() else "-"])
		_avvia(n, t)
		return true
	return false

# ---------------------------------------------------------------- testi per il tabellone e per il diario
## L'avanzamento della battaglia in corso (o dell'ultima finita), es. «3/6» oppure «5 luci accese».
func _progresso(n: int) -> String:
	var b: Dictionary = _battaglie.get(n, {}) if _battaglie.get(n, {}) is Dictionary else {}
	match str(b.get("tipo", "nessuna")):
		"contatore":
			return "%d/%d" % [int(contatori.get(n, 0)), int(b.get("soglia", 0))]
		"luci":
			var lit: Dictionary = _luci_lit.get(n, {}) if _luci_lit.get(n, {}) is Dictionary else {}
			return "%d luci accese" % lit.size()
	return "nessun obiettivo"

func _nome(n: int) -> String:
	var b: Dictionary = _battaglie.get(n, {}) if _battaglie.get(n, {}) is Dictionary else {}
	var s := str(b.get("nome", ""))
	return s if s != "" else ("%s %d" % [Testi.t("MISSIONE"), n])

## La battaglia n è una di quelle «maggiori» (wizard)?
func _e_wizard(n: int) -> bool:
	for w in _wizards:
		if int(w["n"]) == n:
			return true
	return false

func _luci_stato_testo(n: int) -> String:
	var out: Array = []
	for e in _stato_luci_voci:
		if int(e["battaglia"]) == n:
			out.append(str(e["luce"]))
	return ",".join(out) if not out.is_empty() else "-"

## Il testo dell'obiettivo: quello letto dallo script, più cosa chiede davvero (contatore o luci).
func _testo_obiettivo(n: int) -> String:
	var b: Dictionary = _battaglie.get(n, {}) if _battaglie.get(n, {}) is Dictionary else {}
	var scritto := str(b.get("obiettivo", ""))
	var concreto := ""
	match str(b.get("tipo", "nessuna")):
		"contatore":
			var pezzi: Array = []
			for p in (b.get("pezzi", []) as Array):
				if p is Dictionary and not str(p.get("id", "")) in pezzi:
					pezzi.append(str(p.get("id", "")))
			concreto = Testi.t("colpisci %s") % ", ".join(pezzi) + " ×%d" % int(b.get("soglia", 0))
		"luci":
			concreto = Testi.t("spegni le luci obiettivo (%d)") % (_luci_obiettivo.get(n, []) as Array).size()
	if scritto == "":
		return concreto
	return scritto if concreto == "" else scritto + " · " + concreto

## La riga del tabellone: quante battaglie vinte e cosa chiede quella in corso (o quella pronta).
func riga() -> String:
	if _d.is_empty():
		return ""
	var fatte := 0
	for n in stato:
		if int(stato[n]) == _vinta_val and not _e_wizard(int(n)):
			fatte += 1
	var base := "%s %d/%d" % [Testi.t("BATTAGLIE"), fatte, _normale_max]
	if attiva != 0:
		return base + " · " + _nome(attiva).to_upper() + (" (wizard)" if _e_wizard(attiva) else "") + "  " + _progresso(attiva)
	if pronta != 0:
		return base + " · " + Testi.t("PRONTA") + " " + _nome(pronta).to_upper()
	return base

## Cosa deve fare il giocatore adesso (sotto la riga delle missioni): la battaglia in corso, oppure il tiro per farla
## partire quando è pronta.
func obiettivo(_t: float) -> String:
	if _d.is_empty():
		return ""
	if attiva != 0:
		return _testo_obiettivo(attiva)
	if pronta != 0:
		var dove := ""
		for k in _avvio_eventi:
			dove = str(k).split("|")[0]
			break
		return Testi.t("tira in ") + dove + Testi.t(" per iniziare")
	return ""

## Le dichiarazioni delle cose che non si giocano (una volta sola, al carico del tavolo: come le righe delle altre regole).
func dichiara() -> void:
	if _d.is_empty():
		return
	if not _senza_obiettivo.is_empty():
		var nn: Array = []
		for n in _senza_obiettivo:
			nn.append(str(n))
		print("MODALITA non giocata: %d battaglie senza obiettivo scritto nello script (%s): non si scelgono" % [
			_senza_obiettivo.size(), ", ".join(nn)])
	if not _wizards.is_empty():
		var w: Array = []
		for x in _wizards:
			w.append("%d dopo %d vinte%s" % [int(x["n"]), int(x["dopo_vittorie"]),
				", alla fine azzera tutto" if bool((_battaglie.get(int(x["n"]), {}) as Dictionary).get("azzera_vittorie", false)) else ""])
		print("MODALITA wizard: %s (si giocano fino a fine pallina: lo script non ha una soglia per vincerle)" % ", ".join(w))
	# R10H2: le battaglie a luci spengono LA luce del pezzo; se un tavolo importato prima di questa lettura non ha il legame
	# pezzo→luce, lo si dice (una volta sola) invece di spegnere una luce a caso
	var mancanti: Array = []
	for n2 in _battaglie:
		if str((_battaglie[n2] as Dictionary).get("tipo", "")) != "luci":
			continue
		for p in ((_battaglie[n2] as Dictionary).get("pezzi", []) as Array):
			if p is Dictionary and (p.get("luci", []) as Array).is_empty():
				mancanti.append("%s/%s" % [str(p.get("id", "")), str(p.get("evento", ""))])
	if not mancanti.is_empty():
		print("MODALITA non agganciata: %d pezzi delle battaglie a luci non hanno la luce che spengono nello script (%s): quei colpi non spengono niente (rileggere il tavolo dallo script)" % [
			mancanti.size(), ", ".join(mancanti.slice(0, 6))])
	if bool(_d.get("scelta_caso", false)):
		print("MODALITA scelta: a caso fra le battaglie non ancora vinte (la nostra scelta, dichiarata: il generatore dello script non è riproducibile)")

## Riga di traccia (solo con `--modalita`).
func _riga(testo: String) -> void:
	if not Parametri.argomenti.has("modalita"):
		return
	print("MODALITA %s" % testo)
