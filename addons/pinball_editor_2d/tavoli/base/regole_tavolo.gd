# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Regole di base dei tavoli nuovi del Pinball Editor 2D (versione 0.1, prima dei mattoncini): partita, 3 palline,
## punti per ogni pezzo colpito, bonus, salva-pallina, pallina extra, tilt (tutto da RegoleBase).
## I lock (prigioni) rilasciano le palline quando sono pieni: multiball semplice.
extends RegoleBase

const PUNTI := {"bumper": 100, "fionda": 10, "bersaglio": 500, "bersaglio_mobile": 500, "spinner": 20, "sensore": 50,
	"buca": 1000, "rampa": 2000, "kickback": 200, "portale": 500, "prigione": 1500, "cancello": 10, "captive": 1500}
const PUNTI_FILA := 5000                # tutti i bersagli abbattibili di un gruppo giù

## v0.10: MISSIONI A MATTONCINI scritte nel file del tavolo (desc["missioni"]), fatte avanzare da Mattoncini.
var missioni: Mattoncini
var colpiti := {}                     # v0.11: pezzi colpiti in questa pallina (per le luci «pezzo già colpito»)

func collega(t_: TavoloFisico) -> void:
	super(t_)
	missioni = Mattoncini.new(tavolo.d, self)
	segreti = Segreti.new(tavolo.d)
	# R9D (06/12): i gruppi di bersagli che sono già un BANCO importato dal tavolo (desc["banchi_tavolo"]): il loro premio
	# lo dà la missione del banco, quindi la vecchia regola «fila di bersagli giù → PUNTI_FILA» per quei gruppi NON si somma.
	_prepara_banchi()
	# R10A (07/12): le luci che lo script del tavolo SCRIVE (scambi fra due luci, accensioni al completamento di un banco).
	# Va prima di `_prepara_regole_vpx`, che decide quali voci con luce si possono agganciare guardando `stato_luci`.
	_prepara_luci_script()
	# R11A (08/12): TIMER e BUCHE comandati dallo script del tavolo (stato dopo il caricamento, chi li accende e li spegne).
	# Va dopo le luci scritte (le luci dei timer si sovrappongono) e prima delle regole, che leggono `stato_luci`.
	_prepara_timer_script()
	_prepara_regole_vpx()
	# R10B3 (07/12): il MULTIBALL del tavolo (blocco contato, jackpot, super jackpot, luci del contatore). Va dopo le
	# regole (aggiunge le sue luci di condizione a quelle da fotografare) e dopo le luci scritte (scrive in _luci_forzate).
	_prepara_multiball_vpx()
	# R10H (07/12): le BATTAGLIE del tavolo (la modalità letta dallo script): la macchina a stati pronta/attiva/vinta, la
	# scelta a caso, l'avvio dalla buca col suo ritardo, il contatore e le luci. Va dopo il multiball: le luci della
	# modalità si sovrappongono a quelle della regola multiball (le luci obiettivo si accendono solo nelle battaglie).
	_prepara_modalita()
	# v0.31: conquista dei territori (solo se il tavolo la usa: desc["conquista"] + pezzi «territori»)
	if Conquista.attiva(tavolo.d):
		conquista = Conquista.new(tavolo.d, self)

## R9D: i pezzi che hanno già il loro premio in un banco importato, e i gruppi di bersagli fatti SOLO di quei pezzi.
var _banchi_pezzi := {}
var _banchi_gruppi := {}

func _prepara_banchi() -> void:
	_banchi_pezzi = {}
	_banchi_gruppi = {}
	var banchi: Array = tavolo.d.get("banchi_tavolo", []) if tavolo.d.get("banchi_tavolo") is Array else []
	if banchi.is_empty():
		return
	for b in banchi:
		if not b is Dictionary:
			continue
		for p in (b.get("pezzi", []) as Array):
			if p is Dictionary and str(p.get("id", "")) != "":
				_banchi_pezzi[str(p["id"])] = true
	var gruppi := {}
	for b in tavolo.d.get("bersagli", []):
		if not b is Dictionary or not bool(b.get("abbattibile", false)):
			continue
		var g := str(b.get("gruppo", ""))
		if g == "":
			continue
		if not gruppi.has(g):
			gruppi[g] = {"tutti": true, "n": 0}
		gruppi[g]["n"] = int(gruppi[g]["n"]) + 1
		gruppi[g]["tutti"] = bool(gruppi[g]["tutti"]) and _banchi_pezzi.has(str(b.get("id", "")))
	for g in gruppi:
		if bool(gruppi[g]["tutti"]) and int(gruppi[g]["n"]) > 0:
			_banchi_gruppi[g] = true

## v0.31: conquista dei territori (Color Domination Pinball, generica): null se il tavolo non la usa.
var conquista: Conquista

## v0.23: obiettivi segreti (desc["segreti"]), in parallelo alle missioni; una volta per partita.
var segreti: Segreti

func _segreto(tipo: String, id: String, pos: Vector2) -> void:
	if segreti == null:
		return
	for s in segreti.evento(tipo, id, t):
		aggiungi_punti(int(s.get("punti", 50000)))    # R9C: i punti base; `punti_x` lo applica `aggiungi_punti`
		messaggio.emit(Testi.t("SEGRETO SCOPERTO!"), str(s.get("nome", "")).to_upper(), 3.0)
		effetto.emit("segreto", pos)

func _azzera_partita() -> void:
	if missioni:
		missioni.nuova_partita()
	# R10H: partita nuova → nessuna battaglia vinta, nessuna pronta, nessun contatore (la scelta si fa all'inizio pallina)
	if modalita:
		modalita.nuova_partita()
	if segreti:
		segreti.azzera_partita()
	if conquista:
		conquista.nuova_partita()
	# R9E3: partita nuova → il tiro abilità riparte dal valore iniziale letto dallo script e non è armato
	_tiro_armato = false
	_tiro_finestra = false
	_tiro_scadenza = 0.0
	_tiro_valore = int(_tiro_vpx.get("valore", 0))
	# R10A: le luci scritte dallo script tornano come all'inizio (spente; uno scambio non è ancora avvenuto)
	_luci_scritte = {}
	_luci_forzate = _luci_forzate_iniziali.duplicate()
	# R10B3: partita nuova → contatore del blocco a 0, jackpot al valore letto (nello script `Game_Init`), jackpot spento,
	# palline bloccate azzerate
	_mb_bloccate = 0
	_mb_atteso = false
	_mb_attesa_fino = 0.0
	_jackpot_valore = int(_mb_jackpot.get("valore", 0))
	_jackpot_attivo = false
	_jackpot_accese = {}
	_super_accese = {}
	_aggiorna_luci_multiball()
	# R11C: partita nuova → i meccanismi tornano allo stato di partenza letto dallo script
	_azzera_meccanismi()

func _inizio_pallina() -> void:
	colpiti = {}
	_inizio_pallina_timer()          # R11A: timer e buche che lo script spegne a inizio pallina (condizione da capo)
	_inizio_pallina_meccanismi()     # R11C: le condizioni dei meccanismi ripartono da capo (rampa su all'inizio pallina)
	_prepara_corsie()
	if missioni:
		missioni.inizio_pallina(t)
	# R10H: a fine pallina la battaglia in corso non vinta torna «da fare» e se ne sceglie un'altra (le due routine dello
	# script: quella di fine pallina e quella della scelta). All'inizio partita è la prima scelta.
	if modalita:
		modalita.inizio_pallina(t)
	if segreti:
		segreti.azzera_pallina()
	# R9E3: il tiro abilità è armato a inizio pallina (vedi `tiro_abilita_armato` per quando si spegne)
	# R9E8: il tiro abilità con una luce di condizione si arma solo se quella luce è accesa in questo momento
	_tiro_armato = not _tiro_vpx.is_empty() and luce_accesa(str(_tiro_vpx.get("luce", "")))
	_tiro_finestra = false
	_tiro_scadenza = 0.0
	if _tiro_armato:
		_riga_tiro_vpx("armato", _tiro_valore)

func _process(_delta: float) -> void:
	# R11A: il multiball chiesto da una buca che fa riapparire la pallina altrove (`AddMultiball n` nel corpo del timer)
	if tavolo.palline_multiball_attese > 0 and stato == GIOCO:
		var n_extra := tavolo.palline_multiball_attese
		tavolo.palline_multiball_attese = 0
		avvia_multiball(n_extra)
	# R11C: i cambi di stato di un meccanismo che lo script fa dopo un timer (`dopo_ms`)
	_mecc_passo()
	# R10B3: il multiball del tavolo parte dopo il ritardo letto (anche senza missioni nel tavolo)
	_process_multiball()
	# R10H: la battaglia prenotata parte dopo il ritardo letto (il colpo sulla buca la prenota)
	if modalita and stato == GIOCO:
		modalita.tick(t)
	if conquista and stato == GIOCO and not tavolo.tilt:
		conquista.tick(t)
	if missioni and stato == GIOCO:
		missioni.tick(t)
		# v0.12: le palette scelgono la missione (se pronta) e spostano le corsie accese (cambio corsia)
		for verso in [-1, 1]:
			if Input.is_action_just_pressed("paletta_sx" if verso < 0 else "paletta_dx") and not tavolo.tilt:
				palette_premuta(verso)

## Paletta premuta (−1 sinistra, +1 destra): anche dai test.
func palette_premuta(verso: int) -> void:
	# v0.31: con la pallina ferma sulla molla le palette scelgono l'arma (conquista)
	if conquista and tavolo.aspetta_molla():
		conquista.cambia_arma(verso)
		return
	if missioni:
		missioni.cambia_scelta(verso)
	for g in corsie:
		var acc: Array = corsie[g]
		if acc.size() > 1:
			if verso < 0:
				acc.push_back(acc.pop_front())
			else:
				acc.push_front(acc.pop_back())

# ---------------------------------------------------------------- CAMBIO CORSIA (v0.12)
## desc["cambio_corsie"] = [{"gruppo", "premio": {...}}]: i sensori del gruppo (da sinistra a destra) si accendono
## quando la pallina ci passa; le palette spostano le luci accese; tutte accese = premio, poi si spengono.
var corsie := {}                       # gruppo -> Array[bool] (da sinistra a destra)
var _ordine_corsie := {}               # gruppo -> Array[id sensore]

func _prepara_corsie() -> void:
	corsie = {}
	_ordine_corsie = {}
	for cc in tavolo.d.get("cambio_corsie", []):
		var g := str(cc.get("gruppo", ""))
		var ids: Array = tavolo.d.get("sensori", []).filter(func(s): return str(s.get("gruppo", "")) == g)
		ids.sort_custom(func(a, b): return Vector2(a["pos"]).x < Vector2(b["pos"]).x)
		if ids.size() >= 2:
			_ordine_corsie[g] = ids.map(func(s): return str(s["id"]))
			var acc: Array = []
			acc.resize(ids.size())
			acc.fill(false)
			corsie[g] = acc

func corsia_accesa(id: String) -> bool:
	for g in _ordine_corsie:
		var k: int = _ordine_corsie[g].find(id)
		if k >= 0:
			return bool(corsie[g][k])
	return false

func _corsia(id: String, pos: Vector2) -> void:
	for g in _ordine_corsie:
		var k: int = _ordine_corsie[g].find(id)
		if k < 0:
			continue
		var acc: Array = corsie[g]
		acc[k] = true
		if not acc.has(false):
			acc.fill(false)
			for cc in tavolo.d.get("cambio_corsie", []):
				if str(cc.get("gruppo", "")) == g:
					var pr: Dictionary = cc.get("premio", {})
					aggiungi_punti(int(pr.get("punti", 25000)))    # R9C: punti base, `punti_x` una volta sola
					if int(pr.get("bonus_x", 0)) > 0:
						moltiplicatore += int(pr["bonus_x"])
					messaggio.emit(Testi.t("CORSIE COMPLETE"), "+%s%s" % [formatta(int(pr.get("punti", 25000)) * punti_x), ("  bonus ×%d" % moltiplicatore) if int(pr.get("bonus_x", 0)) > 0 else ""], 2.0)
			effetto.emit("corsie_complete", pos)
			if missioni:
				missioni.evento("corsie", g, pos, t)

