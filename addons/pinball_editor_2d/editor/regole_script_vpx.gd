# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## PUNTI AGLI EVENTI DEI PEZZI LETTI DALLO SCRIPT DI UN TAVOLO VPX (R9, 06/12/2026).
## In VPX i punti dei pezzi li dà lo script: `Sub LeftSlingShot_Slingshot: … AddScore 210 … End Sub`, dove `AddScore`
## è una routine DEFINITA NEL TAVOLO che somma il suo parametro a `Score(...)`. Qui si LEGGE il testo dello script
## (niente si esegue, niente si copia: lo script ha i suoi autori) con lo STESSO lettore dei suoni
## (`editor/suoni_script_vpx.gd`: Sub, routine d'aiuto con sostituzione dei parametri, raccolte `<raccolta>_Hit(idx)`,
## mappatura evento VPX → evento dell'editor) e si riconosce, per ogni PEZZO del tavolo dell'editor, quanti punti dà
## a ogni suo evento. Il risultato è `desc["punti_pezzi"]`, il riassunto `desc["regole_importate"]`; il gioco li applica
## al posto dei nostri punti fissi SOLO per quel pezzo/evento (`tavoli/base/regole_tavolo.gd`).
## Regole (D-029: valgono per tutti i tavoli, niente nomi di tavoli o di pezzi scritti qui):
## - una routine di punteggio si riconosce DAL CORPO, non dal nome: è una Sub che fa
##   `<qualsiasi>(...) = <qualsiasi>(...) + <suo parametro>` su `Score(...)` (così si trovano `AddScore`, `AddScore2`
##   e qualunque nome usi il tavolo);
## - il valore è un numero fisso, oppure una variabile: si prende il valore iniziale assegnato nello script se ce n'è
##   UNO SOLO certo (`BumperValue(i) = 210`); altrimenti la voce NON si importa e finisce nei «non risolti», dichiarata;
## - più routine di punteggio nella stessa Sub: se sono tutte fuori da If/Select si SOMMANO; se almeno una sta dentro
##   un If/Select la voce è `condizionato: true`, tiene il PRIMO valore e la condizione scritta nella nota;
## - il moltiplicatore del piano (`PlayfieldMultiplier`, `… * FatesMultiplier`) si SALVA SOLO COME NOME: non si applica
##   (i nostri moltiplicatori restano quelli del gioco);
## - le Sub d'aiuto si leggono SOLO se sono definite nello script del tavolo; i file esterni (`core.vbs` e simili) non si
##   copiano e non si eseguono: quello che non si legge si dichiara;
## - un tavolo senza routine di punteggio (le regole stanno nella ROM, es. i tavoli con `vpmTimer.PulseSw`) NON inventa
##   niente: `regole_importate.rom = true` e la riga onesta «regole del tavolo nella ROM: non importabili dallo script».
##
## R9B (06/12/2026): BONUS DI FINE PALLINA E MOLTIPLICATORE, sempre dallo stesso lettore.
## - la Sub di fine pallina si riconosce DAL CORPO (niente nomi fissi): somma voci `contatore * valore` in un totale, il
##   totale viene MOLTIPLICATO per una variabile-moltiplicatore e poi aggiunto al punteggio;
## - per ogni voce: l'etichetta (dalla stringa vicina, `CL("LANE BONUS " & LaneBonus)`), il contatore e il valore per unità;
## - i pezzi/eventi che ALZANO ogni contatore: stessa mappatura eventi dei punti (Sub `<vpx>_<evento>` e raccolte
##   `<raccolta>_Hit(idx)`), con `quanto` e `condizionato` (incremento dentro un If/Select); quelli che non sono eventi di
##   un pezzo convertito restano scritti (`non_agganciati`, mai in silenzio);
## - il moltiplicatore: nome, valore iniziale certo, massimo se lo script lo scrive (`+ n <= MaxMultiplier` con
##   `Const MaxMultiplier = 5`) e chi lo alza (la Sub, con i pezzi che ci arrivano). Le chiamate dalle regole si SALVANO
##   e non si agganciano (i nostri moltiplicatori restano quelli del gioco);
## - il risultato è `desc["bonus_tavolo"]` (vedi motore/regole_base.gd::bonus_incrementi) e `regole_importate.bonus`.
##
## R9E (06/12/2026): SALVA-PALLINA, TIRO ABILITÀ (skill shot) E PALLINA EXTRA, sempre dallo stesso lettore e sempre DAL
## CORPO (D-029: niente nomi di tavoli, di pezzi o di Sub scritti qui).
## - SALVA-PALLINA: è la routine con UN parametro che arma un timer per N secondi (`X.Interval = 1000 * <parametro>` e
##   `X.Enabled = True`) e accende un flag che la Sub del timer (`X_Timer`) spegne quando scade: la pallina persa viene
##   restituita. I secondi dell'INIZIO PALLINA sono quelli della chiamata fatta quando il salva-pallina è ancora
##   «pronto» (condizione su un flag che la routine stessa spegne); le altre chiamate si salvano con i secondi, la Sub
##   che le fa, il pezzo/evento (se è un evento di un pezzo) e la luce della condizione, e NON si agganciano;
## - TIRO ABILITÀ: è la Sub che AGGIUNGE AL PUNTEGGIO una variabile con valore iniziale certo e poi la ALZA di un numero
##   fisso (il premio che cresce). Si salvano i pezzi/eventi che lo danno (le Sub che ci arrivano), il valore, l'aumento,
##   le luci della Sub che lo «imposta» (quella chiamata sotto il flag dello skill shot che accende le luci) e chi lo
##   chiude; il tempo, se lo script non lo scrive, si dichiara mancante (in VPX sta nell'oggetto timer del tavolo);
## - PALLINA EXTRA: è il contatore per giocatore che a FINE PALLINA fa giocare un'altra pallina (`If C(x) <> 0 Then …
##   C(x) = C(x) - 1 … crea una pallina`), riconosciuto dal corpo. Si salvano la Sub che lo alza (il premio), il pezzo e
##   la luce con cui si raccoglie (la sua chiamata dentro `If <luce>.State = 2`) e chi accende quella luce (agganciato
##   solo se non è un premio a caso, altrimenti dichiarato);
## - il risultato è `desc["regole_vpx"]` = {"ball_save", "skill_shot", "extra_ball"} e `regole_importate.regole`.
class_name RegoleScriptVPX

const CHIAVE := "punti_pezzi"
const CHIAVE_BONUS := "bonus_tavolo"
const CHIAVE_BANCHI := "banchi_tavolo"
const CHIAVE_REGOLE := "regole_vpx"
const CHIAVE_MODALITA := "modalita_tavolo"
const CHIAVE_RIASSUNTO := "regole_importate"
const PROFONDITA := 3

## pack = cartella del tavolo VPX (con script.vbs e collections/); pezzi = [{"id","vpx","lista"}] (come per i suoni);
## luci = [{"id","vpx"}] = le LUCI del tavolo dell'editor (inserti), per dare un id nostro alle luci dei banchi (R9D).
## Restituisce {"punti": {id: {evento: voce}}, "banchi": [...], "riassunto": {…}} — vedi motore/regole_base.gd::punti_dal_tavolo.
static func analizza(pack: String, pezzi: Array, luci := []) -> Dictionary:
	var raccolte := SuoniScriptVPX._raccolte(pack)
	var fs := pack.path_join("script.vbs")
	if pack == "" or not FileAccess.file_exists(fs):
		return analizza_testo("", raccolte, pezzi, luci)
	return analizza_testo(FileAccess.get_file_as_string(fs), raccolte, pezzi, luci)

## Stessa analisi ma con il testo dello script già letto (così si prova senza scrivere un pack: tests/test_mattoncini.gd).
static func analizza_testo(testo: String, raccolte := {}, pezzi := [], luci := []) -> Dictionary:
	var out := {"punti": {}, "bonus": {}, "banchi": [], "riassunto": {"routine": [], "moltiplicatori": [], "pezzi": 0, "eventi": 0,
		"non_risolti": [], "rom": false, "bonus": {}, "banchi": {}, "note": []}}
	out["riassunto"]["pezzi"] = (pezzi as Array).size()
	if testo.strip_edges() == "":
		out["riassunto"]["rom"] = true
		out["riassunto"]["note"].append("script del tavolo non trovato")
		return out
	var lett := SuoniScriptVPX._script(testo)
	var subs: Dictionary = lett["subs"]
	var firme: Dictionary = lett["firme"]
	var routine := _routine_punteggio(subs, firme)
	out["riassunto"]["routine"] = routine.keys()
	for r in routine:
		for m in routine[r]["moltiplicatori"]:
			if not m in out["riassunto"]["moltiplicatori"]:
				out["riassunto"]["moltiplicatori"].append(m)
	var valori := _valori_iniziali(testo)
	# R9B (06/12): BONUS DI FINE PALLINA e moltiplicatore. Si legge anche senza routine di punteggio nel tavolo: il
	# `AddScore` può stare in un file esterno, il bonus no.
	var bonus := _bonus_del_tavolo(testo, subs, firme, routine, valori, _costanti(testo), _mappa_eventi(pezzi, raccolte))
	if not bonus.is_empty():
		out["bonus"] = bonus
		out["riassunto"]["bonus"] = _riassunto_bonus(bonus)
	# R9E (06/12): SALVA-PALLINA, TIRO ABILITÀ e PALLINA EXTRA. Si leggono anche senza routine di punteggio nel tavolo
	# (il salva-pallina e la pallina extra non hanno bisogno di `AddScore`).
	var regole := _regole_del_tavolo(subs, firme, routine, valori, _costanti(testo), _mappa_eventi(pezzi, raccolte),
		_luci_per_nome(luci))
	# R10B (07/12): MULTIBALL, BLOCCO CONTATO e JACKPOT. Va PRIMA dei banchi: la condizione «accendi la luce del blocco
	# solo se NON sei in multiball» è una variabile del tavolo che il nostro gioco sa leggere (multiball in corso sì/no),
	# e il banco che la contiene diventa una missione con quella condizione (`luce_cond.non_multiball`).
	var mb := _multiball_del_tavolo(subs, firme, routine, valori, _mappa_eventi(pezzi, raccolte), _luci_per_nome(luci),
		str((regole.get("skill_shot", {}) as Dictionary).get("da", "")))
	if not mb.is_empty():
		regole["multiball"] = mb
	# R9D (06/12): BANCHI DI BERSAGLI. Si leggono anche se il tavolo non ha una routine di punteggio nel suo script (il
	# premio del banco può stare in una routine esterna).
	var banchi := _banchi_del_tavolo(subs, routine, valori, _mappa_eventi(pezzi, raccolte), _luci_per_nome(luci),
		_contatori_bonus(out["bonus"]), str(mb.get("flag", "")))
	if not banchi.is_empty():
		out["banchi"] = banchi
		out["riassunto"]["banchi"] = _riassunto_banchi(banchi)
	# R10A (07/12): SCAMBI FRA DUE LUCI (`tmp = A.State : A.State = B.State : B.State = tmp`) e l'evento del pezzo che li
	# fa (qui le due fionde). Diventano un'azione di gioco: le due luci si scambiano lo stato vero.
	var scambi := _scambi_del_tavolo(subs, _mappa_eventi(pezzi, raccolte), _luci_per_nome(luci))
	if not scambi.is_empty():
		regole["scambi"] = scambi
	# R10G (07/12): MODALITA DEL TAVOLO (le «battaglie»). Le legge lo stesso lettore DAL CORPO dello script: la macchina a
	# stati «pronta/attiva/vinta», il contatore e la soglia di ogni battaglia, le luci obiettivo e di stato, i pezzi che le
	# fanno avanzare, l'avvio da un pezzo con il suo ritardo, le wizard e il salva-pallina dell'avvio. Il risultato è
	# desc["modalita_tavolo"]; quello che non si aggancia resta dichiarato (mai in silenzio, mai inventato).
	var modalita := _modalita_del_tavolo(subs, firme, routine, valori, _mappa_eventi(pezzi, raccolte), _luci_per_nome(luci))
	if not modalita.is_empty():
		out[CHIAVE_MODALITA] = modalita
		out["riassunto"]["modalita"] = _riassunto_modalita(modalita)
	else:
		# il tavolo ha una forma di modalità che non si chiude (indice di modalità, flag sì/no): si dichiara, non si inventa
		var nr := _forme_non_riconosciute(subs)
		if not nr.is_empty():
			out["riassunto"]["modalita_non_riconosciute"] = nr
	if not regole.is_empty():
		out["regole_vpx"] = regole
		out["riassunto"]["regole"] = _riassunto_regole(regole)
	if routine.is_empty():
		# Il tavolo non fa i punti nello script: le regole stanno nella ROM (vpmTimer.PulseSw, Controller…). Onestà.
		if bonus.is_empty() and banchi.is_empty() and regole.is_empty():
			out["riassunto"]["rom"] = true
		return out
	var in_raccolta := {}
	for r in raccolte:
		for n in raccolte[r]:
			if not in_raccolta.has(n):
				in_raccolta[n] = []
			in_raccolta[n].append(r)
	for p in pezzi:
		var id := str(p.get("id", ""))
		var vpx := str(p.get("vpx", "")).to_lower()
		var lista := str(p.get("lista", ""))
		if id == "" or vpx == "" or not SuoniScriptVPX.EVENTI_LISTA.has(lista):
			continue
		var mappa: Dictionary = SuoniScriptVPX.EVENTI_LISTA[lista]
		var eventi := {}
		# 1) la Sub del pezzo stesso: <nome>_<evento VPX>
		for evvpx in mappa:
			var nome_sub: String = vpx + "_" + str(evvpx)
			if not subs.has(nome_sub) or str(mappa[evvpx]) == "":
				continue
			_tieni(out, eventi, str(mappa[evvpx]), nome_sub, vpx, subs, firme, routine, valori)
		# 2) le Sub delle RACCOLTE che contengono il pezzo (in VPX: <raccolta>_Hit(idx))
		for r in in_raccolta.get(vpx, []):
			var nome_sub2: String = str(r) + "_hit"
			var evento2 := str(mappa.get("hit", ""))
			if not subs.has(nome_sub2) or evento2 == "":
				continue
			_tieni(out, eventi, evento2, nome_sub2, vpx, subs, firme, routine, valori)
		if not eventi.is_empty():
			out["punti"][id] = eventi
			out["riassunto"]["eventi"] = int(out["riassunto"]["eventi"]) + (eventi as Dictionary).size()
	return out

## Riga pronta per il diario dell'importazione. "" se il tavolo non dice niente sui punti.
static func riassunto(desc: Dictionary) -> String:
	var r = desc.get(CHIAVE_RIASSUNTO, {})
	if not r is Dictionary or r.is_empty():
		return ""
	var b = r.get("bonus", {})
	var riga_b := _riga_bonus(b) if b is Dictionary and not (b as Dictionary).is_empty() else ""
	var rv = r.get("regole", {})
	var riga_r := _riga_regole(rv) if rv is Dictionary and not (rv as Dictionary).is_empty() else ""
	var mo = r.get("modalita", {})
	var riga_m := _riga_modalita(mo) if mo is Dictionary and not (mo as Dictionary).is_empty() else ""
	if r.get("modalita_non_riconosciute") is Array:
		for v in (r["modalita_non_riconosciute"] as Array):
			var riga_nr := "MODALITA non riconosciuta forma=%s sub=%s (%s)" % [str(v.get("forma", "")), str(v.get("sub", "")), str(v.get("perche", ""))]
			riga_m = riga_nr if riga_m == "" else riga_m + "; " + riga_nr
	if bool(r.get("rom", false)):
		var s0 := "Regole del tavolo nella ROM: non importabili dallo script"
		if riga_b != "":
			s0 += "; " + riga_b
		if riga_r != "":
			s0 += "; " + riga_r
		if riga_m != "":
			s0 += "; " + riga_m
		return s0
	var routine: Array = r.get("routine", [])
	var n_non := (r.get("non_risolti", []) as Array).size()
	var s := ""
	if not routine.is_empty():
		s = "Punti dei pezzi dallo script: %d routine (%s), %d eventi con punti, %d non risolti" % [
			routine.size(), ", ".join(routine), int(r.get("eventi", 0)), n_non]
		var molt: Array = r.get("moltiplicatori", [])
		if not molt.is_empty():
			s += " (moltiplicatore del piano lasciato come nome: %s)" % ", ".join(molt)
		if n_non > 0:
			var esempi: Array = []
			for e in (r.get("non_risolti", []) as Array).slice(0, 4):
				esempi.append("%s → %s" % [str(e.get("da", "")), str(e.get("perche", ""))])
			s += "; non risolti: " + "; ".join(esempi)
	if riga_b != "":
		s = riga_b if s == "" else s + "; " + riga_b
	var b2 = r.get("banchi", {})
	var riga_ban := _riga_banchi(b2) if b2 is Dictionary else ""
	if riga_ban != "":
		s = riga_ban if s == "" else s + "; " + riga_ban
	if riga_r != "":
		s = riga_r if s == "" else s + "; " + riga_r
	if riga_m != "":
		s = riga_m if s == "" else s + "; " + riga_m
	return s

## R9B: la riga del diario per il bonus di fine pallina (dal riassunto salvato in `regole_importate.bonus`).
static func _riga_bonus(b: Dictionary) -> String:
	var nomi: Array = b.get("nomi", [])
	var s := "Bonus di fine pallina dallo script: %d voci (%s)" % [int(b.get("voci", 0)), ", ".join(nomi)]
	var mnome := str(b.get("moltiplicatore", ""))
	if mnome != "":
		s += ", moltiplicatore %s da ×%d" % [mnome, int(b.get("iniziale", 0))]
		if int(b.get("massimo", 0)) > 0:
			s += " fino a ×%d" % int(b.get("massimo", 0))
		var da: Array = b.get("alzato_da", [])
		if not da.is_empty():
			s += " (alzato da %s)" % ", ".join(da)
	if not bool(b.get("in_tilt", false)):
		s += "; in tilt niente bonus, come nello script"
	var n_agganciati := int(b.get("incrementi_agganciati", 0))
	if n_agganciati > 0:
		s += "; %d incrementi dei contatori agganciati agli eventi dei pezzi" % n_agganciati
	var n_fuori := (b.get("non_agganciati", []) as Array).size()
	if n_fuori > 0:
		s += "; %d incrementi non agganciati (dichiarati nel tavolo)" % n_fuori
	return s

# ================================================================ routine di punteggio
## Le Sub del tavolo che sommano il LORO PARAMETRO a `Score(...)`: nome (minuscolo) → {"param", "moltiplicatori"}.
## Non si cercano nomi fissi (AddScore/AddScore2): si guarda il corpo, come chiede D-029.
static func _routine_punteggio(subs: Dictionary, firme: Dictionary) -> Dictionary:
	var out := {}
	var re := RegEx.create_from_string("(?i)\\bscore\\s*\\([^)]*\\)\\s*=\\s*score\\s*\\([^)]*\\)\\s*\\+\\s*([a-zA-Z_]\\w*)")
	for nome in subs:
		var par: Array = firme.get(nome, [])
		if par.is_empty():
			continue
		for r in subs[nome]:
			var m := re.search(str(r))
			if m == null:
				continue
			var aggiunto := m.get_string(1).to_lower()
			var e_param := ""
			for q in par:
				if str(q).to_lower() == aggiunto:
					e_param = str(q)
					break
			if e_param == "":
				continue
			var molt: Array = []
			var resto := str(r).substr(m.get_end())
			var rm := RegEx.create_from_string("^((?:\\s*\\*\\s*[a-zA-Z_]\\w*(?:\\s*\\([^)]*\\))?)+)").search(resto)
			if rm != null:
				for x in RegEx.create_from_string("\\*\\s*([a-zA-Z_]\\w*)").search_all(rm.get_string(1)):
					var n := x.get_string(1)
					if not n in molt:
						molt.append(n)
			out[nome] = {"param": e_param, "moltiplicatori": molt}
			break
	return out

## Valori iniziali certi delle variabili: nome (minuscolo) → [valori interi distinti]. Solo assegnazioni PULITE
## (`X = 210`, `X(i) = 210`): le espressioni (`X = X + 500`) non contano, così il valore iniziale non si confonde con
## quello che cambia durante la partita.
static func _valori_iniziali(testo: String) -> Dictionary:
	var out := {}
	var re := RegEx.create_from_string("^\\s*([a-zA-Z_]\\w*)\\s*(?:\\([^)]*\\))?\\s*=\\s*(-?\\d+)\\s*$")
	# Si guarda TUTTO il testo (anche le righe fuori dalle Sub: `Dim` e assegnazioni globali), riga per riga e
	# istruzione per istruzione (`:`), togliendo i commenti.
	for riga0 in testo.split("\n"):
		var riga := str(riga0)
		var q := riga.find("'")
		if q >= 0:
			riga = riga.substr(0, q)
		for ist in riga.split(":"):
			var m := re.search(str(ist).strip_edges())
			if m == null:
				continue
			var vn := m.get_string(1).to_lower()
			var n := int(m.get_string(2))
			if not out.has(vn):
				out[vn] = []
			if not int(n) in (out[vn] as Array):
				(out[vn] as Array).append(n)
	return out

# ================================================================ i punti di una Sub di evento
## Legge i punti che una Sub di evento dà davvero e li mette in `eventi[evento]` (la prima Sub che mappa quell'evento
## vince: due Sub dello stesso pezzo sullo stesso evento sarebbero due eventi diversi nel motore).
static func _tieni(out: Dictionary, eventi: Dictionary, evento: String, nome_sub: String, vpx: String, subs: Dictionary,
		firme: Dictionary, routine: Dictionary, valori: Dictionary) -> void:
	if eventi.has(evento):
		out["riassunto"]["note"].append("evento «%s» già letto da «%s»: «%s» non usata" % [evento, str(eventi[evento].get("da", "")), nome_sub])
		return
	var premi: Array = []
	_cammina(nome_sub, subs, firme, routine, valori, premi, {}, [], {}, PROFONDITA)
	var risolti: Array = []
	var irrisolti: Array = []
	for p in premi:
		if bool(p["ok"]):
			risolti.append(p)
		else:
			irrisolti.append(p)
	for p in irrisolti:
		out["riassunto"]["non_risolti"].append({"vpx": vpx, "evento": evento, "da": nome_sub, "variabile": str(p["variabile"]),
			"perche": "punti in una variabile non certa: %s" % str(p["variabile"]) if str(p["variabile"]) != "" else "punti in un'espressione non leggibile"})
	if risolti.is_empty():
		return
	var cond := not irrisolti.is_empty()
	for p in risolti:
		if bool(p["condizionato"]):
			cond = true
	var scelto: Dictionary = risolti[0]
	var valore := 0
	var variabile := ""
	if cond:
		# Come chiede il compito: dentro un If/Select vale il PRIMO valore e la condizione va scritta.
		valore = int(scelto["valore"])
		variabile = str(scelto["variabile"])
	else:
		for p in risolti:
			valore += int(p["valore"])
			if variabile == "":
				variabile = str(p["variabile"])
	var nota: Array = []
	if cond:
		for p in risolti:
			if str(p["nota"]) != "" and not str(p["nota"]) in nota:
				nota.append(str(p["nota"]))
		if not irrisolti.is_empty():
			nota.append("altri punti non letti: %d" % irrisolti.size())
	var eventi_voce := {"punti": valore, "vpx": vpx, "da": nome_sub, "condizionato": cond,
		"variabile": variabile}
	if not nota.is_empty():
		eventi_voce["nota"] = "; ".join(nota)
	eventi[evento] = eventi_voce

## Percorre una Sub riga per riga (VBScript permette più istruzioni sulla stessa riga separate da «:»), tenendo il conto
## dei blocchi If/Select che racchiudono ogni istruzione. Segue le routine d'aiuto definite nel tavolo (con la
## sostituzione dei loro parametri) e riconosce le chiamate alle routine di punteggio.
static func _cammina(nome_sub: String, subs: Dictionary, firme: Dictionary, routine: Dictionary, valori: Dictionary,
		premi: Array, visti: Dictionary, pila: Array, amb: Dictionary, prof: int) -> void:
	if prof < 0 or not subs.has(nome_sub) or visti.has(nome_sub):
		return
	visti[nome_sub] = true
	var st := pila.duplicate(true)
	for r in subs[nome_sub]:
		for ist in str(r).split(":"):
			_istr(str(ist).strip_edges(), nome_sub, subs, firme, routine, valori, premi, visti, st, amb, prof)

