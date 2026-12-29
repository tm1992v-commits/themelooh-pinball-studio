# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## Regole comuni a tutti i tavoli: partita, palline, punteggio, salva-pallina, bonus di fine pallina,
## multiball, tilt, record. Le regole di un tavolo (missioni) estendono questa classe e ridefiniscono
## `_evento_tavolo`, `_inizio_pallina`, `_voci_bonus` e `stato_luci`.
class_name RegoleBase
extends Node

signal punteggio_cambiato(totale: int)
signal messaggio(titolo: String, sotto: String, durata: float)
signal effetto(nome: String, posizione: Vector2)        # per grafica, luci e audio
signal stato_cambiato(stato: int)
## v0.31: vernice per la grafica (strato vernice, tiri delle torrette): cosa = macchia | cancella | tiro | preavviso |
## anello | linea_rampa | pulisci. Solo disegno: non tocca mai la fisica.
signal pittura(cosa: String, dati: Dictionary)

enum { ATTESA, GIOCO, FINE_PALLINA, GAME_OVER, PREMIO }   # PREMIO: proposta del video con premio (21/11)

const FILE_RECORD := "user://record.cfg"

var tavolo: TavoloFisico
var stato := ATTESA
var punti := 0
var pallina := 0
var palline_max := 3
var moltiplicatore := 1             # moltiplicatore del bonus di fine pallina
var punti_x := 1                    # moltiplicatore dei punti (modalità speciali)
var multiball := false
var salva_fino := 0.0               # tempo (s) fino a cui la pallina persa viene restituita
var salva_tutte_fino := -1.0        # v0.34 salva-pallina VELOCE: fino a qui ogni pallina persa torna (anche più volte)
var record := 0
var salva_record := true             # i test non toccano il record vero
const CREDITI_MASSIMI := 30
signal crediti_cambiati(n: int)
var crediti := 0                      # gettoni inseriti e non ancora giocati (tavoli senza script vero)
var contatori := {}                  # contatori della pallina per il bonus
## R9B: indice «pezzo|evento» → incrementi dei contatori del bonus letto dallo script del tavolo ({} se non c'è).
var bonus_incrementi := {}
var avvisi_tilt := 0
var _ultima_spinta := -99.0
var t := 0.0                         # tempo di partita (s)
var titolo := "PINBALL"                 # nome del tavolo sul tabellone
# Pallina extra come nei flipper veri (20/11, regola comune a tutti i flipper: REGOLE_FLIPPER.md, sezione 11):
# - si guadagna col punteggio di rigioco (2 livelli per partita) o raccogliendo una pallina extra ACCESA da un obiettivo;
# - non fa avanzare il numero della pallina: a fine pallina, dopo il bonus, TIRA ANCORA lo stesso giocatore;
# - luce TIRA ANCORA (tondo tra le palette) accesa fissa finché c'è una pallina extra da giocare;
# - limiti: al massimo N per pallina in gioco e N per partita; oltre il limite vale punti (come le macchine vere);
# - il TILT fa perdere la pallina in gioco e il suo bonus, non le palline extra già guadagnate.
var extra_palline := 0               # palline extra guadagnate e non ancora giocate
var extra_accese := 0                # palline extra accese, da raccogliere col tiro indicato dalla luce rossa
var extra_partita := 0               # palline extra date in questa partita
var extra_pallina := 0               # palline extra date durante la pallina in gioco
var rigioco_livello := 0             # livelli del punteggio di rigioco già raggiunti
var tira_ancora := false             # la pallina in gioco è una pallina extra

func collega(t_: TavoloFisico) -> void:
	tavolo = t_
	tavolo.evento.connect(registra)
	tavolo.pallina_persa.connect(_pallina_persa)
	bonus_incrementi = indice_bonus(tavolo.d)     # R9B: chi alza i contatori del bonus del tavolo (una volta sola)
	var cfg := ConfigFile.new()
	if cfg.load(FILE_RECORD) == OK:
		record = int(cfg.get_value("record", "punti", 0))
	# v0.23: classifica dei migliori con il nome (si spegne dal tavolo: desc["classifica"] = false)
	if bool(tavolo.d.get("classifica", true)):
		classifica = ClassificaTavolo.new(str(tavolo.d.get("nome", "")), salva_record and not Parametri.argomenti.has("prova"), titolo, str(tavolo.d.get("codice_tavolo", "")), int(tavolo.d.get("versione_regole", 1)))