# ============================================ SALVA-PALLINA, TIRO ABILITÀ, PALLINA EXTRA DEL TAVOLO (R9E3, 06/12/2026)
## Le tre regole che lo script di un tavolo VPX scrive con le SUE routine, lette dal corpo da
## `editor/regole_script_vpx.gd` e salvate in `desc["regole_vpx"]` (vedi `RegoleBase.regole_vpx`):
## - SALVA-PALLINA: i secondi dell'attivazione dell'inizio pallina sono quelli del tavolo (al posto dei nostri 8) e le
##   altre attivazioni legate all'evento di un pezzo riaccendono il salva-pallina a pallina in gioco. Si agganciano solo
##   quelle con `pezzi` (un evento di un pezzo del nostro tavolo) e senza `caso` (fuori dai premi a caso): le altre
##   restano salvate in `desc["regole_vpx"]` come le ha lette il diario del lettore.
## - TIRO ABILITÀ: armato a inizio pallina. Si spegne al primo COLPO SU UN PEZZO che non è uno dei suoi (solo gli eventi
##   dei pezzi, vedi `EVENTI_PEZZI`: gli avvisi del motore come `rampa_entrata` o `deviatore` non sono colpi), ma solo DOPO
##   la corsia di lancio: finché `tavolo.pallina_in_corsia != null` resta armato (come lo script del tavolo, che apre la
##   finestra quando la pallina lascia la molla e non sui sensori della corsia). Se lo script scrive i `secondi`, la
##   finestra dura quelli: partono quando la pallina è fuori dalla corsia. Il premio parte dal valore letto e sale
##   dell'aumento a ogni presa.
## - PALLINA EXTRA: si raccoglie col pezzo/evento letto dallo script (`raccolta`) SE la nostra luce extra è accesa
##   (`raccogli_extra`); la luce si accende solo dagli eventi dei pezzi letti come agganciabili (`agganciata == true`).
var _tiro_vpx := {}                   # la voce skill_shot del tavolo ({} se il tavolo non ne ha)
var _extra_vpx := {}                  # la voce extra_ball del tavolo ({} se il tavolo non ne ha)
var _salva_altre: Array = []          # le altre attivazioni del salva-pallina agganciabili a un evento di un pezzo
var _tiro_armato := false             # il tiro abilità è armato ADESSO
## R13F2: la FINESTRA del lancio è aperta (la pallina è uscita dalla corsia almeno una volta in questa pallina). Lo script
## armava `bSkillShotReady` a inizio pallina, APRIVA la finestra quando la pallina lasciava la molla
## (`ResetSkillShotTimer.Enabled = 1` in `<sensore corsia>_UnHit`) e la chiudeva al primo colpo (timer o `AwardSkillShot`):
## senza questa distinzione il tiro abilità restava aperto per sempre e si prendeva a ogni colpo del pezzo.
var _tiro_finestra := false
var _tiro_valore := 0                 # premio corrente del tiro abilità (sale dell'aumento a ogni presa)
var _tiro_scadenza := 0.0             # quando si spegne il tiro (s): 0 = finestra non ancora aperta, < 0 = senza tempo

## R10A (07/12/2026): LE LUCI CHE LO SCRIPT DEL TAVOLO **SCRIVE** (vedi editor/luci_script_vpx.gd). Fino a R9E il lettore
## prendeva per accensione anche un semplice CONTROLLO (`If light5.State = 1 Then EnableBallSaver 5`), così due luci delle
## corsie esterne si accendevano al primo passaggio della pallina e il salva-pallina si riarmava a ogni passaggio: nel
## tavolo vero restano spente finché non si completa il banco da 10. Ora:
##  - SCAMBIO fra due luci (`tmp = A.State : A.State = B.State : B.State = tmp`) in una Sub chiamata dall'evento di un
##    pezzo (le due fionde): all'evento le due luci si scambiano lo stato VERO della nostra luce;
##  - ACCENSIONE al completamento di un banco che è già una missione (R9D): la luce si accende quando quella missione è
##    completata, e solo se le luci della condizione dello script sono spente (fotografate PRIMA dell'evento);
##  - una luce scritta dallo script che non si riesce ad agganciare resta SPENTA (`_luci_forzate` la mette a 0): mai un
##    «colpito» per ripiego.
var _scambi: Array = []               # [{a, b, sub, eventi: {"id|evento": true}}] — scambi agganciati a un evento
var _luci_forzate := {}               # id -> stato (0/1/2): deciso da uno scambio, oppure 0 per una luce senza regola
var _luci_forzate_iniziali := {}      # com'erano a inizio partita (gli zeri delle luci senza regola)
var _luci_scritte := {}               # id -> true: la luce ha ricevuto la sua accensione (missione completata con la cond.)
var _luci_da_missione := {}           # id -> {"rif": id missione, "cond": {"luci": [id], "modo": "spente"}}
var _luci_lette_cond := {}            # id -> true: le luci delle condizioni (vanno fotografate prima di ogni evento)

## Si prepara una volta (collega): le voci del tavolo e le attivazioni del salva-pallina che si possono agganciare.
## R9E8 (06/12/2026): una voce con una LUCE di condizione (`luce`, id nostro) si aggancia solo se il gioco sa lo stato di
## quella luce (`stato_luci`); se non lo sa resta fuori e lo si dichiara in una riga REGOLE_VPX (una per voce, al carico).
func _prepara_regole_vpx() -> void:
	_tiro_vpx = {}
	_extra_vpx = {}
	_salva_altre = []
	_luci_condizione = {}
	_stato_luci_evento = {}
	var r := RegoleBase.regole_vpx(tavolo.d)
	var abilita = r.get("skill_shot", {})
	if abilita is Dictionary:
		_tiro_vpx = abilita
	var extra = r.get("extra_ball", {})
	if extra is Dictionary:
		_extra_vpx = extra
	# R10A: le luci delle CONDIZIONI delle scritture (es. «solo se light5 e light9 sono spente») si fotografano prima di
	# ogni evento, come quelle delle voci del salva-pallina: la condizione è quella del tavolo com'era al colpo.
	for id in _luci_lette_cond:
		_luci_condizione[id] = true
	var salva = r.get("ball_save", {})
	if salva is Dictionary:
		for a in (salva.get("altre", []) as Array):
			if not a is Dictionary or bool(a.get("caso", false)):
				continue
			if (a.get("pezzi", []) as Array).is_empty() or int(a.get("secondi", 0)) <= 0:
				continue
			if not _voce_con_luce_leggibile(a, "ball_save"):
				continue
			_salva_altre.append(a)
	if not _extra_vpx.is_empty():
		var rc = _extra_vpx.get("raccolta", {})
		if rc is Dictionary and str(rc.get("luce", "")) != "":
			var dove := "%s/%s" % [str(rc.get("id", "")), str(rc.get("evento", ""))]
			if _voce_con_luce_leggibile(rc, "extra", dove):
				_luci_condizione[str(rc["luce"])] = true
			else:
				# la pallina extra non si raccoglie senza la condizione dello script: la voce di raccolta non si aggancia
				_extra_vpx["raccolta"] = {}
	if not _tiro_vpx.is_empty() and str(_tiro_vpx.get("luce", "")) != "":
		if _voce_con_luce_leggibile(_tiro_vpx, "skill_shot", str(_tiro_vpx.get("da", ""))):
			_luci_condizione[str(_tiro_vpx["luce"])] = true
		else:
			_tiro_vpx = {}

## R9E8: la voce ha una luce di condizione? Se non ne ha, vale (true). Se ce l'ha, vale solo se il gioco ne conosce lo
## stato: altrimenti la voce non si aggancia e lo si dichiara (riga REGOLE_VPX, una volta al carico del tavolo).
func _voce_con_luce_leggibile(voce: Dictionary, dove: String, chi := "") -> bool:
	var luce := str(voce.get("luce", ""))
	if luce == "":
		return true
	if stato_luci().has(luce):
		_luci_condizione[luce] = true          # R9E8: la luce va fotografata PRIMA di ogni evento (vedi regole_base)
		return true
	var da := chi if chi != "" else str(voce.get("da", ""))
	print("REGOLE_VPX %s non agganciata luce=%s da=%s: il nostro gioco non ha lo stato di quella luce" % [dove, luce, da])
	return false

# ================================================================ LUCI SCRITTE DALLO SCRIPT DEL TAVOLO (R10A, 07/12/2026)
## Le luci che lo script del tavolo SCRIVE davvero (mai i semplici controlli: vedi editor/luci_script_vpx.gd):
##  1) gli SCAMBI fra due luci, agganciati all'evento del pezzo che chiama la Sub dello scambio (`regole_vpx.scambi`);
##     le due luci di uno scambio sono sempre leggibili: se una non ha una regola propria resta spenta all'inizio;
##  2) le ACCENSIONI al completamento di un banco che è già una missione (`luce_modo` = «missione_fatta» sull'inserto,
##     con `luce_cond` = «solo se queste luci sono spente»).
func _prepara_luci_script() -> void:
	_scambi = []
	_luci_forzate = {}
	_luci_forzate_iniziali = {}
	_luci_scritte = {}
	_luci_da_missione = {}
	_luci_lette_cond = {}
	var nostre := {}
	for chiave in ["inserti", "luci_grandi"]:
		for e in (tavolo.d.get(chiave, []) as Array):
			if e is Dictionary and str(e.get("id", "")) != "":
				nostre[str(e["id"])] = str(e.get("luce_modo", ""))
	# le accensioni legate al completamento di una missione (banco importato) e le loro condizioni
	for chiave in ["inserti", "luci_grandi"]:
		for e in (tavolo.d.get(chiave, []) as Array):
			if not e is Dictionary or str(e.get("luce_modo", "")) != "missione_fatta":
				continue
			var cond = e.get("luce_cond")
			if not cond is Dictionary or (cond as Dictionary).is_empty():
				continue
			var id := str(e.get("id", ""))
			_luci_da_missione[id] = {"rif": str(e.get("luce_rif", "")), "cond": cond}
			for l in ((cond as Dictionary).get("luci", []) as Array):
				if nostre.has(str(l)):
					_luci_lette_cond[str(l)] = true
	# gli scambi fra due luci
	var elenco: Array = RegoleBase.regole_vpx(tavolo.d).get("scambi", []) if RegoleBase.regole_vpx(tavolo.d).get("scambi") is Array else []
	for sc in elenco:
		if not sc is Dictionary or not bool(sc.get("agganciata", false)):
			continue
		var a := str(sc.get("a", ""))
		var b := str(sc.get("b", ""))
		if not nostre.has(a) or not nostre.has(b):
			print("LUCI_VPX scambio non agganciato luci=%s,%s sub=%s: una delle due luci non è nel nostro tavolo" % [a, b, str(sc.get("sub", ""))])
			continue
		var eventi := {}
		for p in (sc.get("pezzi", []) as Array):
			if p is Dictionary and str(p.get("id", "")) != "":
				eventi[str(p["id"]) + "|" + str(p.get("evento", ""))] = true
		if eventi.is_empty():
			continue
		_scambi.append({"a": a, "b": b, "sub": str(sc.get("sub", "")), "eventi": eventi})
		for id in [a, b]:
			if str(nostre[id]) == "":
				# la luce non ha una regola sua: il suo stato lo decide solo lo scambio, spenta all'inizio
				_luci_forzate[id] = 0
	_luci_forzate_iniziali = _luci_forzate.duplicate()
	# R10A (prova con `--luci_vpx`): lo stato delle luci scritte dallo script ALL'AVVIO (una riga per luce)
	if Parametri.argomenti.has("luci_vpx"):
		var l := stato_luci()
		for sc in _scambi:
			for id in [str(sc["a"]), str(sc["b"])]:
				print("LUCI_VPX avvio luce=%s stato=%s scambio=%s" % [id, str(l.get(id, "non letta")), str(sc.get("sub", ""))])
		for id in _luci_da_missione:
			print("LUCI_VPX avvio luce=%s stato=%s missione=%s (si accende al completamento)" % [id, str(l.get(id, "non letta")), str(_luci_da_missione[id].get("rif", ""))])