static func _istr(t: String, nome_sub: String, subs: Dictionary, firme: Dictionary, routine: Dictionary, valori: Dictionary,
		premi: Array, visti: Dictionary, pila: Array, amb: Dictionary, prof: int) -> void:
	var tl := t.to_lower()
	if tl == "":
		return
	# ---------------- blocchi
	if tl.begins_with("end if") or tl.begins_with("endif"):
		_pila_togli_if(pila)
		return
	if tl.begins_with("end select"):
		_pila_togli_select(pila)
		return
	if tl.begins_with("select case "):
		pila.append({"tipo": "select", "testo": t.substr(12).strip_edges()})
		return
	if tl.begins_with("case "):
		if not pila.is_empty() and str(pila[-1].get("tipo", "")) == "case":
			pila.pop_back()
		pila.append({"tipo": "case", "testo": t.substr(5).strip_edges()})
		return
	if tl == "else" or tl.begins_with("else "):
		_pila_else(pila)
		var resto := t.substr(4).strip_edges()
		if resto != "":
			_istr(resto, nome_sub, subs, firme, routine, valori, premi, visti, pila, amb, prof)
		return
	if tl.begins_with("elseif ") and tl.contains("then"):
		var pos := SuoniScriptVPX._pos_then(t)
		if pos > 0:
			var cond := t.substr(7, pos - 7).strip_edges()
			var resto2 := t.substr(pos + 4).strip_edges()
			_pila_togli_if(pila)
			if resto2 == "":
				pila.append({"tipo": "if", "testo": cond})
			else:
				var p2 := pila.duplicate(true)
				p2.append({"tipo": "if", "testo": cond})
				_istr(resto2, nome_sub, subs, firme, routine, valori, premi, visti, p2, amb, prof)
			return
	if tl.begins_with("if ") or tl.begins_with("if("):
		var pos2 := SuoniScriptVPX._pos_then(t)
		if pos2 > 0:
			var cond2 := t.substr(2, pos2 - 2).strip_edges()
			var resto3 := t.substr(pos2 + 4).strip_edges()
			if resto3 == "":
				pila.append({"tipo": "if", "testo": cond2})
			else:
				var p3 := pila.duplicate(true)
				p3.append({"tipo": "if", "testo": cond2})
				_istr(resto3, nome_sub, subs, firme, routine, valori, premi, visti, p3, amb, prof)
			return
	# ---------------- chiamata a una routine di punteggio oppure a una Sub d'aiuto del tavolo
	var ch := SuoniScriptVPX._chiamata_sub(t)
	if ch["nome"] == "":
		return
	var args: Array = ch.get("args", [])
	if routine.has(ch["nome"]):
		var expr := str(args[0]) if not args.is_empty() else ""
		var v := _valore(expr, amb, valori)
		premi.append({"ok": bool(v["ok"]), "valore": int(v["valore"]), "variabile": str(v["variabile"]),
			"condizionato": not pila.is_empty(), "nota": _nota_pila(pila)})
		return
	if prof <= 0 or ch["nome"] == nome_sub or not subs.has(ch["nome"]):
		return
	var firma: Array = firme.get(ch["nome"], [])
	var amb2 := {}
	for i in mini(firma.size(), args.size()):
		amb2[str(firma[i]).to_lower()] = str(args[i]).strip_edges()
	_cammina(str(ch["nome"]), subs, firme, routine, valori, premi, visti, pila.duplicate(true), amb2, prof - 1)

## Il valore di un'espressione: numero, variabile con valore iniziale certo, semplice prodotto di numeri e variabili.
## {"ok", "valore", "variabile"}. Se non si sa, `variabile` dice quale nome manca (per dichiararlo).
static func _valore(expr: String, amb: Dictionary, valori: Dictionary) -> Dictionary:
	var e := expr.strip_edges()
	if e == "":
		return {"ok": false, "valore": 0, "variabile": ""}
	if RegEx.create_from_string("^-?\\d+$").search(e):
		return {"ok": true, "valore": int(e), "variabile": ""}
	# prodotto semplice (es. `100000 * MedussaX`): si moltiplicano i fattori noti
	var fattori := e.split("*")
	if fattori.size() > 1:
		var tot := 1
		var manca := ""
		for f in fattori:
			var r := _valore(str(f).strip_edges(), amb, valori)
			if not bool(r["ok"]):
				manca = str(r["variabile"])
			else:
				tot *= int(r["valore"])
		if manca == "":
			return {"ok": true, "valore": tot, "variabile": ""}
		return {"ok": false, "valore": 0, "variabile": manca}
	# variabile: nome semplice o con indice (`BumperValue(CurrentPlayer)`)
	var mv := RegEx.create_from_string("^([a-zA-Z_]\\w*)\\s*(?:\\([^)]*\\))?$").search(e)
	if mv == null:
		return {"ok": false, "valore": 0, "variabile": ""}
	var nome := mv.get_string(1).to_lower()
	if amb.has(nome):
		var dentro := str(amb[nome])
		if dentro.strip_edges() != e:
			return _valore(dentro, {}, valori)
	var v: Array = valori.get(nome, [])
	if v.size() == 1:
		return {"ok": true, "valore": int(v[0]), "variabile": mv.get_string(1)}
	return {"ok": false, "valore": 0, "variabile": mv.get_string(1)}

static func _nota_pila(pila: Array) -> String:
	var testi: Array = []
	for c in pila:
		var tipo := str(c.get("tipo", ""))
		if tipo == "if" or tipo == "else" or tipo == "case":
			testi.append(str(c.get("testo", "")))
	if testi.is_empty():
		return ""
	return "dentro " + ", ".join(testi)

static func _pila_togli_if(pila: Array) -> void:
	for i in range(pila.size() - 1, -1, -1):
		if str(pila[i].get("tipo", "")) in ["if", "else"]:
			pila.remove_at(i)
			return

static func _pila_togli_select(pila: Array) -> void:
	for i in range(pila.size() - 1, -1, -1):
		var tipo := str(pila[i].get("tipo", ""))
		if tipo == "case":
			pila.remove_at(i)
		elif tipo == "select":
			pila.remove_at(i)
			return

static func _pila_else(pila: Array) -> void:
	for i in range(pila.size() - 1, -1, -1):
		var tipo := str(pila[i].get("tipo", ""))
		if tipo == "if":
			pila[i] = {"tipo": "else", "testo": str(pila[i].get("testo", ""))}
			return
		if tipo == "else":
			return

# ================================================================ BONUS DI FINE PALLINA (R9B, 06/12/2026)
## Il bonus di fine pallina letto DAL CORPO dello script: {} se il tavolo non ne ha uno nello script.
## Struttura (vedi il compito R9B): {"voci": [{"nome", "contatore", "valore", "pezzi": [{id, evento, quanto, condizionato}],
## "da", "non_agganciati"?}], "moltiplicatore": {"nome", "iniziale", "massimo", "da": [{sub, quanto, chiamato_da, pezzi}]},
## "in_tilt": bool, "sub": nome della Sub di fine pallina, "aggiunge"?, "note"?, "non_agganciati"?}
static func _bonus_del_tavolo(testo: String, subs: Dictionary, firme: Dictionary, routine: Dictionary, valori: Dictionary,
		costanti: Dictionary, eventi_per_sub: Dictionary) -> Dictionary:
	var fine := {}
	var scelto := ""
	for nome in subs:
		var a := _analizza_fine(nome, subs, routine)
		if a.is_empty():
			continue
		fine = a
		scelto = nome
		break
	if fine.is_empty():
		return {}
	var testo_sub := ""
	for r in subs[scelto]:
		testo_sub += str(r) + "\n"
	var voci: Array = []
	var tutte_cond := true
	var fuori: Array = []
	var agganciati := 0
	for v in fine["voci"]:
		var cont := str(v["contatore"])
		var inc := _incrementi(cont, subs, eventi_per_sub)
		var voce := {"nome": _etichetta(testo_sub, cont), "contatore": cont, "valore": int(v["valore"]),
			"pezzi": inc["pezzi"], "da": inc["da"]}
		if not (inc["non_agganciati"] as Array).is_empty():
			voce["non_agganciati"] = inc["non_agganciati"]
			fuori.append_array(inc["non_agganciati"])
		agganciati += (inc["pezzi"] as Array).size()
		if not bool(v["cond"]):
			tutte_cond = false
		voci.append(voce)
	if voci.is_empty():
		return {}
	var out := {"voci": voci, "moltiplicatore": _moltiplicatore(str(fine["molt"]), subs, firme, valori, costanti, eventi_per_sub),
		"in_tilt": not tutte_cond, "sub": scelto}
	if str(fine.get("coda", "")) != "":
		out["aggiunge"] = str(fine["coda"])
		out["note"] = ["il totale aggiunge «%s» dopo il moltiplicatore: non importato" % str(fine["coda"])]
	if not fuori.is_empty():
		out["non_agganciati"] = fuori
	return out

## La Sub di fine pallina, riga per riga: somma voci `contatore * valore` in un totale che poi moltiplica per una
## variabile e finisce nel punteggio (`AddScore <totale>` o `Score(…) = Score(…) + <totale>`).
## {"totale", "molt", "coda", "voci": [{"contatore", "valore", "cond"}]} — {} se questa Sub non è di fine pallina.
static func _analizza_fine(nome_sub: String, subs: Dictionary, routine: Dictionary) -> Dictionary:
	var totale := ""
	var molt := ""
	var coda := ""
	var temporanee := {}
	var voci: Array = []
	var verso_punteggio := false
	var re_totale := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*\\1\\s*\\*\\s*([a-z_]\\w*)")
	var re_temp := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*([a-z_]\\w*)\\s*(?:\\([^)]*\\))?\\s*\\*\\s*(-?\\d+)\\s*$")
	var re_temp2 := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*(-?\\d+)\\s*\\*\\s*([a-z_]\\w*)\\s*$")
	var re_somma := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*\\1\\s*\\+\\s*([a-z_]\\w*)\\s*$")
	var re_copia := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*([a-z_]\\w*)\\s*$")
	var re_diretta := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*\\1\\s*\\+\\s*([a-z_]\\w*)\\s*(?:\\([^)]*\\))?\\s*\\*\\s*(-?\\d+)\\s*$")
	var re_score := RegEx.create_from_string("(?i)\\bscore\\s*\\([^)]*\\)\\s*=\\s*score\\s*\\([^)]*\\)\\s*\\+")
	var blocchi := _blocchi(subs[nome_sub])
	# 1) il totale: la riga che lo moltiplica (`TotalBonus = TotalBonus * BonusMultiplier(…)`) e cosa aggiunge dopo.
	#    Va cercata PRIMA di raccogliere le voci: nello script vero le voci si sommano al totale PRIMA di moltiplicarlo.
	for b in blocchi:
		var m0 := re_totale.search(str(b["testo"]))
		if m0 == null:
			continue
		totale = m0.get_string(1).to_lower()
		molt = m0.get_string(2)
		var resto0 := str(b["testo"]).substr(m0.get_end()).strip_edges()
		if resto0.begins_with("+"):
			coda = resto0.substr(1).strip_edges()
		break
	if totale == "" or molt == "":
		return {}
	# 2) le voci, in ordine di script: le temporanee (`AwardPoints = LaneBonus * 1000`) e come il totale le somma;
	#    più se il totale finisce nel punteggio (`AddScore <totale>` / `Score(…) = Score(…) + <totale>`).
	for b in blocchi:
		var t := str(b["testo"])
		var cond := not (b["pila"] as Array).is_empty()
		if re_totale.search(t) != null:
			continue
		# il totale finisce nel punteggio?
		var ch := SuoniScriptVPX._chiamata_sub(t)
		if str(ch["nome"]) != "" and routine.has(ch["nome"]):
			for a in ch.get("args", []):
				if str(a).to_lower().begins_with(totale):
					verso_punteggio = true
		if re_score.search(t) != null and t.to_lower().contains(totale):
			verso_punteggio = true
		var mt := re_temp.search(t)
		if mt != null:
			temporanee[str(mt.get_string(1)).to_lower()] = {"contatore": mt.get_string(2), "valore": int(mt.get_string(3)), "cond": cond}
			continue
		var mt2 := re_temp2.search(t)
		if mt2 != null:
			temporanee[str(mt2.get_string(1)).to_lower()] = {"contatore": mt2.get_string(3), "valore": int(mt2.get_string(2)), "cond": cond}
			continue
		var md := re_diretta.search(t)
		if md != null and str(md.get_string(1)).to_lower() == totale:
			voci.append({"contatore": md.get_string(2), "valore": int(md.get_string(3)), "cond": cond})
			continue
		var ms := re_somma.search(t)
		if ms != null and str(ms.get_string(1)).to_lower() == totale:
			var vv := str(ms.get_string(2)).to_lower()
			if temporanee.has(vv):
				var vo: Dictionary = temporanee[vv]
				voci.append({"contatore": str(vo["contatore"]), "valore": int(vo["valore"]), "cond": cond or bool(vo["cond"])})
			continue
		var mc := re_copia.search(t)
		if mc != null and str(mc.get_string(1)).to_lower() == totale:
			var vc := str(mc.get_string(2)).to_lower()
			if temporanee.has(vc):
				var vo2: Dictionary = temporanee[vc]
				voci.append({"contatore": str(vo2["contatore"]), "valore": int(vo2["valore"]), "cond": cond or bool(vo2["cond"])})
			continue
	if totale == "" or molt == "" or voci.is_empty() or not verso_punteggio:
		return {}
	return {"totale": totale, "molt": molt, "coda": coda, "voci": voci}

## Le istruzioni di una Sub, ognuna con la pila dei blocchi If/Select che la racchiudono (per dire «condizionato»).
## In VBScript un If su una riga sola (`If Tilted Then Exit Sub`) NON apre un blocco: non resta nella pila.
static func _blocchi(corpo: Array) -> Array:
	var out: Array = []
	var pila: Array = []
	for r in corpo:
		for ist in str(r).split(":"):
			var t := str(ist).strip_edges()
			if t == "":
				continue
			var tl := t.to_lower()
			if tl.begins_with("end if") or tl.begins_with("endif"):
				if not pila.is_empty():
					pila.pop_back()
				continue
			if tl.begins_with("end select"):
				while not pila.is_empty():
					var x: Dictionary = pila.pop_back()
					if str(x.get("tipo", "")) == "select":
						break
				continue
			if tl == "else" or tl.begins_with("elseif") or tl.begins_with("else "):
				# R9D (06/12): il RAMO si segna sulla condizione che racchiude l'istruzione: l'If e l'Else hanno la stessa
				# condizione nella pila, e il banco di bersagli deve sapere qual è il ramo «prima volta» e quale quello
				# «già fatto». Gli altri lettori guardano solo se la pila è vuota: il campo in più non li cambia.
				for i in range(pila.size() - 1, -1, -1):
					if str(pila[i].get("tipo", "")) == "if":
						var c3: Dictionary = (pila[i] as Dictionary).duplicate()
						c3["ramo"] = "else"
						pila[i] = c3
						break
				var resto_e := t.substr(4).strip_edges()
				if resto_e == "" or tl.begins_with("elseif"):
					continue
				out.append({"testo": resto_e, "pila": pila.duplicate(true)})
				continue
			if tl.begins_with("select case "):
				pila.append({"tipo": "select", "testo": t.substr(12).strip_edges()})
				continue
			if tl.begins_with("case "):
				var sc := ""
				for c in pila:
					if str(c.get("tipo", "")) == "select":
						sc = str(c.get("testo", ""))
				pila.append({"tipo": "case", "testo": "%s = %s" % [sc, t.substr(5).strip_edges()]})
				continue
			if tl.begins_with("if ") or tl.begins_with("if("):
				var pos := SuoniScriptVPX._pos_then(t)
				if pos > 0:
					var cond2 := t.substr(2, pos - 2).strip_edges()
					var resto := t.substr(pos + 4).strip_edges()
					if resto == "":
						pila.append({"tipo": "if", "testo": cond2})
					else:
						var p2 := pila.duplicate(true)
						p2.append({"tipo": "if", "testo": cond2})
						out.append({"testo": resto, "pila": p2})
					continue
			out.append({"testo": t, "pila": pila.duplicate(true)})
	return out

## L'etichetta di una voce: la stringa che lo script scrive accanto al contatore (`CL("LANE BONUS " & LaneBonus)`).
## Se non c'è, il nome del contatore scritto in parole («LaneBonus» → «LANE BONUS»).
static func _etichetta(testo_sub: String, contatore: String) -> String:
	var m0 := RegEx.create_from_string("[a-zA-Z_]\\w*").search(contatore)
	var n := m0.get_string(0) if m0 != null else contatore
	var re := RegEx.create_from_string("(?i)CL\\(\\s*\"([^\"]*)\"\\s*&\\s*[^\"()]*\\b" + n + "\\b")
	var m := re.search(testo_sub)
	if m != null:
		var s := str(m.get_string(1)).strip_edges()
		if s != "":
			return s.to_upper()
	return _nome_umano(n)

static func _nome_umano(n: String) -> String:
	var re := RegEx.create_from_string("([a-z])([A-Z])")
	return re.sub(n, "$1 $2", true).to_upper()

## I valori delle costanti dello script (`Const MaxMultiplier = 5`): nome (minuscolo) → intero.
static func _costanti(testo: String) -> Dictionary:
	var out := {}
	var re := RegEx.create_from_string("(?i)^\\s*const\\s+(\\w+)\\s*=\\s*(-?\\d+)\\s*$")
	for riga0 in testo.split("\n"):
		var riga := str(riga0)
		var q := riga.find("'")
		if q >= 0:
			riga = riga.substr(0, q)
		var m := re.search(riga.strip_edges())
		if m != null:
			out[m.get_string(1).to_lower()] = int(m.get_string(2))
	return out

## Le Sub di evento che il lettore conosce, con il pezzo e l'evento dell'editor: nome Sub (minuscolo) → [{id, evento}].
## Stessa mappatura dei punti (R9A) e dei suoni (R8C), raccolte comprese: niente nomi fissi (D-029).
static func _mappa_eventi(pezzi: Array, raccolte: Dictionary) -> Dictionary:
	var out := {}
	var in_raccolta := {}
	for r in raccolte:
		for n in raccolte[r]:
			if not in_raccolta.has(n):
				in_raccolta[n] = []
			in_raccolta[n].append(r)
	for p in pezzi:
		var id := str(p.get("id", ""))
		var vpx := str(p.get("vpx", "")).to_lower()
		var lista := str(p.get("lista", ""))
		if id == "" or vpx == "" or not SuoniScriptVPX.EVENTI_LISTA.has(lista):
			continue
		var mappa: Dictionary = SuoniScriptVPX.EVENTI_LISTA[lista]
		for evvpx in mappa:
			if str(mappa[evvpx]) == "":
				continue
			var nome_sub: String = vpx + "_" + str(evvpx)
			if not out.has(nome_sub):
				out[nome_sub] = []
			if not _ha_pezzo(out[nome_sub], {"id": id, "evento": str(mappa[evvpx])}):
				(out[nome_sub] as Array).append({"id": id, "evento": str(mappa[evvpx])})
		for r in in_raccolta.get(vpx, []):
			var evento2 := str(mappa.get("hit", ""))
			if evento2 == "":
				continue
			var nome_sub2: String = str(r) + "_hit"
			if not out.has(nome_sub2):
				out[nome_sub2] = []
			if not _ha_pezzo(out[nome_sub2], {"id": id, "evento": evento2}):
				(out[nome_sub2] as Array).append({"id": id, "evento": evento2})
	return out

static func _ha_pezzo(elenco: Array, p: Dictionary) -> bool:
	for x in elenco:
		if str(x.get("id", "")) == str(p.get("id", "")) and str(x.get("evento", "")) == str(p.get("evento", "")):
			return true
	return false

## I punti dello script che ALZANO un contatore (`LaneBonus = LaneBonus + 1`), con il pezzo/evento che li manda.
## {"pezzi": [{id, evento, quanto, condizionato}], "da": [Sub], "non_agganciati": [{sub, perche}]}
static func _incrementi(contatore: String, subs: Dictionary, eventi_per_sub: Dictionary) -> Dictionary:
	var out := {"pezzi": [], "da": [], "non_agganciati": []}
	var m0 := RegEx.create_from_string("[a-zA-Z_]\\w*").search(contatore)
	var n := m0.get_string(0) if m0 != null else contatore
	var re := RegEx.create_from_string("(?i)^" + n + "\\s*(?:\\([^)]*\\))?\\s*=\\s*" + n + "\\s*(?:\\([^)]*\\))?\\s*\\+\\s*(.+?)\\s*$")
	var re_num := RegEx.create_from_string("^-?\\d+$")
	for s in subs:
		for b in _blocchi(subs[s]):
			var m := re.search(str(b["testo"]))
			if m == null:
				continue
			var scritto := str(m.get_string(1)).strip_edges()
			var quanto := 1
			var nota := ""
			if re_num.search(scritto) != null:
				quanto = int(scritto)
			else:
				nota = "incremento non numerico («%s»): contato 1" % scritto
			var cond := not (b["pila"] as Array).is_empty()
			if not str(s) in out["da"]:
				out["da"].append(str(s))
			var trovati: Array = eventi_per_sub.get(s, [])
			if trovati.is_empty():
				var perche := "la Sub «%s» non è un evento di un pezzo del tavolo dell'editor" % str(s)
				if cond:
					perche += " (e l'incremento dipende da una condizione)"
				out["non_agganciati"].append({"sub": str(s), "perche": perche, "quanto": quanto, "condizionato": cond})
				continue
			for p in trovati:
				var voce := {"id": str(p["id"]), "evento": str(p["evento"]), "quanto": quanto, "condizionato": cond}
				if nota != "":
					voce["nota"] = nota
				if not _ha_pezzo(out["pezzi"], voce):
					out["pezzi"].append(voce)
	return out

## Il moltiplicatore del bonus: nome, valore iniziale certo, massimo scritto e chi lo alza (Sub e pezzi che ci arrivano).
static func _moltiplicatore(nome: String, subs: Dictionary, firme: Dictionary, valori: Dictionary,
		costanti: Dictionary, eventi_per_sub: Dictionary) -> Dictionary:
	var nl := nome.to_lower()
	var iniziali: Array = valori.get(nl, [])
	var out := {"nome": nome, "iniziale": int(iniziali[0]) if iniziali.size() == 1 else 0, "massimo": 0, "da": []}
	var re_num := RegEx.create_from_string("^-?\\d+$")
	# 1) il massimo, se lo script lo scrive: `If BonusMultiplier(…) + n <= MaxMultiplier Then` (MaxMultiplier = Const)
	var testo := ""
	for s in subs:
		for r in subs[s]:
			testo += str(r) + "\n"
	var ml := RegEx.create_from_string("(?i)" + nl + "\\s*(?:\\([^)]*\\))?\\s*\\+\\s*[a-z_]\\w*\\s*\\)?\\s*<=\\s*(-?\\d+|[a-z_]\\w*)").search(testo)
	if ml != null:
		var lim := str(ml.get_string(1))
		if re_num.search(lim) != null:
			out["massimo"] = int(lim)
		elif costanti.has(lim.to_lower()):
			out["massimo"] = int(costanti[lim.to_lower()])
		elif (valori.get(lim.to_lower(), []) as Array).size() == 1:
			out["massimo"] = int((valori[lim.to_lower()] as Array)[0])
	# 2) chi SCRIVE il moltiplicatore con un valore che non è un numero fisso (`BonusMultiplier(x) = Level`)
	var scrittori := {}
	for s in subs:
		for b in _blocchi(subs[s]):
			var m := RegEx.create_from_string("(?i)^" + nl + "\\s*(?:\\([^)]*\\))?\\s*=\\s*(.+)$").search(str(b["testo"]))
			if m == null:
				continue
			if re_num.search(str(m.get_string(1)).strip_edges()) != null:
				continue
			scrittori[s] = true
	# 3) chi lo ALZA: self-incremento, oppure calcola il nuovo livello dal moltiplicatore e lo passa a uno scrittore
	var alzatori := {}
	for s in subs:
		var diretto := false
		var da_molt := {}
		var chiama: Array = []
		for b in _blocchi(subs[s]):
			var t := str(b["testo"])
			if RegEx.create_from_string("(?i)^" + nl + "\\s*(?:\\([^)]*\\))?\\s*=\\s*" + nl + "\\s*(?:\\([^)]*\\))?\\s*\\+").search(t) != null:
				diretto = true
			var mv := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*" + nl + "\\s*(?:\\([^)]*\\))?\\s*[+\\-*]").search(t)
			if mv != null and str(mv.get_string(1)).to_lower() != nl:
				da_molt[str(mv.get_string(1)).to_lower()] = true
			var ch := SuoniScriptVPX._chiamata_sub(t)
			if str(ch["nome"]) != "" and scrittori.has(ch["nome"]):
				chiama.append(ch)
		var via := false
		for c in chiama:
			for a in c.get("args", []):
				var al := str(a).strip_edges().to_lower()
				var base := al.split("(")[0].strip_edges()
				if da_molt.has(base) or al.contains(nl):
					via = true
		if diretto or (via and not chiama.is_empty()):
			alzatori[s] = true
	# 4) i pezzi che arrivano a un alzatore (chiamate dalle regole: si salvano, non si agganciano)
	for s in alzatori:
		var voce := {"sub": str(s), "quanto": 1, "chiamato_da": [], "pezzi": []}
		var chiamanti := _chiamanti(str(s), subs, PROFONDITA)
		voce["chiamato_da"] = chiamanti
		for c in chiamanti:
			for p in eventi_per_sub.get(c, []):
				if not _ha_pezzo(voce["pezzi"], p):
					(voce["pezzi"] as Array).append({"id": str(p["id"]), "evento": str(p["evento"])})
			for b in _blocchi(subs.get(c, [])):
				var ch2 := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
				if ch2["nome"] != str(s) or (ch2.get("args", []) as Array).is_empty():
					continue
				var a0 := str(ch2["args"][0]).strip_edges()
				if re_num.search(a0) != null:
					voce["quanto"] = int(a0)
		out["da"].append(voce)
	return out

