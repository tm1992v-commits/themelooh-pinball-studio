# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## EFFETTI DI LUCE DELLE REGOLE (R10E, 07/12/2026): le sequenze di luci del tavolo (`desc["sequenze_luci"]`, lette da
## editor/sequenze_script_vpx.gd) che lo script del tavolo fa partire a un MOMENTO DI GIOCO: colpo su un pezzo, banco
## completato, jackpot/super jackpot, inizio multiball, pallina extra, salva-pallina, bonus di fine pallina, tiro abilità.
##
## Il legame con il gioco è quello che le regole hanno GIÀ riconosciuto (D-029: niente nomi di tavoli o di pezzi qui):
##  - `tavolo.evento` (tipo, id, posizione) → «pezzo:<id>|<evento>» (gli stessi eventi dei punti e dei suoni del tavolo);
##  - `Mattoncini.completata(id, origine_sub)` → «banco:<Sub del banco>» (la missione fatta dal banco dello script);
##  - `regole.effetto(nome, posizione)` → i momenti che il gioco già annuncia: multiball, jackpot, super jackpot,
##    pallina extra, salva-pallina, bonus di fine pallina, tiro abilità (vedi MOMENTI).
## A quell'evento il motore (`grafica/sequenze_luci.gd`) mette in coda le chiamate lette dallo script, con i loro
## parametri; finita la coda le luci tornano allo stato delle regole. Nel modo attesa non cambia niente.
##
## Il costo è quello che c'era già (nessun disegno nuovo: si accendono le immagini cotte delle luci): un evento in più
## costa una ricerca nell'elenco delle chiamate e, se parte, i passi dell'animazione.
class_name EffettiLuci
extends Node

## I nomi di `RegoleBase.effetto` che sono un momento di gioco → la chiave d'evento delle sequenze.
const MOMENTI := {
	"multiball": "multiball",
	"jackpot": "jackpot",
	"super_jackpot": "super",
	"pallina_extra": "extra_ball",
	"salva_pallina": "salva_pallina",
	"salva_pallina_attivo": "salva_pallina",
	"bonus": "bonus",
	"skill_shot": "skill_shot",
}
## R10I (07/12/2026): i momenti della MODALITÀ a battaglie che il gioco annuncia (`motore/modalita_battaglie.gd`). Sono
## gestiti a parte perché per l'avvio serve il NUMERO della battaglia: si chiede alla modalità in corso
## (`regole.modalita`), che in quel momento ce l'ha già. Così la sequenza di ogni battaglia parte con i parametri del SUO
## caso nello script. Le chiavi salvate dal lettore sono «battaglia:<n>», «battaglia_vinta», «battaglia_fine».
const MOMENTI_BATTAGLIA := ["battaglia_inizio", "battaglia_vinta", "battaglia_fine"]

var sequenze: SequenzeLuci = null          # il motore delle sequenze del gioco (chi suona)
var regole: Node = null                    # la partita (RegoleBase/RegoleTavolo): serve per sapere la battaglia in corso
var eventi := {}                           # chiave d'evento -> quante chiamate agganciate
var partiti := {}                          # chiave d'evento -> quante chiamate partite (per le righe di prova)
var chiamate_agganciate := 0

## Prepara l'indice dagli effetti già salvati nel tavolo. Restituisce quanti eventi diversi sono agganciati.
func prepara(desc: Dictionary, seq: SequenzeLuci) -> int:
	sequenze = seq
	eventi = {}
	partiti = {}
	chiamate_agganciate = 0
	var elenco = desc.get("sequenze_luci", [])
	if not elenco is Array:
		return 0
	for q in elenco:
		if not q is Dictionary:
			continue
		for c in (q.get("chiamate", []) as Array):
			if not c is Dictionary:
				continue
			var ev: Array = c.get("eventi", []) if c.get("eventi") is Array else []
			if ev.is_empty():
				continue
			chiamate_agganciate += 1
			for e in ev:
				var k := str(e)
				if k != "":
					eventi[k] = int(eventi.get(k, 0)) + 1
	return eventi.size()

## Collega i segnali del gioco (una volta, dopo `regole.collega(tavolo)`).
func collega(tavolo: Node, r: Node) -> void:
	if tavolo != null and tavolo.has_signal("evento"):
		tavolo.evento.connect(_su_pezzo)
	regole = r
	if regole == null:
		return
	if regole.has_signal("effetto"):
		regole.effetto.connect(_su_effetto)
	var m = regole.get("missioni") if regole.has_method("get") else null
	if m != null and m.has_signal("completata"):
		m.completata.connect(_su_missione)

## Un evento delle regole: fa partire le sequenze agganciate. Restituisce quante chiamate sono partite.
func evento(chiave: String) -> int:
	if sequenze == null or chiave == "" or not eventi.has(chiave):
		return 0
	var n := sequenze.avvia_evento(chiave)
	if n > 0:
		partiti[chiave] = int(partiti.get(chiave, 0)) + n
	return n

## Righe di prova: gli eventi agganciati che sono partiti e quelli che non sono mai partiti (per la partita automatica).
func righe(mai_partiti := false) -> Array:
	var out: Array = []
	var chiavi: Array = eventi.keys()
	chiavi.sort()
	for k in chiavi:
		var n := int(partiti.get(k, 0))
		if mai_partiti and n > 0:
			continue
		if not mai_partiti and n == 0:
			continue
		out.append({"evento": str(k), "agganciate": int(eventi[k]), "avvii": n})
	return out

func _su_pezzo(tipo: String, id: String, _pos: Vector2) -> void:
	evento("pezzo:%s|%s" % [id, tipo])

func _su_effetto(nome: String, _pos: Vector2) -> void:
	if nome in MOMENTI_BATTAGLIA:
		_su_battaglia(nome)
		return
	if MOMENTI.has(nome):
		evento(str(MOMENTI[nome]))

## R10I: una battaglia che comincia, che è vinta o che finisce (anche a fine pallina). La modalità in corso sa il numero:
## dentro `battaglia_inizio` `attiva` è già la battaglia nuova (motore/modalita_battaglie.gd la imposta prima di emettere).
func _su_battaglia(nome: String) -> void:
	var m = regole.get("modalita") if regole != null else null
	if m == null:
		return
	if nome == "battaglia_inizio":
		var n := int(m.get("attiva"))
		if n > 0:
			evento("battaglia:%d" % n)
		return
	evento("battaglia_vinta" if nome == "battaglia_vinta" else "battaglia_fine")

func _su_missione(_id: String, origine_sub: String) -> void:
	evento("banco:" + origine_sub)
