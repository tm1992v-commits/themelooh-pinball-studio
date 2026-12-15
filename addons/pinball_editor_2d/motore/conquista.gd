# SPDX-License-Identifier: GPL-3.0-or-later
@tool
## CONQUISTA DEI TERRITORI (Pinball Editor 2D v0.31, 25/11/2026 – nata per COLOR DOMINATION PINBALL, generica).
## Interprete SENZA fisica, come i mattoncini: riceve gli eventi del tavolo e il tempo, e decide chi possiede i
## TERRITORI del piano (pezzi «territori»). Reinterpreta le regole vere di Color Domination:
##   - SQUADRE: 1 = giocatore, 2..4 = rivali della CPU (colori in cfg["squadre"]);
##   - INCHIOSTRO: ogni tiro di conquista consuma l'inchiostro dell'arma; a zero si fanno punti ma NON si dipinge;
##     si ricarica SOLO alla BASE (tiri in cfg["inchiostro"]["ricarica"]), come la base dell'originale;
##   - CONQUISTA: ogni territorio ha N luci; un tiro sul suo percorso = luci in più; tutte = territorio tuo;
##   - RIVALI: ogni tanto una squadra rivale attacca un territorio, SEMPRE ANNUNCIATO (preavviso, «caos controllato»);
##     lo difendi colpendo quel territorio durante il preavviso; congelamento = rivali fermi;
##   - TORRETTE (pezzi «torrette»): sparano la vernice degli attacchi; colpite dalla pallina diventano TUE per
##     N secondi (regola dell'irrigatore) e sparano il tuo colore su un territorio non tuo;
##   - ARMI: cambiano la forma della vernice e un piccolo effetto (modi generici, elenco MODI_ARMA);
##   - POTENZIAMENTI a tempo (cadenza, macchie grandi, velocità, scudo, congelamento, magnete).
## Le regole del tavolo la chiamano: evento(tipo, id, pos, t) e tick(t); lei risponde con i callback della regola
## (aggiungi_punti, messaggio, effetto, pittura) — la grafica disegna, la fisica non viene mai toccata.
## Dati: desc["conquista"] (vedi PREDEFINITI) + desc["territori"] + desc["torrette"]. Senza desc["conquista"] non parte.
class_name Conquista
extends RefCounted

const PREDEFINITI := {
	"squadre": [Color(1.0, 0.25, 0.55), Color(0.2, 0.75, 1.0), Color(1.0, 0.8, 0.15), Color(0.35, 0.95, 0.35)],
	"inchiostro": {"max": 100.0, "ricarica": []},    # «inizio» facoltativo (di base = max)
	"rivali": {"attivi": true, "primo": 25.0, "intervallo": [24.0, 38.0], "preavviso": 3.5, "squadre": 3},
	"punti": {"luce": 1500, "conquista": 25000, "difesa": 20000, "vuoto": 300, "tutti": 250000},
	"moltiplicatore_max": 6,
	"armi": [],
	"arma": 0,
	"potenziamenti": {"cadenza": 8.0, "grandi": 8.0, "velocita": 8.0, "congela": 15.0, "magnete": 10.0, "scudo_colpi": 3},
}
## Modi delle armi (generici): cosa fa la vernice di un tiro di conquista.
const MODI_ARMA := ["normale", "raffica", "grande", "opposto", "linea", "ventaglio", "precisione", "dividi", "anello"]

var desc: Dictionary
var cfg: Dictionary
var regole                             # RegoleBase (callback)
var territori: Array = []              # descrizioni dei pezzi «territori» (ordine del file)
var torrette: Array = []
var proprietario := {}                 # id territorio -> squadra (0 = neutro)
var luci := {}                         # id territorio -> luci accese dal giocatore (0..luci)
var inchiostro := 100.0
var arma := 0
var attacco := {}                      # {territorio, squadra, fine, torretta} durante il preavviso
var prossimo_attacco := 0.0
var torretta_mia := {}                 # id torretta -> istante fino a cui spara il colore del giocatore
var fino := {}                         # potenziamento -> istante di fine
var scudo := 0                         # colpi rimasti dello scudo (salva-pallina che si incrina)
var conquiste := 0                     # conquiste in questa partita (per i test e il bonus)
var difese := 0
var _tiri := {}                        # id pezzo -> [id territori] che quel tiro dipinge
var _alterna := {}                     # arma «grande»: tiri pari/dispari per territorio
var raffica := {}                      # id torretta -> istante di fine della RAFFICA (gira e colora il suo territorio)
var _raffica_passo := {}
var _ultimo_sparo := {}                # id torretta -> istante dell'ultimo tiro del colore del giocatore