## Le Sub CHIAMATE da `nome`, anche per intermedio (fino a `prof` livelli): elenco di nomi (minuscoli).
static func _chiamate_da(nome: String, subs: Dictionary, prof: int) -> Array:
	var out: Array = []
	var coda: Array = [nome]
	for _livello in prof:
		var prossimi: Array = []
		for n in coda:
			for b in _blocchi(subs.get(str(n), [])):
				var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
				var nc := str(ch["nome"])
				if nc == "" or nc == str(n) or nc in out:
					continue
				out.append(nc)
				prossimi.append(nc)
			for r in _chiamate_con_ritardo(subs.get(str(n), [])):
				var nr := str(r["sub"])
				if nr != "" and not nr in out:
					out.append(nr)
					prossimi.append(nr)
		coda = prossimi
		if coda.is_empty():
			break
	return out

## Le Sub che chiamano `nome`, anche per intermedio (fino a `prof` livelli): elenco di nomi (minuscoli).
static func _chiamanti(nome: String, subs: Dictionary, prof: int) -> Array:
	var out: Array = []
	var visti := {nome: true}
	var coda: Array = [nome]
	for _livello in prof:
		var prossimi: Array = []
		for s in subs:
			if visti.has(s):
				continue
			var chiama := false
			for b in _blocchi(subs[s]):
				var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
				if str(ch["nome"]) != "" and (str(ch["nome"]) in coda):
					chiama = true
					break
			if chiama:
				visti[s] = true
				out.append(str(s))
				prossimi.append(str(s))
		coda = prossimi
		if coda.is_empty():
			break
	return out

## Il riassunto del bonus per `regole_importate` (poche righe: il dettaglio sta in desc["bonus_tavolo"]).
static func _riassunto_bonus(b: Dictionary) -> Dictionary:
	var nomi: Array = []
	var agganciati := 0
	for v in (b.get("voci", []) as Array):
		if not v is Dictionary:
			continue
		nomi.append(str(v.get("nome", v.get("contatore", ""))))
		agganciati += (v.get("pezzi", []) as Array).size()
	var m: Dictionary = b.get("moltiplicatore", {}) if b.get("moltiplicatore") is Dictionary else {}
	var alza: Array = []
	for d in (m.get("da", []) as Array):
		if d is Dictionary:
			alza.append(str(d.get("sub", "")))
	return {"voci": (b.get("voci", []) as Array).size(), "nomi": nomi, "sub": str(b.get("sub", "")),
		"moltiplicatore": str(m.get("nome", "")), "iniziale": int(m.get("iniziale", 0)), "massimo": int(m.get("massimo", 0)),
		"alzato_da": alza, "in_tilt": bool(b.get("in_tilt", false)), "incrementi_agganciati": agganciati,
		"non_agganciati": b.get("non_agganciati", [])}

# ================================================================ BANCHI DI BERSAGLI (R9D, 06/12/2026)
## Un BANCO è una Sub che chiede TUTTE le luci di un gruppo accese: la somma dei loro stati è N
## (`If light15.state + light16.state + … = 5 Then`, riga 4304 del pilota) oppure N confronti «stato = 1» uniti da And.
## Dentro il blocco c'è il PREMIO: punti (le routine di punteggio di R9A), incrementi dei contatori del bonus (R9B),
## chiamate a routine di effetti (si salva solo il NOME: il loro comportamento non si importa) e il reset delle luci.
## I PEZZI sono le Sub `<pezzo>_<evento>` che accendono ciascuna luce e che arrivano alla Sub di controllo, anche passando
## da una raccolta `<raccolta>_Hit(idx)`. Come per i punti (R9A) e per il bonus (R9B) non si cercano nomi fissi (D-029):
## si riconosce DAL CORPO dello script, e quello che non si riconosce resta DICHIARATO nelle note del banco.
## Il risultato è `desc["banchi_tavolo"]` e da lì nascono le MISSIONI dell'editor (vedi missioni_dai_banchi).

## Nome leggibile del tipo di pezzo (plurale) per il nome della missione del banco.
const PLURALE := {"bersaglio": "bersagli", "bumper": "bumper", "sensore": "corsie", "buca": "buche", "rampa": "rampe",
	"spinner": "spinner", "elastico": "elastici", "captive": "bersagli prigionieri", "kickback": "kickback",
	"cancello": "cancelletti", "qualsiasi": "pezzi"}

## Le luci del tavolo dell'editor: nome VPX (minuscolo) → id nostro. Serve perché il banco parla di luci per nome.
static func _luci_per_nome(luci: Array) -> Dictionary:
	var out := {}
	for e in luci:
		if not e is Dictionary:
			continue
		var n := str(e.get("vpx", "")).to_lower()
		var id := str(e.get("id", ""))
		if n != "" and id != "" and not out.has(n):
			out[n] = id
	return out

## I contatori che sono VOCI del bonus di fine pallina letto (R9B): nome minuscolo → nome come lo scrive lo script.
## Solo questi si possono alzare da un banco: gli altri si dichiarano (non hanno un premio dove finire).
static func _contatori_bonus(bonus: Dictionary) -> Dictionary:
	var out := {}
	for v in (bonus.get("voci", []) as Array):
		if not v is Dictionary:
			continue
		var c := str(v.get("contatore", ""))
		if c != "":
			out[c.to_lower()] = c
	return out

## Il banco: {"luci": [nomi minuscoli], "n": quante devono essere accese}. `luci` vuoto = non è una condizione da banco.
static func _luci_condizione(testo: String) -> Dictionary:
	var vuoto := {"luci": [], "n": 0}
	var t := testo.strip_edges()
	if t == "" or t.contains("<") or t.contains(">"):
		return vuoto
	var re_stato := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.(?:state|isdropped)$")
	# 1) somma degli stati = N
	var eq := t.rfind("=")
	if eq > 0:
		var sin := t.substr(0, eq).strip_edges()
		var des := t.substr(eq + 1).strip_edges()
		if des.is_valid_int():
			var n := int(des)
			var luci: Array = []
			var ok := n >= 2
			for p0 in sin.split("+"):
				var m := re_stato.search(str(p0).strip_edges())
				if m == null:
					ok = false
					break
				luci.append(str(m.get_string(1)).to_lower())
			if ok and luci.size() == n:
				return {"luci": luci, "n": n}
	# 2) tutte accese, unite da And: `<luce>.state = 1 AND <luce>.state = 1 …`
	var re_and := RegEx.create_from_string("(?i)([a-z_]\\w*)\\.(?:state|isdropped)\\s*=\\s*(?:1|true)\\b")
	var trov := re_and.search_all(t)
	if trov.size() >= 2:
		var resto := t
		var luci2: Array = []
		for m2 in trov:
			resto = resto.replace(m2.get_string(0), "")
			luci2.append(str(m2.get_string(1)).to_lower())
		resto = resto.to_lower()
		for parola in ["and", "(", ")", " ", "\t", "then"]:
			resto = resto.replace(parola, "")
		if resto == "":
			return {"luci": luci2, "n": luci2.size()}
	return vuoto

static func _pila_ha_if(pila: Array, cond: String) -> bool:
	for c in pila:
		if str(c.get("tipo", "")) == "if" and str(c.get("testo", "")) == cond:
			return true
	return false

## Tutti i banchi dello script. Un banco per Sub di controllo (la prima condizione «somma di luci» che ci si trova).
static func _banchi_del_tavolo(subs: Dictionary, routine: Dictionary, valori: Dictionary,
		eventi_per_sub: Dictionary, luci_id: Dictionary, contatori_bonus: Dictionary, flag_mb := "") -> Array:
	var out: Array = []
	for s in subs:
		var bl := _blocchi(subs[s])
		var cond := ""
		var i0 := -1
		for i in bl.size():
			for c in (bl[i]["pila"] as Array):
				if str(c.get("tipo", "")) != "if":
					continue
				if (str(c.get("ramo", "if")) == "else"):
					continue
				var q := _luci_condizione(str(c.get("testo", "")))
				if (q["luci"] as Array).size() >= 2:
					cond = str(c.get("testo", ""))
					i0 = i
					break
			if cond != "":
				break
		if cond == "" or i0 < 0:
			continue
		var nomi_luci: Array = _luci_condizione(cond)["luci"]
		var corpo: Array = []
		for i in range(i0, bl.size()):
			if not _pila_ha_if(bl[i]["pila"], cond):
				break
			corpo.append(bl[i])
		if corpo.is_empty():
			continue
		var id_luce := {}
		var nostre: Array = []
		var ignote: Array = []
		for l in nomi_luci:
			id_luce[l] = str(luci_id.get(l, ""))
			if str(id_luce[l]) == "":
				ignote.append(str(l))
			else:
				nostre.append(str(id_luce[l]))
		var premio := _premio_del_banco(corpo, cond, id_luce, subs, routine, valori, contatori_bonus, luci_id, flag_mb)
		var pp := _pezzi_del_banco(s, nomi_luci, subs, eventi_per_sub)
		var pezzi: Array = []
		for p in (pp["pezzi"] as Array):
			var voce := {"id": str(p.get("id", "")), "evento": str(p.get("evento", "")),
				"luce": str(id_luce.get(str(p.get("luce_nome", "")), ""))}
			if str(p.get("luce_nome", "")) != "":
				voce["luce_nome"] = str(p["luce_nome"])
			pezzi.append(voce)
		var banco := {"nome": s, "luci": nostre, "luci_nomi": nomi_luci, "luci_ignote": ignote, "pezzi": pezzi,
			"luci_scritte": premio.get("luci_scritte", []), "premio": premio,
			"reset": bool(premio.get("reset", false)), "note": pp["note"]}
		out.append(banco)
	return out

## Il premio dentro il blocco del banco. Punti: le voci fuori da If/Else si SOMMANO; dei rami condizionati vale quello
## «prima volta» (il ramo buono quando niente è ancora stato fatto); se i rami non si capiscono vale il primo valore,
## come in R9A. Sempre dichiarato: condizione scritta, valori degli altri rami, contatori non del bonus, chiamate non lette.
## R10A (07/12/2026): le SCRITTURE di luci che NON sono del banco (`If Light5.State = 0 AND Light9.State = 0 Then
## Light5.State = 1`) si salvano in `luci_scritte`, con la condizione «solo se quelle luci sono spente»: la luce si
## accende al completamento della missione del banco (vedi LuciScriptVPX.applica → modo `missione_fatta`). Una scrittura
## dentro una condizione che non è «luci spente» (una variabile, un punteggio) non si può rispettare: si dichiara e la
## luce resta fuori (niente accensione a caso).
static func _premio_del_banco(corpo: Array, cond: String, id_luce: Dictionary, subs: Dictionary, routine: Dictionary,
		valori: Dictionary, contatori_bonus: Dictionary, luci_id := {}, flag_mb := "") -> Dictionary:
	var re_luce := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.(?:state|isdropped)\\s*=\\s*(-?\\d+|true|false)\\s*$")
	var re_cont := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*(?:\\([^)]*\\))?\\s*=\\s*\\1\\s*(?:\\([^)]*\\))?\\s*\\+\\s*(-?\\d+)\\s*$")
	var re_assegn := RegEx.create_from_string("(?i)^[a-z_]\\w*(?:\\.[a-z_]\\w*)?\\s*(?:\\([^)]*\\))?\\s*=")
	var numeri: Array = []
	var cond_voci: Array = []
	var contatori: Array = []
	var effetti: Array = []
	var non_letti: Array = []
	var note: Array = []
	var scritte := {}
	var luci_scritte: Array = []
	for b in corpo:
		var t := str(b["testo"]).strip_edges()
		var fuori: Array = []
		for c in (b["pila"] as Array):
			if str(c.get("tipo", "")) == "if" and str(c.get("testo", "")) != cond:
				fuori.append(c)
		var ml := re_luce.search(t)
		if ml != null:
			var ln := str(ml.get_string(1)).to_lower()
			if id_luce.has(ln):
				scritte[ln] = str(ml.get_string(2)).to_lower()
			else:
				# R10A: una luce NOSTRA che non è del banco: la si accende solo se la condizione si può rispettare
				var w := _scrittura_luce_tavolo(ln, str(ml.get_string(2)), fuori, luci_id, flag_mb)
				if not w.is_empty():
					luci_scritte.append(w)
					note.append("il banco accende la luce «%s»%s" % [ln, (": " + str(w["testo_cond"])) if str(w["testo_cond"]) != "" else " sempre"])
				elif luci_id.has(ln):
					note.append("il banco scrive la luce «%s» dentro una condizione che non si può rispettare: non agganciata" % ln)
				else:
					note.append("il banco scrive la luce «%s»: non è una luce del tavolo dell'editor, non importato" % ln)
			continue
		if re_assegn.search(t) != null:
			var mc := re_cont.search(t)
			if mc != null:
				var cn := str(mc.get_string(1)).to_lower()
				if contatori_bonus.has(cn):
					contatori.append({"nome": str(contatori_bonus[cn]), "quanto": int(mc.get_string(2))})
				else:
					note.append("il banco alza «%s»: non è una voce del bonus del tavolo, non importato" % str(mc.get_string(1)))
			else:
				note.append("il banco scrive «%s»: non importato" % t)
			continue
		var ch := SuoniScriptVPX._chiamata_sub(t)
		var nc := str(ch["nome"])
		if nc == "":
			continue
		if routine.has(nc):
			var args: Array = ch.get("args", [])
			var v := _valore(str(args[0]) if not args.is_empty() else "", {}, valori)
			var voce := {"valore": int(v["valore"]), "ok": bool(v["ok"]), "variabile": str(v["variabile"]),
				"ramo": _ramo(fuori), "testo": _testo_pila(fuori)}
			if not bool(v["ok"]):
				note.append("punti del banco in una variabile non certa: %s" % str(v["variabile"]))
			if fuori.is_empty():
				numeri.append(voce)
			else:
				cond_voci.append(voce)
			continue
		var eff := _effetto_o_no(nc, subs, routine)
		if eff == "effetto":
			if not effetti.has(nc):
				effetti.append(nc)
		elif eff == "non_letto":
			if not non_letti.has(nc):
				non_letti.append(nc)
	# ---- il premio in punti
	var punti := 0
	for v in numeri:
		if bool(v["ok"]):
			punti += int(v["valore"])
	var classificati := false
	for v in cond_voci:
		if str(v["ramo"]) != "":
			classificati = true
	var scelto_idx := -1
	for i in cond_voci.size():
		if str(cond_voci[i]["ramo"]) == "prima_volta" and bool(cond_voci[i]["ok"]):
			scelto_idx = i
			break
	if scelto_idx < 0 and not classificati:
		# rami non riconosciuti: come in R9A vale il primo valore e la condizione si scrive nella nota
		for i in cond_voci.size():
			if bool(cond_voci[i]["ok"]):
				scelto_idx = i
				break
	if scelto_idx >= 0:
		punti += int(cond_voci[scelto_idx]["valore"])
	for i in cond_voci.size():
		if i == scelto_idx:
			continue
		var v2: Dictionary = cond_voci[i]
		note.append("premio diverso dentro «%s»: %d (non usato)" % [str(v2["testo"]), int(v2["valore"])])
	var tutte := not id_luce.is_empty()
	for l in id_luce:
		if not scritte.has(l):
			tutte = false
	var valori_diversi: Array = []
	for l in scritte:
		if not str(scritte[l]) in valori_diversi:
			valori_diversi.append(str(scritte[l]))
	var reset := tutte and not scritte.is_empty()
	if reset and (valori_diversi.size() > 1 or (valori_diversi.size() == 1 and str(valori_diversi[0]) != "0")):
		note.append("dopo il premio le luci prendono i valori %s" % ", ".join(valori_diversi))
	var non_certo := false
	for v3 in numeri:
		if not bool(v3["ok"]):
			non_certo = true
	return {"punti": punti, "condizionato": not cond_voci.is_empty() or non_certo,
		"contatori": contatori, "effetti": effetti, "reset": reset, "note": note, "non_letti": non_letti,
		"luci_scritte": luci_scritte}

## R10A: la SCRITTURA di una luce del nostro tavolo dentro il blocco di un banco, con la condizione che la racchiude.
## {"luce": id nostro, "nome": nome VPX, "valore": "1", "cond": {"luci": [id], "modo": "spente"}, "testo_cond": "…"}.
## R10B: la condizione può contenere anche «NON in multiball» (`… AND bMultiballMode = FALSE`): in `cond` compare
## `non_multiball` e il nostro gioco la valuta con il suo stato (multiball in corso sì/no).
## {} se la luce non è nostra oppure se la condizione non si può rispettare nel nostro gioco (una variabile, un ramo
## «Else», un punteggio): meglio niente che un'accensione che il tavolo vero non fa.
static func _scrittura_luce_tavolo(nome: String, valore: String, fuori: Array, luci_id: Dictionary, flag_mb := "") -> Dictionary:
	var id := str(luci_id.get(nome, ""))
	if id == "":
		return {}
	var cond_luci: Array = []
	var testi: Array = []
	var non_mb := false
	for c in fuori:
		if str(c.get("tipo", "")) != "if" or str(c.get("ramo", "if")) != "if":
			return {}                      # ramo «Else» o condizione non di luce: non si rispetta
		# R10B: oltre alle luci spente vale la condizione «NON in multiball» (`AND bMultiballMode = FALSE`), che il nostro
		# gioco sa valutare (multiball in corso sì/no). Qualunque ALTRA variabile non si rispetta: meglio niente.
		var q := _condizione_spente(str(c.get("testo", "")), flag_mb)
		if not bool(q["ok"]):
			return {}
		testi.append(str(c.get("testo", "")).strip_edges())
		for n in (q["luci"] as Array):
			var i2 := str(luci_id.get(str(n), ""))
			if i2 == "":
				return {}                  # una delle luci della condizione non è nel nostro tavolo
			if not i2 in cond_luci:
				cond_luci.append(i2)
		if bool(q["non_multiball"]):
			non_mb = true
	var cond := {"luci": cond_luci, "modo": "spente"} if not cond_luci.is_empty() else {}
	if non_mb:
		cond["non_multiball"] = true
	return {"luce": id, "nome": nome, "valore": valore, "cond": cond, "testo_cond": " e ".join(testi)}

## Le luci che una condizione vuole SPENTE (`X.State = 0 AND Y.State = 0`): i nomi, oppure [] se la condizione non è
## soltanto questo (una variabile, un confronto di punteggio…).
static func _luci_spente(testo: String) -> Array:
	return _condizione_spente(testo, "")["luci"]

## La condizione «spente» letta per intero: {"ok", "luci": [nomi], "non_multiball"}. Vale `ok` anche quando c'è la sola
## condizione «NON in multiball» (`flag_mb` = la variabile «in multiball» del tavolo, vedi _flag_multiball).
static func _condizione_spente(testo: String, flag_mb := "") -> Dictionary:
	var t := testo.strip_edges()
	if t == "" or t.contains("<") or t.contains(">"):
		return {"ok": false, "luci": [], "non_multiball": false}
	var re := RegEx.create_from_string("(?i)([a-z_]\\w*)\\.(?:state|isdropped)\\s*=\\s*(?:0|false)\\b")
	var resto := t
	var luci: Array = []
	for m in re.search_all(t):
		resto = resto.replace(m.get_string(0), "")
		luci.append(str(m.get_string(1)).to_lower())
	var non_mb := false
	if flag_mb != "":
		var re_mb := RegEx.create_from_string("(?i)\\b" + flag_mb + "\\b\\s*=\\s*(?:false|0)\\b")
		for m2 in re_mb.search_all(resto):
			resto = resto.replace(m2.get_string(0), "")
			non_mb = true
	resto = resto.to_lower()
	for parola in ["and", "(", ")", " ", "\t"]:
		resto = resto.replace(parola, "")
	if resto != "":
		return {"ok": false, "luci": [], "non_multiball": false}
	if luci.is_empty() and not non_mb:
		return {"ok": false, "luci": [], "non_multiball": false}
	return {"ok": true, "luci": luci, "non_multiball": non_mb}

## «prima_volta» / «ripetizione» / "" per una pila di condizioni: il ramo buono quando NIENTE è ancora stato fatto ha di
## solito una condizione «= 0» (o è l'Else di un controllo «già acceso»).
static func _ramo(pila: Array) -> String:
	var rip := false
	var pri := false
	for c in pila:
		var t := str(c.get("testo", "")).to_lower()
		var ramo := str(c.get("ramo", "if"))
		var gia := _condizione_gia_fatta(t)
		var niente := _condizione_niente_fatto(t)
		if gia and ramo == "if":
			rip = true
		elif gia:
			pri = true
		elif niente and ramo == "if":
			pri = true
		elif niente:
			rip = true
	if rip and not pri:
		return "ripetizione"
	if pri and not rip:
		return "prima_volta"
	return ""

static func _condizione_gia_fatta(t: String) -> bool:
	return RegEx.create_from_string("\\.(?:state|isdropped)\\s*=\\s*(?:1|2|true)\\b").search(t) != null

static func _condizione_niente_fatto(t: String) -> bool:
	return RegEx.create_from_string("\\.(?:state|isdropped)\\s*=\\s*(?:0|false)\\b").search(t) != null

static func _testo_pila(pila: Array) -> String:
	var testi: Array = []
	for c in pila:
		var t := str(c.get("testo", "")).strip_edges()
		if t != "" and not testi.has(t):
			testi.append(t)
	return " e ".join(testi)

## Una chiamata del blocco è una ROUTINE DI EFFETTI? «effetto» = tocca solo luci/lampi/suoni (definita nello script) oppure
## è un aiuto del motore VPX che si riconosce dalla famiglia del nome (LightEffect, FlashEffect…); «non_letto» = altro.
static func _effetto_o_no(nome: String, subs: Dictionary, routine: Dictionary) -> String:
	if nome == "" or routine.has(nome):
		return ""
	if subs.has(nome):
		var luci := 0
		var punteggio := false
		for r in subs[nome]:
			for ist in str(r).split(":"):
				var t := str(ist).strip_edges()
				if t == "":
					continue
				var tl2 := t.to_lower()
				var ch := SuoniScriptVPX._chiamata_sub(t)
				if str(ch["nome"]) != "" and routine.has(str(ch["nome"])):
					punteggio = true
				# prove che la routine tocca solo luci/lampi/suoni: assegnazioni di stato/visibilità, lampi, suoni e
				# SEQUENZE DI LUCI del motore VPX (`LightSeq….Play SeqBlinking`, come LightEffect del pilota)
				if RegEx.create_from_string("(?i)\\.(?:state|visible|isdropped)\\s*=").search(t) != null \
						or tl2.contains("flashforms") or tl2.contains("playsound") or tl2.contains("lightseq") \
						or tl2.contains("seqblink") or tl2.contains("seqalloff") or tl2.contains("seqrandom"):
					luci += 1
		if luci > 0 and not punteggio:
			return "effetto"
		return "non_letto"
	for famiglia in ["light", "flash", "effect", "effetto", "lamp", "glow"]:
		if nome.contains(famiglia):
			return "effetto"
	return "non_letto"

## I pezzi del banco: le Sub che (arrivando alla Sub di controllo, anche per intermedio) accendono una luce del banco.
## {"pezzi": [{id, evento, luce_nome}], "note": [dichiarazioni]}
static func _pezzi_del_banco(nome_sub: String, luci: Array, subs: Dictionary, eventi_per_sub: Dictionary) -> Dictionary:
	var pezzi: Array = []
	var note: Array = []
	var con_pezzo := {}
	var re_accesa := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.(?:state|isdropped)\\s*=\\s*(?:1|true)\\s*$")
	for c in _chiamanti(nome_sub, subs, PROFONDITA):
		if not subs.has(c):
			continue
		var accese: Array = []
		for b in _blocchi(subs[c]):
			var m := re_accesa.search(str(b["testo"]).strip_edges())
			if m != null:
				var ln := str(m.get_string(1)).to_lower()
				if luci.has(ln) and not accese.has(ln):
					accese.append(ln)
		if accese.is_empty():
			continue
		var eventi: Array = eventi_per_sub.get(c, [])
		if eventi.is_empty():
			note.append("la Sub «%s» accende le luci del banco ma non è un evento di un pezzo del tavolo: non agganciata" % c)
			continue
		for l in accese:
			con_pezzo[l] = true
			for e in eventi:
				var voce := {"id": str(e["id"]), "evento": str(e["evento"]), "luce_nome": str(l)}
				if not _ha_pezzo(pezzi, voce):
					pezzi.append(voce)
	for l in luci:
		if not con_pezzo.has(l):
			note.append("la luce «%s» del banco non è accesa da nessun pezzo del tavolo: dichiarata" % str(l))
	return {"pezzi": pezzi, "note": note}