# ---------------------------------------------------------------- CLASSIFICA e NOME (v0.23, CL1)
var classifica: ClassificaTavolo
var scrittura: ScritturaNome = null
signal nome_da_scrivere(s)
signal nome_registrato(nome: String, posto: int)
var _coda_nomi: Array = []
var _nome_in_corso := false

func scrive_iniziali() -> bool:
	return scrittura != null and not scrittura.finita

## Palette: carattere precedente (−1) o successivo (+1).
func iniziali_cambia(verso: int) -> void:
	if scrittura != null:
		scrittura.cambia(verso)

## START o lancio: conferma il carattere; su FINE il punteggio entra in classifica.
func iniziali_conferma() -> void:
	if scrittura != null and scrittura.conferma():
		registra_nome()

## Mette in classifica il nome scelto: ritorna il posto (0 = primo) o -1.
func registra_nome() -> int:
	if scrittura == null:
		return -1
	var nome := scrittura.nome_finale()
	var punti_scritti := scrittura.punti
	scrittura = null
	var posto := classifica.inserisci(nome, punti_scritti) if classifica else -1
	messaggio.emit(Testi.t("CLASSIFICA"), "%d° posto: %s  %s" % [posto + 1, nome, RegoleBase.formatta(punti_scritti)], 4.0)
	nome_registrato.emit(nome, posto)
	if nome_da_scrivere.get_connections().is_empty():
		prossimo_nome()
	return posto

## A fine partita: se il punteggio entra in classifica (e non è autoplay) chiede il nome.
func chiedi_nome(p: int) -> bool:
	if classifica == null or p <= 0:
		return false
	if tavolo != null and tavolo.autoplay:
		return false
	var pos := classifica.posizione(p)
	if pos < 0:
		return false
	if _nome_in_corso:
		_coda_nomi.append(p)
		return true
	_nome_in_corso = true
	scrittura = ScritturaNome.new(p, pos)
	nome_da_scrivere.emit(scrittura)
	return true

## Passa al prossimo punteggio in coda (uno dopo l'altro); salta chi non entra più in classifica.
func prossimo_nome() -> void:
	_nome_in_corso = false
	while not _coda_nomi.is_empty():
		var p: int = _coda_nomi.pop_front()
		if chiedi_nome(p):
			return

## Un gettone (tasto 5): si conta sempre, anche a partita in corso, fino a CREDITI_MASSIMI. Vero se è entrato.
func metti_gettone() -> bool:
	if crediti >= CREDITI_MASSIMI:
		return false
	crediti += 1
	crediti_cambiati.emit(crediti)
	return true

## START: serve un gettone. Vero se la partita è partita.
func avvia_con_gettone() -> bool:
	if stato != ATTESA and stato != GAME_OVER:
		return false
	if crediti <= 0:
		messaggio.emit(Testi.t("NESSUN GETTONE"), Testi.t("METTI UN GETTONE (5)"), 2.0)
		return false
	crediti -= 1
	crediti_cambiati.emit(crediti)
	nuova_partita()
	return true

func nuova_partita() -> void:
	_coda_nomi.clear()
	_nome_in_corso = false
	scrittura = null
	tavolo.togli_tutte()
	punti = 0
	pallina = 0
	palline_max = int(Parametri.valore("regole", "palline", 3))
	premio_usato = false
	_azzera_extra()
	_azzera_partita()
	punteggio_cambiato.emit(punti)
	_nuova_pallina()

## `extra` = la pallina è una pallina extra (TIRA ANCORA): il numero della pallina non cambia.
func _nuova_pallina(extra := false) -> void:
	if not extra:
		pallina += 1
	tira_ancora = extra
	extra_pallina = 0
	moltiplicatore = moltiplicatore_iniziale()
	punti_x = 1
	multiball = false
	contatori = {}
	avvisi_tilt = 0
	tavolo.tilt = false
	tavolo.accendi_kickback()
	salva_fino = -1.0
	salva_tutte_fino = -1.0
	_imposta_stato(GIOCO)
	_inizio_pallina()
	tavolo.aggiungi_palline(1, false)
	if extra:
		messaggio.emit(Testi.t("TIRA ANCORA"), Testi.t("pallina extra · pallina %d") % pallina, 2.0)
	else:
		messaggio.emit(Testi.t("PALLINA %d") % pallina, "", 1.5)