func _init(d: Dictionary, r) -> void:
	desc = d
	regole = r
	cfg = PREDEFINITI.duplicate(true)
	var c = d.get("conquista", {})
	if c is Dictionary:
		for k in c:
			if cfg.get(k) is Dictionary and c[k] is Dictionary:
				for k2 in c[k]:
					cfg[k][k2] = c[k][k2]
			else:
				cfg[k] = c[k]
	territori = d.get("territori", []).filter(func(e): return e is Dictionary)
	torrette = d.get("torrette", []).filter(func(e): return e is Dictionary)
	if regole != null and regole.has_signal("effetto"):
		regole.effetto.connect(_su_effetto)
	for te in territori:
		# v0.31: un territorio «pallina sopra» si dipinge col suo stesso nome (evento "territorio" del sensore)
		if bool(te.get("pallina_sopra", false)):
			if not _tiri.has(str(te["id"])):
				_tiri[str(te["id"])] = []
			_tiri[str(te["id"])].append(str(te["id"]))
		for tiro in Conquista.tiri_di(te):
			if not _tiri.has(tiro):
				_tiri[tiro] = []
			_tiri[tiro].append(str(te["id"]))
	nuova_partita()

static func attiva(d: Dictionary) -> bool:
	return d.get("conquista") is Dictionary and not d.get("territori", []).is_empty()

## I tiri (id dei pezzi) che contano per un territorio: campo «tiri», testo separato da virgole.
static func tiri_di(te: Dictionary) -> Array:
	var out: Array = []
	for s in str(te.get("tiri", "")).split(",", false):
		var v := s.strip_edges()
		if v != "":
			out.append(v)
	return out

func colore(squadra: int) -> Color:
	var sq: Array = cfg["squadre"]
	if squadra <= 0 or sq.is_empty():
		return Color(0.5, 0.5, 0.55)
	return sq[(squadra - 1) % sq.size()]

func nuova_partita() -> void:
	proprietario = {}
	luci = {}
	for te in territori:
		proprietario[te["id"]] = 0
		luci[te["id"]] = 0
	inchiostro = float(cfg["inchiostro"].get("inizio", cfg["inchiostro"]["max"]))
	arma = clampi(int(cfg.get("arma", 0)), 0, maxi(0, cfg["armi"].size() - 1))
	attacco = {}
	torretta_mia = {}
	_ultimo_sparo = {}
	raffica = {}
	_raffica_passo = {}
	fino = {}
	scudo = 0
	conquiste = 0
	difese = 0
	prossimo_attacco = float(cfg["rivali"]["primo"])
	_pittura("pulisci", {})

func territorio(id: String) -> Dictionary:
	for te in territori:
		if str(te["id"]) == id:
			return te
	return {}

func luci_max(te: Dictionary) -> int:
	return clampi(int(te.get("luci", 3)), 1, 8)

func arma_corrente() -> Dictionary:
	var a: Array = cfg["armi"]
	if a.is_empty():
		return {"nome": "Vernice", "modo": "normale", "costo": 10.0, "raggio": 26.0}
	return a[arma % a.size()]

func cambia_arma(verso: int) -> void:
	var n: int = cfg["armi"].size()
	if n > 1:
		arma = (arma + verso + n) % n
		regole.messaggio.emit(str(arma_corrente().get("nome", "")).to_upper(), "arma", 1.2)
		regole.effetto.emit("arma", Vector2.ZERO)

func attivo(pot: String, t: float) -> bool:
	return t < float(fino.get(pot, -1.0))

func attiva_potenziamento(pot: String, t: float) -> void:
	if pot == "scudo":
		scudo = int(cfg["potenziamenti"].get("scudo_colpi", 3))
	else:
		fino[pot] = t + float(cfg["potenziamenti"].get(pot, 8.0))
	if pot == "congela" and not attacco.is_empty():
		attacco = {}
	regole.effetto.emit("potenziamento_" + pot, Vector2.ZERO)

## Quota dei territori posseduti dal giocatore (0-1); le luci accese contano a metà.
func copertura() -> float:
	if territori.is_empty():
		return 0.0
	var s := 0.0
	for te in territori:
		if int(proprietario[te["id"]]) == 1:
			s += 1.0
		else:
			s += 0.5 * float(luci[te["id"]]) / luci_max(te)
	return s / territori.size()