## Uno SCAMBIO all'evento del pezzo che lo fa (le due fionde nel tavolo pilota): le due luci si scambiano lo stato VERO
## della nostra luce (quello che si vede sul piano). Se il gioco non conosce lo stato di una delle due non si scambia
## niente e lo si dichiara (una riga, solo con `--luci_vpx`).
func _evento_scambio(id: String, tipo: String) -> void:
	if _scambi.is_empty():
		return
	for sc in _scambi:
		if not (sc["eventi"] as Dictionary).has(id + "|" + tipo):
			continue
		var a := str(sc["a"])
		var b := str(sc["b"])
		var l := stato_luci()                  # lo stato VERO adesso (non la fotografia delle condizioni)
		var sa := int(l[a]) if l.has(a) else -1
		var sb := int(l[b]) if l.has(b) else -1
		if sa < 0 or sb < 0:
			if Parametri.argomenti.has("luci_vpx"):
				print("LUCI_VPX scambio non eseguito luci=%s,%s pezzo=%s/%s: il gioco non sa lo stato di una delle due" % [a, b, id, tipo])
			continue
		_luci_forzate[a] = sb
		_luci_forzate[b] = sa
		if Parametri.argomenti.has("luci_vpx"):
			print("LUCI_VPX scambio luci=%s,%s da=%s pezzo=%s/%s: %s=%d %s=%d" % [a, b, str(sc.get("sub", "")), id, tipo, a, sb, b, sa])

## R10A: una missione che si è completata ADESSO accende la sua luce, ma solo se la condizione dello script è rispettata
## («solo se le luci X e Y sono spente»). `prima` = i completamenti com'erano prima dell'evento.
func _luci_scritte_dal_banco(prima: Dictionary) -> void:
	if _luci_da_missione.is_empty() or missioni == null:
		return
	for id in _luci_da_missione:
		if _luci_scritte.has(id):
			continue
		var v: Dictionary = _luci_da_missione[id]
		var rif := str(v.get("rif", ""))
		if rif == "" or int(missioni.completate.get(rif, 0)) == int(prima.get(rif, 0)):
			continue                            # quella missione non si è completata in questo evento
		if _condizione_spente(v.get("cond")):
			_luci_scritte[id] = true
			if Parametri.argomenti.has("luci_vpx"):
				print("LUCI_VPX luce accesa=%s missione=%s condizione=%s" % [id, rif, str(_luci_da_missione[id]["cond"])])

## La condizione «solo se queste luci sono spente» è rispettata? Lo stato è quello di PRIMA dell'evento se c'è la
## fotografia; una luce di cui non si sa lo stato fa fallire la condizione (meglio niente che un'accensione a caso).
func _condizione_spente(cond) -> bool:
	if not cond is Dictionary:
		return true
	# R10B3: la condizione «accendi solo se NON sei in multiball» dello script (`AND bMultiballMode = FALSE`) si valuta
	# con il NOSTRO stato (multiball in corso sì/no), come chiede la regola letta
	if bool((cond as Dictionary).get("non_multiball", false)) and multiball:
		return false
	for l in ((cond as Dictionary).get("luci", []) as Array):
		var s := stato_luce_gioco(str(l))
		if s != 0:
			return false
	return true

## R10A: lo stato delle luci scritte dallo script si sovrappone a quello delle regole (dopo `stato_luce` di ogni luce).
func _applica_luci_scritte(l: Dictionary) -> void:
	for id in _luci_da_missione:
		if not _luci_scritte.has(id):
			l[id] = 0                        # non ancora accesa: spenta, qualunque sia la regola
	for id in _luci_forzate:
		l[id] = int(_luci_forzate[id])

# ==================================== TIMER E BUCHE COMANDATI DALLO SCRIPT (R11A, 08/12/2026)
## Un TIMER che lo script accende e spegne (es. le decorazioni che ruotano dentro `<timer>_timer`): lo stato di partenza è
## quello che resta dopo il CODICE DI CARICAMENTO dello script (`recordspin.enabled = 0` fuori dalle Sub), poi lo accendono
## e lo spengono i colpi riconosciuti (`target15_Hit`, `Tstop_hit`) e l'inizio pallina. Le immagini con «gira_con» girano
## SOLO col timer acceso (grafica/vista_2d.gd) e le luci scritte nel corpo (`fback.State = 1`) lo seguono.
## Una BUCA che lo script abilita (`.Enabled = 1` quando i bersagli di una condizione sono stati colpiti) e spegne: spenta,
## la pallina le passa sopra come in VPX (motore/tavolo_fisico.gd::abilita_buca). I dati vengono da
## editor/timer_script_vpx.gd (desc["timer_script"], desc["buche_abilitate"]).
var _timer := {}                  # nome del timer → voce
var _timer_accesi := {}           # nome del timer → acceso ADESSO
var _timer_luci := {}             # nome del timer → [id delle luci che lo seguono, senza una regola propria]
var _buche_script: Array = []     # voci di desc["buche_abilitate"]

func _prepara_timer_script() -> void:
	_timer = {}
	_timer_accesi = {}
	_buche_script = []
	var t = tavolo.d.get(TimerScriptVPX.CHIAVE, {})
	if t is Dictionary:
		for n in t:
			if not (t[n] as Dictionary).is_empty():
				_timer[str(n)] = t[n]
				_timer_accesi[str(n)] = bool((t[n] as Dictionary).get("iniziale", false))
	# le luci che seguono il timer: SOLO quelle senza una regola propria (una luce di missione, di colpo o di multiball
	# resta con la sua regola: il timer non si sovrappone)
	var con_regola := {}
	for chiave in ["inserti", "luci_grandi"]:
		for e in (tavolo.d.get(chiave, []) as Array):
			if e is Dictionary and str(e.get("luce_modo", "")) != "":
				con_regola[str(e.get("id", ""))] = true
	_timer_luci = {}
	for n in _timer:
		var ids: Array = []
		for lid in ((_timer[n] as Dictionary).get("luci_id", []) as Array):
			if not con_regola.has(str(lid)):
				ids.append(str(lid))
		if not ids.is_empty():
			_timer_luci[str(n)] = ids
	if tavolo.d.get(TimerScriptVPX.CHIAVE_BUCHE) is Array:
		_buche_script = (tavolo.d[TimerScriptVPX.CHIAVE_BUCHE] as Array).duplicate(true)
		for b in _buche_script:
			if b is Dictionary and str(b.get("buca", "")) != "":
				tavolo.abilita_buca(str(b.get("buca", "")), bool(b.get("iniziale", true)))
	for n in _timer:
		_riga_timer(str(n))
	# R11C: i MECCANISMI a due stati (la rampa che si alza e si abbassa): stato di partenza e pezzi da comandare
	_prepara_meccanismi()

## Il timer `nome` è acceso ADESSO? (lo chiede la grafica: un'immagine con «gira_con» gira solo allora)
func timer_acceso(nome: String) -> bool:
	return bool(_timer_accesi.get(nome, false))

## Un evento del gioco: accende/spegne i timer e abilita/spegne le buche comandate dallo script.
func _evento_timer(id: String, tipo: String) -> void:
	for n in _timer:
		var v: Dictionary = _timer[n]
		var prima := bool(_timer_accesi.get(n, false))
		for e in (v.get("accende", []) as Array):
			if _e_questo(e, id, tipo):
				_timer_accesi[n] = true
		for e in (v.get("spegne", []) as Array):
			if _e_questo(e, id, tipo):
				_timer_accesi[n] = false
		if bool(_timer_accesi[n]) != prima:
			_riga_timer(n)
	for b in _buche_script:
		if not b is Dictionary:
			continue
		var bid := str(b.get("buca", ""))
		for e in (b.get("spegne", []) as Array):
			if _e_questo(e, id, tipo) and bool(tavolo.buche_aperte.get(bid, true)):
				tavolo.abilita_buca(bid, false)
				_riga_buca(str(b.get("vpx", bid)), false)
		var acc: Array = b.get("accende", [])
		if acc.is_empty():
			continue
		var tocca := false
		var tutte := true
		for e in acc:
			if _e_questo(e, id, tipo):
				tocca = true
			if not bool(colpiti.get(str(e.get("id", "")), false)):
				tutte = false
		if tocca and tutte and not bool(tavolo.buche_aperte.get(bid, true)):
			tavolo.abilita_buca(bid, true)
			_riga_buca(str(b.get("vpx", bid)), true)

static func _e_questo(e, id: String, tipo: String) -> bool:
	return e is Dictionary and str(e.get("id", "")) == id and str(e.get("evento", "")) == tipo

## A inizio pallina: i timer che lo script spegne in una routine di inizio pallina tornano spenti e le buche con
## `inizio_pallina` si spengono (la condizione dei bersagli riparte da capo: `colpiti` è appena stato azzerato).
func _inizio_pallina_timer() -> void:
	for n in _timer:
		var v: Dictionary = _timer[n]
		var prima := bool(_timer_accesi.get(n, false))
		for e in (v.get("spegne", []) as Array):
			if e is Dictionary and e.has("inizio_pallina"):
				_timer_accesi[n] = false
		for e in (v.get("accende", []) as Array):
			if e is Dictionary and e.has("inizio_pallina"):
				_timer_accesi[n] = true
		if bool(_timer_accesi[n]) != prima:
			_riga_timer(n)
	for b in _buche_script:
		if b is Dictionary and bool(b.get("inizio_pallina", false)) and str(b.get("buca", "")) != "":
			tavolo.abilita_buca(str(b.get("buca", "")), false)
			_riga_buca(str(b.get("vpx", b.get("buca", ""))), false)

## Le luci scritte nel corpo di un timer comandato: accese mentre il timer gira, spente quando è spento.
func _applica_luci_timer(l: Dictionary) -> void:
	for n in _timer_luci:
		var acceso := 1 if bool(_timer_accesi.get(n, false)) else 0
		for lid in (_timer_luci[n] as Array):
			l[str(lid)] = acceso

## Riga di prova (solo con `--timer_vpx`): il timer ha cambiato stato.
func _riga_timer(n: String) -> void:
	if Parametri.argomenti.has("timer_vpx"):
		print("TIMER_VPX t=%.2f timer=%s acceso=%s" % [t, n, "si" if bool(_timer_accesi.get(n, false)) else "no"])

## Riga di prova (solo con `--timer_vpx`): la buca comandata dallo script si è accesa o spenta.
func _riga_buca(nome: String, acceso: bool) -> void:
	if Parametri.argomenti.has("timer_vpx"):
		print("TIMER_VPX t=%.2f buca=%s abilitata=%s" % [t, nome, "si" if acceso else "no"])