## Il salva-pallina parte quando la pallina lascia la corsia di lancio (non mentre è ferma nella corsia).
func _avvia_salva() -> void:
	var secondi := secondi_salva_pallina()
	salva_fino = t + secondi
	_riga_salva_vpx(secondi)
	# R10E (07/12): il salva-pallina è stato armato adesso (in VPX è la routine del tavolo che lo chiama): gli effetti di
	# luce agganciati a questo momento partono qui (motore/effetti_luci.gd)
	effetto.emit("salva_pallina_attivo", Vector2.ZERO)

## R9E (06/12/2026): quanti secondi dura il salva-pallina quando la pallina parte. I tavoli importati da VPX usano quelli
## letti dallo script del tavolo (`regole_vpx.ball_save.secondi`, vedi editor/regole_script_vpx.gd); gli altri il nostro
## valore ([regole] salva_pallina, 8 s di serie).
func secondi_salva_pallina() -> float:
	return float(Parametri.valore("regole", "salva_pallina", 8.0))

# ================================================================ REGOLE LETTE DALLO SCRIPT DEL TAVOLO (R9E/R9E3)
## Le tre regole che lo script di un tavolo VPX scrive con le SUE routine (salva-pallina, tiro abilità, pallina extra),
## lette dal corpo dello script da `editor/regole_script_vpx.gd`: la chiave della descrizione del tavolo.
## Formato: {"ball_save"?, "skill_shot"?, "extra_ball"?} (le chiavi che il tavolo ha davvero).
const CHIAVE_REGOLE := "regole_vpx"

## Gli eventi dei PEZZI del tavolo (R9E4, 06/12/2026): sono gli stessi che `SuoniScriptVPX.EVENTI_LISTA` aggancia, cioè
## quelli che il nostro motore manda da un pezzo vero (bumper, fionda, elastico, bersaglio, sensore, buca, cancello,
## spinner, captive). Gli ALTRI avvisi del motore (rampa_entrata, rampa_fallita, deviatore, lama, lancio, ricaduta,
## portale, prigione, kickback, passaggio…) NON sono colpi su un pezzo: per le regole del tavolo (il tiro abilità, che si
## spegne al primo colpo su un altro pezzo) non contano. `tests/test_mattoncini.gd` controlla che questa lista sia quella
## di `EVENTI_LISTA`: se una delle due cambia, la prova lo dice (D-029: vale per tutti i tavoli, qui non si scrivono nomi).
const EVENTI_PEZZI := ["bumper", "fionda", "elastico", "bersaglio", "sensore", "buca", "cancello", "spinner", "captive"]

## Le regole del tavolo (desc["regole_vpx"]); {} se il tavolo non ne ha (allora valgono le nostre regole fisse).
static func regole_vpx(desc: Dictionary) -> Dictionary:
	var r = desc.get(CHIAVE_REGOLE, {})
	return r if r is Dictionary else {}

## R9E3 (06/12/2026, prova con `--regole_vpx`): la riga del salva-pallina che parte, solo per i tavoli che hanno
## `regole_vpx.ball_save` (i tavoli senza regole non stampano niente). `origine` = "inizio_pallina" (l'attivazione
## dell'inizio pallina) oppure "altra" (un'altra attivazione agganciata a un evento di un pezzo).
func _riga_salva_vpx(secondi: float, origine := "inizio_pallina", da := "") -> void:
	if not Parametri.argomenti.has("regole_vpx") or tavolo == null:
		return
	var b = regole_vpx(tavolo.d).get("ball_save", {})
	if not b is Dictionary:
		return
	if da == "":
		da = str(b.get("da", ""))
	print("REGOLE_VPX ball_save origine=%s secondi=%d da=%s routine=%s flag=%s" % [origine, int(round(secondi)), da,
		str(b.get("routine", "")), str(b.get("flag", ""))])

func salva_attivo() -> bool:
	return t < salva_fino

func in_gioco() -> bool:
	return stato == GIOCO

func _imposta_stato(s: int) -> void:
	stato = s
	stato_cambiato.emit(s)

func aggiungi_punti(n: int) -> void:
	if stato != GIOCO or tavolo.tilt:
		return
	punti += n * punti_x
	punteggio_cambiato.emit(punti)
	_controlla_rigioco()