func posseduti(squadra := 1) -> int:
	var n := 0
	for te in territori:
		if int(proprietario[te["id"]]) == squadra:
			n += 1
	return n

## Moltiplicatore dei punti dato dalla copertura: ×1 … ×max.
func moltiplicatore() -> int:
	var m := int(cfg.get("moltiplicatore_max", 6))
	return 1 + int(floor(copertura() * float(m - 1) + 0.0001))

# ================================================================ eventi del tavolo
func evento(tipo: String, id: String, pos: Vector2, t: float) -> void:
	var inch: Dictionary = cfg["inchiostro"]
	if id in inch.get("ricarica", []):
		ricarica(pos, id)
	# torretta colpita: per N secondi spara il colore del giocatore (regola dell'irrigatore)
	for to in torrette:
		if str(to["id"]) == id:
			torretta_mia[id] = t + float(to.get("cattura", 8.0))
			regole.effetto.emit("torretta_presa", Vector2(to["pos"]))
			_spara_torretta(to, 1, t)
	_controlla_raffica(tipo, id, t)
	var modo := str(arma_corrente().get("modo", "normale"))
	if _tiri.has(id):
		for tid in _tiri[id]:
			_tiro(territorio(tid), pos, t, tipo)
	elif modo == "raffica" and tipo in ["bumper", "spinner"]:
		# arma Raffica: anche bumper e spinner spruzzano piccole macchie sul territorio più vicino
		var te := _vicino(pos)
		if not te.is_empty() and _consuma(0.25):
			_dipingi_in(te, 1, 0.45, 1)

# ================================================================ RAFFICA della torretta protagonista (v0.31)
## delle missioni». Torretta con «territorio» e «attiva_con»: quando succede la cosa scelta, per «durata_raffica»
## secondi gira veloce e spara vernice su tutta la sua zona; alla fine la zona è del giocatore.
func _controlla_raffica(tipo: String, id: String, t: float) -> void:
	for to in torrette:
		var quando := str(to.get("attiva_con", "")).strip_edges()
		if quando == "" or str(to.get("territorio", "")) == "":
			continue
		if quando == tipo or quando == id:
			avvia_raffica(str(to["id"]), t)

func _su_effetto(nome: String, _pos: Vector2) -> void:
	if regole.stato != RegoleBase.GIOCO:
		return
	_controlla_raffica(nome, "", regole.t)

func avvia_raffica(id_torretta: String, t: float) -> void:
	for to in torrette:
		if str(to["id"]) == id_torretta and t >= float(raffica.get(id_torretta, -1.0)):
			raffica[id_torretta] = t + float(to.get("durata_raffica", 3.5))
			_raffica_passo[id_torretta] = t
			regole.messaggio.emit("RAFFICA DI COLORE!", str(territorio(str(to.get("territorio", ""))).get("nome", "")).to_upper(), 2.0)
			regole.effetto.emit("raffica", Vector2(to["pos"]))
			_a_missioni("raffica", id_torretta, Vector2(to["pos"]))

func in_raffica(id_torretta: String, t: float) -> bool:
	return t < float(raffica.get(id_torretta, -1.0))

func _raffica_tick(t: float) -> void:
	for id in raffica.keys():
		var to: Dictionary = {}
		for x in torrette:
			if str(x["id"]) == id:
				to = x
		var te := territorio(str(to.get("territorio", "")))
		if to.is_empty() or te.is_empty():
			raffica.erase(id)
			continue
		if t >= float(raffica[id]):
			raffica.erase(id)
			if int(proprietario[te["id"]]) != 1:
				_conquista(te, 1, t)
			continue
		if t - float(_raffica_passo.get(id, -9.0)) >= 0.11:
			_raffica_passo[id] = t
			var c: Vector2 = te["pos"]
			var dim: Vector2 = te.get("dim", Vector2(120, 90))
			var a := randf() * TAU
			var d := sqrt(randf()) * 0.45
			var dest := c + Vector2(cos(a) * dim.x * d, sin(a) * dim.y * d).rotated(float(te.get("angolo", 0.0)))
			_pittura("tiro", {"da": Vector2(to["pos"]), "a": dest, "colore": colore(1), "torretta": id, "raggio": minf(dim.x, dim.y) * 0.3})