# ==================================== MECCANISMI A DUE STATI COMANDATI DALLO SCRIPT (R11C, 09/12/2026)
## Due Sub che scrivono lo stesso pezzo con valori opposti sono i due comandi di un meccanismo (la rampa che si alza e si
## abbassa): `desc["meccanismi_script"]` (editor/timer_script_vpx.gd) dice, per ogni stato, gli eventi che ce lo portano
## e i pezzi da comandare. Qui si applica: la collisione dei pezzi va nel motore (`tavolo.imposta_solido`, lo stesso delle
## porte e delle regole dello script, uguale nei due motori) e una buca si abilita/spegne come in R11A
## (`tavolo.abilita_buca`). Lo stato di partenza è quello che lasciano il pack e il codice di caricamento.
## Un evento che arriva passando per un timer (`dopo_ms`) cambia lo stato DOPO il timer, come nello script.
var _mecc: Array = []             # voci di desc["meccanismi_script"] (solo i pezzi del nostro tavolo)
var _mecc_stato := {}             # nome del meccanismo → «su» / «giu» ADESSO
var _mecc_visti := {}             # «meccanismo|lato|evento» → true: evento visto da quando lo stato è cambiato
var _mecc_attesi: Array = []      # [istante, nome, lato]: cambi di stato prenotati dal ritardo di un timer

func _prepara_meccanismi() -> void:
	_mecc = []
	_mecc_stato = {}
	_mecc_visti = {}
	_mecc_attesi = []
	var voci = tavolo.d.get(TimerScriptVPX.CHIAVE_MECC, [])
	if not voci is Array:
		return
	for v in voci:
		if not v is Dictionary or str(v.get("nome", "")) == "":
			continue
		_mecc.append(v)
		var lato := str(v.get("iniziale", "su"))
		_mecc_stato[str(v["nome"])] = lato
		_applica_meccanismo(v, lato)
		_riga_meccanismo(str(v["nome"]), lato, "inizio")

## Un evento del gioco: porta i meccanismi nei loro stati (una condizione su più colpi deve essere completa).
func _evento_meccanismo(id: String, tipo: String) -> void:
	if _mecc.is_empty():
		return
	for v in _mecc:
		var nome := str((v as Dictionary).get("nome", ""))
		var adesso := str(_mecc_stato.get(nome, ""))
		for lato in ["su", "giu"]:
			var st: Dictionary = ((v as Dictionary).get("stati", {}) as Dictionary).get(lato, {})
			if st.is_empty():
				continue
			var dopo := 0
			var tocca := false
			for e in (st.get("eventi", []) as Array):
				if _e_questo(e, id, tipo):
					tocca = true
					dopo = maxi(dopo, int((e as Dictionary).get("dopo_ms", 0)))
			if not tocca:
				continue
			_mecc_visti[nome + "|" + lato + "|" + _chiave_evento(id, tipo)] = true
			if bool(st.get("tutte", false)) and not _mecc_condizione_completa(nome, lato, st):
				continue
			if lato == adesso and dopo <= 0:
				continue                     # già in questo stato
			_prenota_meccanismo(nome, lato, dopo)

## A inizio pallina: le condizioni dei meccanismi ripartono da capo, e i lati con «inizio pallina» cambiano stato.
func _inizio_pallina_meccanismi() -> void:
	_mecc_visti = {}
	if _mecc.is_empty():
		return
	for v in _mecc:
		var nome := str((v as Dictionary).get("nome", ""))
		for lato in ["su", "giu"]:
			var st: Dictionary = ((v as Dictionary).get("stati", {}) as Dictionary).get(lato, {})
			var dopo := 0
			var tocca := false
			for e in (st.get("eventi", []) as Array):
				if e is Dictionary and e.has("inizio_pallina"):
					tocca = true
					dopo = maxi(dopo, int(e.get("dopo_ms", 0)))
					_mecc_visti[nome + "|" + lato + "|inizio pallina"] = true
			if not tocca:
				continue
			if bool(st.get("tutte", false)) and not _mecc_condizione_completa(nome, lato, st):
				continue
			_prenota_meccanismo(nome, lato, dopo)

## Partita nuova: si torna allo stato di partenza letto dallo script.
func _azzera_meccanismi() -> void:
	_mecc_visti = {}
	_mecc_attesi = []
	for v in _mecc:
		var nome := str((v as Dictionary).get("nome", ""))
		_mecc_stato[nome] = str(v.get("iniziale", "su"))
		_applica_meccanismo(v, str(_mecc_stato[nome]))
		_riga_meccanismo(nome, str(_mecc_stato[nome]), "partita nuova")

## I cambi di stato prenotati dal ritardo di un timer (`dopo_ms`): scattano sul tempo del gioco. Lo chiama `_process`.
func _mecc_passo() -> void:
	if _mecc_attesi.is_empty():
		return
	for i in range(_mecc_attesi.size() - 1, -1, -1):
		if t >= float(_mecc_attesi[i][0]):
			var nome := str(_mecc_attesi[i][1])
			var lato := str(_mecc_attesi[i][2])
			_mecc_attesi.remove_at(i)
			_cambia_meccanismo(nome, lato)

func _prenota_meccanismo(nome: String, lato: String, dopo_ms: int) -> void:
	if dopo_ms > 0:
		_mecc_attesi.append([t + float(dopo_ms) / 1000.0, nome, lato])
		_riga_meccanismo(nome, lato, "prenotato fra %d ms" % dopo_ms)
		return
	_cambia_meccanismo(nome, lato)

func _cambia_meccanismo(nome: String, lato: String) -> void:
	if str(_mecc_stato.get(nome, "")) == lato:
		return
	for v in _mecc:
		if str((v as Dictionary).get("nome", "")) != nome:
			continue
		_mecc_stato[nome] = lato
		# le condizioni ripartono da capo: le luci dei colpi che l'hanno portato qui sono state «consumate»
		for k in _mecc_visti.keys():
			if str(k).begins_with(nome + "|"):
				_mecc_visti.erase(k)
		_applica_meccanismo(v, lato)
		_riga_meccanismo(nome, lato, "cambio")
		return

## Un meccanismo non è pronto finché non ha visto TUTTI gli eventi del suo lato (la condizione su più luci/pezzi).
func _mecc_condizione_completa(nome: String, lato: String, st: Dictionary) -> bool:
	for e in (st.get("eventi", []) as Array):
		if not e is Dictionary:
			continue
		var k := nome + "|" + lato + "|inizio pallina" if e.has("inizio_pallina") \
			else nome + "|" + lato + "|" + _chiave_evento(str(e.get("id", "")), str(e.get("evento", "")))
		if not bool(_mecc_visti.get(k, false)):
			return false
	return true

## La chiave di un evento dentro `_mecc_visti` (pezzo + evento; «inizio pallina» ha la sua).
static func _chiave_evento(id: String, tipo: String) -> String:
	return id + "|" + tipo

## La collisione dei pezzi e le buche dello stato `lato` del meccanismo. Un pezzo che il motore non sa comandare è già
## stato dichiarato all'importazione: qui non si inventa niente.
func _applica_meccanismo(v: Dictionary, lato: String) -> void:
	var st: Dictionary = ((v as Dictionary).get("stati", {}) as Dictionary).get(lato, {})
	if st.is_empty():
		return
	for c in (st.get("comandi", []) as Array):
		if not c is Dictionary:
			continue
		var id := str(c.get("id", ""))
		if id == "":
			continue
		match str(c.get("cosa", "")):
			"solido":
				tavolo.imposta_solido(id, bool(c.get("valore", true)))
			"abilitato":
				tavolo.abilita_buca(id, bool(c.get("valore", true)))

## Riga di prova (solo con `--timer_vpx`): il meccanismo è passato a uno stato.
func _riga_meccanismo(nome: String, lato: String, perche: String) -> void:
	if Parametri.argomenti.has("timer_vpx"):
		print("MECCANICHE_VPX t=%.2f meccanismo=%s stato=%s (%s)" % [t, nome, "su" if lato == "su" else "giu", perche])

# ============================================================ MULTIBALL, BLOCCO E JACKPOT DEL TAVOLO (R10B3, 07/12/2026)
## La regola letta da `editor/regole_script_vpx.gd` (desc["regole_vpx"]["multiball"]) applicata al nostro gioco, RIUSANDO
## quello che c'era già: `avvia_multiball` di RegoleBase per far entrare le palline, `_fine_multiball` per la fine, le luci
## di condizione fotografate PRIMA del colpo (R9E8) e `_luci_forzate` (R10A) per accendere/spegnere le luci che lo script
## del tavolo governa. Niente nomi di tavoli o di pezzi qui dentro (D-029).
## - BLOCCO: contato SOLO se la luce del blocco è ACCESA nella fotografia di prima del colpo (nello script la accende il
##   banco e ogni blocco la spegne); le luci del contatore si accendono al valore raggiunto (1, 2, 3…);
## - MULTIBALL: alla soglia letta parte dopo il ritardo letto (ms, controllato in `_process`) con il numero di palline
##   letto; le luci del jackpot lampeggiano (stato 2), quelle che nello script si accendono solo nelle battaglie no;
## - JACKPOT: il pezzo che lo script premia con la luce LAMPEGGIANTE accesa dà il jackpot corrente e la luce si spegne;
##   quando tutte le luci del jackpot sono spente si accendono quelle del super jackpot, che vale il jackpot × il fattore
##   letto e poi riaccende le luci del jackpot (come `StartJackpots`); gli incrementi alzano il valore;
## - FINE MULTIBALL (resta una pallina): le luci della routine di fine a 0 e il jackpot smette di essere attivo; il VALORE
##   non si azzera (nello script `Jackpot(i)` si azzera solo a partita nuova, lo fa `_azzera_partita`);
## - TILT: dove lo script ha la guardia (`tilt` nella voce) il blocco non conta e il premio non si dà.
var _mb := {}                     # la voce multiball del tavolo ({} se non c'è)
var _mb_blocco := {}              # la voce del blocco contato
var _mb_jackpot := {}             # la voce del jackpot
var _mb_bloccate := 0             # palline bloccate ADESSO (resta fra una pallina e l'altra, come il contatore del tavolo)
var _mb_atteso := false           # il multiball è prenotato (ritardo in corso)
var _mb_attesa_fino := 0.0        # quando parte (t + ritardo letto)
var _jackpot_valore := 0          # valore corrente del jackpot
var _jackpot_attivo := false      # i jackpot si possono prendere (dal multiball alla fine del multiball)
var _jackpot_accese := {}         # id luce -> true (le luci del jackpot lampeggianti ADESSO)
var _super_accese := {}           # id luce -> true (le luci del super jackpot)
var _luci_jackpot: Array = []     # tutte le luci del jackpot (multiball + battaglie)
var _luci_super: Array = []       # le luci del super jackpot
var _luci_contatore: Array = []   # [{valore, luce}] del contatore del blocco
var _luci_mb_tutte: Array = []    # tutte le luci governate dalla regola multiball (entrano in stato_luci)
var _jackpot_premi := {}          # "id|evento" -> voce del premio del jackpot
var _jackpot_inc := {}            # "id|evento" -> [{quanto, luce, tilt, da}]
var _super_premi := {}            # "id|evento" -> voce del premio del super jackpot
var _blocco_luce_regola := false  # la luce del blocco ha una regola sua (missione_fatta del banco): non si forza