# ================================================================ pallina extra
## Livelli del punteggio di rigioco ([regole] punti_rigioco e punti_rigioco_2; 0 = spento).
func livelli_rigioco() -> Array:
	var l: Array = []
	for k in ["punti_rigioco", "punti_rigioco_2"]:
		var v := int(Parametri.valore("regole", k, 0))
		if v > 0 and (l.is_empty() or v > int(l[-1])):
			l.append(v)
	return l

## Prossimo punteggio di rigioco da raggiungere (0 = nessuno).
func prossimo_rigioco() -> int:
	var l := livelli_rigioco()
	return int(l[rigioco_livello]) if rigioco_livello < l.size() else 0

func _controlla_rigioco() -> void:
	var l := livelli_rigioco()
	while rigioco_livello < l.size() and punti >= int(l[rigioco_livello]):
		rigioco_livello += 1
		effetto.emit("rigioco", Vector2.ZERO)
		premia_extra(Vector2.ZERO, Testi.t("RIGIOCO A %s PUNTI") % formatta(int(l[rigioco_livello - 1])))

## Dà una pallina extra (TIRA ANCORA a fine pallina). Oltre i limiti vale punti. Restituisce true se data davvero.
func premia_extra(pos := Vector2.ZERO, motivo := "") -> bool:
	var max_partita := int(Parametri.valore("regole", "extra_max_partita", 4))
	var max_pallina := int(Parametri.valore("regole", "extra_max_pallina", 2))
	if extra_partita >= max_partita or extra_pallina >= max_pallina:
		var v := int(Parametri.valore("regole", "extra_valore", 250000))
		aggiungi_punti(v)
		messaggio.emit(Testi.t("PALLINA EXTRA = PUNTI"), Testi.t("limite raggiunto  +") + formatta(v * punti_x), 2.0)
		effetto.emit("extra_punti", pos)
		return false
	extra_palline += 1
	extra_partita += 1
	extra_pallina += 1
	messaggio.emit(Testi.t("PALLINA EXTRA!"), motivo if motivo != "" else Testi.t("a fine pallina TIRA ANCORA"), 2.5)
	effetto.emit("pallina_extra", pos)
	return true

## Un obiettivo accende la pallina extra: si raccoglie col tiro indicato (luce rossa). Resta accesa tra una pallina e l'altra.
func accendi_extra(dove: String) -> void:
	if extra_accese >= int(Parametri.valore("regole", "extra_max_accese", 2)):
		return
	extra_accese += 1
	messaggio.emit(Testi.t("PALLINA EXTRA ACCESA"), dove, 2.5)
	effetto.emit("extra_accesa", Vector2.ZERO)

## Il tiro della pallina extra: se è accesa la raccoglie. Restituisce true se ce n'era una accesa.
func raccogli_extra(pos: Vector2) -> bool:
	if extra_accese <= 0 or stato != GIOCO or tavolo.tilt:
		return false
	extra_accese -= 1
	premia_extra(pos)
	return true

func _azzera_extra() -> void:
	extra_palline = 0
	extra_accese = 0
	extra_partita = 0
	extra_pallina = 0
	rigioco_livello = 0
	tira_ancora = false

## Luce TIRA ANCORA (tondo tra le palette): lampeggia col salva-pallina, fissa se c'è una pallina extra da giocare.
func luce_tira_ancora() -> int:
	if salva_attivo():
		return 2
	return 1 if extra_palline > 0 else 0

## Palline in campo nei multiball ([regole] multiball_palline, 20/11: 5 invece di 3).
func palline_multiball() -> int:
	return maxi(2, int(Parametri.valore("regole", "multiball_palline", 5)))

## Multiball fino ad avere `palline_multiball()` palline in tutto (quelle già in gioco contano).
func avvia_multiball_pieno() -> void:
	avvia_multiball(maxi(1, palline_multiball() - tavolo.palline_totali()))

func conta(chiave: String, n := 1) -> void:
	contatori[chiave] = int(contatori.get(chiave, 0)) + n