## v0.31: gli eventi della conquista arrivano anche alle MISSIONI a mattoncini (tipi in Mattoncini.EVENTI_CONQUISTA):
## così i modelli «Conquista», «Difendi», «Torna alla base», «Raffica», «Dominazione» funzionano su ogni tavolo.
func _a_missioni(tipo: String, id: String, pos: Vector2) -> void:
	var m = regole.get("missioni")
	if m is Mattoncini and regole.stato == RegoleBase.GIOCO:
		m.evento(tipo, id, pos, regole.t)

func ricarica(pos: Vector2, id := "") -> void:
	_a_missioni("ricarica", id, pos)
	inchiostro = float(cfg["inchiostro"]["max"])
	regole.messaggio.emit("INCHIOSTRO PIENO", "", 1.2)
	regole.effetto.emit("ricarica", pos)

func _consuma(fattore := 1.0) -> bool:
	var costo := float(arma_corrente().get("costo", 10.0)) * fattore
	if inchiostro + 0.001 < costo:
		return false
	inchiostro = maxf(0.0, inchiostro - costo)
	return true

func _tiro(te: Dictionary, pos: Vector2, t: float, tipo: String) -> void:
	if te.is_empty():
		return
	var id := str(te["id"])
	var p: Dictionary = cfg["punti"]
	var difeso := not attacco.is_empty() and str(attacco["territorio"]) == id
	if not _consuma():
		regole.aggiungi_punti(int(p.get("vuoto", 300)))
		regole.messaggio.emit("INCHIOSTRO FINITO", "torna alla BASE", 1.5)
		regole.effetto.emit("inchiostro_vuoto", pos)
		return
	if difeso:
		difese += 1
		attacco = {}
		regole.aggiungi_punti(int(p.get("difesa", 20000)))
		regole.messaggio.emit("DIFESO!", str(te.get("nome", "")).to_upper(), 1.5)
		regole.effetto.emit("difeso", Vector2(te["pos"]))
		_a_missioni("difesa", id, Vector2(te["pos"]))
	var a := arma_corrente()
	var modo := str(a.get("modo", "normale"))
	var passi := 1
	if attivo("cadenza", t):
		passi = 2
	if modo == "grande":
		# Siluro: macchia enorme ma tardiva: ogni 2 tiri vale 3 luci
		_alterna[id] = int(_alterna.get(id, 0)) + 1
		passi = 3 * passi if _alterna[id] % 2 == 0 else 0
	var dest := te
	if modo == "opposto":
		# Meteorite: la vernice scavalca i muri e cade sul territorio più lontano non ancora tuo
		dest = _opposto(te)
	var k := 1.6 if attivo("grandi", t) else 1.0
	var pt := int(p.get("luce", 1500)) * (3 if modo == "precisione" else 1)
	regole.aggiungi_punti(pt * moltiplicatore())
	if passi == 0:
		_dipingi_in(dest, 1, 0.5 * k, 1)
		regole.effetto.emit("vernice_carica", Vector2(dest["pos"]))
		return
	match modo:
		"linea":
			if tipo in ["rampa", "rampa_entrata"]:
				_pittura("linea_rampa", {"rampa": _rampa_del_tiro(te), "colore": colore(1)})
			_avanza(dest, passi, k, t)
		"ventaglio":
			_avanza(dest, passi, k, t)
			for v in _vicini(dest, 2):
				_avanza(v, 1, k * 0.6, t)
		"dividi":
			_avanza(dest, passi, k * 0.7, t)
			var altri := territori.filter(func(e): return int(proprietario[e["id"]]) != 1 and e != dest)
			altri.shuffle()
			for i in mini(2, altri.size()):
				_avanza(altri[i], 1, k * 0.5, t)
		"anello":
			_avanza(dest, passi, k, t)
			_pittura("anello", {"pos": Vector2(dest["pos"]), "colore": colore(1), "raggio": 90.0})
			for v in territori:
				if int(proprietario[v["id"]]) > 1 and v != dest:
					_togli_luce_rivale(v)
		_:
			_avanza(dest, passi, k * (0.7 if modo == "precisione" else 1.0), t)

## Accende `passi` luci del territorio per il giocatore; tutte accese = conquistato.
func _avanza(te: Dictionary, passi: int, k: float, t: float) -> void:
	var id := str(te["id"])
	if int(proprietario[id]) == 1:
		# già tuo: la vernice lo rinforza e fa punti
		_dipingi_in(te, 1, 0.7 * k, 1)
		return
	var n := luci_max(te)
	luci[id] = mini(n, int(luci[id]) + passi)
	_dipingi_in(te, 1, k, passi)
	regole.effetto.emit("luce_territorio", Vector2(te["pos"]))
	if int(luci[id]) >= n:
		_conquista(te, 1, t)