# ================================================================ BANCHI → MISSIONI (mattoncini)
## Le missioni dell'editor che rifanno i banchi letti: modo «tutti» sui pezzi del banco, premio in punti, contatori del
## bonus se il mattoncino sa alzarli (`premio.bonus_contatori`, motore/mattoncini.gd), ripetibile. Nome leggibile.
## `desc` serve per il tipo dei pezzi (bumper, bersagli…) che decide il QUANDO della fase.
static func missioni_dai_banchi(banchi: Array, desc: Dictionary) -> Array:
	var out: Array = []
	var n := 0
	for b in banchi:
		if not b is Dictionary:
			continue
		var ids: Array = []
		var tipi := {}
		for p in (b.get("pezzi", []) as Array):
			if not p is Dictionary:
				continue
			var id := str(p.get("id", ""))
			if id == "" or ids.has(id):
				continue
			ids.append(id)
			tipi[str(p.get("evento", ""))] = true
		if ids.size() < 2:
			continue                    # un «banco» di un pezzo solo non si può fare a mattoncini: resta dichiarato
		n += 1
		var tipo := "qualsiasi"
		if tipi.size() == 1:
			tipo = str(tipi.keys()[0])
		var premio: Dictionary = b.get("premio", {}) if b.get("premio") is Dictionary else {}
		var pr := {"punti": int(premio.get("punti", 0))}
		var contatori: Array = []
		for x in (premio.get("contatori", []) as Array):
			if not x is Dictionary:
				continue
			var nome_c := str(x.get("contatore", x.get("nome", "")))
			if nome_c != "":
				contatori.append({"contatore": nome_c, "quanto": int(x.get("quanto", 1))})
		if not contatori.is_empty():
			pr["bonus_contatori"] = contatori
		var nome_en := "Bank of %d targets" % ids.size() if tipo == "bersaglio" else "Bank of %d parts" % ids.size()
		var m := {"id": "banco_%d" % n, "nome": "Banco di %d %s" % [ids.size(), str(PLURALE.get(tipo, "pezzi"))],
			"nome_en": nome_en, "attiva": true, "ripeti": true, "origine": "dal tavolo originale",
			"origine_sub": str(b.get("nome", "")), "banco": {"sub": str(b.get("nome", "")), "luci": b.get("luci", [])},
			"fasi": [{"quando": {"tipo": tipo}, "modo": "tutti", "ids": ids, "volte": ids.size()}], "premio": pr}
		var note: Array = []
		for x in (premio.get("note", []) as Array):
			note.append(str(x))
		if int(premio.get("punti", 0)) == 0 and (premio.get("contatori", []) as Array).is_empty() \
				and (premio.get("effetti", []) as Array).is_empty():
			note.append("premio del banco non riconosciuto: la missione dà 0 punti (dichiarato)")
		if not bool(premio.get("reset", false)):
			note.append("lo script non rimette a zero tutte le luci del banco: nel nostro gioco la missione riparte da sola")
		if not note.is_empty():
			m["note"] = note
		out.append(m)
	return out

## Le luci del banco diventano le luci della missione: «lettera» = accesa se il pezzo è già preso nella missione,
## lampeggia se tocca a lui (motore/regia_dati.gd, modo «lettera»). Le regole scelte dal progettista non si toccano.
## Restituisce quante luci hanno preso la regola.
static func applica_luci_banchi(banchi: Array, desc: Dictionary) -> int:
	var per_luce := {}
	for b in banchi:
		if not b is Dictionary:
			continue
		for p in (b.get("pezzi", []) as Array):
			if not p is Dictionary:
				continue
			var lid := str(p.get("luce", ""))
			var pid := str(p.get("id", ""))
			if lid != "" and pid != "" and not per_luce.has(lid):
				per_luce[lid] = pid
	var fatte := 0
	for e in desc.get("inserti", []):
		if not e is Dictionary:
			continue
		var id := str(e.get("id", ""))
		if not per_luce.has(id):
			continue
		if str(e.get("luce_modo", "")) != "" and not bool(e.get("luce_da_script", false)):
			continue
		e["luce_modo"] = "lettera"
		e["luce_rif"] = str(per_luce[id])
		e["luce_da_script"] = true
		e["luce_da_banco"] = true
		fatte += 1
	return fatte

## Il riassunto dei banchi per `regole_importate` (il dettaglio sta in desc["banchi_tavolo"]).
static func _riassunto_banchi(banchi: Array) -> Dictionary:
	var sub: Array = []
	var pezzi := 0
	var missioni := 0
	var condizionati := 0
	var ignote := {}
	var non_letti: Array = []
	for b in banchi:
		if not b is Dictionary:
			continue
		sub.append(str(b.get("nome", "")))
		var pl: Array = b.get("pezzi", [])
		pezzi += pl.size()
		var ids := {}
		for p in pl:
			if p is Dictionary:
				ids[str(p.get("id", ""))] = true
		if ids.size() >= 2:
			missioni += 1
		for l in (b.get("luci_ignote", []) as Array):
			ignote[str(l)] = true
		var pr: Dictionary = b.get("premio", {}) if b.get("premio") is Dictionary else {}
		if bool(pr.get("condizionato", false)):
			condizionati += 1
		for x in (pr.get("non_letti", []) as Array):
			if not str(x) in non_letti:
				non_letti.append(str(x))
	var elenco: Array = []
	for l in ignote:
		elenco.append(str(l))
	return {"n": banchi.size(), "sub": sub, "pezzi": pezzi, "missioni": missioni, "luci_ignote": elenco,
		"non_letti": non_letti, "condizionati": condizionati}

## La riga del diario sui banchi (dentro RegoleScriptVPX.riassunto).
static func _riga_banchi(b: Dictionary) -> String:
	var n := int(b.get("n", 0))
	if n <= 0:
		return ""
	var sub: Array = b.get("sub", [])
	var s := "Banchi di bersagli dallo script: %d (%s), %d pezzi agganciati, %d missioni nei mattoncini" % [
		n, ", ".join(sub), int(b.get("pezzi", 0)), int(b.get("missioni", 0))]
	if int(b.get("condizionati", 0)) > 0:
		s += "; %d con premio diverso se ripeti (vale il ramo «prima volta»)" % int(b.get("condizionati", 0))
	var ign: Array = b.get("luci_ignote", [])
	if not ign.is_empty():
		s += "; luci del banco senza inserto nel nostro tavolo: %s" % ", ".join(ign.slice(0, 6))
	var nn: Array = b.get("non_letti", [])
	if not nn.is_empty():
		s += "; chiamate del banco non lette: %s" % ", ".join(nn.slice(0, 6))
	return s

# ================================================================ SALVA-PALLINA, TIRO ABILITÀ, PALLINA EXTRA (R9E, 06/12/2026)
## Le tre regole che lo script di un tavolo VPX scrive con le SUE routine, lette sempre DAL CORPO (D-029): vedi
## l'intestazione del file. Restituisce {"ball_save"?, "skill_shot"?, "extra_ball"?} (le chiavi che il tavolo ha davvero).
static func _regole_del_tavolo(subs: Dictionary, firme: Dictionary, routine: Dictionary, valori: Dictionary,
		costanti: Dictionary, eventi_per_sub: Dictionary, luci_id: Dictionary) -> Dictionary:
	var out := {}
	# I valori certi per i secondi: le COSTANTI dello script (`Const BallSaverTime = 20`) valgono come le variabili con
	# un solo valore iniziale (`_valore` le legge dallo stesso dizionario).
	var certi := valori.duplicate(true)
	for k in costanti:
		certi[k] = [int(costanti[k])]
	var salva := _salva_pallina(subs, firme, certi, eventi_per_sub, luci_id)
	if not salva.is_empty():
		out["ball_save"] = salva
	var abilita := _tiro_abilita(subs, firme, routine, valori, eventi_per_sub, luci_id)
	if not abilita.is_empty():
		out["skill_shot"] = abilita
	var extra := _pallina_extra(subs, eventi_per_sub, luci_id)
	if not extra.is_empty():
		out["extra_ball"] = extra
	return out

## Le variabili che una Sub SCRIVE con un valore booleano: nome minuscolo → true se `= True|1`, false se `= False|0`.
static func _flag_scritti(corpo: Array) -> Dictionary:
	var out := {}
	if corpo.is_empty():
		return out
	var re := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*(true|false|1|0)\\s*$")
	for b in _blocchi(corpo):
		var m := re.search(str(b["testo"]).strip_edges())
		if m != null:
			var v := str(m.get_string(2)).to_lower()
			out[str(m.get_string(1)).to_lower()] = v == "true" or v == "1"
	return out

## Le Sub che ARMANO UN TIMER per N secondi, dal corpo (niente nomi fissi): un solo parametro e una riga
## `Oggetto.Interval = 1000 * <quel parametro>` (1000 = i millisecondi di un secondo).
## nome → {"param", "timer", "scritti" (flag che la Sub scrive, vedi _flag_scritti)}.
static func _routine_timer(subs: Dictionary, firme: Dictionary) -> Dictionary:
	var out := {}
	var re := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.interval\\s*=\\s*(\\d+)\\s*\\*\\s*([a-z_]\\w*)\\s*$")
	for nome in subs:
		var par: Array = firme.get(nome, [])
		if par.size() != 1:
			continue
		for b in _blocchi(subs[nome]):
			var m := re.search(str(b["testo"]).strip_edges())
			if m == null:
				continue
			if str(m.get_string(3)).to_lower() != str(par[0]).to_lower() or int(m.get_string(2)) != 1000:
				continue
			out[str(nome)] = {"param": str(par[0]), "timer": str(m.get_string(1)).to_lower(),
				"scritti": _flag_scritti(subs[nome])}
			break
	return out

## Le condizioni (If/Else/Case) che racchiudono un'istruzione: solo quelle, senza la pila intera. Dei `Case` si tiene
## SOLO L'ULTIMO (la pila li accumula: senza, la condizione scritta sarebbe l'elenco di tutti i casi già passati).
static func _condizioni(pila: Array) -> Array:
	var out: Array = []
	var ultimo_case := -1
	for i in pila.size():
		if str(pila[i].get("tipo", "")) == "case":
			ultimo_case = i
	for i in pila.size():
		var tipo := str(pila[i].get("tipo", ""))
		if tipo in ["if", "else"] or (tipo == "case" and i == ultimo_case):
			out.append(pila[i])
	return out

## Il salva-pallina letto dal corpo: la routine che arma un timer per N secondi e accende un flag che la Sub del timer
## (`<timer>_timer`) spegne quando scade. {} se il tavolo non ne ha uno nello script.
static func _salva_pallina(subs: Dictionary, firme: Dictionary, valori: Dictionary, eventi_per_sub: Dictionary,
		luci_id: Dictionary) -> Dictionary:
	var timers := _routine_timer(subs, firme)
	var nome_r := ""
	var flag := ""
	for r in timers:
		var t: Dictionary = timers[r]
		var spenti := _flag_scritti(subs.get(str(t["timer"]) + "_timer", []))
		for f in spenti:
			if not bool(spenti[f]) and bool((t["scritti"] as Dictionary).get(str(f), false)):
				nome_r = str(r)
				flag = str(f)
				break
		if nome_r != "":
			break
	if nome_r == "":
		return {}
	var scritti: Dictionary = timers[nome_r]["scritti"]
	var pronti: Array = []              # i flag che la routine SPEGNE: «era pronto» (la chiamata dell'inizio pallina)
	for k in scritti:
		if not bool(scritti[k]):
			pronti.append(str(k))
	var chiamate: Array = []
	for s in subs:
		for b in _blocchi(subs[s]):
			var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
			if str(ch["nome"]) != nome_r:
				continue
			var args: Array = ch.get("args", [])
			var v := _valore(str(args[0]) if not args.is_empty() else "", {}, valori)
			var pila := _condizioni(b["pila"])
			var voce := {"secondi": int(v["valore"]), "certo": bool(v["ok"]), "da": str(s),
				"quando": _testo_pila(pila), "pronta": _condizione_pronta(pila, pronti)}
			if str(v["variabile"]) != "":
				voce["variabile"] = str(v["variabile"])
			for c in pila:
				if str(c.get("tipo", "")) == "case":
					voce["caso"] = true
			var pezzi: Array = []
			for e in eventi_per_sub.get(str(s), []):
				pezzi.append({"id": str(e.get("id", "")), "evento": str(e.get("evento", ""))})
			if not pezzi.is_empty():
				voce["pezzi"] = pezzi
			var luce := _luce_della_condizione(pila, luci_id)
			if not luce.is_empty():
				voce["luce"] = str(luce.get("id", ""))
				voce["luce_vpx"] = str(luce.get("vpx", ""))
			chiamate.append(voce)
	if chiamate.is_empty():
		return {}
	# L'INIZIO PALLINA: la chiamata fatta quando il salva-pallina è ancora «pronto». Se lo script non ha quella
	# condizione si prende la prima chiamata certa fuori da luci e premi a caso, e lo si dichiara.
	var idx := -1
	for i in chiamate.size():
		if bool(chiamate[i]["pronta"]) and bool(chiamate[i]["certo"]):
			idx = i
			break
	var note: Array = []
	if idx < 0:
		for i in chiamate.size():
			if bool(chiamate[i]["certo"]) and str(chiamate[i].get("luce", "")) == "" and not bool(chiamate[i].get("caso", false)):
				idx = i
				note.append("nessuna chiamata con la condizione «il salva-pallina è pronto»: presa la prima chiamata certa fuori da luci e premi a caso")
				break
	if idx < 0:
		for i in chiamate.size():
			if bool(chiamate[i]["certo"]):
				idx = i
				note.append("nessuna chiamata certa fuori da luci e premi a caso: presa la prima chiamata certa")
				break
	var out := {"routine": nome_r, "flag": flag, "altre": []}
	if idx >= 0:
		out["secondi"] = int(chiamate[idx]["secondi"])
		out["da"] = str(chiamate[idx]["da"])
		if str(chiamate[idx].get("quando", "")) != "":
			out["inizio_quando"] = str(chiamate[idx]["quando"])
	else:
		note.append("i secondi del salva-pallina non si leggono (argomento non certo): resta il nostro valore")
	for i in chiamate.size():
		if i != idx:
			(out["altre"] as Array).append(chiamate[i])
	if not note.is_empty():
		out["note"] = note
	return out

## La condizione dice «il flag X è ancora pronto» (`X = True`)? X sono le variabili che la routine del salva-pallina spegne.
static func _condizione_pronta(pila: Array, variabili: Array) -> bool:
	for c in pila:
		if str(c.get("tipo", "")) != "if":
			continue
		var t := str(c.get("testo", ""))
		for v in variabili:
			if RegEx.create_from_string("(?i)\\b" + str(v) + "\\b\\s*(?:\\([^)]*\\))?\\s*=\\s*(?:true|1)\\b").search(t) != null:
				return true
	return false

## La prima LUCE accesa (`<luce>.State = 1|2`) che compare nelle condizioni: {"id" (nostro), "vpx"} o {}.
static func _luce_della_condizione(pila: Array, luci_id: Dictionary) -> Dictionary:
	for c in pila:
		var t := str(c.get("testo", ""))
		for m in RegEx.create_from_string("(?i)([a-z_]\\w*)\\.(?:state|isdropped)\\s*=\\s*(?:1|2|true)\\b").search_all(t):
			var n := str(m.get_string(1)).to_lower()
			if luci_id.has(n):
				return {"id": str(luci_id[n]), "vpx": n}
	return {}

## Le Sub che AGGIUNGONO AL PUNTEGGIO una variabile con valore iniziale certo e poi la ALZANO di un numero fisso:
## è il premio che CRESCE (il tiro abilità del tavolo). [{sub, variabile (come la scrive lo script), valore, aumento}].
static func _premi_che_crescono(subs: Dictionary, firme: Dictionary, routine: Dictionary, valori: Dictionary) -> Array:
	var out: Array = []
	for s in subs:
		var variabile := ""
		var valore := 0
		for b in _blocchi(subs[s]):
			var t := str(b["testo"]).strip_edges()
			if variabile == "":
				var ch := SuoniScriptVPX._chiamata_sub(t)
				if str(ch["nome"]) == "" or not routine.has(str(ch["nome"])):
					continue
				var args: Array = ch.get("args", [])
				var v := _valore(str(args[0]) if not args.is_empty() else "", {}, valori)
				if bool(v["ok"]) and str(v["variabile"]) != "":
					variabile = str(v["variabile"]).to_lower()
					valore = int(v["valore"])
				continue
			var m := RegEx.create_from_string("(?i)^" + variabile + "\\s*(?:\\([^)]*\\))?\\s*=\\s*" + variabile +
				"\\s*(?:\\([^)]*\\))?\\s*\\+\\s*(-?\\d+)\\s*$").search(t)
			if m != null:
				out.append({"sub": str(s), "variabile": variabile, "valore": valore, "aumento": int(m.get_string(1))})
				break
	return out

## Il FLAG (variabile nuda) che guida le chiamate a una Sub: `If bSkillShotReady Then <Sub>` → "bskillshotready".
static func _flag_delle_chiamate(nome: String, subs: Dictionary) -> String:
	var re_flag := RegEx.create_from_string("(?i)^\\(?\\s*([a-z_]\\w*)\\s*(?:=\\s*(?:true|1))?\\s*\\)?$")
	for s in subs:
		for b in _blocchi(subs[s]):
			var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
			if str(ch["nome"]) != nome:
				continue
			for c in (b["pila"] as Array):
				if str(c.get("tipo", "")) != "if":
					continue
				var m := re_flag.search(str(c.get("testo", "")).strip_edges())
				if m != null:
					return str(m.get_string(1)).to_lower()
	return ""

## La pila contiene una condizione su quel flag? (stessa cosa di _pila_ha_if ma per un flag nudo)
static func _pila_ha_flag(pila: Array, flag: String) -> bool:
	if flag == "":
		return false
	var re := RegEx.create_from_string("(?i)\\b" + flag + "\\b")
	for c in pila:
		if str(c.get("tipo", "")) in ["if", "else"] and re.search(str(c.get("testo", ""))) != null:
			return true
	return false

## Le LUCI che una Sub ACCENDE (`<luce>.State = 1|2`, `<luce>.IsDropped = true`) — nomi minuscoli, in ordine.
static func _luci_accese(corpo: Array) -> Array:
	var out: Array = []
	if corpo.is_empty():
		return out
	var re := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.(?:state|isdropped)\\s*=\\s*(?:1|2|true)\\s*$")
	for b in _blocchi(corpo):
		var m := re.search(str(b["testo"]).strip_edges())
		if m != null and not str(m.get_string(1)).to_lower() in out:
			out.append(str(m.get_string(1)).to_lower())
	return out

## Il TIRO ABILITÀ letto dal corpo: il premio che cresce (vedi _premi_che_crescono), i pezzi che lo danno, le luci accese
## quando è pronto, chi lo chiude e (se lo script lo scrive) il tempo. {} se il tavolo non ne ha uno.
static func _tiro_abilita(subs: Dictionary, firme: Dictionary, routine: Dictionary, valori: Dictionary,
		eventi_per_sub: Dictionary, luci_id: Dictionary) -> Dictionary:
	var cand := _premi_che_crescono(subs, firme, routine, valori)
	if cand.is_empty():
		return {}
	# Il premio giusto è quello che si prende «quando è pronto»: la chiamata sta sotto un FLAG nudo.
	var scelto: Dictionary = {}
	var flag := ""
	for c in cand:
		var f := _flag_delle_chiamate(str(c["sub"]), subs)
		if f != "":
			scelto = c
			flag = f
			break
	if scelto.is_empty():
		scelto = cand[0]
	var out := {"da": str(scelto["sub"]), "variabile": str(scelto["variabile"]), "valore": int(scelto["valore"]),
		"aumento": int(scelto["aumento"]), "pezzi": [], "luci": [], "luci_ignote": [], "note": []}
	if flag != "":
		out["flag"] = flag
	if int(scelto["valore"]) <= 0:
		(out["note"] as Array).append("valore iniziale del premio non certo: i punti del tiro abilità restano i nostri")
	# i pezzi/eventi che lo danno: le Sub-evento dei pezzi che arrivano al premio (anche per intermedio)
	for c in _chiamanti(str(scelto["sub"]), subs, PROFONDITA):
		for e in eventi_per_sub.get(str(c), []):
			var voce := {"id": str(e.get("id", "")), "evento": str(e.get("evento", "")), "da": str(c)}
			if not _ha_pezzo(out["pezzi"], voce):
				(out["pezzi"] as Array).append(voce)
	if (out["pezzi"] as Array).is_empty():
		(out["note"] as Array).append("nessun pezzo del tavolo arriva a «%s»: il tiro abilità non si aggancia" % str(scelto["sub"]))
	# le luci accese quando è pronto: la Sub chiamata sotto il flag che ACCENDE luci (quella che lo «imposta»)
	var impostata := ""
	for s in subs:
		if impostata != "":
			break
		for b in _blocchi(subs[s]):
			var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
			var nc := str(ch["nome"])
			if nc == "" or nc == str(scelto["sub"]) or not subs.has(nc):
				continue
			if flag != "" and not _pila_ha_flag(b["pila"], flag):
				continue
			var accese := _luci_accese(subs[nc])
			if accese.is_empty():
				continue
			impostata = nc
			for l in accese:
				if luci_id.has(str(l)):
					if not str(luci_id[l]) in (out["luci"] as Array):
						(out["luci"] as Array).append(str(luci_id[l]))
				elif not str(l) in (out["luci_ignote"] as Array):
					(out["luci_ignote"] as Array).append(str(l))
			var apre: Array = []
			for bb in _blocchi(subs[nc]):
				var ma := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.open\\s*=\\s*(?:1|true)\\s*$").search(str(bb["testo"]).strip_edges())
				if ma != null and not str(ma.get_string(1)).to_lower() in apre:
					apre.append(str(ma.get_string(1)).to_lower())
			if not apre.is_empty():
				out["apre"] = apre
			break
	if impostata != "":
		out["impostata_da"] = impostata
	if not (out["luci_ignote"] as Array).is_empty():
		(out["note"] as Array).append("luci del tiro abilità senza inserto nel nostro tavolo: %s" % ", ".join((out["luci_ignote"] as Array).slice(0, 6)))
	# chi lo chiude (spegne il flag) e il tempo, se lo script lo scrive
	if flag != "":
		for s in subs:
			var f := _flag_scritti(subs[s])
			if f.has(flag) and not bool(f[flag]):
				out["chiusa_da"] = str(s)
				break
	var tempo := 0.0
	if str(out.get("chiusa_da", "")) != "":
		for s in subs:
			for b in _blocchi(subs[s]):
				var m := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.interval\\s*=\\s*(\\d+)\\s*$").search(str(b["testo"]).strip_edges())
				if m != null and str(m.get_string(1)).to_lower() + "_timer" == str(out["chiusa_da"]):
					tempo = float(int(m.get_string(2))) / 1000.0
		if tempo > 0.0:
			out["secondi"] = tempo
		else:
			(out["note"] as Array).append("il tempo per prendere il tiro abilità non è scritto nello script (l'Interval dell'oggetto timer si imposta nel tavolo): nel nostro gioco vale finché non prendi il tiro o colpisci un altro pezzo dello stesso tipo")
	return out if not (out["pezzi"] as Array).is_empty() else {}

## Il contatore per giocatore che a FINE PALLINA fa giocare un'altra pallina, dal corpo: dentro
## `If C(x) <> 0 Then` (o `> 0`) la Sub SCALA C (`C(x) = C(x) - n`) e CREA UNA PALLINA (direttamente o chiamando una
## Sub che la crea). Nome minuscolo, "" se il tavolo non ne ha.
static func _contatore_altra_pallina(subs: Dictionary) -> String:
	var re_if := RegEx.create_from_string("(?i)^\\(?\\s*([a-z_]\\w*)\\s*(?:\\([^)]*\\))?\\s*(?:<>|>)\\s*0\\s*\\)?$")
	var re_crea := RegEx.create_from_string("(?i)create(?:sized)?ball|addmultiball")
	for s in subs:
		var bl := _blocchi(subs[s])
		for b in bl:
			for c in (b["pila"] as Array):
				if str(c.get("tipo", "")) != "if" or str(c.get("ramo", "")) == "else":
					continue
				var cond := str(c.get("testo", ""))
				var m := re_if.search(cond.strip_edges())
				if m == null:
					continue
				var n := str(m.get_string(1)).to_lower()
				var scala := false
				var crea := false
				for x in _corpo_del_if(bl, cond):
					var t := str(x["testo"]).strip_edges()
					if RegEx.create_from_string("(?i)^" + n + "\\s*(?:\\([^)]*\\))?\\s*=\\s*" + n + "\\s*(?:\\([^)]*\\))?\\s*-").search(t) != null:
						scala = true
					if re_crea.search(t) != null:
						crea = true
					else:
						var ch := SuoniScriptVPX._chiamata_sub(t)
						var nc := str(ch["nome"])
						if nc != "" and subs.has(nc):
							for rr in subs[nc]:
								if re_crea.search(str(rr)) != null:
									crea = true
									break
				if scala and crea:
					return n
	return ""

## Le istruzioni dentro il blocco If con quella condizione (stesso testo), come fa il lettore dei banchi.
static func _corpo_del_if(blocchi: Array, cond: String) -> Array:
	var out: Array = []
	for b in blocchi:
		if _pila_ha_if(b["pila"], cond):
			out.append(b)
	return out