## R9 (06/12): PUNTI AGLI EVENTI DEI PEZZI letti dallo script del tavolo VPX (`desc["punti_pezzi"]`, vedi
## editor/regole_script_vpx.gd). Tutti gli eventi di un pezzo: {evento: voce}. {} se il pezzo non ha punti dal tavolo.
static func punti_del_pezzo(desc: Dictionary, id: String) -> Dictionary:
	var t = desc.get("punti_pezzi", {})
	if not t is Dictionary:
		return {}
	var v = t.get(id, {})
	return v if v is Dictionary else {}

## R9 (06/12): la voce dei punti per QUEL pezzo e quell'evento ({"punti", "da", "condizionato", "variabile", …}); {} se non c'è.
static func punti_dal_tavolo(desc: Dictionary, id: String, tipo: String) -> Dictionary:
	var v = punti_del_pezzo(desc, id).get(tipo, {})
	return v if v is Dictionary else {}

# ================================================================ BONUS DI FINE PALLINA DEL TAVOLO (R9B, 06/12/2026)
## In VPX il bonus di fine pallina lo fa lo script: `EndOfBall()` somma voci `contatore * valore`, moltiplica il totale
## per il moltiplicatore del bonus e lo aggiunge al punteggio. `editor/regole_script_vpx.gd` legge quelle voci e chi alza
## i contatori; qui il gioco le usa. Chiave del tavolo (la stessa di RegoleScriptVPX.CHIAVE_BONUS).
const CHIAVE_BONUS := "bonus_tavolo"

## Il bonus del tavolo (desc["bonus_tavolo"]); {} se il tavolo non ne ha (allora valgono le nostre voci fisse).
static func bonus_del_tavolo(desc: Dictionary) -> Dictionary:
	var b = desc.get(CHIAVE_BONUS, {})
	return b if b is Dictionary else {}

## Indice «pezzo|evento» → incrementi dei contatori del bonus: [{contatore, quanto}]. Si prepara una volta (collega).
static func indice_bonus(desc: Dictionary) -> Dictionary:
	var out := {}
	var b := bonus_del_tavolo(desc)
	for voce in (b.get("voci", []) as Array):
		if not voce is Dictionary:
			continue
		var cont := str(voce.get("contatore", ""))
		if cont == "":
			continue
		for p in (voce.get("pezzi", []) as Array):
			if not p is Dictionary:
				continue
			var k := "%s|%s" % [str(p.get("id", "")), str(p.get("evento", ""))]
			if not out.has(k):
				out[k] = []
			(out[k] as Array).append({"contatore": cont, "quanto": int(p.get("quanto", 1))})
	return out

## Chiave dei contatori del bonus nel dizionario `contatori` (azzerato a ogni pallina): non si mescola coi nostri.
static func chiave_bonus(contatore: String) -> String:
	return "bonus:" + contatore.to_lower()

func registra(tipo: String, id: String, pos: Vector2) -> void:
	if stato != GIOCO:
		return
	if tipo == "lancio" and salva_fino < 0.0:
		_avvia_salva()
	_evento_tavolo(tipo, id, pos)

func avvia_multiball(palline_extra: int) -> void:
	multiball = true
	tavolo.aggiungi_palline(palline_extra, true)
	salva_fino = t + 10.0
	effetto.emit("multiball", Vector2.ZERO)

## v0.34: multiball con le palline già sul tavolo (liberate da una prigione): nessuna pallina nuova.
func inizia_multiball_senza_palline() -> void:
	avvia_multiball(0)

func _pallina_persa(_p: Pallina, rimaste: int) -> void:
	if stato != GIOCO:
		return
	# v0.34: le palline ferme in una prigione (lock vero) non sono in gioco: contano solo quelle libere
	rimaste -= tavolo.palline_in_prigione() if tavolo.has_method("palline_in_prigione") else 0
	if salva_attivo() and not tavolo.tilt:
		# una sola pallina restituita (fuori dal multiball): poi il salva-pallina si spegne fino alla prossima pallina
		# v0.34: tranne con il salva-pallina VELOCE (premio delle missioni): lì tornano tutte finché dura
		if not multiball and t >= salva_tutte_fino:
			salva_fino = 0.0
		tavolo.aggiungi_palline(1, true)
		messaggio.emit(Testi.t("SALVA PALLINA"), "", 1.5)
		effetto.emit("salva_pallina", Vector2.ZERO)
		return
	if multiball:
		if rimaste <= 1:
			multiball = false
			_fine_multiball()
		if rimaste >= 1:
			return
	if rimaste > 0:
		return
	_fine_pallina()