func _conquista(te: Dictionary, squadra: int, _t: float) -> void:
	var id := str(te["id"])
	proprietario[id] = squadra
	luci[id] = luci_max(te) if squadra == 1 else 0
	_dipingi_in(te, squadra, 1.3, 6)
	if squadra == 1:
		conquiste += 1
		regole.aggiungi_punti(int(cfg["punti"].get("conquista", 25000)) * moltiplicatore())
		regole.messaggio.emit("TERRITORIO CONQUISTATO", "%s · copertura %d%%" % [str(te.get("nome", "")).to_upper(), int(round(copertura() * 100.0))], 2.0)
		regole.effetto.emit("conquista", Vector2(te["pos"]))
		_a_missioni("territorio", id, Vector2(te["pos"]))
		if posseduti(1) == territori.size():
			regole.aggiungi_punti(int(cfg["punti"].get("tutti", 250000)))
			regole.messaggio.emit("DOMINAZIONE TOTALE!", "tutti i territori sono tuoi", 3.0)
			regole.effetto.emit("dominazione", Vector2.ZERO)
			_a_missioni("dominazione", "", Vector2.ZERO)
	else:
		regole.messaggio.emit("TERRITORIO PERSO", str(te.get("nome", "")).to_upper(), 1.6)
		regole.effetto.emit("perso", Vector2(te["pos"]))

func _togli_luce_rivale(te: Dictionary) -> void:
	# l'onda d'urto spinge via i rivali: il territorio torna neutro
	proprietario[te["id"]] = 0
	_dipingi_in(te, 0, 0.8, 2)

## Macchie dentro l'area del territorio (posizioni a caso dentro l'ellisse, più vicine al centro).
func _dipingi_in(te: Dictionary, squadra: int, k: float, quante: int) -> void:
	var c: Vector2 = te["pos"]
	var dim: Vector2 = te.get("dim", Vector2(120, 90))
	var ang := float(te.get("angolo", 0.0))
	var r0 := minf(dim.x, dim.y) * 0.32
	for i in quante:
		var a := randf() * TAU
		var d := sqrt(randf()) * 0.42
		var off := Vector2(cos(a) * dim.x * d, sin(a) * dim.y * d).rotated(ang)
		var col := colore(squadra) if squadra > 0 else Color(0, 0, 0, 0)
		_pittura("macchia" if squadra > 0 else "cancella", {"pos": c + off, "raggio": r0 * k * randf_range(0.75, 1.15), "colore": col, "territorio": te["id"]})

# ================================================================ rivali e torrette
func tick(t: float) -> void:
	if territori.is_empty():
		return
	if not raffica.is_empty():
		_raffica_tick(t)
	var rv: Dictionary = cfg["rivali"]
	if not bool(rv.get("attivi", true)) or attivo("congela", t):
		if attivo("congela", t):
			prossimo_attacco = maxf(prossimo_attacco, t + 2.0)
		return
	if attacco.is_empty():
		if t >= prossimo_attacco:
			_annuncia(t)
	elif t >= float(attacco["fine"]):
		_colpisci(t)
	# torrette catturate: ogni 2,5 s sparano il tuo colore su un territorio non tuo
	for to in torrette:
		var id := str(to["id"])
		if t < float(torretta_mia.get(id, -1.0)) and t - float(_ultimo_sparo.get(id, -99.0)) >= 2.5:
			_spara_torretta(to, 1, t)

func _annuncia(t: float) -> void:
	var rv: Dictionary = cfg["rivali"]
	# i rivali puntano prima ai territori del giocatore, poi ai neutri (come i bot: zona con più vernice non loro);
	# il peso si calcola UNA volta per territorio (con un po' di caso), poi si ordina
	var pesi := {}
	for te in territori:
		pesi[te["id"]] = _peso(te)
	var candidati := territori.duplicate()
	candidati.sort_custom(func(a, b): return float(pesi[a["id"]]) > float(pesi[b["id"]]))
	var te: Dictionary = candidati[0]          # il caso è già nel peso (fino a +1)
	var squadra := 2 + randi() % clampi(int(rv.get("squadre", 3)), 1, 3)
	attacco = {"territorio": str(te["id"]), "squadra": squadra, "fine": t + float(rv.get("preavviso", 3.5)),
		"torretta": _torretta_verso(Vector2(te["pos"]))}
	regole.messaggio.emit("ATTACCO RIVALE!", "difendi %s" % str(te.get("nome", "")).to_upper(), 2.0)
	regole.effetto.emit("allarme", Vector2(te["pos"]))
	_pittura("preavviso", {"territorio": te["id"], "colore": colore(squadra), "durata": float(rv.get("preavviso", 3.5))})