## La PALLINA EXTRA letta dal corpo: il contatore che a fine pallina dà un'altra pallina, chi lo alza (il premio), dove si
## raccoglie (la chiamata al premio dentro `If <luce>.State = 2`) e chi accende quella luce. {} se il tavolo non ne ha.
static func _pallina_extra(subs: Dictionary, eventi_per_sub: Dictionary, luci_id: Dictionary) -> Dictionary:
	var contatore := _contatore_altra_pallina(subs)
	if contatore == "":
		return {}
	var premi: Array = []
	var re_alsa := RegEx.create_from_string("(?i)^" + contatore + "\\s*(?:\\([^)]*\\))?\\s*=\\s*" + contatore +
		"\\s*(?:\\([^)]*\\))?\\s*\\+")
	for s in subs:
		for b in _blocchi(subs[s]):
			if re_alsa.search(str(b["testo"]).strip_edges()) != null and not str(s) in premi:
				premi.append(str(s))
	if premi.is_empty():
		return {}
	var out := {"contatore": contatore, "premi": premi, "accesa_da": [], "note": []}
	# dove si raccoglie: la chiamata al premio dentro una condizione su una luce, da un pezzo del nostro tavolo
	for s in subs:
		if out.has("raccolta"):
			break
		for b in _blocchi(subs[s]):
			var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
			if str(ch["nome"]) == "" or not premi.has(str(ch["nome"])):
				continue
			var pila := _condizioni(b["pila"])
			var luce := _luce_della_condizione(pila, luci_id)
			var eventi: Array = eventi_per_sub.get(str(s), [])
			if luce.is_empty() or eventi.is_empty():
				continue
			out["raccolta"] = {"id": str((eventi[0] as Dictionary).get("id", "")),
				"evento": str((eventi[0] as Dictionary).get("evento", "")), "luce": str(luce.get("id", "")),
				"luce_vpx": str(luce.get("vpx", "")), "da": str(s), "premio": str(ch["nome"]),
				"quando": _testo_pila(pila)}
	if not out.has("raccolta"):
		(out["note"] as Array).append("lo script non fa raccogliere la pallina extra da un pezzo del tavolo sotto una luce accesa: non agganciata")
	else:
		var lv := str(out["raccolta"].get("luce_vpx", ""))
		if str(out["raccolta"].get("luce", "")) == "":
			(out["note"] as Array).append("la luce «%s» della pallina extra non è un inserto del nostro tavolo" % lv)
		# chi accende quella luce (e se la pallina extra è agganciabile lì)
		for s in subs:
			for b in _blocchi(subs[s]):
				var m := RegEx.create_from_string("(?i)^" + lv + "\\.(?:state|isdropped)\\s*=\\s*(?:1|2)\\s*$").search(str(b["testo"]).strip_edges())
				if m == null:
					continue
				var pila2 := _condizioni(b["pila"])
				var caso := false
				for c in pila2:
					if str(c.get("tipo", "")) == "case":
						caso = true
				var pezzi: Array = []
				for c in [str(s)] + _chiamanti(str(s), subs, PROFONDITA):
					for e in eventi_per_sub.get(c, []):
						if not _ha_pezzo(pezzi, e):
							pezzi.append({"id": str(e.get("id", "")), "evento": str(e.get("evento", ""))})
				var voce := {"sub": str(s), "caso": caso, "quando": _testo_pila(pila2), "pezzi": pezzi,
					"agganciata": not caso and not pezzi.is_empty()}
				(out["accesa_da"] as Array).append(voce)
		if (out["accesa_da"] as Array).is_empty():
			(out["note"] as Array).append("nessuna Sub accende la luce «%s»: la pallina extra non si accende da sola" % lv)
		for a in (out["accesa_da"] as Array):
			if bool(a["caso"]):
				(out["note"] as Array).append("la luce «%s» si accende in un premio a caso («%s»): non agganciata in automatico" % [lv, str(a["sub"])])
			elif not bool(a["agganciata"]):
				(out["note"] as Array).append("la luce «%s» si accende in «%s», che non è un evento di un pezzo del tavolo: non agganciata" % [lv, str(a["sub"])])
	return out

## R10A (07/12/2026): GLI SCAMBI FRA DUE LUCI e a che evento del tavolo si agganciano. Uno scambio è la sequenza
## `tmp = A.State : A.State = B.State : B.State = tmp` (lo stato di A in una variabile d'appoggio, lo stato di B in A,
## la variabile in B): la luce che si accende in A viene spenta e quella spenta si accende. Si aggancia quando la Sub
## che fa lo scambio — o una Sub che la chiama (qui le due fionde: `LeftSlingShot_Slingshot`, `RightSlingShot_Slingshot`)
## — è l'evento di un PEZZO del tavolo. Niente nomi di tavoli o di pezzi qui dentro (D-029).
## [{luci: [id nostro A, id nostro B], a, b, nome_a, nome_b, sub, da, agganciata, pezzi: [{id, evento, da}], note}]
static func _scambi_del_tavolo(subs: Dictionary, eventi_per_sub: Dictionary, luci_id: Dictionary) -> Array:
	var out: Array = []
	for s in subs:
		var testi: Array = []
		for b in _blocchi(subs[s]):
			testi.append(str(b["testo"]).strip_edges().to_lower())
		for coppia in _scambi_della_sub(testi):
			var na := str(coppia[0])
			var nb := str(coppia[1])
			var ida := str(luci_id.get(na, ""))
			var idb := str(luci_id.get(nb, ""))
			var sc := {"luci": [ida, idb], "a": ida, "b": idb, "nome_a": na, "nome_b": nb, "sub": str(s),
				"da": "", "agganciata": false, "pezzi": [], "note": []}
			if ida == "" or idb == "":
				(sc["note"] as Array).append("una delle due luci dello scambio (%s, %s) non è nel tavolo dell'editor: non agganciato" % [na, nb])
				out.append(sc)
				continue
			var pezzi: Array = []
			for c in [str(s)] + _chiamanti(str(s), subs, PROFONDITA):
				for e in eventi_per_sub.get(c, []):
					if not _ha_pezzo(pezzi, e):
						pezzi.append({"id": str(e.get("id", "")), "evento": str(e.get("evento", "")), "da": c})
			sc["pezzi"] = pezzi
			sc["agganciata"] = not pezzi.is_empty()
			if pezzi.is_empty():
				(sc["note"] as Array).append("la Sub «%s» scambia due luci ma non è un evento di un pezzo del tavolo: non agganciato" % str(s))
			else:
				var da: Array = []
				for p in pezzi:
					if not str(p.get("da", "")) in da:
						da.append(str(p.get("da", "")))
				sc["da"] = ", ".join(da)
			out.append(sc)
	return out

## Le coppie di luci che una Sub scambia, dalla sequenza descritta sopra: [[a, b], …] (nomi minuscoli).
static func _scambi_della_sub(testi: Array) -> Array:
	var out: Array = []
	var re_copia := RegEx.create_from_string("^([a-z_]\\w*)\\.(?:state|visible)\\s*=\\s*([a-z_]\\w*)\\.(?:state|visible)$")
	var re_var := RegEx.create_from_string("^([a-z_]\\w*)\\s*=\\s*([a-z_]\\w*)\\.(?:state|visible)$")
	var re_var_luce := RegEx.create_from_string("^([a-z_]\\w*)\\.(?:state|visible)\\s*=\\s*([a-z_]\\w*)$")
	for i in testi.size():
		var mc := re_copia.search(str(testi[i]))
		if mc == null:
			continue
		var a := mc.get_string(1)
		var b := mc.get_string(2)
		if a == b:
			continue
		var variabile := ""
		for j in range(i - 1, -1, -1):
			var mv := re_var.search(str(testi[j]))
			if mv != null and mv.get_string(2) == a:
				variabile = mv.get_string(1)
				break
		if variabile == "":
			continue
		for j in range(i + 1, testi.size()):
			var ml := re_var_luce.search(str(testi[j]))
			if ml != null and ml.get_string(1) == b and ml.get_string(2) == variabile:
				var gia := false
				for c in out:
					if str(c[0]) == a and str(c[1]) == b:
						gia = true
				if not gia:
					out.append([a, b])
				break
	return out

## Il riassunto delle tre regole per `regole_importate` (poche righe: il dettaglio sta in desc["regole_vpx"]).
static func _riassunto_regole(r: Dictionary) -> Dictionary:
	var out := {}
	var b = r.get("ball_save", {})
	if b is Dictionary and not (b as Dictionary).is_empty():
		var altre: Array = []
		for a in (b.get("altre", []) as Array):
			if a is Dictionary:
				altre.append("%d s da %s" % [int(a.get("secondi", 0)), str(a.get("da", ""))])
		out["ball_save"] = {"secondi": int(b.get("secondi", 0)), "da": str(b.get("da", "")), "altre": altre.size(),
			"altre_nomi": altre}
	var s = r.get("skill_shot", {})
	if s is Dictionary and not (s as Dictionary).is_empty():
		var pezzi: Array = []
		for p in (s.get("pezzi", []) as Array):
			if p is Dictionary:
				pezzi.append("%s/%s" % [str(p.get("id", "")), str(p.get("evento", ""))])
		var luci: Array = []
		for l in (s.get("luci", []) as Array):
			luci.append(str(l))
		out["skill_shot"] = {"valore": int(s.get("valore", 0)), "aumento": int(s.get("aumento", 0)),
			"pezzi": pezzi.size(), "pezzi_nomi": pezzi, "luci": luci.size(), "luci_nomi": luci}
	var e = r.get("extra_ball", {})
	if e is Dictionary and not (e as Dictionary).is_empty():
		var rc = e.get("raccolta", {})
		var acc: Array = []
		for a in (e.get("accesa_da", []) as Array):
			if a is Dictionary:
				acc.append(str(a.get("sub", "")) + (" (a caso)" if bool(a.get("caso", false)) else ""))
		out["extra_ball"] = {"premi": e.get("premi", []),
			"raccolta": "%s/%s" % [str(rc.get("id", "")), str(rc.get("evento", ""))] if rc is Dictionary else "",
			"luce": str(rc.get("luce_vpx", "")) if rc is Dictionary else "",
			"accese_da": acc.size(), "accese_nomi": acc}
	# R10A: gli scambi fra due luci agganciati a un evento del tavolo
	var sc: Array = []
	for x in (r.get("scambi", []) as Array):
		if not x is Dictionary:
			continue
		sc.append("%s/%s da %s%s" % [str(x.get("nome_a", "")), str(x.get("nome_b", "")), str(x.get("da", "")),
			"" if bool(x.get("agganciata", false)) else " (non agganciato)"])
	if not sc.is_empty():
		out["scambi"] = sc
	# R10B: multiball, blocco contato e jackpot (poche righe: il dettaglio sta in desc["regole_vpx"]["multiball"])
	var mb = r.get("multiball", {})
	if mb is Dictionary and not (mb as Dictionary).is_empty():
		out["multiball"] = _riassunto_multiball(mb)
	return out

## La riga del diario per salva-pallina, tiro abilità e pallina extra (dentro RegoleScriptVPX.riassunto: legge il
## RIASSUNTO salvato in `regole_importate.regole`).
static func _riga_regole(r: Dictionary) -> String:
	var parti: Array = []
	var b = r.get("ball_save", {})
	if b is Dictionary and not (b as Dictionary).is_empty():
		var s := "Salva-pallina dallo script: %d s all'inizio pallina" % int(b.get("secondi", 0))
		var nomi: Array = b.get("altre_nomi", [])
		if not nomi.is_empty():
			s += " e altre %d attivazioni (%s)" % [int(b.get("altre", 0)), ", ".join(nomi.slice(0, 4))]
		parti.append(s)
	var k = r.get("skill_shot", {})
	if k is Dictionary and not (k as Dictionary).is_empty():
		var pezzi: Array = k.get("pezzi_nomi", [])
		var s2 := "Tiro abilità dallo script: %d punti (sale di %d) da %s" % [int(k.get("valore", 0)),
			int(k.get("aumento", 0)), ", ".join(pezzi) if not pezzi.is_empty() else "nessun pezzo"]
		var luci: Array = k.get("luci_nomi", [])
		if not luci.is_empty():
			s2 += ", luci %s" % ", ".join(luci.slice(0, 4))
		parti.append(s2)
	var e = r.get("extra_ball", {})
	if e is Dictionary and not (e as Dictionary).is_empty():
		var s3 := "Pallina extra dallo script"
		if str(e.get("raccolta", "")) != "":
			s3 += ": si raccoglie in %s con la luce %s accesa" % [str(e["raccolta"]), str(e.get("luce", ""))]
		var acc: Array = e.get("accese_nomi", [])
		if not acc.is_empty():
			s3 += "; accesa da %s" % ", ".join(acc.slice(0, 4))
		parti.append(s3)
	var sc: Array = r.get("scambi", [])
	if not sc.is_empty():
		parti.append("Scambio di luci dallo script: %s" % "; ".join((sc as Array).slice(0, 4)))
	var mb = r.get("multiball", {})
	if mb is Dictionary and not (mb as Dictionary).is_empty():
		parti.append(_riga_multiball(mb))
	return "; ".join(parti)

# ================================================================ MULTIBALL, BLOCCO E JACKPOT (R10B, 07/12/2026)
## Il MULTIBALL che lo script del tavolo fa partire da un BLOCCO CONTATO (in VPX il blocco è «virtuale»: la pallina esce
## subito e si conta), il JACKPOT che si vince durante il multiball e le luci che li mostrano. Sempre letto DAL CORPO,
## come i pezzi precedenti (D-029: qui non compare nessun nome di tavolo, di pezzo o di Sub):
##  - il FLAG «in multiball» del tavolo si riconosce dai due lati del corpo: si ACCENDE dove si creano le palline e si
##    SPEGNE in una Sub che lo prova (`If bMultiBallMode = True Then bMultiBallMode = False`, la fine multiball quando
##    resta una pallina). Il nostro gioco sa lo stesso stato (`multiball`), quindi la condizione «accendi la luce del
##    blocco solo se NON sei in multiball» diventa una condizione che sappiamo rispettare;
##  - BLOCCO: la Sub che incrementa di 1 un contatore dentro una condizione su una LUCE del nostro tavolo (blocco
##    aperto) e che arriva alla Sub del MULTIBALL (direttamente o con `vpmtimer.addtimer ms, "Sub '"`, ritardo letto).
##    Si salvano anche la soglia che fa partire il multiball (`If contatore = 3 Then`) e le luci del contatore (accese
##    quando il contatore vale k, dal `Select Case contatore` + `Case k`);
##  - MULTIBALL: la Sub che riceve il numero di palline e CREA davvero le palline (`AddMultiball 3` → la routine con un
##    parametro che arriva a `CreateSizedBall…`): numero di palline e ritardo;
##  - JACKPOT: la routine di PREMIO che aggiunge al punteggio una variabile con valore iniziale certo e che ha una
##    routine di INCREMENTO (`J(i) = J(i) + <parametro>`); il valore iniziale, gli incrementi (dove avvengono, con quale
##    luce), i pezzi che lo PREMIANO (chiamata al premio dentro `If <luce>.State = 2`: la luce si spegne e si prendono i
##    punti), le luci accese all'inizio del multiball, il SUPER jackpot (un premio che vale `<jackpot> * 4` e le cui luci
##    si accendono quando le luci del jackpot sono tutte spente) e le luci da spegnere alla fine del multiball;
##  - ciò che non si aggancia (le luci dei casi delle battaglie, le condizioni con variabili che il nostro gioco non ha)
##    finisce in `non_agganciati` e il gioco lo stampa: mai inventato.
static func _multiball_del_tavolo(subs: Dictionary, firme: Dictionary, routine: Dictionary, valori: Dictionary,
		eventi_per_sub: Dictionary, luci_id: Dictionary, skill_da := "") -> Dictionary:
	var crea := _subs_che_creano(subs)
	var routine_crea := {}
	for s in subs:
		if (firme.get(str(s), []) as Array).size() == 1 and bool(crea.get(str(s), false)):
			routine_crea[str(s)] = str((firme[str(s)] as Array)[0])
	if routine_crea.is_empty():
		return {}
	# ---- 1) gli AVVII del multiball: una Sub che chiama la routine di creazione con un numero fisso di palline
	var avvii: Array = []
	for s in subs:
		for b in _blocchi(subs[s]):
			var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
			if not routine_crea.has(str(ch["nome"])):
				continue
			var args: Array = ch.get("args", [])
			if args.is_empty():
				continue
			var v := _valore(str(args[0]), {}, valori)
			if not bool(v["ok"]) or int(v["valore"]) <= 0:
				continue
			var gia := false
			for a in avvii:
				if str(a["sub"]) == str(s):
					gia = true
					break
			if not gia:
				avvii.append({"sub": str(s), "palline": int(v["valore"])})
	if avvii.is_empty():
		return {}
	var flag := _flag_multiball(subs)
	var tilt := _flag_tilt(subs)
	# ---- 2) il BLOCCO: contatore +1 dentro la condizione su una luce, e da lì si arriva all'avvio del multiball
	var re_inc := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*(?:\\([^)]*\\))?\\s*=\\s*\\1\\s*(?:\\([^)]*\\))?\\s*\\+\\s*1\\s*$")
	var blocco := {}
	var avvio_scelto := {}
	for s in subs:
		if not blocco.is_empty():
			break
		for b in _blocchi(subs[s]):
			var m := re_inc.search(str(b["testo"]).strip_edges())
			if m == null:
				continue
			var pila := _condizioni(b["pila"])
			var luce := _luce_della_condizione(pila, luci_id)
			if luce.is_empty():
				continue
			var cnt := str(m.get_string(1)).to_lower()
			var arrivo := _arriva_all_avvio(str(s), avvii, subs)
			if arrivo.is_empty():
				continue
			blocco = _blocco_del_tavolo(str(s), cnt, luce, arrivo, subs, luci_id, tilt, eventi_per_sub)
			avvio_scelto = arrivo
			break
	if blocco.is_empty():
		# nessun blocco contato: si prende l'avvio con PIÙ palline (le chiamate da 1 pallina sono i salva-pallina della
		# drain, non il multiball). Se non si può decidere, resta dichiarato
		avvio_scelto = avvii[0]
		for a in avvii:
			if int(a["palline"]) > int(avvio_scelto["palline"]):
				avvio_scelto = a
		blocco = {}
	var out := {"flag": flag, "avvio": {"sub": str(avvio_scelto["sub"]), "palline": int(avvio_scelto["palline"]),
		"ritardo_ms": int(avvio_scelto.get("ritardo", 0))}}
	if not blocco.is_empty():
		out["blocco"] = blocco
	out["jackpot"] = _jackpot_del_tavolo(subs, firme, routine, valori, eventi_per_sub, luci_id, str(avvio_scelto["sub"]),
		flag, tilt, skill_da)
	return out

## Le Sub che CREANO una pallina, anche per intermedio (`AddMultiball 3` chiama il timer che chiama `CreateNewBall`).
## Un timer si conta come chiamata: `<oggetto>.Enabled = True` (o `.TimerEnabled = 1`) fa partire `<oggetto>_timer`.
static func _subs_che_creano(subs: Dictionary) -> Dictionary:
	var out := {}
	var re_crea := RegEx.create_from_string("(?i)create(?:sized)?ball")
	for s in subs:
		for r in subs[s]:
			if re_crea.search(str(r)) != null:
				out[str(s)] = true
				break
	# chiusura transitiva: chi chiama una Sub che crea, crea
	var cambiato := true
	var giri := 0
	while cambiato and giri < 6:
		cambiato = false
		giri += 1
		for s in subs:
			if bool(out.get(str(s), false)):
				continue
			for b in _blocchi(subs[s]):
				var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
				var nc := str(ch["nome"])
				if nc != "" and bool(out.get(nc, false)):
					out[str(s)] = true
					cambiato = true
					break
				# il timer acceso dallo script: `<oggetto>.Enabled = True` → `<oggetto>_timer`
				var mt := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.(?:enabled|timerenabled)\\s*=\\s*(?:true|1)\\s*$").search(str(b["testo"]).strip_edges())
				if mt != null and bool(out.get(str(mt.get_string(1)).to_lower() + "_timer", false)):
					out[str(s)] = true
					cambiato = true
					break
	return out

## Il FLAG «in multiball» del tavolo, dal corpo: una variabile booleana che si SPEGNE dentro una Sub che la prova
## (`If bMultiBallMode = True Then … bMultiBallMode = False`) e si ACCENDE dove si creano le palline. "" se non c'è.
static func _flag_multiball(subs: Dictionary) -> String:
	var crea := _subs_che_creano(subs)
	var punti := {}
	var re := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*(true|false|1|0)\\s*$")
	for s in subs:
		for b in _blocchi(subs[s]):
			var m := re.search(str(b["testo"]).strip_edges())
			if m == null:
				continue
			var n := str(m.get_string(1)).to_lower()
			if not punti.has(n):
				punti[n] = {"acceso": 0, "spento_provato": 0, "visto": 0}
			var v := str(m.get_string(2)).to_lower()
			punti[n]["visto"] = int(punti[n]["visto"]) + 1
			if v == "true" or v == "1":
				if bool(crea.get(str(s), false)):
					punti[n]["acceso"] = int(punti[n]["acceso"]) + 1
			else:
				var prova := false
				for c in (b["pila"] as Array):
					if str(c.get("tipo", "")) != "if":
						continue
					if RegEx.create_from_string("(?i)\\b" + n + "\\b\\s*(?:\\([^)]*\\))?\\s*=\\s*(?:true|1)\\b").search(str(c.get("testo", ""))) != null:
						prova = true
				if prova:
					punti[n]["spento_provato"] = int(punti[n]["spento_provato"]) + 1
	var migliore := ""
	var meglio := 0
	for n in punti:
		var p: Dictionary = punti[n]
		if int(p["acceso"]) <= 0 or int(p["spento_provato"]) <= 0:
			continue
		var q := int(p["acceso"]) * 4 + int(p["spento_provato"]) * 4 - int(p["visto"])
		if q > meglio:
			meglio = q
			migliore = str(n)
	return migliore

## Il FLAG del TILT del tavolo, dal corpo: la variabile booleana che si accende nell'unico punto che SPEGNE il tavolo
## (`DisableTable`) e che le Sub degli eventi provano in testa (`If Tilted Then Exit Sub`). "" se non si trova.
static func _flag_tilt(subs: Dictionary) -> String:
	var re := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*(true|1)\\s*$")
	var re_off := RegEx.create_from_string("(?i)disabletable\\b")
	var punti := {}
	for s in subs:
		var off := false
		for r in subs[s]:
			if re_off.search(str(r)) != null:
				off = true
		for b in _blocchi(subs[s]):
			var m := re.search(str(b["testo"]).strip_edges())
			if m == null:
				continue
			var n := str(m.get_string(1)).to_lower()
			if not punti.has(n):
				punti[n] = 0
			if off:
				punti[n] = int(punti[n]) + 5
	# quante Sub provano la variabile in una condizione (guardia `If <flag> Then Exit Sub`)
	for n in punti.keys():
		var q := 0
		var re_n := RegEx.create_from_string("(?i)\\b" + str(n) + "\\b")
		for s in subs:
			for b in _blocchi(subs[s]):
				for c in (b["pila"] as Array):
					if str(c.get("tipo", "")) == "if" and re_n.search(str(c.get("testo", ""))) != null:
						q += 1
						break
		punti[n] = int(punti[n]) + q
	var migliore := ""
	var meglio := 1
	for n in punti:
		if int(punti[n]) > meglio:
			meglio = int(punti[n])
			migliore = str(n)
	return migliore

## Questo punto dello script è protetto dal tilt? (`If Tilted Then Exit Sub` sulla Sub, oppure la chiamata dentro
## `If NOT Tilted Then` / `If (Tilted = False) Then`). Senza un flag del tilt riconosciuto vale false.
static func _guarda_tilt(subs: Dictionary, nome_sub: String, pila: Array, flag: String) -> bool:
	if flag == "":
		return false
	var re_f := RegEx.create_from_string("(?i)\\b" + flag + "\\b")
	# `NOT Tilted` (con o senza parentesi) e `Tilted = False`
	var re_no := RegEx.create_from_string("(?i)\\bnot\\s*\\(?\\s*" + flag + "\\s*\\)?\\b")
	var re_false := RegEx.create_from_string("(?i)\\b" + flag + "\\s*=\\s*(?:false|0)\\b")
	for c in pila:
		if str(c.get("tipo", "")) not in ["if", "else"]:
			continue
		var t := str(c.get("testo", ""))
		if re_f.search(t) == null:
			continue
		if re_no.search(t) != null or re_false.search(t) != null:
			return true
	# la Sub esce subito se il tilt è acceso (`If Tilted Then Exit Sub`)
	for b in _blocchi(subs.get(nome_sub, [])):
		if not str(b["testo"]).strip_edges().to_lower().begins_with("exit"):
			continue
		for c in (b["pila"] as Array):
			if str(c.get("tipo", "")) == "if" and re_f.search(str(c.get("testo", ""))) != null:
				var t2 := str(c.get("testo", ""))
				if re_no.search(t2) == null and re_false.search(t2) == null:
					return true
	return false

## Le chiamate con RITARDO (`vpmtimer.addtimer 2000, "Sub '"`): [{sub, ms}] — il nome della Sub sta nella stringa.
static func _chiamate_con_ritardo(corpo: Array) -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("(?i)addtimer\\s+(\\d+)\\s*,\\s*\"\\s*([a-z_]\\w*)")
	for b in _blocchi(corpo):
		var m := re.search(str(b["testo"]))
		if m != null:
			var voce := {"sub": str(m.get_string(2)).to_lower(), "ms": int(m.get_string(1))}
			var gia := false
			for o in out:
				if str(o["sub"]) == str(voce["sub"]) and int(o["ms"]) == int(voce["ms"]):
					gia = true
					break
			if not gia:
				out.append(voce)
	return out

## La Sub `nome` arriva a uno degli AVVII del multiball? Direttamente o con un ritardo (`addtimer ms, "Sub '"`).
## {"sub", "palline", "ritardo"} oppure {}.
static func _arriva_all_avvio(nome: String, avvii: Array, subs: Dictionary) -> Dictionary:
	for a in avvii:
		if str(a["sub"]) == nome:
			return {"sub": nome, "palline": int(a["palline"]), "ritardo": 0}
	var corpo: Array = subs.get(nome, [])
	for b in _blocchi(corpo):
		var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
		for a in avvii:
			if str(ch["nome"]) == str(a["sub"]):
				return {"sub": str(a["sub"]), "palline": int(a["palline"]), "ritardo": 0}
	for r in _chiamate_con_ritardo(corpo):
		for a in avvii:
			if str(r["sub"]) == str(a["sub"]):
				return {"sub": str(a["sub"]), "palline": int(a["palline"]), "ritardo": int(r["ms"])}
	return {}