func _fine_pallina() -> void:
	_imposta_stato(FINE_PALLINA)
	var voci := _voci_bonus()
	var totale := totale_bonus(voci)
	var prima := punti
	punti += totale
	punteggio_cambiato.emit(punti)
	_prova_bonus(voci, totale, punti - prima)        # R9B: righe BONUS_TAVOLO per la prova (vuoto altrove)
	messaggio.emit(Testi.t("BONUS %s") % formatta(totale), "x%d" % moltiplicatore, 2.0)
	_controlla_rigioco()                 # anche il bonus conta per il rigioco (come nei flipper veri)
	effetto.emit("bonus", Vector2.ZERO)
	await get_tree().create_timer(2.2, false).timeout
	if stato != FINE_PALLINA:
		return
	if extra_palline > 0:
		extra_palline -= 1
		_nuova_pallina(true)
	elif pallina >= palline_max:
		_fine_o_premio()
	else:
		_nuova_pallina()

func _fine_partita() -> void:
	_imposta_stato(GAME_OVER)
	extra_palline = 0
	extra_accese = 0
	tira_ancora = false
	tavolo.togli_tutte()
	var nuovo := punti > record
	if nuovo:
		record = punti
		if salva_record:
			var cfg := ConfigFile.new()
			cfg.set_value("record", "punti", record)
			cfg.save(FILE_RECORD)
	messaggio.emit(Testi.t("GAME OVER"), Testi.t("NUOVO RECORD!") if nuovo else (Testi.t("METTI UN GETTONE (5)") if crediti <= 0 else Testi.t("premi START")), 6.0)
	if not (tavolo.has_method("script_vero_acceso") and tavolo.script_vero_acceso()):
		chiedi_nome(punti)
	effetto.emit("game_over", Vector2.ZERO)

## Persa l'ultima pallina (solo APK con pubblicità, video pronto, una volta per partita): il menu propone «guarda un
## È una pallina, non una «vita» né una partita nuova: punteggio, missioni e numero di pallina restano.
var premio_usato := false
var offri_premio: Callable          # impostata da Main solo nell'APK con pubblicità: true se il video è pronto
var _premio_n := 0

func _fine_o_premio() -> void:
	if not premio_usato and offri_premio.is_valid() and bool(offri_premio.call()):
		premio_usato = true
		_premio_n += 1
		var n := _premio_n
		_imposta_stato(PREMIO)
		# sicurezza: se la scelta o il video non rispondono mai, dopo 3 minuti game over (il gioco non resta fermo)
		get_tree().create_timer(180.0).timeout.connect(func():
			if n == _premio_n:
				premio_rifiutato())
		return
	_fine_partita()

## Video visto fino in fondo: una pallina in più (fuori dai limiti delle palline extra: è un premio a parte).
func premio_ricevuto() -> void:
	if stato != PREMIO:
		return
	_nuova_pallina(true)
	tira_ancora = false
	messaggio.emit(Testi.t("PALLINA IN PIÙ!"), Testi.t("grazie per aver guardato il video"), 2.5)

## Rifiutato, video chiuso prima della fine o non disponibile: game over.
func premio_rifiutato(video_interrotto := false) -> void:
	if stato != PREMIO:
		return
	_fine_partita()
	if video_interrotto:
		messaggio.emit(Testi.t("VIDEO NON COMPLETATO"), Testi.t("nessuna pallina in più"), 3.0)

## Nudge: due spinte troppo vicine = avviso; troppi avvisi = TILT (palette spente fino alla pallina dopo).
func spinta(dir: Vector2) -> void:
	if stato != GIOCO or tavolo.tilt:
		return
	tavolo.spingi(dir)
	# Col vero script del tavolo il tilt lo decide solo lui (Sub CheckTilt), come VUPIICS.
	if tavolo.has_method("script_vero_acceso") and tavolo.script_vero_acceso():
		return
	if t - _ultima_spinta < Parametri.f("tilt_finestra", 1.2):
		avvisi_tilt += 1
		if avvisi_tilt >= int(Parametri.f("tilt_avvisi", 3)):
			tavolo.tilt = true
			messaggio.emit(Testi.t("TILT"), "", 3.0)
			effetto.emit("tilt", Vector2.ZERO)
		else:
			messaggio.emit(Testi.t("ATTENZIONE"), "", 1.0)
			effetto.emit("avviso", Vector2.ZERO)
	_ultima_spinta = t