## Si prepara una volta (collega). Le luci della regola entrano in `_luci_forzate` (spente all'inizio) così il gioco ne
## conosce lo stato, e le luci di condizione (blocco, premi, incrementi) si fotografano PRIMA di ogni evento.
func _prepara_multiball_vpx() -> void:
	_mb = {}
	_mb_blocco = {}
	_mb_jackpot = {}
	_mb_bloccate = 0
	_mb_atteso = false
	_mb_attesa_fino = 0.0
	_jackpot_valore = 0
	_jackpot_attivo = false
	_jackpot_accese = {}
	_super_accese = {}
	_luci_jackpot = []
	_luci_super = []
	_luci_contatore = []
	_luci_mb_tutte = []
	_jackpot_premi = {}
	_jackpot_inc = {}
	_super_premi = {}
	_blocco_luce_regola = false
	var mb = RegoleBase.regole_vpx(tavolo.d).get("multiball", {})
	if not mb is Dictionary or (mb as Dictionary).is_empty():
		return
	_mb = mb
	if mb.get("blocco") is Dictionary:
		_mb_blocco = mb["blocco"]
	if mb.get("jackpot") is Dictionary:
		_mb_jackpot = mb["jackpot"]
	_jackpot_valore = int(_mb_jackpot.get("valore", 0))
	for x in (_mb_blocco.get("luci_contatore", []) as Array):
		if x is Dictionary and str(x.get("luce", "")) != "":
			_luci_contatore.append({"valore": int(x.get("valore", 1)), "luce": str(x["luce"])})
			if not str(x["luce"]) in _luci_mb_tutte:
				_luci_mb_tutte.append(str(x["luce"]))
	for k in ["luci_multiball", "luci_battaglia"]:
		for l in (_mb_jackpot.get(k, []) as Array):
			if not str(l) in _luci_jackpot:
				_luci_jackpot.append(str(l))
			if not str(l) in _luci_mb_tutte:
				_luci_mb_tutte.append(str(l))
	var sup = _mb_jackpot.get("super", {})
	if sup is Dictionary:
		for l in (sup.get("luci", []) as Array):
			if not str(l) in _luci_super:
				_luci_super.append(str(l))
			if not str(l) in _luci_mb_tutte:
				_luci_mb_tutte.append(str(l))
	# indici «pezzo|evento» per premi, super premio e incrementi; le loro luci vanno fotografate prima dell'evento
	for p in (_mb_jackpot.get("premi", []) as Array):
		if not p is Dictionary:
			continue
		for e in (p.get("pezzi", []) as Array):
			if e is Dictionary:
				_jackpot_premi[str(e.get("id", "")) + "|" + str(e.get("evento", ""))] = p
		if str(p.get("luce", "")) != "":
			_luci_condizione[str(p["luce"])] = true
	if sup is Dictionary:
		for p in ((sup as Dictionary).get("premi", []) as Array):
			if not p is Dictionary:
				continue
			for e in (p.get("pezzi", []) as Array):
				if e is Dictionary:
					_super_premi[str(e.get("id", "")) + "|" + str(e.get("evento", ""))] = p
			if str(p.get("luce", "")) != "":
				_luci_condizione[str(p["luce"])] = true
	for i in (_mb_jackpot.get("incrementi", []) as Array):
		if not i is Dictionary:
			continue
		for e in (i.get("pezzi", []) as Array):
			if not e is Dictionary:
				continue
			var k2 := str(e.get("id", "")) + "|" + str(e.get("evento", ""))
			if not _jackpot_inc.has(k2):
				_jackpot_inc[k2] = []
			(_jackpot_inc[k2] as Array).append(i)
		if str(i.get("luce", "")) != "":
			_luci_condizione[str(i["luce"])] = true
	# le luci della regola: spente all'inizio, e il gioco ne conosce lo stato (entrano in stato_luci)
	for id in _luci_mb_tutte:
		_luci_forzate[id] = 0
		_luci_forzate_iniziali[id] = 0
	# la luce del BLOCCO: se ha una regola sua (missione_fatta del banco) la lascia a quella, altrimenti la spegniamo noi
	# (così il gioco ne conosce lo stato e il blocco non conta mai «a caso»)
	var luce_blocco := str(_mb_blocco.get("luce", ""))
	if luce_blocco != "":
		_luci_condizione[luce_blocco] = true
		var con_regola := false
		for chiave in ["inserti", "luci_grandi"]:
			for e in (tavolo.d.get(chiave, []) as Array):
				if e is Dictionary and str(e.get("id", "")) == luce_blocco and str(e.get("luce_modo", "")) != "":
					con_regola = true
		if not con_regola:
			_luci_forzate[luce_blocco] = 0
			_luci_forzate_iniziali[luce_blocco] = 0
		_blocco_luce_regola = con_regola
	_dichiara_multiball_vpx()

## Le righe oneste delle cose che non si agganciano (una volta sola, al carico: come fa R9E con la pallina extra).
func _dichiara_multiball_vpx() -> void:
	if _mb.is_empty():
		return
	var da := str((_mb.get("avvio", {}) as Dictionary).get("sub", ""))
	if _mb_blocco.is_empty():
		print("REGOLE_VPX multiball non agganciata da=%s: lo script fa partire il multiball ma il blocco contato non si riconosce (nessun contatore sotto una luce)" % da)
	elif (_mb_blocco.get("pezzi", []) as Array).is_empty():
		print("REGOLE_VPX multiball non agganciata blocco=%s: la Sub del blocco non è l'evento di un pezzo del nostro tavolo" % str(_mb_blocco.get("sub", "")))
	if not _mb_blocco.is_empty() and str(_mb_blocco.get("luce", "")) == "":
		print("REGOLE_VPX multiball non agganciata blocco=%s: la luce del blocco non è un inserto del nostro tavolo" % str(_mb_blocco.get("sub", "")))
	for p in (_mb_jackpot.get("premi", []) as Array):
		if not p is Dictionary:
			continue
		var luce := str(p.get("luce", ""))
		var chi := ", ".join((p.get("pezzi", []) as Array).map(func(e): return "%s/%s" % [str(e.get("id", "")), str(e.get("evento", ""))]))
		if bool(p.get("solo_battaglia", false)):
			print("REGOLE_VPX multiball premio non agganciato luce=%s da=%s: quella luce si accende solo nelle battaglie (modalità fuori da questo pezzo)" % [luce, chi])
		elif luce == "" or not (luce in _luci_mb_tutte):
			print("REGOLE_VPX multiball premio non agganciato luce=%s da=%s: il nostro gioco non ha lo stato di quella luce" % [luce, chi])
	for i in (_mb_jackpot.get("incrementi", []) as Array):
		if not i is Dictionary:
			continue
		var li := str(i.get("luce", ""))
		if li != "" and not (li in _luci_mb_tutte) and not stato_luci().has(li):
			print("REGOLE_VPX multiball incremento non agganciato luce=%s da=%s: quella luce non si accende nel nostro gioco" % [li, str(i.get("da", ""))])
	var fine = _mb_jackpot.get("fine", {})
	if _mb_jackpot.is_empty():
		print("REGOLE_VPX multiball: il tavolo fa partire il multiball ma il jackpot non si riconosce (nessuna routine di premio con un incremento)")

## Le luci della regola multiball nello stato del gioco (contatore, jackpot lampeggiante, super jackpot).
func _aggiorna_luci_multiball() -> void:
	if _luci_mb_tutte.is_empty():
		return
	for x in _luci_contatore:
		var id := str(x.get("luce", ""))
		if id != "":
			_luci_forzate[id] = 1 if _mb_bloccate >= int(x.get("valore", 1)) else 0
	for id in _luci_jackpot:
		_luci_forzate[str(id)] = 2 if (_jackpot_attivo and _jackpot_accese.has(str(id))) else 0
	for id in _luci_super:
		_luci_forzate[str(id)] = 2 if _super_accese.has(str(id)) else 0

## R13F2: LA LUCE DEL SUPER JACKPOT SI ACCENDE SOLO CON LA CONDIZIONE DELLO SCRIPT. Nel tavolo la routine
## (`EnableSuperJackpot`) è: `If bJackpot Then If l24.State + l25.State + l25a.State + l28.State + l30.State + l32.State = 0
## Then <luci del super> = 2`. La condizione arriva dai dati (`multiball.jackpot.super.cond`: le NOSTRE luci e la somma
## attesa), quindi si valuta sulle nostre luci: quelle del jackpot valgono per `_jackpot_accese` (il premio appena preso ha
## spento la sua), le altre per il nostro stato dell'evento. Se una luce non si conosce NON si accende (non si inventa).
func _accendi_super_jackpot(luce_spenta := "") -> bool:
	var somma := _somma_cond_super(luce_spenta)
	if somma < 0:
		return false
	for s2 in _luci_super:
		_super_accese[str(s2)] = true
	var com: Array = []
	var cond2: Dictionary = ((_mb_jackpot.get("super", {}) as Dictionary).get("cond", {}) as Dictionary)
	for l in (cond2.get("luci", []) as Array):
		com.append("%s=%d%s" % [str(l), int(stato_luce_gioco(str(l))), " (spenta dal premio)" if str(l) == luce_spenta else ""])
	_riga_mb("super jackpot acceso su %s: la condizione dello script è rispettata (somma = %d) | %s" % [
		", ".join(_luci_super), somma, ", ".join(com)])
	return true

## R13F2 (per le prove): il super jackpot si accenderebbe adesso? (stessa condizione, senza accendere niente)
func super_jackpot_pronto(luce_spenta := "") -> bool:
	return _somma_cond_super(luce_spenta) >= 0

## La somma degli stati delle luci della condizione del super jackpot, con la luce che il premio ha APPENA spento a 0 (nello
## script `<luce>.State = 0` viene prima di `AwardJackpot`, che chiama `EnableSuperJackpot`). -1 = non si può valutare
## (nessuna condizione, oppure una luce che il nostro gioco non sa leggere).
func _somma_cond_super(luce_spenta := "") -> int:
	var sup: Dictionary = _mb_jackpot.get("super", {}) if _mb_jackpot.get("super") is Dictionary else {}
	var cond: Dictionary = sup.get("cond", {}) if sup.get("cond") is Dictionary else {}
	var luci_cond: Array = cond.get("luci", [])
	if _luci_super.is_empty() or luci_cond.is_empty() or luci_cond.size() < int(cond.get("attese", luci_cond.size())):
		return -1
	var atteso := int(cond.get("somma", 0))
	var somma := 0
	for l in luci_cond:
		var id := str(l)
		if id == luce_spenta:
			continue                          # appena spenta dal premio: vale 0
		var st := int(stato_luce_gioco(id))
		if st < 0:
			return -1                         # luce che il nostro gioco non sa leggere: non si inventa
		somma += st
	return somma if somma == atteso else -1