## Il BLOCCO letto: contatore, soglia, luci del contatore, ritardo, palline, pezzo/evento e se il tilt lo annulla.
static func _blocco_del_tavolo(nome_sub: String, contatore: String, luce: Dictionary, arrivo: Dictionary,
		subs: Dictionary, luci_id: Dictionary, flag_tilt: String, eventi_per_sub: Dictionary) -> Dictionary:
	var bl := _blocchi(subs[nome_sub])
	# la soglia: il confronto sul contatore, nella condizione di un If dello stesso Sub
	# (`If BallsInLock(CurrentPlayer) = 3 Then 'start multiball`: la condizione sta nella pila, non in un'istruzione)
	var soglia := 0
	var re_soglia := RegEx.create_from_string("(?i)^" + contatore + "\\s*(?:\\([^)]*\\))?\\s*=\\s*(\\d+)\\s*$")
	for b in bl:
		if soglia > 0:
			break
		for c in (b["pila"] as Array):
			if str(c.get("tipo", "")) != "if":
				continue                       # i «Case k» sono le luci del contatore, non la soglia
			var mc0 := re_soglia.search(str(c.get("testo", "")).strip_edges())
			if mc0 != null:
				soglia = int(mc0.get_string(1))
				break
	for b in bl:
		if soglia > 0:
			break
		var m := re_soglia.search(str(b["testo"]).strip_edges())
		if m != null:
			soglia = int(m.get_string(1))
			break
	# le luci del contatore: accese quando il contatore vale k (`Case k:` del `Select Case contatore`)
	var luci_cont: Array = []
	var senza_caso := false
	var re_scrive := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.(?:state|isdropped)\\s*=\\s*(?:1|2|true)\\s*$")
	for b in bl:
		var m2 := re_scrive.search(str(b["testo"]).strip_edges())
		if m2 == null:
			continue
		var nl := str(m2.get_string(1)).to_lower()
		if nl == str(luce.get("vpx", "")):
			continue
		var k := 0
		for c in _condizioni(b["pila"]):
			if str(c.get("tipo", "")) != "case":
				continue
			var mc := re_soglia.search(str(c.get("testo", "")).strip_edges())
			if mc != null:
				k = int(mc.get_string(1))
		if k == 0:
			k = luci_cont.size() + 1
			senza_caso = true
		var gia := false
		for x in luci_cont:
			if str(x["luce_vpx"]) == nl:
				gia = true
		if not gia:
			luci_cont.append({"valore": k, "luce": str(luci_id.get(nl, "")), "luce_vpx": nl})
	var pezzi: Array = []
	for e in eventi_per_sub.get(nome_sub, []):
		pezzi.append({"id": str(e.get("id", "")), "evento": str(e.get("evento", ""))})
	var out := {"sub": nome_sub, "contatore": contatore, "soglia": soglia, "luci_contatore": luci_cont,
		"luce": str(luce.get("id", "")), "luce_vpx": str(luce.get("vpx", "")), "ritardo_ms": int(arrivo.get("ritardo", 0)),
		"multiball_sub": str(arrivo.get("sub", "")), "palline": int(arrivo.get("palline", 0)), "pezzi": pezzi,
		"tilt": _guarda_tilt(subs, nome_sub, [], flag_tilt), "note": []}
	if pezzi.is_empty():
		(out["note"] as Array).append("la Sub del blocco «%s» non è l'evento di un pezzo del nostro tavolo: il blocco non si aggancia" % nome_sub)
	if soglia <= 0:
		(out["note"] as Array).append("la soglia del blocco non è scritta nello script: il multiball non parte da solo")
	if senza_caso:
		(out["note"] as Array).append("le luci del contatore non sono dentro un «Case»: prese in ordine di scrittura")
	if int(arrivo.get("ritardo", 0)) > 0:
		(out["note"] as Array).append("il multiball parte %d ms dopo l'ultimo blocco" % int(arrivo.get("ritardo", 0)))
	return out

## La routine di INCREMENTO di un premio: una Sub con UN parametro che somma il parametro a una variabile
## (`J(i) = J(i) + punti`). nome (minuscolo) → {"variabile", "param"}.
static func _routine_incremento_premio(subs: Dictionary, firme: Dictionary) -> Dictionary:
	var out := {}
	for s in subs:
		var par: Array = firme.get(str(s), [])
		if par.size() != 1:
			continue
		var p := str(par[0]).to_lower()
		for b in _blocchi(subs[s]):
			var m := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*(?:\\([^)]*\\))?\\s*=\\s*\\1\\s*(?:\\([^)]*\\))?\\s*\\+\\s*" + p + "\\s*$").search(str(b["testo"]).strip_edges())
			if m != null:
				out[str(s)] = {"variabile": str(m.get_string(1)).to_lower(), "param": str(par[0])}
				break
	return out

## Le Sub di PREMIO: nessun parametro e una chiamata a una routine di punteggio con una VARIABILE che ha un valore
## iniziale certo (`AwardJackpot: … AddScore Jackpot(CurrentPlayer)`). [{sub, variabile, valore}].
static func _premi_variabili(subs: Dictionary, firme: Dictionary, routine: Dictionary, valori: Dictionary) -> Array:
	var out: Array = []
	for s in subs:
		if not (firme.get(str(s), []) as Array).is_empty():
			continue
		var fatto := false
		for b in _blocchi(subs[s]):
			if fatto:
				break
			var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
			if str(ch["nome"]) == "" or not routine.has(str(ch["nome"])):
				continue
			var args: Array = ch.get("args", [])
			if args.is_empty():
				continue
			var v := _valore(str(args[0]), {}, valori)
			if bool(v["ok"]) and str(v["variabile"]) != "":
				out.append({"sub": str(s), "variabile": str(v["variabile"]).to_lower(), "valore": int(v["valore"])})
				fatto = true
	return out

## Le luci che una condizione vuole TUTTE SPENTE (`If l24.State + l25.State + … = 0`): {"luci": [...], "n": quante}.
static func _luci_condizione_zero(testo: String) -> Dictionary:
	var t := testo.strip_edges()
	var vuoto := {"luci": [], "n": 0}
	if t == "" or t.contains("<") or t.contains(">"):
		return vuoto
	var re_stato := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.(?:state|isdropped)$")
	var eq := t.rfind("=")
	if eq <= 0:
		return vuoto
	var des := t.substr(eq + 1).strip_edges()
	if not des.is_valid_int() or int(des) != 0:
		return vuoto
	var luci: Array = []
	for p0 in str(t.substr(0, eq)).split("+"):
		var m := re_stato.search(str(p0).strip_edges())
		if m == null:
			return vuoto
		luci.append(str(m.get_string(1)).to_lower())
	return {"luci": luci, "n": luci.size()} if not luci.is_empty() else vuoto

## Il JACKPOT del tavolo ({} se non ce n'è): valore iniziale, incrementi, premi, luci del multiball, super jackpot e
## luci da spegnere alla fine. `avvio` = la Sub che fa partire il multiball (lì si accendono le luci del jackpot).
static func _jackpot_del_tavolo(subs: Dictionary, firme: Dictionary, routine: Dictionary, valori: Dictionary,
		eventi_per_sub: Dictionary, luci_id: Dictionary, avvio: String, flag_mb: String, flag_tilt: String,
		skill_da: String) -> Dictionary:
	var inc := _routine_incremento_premio(subs, firme)
	if inc.is_empty():
		return {}
	var premi := _premi_variabili(subs, firme, routine, valori)
	if premi.is_empty():
		return {}
	# il jackpot è il premio la cui variabile ha una routine di incremento (e non è il premio che sale del tiro abilità)
	var scelto := {}
	for p in premi:
		if str(p["sub"]) == skill_da:
			continue
		for r in inc:
			if str(inc[r]["variabile"]) == str(p["variabile"]):
				scelto = p
				break
		if not scelto.is_empty():
			break
	if scelto.is_empty():
		return {}
	var jv := str(scelto["variabile"])
	var inc_nome := ""
	for r in inc:
		if str(inc[r]["variabile"]) == jv:
			inc_nome = str(r)
			break
	var out := {"variabile": str(scelto["variabile"]), "valore": int(scelto["valore"]), "premio_sub": str(scelto["sub"]),
		"incremento_sub": inc_nome, "incrementi": [], "premi": [], "luci_multiball": [], "super": {},
		"non_agganciati": [], "note": []}
	# ---- gli INCREMENTI: le chiamate alla routine di incremento con un numero fisso. `pos` = posizione dell'istruzione
	# nella Sub: serve a rifare gli effetti NELL'ORDINE DELLO SCRIPT (nel pilota il super premio viene prima dell'incremento)
	for s in subs:
		var bl_i: Array = _blocchi(subs[s])
		for i_b in bl_i.size():
			var b: Dictionary = bl_i[i_b]
			var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
			if str(ch["nome"]) != inc_nome:
				continue
			var args: Array = ch.get("args", [])
			var v := _valore(str(args[0]) if not args.is_empty() else "", {}, valori)
			var pila := _condizioni(b["pila"])
			var luce := _luce_della_condizione(pila, luci_id)
			var voce := {"quanto": int(v["valore"]), "certo": bool(v["ok"]), "da": str(s),
				"quando": _testo_pila(pila), "tilt": _guarda_tilt(subs, str(s), pila, flag_tilt), "pezzi": []}
			if not bool(v["ok"]):
				voce["variabile"] = str(v["variabile"])
			if not luce.is_empty():
				voce["luce"] = str(luce.get("id", ""))
				voce["luce_vpx"] = str(luce.get("vpx", ""))
			for e in eventi_per_sub.get(str(s), []):
				voce["pezzi"].append({"id": str(e.get("id", "")), "evento": str(e.get("evento", ""))})
			voce["pos"] = i_b
			(out["incrementi"] as Array).append(voce)
	# ---- i PREMI: le chiamate alla routine di premio da un pezzo, sotto una luce lampeggiante
	for s in subs:
		var bl_p: Array = _blocchi(subs[s])
		for i_p in bl_p.size():
			var b: Dictionary = bl_p[i_p]
			var ch2 := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
			if str(ch2["nome"]) != str(scelto["sub"]):
				continue
			var pila2 := _condizioni(b["pila"])
			var luce2 := _luce_della_condizione(pila2, luci_id)
			var testo2 := _testo_pila(pila2)
			var voce2 := {"da": str(s), "quando": testo2, "tilt": _guarda_tilt(subs, str(s), pila2, flag_tilt), "pezzi": []}
			if not luce2.is_empty():
				voce2["luce"] = str(luce2.get("id", ""))
				voce2["luce_vpx"] = str(luce2.get("vpx", ""))
				voce2["lampeggia"] = RegEx.create_from_string("(?i)" + str(luce2.get("vpx", "")) + "\\.(?:state|isdropped)\\s*=\\s*2\\b").search(testo2.to_lower()) != null
			var pezzi2: Array = eventi_per_sub.get(str(s), [])
			if pezzi2.is_empty() or luce2.is_empty():
				(out["non_agganciati"] as Array).append({"da": str(s), "premio": str(scelto["sub"]),
					"perche": "il premio non parte da un pezzo del nostro tavolo sotto una luce accesa" if pezzi2.is_empty() else "il premio non ha una luce di condizione leggibile"})
				continue
			for e2 in pezzi2:
				voce2["pezzi"].append({"id": str(e2.get("id", "")), "evento": str(e2.get("evento", ""))})
			voce2["pos"] = i_p
			(out["premi"] as Array).append(voce2)
	# ---- le LUCI accese all'inizio del multiball (la Sub dell'avvio e quelle che chiama), fuori dai casi delle battaglie
	var accese := _luci_del_multiball(subs, avvio, flag_mb, luci_id)
	out["luci_multiball"] = accese["luci"]
	out["luci_battaglia"] = accese["luci_battaglia"]
	if not (accese["fuori_caso"] as Array).is_empty():
		(out["non_agganciati"] as Array).append({"da": avvio, "perche": "le luci dei casi %s (battaglie/modalità) non si accendono qui: modalità fuori da questo pezzo" % ", ".join(accese["fuori_caso"])})
	# un premio la cui luce si accende SOLO nei casi delle battaglie: si dichiara (nel nostro gioco quella luce non si
	# accende, quindi il premio non si prenderebbe: meglio dirlo che darlo per agganciato)
	for pr in (out["premi"] as Array):
		if str(pr.get("luce", "")) != "" and str(pr["luce"]) in (accese["luci_battaglia"] as Array):
			pr["solo_battaglia"] = true
	# ---- il SUPER JACKPOT: un premio che vale `<jackpot> * n`
	var sup := _super_jackpot(subs, firme, routine, eventi_per_sub, luci_id, jv, flag_tilt)
	if not sup.is_empty():
		out["super"] = sup
	# ---- la FINE del multiball: chi spegne le luci del jackpot
	var da_spegnere: Array = []
	for l in (out["luci_multiball"] as Array):
		if not str(l) in da_spegnere:
			da_spegnere.append(str(l))
	for l in ((out.get("super", {}) as Dictionary).get("luci", []) as Array):
		if not str(l) in da_spegnere:
			da_spegnere.append(str(l))
	var fine := _routine_spegne(subs, out["luci_multiball"], luci_id)
	if not fine.is_empty():
		var tutte: Array = (fine["luci"] as Array).duplicate()
		for l in da_spegnere:
			if not str(l) in tutte:
				tutte.append(str(l))
		out["fine"] = {"da": str(fine["sub"]), "luci": tutte}
	elif not da_spegnere.is_empty():
		out["fine"] = {"da": "", "luci": da_spegnere}
		(out["note"] as Array).append("lo script non ha una Sub che spegne tutte le luci del jackpot: alla fine del multiball le spegne il nostro gioco")
	if int(scelto["valore"]) <= 0:
		(out["note"] as Array).append("valore iniziale del jackpot non certo: resta il nostro")
	return out

## Le luci che la Sub dell'avvio del multiball (e quelle che chiama) accende (`= 2|1`), divise fra quelle che valgono in
## multiball e quelle dentro un `Case` delle battaglie/modalità (che il nostro gioco non aggancia, dichiarate a parte).
static func _luci_del_multiball(subs: Dictionary, avvio: String, flag_mb: String, luci_id: Dictionary) -> Dictionary:
	var out := {"luci": [], "fuori_caso": [], "luci_battaglia": []}
	if not subs.has(avvio):
		return out
	var nomi: Array = [avvio] + _chiamate_da(avvio, subs, 2)
	var re := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.(?:state|isdropped)\\s*=\\s*([12]|true)\\s*$")
	for n in nomi:
		for b in _blocchi(subs.get(str(n), [])):
			var m := re.search(str(b["testo"]).strip_edges())
			if m == null:
				continue
			var nl := str(m.get_string(1)).to_lower()
			var id := str(luci_id.get(nl, ""))
			if id == "":
				continue
			# dentro un Case? vale solo se la condizione del caso parla del flag «in multiball»
			var caso := ""
			for c in (b["pila"] as Array):
				if str(c.get("tipo", "")) == "case":
					caso = str(c.get("testo", ""))
			if caso != "":
				var ok := flag_mb != "" and _pila_ha_flag(b["pila"], flag_mb)
				if not ok:
					var num := str(caso).substr(str(caso).rfind("=") + 1).strip_edges()
					if not num in (out["fuori_caso"] as Array):
						(out["fuori_caso"] as Array).append(num)
					if not id in (out["luci_battaglia"] as Array):
						(out["luci_battaglia"] as Array).append(id)
					continue
			if not id in (out["luci"] as Array):
				(out["luci"] as Array).append(id)
	# una luce accesa SIA in multiball SIA nei casi delle battaglie non è «solo battaglia»
	for l in (out["luci"] as Array):
		(out["luci_battaglia"] as Array).erase(str(l))
	return out

## Il SUPER JACKPOT: una Sub senza parametri che calcola `<jackpot> * n` e lo PREMIA, più le luci che si accendono
## quando le luci del jackpot sono tutte spente. {} se il tavolo non ne ha.
static func _super_jackpot(subs: Dictionary, firme: Dictionary, routine: Dictionary, eventi_per_sub: Dictionary,
		luci_id: Dictionary, jackpot: String, flag_tilt: String) -> Dictionary:
	var super_sub := ""
	var fattore := 0
	var re := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*(?:\\([^)]*\\))?\\s*=\\s*" + jackpot +
		"\\s*(?:\\([^)]*\\))?\\s*\\*\\s*(\\d+)\\s*$")
	for s in subs:
		if not (firme.get(str(s), []) as Array).is_empty():
			continue
		for b in _blocchi(subs[s]):
			var m := re.search(str(b["testo"]).strip_edges())
			if m == null:
				continue
			var var_sup := str(m.get_string(1)).to_lower()
			for b2 in _blocchi(subs[s]):
				var ch := SuoniScriptVPX._chiamata_sub(str(b2["testo"]))
				if str(ch["nome"]) == "" or not routine.has(str(ch["nome"])):
					continue
				var args: Array = ch.get("args", [])
				if not args.is_empty() and str(args[0]).to_lower().begins_with(var_sup):
					super_sub = str(s)
					fattore = int(m.get_string(2))
					break
			if super_sub != "":
				break
		if super_sub != "":
			break
	if super_sub == "" or fattore <= 0:
		return {}
	# le luci del super: la firma è la condizione «tutte le luci del jackpot spente» (`l24.State + … + l32.State = 0`) con
	# delle luci accese dentro (lampeggianti): si cerca in tutto lo script, chi la scrive è la routine del super jackpot
	var luci: Array = []
	# R13F2: la CONDIZIONE del super jackpot («somma degli stati di tutte le luci del jackpot = 0», cioè tutti i jackpot
	# presi) si salva con le NOSTRE luci: il gioco la valuta sulle sue, non la sostituisce con una costante.
	var cond_nomi: Array = []
	var cond_quante := 0
	var re_scrive := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.(?:state|isdropped)\\s*=\\s*(?:2|true)\\s*$")
	for n in subs:
		for b in _blocchi(subs[n]):
			var m2 := re_scrive.search(str(b["testo"]).strip_edges())
			if m2 == null:
				continue
			var spento := false
			for c in _condizioni(b["pila"]):
				var zero := _luci_condizione_zero(str(c.get("testo", "")))
				if not (zero["luci"] as Array).is_empty():
					spento = true
					if cond_nomi.is_empty():
						cond_nomi = zero["luci"]
						cond_quante = int(zero["n"])
			if not spento:
				continue
			var id := str(luci_id.get(str(m2.get_string(1)).to_lower(), ""))
			if id != "" and not id in luci:
				luci.append(id)
	# i pezzi che danno il super jackpot (la chiamata dentro una luce accesa)
	var premi: Array = []
	for s in subs:
		var bl_s: Array = _blocchi(subs[s])
		for i_s in bl_s.size():
			var b: Dictionary = bl_s[i_s]
			var ch2 := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
			if str(ch2["nome"]) != super_sub:
				continue
			var pila2 := _condizioni(b["pila"])
			var luce2 := _luce_della_condizione(pila2, luci_id)
			var pezzi: Array = eventi_per_sub.get(str(s), [])
			if pezzi.is_empty() or luce2.is_empty():
				continue
			var voce := {"da": str(s), "luce": str(luce2.get("id", "")), "luce_vpx": str(luce2.get("vpx", "")),
				"quando": _testo_pila(pila2), "tilt": _guarda_tilt(subs, str(s), pila2, flag_tilt), "pezzi": []}
			for e in pezzi:
				voce["pezzi"].append({"id": str(e.get("id", "")), "evento": str(e.get("evento", ""))})
			voce["pos"] = i_s
			premi.append(voce)
	var out := {"sub": super_sub, "fattore": fattore, "luci": luci, "premi": premi}
	if not cond_nomi.is_empty():
		var cond_luci: Array = []
		for cn in cond_nomi:
			var idc := str(luci_id.get(str(cn), ""))
			if idc != "" and not idc in cond_luci:
				cond_luci.append(idc)
		out["cond"] = {"luci": cond_luci, "somma": 0, "attese": cond_quante}
		if cond_luci.size() < cond_quante:
			out["note"] = ["delle %d luci della condizione del super jackpot il nostro tavolo ne ha %d: il super jackpot non si accende (non si inventa)" % [cond_quante, cond_luci.size()]]
	if luci.is_empty():
		out["note"] = ["le luci del super jackpot non si riconoscono (la condizione non è «tutte le luci del jackpot spente»)"]
	return out

## La Sub che SPEGNE le luci del jackpot (tutte a 0): {"sub": nome, "luci": [id nostre]}, {} se non c'è.
static func _routine_spegne(subs: Dictionary, luci: Array, luci_id: Dictionary) -> Dictionary:
	if luci.is_empty():
		return {}
	var nomi := {}
	for n in luci_id:
		if str(luci_id[n]) in luci:
			nomi[str(n)] = true
	var re := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.(?:state|isdropped)\\s*=\\s*(?:0|false)\\s*$")
	var migliore := ""
	var meglio := 0
	var trovate: Array = []
	var meno := 999999
	for s in subs:
		var q := 0
		var tot := 0
		var sue: Array = []
		for b in _blocchi(subs[s]):
			var m := re.search(str(b["testo"]).strip_edges())
			if m == null:
				continue
			var id := str(luci_id.get(str(m.get_string(1)).to_lower(), ""))
			if id == "":
				continue
			tot += 1
			if not id in sue:
				sue.append(id)
				if id in luci:
					q += 1
		# vince chi spegne PIÙ luci del jackpot; a pari merito chi ne spegne meno in tutto (la routine più specifica:
		# non «azzera tutte le luci della pallina», che le contiene tutte)
		if q > meglio or (q == meglio and q > 0 and tot < meno):
			meglio = q
			migliore = str(s)
			trovate = sue
			meno = tot
	if meglio < 2:
		return {}
	return {"sub": migliore, "luci": trovate}

## Il riassunto del multiball per `regole_importate.regole`.
static func _riassunto_multiball(mb: Dictionary) -> Dictionary:
	var out := {"avvio": str((mb.get("avvio", {}) as Dictionary).get("sub", "")),
		"palline": int((mb.get("avvio", {}) as Dictionary).get("palline", 0)),
		"ritardo_ms": int((mb.get("avvio", {}) as Dictionary).get("ritardo_ms", 0)), "flag": str(mb.get("flag", ""))}
	var b = mb.get("blocco", {})
	if b is Dictionary and not (b as Dictionary).is_empty():
		var lc: Array = []
		for x in (b.get("luci_contatore", []) as Array):
			lc.append("%s=%s" % [int(x.get("valore", 0)), str(x.get("luce_vpx", ""))])
		out["blocco"] = {"sub": str(b.get("sub", "")), "contatore": str(b.get("contatore", "")),
			"soglia": int(b.get("soglia", 0)), "luce": str(b.get("luce_vpx", "")),
			"pezzi": (b.get("pezzi", []) as Array).size(), "luci_contatore": ", ".join(lc)}
	var j = mb.get("jackpot", {})
	if j is Dictionary and not (j as Dictionary).is_empty():
		var premi: Array = []
		for p in (j.get("premi", []) as Array):
			for e in (p.get("pezzi", []) as Array):
				premi.append("%s/%s" % [str(e.get("id", "")), str(e.get("evento", ""))])
		out["jackpot"] = {"valore": int(j.get("valore", 0)), "variabile": str(j.get("variabile", "")),
			"incrementi": (j.get("incrementi", []) as Array).size(), "premi": premi,
			"luci": (j.get("luci_multiball", []) as Array).size(),
			"luci_multiball": j.get("luci_multiball", []), "luci_battaglia": j.get("luci_battaglia", []),
			"fine": (j.get("fine", {}) as Dictionary).get("luci", []),
			"super": int((j.get("super", {}) as Dictionary).get("fattore", 0)),
			"super_luci": (j.get("super", {}) as Dictionary).get("luci", []) if j.get("super") is Dictionary else [],
			"non_agganciati": (j.get("non_agganciati", []) as Array).size()}
	return out