func _physics_process(delta: float) -> void:
	t += delta

static func formatta(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

# ---------------------------------------------------------------- da ridefinire nel tavolo
func _azzera_partita() -> void:
	pass

func _inizio_pallina() -> void:
	pass

func _evento_tavolo(_tipo: String, _id: String, _pos: Vector2) -> void:
	pass

func _fine_multiball() -> void:
	pass

## Totale del bonus: somma delle voci × moltiplicatore (in tilt zero, come i flipper veri e come lo script del tavolo).
## Lo usa `_fine_pallina` e lo provano i test (tests/test_mattoncini.gd).
func totale_bonus(voci: Array) -> int:
	var t := 0
	for v in voci:
		t += int(v[1])
	t *= moltiplicatore
	return 0 if tavolo.tilt else t

## Voci del bonus: [[nome, punti], ...] (prima del moltiplicatore).
func _voci_bonus() -> Array:
	return []

## R9B: valore di partenza del moltiplicatore del bonus a ogni pallina (1). I tavoli importati da VPX leggono il valore
## iniziale scritto nello script del tavolo (`bonus_tavolo.moltiplicatore.iniziale`).
func moltiplicatore_iniziale() -> int:
	return 1

## R9B: righe di prova `BONUS_TAVOLO …` quando si gioca con `--bonus_tavolo` (vuota nella base: i tavoli senza bonus del
## tavolo non stampano niente).
func _prova_bonus(_voci: Array, _totale: int, _dato: int) -> void:
	pass

## Stato delle luci del piano: id inserto -> 0 spento, 1 acceso, 2 lampeggia.
func stato_luci() -> Dictionary:
	return {}

# ================================================================ LUCI DI CONDIZIONE DELLE VOCI DEL TAVOLO (R9E8, 06/12/2026)
## Le voci lette dallo script di un tavolo VPX (salva-pallina, pallina extra, tiro abilità) possono avere una LUCE DI
## CONDIZIONE (`luce`: l'id NOSTRO dell'inserto, già mappato dal lettore, es. sw4 → `{"quando":"Light9.State = 1",
## "luce":"light9"}`). In VPX la voce vale solo se quella luce è accesa: qui lo stato si legge dalle regole/luci del
## gioco (`stato_luci`, la stessa tabella che usano le luci del piano), e per un evento è quello di PRIMA dell'evento —
## il colpo appena arrivato non può essere la condizione di se stesso (un pezzo che accende una luce non la «trova»
## già accesa per via del proprio colpo). Se lo stato di quella luce non si legge (nessuna regola per quell'inserto) la
## voce non si aggancia: meglio niente che una regola che il tavolo non ha (D-029: vale per tutti i tavoli importati).
var _luci_condizione := {}          # id nostro -> true (le luci citate dalle voci agganciate di questo tavolo)
var _stato_luci_evento := {}        # id -> stato 0/1/2, oppure -1 se non leggibile; {} = fuori da un evento

## Lo stato di una luce del tavolo secondo le regole/luci del gioco: 0 spenta, 1 accesa, 2 accesa «che chiede»;
## -1 se il gioco non conosce lo stato di quella luce.
func stato_luce_gioco(id: String) -> int:
	if id == "":
		return -1
	if _stato_luci_evento.has(id):
		return int(_stato_luci_evento[id])
	var l := stato_luci()
	return int(l[id]) if l.has(id) else -1

## La luce di condizione `id` è accesa ADESSO? Una voce senza luce (`id` vuoto) vale sempre; una luce spenta o di cui
## il gioco non sa lo stato non fa agganciare la voce.
func luce_accesa(id: String) -> bool:
	return id == "" or stato_luce_gioco(id) > 0

## Lo stato delle luci di condizione com'era PRIMA che l'evento facesse i suoi effetti (vedi sopra). Vuoto se il tavolo
## non ha voci con una luce di condizione: in quel caso non si calcola niente.
func _fotografa_luci_condizione() -> void:
	_stato_luci_evento = {}
	if _luci_condizione.is_empty():
		return
	var l := stato_luci()
	for id in _luci_condizione:
		_stato_luci_evento[id] = int(l[id]) if l.has(id) else -1