## L'evento del tavolo nella regola multiball: blocco, premi del jackpot, super jackpot, incrementi. Restituisce true se
## l'evento era SUO (così chi chiama sa che è stato gestito qui).
func _evento_multiball(id: String, tipo: String) -> bool:
	if _mb.is_empty():
		return false
	var k := id + "|" + tipo
	var gestito := false
	# ---- 1) BLOCCO CONTATO: solo se la luce del blocco era accesa PRIMA del colpo (fotografia di R9E8)
	if not _mb_blocco.is_empty():
		for p in (_mb_blocco.get("pezzi", []) as Array):
			if not p is Dictionary or str(p.get("id", "")) != id or str(p.get("evento", "")) != tipo:
				continue
			gestito = true
			if bool(_mb_blocco.get("tilt", false)) and tavolo.tilt:
				_riga_mb("blocco in tilt: non conta (come lo script)")
				continue
			if not luce_accesa(str(_mb_blocco.get("luce", ""))):
				_riga_mb("blocco non contato pezzo=%s/%s: la luce %s non era accesa prima del colpo" % [id, tipo, str(_mb_blocco.get("luce", ""))])
				continue
			_mb_bloccate += 1
			# R13F: i SUONI DELLE REGOLE della Sub del blocco (le voci «ball 1/2/3 locked» del `Select Case` sul numero di
			# palline bloccate, più quelle senza condizione): il numero è quello che ha deciso il gioco; la luce del blocco
			# vale accesa perché è appena passato il controllo `luce_accesa` qui sopra (la condizione dello script).
			var luci_blocco := {str(_mb_blocco.get("luce", "")): 1} if str(_mb_blocco.get("luce", "")) != "" else {}
			SuoniRegole.suona(self, tavolo.d, str(_mb_blocco.get("sub", "")), {"numero": _mb_bloccate, "causa": "blocco",
				"luci": luci_blocco})
			# come lo script: ogni blocco SPEGNE la luce del blocco (se la luce ha una regola sua si toglie l'accensione
			# della missione, altrimenti si forza spenta: la luce la governa questa regola)
			_luci_scritte.erase(str(_mb_blocco.get("luce", "")))
			if not _blocco_luce_regola and str(_mb_blocco.get("luce", "")) != "":
				_luci_forzate[str(_mb_blocco.get("luce", ""))] = 0
			_riga_mb("blocco contato=%d/%d pezzo=%s/%s luce=%s" % [_mb_bloccate, int(_mb_blocco.get("soglia", 0)), id, tipo,
				str(_mb_blocco.get("luce", ""))])
			var soglia := int(_mb_blocco.get("soglia", 0))
			if soglia > 0 and _mb_bloccate >= soglia:
				_mb_atteso = true
				_mb_attesa_fino = t + float(_mb_blocco.get("ritardo_ms", 0)) / 1000.0
				_riga_mb("multiball prenotato: parte fra %d ms con %d palline" % [int(_mb_blocco.get("ritardo_ms", 0)),
					int((_mb.get("avvio", {}) as Dictionary).get("palline", 0))])
	# ---- 2-4) INCREMENTI, PREMIO del jackpot e SUPER JACKPOT, nell'ORDINE IN CUI LO SCRIPT LI FA (`pos` = posizione
	# dell'istruzione nella Sub: nel pilota `Target6_Hit` prende il super PRIMA e alza il jackpot DOPO). Un evento può
	# portare più effetti: si mettono in fila e si applicano in ordine.
	var azioni: Array = []
	for i in (_jackpot_inc.get(k, []) as Array):
		azioni.append({"pos": int(i.get("pos", 0)), "tipo": "inc", "voce": i})
	var pj = _jackpot_premi.get(k, null)
	if pj is Dictionary:
		azioni.append({"pos": int(pj.get("pos", 0)), "tipo": "jackpot", "voce": pj})
	var ps = _super_premi.get(k, null)
	if ps is Dictionary:
		azioni.append({"pos": int(ps.get("pos", 0)), "tipo": "super", "voce": ps})
	azioni.sort_custom(func(a, b): return int(a["pos"]) < int(b["pos"]))
	for az in azioni:
		var v: Dictionary = az["voce"]
		match str(az["tipo"]):
			"inc":
				# incremento del jackpot (dentro la sua luce e/o la guardia del tilt dello script)
				if bool(v.get("tilt", false)) and tavolo.tilt:
					continue
				if not luce_accesa(str(v.get("luce", ""))):
					continue
				_jackpot_valore += int(v.get("quanto", 0))
				_riga_mb("jackpot aumentato a %d (+%d da %s)" % [_jackpot_valore, int(v.get("quanto", 0)), str(v.get("da", ""))])
			"jackpot":
				# premio: pezzo con la luce LAMPEGGIANTE accesa (nello script `lightXX.State = 2`), poi la luce si spegne
				if not _jackpot_attivo:
					continue
				var luce := str(v.get("luce", ""))
				if luce == "" or int(stato_luce_gioco(luce)) != 2:
					continue
				if bool(v.get("tilt", false)) and tavolo.tilt:
					continue
				_jackpot_accese.erase(luce)
				_aggiorna_luci_multiball()          # la luce del jackpot preso si spegne ADESSO (come `lightXX.State = 0`)
				aggiungi_punti(_jackpot_valore)
				messaggio.emit(Testi.t("JACKPOT!"), "%s%s" % [formatta(_jackpot_valore), ("  ×%d" % punti_x) if punti_x > 1 else ""], 2.5)
				effetto.emit("jackpot", Vector2.ZERO)
				_riga_mb("jackpot preso=%d pezzo=%s/%s luce=%s spente_restanti=%d" % [_jackpot_valore, id, tipo, luce, _jackpot_accese.size()])
				# R13F: i suoni delle REGOLE del jackpot: la Sub del PEZZO che lo prende (dentro c'è la voce del tabellone,
				# con la condizione sulla luce lampeggiante che il gioco ha appena verificato) e la Sub che assegna il premio
				SuoniRegole.suona(self, tavolo.d, str(v.get("da", "")), {"causa": "jackpot"})
				SuoniRegole.suona(self, tavolo.d, str(_mb_jackpot.get("premio_sub", "")), {"causa": "jackpot"})
				_accendi_super_jackpot(luce)
			"super":
				# super jackpot: vale il jackpot × il fattore letto, poi riaccende i jackpot (come `StartJackpots`)
				if not _jackpot_attivo:
					continue
				var luce2 := str(v.get("luce", ""))
				if luce2 == "" or int(stato_luce_gioco(luce2)) != 2:
					continue
				if bool(v.get("tilt", false)) and tavolo.tilt:
					continue
				var sup: Dictionary = _mb_jackpot.get("super", {}) if _mb_jackpot.get("super") is Dictionary else {}
				var fatt := maxi(1, int(sup.get("fattore", 1)))
				var valore := _jackpot_valore * fatt
				_super_accese = {}
				aggiungi_punti(valore)
				messaggio.emit(Testi.t("SUPER JACKPOT!"), "%s%s" % [formatta(valore), ("  ×%d" % punti_x) if punti_x > 1 else ""], 3.0)
				effetto.emit("jackpot", Vector2.ZERO)
				# R10E (07/12): anche il nome del premio (gli effetti di luce del tavolo distinguono jackpot e super jackpot)
				effetto.emit("super_jackpot", Vector2.ZERO)
				_riga_mb("super jackpot preso=%d (jackpot %d ×%d) pezzo=%s/%s luce=%s" % [valore, _jackpot_valore, fatt, id, tipo, luce2])
				# R13F: i suoni delle REGOLE del super jackpot (la voce «superjackpot» dello script)
				SuoniRegole.suona(self, tavolo.d, str((_mb_jackpot.get("super", {}) as Dictionary).get("sub", "")), {"causa": "super_jackpot"})
				SuoniRegole.suona(self, tavolo.d, str(v.get("da", "")), {"causa": "super_jackpot"})
				for l in _luci_jackpot:
					if not str(l) in (_mb_jackpot.get("luci_battaglia", []) as Array):
						_jackpot_accese[str(l)] = true
				_aggiorna_luci_multiball()          # luci del super spente, jackpot riaccesi (come `StartJackpots`)
				gestito = true
	return gestito

## Il controllo del RITARDO del multiball (chiamato da `_process`, e dai test): alla scadenza entrano le palline lette.
func _process_multiball() -> void:
	if not _mb_atteso or t < _mb_attesa_fino:
		return
	_mb_atteso = false
	_mb_bloccate = 0
	_avvia_multiball_vpx()

## Il multiball del tavolo: `avvia_multiball` di RegoleBase (palline in più, salva-pallina, effetto) + le luci del jackpot.
func _avvia_multiball_vpx() -> void:
	var avvio: Dictionary = _mb.get("avvio", {}) if _mb.get("avvio") is Dictionary else {}
	var n := int(avvio.get("palline", 0))
	if n <= 0:
		n = int(_mb_blocco.get("palline", 0))
	if n <= 0:
		print("REGOLE_VPX multiball non agganciata: il numero di palline non si legge (resta il nostro multiball)")
		avvia_multiball_pieno()
		return
	_jackpot_attivo = not _mb_jackpot.is_empty()
	_jackpot_accese = {}
	_super_accese = {}
	if _jackpot_attivo:
		for l in _luci_jackpot:
			if not str(l) in (_mb_jackpot.get("luci_battaglie", []) as Array) and not str(l) in (_mb_jackpot.get("luci_battaglia", []) as Array):
				_jackpot_accese[str(l)] = true
	avvia_multiball(n)
	# R13F: i suoni delle REGOLE della Sub che fa partire il multiball (le voci «MULTIBALL» del tabellone)
	SuoniRegole.suona(self, tavolo.d, str(avvio.get("sub", "")), {"causa": "multiball"})
	var in_gioco := tavolo.palline_totali() if tavolo.has_method("palline_totali") else n + 1
	messaggio.emit(Testi.t("MULTIBALL"), Testi.t("%d palline in gioco") % in_gioco, 2.5)
	_riga_mb("multiball partito palline=%d in_gioco=%d jackpot=%d acceso=%s" % [n, in_gioco, _jackpot_valore,
		"si" if _jackpot_attivo else "no"])

## FINE MULTIBALL (resta una pallina, come lo script): le luci della fine a 0 e il jackpot smette di essere attivo. Il
## VALORE del jackpot NON si azzera (nello script `Jackpot(i)` si azzera solo a partita nuova).
func _fine_multiball() -> void:
	var era := _jackpot_attivo
	_jackpot_attivo = false
	_jackpot_accese = {}
	_super_accese = {}
	_mb_atteso = false
	if era:
		messaggio.emit(Testi.t("FINE MULTIBALL"), "", 2.0)
		_riga_mb("fine multiball: luci del jackpot a 0 (valore resta %d)" % _jackpot_valore)
	super._fine_multiball()

## Riga di traccia della regola multiball: solo con `--multiball` (o `--luci_vpx`); le dichiarazioni di ciò che non si
## aggancia escono sempre al carico (vedi `_dichiara_multiball_vpx`).
func _riga_mb(testo: String) -> void:
	if not (Parametri.argomenti.has("multiball") or Parametri.argomenti.has("luci_vpx")):
		return
	print("REGOLE_VPX multiball %s" % testo)

# ============================================================ BATTAGLIE DEL TAVOLO (modalità, R10H, 07/12/2026)
## La modalità a battaglie letta dallo script del tavolo (`desc["modalita_tavolo"]`, vedi editor/regole_script_vpx.gd) è
## giocata da `motore/modalita_battaglie.gd`: qui si prepara, si passano gli eventi dei pezzi, si aggiorna lo stato delle
## sue luci e si dà alle wizard il jackpot. Niente nomi di tavoli o di pezzi qui dentro (D-029): tutto viene dai dati.
var modalita: ModalitaBattaglie

func _prepara_modalita() -> void:
	modalita = null
	var m = tavolo.d.get(ModalitaBattaglie.CHIAVE, {})
	if not m is Dictionary or (m as Dictionary).is_empty():
		return
	var mo := ModalitaBattaglie.new(tavolo.d, self)
	if not mo.valida():
		return
	modalita = mo
	# le luci della modalità (stato delle battaglie, «pronta», obiettivo) spente all'inizio: così il gioco ne conosce lo
	# stato e le regole che le leggono (jackpot, salva-pallina, tiro abilità) non restano mute
	for id in mo.luci_governate():
		_luci_forzate[str(id)] = 0
		_luci_forzate_iniziali[str(id)] = 0
	mo.dichiara()

## Lo stato delle luci della modalità dentro `stato_luci` (dopo la regola multiball, prima delle luci scritte).
func _aggiorna_luci_battaglie() -> void:
	if modalita == null:
		return
	var st: Dictionary = modalita.stato_luci_gioco()
	for id in st:
		_luci_forzate[str(id)] = int(st[id])