## La riga del diario per il multiball/blocco/jackpot (riceve il RIASSUNTO di `_riassunto_multiball`).
static func _riga_multiball(mb: Dictionary) -> String:
	var r := mb
	var s := "Multiball dallo script: %d palline" % int(r.get("palline", 0))
	if int(r.get("ritardo_ms", 0)) > 0:
		s += " con %d ms di ritardo" % int(r.get("ritardo_ms", 0))
	if str(r.get("flag", "")) != "":
		s += " (flag «in multiball» %s)" % str(r["flag"])
	var b = r.get("blocco", {})
	if b is Dictionary and not (b as Dictionary).is_empty():
		s += "; blocco contato in «%s» (contatore %s, soglia %d" % [str(b.get("sub", "")), str(b.get("contatore", "")), int(b.get("soglia", 0))]
		if str(b.get("luce", "")) != "":
			s += ", luce %s" % str(b["luce"])
		if str(b.get("luci_contatore", "")) != "":
			s += ", luci del contatore %s" % str(b["luci_contatore"])
		s += ")"
	var j = r.get("jackpot", {})
	if j is Dictionary and not (j as Dictionary).is_empty():
		s += "; jackpot %d da %s" % [int(j.get("valore", 0)), str(j.get("variabile", ""))]
		if int(j.get("incrementi", 0)) > 0:
			s += " con %d incrementi" % int(j.get("incrementi", 0))
		if not (j.get("premi", []) as Array).is_empty():
			s += ", premi da %s" % ", ".join((j.get("premi", []) as Array).slice(0, 4))
		if int(j.get("super", 0)) > 0:
			s += "; super jackpot ×%d su %s" % [int(j.get("super", 0)), ", ".join((j.get("super_luci", []) as Array).slice(0, 4))]
		if not (j.get("luci_multiball", []) as Array).is_empty():
			s += "; luci accese in multiball %s" % ", ".join((j.get("luci_multiball", []) as Array).slice(0, 6))
		if not (j.get("luci_battaglia", []) as Array).is_empty():
			s += " (solo nelle battaglie, non agganciate: %s)" % ", ".join((j.get("luci_battaglia", []) as Array).slice(0, 6))
		if not (j.get("fine", []) as Array).is_empty():
			s += "; fine multiball: %d luci a 0" % (j.get("fine", []) as Array).size()
		if int(j.get("non_agganciati", 0)) > 0:
			s += "; %d premi non agganciati (dichiarati nel tavolo)" % int(j.get("non_agganciati", 0))
	return s

# ================================================================ MODALITA A BATTAGLIE (R10G, 07/12/2026)
## MODALITA DEL TAVOLO DALLO SCRIPT (le «battaglie»): quante sono, come si chiamano, cosa chiedono, quali luci accendono,
## quali pezzi le fanno avanzare, come si avviano e cosa succede quando sono vinte. Si LEGGE il testo dello script (niente
## si esegue, niente si copia) e si riconosce TUTTO DAL CORPO (D-029: qui non c'è scritto il nome di un tavolo, di un pezzo
## o di una Sub).
## La forma che si legge è una macchina a stati per giocatore:
##   - una casella (l'indice 0 di un array a due indici) tiene il NUMERO della battaglia in corso: la Sub dell'avvio ce la
##     mette, quella della vittoria e quella di fine pallina la rimettono a 0;
##   - le altre caselle (indici 1..N) tengono lo STATO di ogni battaglia. I tre valori si ricavano dal corpo: quello che la
##     Sub della vittoria scrive nella casella della battaglia è «vinta», quello che un ciclo di fine pallina riporta a zero
##     è «pronta», lo zero (dove quel ciclo rimette le caselle) è «da fare»;
##   - la Sub dell'AVVIO mette la battaglia scelta nella casella 0 e poi, in un `Select Case`, accende le sue luci, azzera i
##     suoi contatori, ne scrive il nome e ne fa le azioni;
##   - la Sub di CONTROLLO prova, in un `Select Case`, i contatori (o le luci) e quando la soglia è raggiunta chiama la Sub
##     della vittoria (che alza il contatore delle vinte e segna la battaglia «vinta»);
##   - la Sub della SCELTA pesca una battaglia non ancora fatta (`INT(RND * N + 1)`) e, a certe soglie di vinte, ne fa
##     partire una «maggiore» (le wizard). La scelta a caso di VPX non è riproducibile: il dato si salva e il nostro gioco
##     farà la SUA scelta a caso, dichiarata (`scelta_caso`);
##   - i PEZZI che fanno avanzare un contatore sono le Sub degli eventi che lo alzano DENTRO il caso della battaglia
##     (`Select Case <battaglia in corso> … Case n`, oppure `If <battaglia in corso> = n`), con l'evento del nostro motore;
##     quelli che invece fanno avanzare le LUCI obiettivo sono le Sub che le spengono dentro lo stesso caso.
## I punti `AddScore` di quelle Sub sono GIÀ in `desc["punti_pezzi"]`: qui non si duplicano.
## Quello che si legge e il nostro motore non può fare (lampi, GI, sequenze, oggetti del tavolo) NON si inventa: finisce in
## `non_agganciate`, una voce per cosa, con il motivo.
## Una nota una volta sola (la stessa cosa può capitare a più battaglie).
static func _aggiungi_nota(elenco: Array, testo: String) -> void:
	if testo != "" and not testo in elenco:
		elenco.append(testo)

## Il lettore vero: `modalita_tavolo` oppure {} se lo script non ha questa forma di modalità.
static func _modalita_del_tavolo(subs: Dictionary, firme: Dictionary, routine: Dictionary, valori: Dictionary,
		eventi_per_sub: Dictionary, luci_id: Dictionary) -> Dictionary:
	var st := _stato_battaglie(subs, luci_id)
	if st.is_empty():
		return {}
	var avvio_sub := str(st["avvio"])
	var controllo_sub := str(st["controllo"])
	var scelta_sub := str(st["scelta_sub"])
	var vittoria_sub := str(st["vittoria"])
	var stato_var := str(st["variabile"])
	var gioc := str(st["giocatore"])
	var scelta := str(st["scelta"])
	var pronta := int(st["pronta"])
	var attiva := "%s(%s, 0)" % [stato_var, gioc]
	var esp_stato := [_norm(attiva), _norm(scelta)]
	var casi_avvio := _casi_di(subs.get(avvio_sub, []), esp_stato)
	var casi_controllo := _casi_di(subs.get(controllo_sub, []), esp_stato)
	var crea := _subs_che_creano(subs)
	var premi_sub := {}
	for p in _premi_variabili(subs, firme, routine, valori):
		premi_sub[str(p["sub"])] = str(p["variabile"])
	var non_agganciate: Array = []
	# ---- le battaglie «maggiori»: nella Sub della scelta, un `Select Case <vinte>` che ne fa partire una
	var re_scelta := RegEx.create_from_string("(?i)^(\\w+)\\s*=\\s*(\\d+)\\s*$")
	var wizard := {}
	var casi_vinte := _casi_di(subs.get(scelta_sub, []), [_norm("%s(%s)" % [str(st["vittorie"]), gioc])])
	for k in casi_vinte:
		var righe_v: Array = casi_vinte[k]
		for bl in righe_v:
			var m := re_scelta.search(str(bl["testo"]).strip_edges())
			if m == null or str(m.get_string(1)).to_lower() != scelta.to_lower():
				continue
			var n := int(m.get_string(2))
			var chiama := false
			for bl2 in righe_v:
				if str(SuoniScriptVPX._chiamata_sub(str(bl2["testo"]))["nome"]) == avvio_sub:
					chiama = true
			if not wizard.has(n):
				wizard[n] = {"dopo_vittorie": int(k), "avvio_immediato": chiama}
			break
	var luci_stato: Array = st["luci_stato"]
	var stato_per_n := {}
	for e in luci_stato:
		var nn := int(e["battaglia"])
		if not stato_per_n.has(nn):
			stato_per_n[nn] = []
		if str(e["luce"]) != "" and not str(e["luce"]) in (stato_per_n[nn] as Array):
			(stato_per_n[nn] as Array).append(str(e["luce"]))
	# ---- il numero più alto di battaglia che lo script nomina
	var max_n := 0
	for k in casi_avvio:
		max_n = maxi(max_n, int(k))
	for k in casi_controllo:
		max_n = maxi(max_n, int(k))
	for k in wizard:
		max_n = maxi(max_n, int(k))
	for e in luci_stato:
		max_n = maxi(max_n, int(e["battaglia"]))
	# ---- una battaglia per ogni numero che lo script nomina nei suoi casi
	var re_luce2 := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*\\.\\s*(?:state|isdropped)\\s*=\\s*2$")
	var re_zero := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*0$")
	var re_stringa := RegEx.create_from_string("(?i)([a-z_]\\w*)\\s*\\(\\s*\"([^\"]+)\"\\s*\\)")
	var re_sequenza := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\.play\\s+(.+)$")
	var re_num_arg := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s+(\\d+)\\s*$")
	var re_cont := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*(\\d+)$")
	var re_luci_somma := RegEx.create_from_string("(?i)^[a-z_]\\w*\\.state(?:\\s*\\+\\s*[a-z_]\\w*\\.state)*\\s*=\\s*(\\d+)$")
	var battaglie: Array = []
	for n in range(1, max_n + 1):
		var righe_a: Array = casi_avvio.get(n, [])
		var righe_c: Array = casi_controllo.get(n, [])
		if righe_a.is_empty() and righe_c.is_empty():
			continue
		var b := {"n": n, "wizard": wizard.has(n)}
		if wizard.has(n):
			b["dopo_vittorie"] = int((wizard[n] as Dictionary).get("dopo_vittorie", 0))
			b["avvio"] = "immediato" if bool((wizard[n] as Dictionary).get("avvio_immediato", false)) else "da pezzo"
		else:
			b["avvio"] = "da pezzo"
		# nome (prima scritta del DMD) e richiesta (la seconda): il testo si usa solo come etichetta
		var etichetta := ""
		var frase := ""
		for bl in righe_a:
			for mm in re_stringa.search_all(str(bl["testo"])):
				var s2 := str(mm.get_string(2)).strip_edges()
				if s2 == "":
					continue
				if etichetta == "":
					etichetta = s2
				elif frase == "":
					frase = s2
		b["nome"] = etichetta.substr(0, 24)
		if frase != "":
			b["obiettivo"] = frase
		# le luci che la battaglia accende: sono le sue luci obiettivo (il nostro id, quando la luce c'è)
		var luci_obiettivo: Array = []
		var luci_obiettivo_vpx: Array = []
		for bl in righe_a:
			var m := re_luce2.search(str(bl["testo"]).strip_edges())
			if m == null:
				continue
			var nome_l := str(m.get_string(1)).to_lower()
			if luci_id.has(nome_l) and not str(luci_id[nome_l]) in luci_obiettivo:
				luci_obiettivo.append(str(luci_id[nome_l]))
			if not nome_l in luci_obiettivo_vpx:
				luci_obiettivo_vpx.append(nome_l)
		b["luci_obiettivo"] = luci_obiettivo
		b["luci_obiettivo_vpx"] = luci_obiettivo_vpx
		b["luci_stato"] = stato_per_n.get(n, [])
		# contatori azzerati all'avvio, sequenze citate, azioni e tutto quello che non si aggancia
		var azzera: Array = []
		var sequenze: Array = []
		var azioni := {}
		var non_fatte: Array = []
		var con_testo := false
		for bl in righe_a:
			var tt := str(bl["testo"]).strip_edges()
			var mz := re_zero.search(tt)
			if mz != null:
				if not str(mz.get_string(1)) in azzera:
					azzera.append(str(mz.get_string(1)))
				continue
			if re_luce2.search(tt) != null:
				continue                       # è una luce obiettivo: già letta sopra
			if (etichetta != "" and tt.contains(etichetta)) or (frase != "" and tt.contains(frase)):
				con_testo = true               # è il riquadro di testo del tavolo: il testo si usa come etichetta
				continue
			var ms := re_sequenza.search(tt)
			if ms != null:
				sequenze.append({"luce": str(ms.get_string(1)), "dopo": str(ms.get_string(2)).strip_edges()})
				continue
			var mc := re_num_arg.search(tt)
			if mc != null and bool(crea.get(str(mc.get_string(1)).to_lower(), false)):
				azioni["multiball"] = maxi(int(azioni.get("multiball", 0)), int(mc.get_string(2)))
				continue
			var ch := SuoniScriptVPX._chiamata_sub(tt)
			var nome_ch := str(ch["nome"])
			if nome_ch != "" and subs.has(nome_ch):
				if _chiamata_accende_jackpot(subs, nome_ch, premi_sub):
					azioni["jackpot"] = true
					continue
				if _chiamata_visuale(subs, nome_ch):
					non_fatte.append("«%s» (effetto visivo/colore della Sub «%s»): il nostro motore non ha un equivalente" % [tt, nome_ch])
					continue
			non_fatte.append("«%s»: il nostro motore non ha un equivalente dichiarato" % tt)
		if con_testo and not "il riquadro di testo del tavolo (DMD) non si importa: il suo testo si usa solo come etichetta della battaglia" in non_agganciate:
			non_agganciate.append("il riquadro di testo del tavolo (DMD) non si importa: il suo testo si usa solo come etichetta della battaglia")
		b["contatori_azzerati"] = azzera
		if not sequenze.is_empty():
			b["sequenze"] = sequenze
		if not azioni.is_empty():
			b["azioni"] = azioni
		# l'obiettivo: soglia di un contatore, oppure «le luci obiettivo tutte spente»
		var tipo := "nessuna"
		var contatore := ""
		var soglia := 0
		for bl in righe_c:
			if str(SuoniScriptVPX._chiamata_sub(str(bl["testo"]))["nome"]) != vittoria_sub:
				continue
			for c in (bl["pila"] as Array):
				if str(c.get("tipo", "")) != "if":
					continue
				var cond := str(c.get("testo", "")).strip_edges()
				var mr := re_cont.search(cond)
				if mr != null and re_luci_somma.search(cond) == null:
					tipo = "contatore"
					contatore = str(mr.get_string(1))
					soglia = int(mr.get_string(2))
					break
				var ml := re_luci_somma.search(cond)
				if ml != null:
					tipo = "luci"
					soglia = int(ml.get_string(1))
					break
			if tipo != "nessuna":
				break
		b["tipo"] = tipo
		if tipo == "contatore":
			b["contatore"] = contatore
			b["soglia"] = soglia
			b["pezzi"] = _avanzano(contatore, n, esp_stato, subs, eventi_per_sub)
		elif tipo == "luci":
			b["soglia"] = soglia
			b["pezzi"] = _spengono(n, esp_stato, luci_obiettivo, subs, eventi_per_sub, luci_id)
		else:
			b["pezzi"] = []
			if not righe_a.is_empty():
				non_fatte.append("la Sub di controllo non prova niente per questa battaglia: nessun obiettivo scritto")
		b["non_agganciate"] = non_fatte
		battaglie.append(b)
	if battaglie.is_empty():
		return {}
	# ---- chi la fa partire: il pezzo il cui evento chiede la battaglia «pronta» con nessuna in corso
	var avvio_pezzo := _avvio_dai_pezzi(subs, eventi_per_sub, avvio_sub, "%s(%s, %s)" % [stato_var, gioc, scelta],
		attiva, pronta)
	# ---- il salva-pallina letto all'avvio (la Sub che arma un timer di 1000 * secondi)
	var bs := _ball_save_dell_avvio(subs, firme, valori, avvio_sub)
	var lpronta: Array = []
	var lpronta_vpx: Array = []
	for e in (st["luci_pronta"] as Array):
		if str(e.get("id", "")) != "" and not str(e["id"]) in lpronta:
			lpronta.append(str(e["id"]))
		lpronta_vpx.append(str(e.get("vpx", "")))
	var wizard_out: Array = []
	for n in wizard:
		wizard_out.append({"n": int(n), "dopo_vittorie": int((wizard[n] as Dictionary).get("dopo_vittorie", 0)),
			"avvio": "immediato" if bool((wizard[n] as Dictionary).get("avvio_immediato", false)) else "da pezzo"})
	wizard_out.sort_custom(func(a, c): return int(a["n"]) < int(c["n"]))
	# R10H2 (07/12): l'ULTIMA battaglia «maggiore» rimette tutto a zero quando finisce (`Case 15: ResetBattles: SelectBattle`
	# nello script): la Sub del reset si riconosce dal corpo (quella che rimette a zero il contatore delle vinte) e il numero
	# della battaglia è il caso che la chiama.
	var reset_sub := _sub_reset_vittorie(subs, str(st["vittorie"]))
	var azzera := _wizard_che_azzera(subs, esp_stato, reset_sub)
	for w in wizard_out:
		w["azzera"] = int(w["n"]) in azzera
	for b in battaglie:
		if bool(b.get("wizard", false)):
			b["azzera_vittorie"] = int(b.get("n", 0)) in azzera
	var out := {
		"stato": {"variabile": stato_var, "attiva": attiva, "giocatore": gioc, "scelta": scelta,
			"vittorie": str(st["vittorie"]), "valori": {"da_fare": int(st["da_fare"]), "pronta": pronta, "vinta": int(st["vinta"])},
			"sub": {"scelta": scelta_sub, "avvio": avvio_sub, "controllo": controllo_sub, "vittoria": vittoria_sub,
				"fine_pallina": str(st["fine_pallina"])}},
		"battaglie": battaglie, "wizard": wizard_out, "scelta_caso": int(st["scelta_caso"]) > 0,
		"battaglie_normali": int(st["normali"]), "luci_pronta": lpronta, "luci_pronta_vpx": lpronta_vpx,
		"luci_stato": luci_stato, "luci_senza_id": [], "avvio": avvio_pezzo, "non_agganciate": non_agganciate}
	if not bs.is_empty():
		out["ball_save"] = bs
	# gli id delle luci: quelli che il tavolo ha già; quelli che nascono con la cottura (`lg_…`) si agganciano dopo
	_allinea_luci_modalita(out, luci_id)
	return out

## La macchina a stati delle battaglie riconosciuta DAL CORPO. {} se lo script non ne ha una.
## {"variabile", "giocatore", "scelta", "avvio", "controllo", "vittoria", "fine_pallina", "vittorie", "scelta_sub",
##  "pronta", "vinta", "da_fare", "normali", "scelta_caso", "luci_stato", "luci_pronta"}
static func _stato_battaglie(subs: Dictionary, luci_id: Dictionary) -> Dictionary:
	var re_att0 := RegEx.create_from_string("(?i)^(\\w+)\\s*\\(\\s*(\\w+)\\s*,\\s*0\\s*\\)\\s*=\\s*([a-z_]\\w*)$")
	# 1) L'AVVIO: la Sub che mette una variabile nella casella 0 dello stato e poi fa `Select Case <quella variabile>`
	var avvio := ""
	var stato_var := ""
	var gioc := ""
	var scelta := ""
	for s in subs:
		for b in _blocchi(subs[s]):
			var m := re_att0.search(str(b["testo"]).strip_edges())
			if m == null:
				continue
			if _ha_select(subs[s], str(m.get_string(3))):
				avvio = str(s)
				stato_var = str(m.get_string(1))
				gioc = str(m.get_string(2))
				scelta = str(m.get_string(3))
				break
		if avvio != "":
			break
	if avvio == "":
		return {}
	# 2) LA VITTORIA: alza un contatore per giocatore, azzera la casella 0 e segna «vinta» la battaglia scelta
	var re_inc := RegEx.create_from_string("(?i)^(\\w+)\\s*\\(\\s*(\\w+)\\s*\\)\\s*=\\s*(\\w+)\\s*\\(\\s*(\\w+)\\s*\\)\\s*\\+\\s*1$")
	var re_azzera := RegEx.create_from_string("(?i)^(\\w+)\\s*\\(\\s*(\\w+)\\s*,\\s*0\\s*\\)\\s*=\\s*0$")
	var re_scritta := RegEx.create_from_string("(?i)^(\\w+)\\s*\\(\\s*(\\w+)\\s*,\\s*([a-z_]\\w*)\\s*\\)\\s*=\\s*(\\d+)$")
	var vittoria := ""
	var vittorie := ""
	var vinta := 0
	for s in subs:
		var inc := ""
		var azz := false
		var val_v := 0
		for b in _blocchi(subs[s]):
			var t := str(b["testo"]).strip_edges()
			var m := re_inc.search(t)
			if m != null and str(m.get_string(1)) == str(m.get_string(3)):
				inc = str(m.get_string(1))
			if re_azzera.search(t) != null:
				azz = true
			var m2 := re_scritta.search(t)
			if m2 != null and str(m2.get_string(1)) == stato_var and int(m2.get_string(4)) > 0:
				val_v = int(m2.get_string(4))
		if inc != "" and azz and val_v > 0:
			vittoria = str(s)
			vittorie = inc
			vinta = val_v
			break
	# 3) «PRONTA» e «DA FARE»: il ciclo che rimette a zero le caselle non finite (`If V(g, i) = 2 Then V(g, i) = 0`)
	var pronta := 0
	var da_fare := 0
	var fine_pallina := ""
	for s in subs:
		for b in _blocchi(subs[s]):
			var m := re_scritta.search(str(b["testo"]).strip_edges())
			if m == null or str(m.get_string(1)) != stato_var or int(m.get_string(4)) != 0:
				continue
			var idx := str(m.get_string(3))
			for c in (b["pila"] as Array):
				if str(c.get("tipo", "")) != "if":
					continue
				var m2 := re_scritta.search(str(c.get("testo", "")).strip_edges())
				if m2 != null and str(m2.get_string(1)) == stato_var and str(m2.get_string(3)) == idx and int(m2.get_string(4)) > 0:
					pronta = int(m2.get_string(4))
					if fine_pallina == "":
						fine_pallina = str(s)
					break
			if pronta > 0:
				break
		if pronta > 0:
			break
	# 4) LA SCELTA: la Sub che pesca una battaglia a caso e la mette «pronta»
	var re_rnd := RegEx.create_from_string("(?i)^(\\w+)\\s*=\\s*int\\s*\\(\\s*rnd\\s*\\*\\s*(\\d+)\\s*\\+\\s*1\\s*\\)$")
	var scelta_sub := ""
	var normali := 0
	var scelta_caso := 0
	for s in subs:
		for b in _blocchi(subs[s]):
			var m := re_rnd.search(str(b["testo"]).strip_edges())
			if m == null or str(m.get_string(1)).to_lower() != scelta.to_lower():
				continue
			scelta_sub = str(s)
			normali = int(m.get_string(2))
			scelta_caso = 1
			break
		if scelta_sub != "":
			break
	if scelta_sub == "":
		# senza una scelta a caso si può ancora avere la macchina a stati: la Sub che segna «pronta» la scelta
		scelta_sub = ""
	# 5) IL CONTROLLO: la Sub (diversa dall'avvio) che fa `Select Case <scelta>` e quando è ora chiama la vittoria
	var controllo := ""
	for s in subs:
		if str(s) == avvio or not _ha_select(subs[s], scelta):
			continue
		var chiama := false
		for b in _blocchi(subs[s]):
			if str(SuoniScriptVPX._chiamata_sub(str(b["testo"]))["nome"]) == vittoria:
				chiama = true
				break
		if chiama:
			controllo = str(s)
			break
	# 6) LE LUCI DI STATO: `<luce>.State = V(g, n)` per ogni battaglia n
	var re_ls := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*\\.\\s*(?:state|isdropped)\\s*=\\s*(\\w+)\\s*\\(\\s*\\w+\\s*,\\s*(\\d+)\\s*\\)$")
	var luci_stato: Array = []
	for s in subs:
		for b in _blocchi(subs[s]):
			var m := re_ls.search(str(b["testo"]).strip_edges())
			if m == null or str(m.get_string(2)) != stato_var or int(m.get_string(3)) < 1:
				continue
			var nome_l := str(m.get_string(1)).to_lower()
			var n := int(m.get_string(3))
			var gia := false
			for e in luci_stato:
				if int(e["battaglia"]) == n and str(e["vpx"]) == nome_l:
					gia = true
					break
			if not gia:
				luci_stato.append({"battaglia": n, "luce": str(luci_id.get(nome_l, "")), "vpx": nome_l})
	# 7) LE LUCI «PRONTA»: quelle che la Sub della scelta accende (il valore che la scelta scrive nello stato)
	var luci_pronta: Array = []
	if scelta_sub != "" and pronta > 0:
		var re_lp := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*\\.\\s*(?:state|isdropped)\\s*=\\s*(\\d+)$")
		for b in _blocchi(subs[scelta_sub]):
			var m := re_lp.search(str(b["testo"]).strip_edges())
			if m == null or int(m.get_string(2)) != pronta:
				continue
			var nome_l2 := str(m.get_string(1)).to_lower()
			var gia := false
			for e in luci_pronta:
				if str(e["vpx"]) == nome_l2:
					gia = true
			if not gia:
				luci_pronta.append({"id": str(luci_id.get(nome_l2, "")), "vpx": nome_l2})
	if avvio == "" or vittoria == "" or controllo == "":
		return {}
	return {"variabile": stato_var, "giocatore": gioc, "scelta": scelta, "avvio": avvio, "controllo": controllo,
		"vittoria": vittoria, "fine_pallina": fine_pallina, "vittorie": vittorie, "scelta_sub": scelta_sub,
		"pronta": pronta, "vinta": vinta, "da_fare": da_fare, "normali": normali, "scelta_caso": scelta_caso,
		"luci_stato": luci_stato, "luci_pronta": luci_pronta}

## Le istruzioni di un corpo raggruppate per numero di caso di un `Select Case` su una delle `espressioni`:
## {n: [blocco, …]} (il blocco è quello di `_blocchi`: "testo" e "pila").
static func _casi_di(corpo: Array, espressioni: Array) -> Dictionary:
	var out := {}
	for b in _blocchi(corpo):
		var n := _caso_pila(b["pila"], espressioni)
		if n < 0:
			continue
		if not out.has(n):
			out[n] = []
		(out[n] as Array).append(b)
	return out

## Il numero del caso (o della condizione `If`) più interno che parla di una delle espressioni: -1 se non c'è.
static func _caso_pila(pila: Array, espressioni: Array) -> int:
	for i in range(pila.size() - 1, -1, -1):
		var c: Dictionary = pila[i]
		if str(c.get("tipo", "")) != "case" and str(c.get("tipo", "")) != "if":
			continue
		var v := _numeri_uguali(str(c.get("testo", "")), espressioni)
		if not v.is_empty():
			return int(v[0])
	return -1