func _peso(te: Dictionary) -> float:
	var o := int(proprietario[te["id"]])
	return (3.0 if o == 1 else (1.5 if o == 0 else 0.2)) + float(luci[te["id"]]) * 0.4 + randf()

func _colpisci(t: float) -> void:
	var te := territorio(str(attacco["territorio"]))
	var sq := int(attacco["squadra"])
	var tor := str(attacco.get("torretta", ""))
	attacco = {}
	var iv: Array = cfg["rivali"]["intervallo"]
	prossimo_attacco = t + randf_range(float(iv[0]), float(iv[1]))
	if te.is_empty():
		return
	if tor != "" and t < float(torretta_mia.get(tor, -1.0)):
		# la torretta che doveva sparare è tua: l'attacco non parte
		regole.messaggio.emit("TORRETTA TUA", "attacco fermato", 1.2)
		return
	if tor != "":
		_pittura("tiro", {"da": _pos_torretta(tor), "a": Vector2(te["pos"]), "colore": colore(sq), "torretta": tor})
	_conquista(te, sq, t)

func _spara_torretta(to: Dictionary, squadra: int, t: float) -> void:
	var bersagli := territori.filter(func(e): return int(proprietario[e["id"]]) != squadra)
	if bersagli.is_empty():
		return
	bersagli.sort_custom(func(a, b): return Vector2(a["pos"]).distance_to(to["pos"]) < Vector2(b["pos"]).distance_to(to["pos"]))
	var te: Dictionary = bersagli[0]
	_pittura("tiro", {"da": Vector2(to["pos"]), "a": Vector2(te["pos"]), "colore": colore(squadra), "torretta": str(to["id"])})
	_ultimo_sparo[str(to["id"])] = t
	if squadra == 1:
		_avanza(te, 1, 0.8, t)

func _torretta_verso(p: Vector2) -> String:
	var best := ""
	var dmin := INF
	for to in torrette:
		var dd := Vector2(to["pos"]).distance_to(p)
		if dd < dmin:
			dmin = dd
			best = str(to["id"])
	return best

func _pos_torretta(id: String) -> Vector2:
	for to in torrette:
		if str(to["id"]) == id:
			return to["pos"]
	return Vector2.ZERO

# ================================================================ aiuti
func _vicino(pos: Vector2) -> Dictionary:
	var best := {}
	var dmin := INF
	for te in territori:
		var dd := Vector2(te["pos"]).distance_to(pos)
		if dd < dmin:
			dmin = dd
			best = te
	return best

func _vicini(te: Dictionary, n: int) -> Array:
	var altri := territori.filter(func(e): return e != te)
	altri.sort_custom(func(a, b): return Vector2(a["pos"]).distance_to(te["pos"]) < Vector2(b["pos"]).distance_to(te["pos"]))
	return altri.slice(0, n)

func _opposto(te: Dictionary) -> Dictionary:
	var altri := territori.filter(func(e): return e != te and int(proprietario[e["id"]]) != 1)
	if altri.is_empty():
		return te
	altri.sort_custom(func(a, b): return Vector2(a["pos"]).distance_to(te["pos"]) > Vector2(b["pos"]).distance_to(te["pos"]))
	return altri[0]

func _rampa_del_tiro(te: Dictionary) -> String:
	for tiro in Conquista.tiri_di(te):
		for ra in desc.get("rampe", []):
			if str(ra.get("id", "")) == tiro:
				return tiro
	return ""

func _pittura(cosa: String, dati: Dictionary) -> void:
	if regole != null and regole.has_signal("pittura"):
		regole.pittura.emit(cosa, dati)

## Riga per il tabellone: inchiostro, arma, copertura.
func riga() -> String:
	return "INCHIOSTRO %d · %s · %d/%d TERRITORI · ×%d" % [int(inchiostro), str(arma_corrente().get("nome", "")).to_upper(),
		posseduti(1), territori.size(), moltiplicatore()]