## R10H: la batteria dei jackpot si apre da una wizard letta dallo script (la Sub che accende i jackpot all'avvio della
## battaglia): le luci del jackpot lampeggiano come quando parte il multiball. Se il tavolo non ha quella regola non si
## inventa niente (resta dichiarato dal lettore).
func avvia_jackpot_battaglia() -> void:
	if _mb_jackpot.is_empty():
		return
	_jackpot_attivo = true
	_jackpot_accese = {}
	_super_accese = {}
	for l in _luci_jackpot:
		if not str(l) in (_mb_jackpot.get("luci_battaglia", []) as Array):
			_jackpot_accese[str(l)] = true
	_aggiorna_luci_multiball()

## R9E3: il salva-pallina all'inizio della pallina dura i secondi del tavolo quando lo script li scrive
## (`regole_vpx.ball_save.secondi`); per i tavoli senza questa regola valgono i nostri ([regole] salva_pallina).
func secondi_salva_pallina() -> float:
	if tavolo == null:
		return super()
	var salva = RegoleBase.regole_vpx(tavolo.d).get("ball_save", {})
	if salva is Dictionary and int(salva.get("secondi", 0)) > 0:
		return float(salva["secondi"])
	return super()

## La voce dei punti (`punti_pezzi`) di questo evento appartiene al tiro abilità? (la sua variabile è quella del tiro)
func _voce_del_tiro(voce: Dictionary) -> bool:
	var variabile := str(_tiro_vpx.get("variabile", "")).to_lower()
	return variabile != "" and str(voce.get("variabile", "")).to_lower() == variabile

## Questo pezzo/evento è uno di quelli che danno il tiro abilità?
func _evento_del_tiro(id: String, tipo: String) -> bool:
	for p in (_tiro_vpx.get("pezzi", []) as Array):
		if p is Dictionary and str(p.get("id", "")) == id and str(p.get("evento", "")) == tipo:
			return true
	return false

## Il tiro abilità è armato? La finestra si apre quando la pallina lascia la corsia di lancio: da lì partono i `secondi`
## dello script (se li scrive) e da lì un colpo su un altro pezzo lo spegne (vedi `_evento_tavolo`).
func tiro_abilita_armato() -> bool:
	if not _tiro_armato:
		return false
	if _tiro_scadenza == 0.0 and tavolo != null and tavolo.pallina_in_corsia == null:
		# la pallina è uscita dalla molla: da qui la finestra è APERTA (e da qui il primo colpo la chiude)
		_tiro_finestra = true
		var secondi := float(_tiro_vpx.get("secondi", 0.0))
		_tiro_scadenza = t + secondi if secondi > 0.0 else -1.0
	if _tiro_scadenza > 0.0 and t >= _tiro_scadenza:
		_tiro_armato = false
		_tiro_scadenza = -1.0
		_riga_tiro_vpx("spento", 0)
	return _tiro_armato

## R13F2: il tiro abilità si può PRENDERE adesso? Armato E con la finestra del lancio aperta: nello script `bSkillShotReady`
## vale dal lancio fino al primo colpo (o al timer), non da sempre.
func tiro_abilita_prendibile() -> bool:
	return tiro_abilita_armato() and _tiro_finestra

## R9E3 (prova con `--regole_vpx`): una riga per il tiro abilità. Vuota per i tavoli che non ne hanno.
func _riga_tiro_vpx(stato_tiro: String, valore: int) -> void:
	if _tiro_vpx.is_empty() or not Parametri.argomenti.has("regole_vpx"):
		return
	if stato_tiro == "preso":
		print("REGOLE_VPX skill_shot preso valore=%d prossimo=%d variabile=%s" % [valore, _tiro_valore,
			str(_tiro_vpx.get("variabile", ""))])
	elif stato_tiro == "armato":
		print("REGOLE_VPX skill_shot armato valore=%d da=%s" % [valore, str(_tiro_vpx.get("da", ""))])
	else:
		print("REGOLE_VPX skill_shot spento")

## R9E3: la pallina extra del tavolo (raccolta e accensione, vedi la sezione). Vuota per i tavoli che non ne hanno.
func _extra_ball_vpx(id: String, tipo: String, pos: Vector2) -> void:
	if _extra_vpx.is_empty():
		return
	var raccolta = _extra_vpx.get("raccolta", {})
	if raccolta is Dictionary and str(raccolta.get("id", "")) == id and str(raccolta.get("evento", "")) == tipo:
		# R9E8: lo script raccoglie solo sotto la sua luce accesa (`raccolta.luce`, id nostro): se la luce non è accesa
		# in questo momento (prima dell'evento) non si raccoglie niente, come in VPX.
		if luce_accesa(str(raccolta.get("luce", ""))):

			# R13F: i suoni delle REGOLE della Sub che fa raccogliere la pallina extra
			SuoniRegole.suona(self, tavolo.d, str(raccolta.get("sub", "")), {"causa": "pallina_extra"})
			if raccogli_extra(pos):
				if Parametri.argomenti.has("regole_vpx"):
					print("REGOLE_VPX extra raccolto pezzo=%s evento=%s accese=%d" % [id, tipo, extra_accese])
	var acceso := false
	for a in (_extra_vpx.get("accesa_da", []) as Array):
		if not a is Dictionary or not bool(a.get("agganciata", false)):
			continue
		for p in (a.get("pezzi", []) as Array):
			if p is Dictionary and str(p.get("id", "")) == id and str(p.get("evento", "")) == tipo:
				accendi_extra("%s · %s" % [id, tipo])
				if Parametri.argomenti.has("regole_vpx"):
					print("REGOLE_VPX extra acceso pezzo=%s evento=%s da=%s accese=%d" % [id, tipo, str(a.get("sub", "")),
						extra_accese])
				# R13F: i suoni delle REGOLE della Sub che ACCENDE la pallina extra (la voce dello script)
				SuoniRegole.suona(self, tavolo.d, str(a.get("sub", "")), {"causa": "pallina_extra_accesa"})
				acceso = true
				break
		if acceso:
			break

func _evento_tavolo(tipo: String, id: String, pos: Vector2) -> void:
	# R9E8: le condizioni di luce delle voci del tavolo si leggono sul tavolo com'era QUANDO il pezzo è stato colpito
	# (in VPX la condizione è valutata prima degli effetti del colpo): si fotografa lo stato e poi si applica l'evento.
	var prima := _stato_luci_evento
	_fotografa_luci_condizione()
	_evento_tavolo_corpo(tipo, id, pos)
	_stato_luci_evento = prima

func _evento_tavolo_corpo(tipo: String, id: String, pos: Vector2) -> void:
	# R9 (06/12): se il tavolo importato da VPX porta i punti di QUESTO pezzo/evento (letti dallo script, desc["punti_pezzi"])
	# valgono quelli al posto dei nostri fissi, SOLO per quel pezzo/evento. I nostri moltiplicatori (punti_x) e il tilt
	# restano: in tilt `aggiungi_punti` non dà niente, come lo script che controlla Tilted.
	# R13F2 (12/12/2026): IL TIRO ABILITÀ VIENE PRIMA DI TUTTO. Nello script la Sub del pezzo comincia con
	# `If bSkillShotReady Then Awardskillshot : Exit Sub`: quando il tiro abilità è aperto quel colpo dà SOLO il premio del
	# tiro e non fa nient'altro (niente punti del pezzo, contatori del bonus, jackpot, super jackpot, battaglie, pallina
	# extra). E si prende UNA volta sola: `AwardSkillShot` chiama `ResetSkillShotTimer_Timer`, che spegne il tiro.
	var del_tiro := _evento_del_tiro(id, tipo)
	if del_tiro and tiro_abilita_prendibile():
		var premio := _tiro_valore
		_tiro_valore += int(_tiro_vpx.get("aumento", 0))
		_tiro_armato = false
		_tiro_finestra = false
		_tiro_scadenza = -1.0
		_riga_tiro_vpx("preso", premio)
		# R13F: i suoni delle REGOLE della Sub del tiro abilità (la voce letta dallo script nel premio)
		SuoniRegole.suona(self, tavolo.d, str(_tiro_vpx.get("da", "")), {"causa": "skill_shot"})
		effetto.emit("skill_shot", pos)          # R10E: il tiro abilità è stato preso (effetti di luce)
		aggiungi_punti(premio)
		return                                   # `Exit Sub`: da questo colpo non viene nient'altro (come lo script)
	var voce := RegoleBase.punti_dal_tavolo(tavolo.d, id, tipo)
	var base := int(PUNTI.get(tipo, 0))
	if not voce.is_empty():
		base = int(voce.get("punti", 0))
	# R9E3 (06/12): la voce di punti la cui VARIABILE è quella del tiro abilità appartiene al tiro abilità: i suoi punti
	# fissi non si sommano MAI (col tiro abilità chiuso li dà il ramo Else dello script del tavolo).
	if _voce_del_tiro(voce):
		base = 0
	var prima := punti
	# R9C: qui si passano i punti BASE: il moltiplicatore `punti_x` lo applica `aggiungi_punti` (una volta sola).
	aggiungi_punti(base)
	if not voce.is_empty() and Parametri.argomenti.has("punti_tavolo"):
		_confronta_punti(id, tipo, int(voce.get("punti", 0)), punti - prima, _voce_del_tiro(voce))
	conta(tipo)
	# R9B (06/12): i contatori del bonus di fine pallina alzati da QUESTO pezzo/evento, letti dallo script del tavolo
	# (desc["bonus_tavolo"]): si azzerano come gli altri a inizio pallina e fanno le voci del bonus.
	for inc in bonus_incrementi.get(id + "|" + tipo, []):
		conta(RegoleBase.chiave_bonus(str(inc["contatore"])), int(inc["quanto"]))
	colpiti[id] = true
	# R11A: i timer e le buche comandati dallo script del tavolo (stato di PRIMA compreso: `colpiti` è già aggiornato)
	_evento_timer(id, tipo)
	# R11C: i meccanismi a due stati (rampa su/giù) comandati dallo script
	_evento_meccanismo(id, tipo)
	# R9E3 (06/12): le altre attivazioni del salva-pallina del tavolo riaccendono il salva-pallina da un evento di un pezzo
	for a in _salva_altre:
		var trovato := false
		for p in (a.get("pezzi", []) as Array):
			if p is Dictionary and str(p.get("id", "")) == id and str(p.get("evento", "")) == tipo:
				trovato = true
				break
		if trovato:
			# R9E8: la voce vale solo se la sua LUCE di condizione è accesa (stato di PRIMA dell'evento); le voci senza
			# luce valgono come prima. `luce_accesa("")` è vero.
			# R10A (prova con `--luci_vpx`): la riga dice lo stato della luce che decide, per ogni pezzo che la chiede
			if Parametri.argomenti.has("luci_vpx"):
				print("LUCI_VPX salva_pallina pezzo=%s/%s luce=%s stato_prima=%d agganciata=%s" % [id, tipo,
					str(a.get("luce", "")), stato_luce_gioco(str(a.get("luce", ""))),
					"si" if luce_accesa(str(a.get("luce", ""))) else "no"])
			if not luce_accesa(str(a.get("luce", ""))):
				continue
			var secondi := float(a.get("secondi", 0))
			salva_fino = t + secondi
			_riga_salva_vpx(secondi, "altra", str(a.get("da", "")))
			# R13F: i suoni delle REGOLE della Sub che riarma il salva-pallina
			SuoniRegole.suona(self, tavolo.d, str(a.get("da", "")), {"causa": "salva_pallina"})
			effetto.emit("salva_pallina_attivo", pos)     # R10E: il salva-pallina è stato (ri)armato
	# R9E3/R9E4 (06/12): il tiro abilità si spegne al primo colpo su un PEZZO del tavolo che NON è uno dei suoi, ma solo
	# dopo la corsia di lancio. Contano solo gli eventi dei pezzi (`EVENTI_PEZZI`): gli avvisi del motore come
	# `rampa_entrata`, `deviatore`, `lama`, `lancio`, `ricaduta` non sono colpi e non lo spengono.
	if _tiro_armato and not del_tiro and tipo in EVENTI_PEZZI and _tiro_finestra:
		_tiro_armato = false
		_tiro_finestra = false
		_tiro_scadenza = -1.0
		_riga_tiro_vpx("spento", 0)
	# R9E3: pallina extra del tavolo (raccolta col pezzo/evento letto, accensione dagli eventi agganciati)
	_extra_ball_vpx(id, tipo, pos)
	# R10B3 (07/12): il blocco contato, i premi del jackpot, il super jackpot e gli incrementi del tavolo (le luci di
	# condizione sono la fotografia di PRIMA del colpo, R9E8)
	_evento_multiball(id, tipo)
	# R10H (07/12): le BATTAGLIE: lo stesso colpo che conta il blocco può anche far partire la battaglia pronta (nello
	# script le due regole stanno nella stessa routine, una dopo l'altra) o far avanzare quella in corso
	if modalita:
		modalita.evento(tipo, id, pos, t)
	# R10A: lo SCAMBIO di due luci fatto da questa Sub (le fionde) agisce sullo stato vero delle nostre luci
	_evento_scambio(id, tipo)
	# v0.34: pallina chiusa in una prigione (lock vero) fuori dal multiball: ne arriva un'altra nella corsia di lancio,
	# altrimenti il gioco restava senza palline libere
	if tipo == "prigione" and not multiball and tavolo.has_method("palline_in_prigione") and tavolo.palline_totali() - tavolo.palline_in_prigione() <= 0:
		tavolo.aggiungi_palline(1, false)
	if tipo == "sensore":
		_corsia(id, pos)
	if conquista:
		conquista.evento(tipo, id, pos, t)
	if missioni:
		# R10A: le luci delle missioni-banco si accendono al completamento, con la condizione dello script
		var fatte: Dictionary = missioni.completate.duplicate()
		missioni.evento(tipo, id, pos, t)
		_luci_scritte_dal_banco(fatte)
	_segreto(tipo, id, pos)
	if tipo == "bersaglio" and tavolo.has_method("rialza"):
		# v0.7: FILA di bersagli abbattibili tutta giù = premio, poi dopo 1 s si rialza (regola minima, poi i mattoncini)
		var gruppo := ""
		for b in tavolo.d["bersagli"]:
			if b["id"] == id:
				gruppo = str(b.get("gruppo", ""))
		if gruppo == "":
			return
		# R9D: gruppo già coperto da un banco importato → il premio lo dà la missione del banco, non anche questa regola
		if _banchi_gruppi.has(gruppo):
			return
		var tutti := true
		var quanti := 0
		for b in tavolo.d["bersagli"]:
			if str(b.get("gruppo", "")) == gruppo and bool(b.get("abbattibile", false)):
				quanti += 1
				tutti = tutti and bool(tavolo.bersagli_giu.get(b["id"], false))
		if tutti and quanti > 0:
			aggiungi_punti(PUNTI_FILA)
			conta("fila")
			if conquista:
				conquista.evento("fila", gruppo, pos, t)
			if missioni:
				missioni.evento("fila", gruppo, pos, t)
			await get_tree().create_timer(1.0).timeout
			tavolo.rialza(gruppo)