## I valori `<espressione> = <numero>` scritti in un testo (i numeri, nell'ordine; ognuno una volta).
static func _numeri_uguali(t: String, espressioni: Array) -> Array:
	var out: Array = []
	var tn := _norm(t)
	for e in espressioni:
		if str(e) == "":
			continue
		var re := RegEx.create_from_string("(?<![a-z0-9_])" + _re_escape(str(e)) + "=(-?\\d+)(?![0-9])")
		for m in re.search_all(tn):
			var v := int(m.get_string(1))
			if not v in out:
				out.append(v)
	return out

## Il testo senza spazi e in minuscolo: serve a confrontare le espressioni dello script (`Battle(CurrentPlayer, 0)`).
static func _norm(t: String) -> String:
	return str(t).replace("\r", "").replace(" ", "").replace("\t", "").to_lower()

## Il testo di un'espressione per una RegEx (le parentesi e i simboli si proteggono).
static func _re_escape(t: String) -> String:
	for c in ["\\", "^", "$", ".", "|", "?", "*", "+", "(", ")", "[", "]", "{", "}"]:
		t = t.replace(c, "\\" + c)
	return t

## Il corpo ha una riga che è esattamente `Select Case <espressione>`? (niente nomi fissi: si confronta il testo)
static func _ha_select(corpo: Array, espressione: String) -> bool:
	var atteso := "selectcase" + _norm(espressione)
	for r in corpo:
		for ist in str(r).split(":"):
			if _norm(ist) == atteso:
				return true
	return false

## I PEZZI che fanno avanzare un contatore nel caso `n`: le Sub degli eventi che lo alzano dentro quel caso.
static func _avanzano(contatore: String, n: int, espressioni: Array, subs: Dictionary, eventi_per_sub: Dictionary) -> Array:
	var out: Array = []
	var cn := _norm(contatore)
	var re := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*(?:\\([^)]*\\))?\\s*=\\s*([a-z_]\\w*)\\s*(?:\\([^)]*\\))?\\s*\\+\\s*(.+?)\\s*$")
	for s in subs:
		var quanto := 0
		for b in _blocchi(subs[s]):
			var m := re.search(str(b["testo"]).strip_edges())
			if m == null or _norm(str(m.get_string(1))) != cn or _norm(str(m.get_string(2))) != cn:
				continue
			if _caso_pila(b["pila"], espressioni) != n:
				continue
			var scritto := str(m.get_string(3)).strip_edges()
			quanto = int(scritto) if scritto.is_valid_int() else 1
			break
		if quanto <= 0:
			continue
		for e in eventi_per_sub.get(str(s), []):
			var voce := {"id": str(e.get("id", "")), "evento": str(e.get("evento", "")), "quanto": quanto}
			if not _ha_pezzo(out, voce):
				out.append(voce)
	return out

## I PEZZI che fanno avanzare le LUCI OBIETTIVO nel caso `n`: le Sub degli eventi che ne spengono una dentro quel caso.
static func _spengono(n: int, espressioni: Array, luci: Array, subs: Dictionary, eventi_per_sub: Dictionary,
		luci_id: Dictionary) -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*\\.\\s*(?:state|isdropped)\\s*=\\s*0$")
	# R10H2 (07/12): i punti dati DENTRO il caso della battaglia (`Addscore 100000` accanto allo spegnimento della luce):
	# quelli di `punti_pezzi` sono i punti fissi dell'evento, questi sono il premio della battaglia e si danno col colpo
	var re_p := RegEx.create_from_string("(?i)^(?:addscore|addpoints)\\s+(\\d+)$")
	for s in subs:
		var spente: Array = []
		var punti := 0
		for b in _blocchi(subs[s]):
			if _caso_pila(b["pila"], espressioni) != n:
				continue
			var t := str(b["testo"]).strip_edges()
			var m := re.search(t)
			if m != null:
				var idl := str(luci_id.get(str(m.get_string(1)).to_lower(), ""))
				if idl != "" and idl in luci and not idl in spente:
					spente.append(idl)
				continue
			var mp := re_p.search(t)
			if mp != null:
				punti = maxi(punti, int(mp.get_string(1)))
		if spente.is_empty():
			continue
		for e in eventi_per_sub.get(str(s), []):
			# R10H2: per ogni pezzo la luce (o le luci) che spegne e il premio del caso: il pezzo spegne la SUA luce,
			# non «una a caso» (il legame è scritto nello script dentro il caso della battaglia)
			var voce := {"id": str(e.get("id", "")), "evento": str(e.get("evento", "")), "luci": spente.duplicate()}
			if punti > 0:
				voce["punti"] = punti
			var gia := false
			for x in out:
				if str(x.get("id", "")) != str(voce["id"]) or str(x.get("evento", "")) != str(voce["evento"]):
					continue
				for l in spente:
					if not str(l) in (x.get("luci", []) as Array):
						(x["luci"] as Array).append(str(l))
				if punti > int(x.get("punti", 0)):
					x["punti"] = punti
				gia = true
				break
			if not gia:
				out.append(voce)
	return out

## R10H2: la Sub che RIMETTE A ZERO il contatore delle vinte (e tutte le caselle dello stato): nello script è quella che
## ripartire da capo dopo l'ultima battaglia «maggiore» (`BattlesWon(i) = 0`). "" se lo script non ne ha una.
static func _sub_reset_vittorie(subs: Dictionary, vittorie: String) -> String:
	if vittorie == "":
		return ""
	var re := RegEx.create_from_string("(?i)^" + _re_escape(vittorie) + "\\s*\\(\\s*\\w+\\s*\\)\\s*=\\s*0$")
	for s in subs:
		for b in _blocchi(subs[s]):
			if re.search(str(b["testo"]).strip_edges()) != null:
				return str(s)
	return ""

## R10H2: quale battaglia «maggiore» AZZERA TUTTO quando finisce: nello script, la routine delle azioni di fine battaglia
## ha un caso per quella battaglia che chiama la Sub del reset (`Case 15:ResetBattles:SelectBattle`). I numeri trovati.
static func _wizard_che_azzera(subs: Dictionary, espressioni: Array, reset_sub: String) -> Array:
	var out: Array = []
	if reset_sub == "":
		return out
	var re_nome := RegEx.create_from_string("(?i)(?<![a-z0-9_])" + _re_escape(reset_sub) + "(?![a-z0-9_])")
	for s in subs:
		var casi := _casi_di(subs[s], espressioni)
		for k in casi:
			for bl in (casi[k] as Array):
				if re_nome.search(str(bl["testo"])) != null and not int(k) in out:
					out.append(int(k))
	return out

## La Sub chiamata ACCENDE il flag del jackpot? (il flag è provato altrove per dare un premio variabile)
static func _chiamata_accende_jackpot(subs: Dictionary, nome: String, premi_sub: Dictionary) -> bool:
	if not subs.has(nome):
		return false
	var re_flag := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*(?:true|1)\\s*$")
	var flags: Array = []
	for b in _blocchi(subs[nome]):
		var m := re_flag.search(str(b["testo"]).strip_edges())
		if m != null and not str(m.get_string(1)) in flags:
			flags.append(str(m.get_string(1)))
	if flags.is_empty():
		return false
	for s in subs:
		for b in _blocchi(subs[s]):
			var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
			if not premi_sub.has(str(ch["nome"])):
				continue
			for c in (b["pila"] as Array):
				var t := _norm(str(c.get("testo", "")))
				for f in flags:
					if RegEx.create_from_string("(?<![a-z0-9_])" + _norm(str(f)) + "=(?:true|1)(?![0-9])").search(t) != null:
						return true
	return false

## La Sub è un effetto visivo (cambia il colore delle luci e basta)? Allora il nostro motore non ha un equivalente.
static func _chiamata_visuale(subs: Dictionary, nome: String) -> bool:
	if not subs.has(nome):
		return false
	var colore := RegEx.create_from_string("(?i)^[a-z_]\\w*\\.\\w*color\\w*\\s*=|setlightcolor")
	var altro := RegEx.create_from_string("(?i)addscore|score\\s*\\(|create(?:sized)?ball|flash")
	for b in _blocchi(subs[nome]):
		var t := str(b["testo"])
		if colore.search(t) != null:
			return true
		if altro.search(t) != null:
			return false
	return false

## Il PEZZO e l'evento che fanno partire la battaglia: la condizione chiede «battaglia scelta pronta e nessuna in corso»
## e la Sub dell'avvio parte subito o con un ritardo (`vpmtimer.addtimer ms, "<Sub> '"`).
static func _avvio_dai_pezzi(subs: Dictionary, eventi_per_sub: Dictionary, avvio_sub: String, esp_pronta: String,
		attiva: String, pronta: int) -> Dictionary:
	var re_rit := RegEx.create_from_string("(?i)addtimer\\s+(\\d+)\\s*,\\s*\"\\s*([a-z_]\\w*)")
	for s in eventi_per_sub:
		if not subs.has(str(s)):
			continue
		for b in _blocchi(subs[str(s)]):
			var t := str(b["testo"]).strip_edges()
			var ms := 0
			var sub_chiamata := ""
			var m := re_rit.search(t)
			if m != null:
				ms = int(m.get_string(1))
				sub_chiamata = str(m.get_string(2)).to_lower()
			else:
				sub_chiamata = str(SuoniScriptVPX._chiamata_sub(t)["nome"])
			if sub_chiamata != avvio_sub:
				continue
			var cond_pronta := _numeri_uguali_pila(b["pila"], [_norm(esp_pronta)])
			var cond_attiva := _numeri_uguali_pila(b["pila"], [_norm(attiva)])
			if not pronta in cond_pronta or not 0 in cond_attiva:
				continue
			var pezzi := []
			for e in eventi_per_sub.get(str(s), []):
				pezzi.append({"id": str(e.get("id", "")), "evento": str(e.get("evento", ""))})
			return {"pezzi": pezzi, "sub": avvio_sub, "ritardo_ms": ms,
				"condizione": "la battaglia scelta è pronta e nessuna battaglia è in corso"}
	return {}

## I valori `<espressione> = <numero>` delle condizioni di un blocco (guardate una per una, così due condizioni nella
## stessa riga non si confondono).
static func _numeri_uguali_pila(pila: Array, espressioni: Array) -> Array:
	var out: Array = []
	for c in pila:
		for v in _numeri_uguali(str(c.get("testo", "")), espressioni):
			if not int(v) in out:
				out.append(int(v))
	return out

## Il salva-pallina che la Sub dell'avvio arma: la Sub chiamata con un numero che nel suo corpo fa
## `<timer>.Interval = 1000 * <parametro>`. {"secondi", "sub", "certo"} oppure {}.
static func _ball_save_dell_avvio(subs: Dictionary, firme: Dictionary, valori: Dictionary, avvio_sub: String) -> Dictionary:
	if not subs.has(avvio_sub):
		return {}
	for b in _blocchi(subs[avvio_sub]):
		var ch := SuoniScriptVPX._chiamata_sub(str(b["testo"]))
		var nome := str(ch["nome"])
		if nome == "" or not subs.has(nome):
			continue
		var args: Array = ch.get("args", [])
		if args.size() != 1:
			continue
		var par: Array = firme.get(nome, [])
		if par.is_empty():
			continue
		var re_arma := RegEx.create_from_string("(?i)^[a-z_]\\w*\\.interval\\s*=\\s*1000\\s*\\*\\s*" + _re_escape(str(par[0])) + "\\s*$")
		var arma := false
		for b2 in _blocchi(subs[nome]):
			if re_arma.search(str(b2["testo"]).strip_edges()) != null:
				arma = true
				break
		if not arma:
			continue
		var v := _valore(str(args[0]), {}, valori)
		return {"secondi": int(v["valore"]), "certo": bool(v["ok"]), "sub": nome}
	return {}

## R10G: le FORME di modalità che lo script ha ma che non si chiudono in una macchina a stati leggibile. Serve alla regola
## «mai silenzio»: un tavolo con un indice di modalità o con flag sì/no di modalità NON resta muto, dichiara la forma e la
## Sub dove sta, senza inventare battaglie, soglie o luci (D-029: nessun nome di tavolo scritto qui).
## [{forma, sub, perche}]
static func _forme_non_riconosciute(subs: Dictionary) -> Array:
	var out: Array = []
	var re_indice := RegEx.create_from_string("(?i)([a-z_]\\w*)\\s*\\(\\s*([a-z_]\\w*)\\s*,\\s*0\\s*\\)")
	var re_case := RegEx.create_from_string("(?i)^select\\s+case\\s+(.+)$")
	var re_flag := RegEx.create_from_string("(?i)^([a-z_]\\w*)\\s*=\\s*(?:true|1)\\s*$")
	var re_nome_flag := RegEx.create_from_string("(?i)^(b|is|has|in)[a-z_]*mode")
	# 1) c'è un indice di modalità per giocatore (`X(giocatore, 0)`), ma la macchina a stati non si chiude
	for s in subs:
		var indice := ""
		for r in subs[s]:
			var m := re_indice.search(str(r))
			if m != null:
				indice = str(m.get_string(1))
				break
		if indice == "":
			continue
		var selettori: Array = []
		for b in _blocchi(subs[s]):
			var t := str(b["testo"]).strip_edges()
			var ms := re_case.search(t)
			if ms != null and str(ms.get_string(1)).to_lower().contains(indice.to_lower()):
				selettori.append(t)
		if not selettori.is_empty():
			out.append({"forma": "indice di modalità %s(%s, 0)" % [indice, "giocatore"], "sub": str(s),
				"perche": "lo script sceglie con «%s» ma non ha la macchina a stati (avvio/controllo/vittoria) che il nostro gioco sa giocare" % str(selettori[0])})
			break
	var re_indice_var := RegEx.create_from_string("(?i)\\(\\s*([a-z_]\\w*)\\s*,\\s*0\\s*\\)")
	for s in subs:
		var trovato := ""
		for r in subs[s]:
			var m := re_indice_var.search(str(r))
			if m != null:
				trovato = str(m.get_string(1))
				break
		if trovato == "":
			continue
		out.append({"forma": "indice di modalità per giocatore (casella 0, variabile %s)" % trovato, "sub": str(s),
			"perche": "la casella 0 è scritta/provata senza la macchina a stati completa: nessuna battaglia importata"})
		break
	# 2) flag sì/no di modalità (`bXMode = True` in una Sub, provati altrove)
	var flag: Array = []
	for s in subs:
		for b in _blocchi(subs[s]):
			var m2 := re_flag.search(str(b["testo"]).strip_edges())
			if m2 == null:
				continue
			var nome := str(m2.get_string(1))
			if re_nome_flag.search(nome.to_lower()) == null:
				continue
			var voce := {"forma": "flag di modalità %s" % nome, "sub": str(s),
				"perche": "la modalità è un sì/no acceso dalla Sub e non una battaglia con contatore, soglia e luci: il nostro gioco non l'aggancia"}
			if not voce in flag:
				flag.append(voce)
	for v in flag.slice(0, 4):
		out.append(v)
	return out.slice(0, 6)

## R10G: gli ID nostri delle luci della modalità. Le luci «grandi» del tavolo (`lg_…`) nascono con la COTTURA, cioè dopo
## l'importazione delle forme: per questo gli id si possono riallineare quando le luci ci sono tutte
## (`aggiorna_luci_modalita`, chiamata da `ProgettoEditor` dopo la cottura). Quello che resta senza id NON si inventa: si
## dichiara in `luci_senza_id`. Restituisce quante luci sono state agganciate adesso.
static func _allinea_luci_modalita(m: Dictionary, luci_id: Dictionary) -> int:
	var fissate := 0
	var mancanti: Array = []
	var stato: Array = m.get("luci_stato", []) if m.get("luci_stato") is Array else []
	for e in stato:
		var vpx := str(e.get("vpx", ""))
		var id := str(luci_id.get(vpx, ""))
		if str(e.get("luce", "")) == "" and id != "":
			e["luce"] = id
			fissate += 1
		if str(e.get("luce", "")) == "":
			_aggiungi_nota(mancanti, "la luce di stato «%s» della battaglia %d non ha un inserto nel nostro tavolo" % [vpx, int(e.get("battaglia", 0))])
	var pronti: Array = m.get("luci_pronta", []) if m.get("luci_pronta") is Array else []
	var pronti_vpx: Array = m.get("luci_pronta_vpx", []) if m.get("luci_pronta_vpx") is Array else []
	for v in pronti_vpx:
		var id2 := str(luci_id.get(str(v), ""))
		if id2 == "":
			_aggiungi_nota(mancanti, "la luce «pronta» «%s» non ha un inserto nel nostro tavolo" % str(v))
		elif not id2 in pronti:
			pronti.append(id2)
			fissate += 1
	m["luci_pronta"] = pronti
	for b in (m.get("battaglie", []) as Array):
		var prima: Array = b.get("luci_obiettivo", []) if b.get("luci_obiettivo") is Array else []
		var nomi: Array = b.get("luci_obiettivo_vpx", []) if b.get("luci_obiettivo_vpx") is Array else []
		var dopo: Array = []
		for v2 in nomi:
			var id3 := str(luci_id.get(str(v2), ""))
			if id3 == "":
				_aggiungi_nota(mancanti, "la luce obiettivo «%s» della battaglia %d non ha un inserto nel nostro tavolo" % [str(v2), int(b.get("n", 0))])
			elif not id3 in dopo:
				dopo.append(id3)
				if not id3 in prima:
					fissate += 1
		b["luci_obiettivo"] = dopo
		# le voci per battaglia si ricavano dagli id appena agganciati
		var per_n: Array = []
		for e2 in stato:
			if int(e2.get("battaglia", 0)) == int(b.get("n", 0)) and str(e2.get("luce", "")) != "":
				if not str(e2["luce"]) in per_n:
					per_n.append(str(e2["luce"]))
		b["luci_stato"] = per_n
	m["luci_senza_id"] = mancanti
	return fissate

## R10G: dopo la cottura (le luci grandi del tavolo) si danno gli id nostri alle luci della modalità rimaste indietro.
## `luci` = [{"id", "vpx"}] come per `analizza`. Non rilegge lo script: rimappa solo i nomi già salvati.
static func aggiorna_luci_modalita(desc: Dictionary, luci: Array) -> int:
	var m = desc.get(CHIAVE_MODALITA, {})
	if not m is Dictionary or (m as Dictionary).is_empty():
		return 0
	return _allinea_luci_modalita(m, _luci_per_nome(luci))

## Una riga per il diario dell'importazione sulla modalità (dal riassunto salvato in `regole_importate.modalita`).
static func _riga_modalita(m: Dictionary) -> String:
	var norm := int(m.get("normali", 0))
	var s := "Modalità dallo script: %d battaglie%s" % [int(m.get("battaglie", 0)),
		"" if norm <= 0 else " (normali %d)" % norm]
	if int(m.get("wizard", 0)) > 0:
		s += " + %d wizard (dopo %s vinte)" % [int(m.get("wizard", 0)), ", ".join(m.get("soglie_vinte", []))]
	if bool(m.get("scelta_caso", false)):
		s += "; scelta della battaglia a caso"
	if int(m.get("luci_stato", 0)) > 0:
		s += "; %d luci di stato" % int(m.get("luci_stato", 0))
	if int(m.get("luci_pronta", 0)) > 0:
		s += "; %d luci «pronta»" % int(m.get("luci_pronta", 0))
	var a = m.get("avvio", {})
	if a is Dictionary and not (a as Dictionary).is_empty():
		s += "; si avvia da %s con %d ms" % [", ".join(a.get("pezzi", [])), int(a.get("ritardo_ms", 0))]
	if int(m.get("non_agganciate", 0)) > 0:
		s += "; %d cose non agganciate (dichiarate nel tavolo)" % int(m.get("non_agganciate", 0))
	return s

## Il riassunto (leggero) della modalità: quello che finisce in `regole_importate.modalita`.
static func _riassunto_modalita(m: Dictionary) -> Dictionary:
	var norm := 0
	var wiz := 0
	var soglie: Array = []
	var senza_obiettivo: Array = []
	var avanti := 0
	for b in (m.get("battaglie", []) as Array):
		if bool(b.get("wizard", false)):
			wiz += 1
			soglie.append(str(b.get("dopo_vittorie", 0)))
		else:
			norm += 1
		if str(b.get("tipo", "")) == "nessuna":
			senza_obiettivo.append(str(b.get("n", 0)))
		avanti += (b.get("pezzi", []) as Array).size()
	var pezzi_avvio: Array = []
	var a = m.get("avvio", {})
	if a is Dictionary:
		for p in (a.get("pezzi", []) as Array):
			pezzi_avvio.append("%s (%s)" % [str(p.get("id", "")), str(p.get("evento", ""))])
	var out := {"battaglie": (m.get("battaglie", []) as Array).size(), "normali": norm, "wizard": wiz,
		"soglie_vinte": soglie, "scelta_caso": bool(m.get("scelta_caso", false)),
		"luci_stato": (m.get("luci_stato", []) as Array).size(), "luci_pronta": (m.get("luci_pronta", []) as Array).size(),
		"pezzi_che_avanzano": avanti, "senza_obiettivo": senza_obiettivo,
		"non_agganciate": (m.get("non_agganciate", []) as Array).size(),
		"luci_senza_id": (m.get("luci_senza_id", []) as Array).size()}
	if a is Dictionary and not (a as Dictionary).is_empty():
		out["avvio"] = {"pezzi": pezzi_avvio, "ritardo_ms": int(a.get("ritardo_ms", 0))}
	return out

## La TABELLA della modalità (una riga per battaglia) per il diario e per le prove: "" se il tavolo non ne ha.
static func tabella_modalita(desc: Dictionary) -> String:
	var m = desc.get(CHIAVE_MODALITA, {})
	if not m is Dictionary or (m as Dictionary).is_empty():
		return ""
	var st: Dictionary = m.get("stato", {})
	var righe: Array = ["Modalità dallo script: stato in %s (pronta=%d, vinta=%d), vinte in %s, scelta in %s" % [
		str(st.get("variabile", "")), int((st.get("valori", {}) as Dictionary).get("pronta", 0)),
		int((st.get("valori", {}) as Dictionary).get("vinta", 0)), str(st.get("vittorie", "")), str(st.get("scelta", ""))]]
	for b in (m.get("battaglie", []) as Array):
		var pezzi: Array = []
		for p in (b.get("pezzi", []) as Array):
			var pz := "%s/%s" % [str(p.get("id", "")), str(p.get("evento", ""))]
			# R10H2: per le battaglie a luci, QUALE luce spegne quel pezzo (letto dal caso della battaglia)
			if p is Dictionary and (p.get("luci", []) as Array).size() > 0:
				pz += "→" + ",".join((p["luci"] as Array))
			if p is Dictionary and int(p.get("punti", 0)) > 0:
				pz += "+%d" % int(p["punti"])
			pezzi.append(pz)
		var riga := "%2d %s%-24s %-10s %-14s %-5s luci obiettivo %-28s stato %s" % [
			int(b.get("n", 0)), "W" if bool(b.get("wizard", false)) else "-", str(b.get("nome", "")),
			str(b.get("tipo", "")), str(b.get("contatore", "")), str(b.get("soglia", "")),
			",".join((b.get("luci_obiettivo", []) as Array)) if not (b.get("luci_obiettivo", []) as Array).is_empty() else "-",
			",".join((b.get("luci_stato", []) as Array)) if not (b.get("luci_stato", []) as Array).is_empty() else "-"]
		if not pezzi.is_empty():
			riga += " | pezzi " + ", ".join(pezzi)
		var az = b.get("azioni", {})
		if az is Dictionary and not (az as Dictionary).is_empty():
			var fatte: Array = []
			if int(az.get("multiball", 0)) > 0:
				fatte.append("multiball %d palline" % int(az["multiball"]))
			if bool(az.get("jackpot", false)):
				fatte.append("jackpot")
			riga += " | azioni " + ", ".join(fatte)
		if bool(b.get("wizard", false)):
			riga += " | dopo %d vinte, avvio %s" % [int(b.get("dopo_vittorie", 0)), str(b.get("avvio", ""))]
			if bool(b.get("azzera_vittorie", false)):
				riga += " | alla fine AZZERA battaglie e vinte (come lo script)"
		righe.append(riga)
		for v2 in (b.get("non_agganciate", []) as Array):
			righe.append("MODALITA non agganciata (battaglia %d): %s" % [int(b.get("n", 0)), str(v2)])
	var a = m.get("avvio", {})
	if a is Dictionary and not (a as Dictionary).is_empty():
		var pa: Array = []
		for p in (a.get("pezzi", []) as Array):
			pa.append("%s/%s" % [str(p.get("id", "")), str(p.get("evento", ""))])
		righe.append("avvio: %s con %d ms (%s)" % [", ".join(pa), int(a.get("ritardo_ms", 0)), str(a.get("condizione", ""))])
	var bs = m.get("ball_save", {})
	if bs is Dictionary and not (bs as Dictionary).is_empty():
		righe.append("salva-pallina all'avvio: %d s (Sub %s)" % [int(bs.get("secondi", 0)), str(bs.get("sub", ""))])
	for v in (m.get("non_agganciate", []) as Array):
		righe.append("MODALITA non agganciata: " + str(v))
	for v in (m.get("luci_senza_id", []) as Array):
		righe.append("MODALITA non agganciata: " + str(v))
	return "\n".join(righe)