## R9: confronto (solo con `--punti_tavolo`) fra i punti letti dallo script e quelli dati davvero a quell'evento.
## Una riga per evento accaduto e il riepilogo `uguali=N diversi=M` alla fine (motore/main.gd).
## R9E5 (06/12): le voci del TIRO ABILITÀ (`_voce_del_tiro`) non si confrontano col loro valore fisso, perché danno il
## premio che sale (500000, 750000…): la loro riga porta `tiro=<variabile>` e non conta né fra gli uguali né fra i diversi.
var _punti_uguali := 0
var _punti_diversi := 0

func _confronta_punti(id: String, tipo: String, attesi: int, dati: int, del_tiro := false) -> void:
	if del_tiro:
		print("PUNTI_TAVOLO evento=%s/%s attesi=%d dati=%d tiro=%s" % [id, tipo, attesi, dati,
			str(_tiro_vpx.get("variabile", ""))])
		return
	if attesi == dati:
		_punti_uguali += 1
	else:
		_punti_diversi += 1
	print("PUNTI_TAVOLO evento=%s/%s attesi=%d dati=%d" % [id, tipo, attesi, dati])

func riassunto_punti_tavolo() -> String:
	return "PUNTI_TAVOLO uguali=%d diversi=%d" % [_punti_uguali, _punti_diversi]

func _voci_bonus() -> Array:
	# R9B (06/12): se il tavolo importato da VPX ha il bonus di fine pallina nello script (desc["bonus_tavolo"]) le voci
	# sono quelle del tavolo: contatore × valore per unità, contatori alzati dagli eventi dei pezzi. Senza, come prima.
	var b := RegoleBase.bonus_del_tavolo(tavolo.d)
	var voci: Array = b.get("voci", []) if b.get("voci") is Array else []
	if voci.is_empty():
		var v := []
		for k in ["bumper", "bersaglio", "rampa"]:
			if contatori.has(k):
				v.append([k.to_upper(), int(contatori[k]) * 100])
		return v
	var out: Array = []
	for voce in voci:
		if not voce is Dictionary:
			continue
		var n := int(contatori.get(RegoleBase.chiave_bonus(str(voce.get("contatore", ""))), 0))
		var nome := str(voce.get("nome", ""))
		if nome == "":
			nome = str(voce.get("contatore", "")).to_upper()
		out.append([nome, n * int(voce.get("valore", 0))])
	return out

## R9B: il moltiplicatore del bonus parte dal valore iniziale letto nello script del tavolo (1 se non c'è o non si sa).
func moltiplicatore_iniziale() -> int:
	var m = RegoleBase.bonus_del_tavolo(tavolo.d).get("moltiplicatore", {})
	var i := int(m.get("iniziale", 0)) if m is Dictionary else 0
	return i if i > 0 else 1

## R9B (prova, `--bonus_tavolo`): una riga per voce del bonus e una riga di confronto fra il totale dato e quello
## ricalcolato dai dati del tavolo (contatori × valore, poi × moltiplicatore; in tilt zero).
func _prova_bonus(voci: Array, totale: int, dato: int) -> void:
	var b := RegoleBase.bonus_del_tavolo(tavolo.d)
	if b.is_empty() or not Parametri.argomenti.has("bonus_tavolo"):
		return
	var atteso := 0
	for voce in (b.get("voci", []) as Array):
		if not voce is Dictionary:
			continue
		var n := int(contatori.get(RegoleBase.chiave_bonus(str(voce.get("contatore", ""))), 0))
		var parz := n * int(voce.get("valore", 0))
		atteso += parz
		print("BONUS_TAVOLO voce=\"%s\" contatore=%s quanto=%d valore=%d parziale=%d totale=%d molt=%d" % [
			str(voce.get("nome", "")), str(voce.get("contatore", "")), n, int(voce.get("valore", 0)), parz,
			parz * moltiplicatore, moltiplicatore])
	atteso *= moltiplicatore
	if tavolo.tilt:
		atteso = 0
	print("BONUS_TAVOLO totale=%d molt=%d atteso=%d dato=%d uguale=%s tilt=%s voci=%d" % [totale, moltiplicatore,
		atteso, dato, "vero" if atteso == dato else "falso", "vero" if tavolo.tilt else "falso", voci.size()])

func riga_missioni() -> String:
	var r := missioni.riga() if missioni else ""
	# R10H: la riga delle battaglie (quante vinte e cosa chiede quella in corso o quella pronta), in coda
	if modalita:
		var rb := modalita.riga()
		if rb != "":
			r = rb if r == "" else r + "   " + rb
	if conquista:
		r = conquista.riga() if r == "" else conquista.riga() + "   " + r
	return r

func obiettivo() -> String:
	if stato != GIOCO:
		return ""
	if missioni:
		var s := missioni.obiettivo(t)
		if s != "":
			return s
	# R10H: nessuna missione in corso o pronta → vale la battaglia (in corso, oppure il tiro per farla partire)
	return modalita.obiettivo(t) if modalita else ""

## v0.11: luci del piano che seguono la loro regola (RegiaDati.MODI_LUCE: guida al tiro, missione, barra, multiball…).
## 02/12 (PERF-007): l'elenco delle luci con regola si prepara UNA volta e le luci con la STESSA regola (stesso modo,
## riferimento, parte, schema e passo: nel tavolo pilota 43 luci «gi», 29 «colpito»…) si calcolano una volta sola per
## aggiornamento; prima ogni luce rifaceva tutto (letture di testo, ricerche nelle missioni) 30 volte al secondo.
## Il risultato è identico a quello di prima (prova: `--verifica_luci`, e test_mattoncini).
var _luci_regola: Array = []          # [id, indice del gruppo]
var _gruppi_luce: Array = []          # un'info rappresentante per ogni regola diversa
var _luci_regola_n := -1              # quante luci c'erano quando l'elenco è stato preparato (se cambia, si rifà)

func _prepara_luci_regola() -> void:
	_luci_regola = []
	_gruppi_luce = []
	var chiavi := {}
	# 01/12: anche le luci grandi dei tavoli importati (parete, lampi, luci delle situazioni) seguono la loro regola
	var elenco: Array = (tavolo.d.get("inserti", []) as Array) + (tavolo.d.get("luci_grandi", []) as Array)
	for info in elenco:
		if info is Dictionary and str(info.get("luce_modo", "")) != "":
			var k := "%s|%s|%s|%s|%s|%s" % [info.get("luce_modo", ""), info.get("luce_rif", ""), info.get("luce_parte", ""),
				info.get("luce_su", ""), info.get("luce_schema", ""), info.get("luce_passo", "")]
			if not chiavi.has(k):
				chiavi[k] = _gruppi_luce.size()
				_gruppi_luce.append(info)
			_luci_regola.append([info["id"], chiavi[k]])
	_luci_regola_n = elenco.size()

func stato_luci() -> Dictionary:
	var n := (tavolo.d.get("inserti", []) as Array).size() + (tavolo.d.get("luci_grandi", []) as Array).size()
	if n != _luci_regola_n:
		_prepara_luci_regola()
	var valori: Array = []
	valori.resize(_gruppi_luce.size())
	for i in _gruppi_luce.size():
		valori[i] = RegiaDati.stato_luce(_gruppi_luce[i], self)
	var l := {}
	for e in _luci_regola:
		l[e[0]] = valori[e[1]]
	# R10B3: le luci della regola multiball (contatore del blocco, jackpot, super jackpot) hanno lo stato della regola
	_aggiorna_luci_multiball()
	# R10H: le luci delle BATTAGLIE (stato 0/2/1, luci «pronta», luci obiettivo della battaglia in corso) si sovrappongono
	# a quelle della regola multiball: nello script le luci obiettivo si accendono solo durante la loro battaglia
	_aggiorna_luci_battaglie()
	# R10A: le luci che lo script del tavolo SCRIVE (missioni-banco, scambi) si sovrappongono alle regole
	_applica_luci_scritte(l)
	# R11A: e le luci scritte nel CORPO di un timer comandato dallo script seguono il timer (accese mentre gira)
	_applica_luci_timer(l)
	return l

## Prova (sviluppo, `--verifica_luci`): lo stato delle luci come si calcolava prima, una luce alla volta.
func stato_luci_diretto() -> Dictionary:
	var l := {}
	for info in (tavolo.d.get("inserti", []) as Array) + (tavolo.d.get("luci_grandi", []) as Array):
		if info is Dictionary and str(info.get("luce_modo", "")) != "":
			l[info["id"]] = RegiaDati.stato_luce(info, self)
	_applica_luci_scritte(l)
	return l
